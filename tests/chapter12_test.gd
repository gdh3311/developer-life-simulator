extends Node

const Desktop := preload("res://scripts/desktop/desktop.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Docs := preload("res://scripts/apps/docs_app.gd")
var _checks := 0
var _failures := 0
var _profile := "prevent"
var _terminal: Control
var _ide: Control
var _desktop: Control
var _paused_days: Array[int] = []


func _ready() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	_checks += 1
	print("C12_CHECK: ", message, " = ", ok)
	if not ok:
		_failures += 1
		push_error(message)


func wait_until(predicate: Callable, label: String, seconds := 60.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000)
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	var ok := bool(predicate.call())
	check(ok, label)
	return ok


func active(id: String) -> bool:
	return Story.active != null and Story.active.id == id and Story.status(id) == "active" and Story.active.data().get("_intro_complete", false)


func command(line: String) -> void:
	await _terminal._execute(_terminal.tokenize(line))


func edit(path: String, content: String) -> void:
	_ide.open_file(path)
	_ide._code.text = content
	_ide.save()
	await get_tree().create_timer(0.1, true, false, true).timeout


func _run() -> void:
	if not String(ProjectSettings.get_setting("application/config/name")).begins_with("codien-gameplay-qa-"):
		get_tree().quit(2)
		return
	var args := OS.get_cmdline_user_args()
	if "--profile" in args:
		_profile = args[args.find("--profile") + 1]
	Game.lang = "en" if _profile == "recover" else "ko"
	Engine.time_scale = 8.0
	get_tree().root.size = Vector2i(1280, 720)
	get_tree().root.content_scale_size = Vector2i(1280, 720)
	Game.reset_state()
	Story.content_paused.connect(func() -> void: _paused_days.append(Game.day()))
	Story.evidence = Story.Evidence.new()
	Story.npc_prs = Story.NpcPrs.new()
	check((await Workspace.prepare()).get("ok", false), "mounted isolated real Git workspace")
	_terminal = preload("res://scripts/desktop/terminal_app.gd").new()
	_ide = preload("res://scripts/desktop/ide_app.gd").new()
	add_child(_terminal)
	add_child(_ide)
	_terminal.visible = false
	_ide.visible = false
	await command('git config user.name "Chapter Twelve"')
	await command("git config user.email twelve@example.invalid")
	await _play()
	finish()


func _ship(branch: String, title: String) -> Dictionary:
	await command("git add .")
	await command('git commit -m "%s"' % title)
	await command("git push")
	var opened := await CodeHub.open_pr(branch, title, "Scope and verification described; tests included.")
	check(opened.get("ok", false), "opened PR " + branch)
	return opened.get("pr", {})


func finish() -> void:
	print("CHAPTER12_QA: %d checks, %d failures" % [_checks, _failures])
	await get_tree().create_timer(0.1, true, false, true).timeout
	Sfx.stop_all()
	for player in Sfx._players + [Sfx._featured] + Sfx._score_players.values():
		player.stream = null
	await get_tree().create_timer(0.3, true, false, true).timeout
	get_tree().quit(0 if _failures == 0 else 1)

const SOLUTION := """export type Row = {orderId?: string; paymentId?: string};

export function lookup(row: Row): string | null {
  return row.orderId || null;
}
"""
## Passes the public test but keeps an empty orderId as "" instead of null: the hidden CI catches it.
const NAIVE := """export type Row = {orderId?: string; paymentId?: string};

export function lookup(row: Row): string | null {
  return row.orderId ?? null;
}
"""


func _submit(picks: Dictionary) -> Array:
	return Story.active.submit_form(Story.active.id, picks)


func _click(action: String) -> void:
	await get_tree().process_frame
	var buttons: Array = _desktop.find_children("Cutover_" + action, "Button", true, false).filter(func(b: Button) -> bool: return not b.is_queued_for_deletion())
	check(not buttons.is_empty(), "console button " + action)
	if not buttons.is_empty():
		buttons[0].pressed.emit()
	await get_tree().process_frame


func _next(day: int, next: String) -> bool:
	if not await wait_until(func() -> bool: return Game.state.day_done, "day %d done" % day):
		return false
	Game._save()
	check(Game.load_game(), "reload end of day %d" % day)
	await Story.resume()
	_desktop._show_day_summary()
	check(not _desktop._chapter_done and not _desktop._content_done, "normal workday transition")
	_desktop._on_next_day()
	return await wait_until(func() -> bool: return active(next), "starts " + next)


func _setup() -> bool:
	var recover := _profile == "recover"
	Game.state.player_name = "Chapter Twelve"
	Game.state.rank = 3
	for m in Story.missions():
		if m.chapter <= 11:
			Game.state.story[m.id] = {"status": "done", "obj": {}, "data": {}}
	Game.state.day = 33
	Game.state.day_done = true
	Game.state.flags.employer = "brightloop" if recover else "nexora"
	Game.state.flags.c11 = {"outcome": "phased" if recover else "complete"}
	Game._save()
	check(Game.load_game(), "finished chapter 11 save")
	_desktop = Desktop.new()
	_desktop.theme = UITheme.build()
	_desktop.size = Vector2(1280, 720)
	add_child(_desktop)
	_desktop._boot.visible = false
	await Story.resume()
	Story.evidence.set_grade("career_focus", "technical" if recover else "lead", "c07_08")
	Story.evidence.set_grade("atlas_outcome", "phased" if recover else "complete", "c11_05")
	Story.evidence.set_grade("handoff_quality", "documented" if recover else "rehearsed", "c11_07")
	Story.evidence.set_grade("shared_ownership", "verified", "c11_06")
	Story.evidence.set_grade("ledger_evidence", "sampled" if recover else "reconciled", "c10_05")
	Story.evidence.set_grade("idempotency_evidence", "missing" if recover else "concurrent", "c10_03")
	Story.evidence.set_grade("mentoring_evidence", "explained", "c07_07")
	check(Story.can_continue_chapter(), "chapter 11 continues into chapter 12")
	_desktop._show_day_summary()
	_desktop._on_next_day()
	var buttons: Array = _desktop._overlay.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.contains("12"))
	check(buttons.size() == 1, "start chapter 12 button")
	if buttons.is_empty():
		return false
	buttons[0].pressed.emit()
	if not await wait_until(func() -> bool: return active("c12_01"), "M01 begins"):
		return false
	check(Game.day() == 34 and Game.chapter() == 12, "day 34, chapter 12")
	return true


