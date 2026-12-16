extends CenterContainer

signal chosen
const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Slots := preload("res://scripts/services/save_slots.gd")
var _list: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_render()


func _render(error := "") -> void:
	if _list != null:
		remove_child(_list)
		_list.queue_free()
	_list = UITheme.vbox(12)
	_list.custom_minimum_size.x = 780
	add_child(_list)
	var head := UITheme.hbox(10)
	var title := UITheme.bold(Game.L("저장 슬롯 선택", "Choose a save slot"), 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var language := UITheme.button(Game.L("English", "한국어"))
	language.pressed.connect(func() -> void:
		Game.set_language(Game.L("en", "ko"))
		_render())
	head.add_child(language)
	var refresh := UITheme.button(Game.L("다시 읽기", "Refresh"))
	refresh.pressed.connect(_render)
	head.add_child(refresh)
	_list.add_child(head)
	_list.add_child(UITheme.wrap(Game.L("슬롯마다 별도의 회사 저장소와 초안을 사용합니다. 슬롯 변경은 게임을 다시 실행해 주세요.", "Each slot has its own Git workspace and drafts. Restart the game to switch slots."), 14, UITheme.TEXT2))
	if error != "":
		_list.add_child(UITheme.wrap(error, 14, Color("ff908a")))
	for number in range(1, Slots.COUNT + 1):
		_card(number, Slots.inspect(number))


func _card(number: int, info: Dictionary) -> void:
	var card := UITheme.panel(UITheme.BG2, 10, 16)
	_list.add_child(card)
	var body := UITheme.vbox(8)
	card.add_child(body)
	var row := UITheme.hbox(10)
	body.add_child(row)
	var label := UITheme.bold(Game.L("슬롯 %d", "Slot %d") % number, 17, UITheme.ACCENT)
	row.add_child(label)
	var text := UITheme.label(info.main, 15)
	text.clip_text = true
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var messages := {
		"empty": Game.L("비어 있음", "Empty"),
		"ready": "",
		"recover": Game.L("현재 저장을 읽을 수 없습니다. 백업을 확인하세요.", "Current save missing or damaged. Review the backup below."),
		"invalid": Game.L("사용 가능한 저장이 없습니다. 기존 파일은 유지했습니다.", "No valid save. Existing files retained."),
		"incomplete": Game.L("저장소가 불완전합니다. 파일을 복구한 뒤 다시 읽어 주세요.", "Incomplete workspace. Repair the files and refresh."),
		"mismatch": Game.L("다른 슬롯의 진행 파일입니다. 파일을 확인하세요.", "Save belongs to another slot. Check the files."),
		"newer": Game.L("더 최신 버전에서 저장했습니다. 게임을 업데이트하세요.", "Newer save or backup. Update the game to continue."),
	}
	if info.status == "empty":
		text.text = messages.empty
		_button(row, number, "start", info, Game.L("새 게임", "New game"), "primary")
		return
	if info.status == "ready":
		_button(row, number, "continue", info, Game.L("이어하기", "Continue"), "primary")
	else:
		body.add_child(UITheme.wrap(messages[info.status], 14, UITheme.TEXT2))
	if info.status in ["recover", "ready"] and info.backup != "":
		var backup := UITheme.hbox(10)
		body.add_child(backup)
		var summary := UITheme.label(Game.L("백업  ·  ", "Backup  ·  ") + info.backup, 14, UITheme.TEXT2)
		summary.clip_text = true
		summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		backup.add_child(summary)
		_button(backup, number, "restore", info, Game.L("백업 복구…", "Restore backup…"))
	if info.status not in ["ready", "newer"]:
		_button(row, number, "reset", info, Game.L("보관 후 새 게임…", "Archive and restart…"))


func _button(row: Control, number: int, action: String, info: Dictionary, caption: String, kind := "default") -> void:
	var button := UITheme.button(caption, kind)
	button.name = "%s%d" % [action, number]
	button.pressed.connect(func() -> void:
		if action in ["restore", "reset"]:
			_confirm(number, action, info)
		else:
			_open(number, action, info))
	row.add_child(button)


func _confirm(number: int, action: String, info: Dictionary) -> void:
	_list.hide()
	var box := UITheme.vbox(16)
	box.custom_minimum_size.x = 570
	add_child(box)
	box.add_child(UITheme.bold(Game.L("슬롯 %d", "Slot %d") % number, 22))
	var message: String = Game.L("진행과 에디터 초안을 아래 백업으로 되돌립니다. 현재 저장 파일은 별도로 보관되며 Git 파일과 커밋은 그대로 유지됩니다.", "Restore progress and editor drafts from this backup? The current save is archived. Git files and commits stay as they are.") + "\n\n" + info.backup
	if action == "reset":
		message = Game.L("이 슬롯의 저장과 회사 저장소를 별도 폴더에 보관하고 처음부터 시작할까요? 보관본은 수동으로만 복구할 수 있습니다.", "Archive this slot’s saves and repository in a separate folder and start over? Archived folders can only be restored manually.")
	box.add_child(UITheme.wrap(message, 16))
	var cancel := UITheme.button(Game.L("취소", "Cancel"))
	cancel.focus_mode = Control.FOCUS_ALL
	cancel.name = "Cancel"
	cancel.pressed.connect(func() -> void:
		box.hide()
		box.queue_free()
		_list.show())
	box.add_child(cancel)
	var confirm := UITheme.button(Game.L("복구하고 이어하기", "Restore and continue") if action == "restore" else Game.L("보관하고 새 게임 시작", "Archive and start over"), "danger")
	confirm.name = "Confirm"
	confirm.pressed.connect(func() -> void:
		box.hide()
		box.queue_free()
		_open(number, action, info))
	box.add_child(confirm)
	cancel.grab_focus()


func _open(number: int, action: String, info: Dictionary) -> void:
	if not Game.choose_slot(number, action, info):
		_render(Game.L("슬롯을 열 수 없습니다. 파일 변경 여부와 권한을 확인한 후 다시 실행하세요.", "Could not open slot. Check for changed files or permissions and restart."))
		return
	hide()
	chosen.emit()
