extends Node
## Chapter 9, day 25, on the real Git workspace with Node tests and hidden CI.
## prevent (ko, lead): a measured chapter 8 report, chapter 3's beta included Mosaic, Jiwoo explained.
##   Finds the four ownership gaps first time, splits the work within everyone's hours, plans the
##   restock text sunset and ships the off switch on the first try.
## recover (en, technical): an inflated chapter 8 report, Moonlight-only beta, Jiwoo taken over.
##   Writes no boundary test of their own.
##   Marks the notice cache and misses the settlement report's archived alerts; the plan "fits" with
##   the dashboard's 1-hour converters until the number is corrected (automation_report → qualified);
##   tries to switch the texts off today; ships a version that forgets the notice period (hidden CI),
##   then a config that doesn't match Docs (Daniel), then the fix.
## Both: start from the chapter 8 ending's "Start Chapter 9", use the ownership board in Dashboard,
##   and go through day 27 to the chapter 9 ending. prevent stays at NEXORA; recover moves to
##   Brightloop through the second move window.

const Desktop := preload("res://scripts/desktop/desktop.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Docs := preload("res://scripts/apps/docs_app.gd")
const Org := preload("res://scripts/story/org_chart.gd")
const SOURCE := "src/preorder/restock_sms.ts"
const CONFIG := "config/restock_sms.json"

const NAIVE := """export type RestockConfig = { mode: 'on' | 'limited' | 'off'; sellers: string[]; noticeDays: number };

export function shouldSend(config: RestockConfig, sellerId: string, _daysSinceNotice: number): boolean {
  if (config.mode === 'off') return false;
  if (config.mode === 'limited') return config.sellers.includes(sellerId);
  return true;
}
"""
const FIXED := """export type RestockConfig = { mode: 'on' | 'limited' | 'off'; sellers: string[]; noticeDays: number };

export function shouldSend(config: RestockConfig, sellerId: string, daysSinceNotice: number): boolean {
  if (config.mode === 'off') return false;
  if (config.mode === 'limited') return config.sellers.includes(sellerId) && daysSinceNotice < config.noticeDays;
  return true;
}
"""
const MY_TEST := """import { test } from 'node:test';
import assert from 'node:assert/strict';
import { shouldSend } from '../src/preorder/restock_sms.ts';

test('limited: day 29 sends, day 30 stops', () => {
  const config = { mode: 'limited' as const, sellers: ['mosaic'], noticeDays: 30 };
  assert.equal(shouldSend(config, 'mosaic', 29), true);
  assert.equal(shouldSend(config, 'mosaic', 30), false);
});
"""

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
	print("C09_CHECK: ", message, " = ", ok)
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
	await command('git config user.name "Chapter Nine"')
	await command("git config user.email nine@example.invalid")
	if await _into_chapter9() and await _m01() and await _m02() and await _m03() and await _m04() and await _m05():
		await _m06()
	finish()


## A finished chapter 8 save: the chapter 8 ending screen offers chapter 9 (month twenty-five).
func _into_chapter9() -> bool:
	var recovering := _profile == "recover"
	Game.state["player_name"] = "Chapter Nine"
	Game.state["rank"] = 2
	for m in Story.missions():
		if m.chapter <= 8:
			Game.state["story"][m.id] = {"status": "done", "obj": {}, "data": {}}
	Game.state["day"] = 24
	Game.state["day_done"] = true
	Game.state["rel"]["jiwoo"] = {"tech": 30, "work": 35, "close": 30, "agree": 35}
	Story.evidence.set_grade("career_focus", "technical" if recovering else "lead", "c07_08")
	Story.evidence.set_grade("mentoring_evidence", "takeover" if recovering else "explained", "c07_07")
	Story.evidence.set_grade("automation_report", "inflated" if recovering else "measured", "c08_07")
	var flags: Dictionary = Game.state["flags"]
	flags["c03_beta"] = ["moonlight"] if recovering else ["moonlight", "mosaic"]
	flags["c08_pilot"] = {"written": {"amount": 2, "phone": 2, "order_time": 3}, "review": {"amount": 240, "phone": 180, "order_time": 900}, "caught": not recovering, "index": 3}
	flags["c08_report"] = {"headline": "written" if recovering else "with_review", "appendix": "none" if recovering else "limits",
		"grade": "inflated" if recovering else "measured", "review_seconds": 1320}
	flags["c08_tools"] = {"converters": "allow", "tests": "limit", "tenancy": "limit"}
	if recovering:
		flags["daniel_tired"] = true
	else:
		Game.state["rel"]["daniel"]["close"] = 50
	Game._save()
	_desktop = Desktop.new()
	_desktop.theme = UITheme.build()
	_desktop.size = Vector2(1280, 720)
	add_child(_desktop)
	_desktop._boot.visible = false
	await Story.resume()
	# Alerts all land on one person before the reorg: start from concentrated (after old saves' backfill).
	Story.evidence.set_grade("shared_ownership", "concentrated", "c05_05")
	check(Story.can_continue_chapter(), "a finished chapter 8 can continue into chapter 9")
	_desktop._chapter_done = true
	_desktop._show_day_summary()
	_desktop._on_next_day()
	var next := _desktop.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.contains("9"))
	check(next.size() == 1, "the chapter 8 ending offers chapter 9")
	_desktop._continue_chapter()
	if not await wait_until(func() -> bool: return Game.day() == 25, "chapter 9 starts from the chapter 8 ending"):
		return false
	check(Game.chapter() == 9 and (Game.date_text().contains("스물다섯 번째 달") or Game.date_text().contains("Month twenty-five")), "day 25 is chapter 9, month twenty-five")
	return await wait_until(func() -> bool: return active("c09_01"), "M01 starts")


