extends VBoxContainer
## Ownership board (chapter 9), opened inside Dashboard. M01: every card shows its team, where its
## alerts go and who can approve it; mark the ones nobody owns. M02: give each card an owner and a
## level within each person's weekly hours; the send button stays off while anyone is over.
## Afterwards it is a read-only record of the plan.

signal back_requested

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Org := preload("res://scripts/story/org_chart.gd")

const LEVEL_TEXT := {
	"keep": {"ko": "유지", "en": "Keep"},
	"shrink": {"ko": "축소", "en": "Shrink"},
	"stop": {"ko": "종료", "en": "Stop"},
}

var _body: VBoxContainer
var _notes: VBoxContainer
var _send: Button


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	var header := HFlowContainer.new()
	header.add_theme_constant_override("h_separation", 12)
	add_child(header)
	var back := UITheme.button("‹ Dashboard")
	back.pressed.connect(func() -> void: back_requested.emit())
	header.add_child(back)
	header.add_child(UITheme.bold(Game.L("조직도 · 소유권 보드", "Org chart · Ownership board"), 17))
	_body = UITheme.vbox(8)
	add_child(_body)
	_notes = UITheme.vbox(4)
	add_child(_notes)
	Story.objectives_changed.connect(_render)
	_render()


func mode() -> String:
	if Story.status("c09_01") == "active" and not Org.state().has("gaps"):
		return "gaps"
	if Story.status("c09_02") == "active" and not Org.state().has("plan_sent"):
		return "plan"
	if Story.status("c09_08") == "active" and not Story.active.is_done("cycle"):
		return "cycle"
	return "record"


func _render() -> void:
	if not is_inside_tree():
		return
	UITheme.clear(_body)
	match mode():
		"gaps":
			_render_gaps()
		"plan":
			_render_plan()
		"cycle":
			_render_cycle()
		_:
			_render_record()


# --- M01 ------------------------------------------------------------------------------

func _render_gaps() -> void:
	_body.add_child(UITheme.wrap(Game.L("개편 뒤 각 업무의 담당 팀, 알림이 가는 곳, 승인할 수 있는 사람입니다. 아무도 받지 못하는 카드를 공백으로 표시하세요.",
		"After the reorg: each piece of work, its team, where its alerts go, and who can approve it. Mark the cards nobody receives."), 13, UITheme.TEXT2))
	var marks: Array = Org.state()["marks"]
	for c in Org.CARDS:
		var panel := UITheme.card_info()
		var row := UITheme.hbox(12)
		panel.add_child(row)
		var info := UITheme.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UITheme.bold("%s  ·  %s" % [Game.tx(c["title"]), Game.tx(c["origin"])], 14))
		info.add_child(UITheme.label(Game.L("팀  ", "Team  ") + Game.tx(c["team"]), 12, UITheme.TEXT2))
		info.add_child(UITheme.label(Game.L("알림  ", "Alerts  ") + Game.tx(c["alerts"]), 12, UITheme.TEXT2))
		info.add_child(UITheme.label(Game.L("승인  ", "Approver  ") + Game.tx(c["approver"]), 12, UITheme.TEXT2))
		row.add_child(info)
		var marked: bool = c["id"] in marks
		var toggle := UITheme.button(Game.L("공백 ✓", "Gap ✓") if marked else Game.L("공백으로 표시", "Mark as gap"), "primary" if marked else "default")
		toggle.name = "Gap_" + String(c["id"])
		toggle.pressed.connect(toggle_gap.bind(String(c["id"])))
		row.add_child(toggle)
		_body.add_child(panel)
	_send = UITheme.button(Game.L("Alex에게 공백 목록 보내기 · %d개", "Send the gap list to Alex · %d") % marks.size(), "primary")
	_send.name = "SendGaps"
	_send.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_send.disabled = marks.is_empty()
	_send.pressed.connect(send)
	_body.add_child(_send)


func toggle_gap(card_id: String) -> void:
	if mode() != "gaps":
		return
	var marks: Array = Org.state()["marks"]
	if card_id in marks:
		marks.erase(card_id)
	else:
		marks.append(card_id)
	Game.save_soon()
	_render()


