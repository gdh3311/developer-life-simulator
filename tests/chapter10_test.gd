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
	print("C10_CHECK: ", message, " = ", ok)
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
	await command('git config user.name "Chapter Ten"')
	await command("git config user.email ten@example.invalid")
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
	print("CHAPTER10_QA: %d checks, %d failures" % [_checks, _failures])
	await get_tree().create_timer(0.1, true, false, true).timeout
	Sfx.stop_all()
	for player in Sfx._players + [Sfx._featured] + Sfx._score_players.values():
		player.stream = null
	await get_tree().create_timer(0.3, true, false, true).timeout
	get_tree().quit(0 if _failures == 0 else 1)

const SOLUTIONS := {
	"money": """export type Money = {currency:'USD'|'JPY'|'KRW';minor:number};
export function total(currency: Money['currency'], amounts: string[]): Money {
  const minor = amounts.reduce((sum, s) => {
    const [whole, fraction=''] = s.replace('-','').split('.');
    const digits = currency === 'USD' ? whole + fraction.padEnd(2,'0') : whole;
    return sum + (s.startsWith('-') ? -1 : 1) * Number(digits);
  }, 0);
  return {currency,minor};
}
""",
	"replay": """export function replay(events: any[]) {
  const unique = new Map();
  let lastReceived = 0;
  for (const e of events.slice().sort((a,b)=>Date.parse(a.receivedAt)-Date.parse(b.receivedAt))) {
    lastReceived = Date.parse(e.receivedAt);
    if (!unique.has(e.eventId)) unique.set(e.eventId,e);
  }
  let state = 'pending';
  for (const e of [...unique.values()].sort((a,b)=>Date.parse(a.happenedAt)-Date.parse(b.happenedAt) || a.kind.localeCompare(b.kind))) {
    if (state==='pending' && e.kind==='paid') state='paid';
    if (state==='paid' && e.kind==='refunded') state='refunded';
  }
  return {state,count:unique.size,lastReceived};
}
""",
	"exchange": """export function exchange(row:any, purpose:string, ageDays:number) {
  const {orderId,status,currency,minor} = row;
  if (purpose==='support') return ageDays>=7 ? null : {orderId,status};
  return ageDays>=30 ? null : {orderId,currency,minor};
}
"""
}
const NAIVE := {
	"money": """export function total(currency:string, amounts:string[]) {
  return {currency, minor: amounts.reduce((a,b)=>a+Number(b),0)*(currency==='USD'?100:1)};
}
""",
	"replay": """export function replay(events:any[]) {
  const sorted = events.slice().sort((a,b)=>Date.parse(a.happenedAt)-Date.parse(b.happenedAt));
  return {state:sorted.at(-1).kind,count:events.length,lastReceived:Math.max(...events.map(e=>Date.parse(e.receivedAt)))};
}
""",
	"exchange": """export function exchange(row:any,purpose:string,ageDays:number) {
  return ageDays>=30 ? null : purpose==='support' ? {orderId:row.orderId,status:row.status} : row;
}
"""
}


func _code_task(module: String) -> bool:
	var branch := "feat/mosaic-" + module
	var path := "src/mosaic/" + module + ".ts"
	await command("git switch main")
	await command("git pull")
	check(FileAccess.file_exists(Workspace.resolve(path)), "pulled " + path)
	await command("git switch -c " + branch)
	await edit(path, NAIVE[module] if _profile == "recover" else SOLUTIONS[module])
	await command("npm test")
	check(Story.active.is_done("tests"), module + " local tests")
	var pr := await _ship(branch, "feat(mosaic): implement " + module)
	if pr.is_empty():
		return false
	check(pr.reviewer == ("mina" if _profile == "recover" else "raon"), "partner reviews " + module)
	if _profile == "recover":
		if not await wait_until(func() -> bool: return pr.ci.state == "fail", "hidden CI catches naive " + module):
			return false
		await edit(path, SOLUTIONS[module])
		await command("git add .")
		await command('git commit -m "fix: cover boundary cases"')
		await command("git push")
	return await wait_until(func() -> bool: return pr.state == "merged", module + " merged", 90)


func _submit(picks: Dictionary) -> Array:
	return Story.active.submit_form(Story.active.id, picks)


func _click(action: String) -> void:
	await get_tree().process_frame
	var button := _desktop.find_child("Mosaic_" + action, true, false) as Button
	check(button != null, "console button " + action)
	if button:
		button.pressed.emit()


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