func _board() -> Node:
	_desktop.open_resource("dashboard", "org")
	var dash = _desktop._find_method(_desktop._open["dashboard"], "open_board")
	return dash.board() if dash != null else null


func _press(name: String) -> bool:
	var board := _board()
	var button: Button = board.find_child(name, true, false) if board != null else null
	if button == null or button.disabled:
		return false
	button.pressed.emit()
	return true


func _m01() -> bool:
	var board := _board()
	check(board != null and board.mode() == "gaps", "M01: the ownership board opens inside Dashboard")
	check(_press("SendGaps") == false, "M01: nothing to send before marking a card")
	if _profile == "recover":
		for id in ["preorder_sms", "legacy_export", "deploy_approval", "notice_cache"]:
			check(_press("Gap_" + id), "M01: mark " + id)
		var notes: Array = _board().send()
		check(notes.size() == 2, "M01: Alex returns the missed settlement alerts and Nakyung the notice cache (%d)" % notes.size())
		check(not Org.state().has("gaps"), "M01: a rejected list is not saved")
		Game._save()
		_desktop.close_all()
		check(Game.load_game(), "M01: reload with marks in progress")
		await Story.resume()
		check("notice_cache" in Org.state()["marks"], "M01: marks survive reopening the workspace")
		check(_press("Gap_notice_cache") and _press("Gap_refund_report"), "M01: fix the two marks on the board")
	else:
		for id in ["preorder_sms", "legacy_export", "refund_report", "deploy_approval"]:
			check(_press("Gap_" + id), "M01: mark " + id)
	check(_press("SendGaps"), "M01: send the gap list from the board")
	check(Org.state().get("gaps", []).size() == 4 and Org.state().get("approver") == "me", "M01: four gaps recorded and the deploy approval moves to me")
	return await wait_until(func() -> bool: return active("c09_02"), "M02 starts after the gap list")


