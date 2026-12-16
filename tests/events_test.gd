extends Node
## Event cards: deterministic planning, eligibility, every format (chat/call/desk visit/popup),
## chains across days, cooldowns, crisis spacing, and pending cards surviving a reload.

const MainScene := preload("res://scenes/main.tscn")
var _checks := 0
var _failures := 0
var _main: Control


func _ready() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	_checks += 1
	print("EVENTS_CHECK: ", message, " = ", ok)
	if not ok:
		_failures += 1
		push_error(message)


func pause(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func capture(name: String) -> void:
	if not "--screenshots" in OS.get_cmdline_user_args():
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(OS.get_environment("CODIEN_QA_OUTPUT").path_join(name + ".png")) == OK, "exported " + name)


func ev() -> RefCounted:
	return Story.events


func ui() -> Control:
	return _main._desktop.event_ui


func goto_day(d: int, minutes := 9 * 60) -> void:
	Game.state["day"] = d
	Game.state["minutes"] = minutes
	Game.state["day_done"] = false


func queue_ids() -> Array:
	return ev().st()["queue"].map(func(q: Array) -> String: return String(q[0]))


func has_message(fragment: String) -> bool:
	return Game.state["chat"].any(func(m: Dictionary) -> bool: return fragment in Game.tx(m["text"]))


