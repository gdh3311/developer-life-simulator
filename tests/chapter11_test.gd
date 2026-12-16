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
	print("C11_CHECK: ", message, " = ", ok)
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
	await command('git config user.name "Chapter Eleven"')
	await command("git config user.email eleven@example.invalid")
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
	print("CHAPTER11_QA: %d checks, %d failures" % [_checks, _failures])
	await get_tree().create_timer(0.1, true, false, true).timeout
	Sfx.stop_all()
	for player in Sfx._players + [Sfx._featured] + Sfx._score_players.values():
		player.stream = null
	await get_tree().create_timer(0.3, true, false, true).timeout
	get_tree().quit(0 if _failures == 0 else 1)

const SOLUTION := """import { replay, type Entry } from './replay.ts';

type Delivery = Entry & { shopId: string; requestKey: string; orderId: string };
export function reconcile(rows: Delivery[]) {
  return replay(rows.map((r) => {
    const orderId = r.orderId === 'LEGACY-17' ? 'O17' : r.orderId;
    return { ...r, orderId, eventId: JSON.stringify([r.shopId, orderId, r.requestKey.trim()]) };
  }));
}
"""
const NAIVE := """import { replay, type Entry } from './replay.ts';

type Delivery = Entry & { shopId: string; requestKey: string; orderId: string };
export function reconcile(rows: Delivery[]) {
  return replay(rows.map((r) => {
    const orderId = r.orderId === 'LEGACY-17' ? 'O17' : r.orderId;
    return { ...r, orderId, eventId: r.shopId + ':' + orderId + ':' + r.requestKey };
  }));
}
"""
const KEYS := ["idempotency_evidence", "log_contract", "ledger_evidence"]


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
	Game.state.player_name = "Chapter Eleven"
	Game.state.rank = 2
	for m in Story.missions():
		if m.chapter <= 10:
			Game.state.story[m.id] = {"status": "done", "obj": {}, "data": {}}
	Game.state.day = 30
	Game.state.day_done = true
	Game.state.flags.employer = "brightloop" if recover else "nexora"
	var risks := {}
	for key in KEYS:
		risks[key] = {"owner": "mina", "criterion": "-", "criterion_en": "-", "grade": "", "automatic": not recover, "needs_check": recover}
	Game.state.flags.c10_mosaic = {"employer": "Brightloop" if recover else "NEXORA", "role": "receiver" if recover else "source",
		"focus": "technical" if recover else "lead", "risks": risks, "extra_checks": KEYS.duplicate() if recover else [],
		"signatures": {"NEXORA": "mina", "Brightloop": "raon"}, "tools": "manual" if recover else "all", "claim": "green" if recover else "qualified"}
	Game._save()
	check(Game.load_game(), "finished chapter 10 save")
	_desktop = Desktop.new()
	_desktop.theme = UITheme.build()
	_desktop.size = Vector2(1280, 720)
	add_child(_desktop)
	_desktop._boot.visible = false
	await Story.resume()
	# Grades after resume so backfill rules don't overwrite the profile.
	Story.evidence.set_grade("career_focus", "technical" if recover else "lead", "c07_08")
	Story.evidence.set_grade("idempotency_evidence", "missing" if recover else "concurrent", "c10_03")
	Story.evidence.set_grade("log_contract", "unsafe" if recover else "verified", "c10_04")
	Story.evidence.set_grade("ledger_evidence", "sampled" if recover else "reconciled", "c10_05")
	Story.evidence.set_grade("mentoring_evidence", "explained" if recover else "independent", "c07_07")
	Story.evidence.set_grade("handoff_quality", "documented", "c09_05")
	check(Story.can_continue_chapter(), "chapter 10 continues into chapter 11")
	_desktop._show_day_summary()
	_desktop._on_next_day()
	var buttons: Array = _desktop._overlay.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.contains("11"))
	check(buttons.size() == 1, "start chapter 11 button")
	if buttons.is_empty():
		return false
	buttons[0].pressed.emit()
	if not await wait_until(func() -> bool: return active("c11_01"), "M01 begins"):
		return false
	check(Game.day() == 31 and Game.chapter() == 11, "day 31, chapter 11")
	return true


func _play() -> void:
	if not await _setup():
		return
	if await _day31() and await _day32() and await _day33():
		await _ending()


func _day31() -> bool:
	var recover := _profile == "recover"
	check(_submit({"window": "sale", "first": "biggest"}).size() == 2, "M01: the sale's last day and the busiest seller are returned")
	check(_submit({"window": "later" if recover else "after", "first": "small"}).is_empty(), "M01: a window is chosen (postponing is fine)")
	if not await wait_until(func() -> bool: return active("c11_02"), "M02 begins"):
		return false
	_desktop.open_resource("docs", "")
	if recover:
		await _click("move")
		check(not Story.active.data().run.steps.has("move"), "M02: moving before freezing writes is refused")
		await _click("freeze")
		await _click("move")
		await _click("verify")
		check(not Story.active.data().run.steps.has("verify"), "M02: manual ledger needs three samples first")
		for i in 3:
			await _click("sample")
		await _click("verify")
	else:
		await _click("freeze")
		await _click("move")
		check(_desktop.find_children("Cutover_sample", "Button", true, false).is_empty(), "M02: no manual samples with the prepared ledger tool")
		await _click("verify")
	await _click("open")
	check(Story.status("c11_02") == "done" and Game.state.flags.c11.first.auto == (not recover), "M02: first seller moved (%s)" % ("manual" if recover else "automatic"))
	if not await wait_until(func() -> bool: return active("c11_03"), "M03 begins"):
		return false
	await command("git switch main")
	await command("git pull")
	check(FileAccess.file_exists(Workspace.resolve("src/mosaic/atlas.ts")) and FileAccess.file_exists(Workspace.resolve("src/mosaic/replay.ts")), "M03: atlas.ts and a replay are on main")
	await command("git switch -c feat/atlas-legacy")
	await edit("src/mosaic/atlas.ts", NAIVE if recover else SOLUTION)
	await command("npm test")
	check(Story.active.is_done("tests"), "M03: public tests pass")
	var pr := await _ship("feat/atlas-legacy", "fix(atlas): fold late LEGACY-17 retries")
	if pr.is_empty():
		return false
	check(pr.reviewer == ("mina" if recover else "raon"), "M03: the partner reviews")
	if recover:
		if not await wait_until(func() -> bool: return pr.ci.state == "fail", "M03: hidden CI catches the boundary"):
			return false
		await edit("src/mosaic/atlas.ts", SOLUTION)
		await command("git add .")
		await command('git commit -m "fix: keep shop, order and key boundaries"')
		await command("git push")
	if not await wait_until(func() -> bool: return pr.state == "merged", "M03: merged", 90):
		return false
	return await _next(31, "c11_04")