func _m02() -> bool:
	var board := _board()
	check(board != null and board.mode() == "plan", "M02: the board switches to the planning table")
	check(_press("SendPlan") == false, "M02: keeping everything with me can't be sent (over capacity)")
	var recovering := _profile == "recover"
	check(Org.capacity("jiwoo") == (2 if recovering else 4), "M02: Jiwoo's hours follow chapter 7's mentoring")
	if recovering:
		check(Org.uses_reported_hours() and Org.hours("legacy_export", "keep") == 1, "M02: the inflated report makes the converters look like 1 hour")
		# Spread the load so that everything "fits" with the dashboard's number.
		var p := {"dup_orders": {"owner": "mina", "level": "keep"}, "preorder_sms": {"owner": "me", "level": "stop"},
			"price_cache": {"owner": "me", "level": "keep"}, "legacy_export": {"owner": "me", "level": "keep"},
			"refund_report": {"owner": "mina", "level": "keep"}, "tool_policy": {"owner": "jiwoo", "level": "keep"}}
		check(Org.over_capacity(p).is_empty(), "M02: with the reported hours the table seems to fit")
		var notes: Array = Story.active.submit_plan(p)
		check(notes.size() == 2, "M02: Daniel returns the 1-hour converters and Mina stopping the texts today (%d)" % notes.size())
		check(_press("CorrectHours"), "M02: correct the converter hours on the card")
		check(Story.evidence.grade("automation_report") == "qualified" and Game.state["flags"]["c08_report"].get("corrected", false),
			"M02: correcting the number raises automation_report to qualified")
		check(Org.hours("legacy_export", "keep") == 5, "M02: the converters now cost 5 hours")
		Org.state()["plan"] = {"dup_orders": {"owner": "mina", "level": "keep"}, "preorder_sms": {"owner": "me", "level": "shrink"},
			"price_cache": {"owner": "me", "level": "shrink"}, "legacy_export": {"owner": "me", "level": "shrink"},
			"refund_report": {"owner": "mina", "level": "shrink"}, "tool_policy": {"owner": "jiwoo", "level": "keep"}}
	else:
		check(not Org.uses_reported_hours() and Org.hours("legacy_export", "keep") == 5, "M02: a measured report already shows 5 hours")
		check(_board().find_child("CorrectHours", true, false) == null, "M02: nothing to correct")
		# Use the board's own controls: hand cards to Mina and Jiwoo, shrink two.
		check(_press("Owner_dup_orders"), "M02: give the duplicate order guard to Mina")
		check(_press("Owner_tool_policy") and _press("Owner_tool_policy"), "M02: give the policy document to Jiwoo")
		check(_press("Level_preorder_sms_shrink") and _press("Level_legacy_export_shrink"), "M02: shrink the restock texts and the converters")
		check(_press("Owner_refund_report") and _press("Level_refund_report_shrink"), "M02: Jiwoo takes the smaller settlement report")
		var p := Org.plan()
		check(Org.load_of(p, "me") <= 7 and Org.load_of(p, "mina") <= 6 and Org.load_of(p, "jiwoo") <= 4,
			"M02: everyone fits (%d/%d/%d)" % [Org.load_of(p, "me"), Org.load_of(p, "mina"), Org.load_of(p, "jiwoo")])
	check(_press("SendPlan"), "M02: send the table from the board")
	check(Org.state().get("plan_sent", false), "M02: the plan is recorded")
	if not recovering:
		check(Story.evidence.grade("automation_report") == "measured", "M02: a measured report stays measured")
	return await wait_until(func() -> bool: return active("c09_03"), "M03 starts after the table", 90.0)


func _ship(branch: String, title: String) -> Dictionary:
	await command("git add .")
	await command('git commit -m "%s"' % title)
	await command("git push")
	var opened := await CodeHub.open_pr(branch, title, "Scope and verification described; tests included.")
	check(opened.get("ok", false), "opened PR " + branch)
	return opened.get("pr", {})


func _config(sellers: Array, days: int) -> String:
	return JSON.stringify({"mode": "limited", "sellers": sellers, "noticeDays": days}, "  ") + "\n"