func _play() -> void:
	if not await _setup():
		return
	if await _day34() and await _day35():
		await _ending()


func _day34() -> bool:
	var recover := _profile == "recover"
	var outcome := "phased" if recover else "complete"
	check(_submit({"state": outcome, "retry": "auto"}).size() == 1, "M01: leaving retries to automation is returned")
	check(_submit({"state": "restored", "retry": "listed"}).size() == 1, "M01: the state must match the dashboard")
	check(_submit({"state": outcome, "retry": "listed"}).is_empty(), "M01: Monday's state posted")
	if not await wait_until(func() -> bool: return active("c12_02"), "M02 begins"):
		return false
	check(Story.active.has_objective("publish") == recover, "M02: a keep plan only while sellers remain on the old system")
	await command("git switch main")
	await command("git pull")
	check(FileAccess.file_exists(Workspace.resolve("src/refunds/lookup.ts")) and FileAccess.file_exists(Workspace.resolve("tests/refund_characterization.test.ts")), "M02: lookup and the characterization tests are on main")
	await command("git switch -c chore/retire-legacy-17")
	await edit("src/refunds/lookup.ts", NAIVE if recover else SOLUTION)
	await command("npm test")
	check(Story.active.is_done("tests"), "M02: public tests pass")
	if recover:
		check(_submit({"keep": "archive"}).size() == 1, "M02: the keep plan waits for the merge")
	var pr := await _ship("chore/retire-legacy-17", "chore(refunds): retire the LEGACY-17 lookup")
	if pr.is_empty():
		return false
	if recover:
		if not await wait_until(func() -> bool: return pr.ci.state == "fail", "M02: hidden CI catches the empty order ID"):
			return false
		await edit("src/refunds/lookup.ts", SOLUTION)
		await command("git add .")
		await command('git commit -m "fix: an empty order ID is null"')
		await command("git push")
	if not await wait_until(func() -> bool: return pr.state == "merged", "M02: merged", 90):
		return false
	if recover:
		await get_tree().create_timer(0.5).timeout
		check(Story.status("c12_02") == "active", "M02: still open until the keep plan")
		check(_submit({"keep": "drop"}).size() == 1, "M02: deleting the old lookup the same day is returned")
		check(_submit({"keep": "archive"}).is_empty(), "M02: keep plan posted")
	if not await wait_until(func() -> bool: return active("c12_03"), "M03 begins"):
		return false
	_desktop.open_resource("docs", "")
	var gaps: Array = Story.active.missing()
	check(gaps.size() == (2 if recover else 1), "M03: missing lines follow handoff quality")
	await _click("rehearse")
	check(String(Story.active.data().get("stopped", "")) == "contact", "M03: Jiwoo stops at the stale contact order")
	check(not Story.active.operate("fix_retry"), "M03: a line Jiwoo didn't stop at can't be fixed blind")
	await _click("fix_contact")
	await _click("rehearse")
	if recover:
		check(String(Story.active.data().get("stopped", "")) == "retry", "M03: then at the reprocess command")
		await _click("fix_retry")
		await _click("rehearse")
	check(Story.status("c12_03") == "done" and Story.evidence.grade("handoff_quality") == "rehearsed", "M03: runbook rehearsed")
	return await _next(34, "c12_04")


