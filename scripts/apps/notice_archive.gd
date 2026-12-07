extends VBoxContainer
## Read-only reconstruction of historical records and the staged restoration sample.

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Notice := preload("res://scripts/story/notice_incident.gd")

signal back_requested

var _body: VBoxContainer
var _actions: HFlowContainer


func _ready() -> void:
	var header := HFlowContainer.new()
	header.add_theme_constant_override("h_separation", 12)
	add_child(header)
	var back := UITheme.button("‹ Monitor")
	back.pressed.connect(func() -> void: back_requested.emit())
	header.add_child(back)
	header.add_child(UITheme.bold(Game.L("SEC-014 · 상품 공지 보관 기록", "SEC-014 · Product notice archive"), 17))
	_actions = HFlowContainer.new()
	_actions.add_theme_constant_override("h_separation", 8)
	add_child(_actions)
	_body = UITheme.vbox(10)
	var scroll := UITheme.scroll(_body)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	Game.event.connect(func(kind: String, _detail: Dictionary) -> void:
		if kind == "notice_rollout_applied":
			_render())
	_render()


func _render() -> void:
	UITheme.clear(_body)
	UITheme.clear(_actions)
	var state := Notice.state()
	var seen := clampi(int(state.get("seen", 0)), 0, Notice.RECORDS.size())
	if state.get("applied", false):
		_render_restoration(state)
	_body.add_child(UITheme.wrap(Game.L("22일 차 · 사고 당시 기록입니다. 시각과 요청 번호로 사건을 대조하세요.",
		"Day 22 · Archived incident records. Match events by time and request ID."), 13, UITheme.TEXT2))
	for index in seen:
		var record: Dictionary = Notice.RECORDS[index]
		var panel := UITheme.card_info()
		var lines := UITheme.vbox(4)
		panel.add_child(lines)
		lines.add_child(UITheme.label("%s  ·  %s" % [record["time"], record["ref"]], 12, UITheme.TEXT2, true))
		lines.add_child(UITheme.wrap(Game.tx(record["label"]), 15))
		lines.add_child(UITheme.wrap(Game.tx(record["body"]), 13, UITheme.TEXT2))
		_body.add_child(panel)
	if state.get("reviewer") == "mina":
		_body.add_child(UITheme.wrap(Game.L("Mina의 대조 보고 · 처음 두 줄은 같은 요청 R-071이에요.",
			"Mina's report · The first two records refer to the same request, R-071."), 13, UITheme.ACCENT))
	if seen < Notice.RECORDS.size() and Story.status("c08_04") == "active":
		var next := UITheme.button(Game.L("다음 기록 보기 · %d/%d", "Show next record · %d/%d") % [seen, Notice.RECORDS.size()], "primary")
		next.pressed.connect(_replay.bind(false))
		_actions.add_child(next)
		if seen == 0 and Story.evidence.grade("career_focus") == "lead":
			var assign := UITheme.button(Game.L("Mina에게 첫 요청 대조 맡기기", "Ask Mina to match the first records"))
			assign.pressed.connect(_replay.bind(true))
			_actions.add_child(assign)
	_actions.visible = _actions.get_child_count() > 0


func _replay(delegate_to_mina: bool) -> void:
	if Story.status("c08_04") != "active":
		return
	var state := Notice.state()
	var seen := int(state.get("seen", 0))
	if seen >= Notice.RECORDS.size() or (delegate_to_mina and (seen != 0 or Story.evidence.grade("career_focus") != "lead")):
		return
	state["seen"] = seen + (2 if delegate_to_mina else 1)
	if delegate_to_mina:
		state["reviewer"] = "mina"
		Game.advance(12)
	Game.save_soon()
	Game.emit_event("notice_replay", {})
	_render()


func _render_restoration(state: Dictionary) -> void:
	var panel := UITheme.card_info()
	var content := UITheme.vbox(6)
	panel.add_child(content)
	content.add_child(UITheme.bold(Game.L("23일 차 · 제한 재개", "Day 23 · Staged restoration"), 15))
	content.add_child(UITheme.wrap(Game.L("해오름에만 재개 · 담당 %s", "Sunrise only · Observed by %s") % Game.npc_name(String(state["observer"])), 13, UITheme.TEXT2))
	if state.has("observation"):
		var observation: Dictionary = state["observation"]
		content.add_child(UITheme.wrap(Game.L("첫 화면 표본 %d건 · 다른 판매자의 공지가 나온 경우 %d건 · 다른 판매자는 대기 중",
			"First sample of %d pages · %d showed another seller's notice · Other sellers remain paused")
			% [int(observation["sample"]), int(observation["mismatches"])], 13, UITheme.OK))
	else:
		var observe := UITheme.button(Game.L("첫 관찰 보고 받기", "Read the first observation"), "primary")
		observe.pressed.connect(_observe)
		content.add_child(observe)
	_body.add_child(panel)


func _observe() -> void:
	var state := Notice.state()
	if Story.status("c08_05") != "active" or not state.get("applied", false) or state.has("observation"):
		return
	state["observation"] = {"seller": "sunrise", "sample": 2, "mismatches": 0, "observer": state["observer"]}
	Game.advance(15)
	Game.save_soon()
	Game.emit_event("notice_observed", {})
	_render()