func _m03() -> bool:
	var recovering := _profile == "recover"
	_desktop.open_resource("docs", "")
	var form: Dictionary = {}
	for f: Dictionary in Docs.forms():
		if f["id"] == "sunset":
			form = f
	check(not form.is_empty(), "M03: the sunset plan is in Docs")
	var mosaic_text := Game.tx(form["slots"][1]["options"][0]["text"])
	check(mosaic_text.contains("41") == (not recovering), "M03: chapter 3's beta record names the core users only when it exists")
	if recovering:
		check(Story.active.submit_form("sunset", {"plan": "off_now", "sellers": ["mosaic", "moonlight"], "notice": "d14", "alternative": "none"}).size() == 4,
			"M03: turning it off today, two sellers, 14 days and no alternative are all returned")
	check(Story.active.submit_form("sunset", {"plan": "limited_end", "sellers": ["mosaic"], "notice": "d30", "alternative": "email"}).is_empty(),
		"M03: a staged sunset for Mosaic with 30 days and email is accepted")
	await command("git switch main")
	await command("git pull")
	check(FileAccess.file_exists(Workspace.resolve(SOURCE)) and FileAccess.file_exists(Workspace.resolve(CONFIG)), "M03: the restock code and config arrive on main")
	await command("git switch -c feat/restock-off-switch")
	await edit(SOURCE, NAIVE if recovering else FIXED)
	await edit(CONFIG, _config(["mosaic"], 30))
	if not recovering:
		await edit("tests/restock_limited.test.ts", MY_TEST)
	await command("npm test")
	check(Story.active.is_done("tests"), "M03: local tests pass (the public test only covers 'on')")
	var pr := await _ship("feat/restock-off-switch", "feat(preorder): restock texts get an off switch")
	if pr.is_empty():
		return false
	if recovering:
		if not await wait_until(func() -> bool: return pr["ci"]["state"] == "fail", "M03: hidden CI catches the version that never ends"):
			return false
		await edit(SOURCE, FIXED)
		await edit(CONFIG, _config(["mosaic"], 28))
		await command("git add .")
		await command('git commit -m "fix: stop on the last notice day"')
		await command("git push")
		if not await wait_until(func() -> bool: return pr["ci"]["state"] == "pass" and pr["review"]["state"] == "changes",
			"M03: green CI, but Daniel returns a config that doesn't match Docs (28 days)", 90.0):
			return false
		await edit(CONFIG, _config(["mosaic"], 30))
		await command("git add .")
		await command('git commit -m "fix: match the 30-day notice"')
		await command("git push")
	if not await wait_until(func() -> bool: return pr["state"] == "merged", "M03: Daniel merges the off switch", 90.0):
		return false
	if not await wait_until(func() -> bool: return Story.status("c09_03") == "done" and Game.state["day_done"], "day 25 ends after the sunset ships"):
		return false
	check(Game.state["flags"].get("c09_sunset", {}).get("notice_days", 0) == 30, "M03: the sunset plan is recorded")
	check(Org.state()["plan"]["preorder_sms"]["level"] == "shrink", "M03: the table now shows the texts shrinking")
	check(_paused_days.is_empty(), "day 25 ends without a content pause")
	Game._save()
	check(Game.load_game(), "the day 25 save loads")
	await Story.resume()
	_desktop._show_day_summary()
	check(not _desktop._content_done and not _desktop._chapter_done, "day 25 resumes with a normal next workday")
	_desktop._on_next_day()
	return await wait_until(func() -> bool: return active("c09_04"), "M04 begins on day 26 from the normal desk transition")


func _answer_for(key: String) -> String:
	match key:
		"c09_daniel_talk": return "hold" if _profile == "recover" else "sort"
		"c09_daniel_talk2": return "respect"
		"c09_move": return "move" if _profile == "recover" else "stay"
	return ""


func _process(_delta: float) -> void:
	for message in Game.state["chat"].duplicate():
		if message["answered"] == "" and not message["choices"].is_empty():
			var answer := _answer_for(String(message["key"]))
			if answer != "":
				Game.answer(int(message["id"]), answer)
				return


