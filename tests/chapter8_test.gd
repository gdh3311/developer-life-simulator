extends Node
## Chapter 8, days 22–24, on the real Git workspace with Node tests and hidden CI.
## prevent (ko, lead): flags the order-time line in the pilot review, writes the contract test first,
##   fixes the notice cache key with a JSON pair at once.
## recover (en, technical): LGTMs all three pilot PRs, first writes a "contract" test that agrees with
##   the AI (not accepted), then the real one; ships a naive 'seller:slug' key that hidden CI rejects.
## Both: continue from day 22, scope the incident, restore a single shop, and review the notice.
## Day 24: prevent reports measured review time with the limits (measured) and limits AI tests and
##   seller data; recover reports writing time with the limits (qualified) and stops AI on seller data.
##   Both end on the chapter 8 screen: the green badge and what it doesn't explain.

const Desktop := preload("res://scripts/desktop/desktop.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Notice := preload("res://scripts/story/notice_incident.gd")
const Docs := preload("res://scripts/apps/docs_app.gd")

const CONTRACT := """import { test } from 'node:test';
import assert from 'node:assert/strict';
import { legacyTimeToIso } from '../src/legacy/order_time.ts';

test('contract: legacy times are Korean time (Wiki example)', () => {
  assert.equal(legacyTimeToIso('2024-03-01 00:30'), '2024-02-29T15:30:00.000Z');
});
"""
## Agrees with the AI: passes on its code, so it is no contract at all.
const ECHO := """import { test } from 'node:test';
import assert from 'node:assert/strict';
import { legacyTimeToIso } from '../src/legacy/order_time.ts';

test('contract: converts to ISO', () => {
  assert.equal(legacyTimeToIso('2024-03-01 15:30'), '2024-03-01T15:30:00.000Z');
});
"""
const AI_TEST_FIXED := """import { test } from 'node:test';
import assert from 'node:assert/strict';
import { legacyTimeToIso } from '../src/legacy/order_time.ts';

test('converts a legacy (KST) time to UTC ISO', () => {
  assert.equal(legacyTimeToIso('2024-03-01 15:30'), '2024-03-01T06:30:00.000Z');
});
"""
const REPRO := """import { test } from 'node:test';
import assert from 'node:assert/strict';
import { NoticeCache } from '../src/sellers/notice_cache.ts';

test('repro: another seller never sees my notice on the same slug', async () => {
  const cache = new NoticeCache({ async get(seller: string) { return seller === 'moon' ? 'holiday' : ''; } }, { now: () => 0 });
  await cache.notice('moon', 'tea-set');
  assert.equal(await cache.notice('sun', 'tea-set'), '');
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
	print("C08_CHECK: ", message, " = ", ok)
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
	await command('git config user.name "Chapter Eight"')
	await command("git config user.email eight@example.invalid")
	if await _into_chapter8():
		await _m01()
		await _m02()
		await _m03()
		if await _continue_from_day22() and await _m04() and await _m05() and await _m06():
			if await _m07():
				await _m08()
	finish()


## A finished chapter 7 save: the chapter 7 ending screen offers chapter 8 (month eighteen).
func _into_chapter8() -> bool:
	Game.state["player_name"] = "Chapter Eight"
	Game.state["rank"] = 2
	for m in Story.missions():
		if m.chapter <= 7:
			Game.state["story"][m.id] = {"status": "done", "obj": {}, "data": {}}
	Game.state["day"] = 21
	Game.state["day_done"] = true
	Game.state["rel"]["jiwoo"] = {"tech": 30, "work": 35, "close": 30, "agree": 35}
	var focus := "technical" if _profile == "recover" else "lead"
	Story.evidence.set_grade("career_focus", focus, "c07_08")
	Story.evidence.set_grade("mentoring_evidence", "explained", "c07_07")
	Game.state["flags"]["c07_dropped"] = "refactor"
	Game._save()
	_desktop = Desktop.new()
	_desktop.theme = UITheme.build()
	_desktop.size = Vector2(1280, 720)
	add_child(_desktop)
	_desktop._boot.visible = false
	await Story.resume()
	check(Story.can_continue_chapter(), "a finished chapter 7 can continue into chapter 8")
	_desktop._chapter_done = true
	_desktop._show_day_summary()
	_desktop._on_next_day()
	var texts: Array = _desktop.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check(texts.any(func(s: String) -> bool: return s.contains("CHAPTER 7")), "chapter 7 has its own ending screen")
	check(texts.any(func(s: String) -> bool: return s.contains("리드") if focus == "lead" else s.contains("Settlement engine")), "the ending names the chosen role")
	var next := _desktop.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.contains("8"))
	check(next.size() == 1, "the ending offers chapter 8")
	_desktop._continue_chapter()
	if not await wait_until(func() -> bool: return Game.day() == 22, "chapter 8 starts from the ending"):
		return false
	check(Game.chapter() == 8 and (Game.date_text().contains("열여덟 번째 달") or Game.date_text().contains("Month eighteen")), "day 22 is chapter 8, month eighteen")
	return true


func _review(key: String, stance: String, line_text := "") -> bool:
	if not await wait_until(func() -> bool: return active("c08_01") and int(Story.active.data().get("pr_" + key, 0)) > 0, "M01: AICode opens the %s PR" % key):
		return false
	var pr := CodeHub.get_pr(int(Story.active.data()["pr_" + key]))
	check(pr.get("author", "") == "ai", "the %s PR is AICode's" % key)
	if not await wait_until(func() -> bool: return pr["ci"]["state"] in ["pass", "fail"], "M01: CI ran on the %s PR" % key):
		return false
	check(pr["ci"]["state"] == "pass", "M01: the %s PR is green (its own tests agree with it)" % key)
	var lines: Array = []
	if line_text != "":
		lines.append({"file": "src/legacy/order_time.ts", "line": 5, "text": line_text})
	CodeHub.submit_comments(int(pr["id"]), stance, lines, "")
	return await wait_until(func() -> bool: return pr["state"] == "merged", "M01: the %s PR merges under the pilot rule" % key)


func _m01() -> void:
	if not await wait_until(func() -> bool: return active("c08_01"), "M01 starts"):
		return
	if not await _review("amount", "lgtm"):
		return
	if not await _review("phone", "lgtm"):
		return
	var caught := _profile != "recover"
	if not await _review("order_time", "concern" if caught else "lgtm", "  return new Date(`${date}T${time}:00Z`).toISOString();" if caught else ""):
		return
	if not await wait_until(func() -> bool: return Story.status("c08_01") == "done", "M01 done"):
		return
	var pilot: Dictionary = Game.state["flags"]["c08_pilot"]
	check(["amount", "phone", "order_time"].all(func(k: String) -> bool: return int(pilot["review"].get(k, 0)) > 0), "real review seconds are recorded for all three PRs: %s" % str(pilot["review"]))
	check(bool(pilot["caught"]) == caught, "flagging the time line is remembered (%s)" % caught)


func _m02() -> void:
	if not await wait_until(func() -> bool: return active("c08_02"), "M02 starts"):
		return
	await command("git switch main")
	await command("git pull")
	check(FileAccess.file_exists(Workspace.resolve("src/legacy/order_time.ts")), "M02: the converters are on main")
	await command("git switch -c fix/order-time-kst")
	if _profile == "recover":
		await edit("tests/order_time_contract.test.ts", ECHO)
		await command("npm test")
		await get_tree().create_timer(3.0, true, false, true).timeout
		check(not Story.active.is_done("contract"), "recover: a test that agrees with the AI isn't a contract")
	await edit("tests/order_time_contract.test.ts", CONTRACT)
	await command("npm test")
	if not await wait_until(func() -> bool: return Story.active.is_done("contract"), "M02: the contract test fails on the AI's code"):
		return
	check(not Story.active.is_done("fix"), "M02: not fixed yet")
	await edit("src/legacy/order_time.ts", Workspace.content("c08/order_time_fixed.ts"))
	await command("npm test")
	check(not Story.active.is_done("fix"), "M02: the AI's own test still holds the wrong assumption")
	await edit("tests/legacy_order_time.test.ts", AI_TEST_FIXED)
	await command("npm test")
	if not await wait_until(func() -> bool: return Story.active.is_done("fix"), "M02: fixed, every test passes"):
		return
	var pr := await _ship("fix/order-time-kst", "fix(legacy): legacy times are KST")
	if pr.is_empty() or not await wait_until(func() -> bool: return pr["state"] == "merged", "M02: merged after hidden CI and review", 90.0):
		return
	await wait_until(func() -> bool: return Story.status("c08_02") == "done", "M02 done")


func _m03() -> void:
	if not await wait_until(func() -> bool: return active("c08_03"), "M03 starts", 90.0):
		return
	check(Game.state["rel"].has("nakyung"), "Nakyung joins")
	await command("git switch main")
	await command("git pull")
	check(FileAccess.file_exists(Workspace.resolve("src/sellers/notice_cache.ts")), "M03: the notice cache arrives via pull")
	await command("git switch -c fix/notice-cache-key")
	await edit("tests/notice_repro.test.ts", REPRO)
	await command("npm test")
	if not await wait_until(func() -> bool: return Story.active.is_done("repro"), "M03: the reproduction fails on the shipped code"):
		return
	var pr := {}
	if _profile == "recover":
		await edit("src/sellers/notice_cache.ts", Workspace.content("c08/notice_cache_naive.ts"))
		await command("npm test")
		check(Story.active.is_done("fix"), "recover: the naive key passes the public tests")
		pr = await _ship("fix/notice-cache-key", "fix(sellers): seller in the notice key")
		if pr.is_empty() or not await wait_until(func() -> bool: return pr["ci"]["state"] == "fail", "recover: hidden CI catches the ':' collision"):
			return
		check(pr["timeline"].any(func(e: Dictionary) -> bool: return e["from"] == "nakyung"), "recover: Nakyung explains the collision")
		await edit("src/sellers/notice_cache.ts", Workspace.content("c08/notice_cache_fixed.ts"))
		await command("npm test")
		await command("git add .")
		await command('git commit -m "fix: unambiguous notice key"')
		await command("git push")
	else:
		await edit("src/sellers/notice_cache.ts", Workspace.content("c08/notice_cache_fixed.ts"))
		await command("npm test")
		if not await wait_until(func() -> bool: return Story.active.is_done("fix"), "M03: fixed, every test passes"):
			return
		pr = await _ship("fix/notice-cache-key", "fix(sellers): notice cache keyed per seller")
	if pr.is_empty() or not await wait_until(func() -> bool: return pr["state"] == "merged", "M03: merged after hidden CI and Nakyung's review", 90.0):
		return
	check(pr["review"]["by"] == "nakyung", "Nakyung reviewed the security fix")
	await wait_until(func() -> bool: return Story.status("c08_03") == "done", "M03 done")
	check(Game.rel("nakyung", "tech") > 25, "Nakyung's trust rises")


func _ship(branch: String, title: String) -> Dictionary:
	await command("git add .")
	await command('git commit -m "%s"' % title)
	await command("git push")
	var opened := await CodeHub.open_pr(branch, title, "Scope and verification described; tests included.")
	check(opened.get("ok", false), "opened PR " + branch)
	return opened.get("pr", {})


func _continue_from_day22() -> bool:
	if not await wait_until(func() -> bool: return Game.state["day_done"], "day 22 ends after the three tasks"):
		return false
	check(_paused_days.is_empty(), "day 22 ends without a content pause")
	Game._save()
	check(Game.load_game(), "a saved day 22 ending can be loaded")
	await Story.resume()
	_desktop._show_day_summary()
	check(not _desktop._content_done and not _desktop._chapter_done, "day 22 resumes with a normal next workday")
	_desktop._on_next_day()
	return await wait_until(func() -> bool: return active("c08_04"), "M04 begins on day 23 from the normal desk transition")


func _archive() -> Control:
	_desktop.open_resource("monitor", "notice")
	return _desktop._find_method(_desktop._open["monitor"], "_replay")


func _click(node: Node, label: String) -> bool:
	for button in node.find_children("*", "Button", true, false):
		if label in button.text and button.is_visible_in_tree():
			button.pressed.emit()
			return true
	return false


func _m04() -> bool:
	var picks := {"view": "confirmed", "retry": "confirmed", "lookup": "possible", "gap": "unknown", "count": "one"}
	check(not Story.active.submit_form("scope", picks).is_empty(), "M04: Docs requires reviewing the evidence first")
	var archive := _archive()
	if archive == null:
		check(false, "M04 opens the Monitor archive")
		return false
	if _profile == "prevent":
		check(_click(archive, "Mina에게"), "M04: a lead can assign corroboration to Mina")
		check(Notice.state().get("reviewer") == "mina" and Notice.state().get("seen") == 2, "Mina reports the two matching records")
	else:
		check(_click(archive, "Show next record"), "M04: a technical player can read the source records")
	var seen := int(Notice.state().get("seen", 0))
	Game._save()
	_desktop.close_all()
	check(Game.load_game(), "M04: reload the saved investigation")
	await Story.resume()
	check(int(Notice.state()["seen"]) == seen, "M04: the archived cursor survives reopening the workspace")
	archive = _archive()
	for index in range(seen, Notice.RECORDS.size()):
		check(_click(archive, Game.L("다음 기록 보기", "Show next record")), "M04: opens record %d" % (index + 1))
	if "--screenshots" in OS.get_cmdline_user_args():
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path := OS.get_environment("CODIEN_QA_OUTPUT").path_join("notice_archive.png")
		check(get_viewport().get_texture().get_image().save_png(path) == OK, "captured the archive inside the actual Monitor window")
	if _profile == "recover":
		var overclaim := picks.duplicate()
		overclaim["lookup"] = "confirmed"
		overclaim["count"] = "two"
		check(Story.active.submit_form("scope", overclaim).size() == 2, "M04: claim of two verified exposures and a total is returned")
		check(not Notice.state().has("scope"), "M04: rejected numbers are not saved as findings")
	check(Story.active.submit_form("scope", picks).is_empty(), "M04: bounded findings accepted")
	check(Notice.state()["scope"]["confirmed"] == 1 and not Notice.state()["scope"]["total_known"], "M04: one distinct request, no fabricated total")
	check(Story.evidence.grade("log_contract") == "verified", "M04: applying the old logging rules in an investigation updates the evidence record")
	return await wait_until(func() -> bool: return active("c08_05"), "M05 starts after the scope is recorded")


func _rollout_config(sellers: Array, owner: String) -> String:
	return JSON.stringify({"enabledSellers": sellers, "observer": owner, "rollbackOn": "notice_mismatch"}, "  ") + "\n"


func _m05() -> bool:
	var owner := "hana" if _profile == "recover" else "mina"
	if _profile == "recover":
		check(Story.active.submit_form("rollout", {"scope": "all", "followup": "omit", "owner": owner}).size() == 2,
			"M05: combining the caches and dropping the follow-up is returned")
	check(Story.active.submit_form("rollout", {"scope": "sunrise", "followup": "ticket", "owner": owner}).is_empty(),
		"M05: accept a limited restoration with an owner and a future ticket")
	check(Game.state["issues"].any(func(item: Dictionary) -> bool: return item["id"] == "SEC-017" and item["status"] == "todo"),
		"M05: a real follow-up card appears in TaskBoard")
	await command("git switch main")
	await command("git pull")
	check(FileAccess.file_exists(Workspace.resolve(Notice.CONFIG)), "M05: config is delivered by the real repository")
	await command("git switch -c fix/notice-restoration")
	var recovering := _profile == "recover"
	await edit(Notice.CONFIG, _rollout_config(["sunrise", "moonlight"] if recovering else ["sunrise"], owner))
	await command("npm test")
	check(Story.active.is_done("tests"), "M05: valid structure passes local checks")
	var pr := await _ship("fix/notice-restoration", "fix(sellers): reopen notices at Sunrise")
	if pr.is_empty():
		return false
	if recovering:
		if not await wait_until(func() -> bool: return pr["ci"]["state"] == "fail", "M05: CI rejects restoring unverified sellers"):
			return false
		await edit(Notice.CONFIG, _rollout_config(["sunrise"], owner))
		await edit("README.md", Workspace.read_file("README.md") + "\nUnrelated cache cleanup notes.\n")
		await command("git add .")
		await command('git commit -m "fix: limit notices and add unrelated notes"')
		await command("git push")
		if not await wait_until(func() -> bool: return pr["ci"]["state"] == "pass" and pr["review"]["state"] == "changes",
			"M05: Nakyung rejects changes outside the rollout file even when CI is green"):
			return false
		await command("git restore --source=main -- README.md")
		await edit(Notice.CONFIG, _rollout_config(["sunrise"], "mina"))
		await command("git add .")
		await command('git commit -m "fix: keep only the Sunrise config"')
		await command("git push")
		if not await wait_until(func() -> bool: return pr["ci"]["state"] == "pass" and pr["review"]["state"] == "changes",
			"M05: green CI doesn't replace agreement on the observer"):
			return false
		await edit(Notice.CONFIG, _rollout_config(["sunrise"], owner))
		await command("git add .")
		await command('git commit -m "fix: match the agreed observer"')
		await command("git push")
	if not await wait_until(func() -> bool: return pr["state"] == "merged" and Notice.state().get("applied", false),
		"M05: Nakyung merges and restores only Sunrise", 90.0):
		return false
	check(not Notice.state().has("observation") and Story.status("c08_05") == "active",
		"M05: the rollout still needs a human to read its observation")
	Game._save()
	_desktop.close_all()
	check(Game.load_game(), "M05: reload the workspace after merging the rollout")
	await Story.resume()
	var archive := _archive()
	check(archive != null and _click(archive, Game.L("첫 관찰 보고 받기", "Read the first observation")), "M05: read the report using the actual Monitor control")
	var observation: Dictionary = Notice.state().get("observation", {})
	check(observation.get("seller") == "sunrise" and observation.get("observer") == owner and int(observation.get("sample", 0)) == 2,
		"M05: the first observation stays tied to the chosen owner and shop")
	return await wait_until(func() -> bool: return active("c08_06"), "M06 starts after the observation")


func _m06() -> bool:
	_desktop.open_resource("docs", "")
	check(Docs.forms().any(func(form: Dictionary) -> bool: return form["id"] == "customer_notice"), "M06: Yuri's draft is in the Docs app")
	if _profile == "recover":
		check(Story.active.submit_form("customer_notice", {"facts": "certain", "action": "all", "next": "soon"}).size() == 3,
			"M06: Yuri returns the overclaim, broad rollout claim, and missing time")
		check(not Notice.state().has("notice"), "M06: a rejected draft is never treated as sent")
	check(Story.active.submit_form("customer_notice", {"facts": "scoped", "action": "limited", "next": "time"}).is_empty(),
		"M06: Yuri approves a bounded notice and a definite update")
	if not await wait_until(func() -> bool: return Game.state["day_done"], "day 23 ends after the notice"):
		return false
	check(_paused_days.is_empty(), "day 23 ends without a content pause")
	Game._save()
	check(Game.load_game() and Notice.state()["notice"]["next_update"] == "10:00", "the approved notice and update time persist")
	await Story.resume()
	_desktop._show_day_summary()
	check(not _desktop._content_done and not _desktop._chapter_done, "day 23 resumes with a normal next workday")
	_desktop._on_next_day()
	return await wait_until(func() -> bool: return active("c08_07"), "M07 begins on day 24 from the normal desk transition")


func _m07() -> bool:
	_desktop.open_resource("docs", "")
	var form: Dictionary = {}
	for f: Dictionary in Docs.forms():
		if f["id"] == "automation_report":
			form = f
	check(not form.is_empty(), "M07: the pilot report is in the Docs app")
	var measured := preload("res://scripts/story/missions/c08_07_whose_time.gd").review_seconds()
	check(measured > 0 and Game.tx(form.get("intro", {})).contains(Game.tx(preload("res://scripts/story/missions/c08_07_whose_time.gd").duration_text(measured))),
		"M07: the report shows the review time measured on day 22")
	if _profile == "prevent":
		check(Story.active.submit_form("automation_report", {"headline": "guess", "appendix": "limits"}).size() == 1, "M07: Daniel returns a guessed review time")
		check(Story.active.submit_form("automation_report", {"headline": "with_review", "appendix": "limits"}).is_empty(), "M07: measured review time with the limits is accepted")
		check(Story.evidence.grade("automation_report") == "measured", "M07: automation_report is measured")
	else:
		check(Story.active.submit_form("automation_report", {"headline": "written", "appendix": "blame"}).size() == 1, "M07: Nakyung returns an appendix that only assigns blame")
		check(Story.active.submit_form("automation_report", {"headline": "written", "appendix": "limits"}).is_empty(), "M07: writing time with the limits is accepted")
		check(Story.evidence.grade("automation_report") == "qualified", "M07: automation_report is qualified")
	check(int(Game.state["flags"].get("c08_report", {}).get("review_seconds", -1)) == measured, "M07: the report keeps the measured seconds")
	return await wait_until(func() -> bool: return active("c08_08"), "M08 starts after the report")


func _m08() -> void:
	if _profile == "prevent":
		check(Story.active.submit_form("tool_policy", {"converters": "allow", "tests": "allow", "tenancy": "allow"}).size() == 2,
			"M08: allowing AI tests alone and AI on seller data are both sent back")
		check(Story.active.submit_form("tool_policy", {"converters": "allow", "tests": "limit", "tenancy": "limit"}).is_empty(), "M08: a limited policy is published")
	else:
		check(Story.active.submit_form("tool_policy", {"converters": "stop", "tests": "stop", "tenancy": "stop"}).size() == 1, "M08: Alex returns stopping everything")
		check(Story.active.submit_form("tool_policy", {"converters": "limit", "tests": "limit", "tenancy": "stop"}).is_empty(), "M08: a policy that stops AI on seller data is published")
	check(Game.state["flags"].get("c08_tools", {}).get("tests", "") == "limit", "M08: the tool policy is recorded")
	if not await wait_until(func() -> bool: return Game.state["day_done"], "day 24 ends after the tool policy"):
		return
	check(Story.chapter_missions(8).size() == 8 and Story.chapter_missions(8).all(func(m) -> bool: return Story.status(m.id) == "done"), "all eight chapter 8 tasks are done")
	check(Story.Chapters.DATA[8]["complete"] and Story.can_continue_chapter() and _paused_days.is_empty(), "chapter 8 is complete and chapter 9 is offered")
	_desktop._show_day_summary()
	check(_desktop._chapter_done, "day 24 ends the chapter")
	_desktop._on_next_day()
	await get_tree().process_frame
	var texts: Array = _desktop._overlay.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text) if _desktop._overlay != null else []
	var all_text := "
".join(texts)
	check(all_text.contains(Game.L("배지가 설명하지 않는 것", "What the badge doesn't explain")), "the chapter 8 ending lists what the badge doesn't explain")
	check(all_text.contains(Game.L("계약 테스트가 잡았다", "contract test caught")) == (_profile == "recover"), "the ending says who caught the time zone assumption")
	check(all_text.contains(Game.L("배지 옆에 링크로 붙었다", "linked next to the badge")), "a qualified or measured report is linked next to the badge")
	var next: Array = _desktop._overlay.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.contains("9"))
	check(next.size() == 1 and _desktop._overlay.find_child("EpilogueButton", true, false) == null, "the chapter 8 ending offers chapter 9")


func finish() -> void:
	print("CHAPTER8_QA: %d checks, %d failures" % [_checks, _failures])
	await get_tree().create_timer(0.1, true, false, true).timeout
	Sfx.stop_all()
	for player in Sfx._players + [Sfx._featured] + Sfx._score_players.values():
		player.stream = null
	await get_tree().create_timer(0.3, true, false, true).timeout
	get_tree().quit(0 if _failures == 0 else 1)
