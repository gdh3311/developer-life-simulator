extends Node
## Chapter 7, day 19, on the real Git workspace with Node tests and hidden CI.
## prevent (ko): explains the hook, fixes all three setup lines at once, comments on the faulty line
##   of Jiwoo's PR (explained), fixes the screen states by hand.
## recover (en): drops the hook, fixes only two lines first (Daniel sends it back), takes over
##   Jiwoo's PR (takeover), AI draft for the screen states fails hidden CI, then the real fix.
## Day 20: two cards, approvals + hand-off while away, the fix merged without you.
## Day 21: rewrite the feedback (recover: two vague tries first), pick the role (prevent: lead,
##   recover: technical). The chapter ends complete and continues into chapter 8.

const DocsApp := preload("res://scripts/apps/docs_app.gd")
var _checks := 0
var _failures := 0
var _profile := "prevent"
var _terminal: Control
var _ide: Control
var _running := false


func _ready() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	_checks += 1
	print("C07_CHECK: ", message, " = ", ok)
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


func _answer_for(key: String) -> String:
	match key:
		"c07_hook": return "drop" if _profile == "recover" else "explain"
		"c07_role": return "technical" if _profile == "recover" else "lead"
	return ""


func _process(_delta: float) -> void:
	if not _running:
		return
	for message in Game.state["chat"].duplicate():
		if message["answered"] == "" and not message["choices"].is_empty():
			var answer := _answer_for(String(message["key"]))
			if answer != "":
				Game.answer(int(message["id"]), answer)
				return


func _run() -> void:
	if not String(ProjectSettings.get_setting("application/config/name")).begins_with("codien-gameplay-qa-"):
		get_tree().quit(2)
		return
	var args := OS.get_cmdline_user_args()
	if "--profile" in args:
		_profile = args[args.find("--profile") + 1]
	Game.lang = "en" if _profile == "recover" else "ko"
	Engine.time_scale = 8.0
	get_tree().root.size = Vector2i(1000, 700)
	get_tree().root.content_scale_size = Vector2i(1000, 700)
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
	await command('git config user.name "Chapter Seven"')
	await command("git config user.email seven@example.invalid")
	_running = true
	await _into_chapter7()
	await _m01()
	await _m02()
	await _m03()
	await _end_of_day19()
	await _m04()
	await _m05()
	await _m06()
	await _end_of_day20()
	await _m07()
	await _m08()
	await _end_of_chapter()
	finish()


## A finished chapter 6 save moves to day 19: chapter 7, month sixteen.
func _into_chapter7() -> void:
	Game.state["player_name"] = "Chapter Seven"
	Game.state["rank"] = 2
	for m in Story.missions():
		if m.chapter <= 6:
			Game.state["story"][m.id] = {"status": "done", "obj": {}, "data": {}}
	Game.state["day"] = 18
	Game.state["day_done"] = true
	check(Story.can_continue_chapter(), "a finished chapter 6 can continue into chapter 7")
	Game.next_day()
	Story.start_day(Game.day())
	check(Game.day() == 19 and Game.chapter() == 7, "day 19 is chapter 7")
	check(Game.date_text().contains("열여섯 번째 달") or Game.date_text().contains("Month sixteen"), "the date shows the time skip (month sixteen)")