func _m04() -> bool:
	var recovering := _profile == "recover"
	if not await wait_until(func() -> bool: return Story.active.is_done("talk"), "M04: the talk with Daniel reaches a decision"):
		return false
	var daniel: Dictionary = Game.state["flags"].get("c09_daniel", {})
	check(daniel.get("path", "") == ("rest" if recovering else "specialist"), "M04: Daniel's path follows what piled up (%s)" % daniel.get("path", ""))
	if recovering:
		check(Game.state["chat"].any(func(m: Dictionary) -> bool: return m["key"] == "c09_daniel_talk2"), "M04: asking Daniel to stay only makes the talk heavier, then asks again")
		check(Story.active.submit_form("daniel_handoff", {"review": "jiwoo", "knowledge": "ask_later"}).size() == 2,
			"M04: handing reviews to Jiwoo and 'ask Daniel later' are both returned")
	check(Story.active.submit_form("daniel_handoff", {"review": "player", "knowledge": "wiki"}).is_empty(), "M04: the agreed handoff is accepted")
	check(Game.state["flags"]["c09_daniel"].get("review") == "player", "M04: payment reviews move to the player")
	return await wait_until(func() -> bool: return active("c09_05"), "M05 starts after the handoff", 90.0)


func _access(leaving: String, token := "platform-bot", approvers := ["player"]) -> String:
	return JSON.stringify({"deployApprovers": approvers,
		"oncall": {"payments": "player" if leaving == "daniel" else "daniel", "platform": "mina", "storefront": "jiwoo"},
		"repoAdmins": ["alex", "player"], "deployToken": {"owner": token, "issuedAt": "2027-02-15"}}, "  ") + "\n"


func _m05() -> bool:
	var recovering := _profile == "recover"
	var leaving := "daniel" if recovering else "sophie"
	check(preload("res://scripts/story/missions/c09_05_last_day.gd").leaving() == leaving, "M05: %s is the one leaving" % leaving)
	if recovering:
		check(Story.active.submit_form("offboarding", {"records": "dm", "access": "month", "token": "later"}).size() == 3,
			"M05: DMs, a month of leftover access and a later token change are returned")
	var records := "doc" if recovering else "rehearse"
	check(Story.active.submit_form("offboarding", {"records": records, "access": "today", "token": "rotate"}).is_empty(), "M05: the checklist is accepted")
	check(Story.evidence.grade("handoff_quality") == ("documented" if recovering else "rehearsed"), "M05: handoff_quality reflects whether the doc was rehearsed")
	await command("git switch main")
	await command("git pull")
	check(FileAccess.file_exists(Workspace.resolve("config/access.json")), "M05: the access config arrives on main")
	await command("git switch -c chore/last-day-access")
	await edit("config/access.json", _access(leaving, "player") if recovering else _access(leaving))
	await command("npm test")
	check(Story.active.is_done("tests"), "M05: the shape check passes locally")
	var pr := await _ship("chore/last-day-access", "chore(access): last day cleanup")
	if pr.is_empty():
		return false
	if recovering:
		if not await wait_until(func() -> bool: return pr["ci"]["state"] == "fail", "M05: hidden CI refuses taking the token over personally"):
			return false
		await edit("config/access.json", _access(leaving, "platform-bot", ["mina"]))
		await command("git add .")
		await command('git commit -m "fix: token to the service account"')
		await command("git push")
		if not await wait_until(func() -> bool: return pr["ci"]["state"] == "pass" and pr["review"]["state"] == "changes",
			"M05: green CI, but Nakyung keeps the player as deploy approver", 90.0):
			return false
		await edit("config/access.json", _access(leaving))
		await command("git add .")
		await command('git commit -m "fix: keep my deploy approval"')
		await command("git push")
	if not await wait_until(func() -> bool: return pr["state"] == "merged", "M05: Nakyung merges the access cleanup", 90.0):
		return false
	return await wait_until(func() -> bool: return active("c09_06"), "M06 starts after the last day", 90.0)