# --- M02 ------------------------------------------------------------------------------

func _render_plan() -> void:
	var p := Org.plan()
	_body.add_child(UITheme.wrap(Game.L("공백까지 우리 팀에 왔습니다. 카드마다 맡을 사람과 유지·축소·종료를 정하세요. 누구의 시간도 넘치면 보낼 수 없어요.",
		"The gaps landed on us too. For each card, pick who takes it and keep / shrink / stop. Nothing can be sent while anyone is over their hours."), 13, UITheme.TEXT2))
	var bars := UITheme.hbox(18)
	for person in Org.PEOPLE:
		var used := Org.load_of(p, person)
		var cap := Org.capacity(person)
		var box := UITheme.vbox(2)
		box.add_child(UITheme.label("%s  %d / %d%s" % [Game.npc_name(person), used, cap, Game.L("시간", "h")], 12, UITheme.ERR if used > cap else UITheme.TEXT2))
		box.add_child(UITheme.bar(100.0 * minf(used, cap) / maxf(cap, 1), UITheme.ERR if used > cap else UITheme.ACCENT, 150))
		bars.add_child(box)
	_body.add_child(bars)
	for c in Org.plan_cards():
		var id := String(c["id"])
		var entry: Dictionary = p[id]
		var panel := UITheme.card_info()
		var col := UITheme.vbox(6)
		panel.add_child(col)
		var top := UITheme.hbox(10)
		top.add_child(UITheme.bold("%s  ·  %s" % [Game.tx(c["title"]), Game.tx(c["origin"])], 14))
		top.add_child(UITheme.spacer())
		var owner := UITheme.button(Game.L("담당 ", "Owner ") + Game.npc_name(String(entry["owner"])))
		owner.name = "Owner_" + id
		owner.pressed.connect(cycle_owner.bind(id))
		top.add_child(owner)
		col.add_child(top)
		var levels := UITheme.hbox(6)
		for level in Org.LEVELS:
			if not (c["hours"] as Dictionary).has(level):
				continue
			var b := UITheme.button("%s · %d%s" % [Game.tx(LEVEL_TEXT[level]), Org.hours(id, level), Game.L("시간", "h")], "primary" if entry["level"] == level else "default")
			b.name = "Level_%s_%s" % [id, level]
			b.pressed.connect(set_level.bind(id, level))
			levels.add_child(b)
		col.add_child(levels)
		if id == "legacy_export":
			if Org.uses_reported_hours():
				col.add_child(UITheme.wrap(Game.L("유지 1시간 · 8장 보고서 숫자 (작성 시간만)", "Keep 1h · from the chapter 8 report (writing time only)"), 12, UITheme.WARN))
				var fix := UITheme.button(Game.L("22일 차에 잰 검토 시간으로 고치기", "Correct it with the review time measured on day 22"))
				fix.name = "CorrectHours"
				fix.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				fix.pressed.connect(correct_hours)
				col.add_child(fix)
			else:
				col.add_child(UITheme.wrap(Game.L("검토 시간 포함 · 22일 차 실측", "Includes review time · measured on day 22"), 12, UITheme.MUTED))
		_body.add_child(panel)
	_send = UITheme.button(Game.L("Alex에게 표 보내기", "Send the table to Alex"), "primary")
	_send.name = "SendPlan"
	_send.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_send.disabled = not Org.over_capacity(p).is_empty()
	_send.pressed.connect(send)
	_body.add_child(_send)


func cycle_owner(card_id: String) -> void:
	if mode() != "plan":
		return
	var entry: Dictionary = Org.plan()[card_id]
	entry["owner"] = Org.PEOPLE[(Org.PEOPLE.find(String(entry["owner"])) + 1) % Org.PEOPLE.size()]
	Game.save_soon()
	_render()


func set_level(card_id: String, level: String) -> void:
	if mode() != "plan":
		return
	Org.plan()[card_id]["level"] = level
	Game.save_soon()
	_render()


func correct_hours() -> void:
	var m = Story.active
	if mode() == "plan" and m != null and m.has_method("correct_converter_hours"):
		m.correct_converter_hours()
	_render()