func _m01() -> void:
	if not await wait_until(func() -> bool: return active("c07_01"), "M01 starts"):
		return
	check(Game.state["rel"].has("jiwoo"), "Jiwoo joins the team")
	await wait_until(func() -> bool: return Story.active.data().has("hook"), "Jiwoo's question about the hook step is answered")
	await command("git switch main")
	await command("git pull")
	check(Story.active.is_done("sync") and Workspace.read_file("docs/setup.md").contains("test:all"), "setup.md arrives with the broken lines")
	await command("git switch -c docs/setup-fixes")
	var fixed := Workspace.content("c07/setup_fixed.md")
	var pr := {}
	if _profile == "recover":
		# Two of three: the Node version stays wrong.
		var partial := fixed.replace("Node.js 22 이상을 설치합니다. (테스트가 `--experimental-strip-types`를 씁니다)", "Node.js 18을 설치합니다.") \
			.replace("Install Node.js 22 or newer. (The tests use `--experimental-strip-types`.)", "Install Node.js 18.")
		await edit("docs/setup.md", partial)
		await command("git add .")
		await command('git commit -m "docs: fix setup steps"')
		await command("git push")
		check(not Story.active.is_done("docfix"), "recover: two of three lines is not done yet")
		var opened := await CodeHub.open_pr("docs/setup-fixes", "docs: fix setup steps", "Fixes the steps Jiwoo got stuck on.")
		pr = opened.get("pr", {})
		if not await wait_until(func() -> bool: return pr.get("review", {}).get("state", "") == "changes", "recover: Daniel sends it back"):
			return
		check(pr["timeline"].any(func(e: Dictionary) -> bool: return Game.tx(e.get("text", "")).contains("Node")), "recover: the review names the line that's left")
		await edit("docs/setup.md", fixed)
		await command("git add .")
		await command('git commit -m "docs: node 22+"')
		await command("git push")
	else:
		await edit("docs/setup.md", fixed)
		await command("git add .")
		await command('git commit -m "docs: fix the three setup steps"')
		await command("git push")
		var opened := await CodeHub.open_pr("docs/setup-fixes", "docs: fix setup steps", "Fixes the steps Jiwoo got stuck on.")
		pr = opened.get("pr", {})
	check(Story.status("c07_01") == "done" or Story.active.is_done("docfix"), "all three lines fixed")
	if not await wait_until(func() -> bool: return pr.get("state", "") == "merged", "M01: the docs PR merges"):
		return
	await wait_until(func() -> bool: return Story.status("c07_01") == "done", "M01 done")
	check(Story.evidence.at_least("handoff_quality", "documented"), "handoff_quality is documented")
	check(Game.state["flags"].get("c07_hook", "") == ("drop" if _profile == "recover" else "explain"), "the hook answer is remembered")
	await command("git switch main")
	await command("git pull")


func _m02() -> void:
	if not await wait_until(func() -> bool: return active("c07_02") and int(Story.active.data().get("pr", 0)) > 0, "M02: Jiwoo opens her PR"):
		return
	var pr := CodeHub.get_pr(int(Story.active.data()["pr"]))
	check(pr.get("author", "") == "jiwoo" and pr["flags"].get("npc_spec", "") == "jw_shipping", "it is Jiwoo's shipping-fee PR")
	if not await wait_until(func() -> bool: return pr["ci"]["state"] in ["pass", "fail"], "M02: her own tests run"):
		return
	if _profile == "recover":
		Story.npc_prs.takeover_hint(int(pr["id"]))
		await command("git fetch")
		await command("git switch jiwoo/shipping-weight")
		await command("git pull")
		await edit("src/shipping/fee.ts", Workspace.content("npc/jw_shipping/fee_fixed.ts"))
		await command("git add .")
		await command('git commit -m "fix: round partial kg up"')
		await command("git push")
	else:
		CodeHub.submit_comments(int(pr["id"]), "concern", [{"file": "src/shipping/fee.ts", "line": 4, "text": "  const extra = Math.round(weightKg - 2);"}],
			"정책은 모자란 무게도 1kg이에요. 2.3kg으로 확인해 보세요.")
	if not await wait_until(func() -> bool: return Story.status("c07_02") == "done", "M02 done (the PR is merged)", 90.0):
		return
	var want := "takeover" if _profile == "recover" else "comment"
	check(Game.state["flags"].get("c07_first_pr", "") == want, "the way of answering is remembered (%s)" % want)
	check(Story.evidence.grade("mentoring_evidence") == ("takeover" if _profile == "recover" else "explained"), "mentoring_evidence: %s" % Story.evidence.grade("mentoring_evidence"))
	var said: Array = (Game.state["chat"] as Array).filter(func(m: Dictionary) -> bool: return m["from"] in ["daniel", "jiwoo"]).map(func(m: Dictionary) -> String: return Game.tx(m["text"]))
	if _profile == "recover":
		check(said.any(func(s: String) -> bool: return s.contains("how will Jiwoo spot")), "recover: Daniel asks what Jiwoo learned")
	else:
		check(said.any(func(s: String) -> bool: return s.contains("1kg이었네요")), "prevent: Jiwoo learned from the comment")
	await command("git switch main")
	await command("git pull")


