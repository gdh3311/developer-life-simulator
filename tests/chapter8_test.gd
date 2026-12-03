extends Node
## Chapter 8, day 22, on the real Git workspace with Node tests and hidden CI.
## prevent (ko, lead): flags the order-time line in the pilot review, writes the contract test first,
##   fixes the notice cache key with a JSON pair at once.
## recover (en, technical): LGTMs all three pilot PRs, first writes a "contract" test that agrees with
##   the AI (not accepted), then the real one; ships a naive 'seller:slug' key that hidden CI rejects.
## Both: chapter 7's ending screen leads into chapter 8; the day ends in the content-paused state.

const Desktop := preload("res://scripts/desktop/desktop.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")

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
		await _end_of_day22()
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


func _end_of_day22() -> void:
	await wait_until(func() -> bool: return Game.state["day_done"], "day 22 ends after the three tasks")
	check(Story.chapter_missions(8).size() == 3, "three of eight chapter 8 tasks exist")
	check(not Story.can_continue_chapter(), "chapter 8 has no more content yet")


func finish() -> void:
	print("CHAPTER8_QA: %d checks, %d failures" % [_checks, _failures])
	await get_tree().create_timer(0.1, true, false, true).timeout
	Sfx.stop_all()
	for player in Sfx._players + [Sfx._featured] + Sfx._score_players.values():
		player.stream = null
	await get_tree().create_timer(0.3, true, false, true).timeout
	get_tree().quit(0 if _failures == 0 else 1)