const ROUTER_FIXED := """export type Alert = { service: string; key: string; at: number };
export type Page = { to: string; alert: Alert };

export function route(alerts: Alert[], owners: Record<string, string>, fallback: string): Page[] {
  const lastPage = new Map<string, number>();
  const pages: Page[] = [];
  for (const alert of alerts) {
    const id = alert.service + '|' + alert.key;
    const prev = lastPage.get(id);
    if (prev !== undefined && alert.at - prev < 10) continue;
    lastPage.set(id, alert.at);
    pages.push({ to: owners[alert.service] ?? fallback, alert });
  }
  return pages;
}
"""
const ROUTER_NAIVE := """export type Alert = { service: string; key: string; at: number };
export type Page = { to: string; alert: Alert };

export function route(alerts: Alert[], owners: Record<string, string>, fallback: string): Page[] {
  const last = new Map<string, number>();
  const pages: Page[] = [];
  for (const alert of alerts) {
    const id = alert.service + '|' + alert.key;
    const prev = last.get(id);
    last.set(id, alert.at);
    if (prev !== undefined && alert.at - prev < 10) continue;
    pages.push({ to: owners[alert.service] ?? fallback, alert });
  }
  return pages;
}
"""
const ROUTER_MY_TEST := """import { test } from 'node:test';
import assert from 'node:assert/strict';
import { route } from '../src/ops/alert_router.ts';

test('pages the owner, then every 10 minutes during a storm', () => {
  const storm = [0, 4, 8, 12].map((at) => ({ service: 'payments', key: 'timeout', at }));
  const pages = route(storm, { payments: 'jiwoo' }, 'platform-oncall');
  assert.deepEqual(pages.map((p) => [p.to, p.alert.at]), [['jiwoo', 0], ['jiwoo', 12]]);
});
"""


func _m06() -> void:
	var recovering := _profile == "recover"
	await command("git switch main")
	await command("git pull")
	check(FileAccess.file_exists(Workspace.resolve("src/ops/alert_router.ts")), "M06: the alert router arrives on main")
	await command("git switch -c fix/route-to-owners")
	await edit("src/ops/alert_router.ts", ROUTER_NAIVE if recovering else ROUTER_FIXED)
	if not recovering:
		await edit("tests/router_owner.test.ts", ROUTER_MY_TEST)
	await command("npm test")
	check(Story.active.is_done("tests"), "M06: local tests pass")
	var pr := await _ship("fix/route-to-owners", "fix(ops): page owners, not one phone")
	if pr.is_empty():
		return
	if recovering:
		if not await wait_until(func() -> bool: return pr["ci"]["state"] == "fail", "M06: hidden CI catches a window that silences a continuing incident"):
			return
		await edit("src/ops/alert_router.ts", ROUTER_FIXED)
		await command("git add .")
		await command('git commit -m "fix: measure from the last page"')
		await command("git push")
	if not await wait_until(func() -> bool: return pr["state"] == "merged", "M06: the router merges", 90.0):
		return
	if not await wait_until(func() -> bool: return Story.status("c09_06") == "done" and Game.state["day_done"], "day 26 ends after the router ships", 90.0):
		return
	check(Story.evidence.grade("shared_ownership") == ("assigned" if recovering else "verified"),
		"M06: shared_ownership is %s (own test %s the old router)" % ["assigned" if recovering else "verified", "doesn't guard" if recovering else "fails on"])
	check(_paused_days.is_empty(), "day 26 ends without a content pause")
	Game._save()
	check(Game.load_game(), "the day 26 save loads")
	await Story.resume()
	_desktop._show_day_summary()
	check(not _desktop._content_done and not _desktop._chapter_done, "day 26 resumes with a normal next workday")
	_desktop._on_next_day()
	if await wait_until(func() -> bool: return active("c09_07"), "M07 begins on day 27"):
		if await _m07() and await _m08():
			await _ending()


func _m07() -> bool:
	var recovering := _profile == "recover"
	if not await wait_until(func() -> bool: return Story.active.is_done("answer"), "M07: the call is answered"):
		return false
	var move: Dictionary = Game.state["flags"].get("c09_move", {})
	check(move.get("decision", "") == ("move" if recovering else "stay") and move.get("from", "") == "nexora", "M07: the decision is recorded (%s)" % move.get("decision", ""))
	check(Game.employer_name() == "NEXORA", "M07: nothing changes company until the chapter ends")
	if recovering:
		check(Story.active.submit_form("move_terms", {"approval": "jiwoo", "notice": "tomorrow"}).size() == 2,
			"M07: handing deploy approval to Jiwoo and leaving tomorrow are returned")
		check(Story.active.submit_form("move_terms", {"approval": "mina", "notice": "two_weeks"}).is_empty(), "M07: a two-week handoff to Mina is accepted")
	else:
		check(Story.active.submit_form("stay_terms", {"role": "everything"}).size() == 1, "M07: staying to carry everything is returned")
		check(Story.active.submit_form("stay_terms", {"role": "table"}).is_empty(), "M07: staying inside the table is agreed")
	return await wait_until(func() -> bool: return active("c09_08"), "M08 starts after the call", 90.0)


