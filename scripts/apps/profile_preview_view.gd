extends VBoxContainer

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Preview := preload("res://scripts/services/profile_preview.gd")

var desktop: Control
var _case: OptionButton
var _run_button: Button
var _status: Label
var _table: VBoxContainer
var _result := {}


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	add_child(UITheme.wrap(Game.L("손님이 보는 프로필", "The profile a shopper sees"), 22))
	add_child(UITheme.wrap(Game.L(
		"달빛상점 손님이 주문을 확인할 때 이 이름을 봅니다. QA가 같은 계정 정보로 제보 당시 코드와 지금 브랜치에 저장한 코드를 실행합니다.",
		"Moonlight shoppers see this name when checking an order. QA runs the reported code and the code saved on your branch using the same accounts."), 14, UITheme.TEXT2))
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	add_child(actions)
	_case = OptionButton.new()
	_case.add_item(Game.L("#001 · 일부 이름이 없음", "#001 · Missing name fields"))
	if Story.status("d2_05") in ["active", "done"]:
		_case.add_item(Game.L("#005 · 닉네임 배포 뒤 재발", "#005 · Regression after nicknames"))
		_case.select(1 if Story.status("d2_05") == "active" else 0)
	_case.item_selected.connect(func(_index: int) -> void: _clear_results())
	actions.add_child(_case)
	_run_button = UITheme.button(Game.L("프로필 비교 실행", "Compare profiles"), "primary")
	_run_button.pressed.connect(_compare)
	actions.add_child(_run_button)
	if desktop != null:
		var edit := UITheme.button(Game.L("DevIDE에서 소스 열기", "Open source in DevIDE"))
		edit.pressed.connect(func() -> void: desktop.open_resource("ide", Preview.SOURCE))
		actions.add_child(edit)
	_status = UITheme.wrap("", 13, UITheme.TEXT2)
	add_child(_status)
	_table = UITheme.vbox(6)
	add_child(_table)
	_clear_results()
	Workspace.repo_changed.connect(_invalidate)
	Game.event.connect(func(kind: String, detail: Dictionary) -> void:
		if kind == "file_saved" and detail.get("path") == Preview.SOURCE:
			_invalidate())


func _clear_results() -> void:
	_result = {}
	UITheme.clear(_table)
	_status.text = Game.L("DevIDE에서 저장한 변경이 비교에 반영됩니다.", "Save in DevIDE to include your changes.")


func _invalidate() -> void:
	if not _result.is_empty() and not _matches_working_copy(_result):
		_clear_results()
		_status.text = Game.L("브랜치나 저장된 코드가 바뀌었습니다. 다시 비교해 주세요.",
			"The branch or saved code changed. Run the comparison again.")


func _matches_working_copy(result: Dictionary) -> bool:
	return result["branch"] == Workspace.branch and result["stamp"] == Workspace.read_file(Preview.SOURCE).sha256_text()


func _compare() -> void:
	if _run_button.disabled:
		return
	_clear_results()
	_run_button.disabled = true
	_case.disabled = true
	_status.text = Game.L("두 버전에서 프로필을 여는 중…", "Opening profiles in both versions…")
	var result := await Preview.run(_case.selected == 1)
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_run_button.disabled = false
	_case.disabled = false
	if result.has("error"):
		_status.text = result["error"]
		return
	if not _matches_working_copy(result):
		_status.text = Game.L("실행 중 코드가 바뀌었습니다. 다시 비교해 주세요.",
			"The code changed during the comparison. Run it again.")
		return
	_result = result
	var saved = result.get("saved")
	var reported: Array = result["reported"]
	var samples: Array[String] = [
		Game.L("이름과 성", "First and last name"),
		Game.L("성만 있음", "Last name only"),
		Game.L("앞뒤 공백이 있음", "Extra spaces"),
		Game.L("이름과 성 모두 없음", "Both fields missing"),
		Game.L("닉네임 앞뒤에 공백이 있음", "Extra spaces around a nickname"),
		Game.L("닉네임이 공백뿐임", "Whitespace-only nickname"),
	]
	_status.text = Game.L("제보 당시 화면과 %s 브랜치의 저장된 코드", "Reported version and saved code on %s") % result["branch"]
	if not saved is Array or saved.size() != reported.size():
		saved = []
		saved.resize(reported.size())
		_status.text += Game.L(" · 현재 코드의 프로필을 불러올 수 없습니다.", " · Could not load a profile from the saved code.")
	# Show the shopper's actual report before wider QA coverage.
	for index in [1, 0, 2, 3, 4, 5]:
		var card := UITheme.panel(UITheme.BG2, 8, 9, UITheme.LINE)
		var lines := UITheme.vbox(4)
		var values := UITheme.hbox(10)
		lines.add_child(UITheme.label(samples[index], 13, UITheme.TEXT2))
		values.add_child(_value(Game.L("제보 당시", "Reported"), reported[index]))
		values.add_child(_value(Game.L("현재 코드", "Saved code"), saved[index], saved[index] != reported[index]))
		lines.add_child(values)
		card.add_child(lines)
		_table.add_child(card)
	_reveal_first_result.call_deferred()


func _reveal_first_result() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if _result.is_empty() or not is_inside_tree():
		return
	var parent := get_parent()
	while parent != null and not parent is ScrollContainer:
		parent = parent.get_parent()
	var scroll := parent as ScrollContainer
	if scroll != null:
		var first := _table.get_child(0) as Control
		if first != null:
			scroll.ensure_control_visible(first)


func _value(label: String, value: Variant, changed := false) -> Control:
	var column := UITheme.vbox(2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = 1.0
	column.add_child(UITheme.label(label, 11, UITheme.MUTED))
	var name := "“" + String(value) + "”" if value is String else Game.L("표시 실패", "Could not display")
	var color := UITheme.ACCENT.lightened(0.4) if changed else UITheme.TEXT
	column.add_child(UITheme.wrap(name, 15, color if value is String else UITheme.WARN))
	return column
