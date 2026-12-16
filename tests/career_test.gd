extends Node
## Career layer: XP from real events, level-ups, perk effects, daily goals, day grade,
## achievements, save/load, and the redesigned day summary + Dashboard panel.

const Desktop := preload("res://scripts/desktop/desktop.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Dashboard := preload("res://scripts/apps/dashboard_app.gd")
const TaskBoard := preload("res://scripts/apps/tasks_app.gd")
const Stats := preload("res://scripts/story/mission_stats.gd")
var _checks := 0
var _failures := 0


func _ready() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	_checks += 1
	print("CAREER_CHECK: ", label, " = ", ok)
	if not ok:
		_failures += 1
		push_error(label)


func capture(name: String) -> void:
	if "--screenshots" in OS.get_cmdline_user_args():
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		check(get_viewport().get_texture().get_image().save_png(OS.get_environment("CODIEN_QA_OUTPUT").path_join(name + ".png")) == OK, "captured " + name)


func pause(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func c() -> RefCounted:
	return Story.career


func _run() -> void:
	if not String(ProjectSettings.get_setting("application/config/name")).begins_with("codien-gameplay-qa-"):
		get_tree().quit(2)
		return
	Game.lang = "ko"
	Game.reset_state()
	Game.state["player_name"] = "Career Tester"
	check(c().goals() == ["no_main", "explain_pr", "social"], "day one offers goals that fit onboarding")
	c().st()["goals"] = ["repro_first", "ci_catch", "social"]
	c().st()["goals_done"] = ["repro_first"]
	check(c().goals() == ["repro_first", "no_main", "social"], "an in-progress save keeps rewards and replaces unsupported goals")
	Game.state["day"] = 5
	Game.state["rank"] = 1
	get_tree().root.content_scale_size = Vector2i(1080, 740)
	get_tree().root.size = Vector2i(1080, 740)

	# Goals for a code day include a code goal and are deterministic.
	var picked: Array = c().goals()
	check(picked.size() == 3 and picked.any(func(id: String) -> bool: return c().GOALS[id]["kind"] == "code"), "a code day gets three goals including a code goal")
	c().st()["day"] = -1
	check(c().goals() == picked, "the same player and day get the same goals")

	# XP from real events.
	Game.emit_event("tests", {"ok": true})
	check(c().xp("testing") == 4 and int(c().st()["xp_today"]["testing"]) == 4, "passing tests grows Testing")
	for i in 5:
		Game.emit_event("tests", {"ok": true})
	check(c().xp("testing") == 12, "rerunning tests over and over doesn't farm XP (3 runs a day count)")
	Game.state["stats"]["commits"] = 40
	Game.emit_event("git_committed", {"branch": "x"})
	check(c().xp("craft") == 0, "commits alone earn no XP")
	Game.state["stats"]["commits"] = 0
	Game.emit_event("choice", {"key": "x", "option": "y"})
	check(c().xp("collab") == 2 and int(Game.state["stats_today"].get("choices", 0)) == 1, "answering a teammate grows Collaboration")
	var ups := [0]
	var watch := func(kind: String, _d: Dictionary) -> void:
		if kind == "skill_up":
			ups[0] += 1
	Game.event.connect(watch)
	c().gain("testing", 30)
	check(c().level("testing") == 2 and ups[0] == 1, "crossing a threshold levels up once")
	Game.event.disconnect(watch)

	# Perks change real numbers.
	Game.state["rel"]["mina"]["close"] = 50
	Game.relate("mina", {"close": 10})
	var plain: int = Game.rel("mina", "close") - 50
	Game.state["rel"]["mina"]["close"] = 50
	c().gain("collab", 60)
	Game.relate("mina", {"close": 10})
	check(Game.rel("mina", "close") - 50 == plain + 1, "Collaboration Lv2 adds +1 to trust gains")
	Game.state["condition"] = 80
	Game.advance(80)
	var drain_plain: int = 80 - Game.condition()
	Game.state["condition"] = 80
	c().gain("ops", 60)
	Game.advance(80)
	check(80 - Game.condition() < drain_plain, "Operations Lv2 drains less energy")
	check(Game.ai_daily_tokens() == Game.AI_DAILY_TOKENS, "AI tokens start at the normal limit")
	c().gain("debug", 120)
	check(Game.ai_daily_tokens() == roundi(Game.AI_DAILY_TOKENS * 1.25), "Debugging Lv3 raises the daily AI tokens")
	c().gain("craft", 120)
	Game.state["day_done"] = true
	var before: int = Game.money()
	Game.claim_salary()
	check(Game.money() - before == roundi(Game.SALARY[1] * 1.1), "Product Lv3 pays 10% more")
	Game.state["day_done"] = false

	# Goals: live status, reward once, failure.
	c().st()["goals"] = ["repro_first", "social", "no_slack"]
	c().st()["goals_done"] = []
	check(c().goal_status("repro_first") == "open" and c().goal_status("no_slack") == "open", "goals start open")
	var money: int = Game.money()
	Game.emit_event("tests", {"ok": true})
	check(c().goal_status("repro_first") == "open", "passing tests alone isn't reproducing a failure")
	Game.emit_event("tests", {"ok": false})
	Game.emit_event("tests", {"ok": true})
	Game.emit_event("choice", {"key": "a", "option": "b"})
	check(c().goal_status("repro_first") == "done" and c().goal_status("social") == "done", "seeing the failure, then fixing it, completes the goal")
	check(Game.money() == money + 2 * c().GOAL_REWARD, "each goal pays once")
	Game.emit_event("choice", {"key": "a", "option": "b"})
	check(Game.money() == money + 2 * c().GOAL_REWARD, "a finished goal doesn't pay twice")

	# The day summary with the grade (before the day closes the slack goal is still open).
	var desktop := Desktop.new()
	desktop.theme = UITheme.build()
	desktop.size = Vector2(1080, 740)
	add_child(desktop)
	desktop._boot.hide()
	Game.state["day_done"] = true
	c().finish_day()
	check(c().grade(5) == "S" and c().unlocked("perfect_day"), "three goals and nothing caught make an S and an achievement")
	check(not c().GOALS.has("ci_clean") and not c().GOALS.has("tests3") and not c().GOALS.has("no_hints"), "no goal rewards counting runs or never failing")
	for toast in desktop._toasts.get_children():
		toast.hide()
	desktop._show_day_summary()
	await pause(0.8)
	check(desktop._overlay != null, "the day summary opens")
	await capture("career_day_summary")
	desktop._overlay.queue_free()
	desktop._overlay = null

	# A bad day.
	Game.state["day"] = 6
	Game.state["day_done"] = false
	Game.state["stats_today"] = {}
	c().st()["day"] = -1
	c().goals()
	c().st()["goals"] = ["no_slack", "energy", "social"]
	Game.inc_stat("caught_slacking")
	Game.emit_event("caught", {})
	check(c().goal_status("no_slack") == "failed", "getting caught fails the slack goal")
	Game.state["condition"] = 20
	Game.state["day_done"] = true
	c().finish_day()
	check(c().grade(6) == "C" and c().unlocked("caught"), "a rough day is a C, and getting caught is remembered")

	# Achievements from stats.
	Game.state["stats"]["commits"] = 1
	Game.emit_event("git_committed", {"branch": "feature/x"})
	check(c().unlocked("first_commit"), "the first commit unlocks its achievement")

	# Dashboard panel.
	var dash := Dashboard.new()
	dash.theme = UITheme.build()
	var panel: Control = preload("res://scripts/apps/career_panel.gd").dashboard()
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = UITheme.BG0
	bg.size = Vector2(1080, 740)
	layer.add_child(bg)
	panel.theme = UITheme.build()
	panel.position = Vector2(20, 20)
	panel.size = Vector2(1040, 0)
	layer.add_child(panel)
	await pause(0.2)
	check(panel.find_children("*", "PanelContainer", true, false).size() >= c().ACHIEVEMENTS.size(), "the trophy shelf shows every achievement")
	await capture("career_dashboard")
	layer.queue_free()
	dash.free()

	# Save and load.
	DirAccess.make_dir_recursive_absolute("user://sandbox")
	Game._save()
	var xp_before: int = c().xp("testing")
	Game.state["career"] = {}
	check(Game.load_game() and c().xp("testing") == xp_before and c().grade(5) == "S", "career progress survives save and load")

	await _test_task_filters()
	await _test_mission_stats()
	Sfx.stop_all()
	await pause(0.12)
	print("CAREER_QA: %d checks, %d failures" % [_checks, _failures])
	get_tree().quit(0 if _failures == 0 else 1)


func _test_mission_stats() -> void:
	Game.reset_state()
	Game.state_reset.emit()
	c().gain("craft", 10)
	Game.inc_stat("ci_fail", 3)
	Story.start_new()
	Story.active.data()["_intro_complete"] = true
	Workspace.tests_finished.emit({"ok": false, "failed": 3})
	Game.emit_event("tests", {"ok": false, "failed": 3})
	Workspace.tests_finished.emit({"ok": true, "passed": 3})
	Game.inc_stat("ci_fail")
	Game.emit_event("ci", {"pr": 42, "ok": false})
	c().gain("craft", 7)
	var row: Dictionary = Stats.summary().active
	check(row.minutes == 10 and row.local == 1 and row.ci == 1, "two local runs, one failed run with three cases and one new CI failure")
	check(row.xp.craft == 7 and row.xp.testing == c().xp("testing"), "mission XP uses actual gains and excludes earlier XP")
	check(Game._save() and Game.load_game(), "active mission stats save and load")
	Story.resume()
	Game.emit_event("ci", {"pr": 42, "ok": false})
	Game.advance(8)
	Workspace.tests_finished.emit({"ok": false, "failed": 1})
	row = Stats.summary().active
	check(row.minutes == 23 and row.local == 2 and row.ci == 1 and not row.partial, "resume preserves baseline and ignores restored CI")
	Story.finish_mission(Story.active)
	Story.finish_mission(Story.active)
	Game.advance(4)
	c().gain("craft", 9)
	check(Game._save() and Game.load_game(), "finished mission stats save and load")
	var report := Stats.summary()
	check(report.active.is_empty() and report.history.size() == 1 and report.totals.minutes == 23 and report.totals.xp.craft == 7, "one frozen completion excludes later time and XP")
	Game.state.story.d1_01.erase("metrics")
	Game.state.story.d1_02 = {"status": "active", "obj": {}, "data": {"_intro_complete": true}}
	Story.resume()
	report = Stats.summary()
	check(report.untracked == 1 and report.history.is_empty() and report.active.partial and report.totals.minutes == 0 and report.totals.xp.craft == 0, "legacy save starts tracking now without invented stats")
	Game.advance(6)
	c().gain("craft", 5)
	for i in range(2, 8):
		var id: String = Story.missions()[i].id
		Game.state.story[id] = {"status": "done", "metrics": row.duplicate(true)}
		Game.state.story[id].metrics.day = i
	report = Stats.summary()
	check(report.totals.minutes == 144 and report.totals.local == 12 and report.totals.ci == 6 and report.totals.xp.craft == 47, "totals combine active and recorded completions")
	for lang in ["ko", "en"]:
		Game.lang = lang
		var dash := Dashboard.new()
		dash.theme = UITheme.build()
		dash.size = Vector2(880, 500)
		add_child(dash)
		dash.find_child("OpenMissionStats", true, false).pressed.emit()
		await get_tree().process_frame
		check(_has_label(dash, Game.L("업무 통계", "Mission statistics")) and _has_label(dash, Game.L("진행 중  ·  기록 시작 이후", "In progress  ·  Since tracking began")) and dash.size.x <= 880, lang + " localized stats and partial mission fit Dashboard")
		check(_has_label(dash, Game.L("7일차 완료", "Completed on day 7")), lang + " newest completions first")
		check(_has_label(dash, Game.L("6분   ·   로컬 테스트 실패 0회   ·   CI 실패 0회   ·   XP +5", "6 min   ·   Local test failures 0   ·   CI failures 0   ·   XP +5")) and _has_label(dash, Game.L("제품 +5", "Product +5")), lang + " displays separate failures, minutes and skill gain")
		dash.find_child("Older", true, false).pressed.emit()
		check(_has_label(dash, Game.L("2일차 완료", "Completed on day 2")), lang + " older results accessible")
		dash.find_child("Newer", true, false).pressed.emit()
		dash.find_child("StatsBack", true, false).pressed.emit()
		check(dash.find_child("OpenMissionStats", true, false) != null, lang + " returns to Dashboard")
		dash.free()
	# Chapter 6 registers after Chapter 7, while both Chapter 7 missions share day 19.
	for id in ["c06_04", "c07_01", "c07_02"]:
		Game.state.story[id] = {"status": "done", "metrics": row.duplicate(true)}
		Game.state.story[id].metrics.day = Story.mission(id).day
	var recent: Array = Stats.summary().history.slice(0, 3)
	check(recent.map(func(entry: Dictionary) -> String: return entry.id) == ["c07_02", "c07_01", "c06_04"], "history sorts by completion day then reverse mission order within the day")
	Game.reset_state()
	Game.state_reset.emit()
	report = Stats.summary()
	check(report.history.is_empty() and report.active.is_empty() and report.totals.minutes == 0, "fresh game clears history")
	# Drain the tutorial intro and finish_mission timers after invalidating their missions.
	await pause(2.6)


func _has_label(root: Node, text: String) -> bool:
	for label in root.find_children("*", "Label", true, false):
		if label.text == text:
			return true
	return false


func _search_for(board: TaskBoard, query: String) -> void:
	board._search.text = query
	board._search.text_changed.emit(query)


func _test_task_filters() -> void:
	var original: Array = Game.state["issues"]
	var language := Game.lang
	for lang in ["ko", "en"]:
		Game.lang = lang
		Game.state["issues"] = [
			{"id": "QA-41", "title": Game.LL("주문 수정", "Fix orders"), "kind": "bug", "owner": "me", "status": "todo"},
			{"id": "QA-42", "title": Game.LL("주문 검토", "Review orders"), "kind": "review", "owner": "Mina", "status": "progress"},
			{"id": "QA-53", "title": Game.LL("결제", "Payment"), "kind": "feature", "owner": "나", "status": "todo"},
		]
		var before: Array = Game.state["issues"].duplicate(true)
		var board := TaskBoard.new()
		board.theme = UITheme.build()
		board.size = Vector2(880, 460)
		add_child(board)
		board._tabs.current_tab = 0
		await get_tree().process_frame
		await get_tree().process_frame
		check(board.size.x <= 880 and board._search.size.x >= 110, lang + " filters fit the board")
		check(board._mine.text == Game.L("내 업무만", "Mine only") and board._reset.text == Game.L("초기화", "Reset"), lang + " filter controls are localized")
		var current := board._current.get_child(0)
		_search_for(board, " a-4 ")
		check(board._count.text == Game.L("2/3건", "2 of 3") and not _has_label(board._board, "QA-53"), lang + " partial ID ignores case and outer spaces")
		_search_for(board, "ATuR")
		check(_has_label(board._board, "QA-53") and not _has_label(board._board, "QA-41"), lang + " partial kind matches")
		_search_for(board, "iNa")
		check(_has_label(board._board, "QA-42") and not _has_label(board._board, "QA-53"), lang + " partial owner matches")
		_search_for(board, Game.L("나", "ME"))
		check(_has_label(board._board, "QA-41") and _has_label(board._board, "QA-53"), lang + " both stored owners match the displayed name")
		var query := Game.L("주문", "OrDeR")
		_search_for(board, query)
		check(board._count.text == Game.L("2/3건", "2 of 3"), lang + " localized title matches")
		board._mine.button_pressed = true
		check(board._count.text == Game.L("1/3건", "1 of 3") and _has_label(board._board, "QA-41"), lang + " mine intersects with title search")
		check(_has_label(board._board.get_child(1), Game.L("일치 항목 없음", "No matches")) and _has_label(board._board.get_child(2), Game.L("비어 있음", "Empty")), lang + " filtered and empty columns differ")
		check(board._current.get_child(0) == current and Game.state["issues"] == before, lang + " filters leave current task and issue data alone")
		board._search.grab_focus()
		board._search.caret_column = 1
		Game.set_issue("QA-41", "done")
		await get_tree().process_frame
		check(board._search.has_focus() and board._search.caret_column == 1 and board._search.text == query and board._mine.button_pressed, lang + " live update preserves filters and caret")
		check(_has_label(board._board.get_child(2), "QA-41") and board._count.text == Game.L("1/3건", "1 of 3"), lang + " matching issue moves with status")
		board.open_product_tab("products")
		Game.issues_changed.emit()
		check(board._tabs.current_tab == 2, lang + " updates leave product work open")
		board._tabs.current_tab = 0
		board._reset.pressed.emit()
		check(board._search.text.is_empty() and not board._mine.button_pressed and board._count.text == Game.L("3/3건", "3 of 3"), lang + " reset restores all issues")
		board.free()
	Game.state["issues"] = original
	Game.lang = language