func _m08() -> bool:
	check(not Story.active.submit_form("next_quarter", {"requests": "table", "review": "monthly"}).is_empty(), "M08: the plan waits for the cycle check")
	var board := _board()
	check(board != null and board.mode() == "cycle", "M08: the board shows the first operating cycle")
	for check_id in ["restock", "approval", "cut", "alerts"]:
		check(_press("Check_" + check_id), "M08: check " + check_id)
	check(not Story.active.is_done("cycle"), "M08: two checks still need fixing")
	check(_press("Fix_approval") and _press("Fix_cut"), "M08: fix the approve rule and the cut that didn't change")
	check(Story.active.is_done("cycle"), "M08: the first cycle is checked")
	if _profile == "recover":
		check(Story.active.submit_form("next_quarter", {"requests": "accept_all", "review": "when_broken"}).size() == 2,
			"M08: accepting every request and checking only when broken are returned")
	check(Story.active.submit_form("next_quarter", {"requests": "table", "review": "monthly"}).is_empty(), "M08: the quarter plan is published")
	return await wait_until(func() -> bool: return Story.status("c09_08") == "done" and Game.state["day_done"], "day 27 ends after the quarter plan", 90.0)


func _ending() -> void:
	var recovering := _profile == "recover"
	check(Story.chapter_missions(9).size() == 8 and Story.chapter_missions(9).all(func(m) -> bool: return Story.status(m.id) == "done"), "all eight chapter 9 tasks are done")
	check(Story.Chapters.DATA[9]["complete"] and _paused_days.is_empty(), "chapter 9 is complete")
	check(Game.employer_name() == ("Brightloop" if recovering else "NEXORA"), "the employer follows the second move window (%s)" % Game.employer_name())
	var leaver := "daniel" if recovering else "sophie"
	var said: Dictionary = preload("res://scripts/story/missions/c09_08_name_tags.gd").leaver_message()
	check(Game.state["chat"].any(func(m: Dictionary) -> bool: return m["from"] == leaver and JSON.stringify(m["text"]) == JSON.stringify(said)),
		"the person who left still answers in chat")
	_desktop._show_day_summary()
	check(_desktop._chapter_done, "day 27 ends the chapter")
	_desktop._on_next_day()
	await get_tree().process_frame
	var texts: Array = _desktop._overlay.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text) if _desktop._overlay != null else []
	var all_text := "
".join(texts)
	check(all_text.contains("CHAPTER 9"), "chapter 9 has its own ending screen")
	check(all_text.contains(Game.npc_name(leaver)), "the ending shows %s's empty desk and chat" % leaver)
	check(all_text.contains(Game.L("다음 달부터", "From next month")) == recovering, "the ending says where the player goes next")
	check(Story.can_continue_chapter() and _desktop._overlay.find_child("EpilogueButton", true, false) == null, "chapter 9 now opens chapter 10")
	Game._save()
	check(Game.load_game(), "the finished chapter 9 save loads")
	await Story.resume()
	var board := _board()
	check(board != null and board.mode() == "record", "the board keeps the plan as a record")
	var labels: Array = board.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text) if board != null else []
	check(labels.any(func(s: String) -> bool: return s.contains(Game.L("예약 상품 입고 알림 문자", "Pre-order restock text messages"))), "the record lists the restock texts")


func finish() -> void:
	print("CHAPTER9_QA: %d checks, %d failures" % [_checks, _failures])
	await get_tree().create_timer(0.1, true, false, true).timeout
	Sfx.stop_all()
	for player in Sfx._players + [Sfx._featured] + Sfx._score_players.values():
		player.stream = null
	await get_tree().create_timer(0.3, true, false, true).timeout
	get_tree().quit(0 if _failures == 0 else 1)
