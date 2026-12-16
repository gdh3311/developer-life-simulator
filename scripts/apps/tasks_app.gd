extends VBoxContainer
## TaskBoard: issues by status + the current mission's checklist.

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Icon := preload("res://scripts/ui/icon.gd")
const CasePanel := preload("res://scripts/apps/case_panel.gd")
const ProductWork := preload("res://scripts/apps/product_work.gd")

var desktop: Control
var _board: HBoxContainer
var _search: LineEdit
var _mine: CheckBox
var _count: Label
var _reset: Button
var _current: VBoxContainer
var _tabs: TabContainer
var _goals: VBoxContainer
var _shown_mission := ""


func _ready() -> void:
	add_theme_constant_override("separation", 0)
	_goals = UITheme.vbox(0)
	add_child(_goals)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_tabs)
	var work := HBoxContainer.new()
	work.name = Game.L("업무 보드", "Work board")
	_tabs.add_child(work)
	var left := UITheme.vbox(8)
	var margin := UITheme.margin(left, 12)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	work.add_child(margin)
	var filters := UITheme.hbox(8)
	left.add_child(filters)
	_search = LineEdit.new()
	_search.placeholder_text = Game.L("이슈 검색", "Search issues")
	_search.tooltip_text = Game.L("ID, 제목, 유형, 담당자로 검색", "Search by ID, title, kind or owner")
	_search.clear_button_enabled = true
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_text: String) -> void: _render_board())
	filters.add_child(_search)
	_mine = CheckBox.new()
	_mine.text = Game.L("내 업무만", "Mine only")
	_mine.toggled.connect(func(_on: bool) -> void: _render_board())
	filters.add_child(_mine)
	_count = UITheme.label("", 12, UITheme.TEXT2)
	filters.add_child(_count)
	_reset = UITheme.button(Game.L("초기화", "Reset"))
	_reset.pressed.connect(_reset_filters)
	filters.add_child(_reset)
	_board = UITheme.hbox(10)
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_board)
	var side := UITheme.panel(UITheme.BG0, 0, 14, Color(0, 0, 0, 0))
	side.custom_minimum_size.x = 280
	_current = UITheme.vbox(8)
	side.add_child(UITheme.scroll(_current))
	work.add_child(side)
	var notes := CasePanel.new()
	notes.desktop = desktop
	var scroll := UITheme.scroll(UITheme.margin(notes, 16))
	scroll.name = Game.L("조사 노트", "Investigation")
	_tabs.add_child(scroll)
	var product := ProductWork.new()
	product.desktop = desktop
	var products := UITheme.vbox(28)
	products.add_child(product)
	var page := preload("res://scripts/apps/page_work.gd").new()
	page.desktop = desktop
	products.add_child(page)
	var product_scroll := UITheme.scroll(UITheme.margin(products, 16))
	product_scroll.name = Game.L("제품 개발", "Product work")
	_tabs.add_child(product_scroll)
	var tickets_scroll := UITheme.scroll(UITheme.margin(preload("res://scripts/apps/ticket_board.gd").new(), 16))
	tickets_scroll.name = Game.L("작은 일감", "Small tickets")
	_tabs.add_child(tickets_scroll)
	Game.issues_changed.connect(_render)
	Story.objectives_changed.connect(_render)
	CodeHub.pr_changed.connect(func(_id: int) -> void: _render_current())
	Game.event.connect(func(_k: String, _d: Dictionary) -> void: _render_goals())
	_render_goals()
	_render()


func _render_goals() -> void:
	if _goals == null:
		return
	UITheme.clear(_goals)
	_goals.add_child(preload("res://scripts/apps/career_panel.gd").goals_strip())


func open_product_tab(target: String) -> void:
	if target == "products":
		_tabs.current_tab = 2


func _render() -> void:
	_render_board()
	_render_current()


func _reset_filters() -> void:
	_search.text = ""
	_mine.set_pressed_no_signal(false)
	_render_board()
	_search.grab_focus()


func _is_mine(issue: Dictionary) -> bool:
	return issue["owner"] in ["나", "me"]


func _owner(issue: Dictionary) -> String:
	return Game.L("나", "me") if _is_mine(issue) else String(issue["owner"])


func _matches(issue: Dictionary, query: String) -> bool:
	if _mine.button_pressed and not _is_mine(issue):
		return false
	return query.is_empty() or String(issue["id"]).containsn(query) or Game.tx(issue["title"]).containsn(query) \
		or String(issue["kind"]).containsn(query) or _owner(issue).containsn(query)


func _render_board() -> void:
	UITheme.clear(_board)
	var query := _search.text.strip_edges()
	var all_issues: Array = Game.state["issues"]
	var visible_count := 0
	for col in [["todo", Game.L("할 일", "To do"), UITheme.MUTED], ["progress", Game.L("진행 중", "In progress"), UITheme.ACCENT], ["done", Game.L("완료", "Done"), UITheme.OK]]:
		var panel := UITheme.panel(UITheme.SUNKEN, 10, 10, UITheme.LINE)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := UITheme.vbox(8)
		var column := all_issues.filter(func(i: Dictionary) -> bool: return i["status"] == col[0])
		var issues := column.filter(_matches.bind(query))
		visible_count += issues.size()
		var head := UITheme.hbox(6)
		head.add_child(Icon.make("dot", col[2], 10))
		head.add_child(UITheme.bold(col[1], 13, UITheme.TEXT))
		head.add_child(UITheme.spacer())
		head.add_child(UITheme.chip(str(issues.size()), col[2]))
		v.add_child(head)
		if column.is_empty():
			v.add_child(UITheme.label(Game.L("비어 있음", "Empty"), 11, UITheme.MUTED))
		elif issues.is_empty():
			v.add_child(UITheme.label(Game.L("일치 항목 없음", "No matches"), 11, UITheme.MUTED))
		for i in issues:
			v.add_child(_card(i))
		panel.add_child(UITheme.scroll(v))
		_board.add_child(panel)
	_count.text = Game.L("%d/%d건", "%d of %d") % [visible_count, all_issues.size()]
	_reset.disabled = _search.text.is_empty() and not _mine.button_pressed