func _run() -> void:
	if not String(ProjectSettings.get_setting("application/config/name")).begins_with("codien-gameplay-qa-"):
		get_tree().quit(2)
		return
	Game.lang = "ko"
	Game.events_enabled = false
	Game.reset_state()
	Game.state["player_name"] = "Event Tester"
	Game.state["rank"] = 1
	goto_day(8)
	_main = MainScene.instantiate()
	get_tree().root.add_child.call_deferred(_main)
	var deadline := Time.get_ticks_msec() + 15000
	while (not _main.is_inside_tree() or not _main._screen_powered) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	await pause(0.8)
	_main._desktop._boot.visible = false
	# This suite checks optional events only. Story tasks from chapter 11 on would otherwise start
	# when the test jumps to days 31-35 and leave their timers running at exit.
	for m in Story.missions():
		if m.chapter >= 11:
			Game.state["story"][m.id] = {"status": "done", "obj": {}, "data": {}}

	# Disabled engine plans nothing.
	ev().plan_day()
	check(ev().st()["queue"].is_empty() and not ev().st().has("plan_day"), "a disabled engine plans nothing")
	Game.events_enabled = true

	# Deterministic plan with the curated town hall on day 8.
	ev().plan_day()
	var first := queue_ids()
	ev().st()["plan_day"] = -1
	ev().plan_day()
	check(queue_ids() == first, "the same player and day produce the same plan")
	check("townhall" in first, "the curated town hall is planned on day 8")
	check(first.size() <= 3, "at most two random cards join the curated ones")

	# Eligibility rules.
	check(not ev().eligible("keyboard_noise"), "keyboard complaints need the RGB keyboard")
	Game.state["owned"]["keyboard_rgb"] = true
	check(ev().eligible("keyboard_noise"), "owning the keyboard makes the complaint possible")
	Game.state["owned"]["coffee_machine"] = true
	check(not ev().eligible("coffee_broken"), "your own coffee machine removes the broken-machine visit")
	Game.state["owned"].erase("coffee_machine")
	Game.state["condition"] = 60
	check(not ev().eligible("cold"), "feeling run down needs low energy")
	Game.state["condition"] = 25
	check(ev().eligible("cold"), "low energy makes the cold card possible")
	Game.state["condition"] = 85
	Game.state["rank"] = 0
	check(not ev().eligible("oncall_page"), "interns are not paged")
	Game.state["rank"] = 1
	goto_day(6)
	check(not ev().eligible("rent_notice"), "the lease notice waits for Chapter 3")
	goto_day(8)
	ev().st()["queue"] = []

	# Popup: town hall.
	var minutes_before := Game.minutes()
	var agree_before := Game.rel("alex", "agree")
	ev().fire("townhall")
	await pause(0.3)
	check(ui().card_id() == "townhall", "the popup is shown on the desktop")
	check(ui().size == _main._desktop.size and ui()._dim != null and ui()._dim.size == ui().size, "the popup dims the whole screen")
	await capture("event_popup_ko")
	ui().choose("ask")
	await pause(0.3)
	check(ui().card_id() == "" and ev().st()["pending"].is_empty(), "choosing closes the popup")
	check(Game.rel("alex", "agree") > agree_before and Game.minutes() == minutes_before + 20 and has_message("타운홀 질문"), "the town hall choice applies trust, time and a reply")

	# Call: on-call page → retro next day → coffee visit the same afternoon.
	ev().fire("oncall_page")
	await pause(0.3)
	check(ui().card_id() == "oncall_page" and ui()._ringing, "the phone rings")
	await capture("event_call_ringing_ko")
	ui().answer_call()
	await pause(0.2)
	check(not ui()._ringing and ui().card_id() == "oncall_page", "answering shows the conversation")
	ui().choose("rollback")
	check(ev().st()["chain"].any(func(c: Array) -> bool: return c[0] == "oncall_retro" and int(c[1]) == 9), "the retro is chained for the next morning")
	goto_day(9)
	ev().plan_day()
	check("oncall_retro" in queue_ids(), "the chained retro is planned for day 9")
	Game.set_time(9 * 60 + 45)
	await pause(0.2)
	var retro: Array = Game.state["chat"].filter(func(m: Dictionary) -> bool: return m["key"] == "ev_oncall_retro")
	check(retro.size() == 1, "the retro arrives as a chat message")
	if retro.size() == 1:
		Game.answer(int(retro[0]["id"]), "honest")
	check(Game.state["flags"].get("incident_notes", false) and "oncall_coffee" in queue_ids(), "an honest retro queues Alex's coffee for the afternoon")
	# Leave only the chained visit so a random card for day 9 can't take the slot first.
	if not ev().st()["pending"].is_empty():
		ui().choose(String(ev().pending()["choices"][0]["id"]))
	ev().st()["queue"] = ev().st()["queue"].filter(func(q: Array) -> bool: return q[0] == "oncall_coffee")
	Game.set_time(15 * 60 + 5)
	await pause(1.0)
	check(ui().card_id() == "oncall_coffee" and _main.visitor_npc() == "alex", "Alex stands at the desk")
	await capture("event_desk_visit_ko")
	var energy := Game.condition()
	ui().choose("thanks")
	await pause(0.8)
	check(_main.visitor_npc() == "" and Game.condition() > energy, "the visitor leaves and the coffee helps")

	# Declining a call uses its decline choice.
	energy = Game.condition()
	ev().fire("family_call")
	await pause(0.2)
	ui().choose(String(ev().card("family_call")["decline"]))
	check(Game.condition() < energy and Game.state["flags"]["event_results"]["family_call"] == "later", "declining the family call is a choice too")

	# Chat card and cooldown.
	ev().fire("lunch_vote")
	var vote: Array = Game.state["chat"].filter(func(m: Dictionary) -> bool: return m["key"] == "ev_lunch_vote")
	check(vote.size() == 1 and vote[0]["channel"] == "general", "the lunch vote is posted in #general")
	if vote.size() == 1:
		Game.answer(int(vote[0]["id"]), "join")
	check(not ev().eligible("lunch_vote"), "repeatable cards respect their cooldown")
	goto_day(11)
	check(ev().eligible("lunch_vote"), "the lunch vote can come back after the cooldown")

	# Crisis spacing over many days.
	var crisis_after_crisis := 0
	var drawn := 0
	for d in range(20, 60):
		goto_day(d)
		ev().st()["last_crisis"] = d - 1
		ev().st()["fired"].erase("oncall_page")
		ev().st()["plan_day"] = -1
		ev().plan_day()
		drawn += queue_ids().size()
		if queue_ids().any(func(id: String) -> bool: return ev().card(id).get("cat", "") == "crisis"):
			crisis_after_crisis += 1
	check(crisis_after_crisis == 0, "no crisis card the day after a crisis")
	check(drawn >= 20, "random draws still produce cards over 40 days (%d)" % drawn)
	ev().st()["queue"] = []

	# A pending card survives save and reload.
	goto_day(12)
	ev().fire("competitor_news")
	await pause(0.2)
	Game._save()
	Game.load_game()
	ui().refresh()
	await pause(0.2)
	check(ui().card_id() == "competitor_news", "a pending popup is shown again after loading")
	ui().choose("propose")
	check(Game.state["flags"].get("competitor_check", false), "the reloaded card still resolves")

	await _test_ch11_ch12_optional_events()

	while Sfx._music.stream == null:
		await get_tree().process_frame
	Sfx.stop_all()
	print("EVENTS_QA: %d checks, %d failures" % [_checks, _failures])
	await pause(0.1)
	get_tree().quit(0 if _failures == 0 else 1)