func _m03() -> void:
	if not await wait_until(func() -> bool: return active("c07_03"), "M03 starts"):
		return
	await command("git switch main")
	await command("git pull")
	check(Story.active.is_done("sync") and FileAccess.file_exists(Workspace.resolve("src/orders/screen_state.ts")), "M03: the mapping arrives via pull")
	await command("git switch -c fix/screen-states")
	await command("npm test")
	check(not Story.active.is_done("mapfix"), "M03: the shipped status fails the public tests")
	var fixed := Workspace.content("c07/screen_state_fixed.ts")
	var pr := {}
	if _profile == "recover":
		var ai := preload("res://scripts/apps/ai_app.gd").new()
		add_child(ai)
		check(ai._on_delegate(true), "M03: AICode applies its draft")
		ai.queue_free()
		await command("npm test")
		check(Story.active.is_done("mapfix"), "M03: the AI draft passes the public tests")
		pr = await _ship("fix/screen-states", "fix: screen states (AI draft)")
		if pr.is_empty() or not await wait_until(func() -> bool: return pr["ci"]["state"] == "fail", "M03: hidden CI catches 'unknown shown as pending'"):
			return
		check(pr["timeline"].any(func(e: Dictionary) -> bool: return e["from"] == "sophie"), "M03: Sophie explains the third state")
		await edit("src/orders/screen_state.ts", fixed)
		await command("npm test")
		await command("git add .")
		await command('git commit -m "fix: unknown statuses show unknown"')
		await command("git push")
	else:
		await edit("src/orders/screen_state.ts", fixed)
		await command("npm test")
		check(Story.active.is_done("mapfix"), "M03: the fix passes the public tests")
		pr = await _ship("fix/screen-states", "fix: screen states")
	if pr.is_empty() or not await wait_until(func() -> bool: return pr["state"] == "merged", "M03: merged after hidden CI and review"):
		return
	await wait_until(func() -> bool: return Story.status("c07_03") == "done", "M03 done")
	check(Game.rel("sophie", "agree") > 35, "Sophie's alignment rises")


func _ship(branch: String, title: String) -> Dictionary:
	await command("git add .")
	await command('git commit -m "%s"' % title)
	await command("git push")
	var opened := await CodeHub.open_pr(branch, title, "Scope and verification described; tests included.")
	check(opened.get("ok", false), "opened PR " + branch)
	return opened.get("pr", {})


func _end_of_day19() -> void:
	await wait_until(func() -> bool: return Game.state["day_done"], "day 19 ends after the three tasks")
	Game.next_day()
	Story.start_day(Game.day())
	check(Game.day() == 20 and Game.chapter() == 7, "day 20")


## Submits a Docs form by id with picks; returns the notes (empty = accepted).
func _submit(form_id: String, picks: Dictionary) -> Array:
	for spec in DocsApp.forms():
		if spec["id"] == form_id:
			return DocsApp.submit(spec, picks)
	check(false, "form %s is open" % form_id)
	return ["missing"]


func _m04() -> void:
	if not await wait_until(func() -> bool: return active("c07_04"), "M04 starts"):
		return
	if _profile == "recover":
		check(not _submit("cards", {"cards": ["feature", "refactor"], "reason": "none"}).is_empty(), "recover: a card dropped without a reason is sent back")
	check(_submit("cards", {"cards": ["feature", "ops"], "reason": "when"}).is_empty(), "two cards with a revisit date are accepted")
	await wait_until(func() -> bool: return Story.status("c07_04") == "done", "M04 done")
	check(Game.state["flags"].get("c07_dropped", "") == "refactor", "the skipped card is remembered (refactor)")