func _render_current() -> void:
	UITheme.clear(_current)
	_current.add_child(UITheme.bold(Game.L("현재 업무", "Current task"), 11, UITheme.MUTED))
	var m = Story.active
	var mission_id: String = m.id if m != null else ""
	if mission_id != _shown_mission:
		_shown_mission = mission_id
		if _tabs.current_tab != 2:
			_tabs.current_tab = 1 if Cases.has_case(mission_id) else 0
	if m == null:
		var empty_card := UITheme.card_info(12, 10)
		var ev := UITheme.vbox(4)
		ev.add_child(UITheme.bold(Game.L("진행 중인 업무 없음", "No active task"), 14))
		ev.add_child(UITheme.wrap(Game.L("오늘 업무를 모두 마쳤다면 상단의 '퇴근하기'를 누르세요.", "If you're done for the day, press 'Clock out' at the top.") if Game.state["day_done"] else Game.L("잠시 후 새 업무가 도착합니다.", "A new task will arrive shortly."), 12, UITheme.TEXT2))
		empty_card.add_child(ev)
		_current.add_child(empty_card)
		return
	var done_count := 0
	for o in m.objectives:
		if m.is_done(o["id"]):
			done_count += 1
	var now_card := UITheme.card_now(12)
	var nv := UITheme.vbox(6)
	nv.add_child(UITheme.bold(("%s  " % m.issue if m.issue != "" else "") + m.title_text(), 15))
	var meta_row := UITheme.hbox(6)
	meta_row.add_child(UITheme.label("CHAPTER %d · %s" % [m.chapter, Game.date_text()], 11, UITheme.MUTED))
	meta_row.add_child(UITheme.spacer())
	meta_row.add_child(UITheme.bold("%d/%d" % [done_count, m.objectives.size()], 11, UITheme.OK if done_count == m.objectives.size() else UITheme.ACCENT))
	nv.add_child(meta_row)
	var prog := UITheme.bar(100.0 * done_count / maxf(m.objectives.size(), 1), UITheme.OK if done_count == m.objectives.size() else UITheme.ACCENT, 220, 6)
	prog.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.add_child(prog)
	now_card.add_child(nv)
	_current.add_child(now_card)
	if desktop != null and desktop.has_method("next_action"):
		var action: Dictionary = desktop.next_action(m)
		if not action.is_empty():
			var jump := UITheme.button(action["label"], "primary")
			jump.pressed.connect(desktop.open_resource.bind(action["app"], action["target"]))
			_current.add_child(jump)
	if m.chapter == 2 and desktop != null:
		var lab := UITheme.button(Game.L("Request Lab 열기", "Open Request Lab"))
		lab.pressed.connect(func() -> void: desktop.open_resource("lab", ""))
		_current.add_child(lab)
	if m.chapter == 6 and desktop != null:
		var transfer := UITheme.button(Game.L("이관 작업대 열기", "Open transfer desk"))
		transfer.pressed.connect(func() -> void: desktop.open_resource("browser", "aurora"))
		_current.add_child(transfer)
	for o in m.objectives:
		var done: bool = m.is_done(o["id"])
		var row := UITheme.hbox(8)
		var ic := Icon.make("check" if done else "ring", UITheme.OK if done else UITheme.MUTED, 16)
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(ic)
		row.add_child(UITheme.wrap(Game.tx(o["text"]), 13, UITheme.shift(UITheme.OK, 0.2) if done else UITheme.TEXT))
		_current.add_child(row)
	if not m.hints.is_empty():
		_current.add_child(UITheme.label("\n" + Game.L("막히면 AICode에서 힌트를 받을 수 있어요.", "Stuck? Get a hint from AICode."), 12, UITheme.MUTED))


func _card(i: Dictionary) -> Control:
	var kc: Color = {"bug": UITheme.ERR, "feature": UITheme.ACCENT, "review": Color("a78bfa"), "docs": UITheme.OK}.get(i["kind"], UITheme.MUTED)
	var card := UITheme.card_info(10, 8)
	var sb := card.get_theme_stylebox("panel") as StyleBoxFlat
	sb.border_color = kc
	sb.border_width_left = 3
	sb.content_margin_left = 12
	var v := UITheme.vbox(6)
	var head := UITheme.hbox(6)
	head.add_child(UITheme.bold(i["id"], 12, UITheme.TEXT2))
	head.add_child(UITheme.spacer())
	head.add_child(UITheme.chip(i["kind"], kc))
	v.add_child(head)
	v.add_child(UITheme.wrap(Game.tx(i["title"]), 13, UITheme.TEXT))
	v.add_child(UITheme.label(Game.L("담당: ", "Owner: ") + _owner(i), 11, UITheme.tint(UITheme.ACCENT) if _is_mine(i) else UITheme.MUTED))
	if i["id"] in [ArcadeStudio.ISSUE, PageStudio.ISSUE]:
		var open := UITheme.button(Game.L("업무 열기", "Open ticket"))
		open.pressed.connect(open_product_tab.bind("products"))
		v.add_child(open)
	card.add_child(v)
	return card