func _day35() -> bool:
	var recover := _profile == "recover"
	check(_submit({"path": "small", "when": "handover"}).size() == 1, "M04: no side product yet, so that offer is returned")
	check(_submit({"path": "lead", "when": "now"}).size() == 1, "M04: starting next week is returned")
	check(_submit({"path": "move" if recover else "lead", "when": "handover"}).is_empty(), "M04: a path chosen")
	if not await wait_until(func() -> bool: return active("c12_05"), "M05 begins"):
		return false
	if not await wait_until(func() -> bool: return int(Story.active.data().get("pr", 0)) > 0, "M05: Bom opens a PR", 60):
		return false
	var pr := CodeHub.get_pr(int(Story.active.data().pr))
	check(pr.author == "bom" and pr.flags.get("first_pr", false), "M05: Bom's first PR")
	if recover:
		CodeHub.submit_comments(int(pr.id), "concern", [], "")
		check(await wait_until(func() -> bool: return pr.flags.get("needs_my_comment", false), "M05: Bom asks which part"), "M05: a correct PR comes back to me")
	CodeHub.submit_comments(int(pr.id), "lgtm", [], "")
	if not await wait_until(func() -> bool: return pr.state == "merged", "M05: approved and merged", 90):
		return false
	check(String(pr.review.by) == CodeHub.ME, "M05: I approved it, as Daniel did on day one")
	if not await wait_until(func() -> bool: return active("c12_06"), "M06 begins"):
		return false
	var gifts: Array = Story.active.gift_options().map(func(o: Array) -> String: return o[0])
	check("note" in gifts, "M06: a handwritten note is always there to give")
	check(not _submit({"gift": "note"}).is_empty(), "M06: someone has to receive it")
	check(_submit({"gift": "note", "to": "bom" if recover else "jiwoo"}).is_empty(), "M06: a gift left")
	return await wait_until(func() -> bool: return Story.status("c12_06") == "done" and Game.state.day_done, "day 35 ends", 90)


func _ending() -> void:
	var recover := _profile == "recover"
	check(Story.chapter_missions(12).size() == 6 and Story.chapter_missions(12).all(func(m) -> bool: return Story.status(m.id) == "done"), "all six chapter 12 tasks are done")
	check(_paused_days.is_empty(), "no content pause")
	Game._save()
	check(Game.load_game(), "the finished chapter 12 save loads")
	await Story.resume()
	_desktop._show_day_summary()
	check(_desktop._chapter_done, "day 35 ends the chapter")
	check(not Story.can_continue_chapter(), "chapter 12 is the last chapter")
	_desktop._on_next_day()
	await get_tree().process_frame
	var view: Node = _desktop._overlay.find_child("EpilogueView", true, false) if _desktop._overlay != null else null
	check(view != null, "the last chapter opens the ending")
	if view == null:
		return
	var ending: Dictionary = view.get("ending")
	check(not ending.provisional, "the ending is final, not provisional")
	var career := "technical_here" if recover else "lead_here"
	check(ending.career == career, "career scene follows the fourth-year talk (%s)" % career)
	check(String(Game.tx(ending.desk)).contains(Game.npc_name("bom" if recover else "jiwoo")), "the desk line names who got the gift")
	check(view.find_child("LastLook", true, false) != null and view.find_child("MonitorOff", true, false) != null, "the last image: the monitor off")
	check(view.find_child("Credits", true, false) != null, "credits")
