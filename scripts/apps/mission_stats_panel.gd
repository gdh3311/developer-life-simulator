extends VBoxContainer

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Stats := preload("res://scripts/story/mission_stats.gd")
const PAGE_SIZE := 5

signal back_requested
signal page_requested(page: int)


func display(page: int) -> void:
	var report := Stats.summary()
	var history: Array = report.history
	var pages := maxi(1, ceili(float(history.size()) / PAGE_SIZE))
	page = clampi(page, 0, pages - 1)
	add_theme_constant_override("separation", 10)
	var heading := UITheme.hbox(10)
	var back := UITheme.button(Game.L("‹ 대시보드", "‹ Dashboard"))
	back.name = "StatsBack"
	back.pressed.connect(back_requested.emit)
	heading.add_child(back)
	heading.add_child(UITheme.bold(Game.L("업무 통계", "Mission statistics"), 18))
	add_child(heading)
	add_child(UITheme.wrap(Game.L(
		"진행 중인 업무를 포함한 게임 내 시간과 스킬 성장입니다. 실패한 로컬 테스트 실행과 CI 실행을 각각 한 번씩 셉니다.",
		"Totals include the active mission. Time follows the game clock. Each failed local test run or CI run counts once."), 12, UITheme.TEXT2))
	if report.untracked > 0:
		add_child(UITheme.wrap(Game.L("기록 시작 전에 완료한 업무 %d건은 합계에서 제외됩니다.", "%d missions completed before tracking are excluded from totals.") % report.untracked, 12, UITheme.WARN))
	_card(Game.L("기록 합계  ·  완료 %d건", "Recorded totals  ·  %d completed") % history.size(), report.totals, UITheme.ACCENT)
	if not report.active.is_empty():
		_card(Game.L("진행 중", "In progress"), report.active, UITheme.ACCENT)
	var nav := UITheme.hbox(8)
	nav.add_child(UITheme.bold(Game.L("완료 기록", "Completion history"), 16))
	nav.add_child(UITheme.spacer())
	if pages > 1:
		var newer := UITheme.button(Game.L("‹ 최신", "‹ Newer"))
		newer.name = "Newer"
		newer.disabled = page == 0
		newer.pressed.connect(page_requested.emit.bind(page - 1))
		nav.add_child(newer)
		nav.add_child(UITheme.label("%d / %d" % [page + 1, pages], 12, UITheme.TEXT2))
		var older := UITheme.button(Game.L("이전 ›", "Older ›"))
		older.name = "Older"
		older.disabled = page == pages - 1
		older.pressed.connect(page_requested.emit.bind(page + 1))
		nav.add_child(older)
	add_child(nav)
	if history.is_empty():
		add_child(UITheme.wrap(Game.L("아직 완료 기록이 없습니다.", "No completions recorded yet."), 13, UITheme.MUTED))
	for i in range(page * PAGE_SIZE, mini(history.size(), (page + 1) * PAGE_SIZE)):
		_card(Game.L("%d일차 완료", "Completed on day %d") % history[i].day, history[i], UITheme.OK)


func _card(title: String, row: Dictionary, color: Color) -> void:
	var card := UITheme.card_info(14, 10)
	var body := UITheme.vbox(5)
	card.add_child(body)
	if row.get("partial", false):
		title += Game.L("  ·  기록 시작 이후", "  ·  Since tracking began")
	body.add_child(UITheme.bold(title, 13, color))
	if row.has("id"):
		var m = Story.mission(row.id)
		body.add_child(UITheme.wrap("CH %d  ·  %s%s" % [m.chapter, m.issue + "  " if m.issue != "" else "", m.title_text()], 15))
	var growth := PackedStringArray()
	var total := 0
	for skill in Story.career.SKILLS:
		var gain := int(row.xp.get(skill, 0))
		if gain > 0:
			total += gain
			growth.append("%s +%d" % [Game.tx(Story.career.SKILLS[skill].name), gain])
	body.add_child(UITheme.wrap(Game.L(
		"%d분   ·   로컬 테스트 실패 %d회   ·   CI 실패 %d회   ·   XP +%d",
		"%d min   ·   Local test failures %d   ·   CI failures %d   ·   XP +%d") % [row.minutes, row.local, row.ci, total], 13))
	if not growth.is_empty():
		body.add_child(UITheme.wrap("   ·   ".join(growth), 12, UITheme.TEXT2))
	add_child(card)