func _m05() -> void:
	if not await wait_until(func() -> bool: return active("c07_05"), "M05 starts"):
		return
	# Trust by day 20 of a real save; the warnings on the hand-off form follow these numbers.
	Game.state["rel"]["mina"]["tech"] = 55
	Game.state["rel"]["jiwoo"]["work"] = 40
	Game.state["rel"]["jiwoo"]["tech"] = 30
	Game.state["rel"]["sophie"]["work"] = 30
	if _profile == "recover":
		check(not _submit("approvers", {"rule": "anyone", "backup": "mina"}).is_empty(), "recover: 'anyone may merge' is sent back")
		check(not _submit("approvers", {"rule": "one", "backup": "daniel"}).is_empty(), "recover: Daniel as backup is sent back (he's out too)")
		check(_submit("approvers", {"rule": "one", "backup": "jiwoo"}).is_empty(), "recover: one approval, Jiwoo as backup")
	else:
		check(_submit("approvers", {"rule": "two", "backup": "mina"}).is_empty(), "two approvals, Mina as backup")
	if not await wait_until(func() -> bool: return Workspace.read_file("approvers.json") != "" or Story.delegation.status("c07_away") == "open", "approvers.json and the hand-off request"):
		return
	await command("git switch main")
	await command("git pull")
	check(Workspace.read_file("approvers.json").contains("required_approvals"), "approvers.json is in the repository")
	if not await wait_until(func() -> bool: return Story.delegation.status("c07_away") == "open", "the hand-off form opens"):
		return
	var form: Dictionary = Story.delegation.form_spec("c07_away")
	var warned := false
	for slot in form["slots"]:
		if slot["id"] == "refund_review":
			for o in slot["options"]:
				if o["id"] == "jiwoo":
					warned = not (o["warn"] as Array).is_empty()
	check(warned, "the form warns that Jiwoo can't take the PR review yet")
	if _profile == "recover":
		check(_submit("c07_away", {"refund_review": "jiwoo", "staging": "jiwoo", "seller_reply": "sophie"}).is_empty(), "recover: hands the review to Jiwoo anyway")
		if not await wait_until(func() -> bool: return Story.delegation.status("c07_away") == "open" and Story.delegation.open_pieces("c07_away").size() == 1, "recover: only the review comes back stuck"):
			return
		check(_submit("c07_away", {"refund_review": "me"}).is_empty(), "recover: takes the review back")
	else:
		check(_submit("c07_away", {"refund_review": "mina", "staging": "jiwoo", "seller_reply": "sophie"}).is_empty(), "hands the three checks to people without warnings")
	if not await wait_until(func() -> bool: return Story.status("c07_05") == "done", "M05 done after the afternoon", 90.0):
		return
	check(Game.minutes() >= 16 * 60, "the afternoon off passed")
	if _profile == "recover":
		check(not Story.evidence.at_least("handoff_quality", "rehearsed"), "recover: a stuck handover isn't rehearsed")
	else:
		check(Story.evidence.grade("handoff_quality") == "rehearsed", "a clean handover raises handoff_quality to rehearsed")


func _m06() -> void:
	if not await wait_until(func() -> bool: return active("c07_06") and Story.active.data().get("_prepared", false), "M06: the refund fix was merged while away", 90.0):
		return
	var pr := CodeHub.get_pr(int(Story.active.data()["pr"]))
	check(pr.get("state", "") == "merged" and pr["review"]["by"] == "mina", "Jiwoo's fix was approved by Mina and merged")
	await command("git pull")
	check(Workspace.read_file("src/orders/refund.ts").contains("Math.floor(paid * rate)") and Workspace.read_file("src/orders/refund.ts").contains("Math.round(linePaid"), "the fix is on main and refundLine still rounds")
	if _profile == "recover":
		check(not _submit("followup", {"missing": "line", "action": "revert"}).is_empty(), "recover: reverting it all gets Mina's objection")
		check(_submit("followup", {"missing": "line", "action": "myself"}).is_empty(), "recover: fixes the follow-up alone")
	else:
		check(not _submit("followup", {"missing": "nothing", "action": "followup"}).is_empty(), "'nothing missing' is sent back")
		check(_submit("followup", {"missing": "line", "action": "followup"}).is_empty(), "hands the follow-up to Jiwoo")
	await wait_until(func() -> bool: return Story.status("c07_06") == "done", "M06 done")
	if _profile == "recover":
		check(Story.evidence.grade("shared_ownership") in ["concentrated", "assigned", "verified"] and Game.state["flags"]["c07_followup"]["action"] == "myself", "recover: kept the follow-up")
	else:
		check(Story.evidence.at_least("shared_ownership", "assigned"), "giving Jiwoo the follow-up shares ownership")