func _day32() -> bool:
	var recover := _profile == "recover"
	_desktop.open_resource("docs", "")
	check(not _submit({"basis": "common", "record": "one", "focus": "diff" if recover else "desk"}).is_empty(), "M04: align before writing the record")
	await _click("align")
	if recover:
		check(_submit({"basis": "each", "record": "three", "focus": "eye"}).size() == 3, "M04: own times, three updates and eyeballing are returned")
	check(_submit({"basis": "common", "record": "one", "focus": "diff" if recover else "desk"}).is_empty(), "M04: one status record at 10:00 KST")
	if not await wait_until(func() -> bool: return active("c11_05"), "M05 begins"):
		return false
	_desktop.open_resource("docs", "")
	if recover:
		await _click("complete")
		check(not Story.active.is_done("decide"), "M05: can't decide with unknown numbers")
		var before := Game.minutes()
		for key in KEYS:
			await _click("check_" + key)
		check(Game.minutes() - before >= 120, "M05: overstated checks take longer by hand")
		check(Story.active.any_breach(), "M05: hand checks find problems")
		await _click("complete")
		check(not Story.active.is_done("decide"), "M05: continuing past the stop criteria is refused")
		await _click("phased")
	else:
		check(not Story.active.unknown(), "M05: every number is automatic")
		await _click("complete")
	var expected := "phased" if recover else "complete"
	check(Story.evidence.grade("atlas_outcome") == expected, "M05: atlas_outcome is %s" % expected)
	if not await wait_until(func() -> bool: return active("c11_06"), "M06 begins"):
		return false
	if recover:
		check(not _submit({"who": "me", "scope": "full"}).is_empty(), "M06: doing it all yourself is returned")
		check(_submit({"who": "jiwoo", "scope": "full"}).size() == 1, "M06: more than Jiwoo has done alone is returned")
		check(_submit({"who": "jiwoo", "scope": "sample"}).is_empty(), "M06: a sampled check with the method")
	else:
		check(_submit({"who": "jiwoo", "scope": "pair"}).size() == 1, "M06: pairing when Jiwoo can work alone is returned")
		check(_submit({"who": "jiwoo", "scope": "full"}).is_empty(), "M06: Jiwoo checks the rest alone")
	check(Story.evidence.grade("mentoring_evidence") == "independent", "M06: mentoring is independent")
	return await _next(32, "c11_07")


func _day33() -> bool:
	var recover := _profile == "recover"
	var outcome := "phased" if recover else "complete"
	if recover:
		check(_submit({"state": "complete", "stop": "call", "open": "none"}).size() == 2, "M07: calling me and no open items are returned")
		check(_submit({"state": "complete", "stop": "criteria", "open": "listed"}).size() == 1, "M07: the state must match the decision")
	check(_submit({"state": outcome, "stop": "criteria", "open": "listed"}).is_empty(), "M07: handover posted")
	check(Story.evidence.grade("handoff_quality") == ("documented" if recover else "rehearsed"), "M07: handoff quality")
	if not await wait_until(func() -> bool: return active("c11_08"), "M08 begins"):
		return false
	check(_submit({"declare": outcome, "impact": "none"}).size() == 1, "M08: 'no customer impact' is returned")
	check(_submit({"declare": outcome, "impact": "listed"}).is_empty(), "M08: the last notice")
	return await wait_until(func() -> bool: return Story.status("c11_08") == "done" and Game.state.day_done, "day 33 ends", 90)


func _ending() -> void:
	check(Story.chapter_missions(11).size() == 8 and Story.chapter_missions(11).all(func(m) -> bool: return Story.status(m.id) == "done"), "all eight chapter 11 tasks are done")
	check(_paused_days.is_empty(), "no content pause")
	Game._save()
	check(Game.load_game(), "the finished chapter 11 save loads")
	await Story.resume()
	_desktop._show_day_summary()
	check(_desktop._chapter_done, "day 33 ends the chapter")
	_desktop._on_next_day()
	await get_tree().process_frame
	var texts: Array = _desktop._overlay.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check(texts.any(func(s: String) -> bool: return s.contains("CHAPTER 11")), "chapter 11 has its own ending screen")
	check(_desktop._overlay.find_child("ServiceGraph", true, false) != null, "the service graph is on the ending")
	var next_chapter := Story.can_continue_chapter()
	check(next_chapter == (_desktop._overlay.find_child("EpilogueButton", true, false) == null), "the ending offers chapter 12 or the ending so far")