func _play() -> void:
	var recover := _profile == "recover"
	Game.state.player_name = "Chapter Ten"
	Game.state.rank = 2
	for m in Story.missions():
		if m.chapter <= 9:
			Game.state.story[m.id] = {"status": "done", "obj": {}, "data": {}}
	Game.state.day = 27
	Game.state.day_done = true
	Game.state.flags.employer = "brightloop" if recover else "nexora"
	if recover:
		Game.state.rel.sophie.close = 40
	Story.evidence.set_grade("career_focus", "technical" if recover else "lead", "c07_08")
	Game._save()
	check(Game.load_game(), "finished chapter 9 save")
	_desktop = Desktop.new()
	_desktop.theme = UITheme.build()
	_desktop.size = Vector2(1280, 720)
	add_child(_desktop)
	_desktop._boot.visible = false
	await Story.resume()
	check(Story.can_continue_chapter(), "chapter 9 continues")
	if recover:
		Story.evidence.set_grade("idempotency_evidence", "missing", "c09_08")
		Story.evidence.set_grade("ledger_evidence", "untracked", "c09_08")
		Story.evidence.set_grade("log_contract", "unsafe", "c09_08")
	_desktop._show_day_summary()
	_desktop._on_next_day()
	var buttons: Array = _desktop._overlay.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.contains("10"))
	check(buttons.size() == 1, "start chapter 10 button")
	if buttons.is_empty():
		return
	buttons[0].pressed.emit()
	if not await wait_until(func() -> bool: return active("c10_01"), "M01 begins"):
		return
	check(Game.day() == 28 and Game.chapter() == 10 and Game.date_text().contains(Game.L("서른한 번째 달", "Month thirty-one")), "day 28, month 31")
	check(_submit({"key":"new","check":"count","scope":"internal"} if recover else {"key":"decimal","check":"arrival","scope":"all"}).size() == 3, "three missing partner constraints")
	check(_submit({"key":"alias","check":"zero","scope":"visible"} if recover else {"key":"minor","check":"event","scope":"minimal"}).is_empty(), "joint contract")
	check(Game.state.flags.c10_mosaic.role == ("receiver" if recover else "source"), "employer role")
	if not await wait_until(func() -> bool: return active("c10_02"), "M02 begins") or not await _code_task("money"):
		return
	if not await wait_until(func() -> bool: return active("c10_03"), "M03 begins") or not await _code_task("replay"):
		return
	_desktop.open_resource("docs", "")
	await _click("arrival")
	check(not Story.active.is_done("timeline"), "reject arrival order")
	await _click("event")
	if not await _next(28,"c10_04") or not await _code_task("exchange"):
		return
	if not await wait_until(func() -> bool: return active("c10_05"), "M05 begins"):
		return
	_desktop.open_resource("docs", "")
	check(not _submit({"gate":"before"}).is_empty(), "drill required")
	await _click("copy")
	await _click("restore")
	await _click("overwrite")
	check(not Story.active.is_done("drill"), "cannot lose refund or overwrite untouched seller")
	await _click("freeze")
	Game._save()
	check(Game.load_game(), "reload midway through freeze")
	await Story.resume()
	check(Story.active.data().run.frozen and Story.active.data().run.new.M17 == 380, "frozen destination retained")
	await _click("delta")
	await _click("delta")
	await _click("restore")
	check(Story.active.is_done("drill") and Story.active.data().run.old.M17 == 380 and Story.active.data().run.old.M18 == 800, "exactly one refund restored")
	check(not _submit({"gate":"after"}).is_empty(), "reject post-payout approval")
	check(_submit({"gate":"before"}).is_empty(), "payout gate")
	if not await wait_until(func() -> bool: return active("c10_06"), "M06 begins"):
		return
	check(_submit({"window":"solo","handoff":"verbal"}).size() == 2, "reject heroic solo shift")
	check(_submit({"window":"paid" if recover else "limited","handoff":"log"}).is_empty(), "supported shift")
	if not await _next(29,"c10_07"):
		return
	check(not _submit({"lookup":"alias","authority":"both"}).is_empty(), "DM before Docs")
	check(Game.state.chat.any(func(m: Dictionary) -> bool: return Game.tx(m.text).contains("LEGACY-17")) == recover, "familiar colleague volunteers the alias early")
	for msg in Game.state.chat:
		if msg.key == "mosaic_exception":
			check(msg.from == ("sophie" if recover else "raon"), "former colleague")
			Game.answer(msg.id, "skip" if recover else "lookup")
			break
	check(_submit({"lookup":"latest","authority":"friend"}).size() == 2, "no private approval")
	check(_submit({"lookup":"alias","authority":"both"}).is_empty(), "runbook archived")
	if not await wait_until(func() -> bool: return active("c10_08"), "M08 begins"):
		return
	var review := {"idempotency_evidence":"later","log_contract":"later","ledger_evidence":"later","tools":"all","claim":"green" if recover else "qualified"}
	review.focus = "total" if recover else "solo"
	check(_submit(review).size() == 4, "every risk must have an owner and sellers need a verification channel")
	review.focus = "sample" if recover else "desk"
	review.merge({"idempotency_evidence":"raon","log_contract":"nakyung","ledger_evidence":"mina"},true)
	check(_submit(review).is_empty(), "signed review")
	if not await wait_until(func() -> bool: return Game.state.day_done, "day 30 done"):
		return
	Game._save()
	check(Game.load_game(), "reopen signed ending")
	await Story.resume()
	var contract: Dictionary = Game.state.flags.c10_mosaic
	check(contract.seller_check == review.focus and contract.focus == ("technical" if recover else "lead"), "role-specific seller verification")
	check(contract.signatures.size() == 2 and contract.extra_checks.size() == (3 if recover else 0), "evidence limits and overstatement carry forward")
	for key in contract.risks:
		check(contract.risks[key].needs_check == recover, key + " automatic coverage")
	check(Story.chapter_missions(10).size() == 8 and Story.chapter_missions(10).all(func(m) -> bool: return Story.status(m.id) == "done"), "all eight complete")
	check(Story.can_continue_chapter() and _paused_days.is_empty(), "chapter 10 continues into chapter 11")
	_desktop._show_day_summary()
	_desktop._on_next_day()
	check(_desktop._overlay.find_child("EpilogueButton", true, false) == null, "ending offers chapter 11, not the epilogue")
	check(Docs.archive().filter(func(d: Dictionary) -> bool: return d.key.begins_with("c10_")).size() == 5, "five shared records archived")