# --- M08: the first operating cycle -----------------------------------------------------

const CHECK_TEXT := {
	"restock": {"ko": "입고 알림 문자가 정한 대로 줄었나", "en": "Did the restock texts shrink as planned?"},
	"approval": {"ko": "새 배포 승인자가 실제로 승인할 수 있나", "en": "Can the new deploy approver actually approve?"},
	"cut": {"ko": "표에서 줄이거나 멈춘 일이 정말 그렇게 됐나", "en": "Did what the table cut really change?"},
	"alerts": {"ko": "알림이 담당자에게 가나", "en": "Do alerts reach their owners?"},
}


func _render_cycle() -> void:
	_body.add_child(UITheme.wrap(Game.L("새 팀의 첫 운영 주기입니다. 이름표가 바뀐 것과 실제로 바뀐 것을 하나씩 확인하세요.",
		"The new team's first operating cycle. Check, one by one, whether things changed or only their name tags did."), 13, UITheme.TEXT2))
	var c := Org.cycle()
	for check in Org.CHECKS:
		var panel := UITheme.card_info()
		var col := UITheme.vbox(6)
		panel.add_child(col)
		col.add_child(UITheme.bold(Game.tx(CHECK_TEXT[check]), 14))
		if not check in c["checked"]:
			var b := UITheme.button(Game.L("확인하기", "Check"))
			b.name = "Check_" + check
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			b.pressed.connect(_act.bind("run_check", check))
			col.add_child(b)
		else:
			var bad: bool = Org.problem(check) and not check in c["fixed"]
			col.add_child(UITheme.wrap(("⚠ " if bad else "✓ ") + Game.tx(Org.check_result(check)), 13, UITheme.WARN if bad else UITheme.OK))
			if bad:
				var f := UITheme.button(Game.tx(Org.fix_label(check)), "primary")
				f.name = "Fix_" + check
				f.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				f.pressed.connect(_act.bind("fix", check))
				col.add_child(f)
		_body.add_child(panel)


func _act(method: String, check: String) -> void:
	var m = Story.active
	if mode() == "cycle" and m != null and m.has_method(method):
		m.call(method, check)
	_render()


# --- Record ---------------------------------------------------------------------------

func _render_record() -> void:
	var s := Org.state()
	if not s.has("gaps"):
		_body.add_child(UITheme.wrap(Game.L("개편 공지 이후 이 보드가 열립니다.", "This board opens after the reorg announcement."), 13, UITheme.MUTED))
		return
	_body.add_child(UITheme.label(Game.L("공백이었던 카드 %d개 · 배포 승인: %s", "%d former gaps · Deploy approval: %s") % [(s["gaps"] as Array).size(), Game.npc_name(String(s.get("approver", "me")))], 12, UITheme.TEXT2))
	if not s.has("plan_sent"):
		return
	var p: Dictionary = s["plan"]
	for c in Org.plan_cards():
		var entry: Dictionary = p.get(c["id"], {})
		var line := "%s  ·  %s  ·  %s %d%s" % [Game.tx(c["title"]), Game.npc_name(String(entry.get("owner", "me"))),
			Game.tx(LEVEL_TEXT.get(String(entry.get("level", "keep")), LEVEL_TEXT["keep"])), Org.hours(c["id"], String(entry.get("level", "keep"))), Game.L("시간", "h")]
		_body.add_child(UITheme.label(line, 13, UITheme.MUTED if entry.get("level") == "stop" else UITheme.TEXT))


# --- Send -----------------------------------------------------------------------------

func send() -> Array:
	var m = Story.active
	var notes: Array = []
	match mode():
		"gaps":
			if m != null and m.has_method("submit_gaps"):
				notes = m.submit_gaps((Org.state()["marks"] as Array).duplicate())
		"plan":
			if m != null and m.has_method("submit_plan"):
				notes = m.submit_plan(Org.plan().duplicate(true))
	UITheme.clear(_notes)
	for n in notes:
		_notes.add_child(UITheme.wrap("⚠ " + Game.tx(n), 13, UITheme.WARN))
	_render()
	return notes