func _bilingual_ok(v) -> bool:
	if typeof(v) != TYPE_DICTIONARY:
		return false
	var ko := String(v.get("ko", "")).strip_edges()
	var en := String(v.get("en", "")).strip_edges()
	return ko != "" and en != "" and ko != en


func _chat_count(key: String) -> int:
	return Game.state["chat"].filter(func(m: Dictionary) -> bool: return String(m.get("key", "")) == key).size()


func _answer_event_chat(id: String, choice_id: String) -> bool:
	var key := "ev_" + id
	var msgs: Array = Game.state["chat"].filter(func(m: Dictionary) -> bool: return String(m.get("key", "")) == key and String(m.get("answered", "")) == "")
	if msgs.is_empty():
		return false
	Game.answer(int(msgs[-1]["id"]), choice_id)
	return true


func _test_ch11_ch12_optional_events() -> void:
	const Cards := preload("res://scripts/story/event_cards.gd")
	var expected := {
		"c11_pre_cutover_lunch": [11, 31],
		"c11_unsent_checkin": [11, 31],
		"c11_shift_snacks": [11, 32],
		"c11_quiet_morning": [11, 33],
		"c12_first_commit": [12, 34],
		"c12_old_promise": [12, 34],
		"c12_desk_share": [12, 35],
		"c12_next_month": [12, 35],
	}
	var all_ids: Array = expected.keys()

	# 1. Catalog structure, speaker/rel validity, and bilingual copy (ko & en) for all 8 events.
	var valid_rel := ["alex", "daniel", "mina", "sophie"]
	var catalog_bad: Array = []
	for id in all_ids:
		if not Cards.ALL.has(id):
			catalog_bad.append(id + ":missing")
			continue
		var c: Dictionary = Cards.ALL[id]
		if not Game.NPCS.has(String(c.get("from", ""))):
			catalog_bad.append(id + ":from")
		if not _bilingual_ok(c.get("text")):
			catalog_bad.append(id + ":text")
		if c.get("format", "") == "popup" and not _bilingual_ok(c.get("title")):
			catalog_bad.append(id + ":title")
		if c.has("brightloop"):
			var bl: Dictionary = c["brightloop"]
			if bl.has("from") and not Game.NPCS.has(String(bl["from"])):
				catalog_bad.append(id + ":brightloop_from")
			if bl.has("text") and not _bilingual_ok(bl["text"]):
				catalog_bad.append(id + ":brightloop_text")
		var choices: Array = c.get("choices", [])
		if choices.size() < 2:
			catalog_bad.append(id + ":choices")
		for ch in choices:
			if not _bilingual_ok(ch.get("label")):
				catalog_bad.append(id + ":label:" + String(ch.get("id", "")))
			for npc in ch.get("rel", {}):
				if not (npc in valid_rel):
					catalog_bad.append(id + ":rel:" + String(npc))
			for rkey in ["reply", "reply_brightloop"]:
				if ch.has(rkey):
					var rep: Array = ch[rkey]
					if rep.size() != 2 or not Game.NPCS.has(String(rep[0])) or not _bilingual_ok(rep[1]):
						catalog_bad.append(id + ":" + rkey + ":" + String(ch.get("id", "")))
	check(catalog_bad.is_empty(), "all 8 ch11/ch12 optional events have valid speakers, rels and bilingual text " + str(catalog_bad))

	# 2. Strict chapter/day gating and preservation of old chapter scheduling.
	ev().st()["queue"] = []
	ev().st()["chain"] = []
	ev().st()["pending"] = {}
	for id in all_ids:
		ev().st()["fired"].erase(id)
	goto_day(30)
	check(all_ids.all(func(id: String) -> bool: return not ev().eligible(id)), "ch11/ch12 optional events are gated out on day 30 (ch10)")
	ev().st()["plan_day"] = -1
	ev().plan_day()
	check(queue_ids().all(func(id: String) -> bool: return not (id in all_ids)), "day 30 schedule contains no ch11/ch12 optional events")
	goto_day(36)
	check(all_ids.all(func(id: String) -> bool: return not ev().eligible(id)), "ch11/ch12 optional events do not leak past day 35")
	var gating_ok := true
	for d in range(31, 36):
		goto_day(d)
		for id in all_ids:
			var want := int(expected[id][1]) == d
			if ev().eligible(id) != want:
				gating_ok = false
	check(gating_ok, "each of the 8 ch11/ch12 optional events is eligible only on its gated chapter/day")

	# 3. Deterministic scheduling even with a chained card present on a 2-event day.
	goto_day(34)
	ev().st()["chain"] = [["security_reminder", 34, 9 * 60 + 20]]
	ev().st()["plan_day"] = -1
	ev().plan_day()
	var d34_plan := queue_ids()
	check("c12_first_commit" in d34_plan and "c12_old_promise" in d34_plan, "both day 34 curated events are scheduled even alongside a chained card")
	ev().st()["chain"] = []
	ev().st()["queue"] = []

	# Pre-set finale state so we can verify optional events never override finale choices.
	Game.state["flags"]["employer"] = "nexora"
	Game.state["flags"]["ending"] = "stayed"
	Game.state["desk"]["mug"] = "mug_nexora"
	Story.evidence.set_grade("career_focus", "lead", "c07_08")
	Story.evidence.set_grade("atlas_outcome", "phased", "c11_05")
	Game.lang = "ko"

	# 4. NEXORA (Korean): reachability, save/reload duplicate prevention, and choice effects across Days 31-35.
	goto_day(31, 9 * 60)
	ev().st()["plan_day"] = -1
	ev().plan_day()
	check("c11_pre_cutover_lunch" in queue_ids() and "c11_unsent_checkin" in queue_ids(), "day 31 plans both ch11 day-31 events")
	ev().flush_day()
	await pause(0.2)
	check(_chat_count("ev_c11_pre_cutover_lunch") == 1 and ui().card_id() == "c11_unsent_checkin", "day 31 flush delivers both chat and popup events")
	# Save and reload mid-event: no duplicates and pending popup survives.
	Game._save()
	Game.load_game()
	ui().refresh()
	await pause(0.2)
	ev().plan_day()
	ev().check()
	ev().fire("c11_pre_cutover_lunch")
	ev().fire("c11_unsent_checkin")
	check(ui().card_id() == "c11_unsent_checkin" and _chat_count("ev_c11_pre_cutover_lunch") == 1, "save/reload does not duplicate ch11 chat or popup events")
	var mina_close := Game.rel("mina", "close")
	check(_answer_event_chat("c11_pre_cutover_lunch", "join"), "answering c11_pre_cutover_lunch chat succeeds")
	check(Game.state["flags"].get("c11_ev_lunch", "") == "together" and Game.rel("mina", "close") > mina_close and has_message("긴장이 조금 풀리네요"), "c11_pre_cutover_lunch applies flag, trust and Korean NEXORA reply")
	# Re-resolving a once card must not overwrite its result or double-apply.
	ev().resolve("c11_pre_cutover_lunch", "solo")
	check(Game.state["flags"]["event_results"]["c11_pre_cutover_lunch"] == "join" and Game.state["flags"]["c11_ev_lunch"] == "together", "re-resolving a once event does not overwrite or double-apply")
	ui().choose("delete")
	await pause(0.2)
	check(ui().card_id() == "" and Game.state["flags"].get("c11_ev_stopped_msg", "") == "waited" and has_message("약속한 시각 맞춰서"), "c11_unsent_checkin resolves cleanly with flag and reply")

	# Day 32: c11_shift_snacks (desk visit + money spend + Hana visitor).
	goto_day(32, 9 * 60)
	Game.state["money"] = 100000
	ev().st()["plan_day"] = -1
	ev().plan_day()
	check("c11_shift_snacks" in queue_ids(), "day 32 plans c11_shift_snacks")
	ev().st()["queue"] = ev().st()["queue"].filter(func(q: Array) -> bool: return String(q[0]) == "c11_shift_snacks")
	Game.set_time(16 * 60)
	await pause(0.8)
	check(ui().card_id() == "c11_shift_snacks" and _main.visitor_npc() == "hana", "Hana visits the desk for c11_shift_snacks")
	var money_before := Game.money()
	ui().choose("buy")
	await pause(0.7)
	check(_main.visitor_npc() == "" and Game.money() == money_before - 12000 and Game.state["flags"].get("c11_ev_shift_snack", "") == "bought", "c11_shift_snacks spends money, clears visitor and sets flag")

	# Day 33: c11_quiet_morning (popup).
	goto_day(33, 9 * 60)
	Game.state["condition"] = 70
	ev().st()["plan_day"] = -1
	ev().plan_day()
	check("c11_quiet_morning" in queue_ids(), "day 33 plans c11_quiet_morning")
	ev().st()["queue"] = ev().st()["queue"].filter(func(q: Array) -> bool: return String(q[0]) == "c11_quiet_morning")
	Game.set_time(10 * 60)
	await pause(0.2)
	check(ui().card_id() == "c11_quiet_morning", "c11_quiet_morning popup opens on day 33")
	var cond_before := Game.condition()
	ui().choose("breathe")
	await pause(0.2)
	check(ui().card_id() == "" and Game.condition() > cond_before and Game.state["flags"].get("c11_ev_quiet_morning", "") == "rested", "c11_quiet_morning restores condition and sets flag")

	# Day 34: c12_first_commit (popup) + c12_old_promise (chat from Seojin).
	goto_day(34, 9 * 60)
	ev().st()["plan_day"] = -1
	ev().plan_day()
	check("c12_first_commit" in queue_ids() and "c12_old_promise" in queue_ids(), "day 34 plans both ch12 day-34 events")
	ev().flush_day()
	await pause(0.2)
	check(ui().card_id() == "c12_first_commit" and _chat_count("ev_c12_old_promise") == 1, "day 34 flush delivers both c12_first_commit and c12_old_promise")
	var daniel_close := Game.rel("daniel", "close")
	ui().choose("send_daniel")
	await pause(0.2)
	check(Game.state["flags"].get("c12_ev_first_commit", "") == "sent_daniel" and Game.rel("daniel", "close") > daniel_close and has_message("설명 칸을 성실하게"), "c12_first_commit records flag, Daniel trust and reply")
	check(_answer_event_chat("c12_old_promise", "share_team"), "answering c12_old_promise succeeds")
	check(Game.state["flags"].get("c12_ev_old_promise", "") == "shared" and has_message("수작업 장부"), "c12_old_promise records flag and Seojin reply")

	# Day 35: c12_desk_share (desk visit by Jiwoo) + c12_next_month (non-blocking chat by Sophie).
	goto_day(35, 9 * 60)
	ev().st()["plan_day"] = -1
	ev().plan_day()
	check("c12_desk_share" in queue_ids() and "c12_next_month" in queue_ids(), "day 35 plans both ch12 day-35 events")
	ev().flush_day()
	await pause(0.8)
	check(ui().card_id() == "c12_desk_share" and _main.visitor_npc() == "jiwoo" and _chat_count("ev_c12_next_month") == 1, "day 35 flush shows Jiwoo desk visit and posts c12_next_month chat")
	ui().choose("shortcut_note")
	await pause(0.7)
	check(_main.visitor_npc() == "" and ev().st()["pending"].is_empty() and Game.state["flags"].get("c12_ev_desk_share", "") == "shortcut_note", "c12_desk_share resolves cleanly and leaves pending empty")
	check(_answer_event_chat("c12_next_month", "weekly_rhythm"), "answering c12_next_month succeeds")
	check(Game.state["flags"].get("c12_ev_next_month", "") == "weekly_rhythm" and ev().st()["pending"].is_empty(), "c12_next_month resolves cleanly without blocking finale")

	# Verify finale choices were never overridden by any of the 8 optional events.
	check(Game.state["flags"].get("employer") == "nexora" and Game.state["flags"].get("ending") == "stayed"
		and Story.evidence.grade("career_focus") == "lead" and Story.evidence.grade("atlas_outcome") == "phased"
		and Game.state["desk"].get("mug") == "mug_nexora",
		"ch11/ch12 optional events preserve finale choices, evidence and desk state")

	# 5. Brightloop (English): employer-adapted text/speakers, English UI, and reload safety.
	Game.lang = "en"
	Game.state["flags"]["employer"] = "brightloop"
	ev().st()["queue"] = []
	ev().st()["pending"] = {}
	var results: Dictionary = Game.state["flags"].get("event_results", {})
	for id in all_ids:
		ev().st()["fired"].erase(id)
		results.erase(id)
	Game.state["flags"]["event_results"] = results
	Game.state["chat"] = []

	goto_day(31, 9 * 60)
	var bl_lunch: Dictionary = ev().card("c11_pre_cutover_lunch")
	check(String(bl_lunch.get("from", "")) == "raon" and "downstairs" in Game.tx(bl_lunch["text"]), "Brightloop swaps c11_pre_cutover_lunch speaker to Raon with English text")
	ev().fire("c11_pre_cutover_lunch")
	check(_chat_count("ev_c11_pre_cutover_lunch") == 1 and has_message("before the cutover window opens"), "Brightloop c11_pre_cutover_lunch renders in English")
	check(_answer_event_chat("c11_pre_cutover_lunch", "join") and has_message("agreed sequence"), "Brightloop c11_pre_cutover_lunch uses Raon's English reply")

	goto_day(34, 9 * 60)
	ev().fire("c12_first_commit")
	await pause(0.2)
	check(ui().card_id() == "c12_first_commit" and "Brightloop" in Game.tx(ev().pending()["text"]), "Brightloop c12_first_commit renders English Brightloop copy")
	Game._save()
	Game.load_game()
	ui().refresh()
	await pause(0.2)
	ev().fire("c12_first_commit")
	check(ui().card_id() == "c12_first_commit", "Brightloop pending c12_first_commit survives reload without error")
	ui().choose("onboarding")
	await pause(0.2)
	check(Game.state["flags"].get("c12_ev_first_commit", "") == "onboarding_note" and has_message("first-PR example"), "English c12_first_commit choice resolves with English reply")

	goto_day(35, 9 * 60)
	ev().st()["plan_day"] = -1
	ev().plan_day()
	ev().flush_day()
	await pause(0.7)
	check(ui().card_id() == "c12_desk_share" and _chat_count("ev_c12_next_month") == 1 and has_message("Once things settle at Brightloop"), "Brightloop day 35 events render English Brightloop copy")
	ui().choose("keep")
	await pause(0.6)
	check(_answer_event_chat("c12_next_month", "rest_days") and has_message("without checking a single thread"), "Brightloop day 35 choices resolve in English")
	check(Game.state["flags"].get("employer") == "brightloop" and Story.evidence.grade("career_focus") == "lead" and Story.evidence.grade("atlas_outcome") == "phased", "Brightloop optional events preserve employer and finale evidence")
	Game.lang = "ko"