func _end_of_day20() -> void:
	await wait_until(func() -> bool: return Game.state["day_done"], "day 20 ends after the three tasks")
	check(not Story.can_continue_chapter(), "chapter 7 does not continue into another chapter mid-way")
	Game.next_day()
	Story.start_day(Game.day())
	check(Game.day() == 21 and Game.chapter() == 7, "day 21")


func _m07() -> void:
	if not await wait_until(func() -> bool: return active("c07_07"), "M07 starts"):
		return
	var asked: Array = (Game.state["chat"] as Array).filter(func(m: Dictionary) -> bool: return m["from"] == "jiwoo").map(func(m: Dictionary) -> String: return Game.tx(m["text"]))
	if _profile == "recover":
		check(asked.any(func(s: String) -> bool: return s.contains("still don't really get why")), "recover: after the takeover Jiwoo still doesn't know why")
		check(not Story.npc_prs.knows("jiwoo", "partial_units"), "recover: the takeover didn't teach the lesson")
		var notes := _submit("rewrite", {"where": "area", "why": "wrong", "check": "ping"})
		check(notes.size() == 3, "recover: a vague comment is sent back on all three rules")
		check(_submit("rewrite", {"where": "line", "why": "taste", "check": "case"}).size() == 1, "recover: 'we usually use ceil' still lacks the reason")
	check(_submit("rewrite", {"where": "line", "why": "policy", "check": "case"}).is_empty(), "location, reason and a check value are accepted")
	await wait_until(func() -> bool: return Story.status("c07_07") == "done", "M07 done")
	check(Story.npc_prs.knows("jiwoo", "partial_units"), "the rewritten comment teaches Jiwoo the lesson")
	check(Story.evidence.grade("mentoring_evidence") == "explained", "mentoring_evidence reaches explained")
	check(int(Game.state["flags"]["c07_feedback"]["attempts"]) == (3 if _profile == "recover" else 1), "the attempts are remembered")


func _m08() -> void:
	if not await wait_until(func() -> bool: return active("c07_08"), "M08 starts"):
		return
	var want := "technical" if _profile == "recover" else "lead"
	if not await wait_until(func() -> bool: return Story.status("c07_08") == "done", "M08 done after the interview and Jiwoo's message", 60.0):
		return
	check(Story.evidence.grade("career_focus") == want, "career_focus is %s" % want)
	check(Game.state["flags"].get("c07_role", "") == want, "the role choice is remembered")
	var last: Dictionary = (Game.state["chat"] as Array).filter(func(m: Dictionary) -> bool: return m["from"] == "jiwoo").back()
	check(Game.tx(last["text"]).contains("setup.md"), "the chapter ends with Jiwoo working from the docs alone")


func _end_of_chapter() -> void:
	await wait_until(func() -> bool: return Game.state["day_done"], "day 21 ends after the last two tasks")
	check(Story.chapter_missions(7).size() == 8 and Story.chapter_missions(7).all(func(m) -> bool: return Story.status(m.id) == "done"), "all eight chapter 7 tasks are done")
	check(Story.Chapters.DATA[7]["complete"] and Story.can_continue_chapter(), "chapter 7 is complete and continues into chapter 8")
	var ending: Dictionary = preload("res://scripts/story/epilogue.gd").new().compose()
	check(String(ending.get("focus", "")) == ("technical" if _profile == "recover" else "lead"), "the provisional ending reads the chosen role")
	var Desk := preload("res://scripts/room/desk_items.gd")
	var path_prop := "decor_paper_stack" if _profile == "recover" else "decor_one_on_one"
	var other_prop := "decor_one_on_one" if _profile == "recover" else "decor_paper_stack"
	check(Desk.unlocked(Desk.item("decor_sticky_notes")), "Jiwoo's sticky notes are on offer for the desk")
	check(Desk.unlocked(Desk.item(path_prop)) and not Desk.unlocked(Desk.item(other_prop)), "the chosen role unlocks its own desk prop")


func finish() -> void:
	_running = false
	print("CHAPTER7_QA: %d checks, %d failures" % [_checks, _failures])
	await get_tree().create_timer(0.1, true, false, true).timeout
	Sfx.stop_all()
	for player in Sfx._players + [Sfx._featured] + Sfx._score_players.values():
		player.stream = null
	await get_tree().create_timer(0.3, true, false, true).timeout
	get_tree().quit(0 if _failures == 0 else 1)
