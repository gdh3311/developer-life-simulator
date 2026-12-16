extends Node
## Ending composer (scripts/story/epilogue.gd):
##  - the roadmap's eight representative saves (NEXORA/Brightloop × technical/lead × prevent/recover)
##    each produce a complete ending, and all eight differ;
##  - the remaining career rules (mentor, own path, steady) and the fragile service afterword;
##  - colleagues: 4–6 lines, only people the player knows, best known first; compose() is pure;
##  - in the game: the chapter 6 ending offers "See the ending so far", which opens the ending
##    screen, and "Back to the desktop" closes it.

const MainScene := preload("res://scenes/main.tscn")
const Epilogue := preload("res://scripts/story/epilogue.gd")
var _checks := 0
var _failures := 0


func _ready() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	_checks += 1
	print("EP_CHECK: ", message, " = ", ok)
	if not ok:
		_failures += 1
		push_error(message)


func pause(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _fresh(employer: String, focus: String, profile: String) -> void:
	Game.reset_state()
	Game.lang = "ko"
	Game.state["day"] = 18
	Game.state["flags"]["employer"] = employer
	Game.state["rel"]["jiwoo"] = {"tech": 40, "work": 40, "close": 30, "agree": 30}
	Game.state["rel"]["raon"] = {"tech": 70, "work": 70, "close": 50, "agree": 40}
	Story.evidence = Story.Evidence.new()
	var ev = Story.evidence
	ev.set_grade("career_focus", focus, "test")
	if profile == "prevent":
		ev.set_grade("idempotency_evidence", "concurrent", "test")
		ev.set_grade("ledger_evidence", "reconciled", "test")
	else:
		ev.set_grade("idempotency_evidence", "sequential", "test")
		ev.set_grade("atlas_outcome", "restored", "test")


func _run() -> void:
	if not String(ProjectSettings.get_setting("application/config/name")).begins_with("codien-gameplay-qa-"):
		get_tree().quit(2)
		return
	_eight()
	_final_eight()
	_rules()
	_colleagues()
	await _in_game()
	finish()


func _eight() -> void:
	var seen := {}
	for employer in ["nexora", "brightloop"]:
		for focus in ["technical", "lead"]:
			for profile in ["prevent", "recover"]:
				_fresh(employer, focus, profile)
				var e: Dictionary = Epilogue.new().compose()
				var tag := "%s/%s/%s" % [employer, focus, profile]
				var complete: bool = e["career"] in Epilogue.CAREERS and e["service"] in Epilogue.SERVICES \
					and Game.tx(e["career_text"]["body"]) != "" and Game.tx(e["life"]) != "" and Game.tx(e["desk"]).contains("키보드") \
					and (e["colleagues"] as Array).size() >= 4 and (e["colleagues"] as Array).size() <= 6 and not (e["record"] as Array).is_empty()
				check(complete, tag + ": a complete ending (career, service, 4–6 colleagues, life, desk, record)")
				check(e["service"] == ("stable" if profile == "prevent" else "restored"), tag + ": prevented → stable, recovered → restored (%s)" % e["service"])
				check(String(e["career"]).ends_with("elsewhere") == (employer == "brightloop") and String(e["career"]).begins_with(focus), tag + ": career follows focus and employer (%s)" % e["career"])
				check(e["provisional"], tag + ": marked provisional before chapter 12")
				seen[e["career"] + "+" + e["service"]] = true
	check(seen.size() == 8, "the eight representative saves give eight different endings (%d)" % seen.size())


## Chapter 12: eight finished saves, one per path the fourth-year talk and the cutover can lead to.
## Each must close on a different, non-provisional ending, and the gift must reach the desk line.
const FINALS := [
	# [employer, focus, profile, path, mentoring, gift to]
	["nexora", "lead", "prevent", "lead", "explained", "jiwoo"],
	["brightloop", "lead", "recover", "lead", "explained", "bom"],
	["nexora", "technical", "prevent", "technical", "explained", "sophie"],
	["brightloop", "technical", "recover", "technical", "explained", "jiwoo"],
	["nexora", "technical", "prevent", "technical", "independent", "bom"],
	["nexora", "technical", "prevent", "move", "explained", "sophie"],
	["brightloop", "lead", "prevent", "small", "explained", "jiwoo"],
	["nexora", "lead", "recover", "rest", "explained", "bom"],
]


func _final_eight() -> void:
	var seen := {}
	for f in FINALS:
		_fresh(f[0], f[1], f[2])
		Game.state["day"] = 35
		Story.evidence.set_grade("mentoring_evidence", f[4], "test")
		Game.state["flags"]["c12"] = {"path": f[3], "gift": {"item": "note", "to": f[5]}}
		var e: Dictionary = Epilogue.new().compose()
		var tag := "final %s/%s/%s/%s" % [f[0], f[1], f[2], f[3]]
		check(not e["provisional"], tag + ": the final ending is not provisional")
		check(Game.tx(e["desk"]).contains(Game.npc_name(f[5])), tag + ": the desk line names who got the gift")
		seen[e["career"] + "+" + e["service"] + "+" + Game.tx(e["life"])] = true
	check(seen.size() == 8, "eight finished saves give eight different final endings (%d)" % seen.size())
	_fresh("nexora", "lead", "recover")
	Game.state["day"] = 35
	Game.state["flags"]["c12"] = {"path": "rest"}
	check(Game.tx(Epilogue.new().compose()["life"]).contains("한 달"), "the rest path changes the life line")
	Game.state["flags"]["c12"] = {"path": "move"}
	check(Epilogue.new().compose()["career"] == "lead_elsewhere", "moving on from NEXORA as a lead → leading elsewhere")


func _rules() -> void:
	_fresh("nexora", "undecided", "prevent")
	var e: Dictionary = Epilogue.new().compose()
	check(e["career"] == "steady", "no decision yet → 'not decided yet'")
	Story.evidence.set_grade("mentoring_evidence", "independent", "test")
	check(Epilogue.new().compose()["career"] == "mentor", "a junior who works independently → the mentor scene")
	Story.evidence.set_grade("career_focus", "lead", "test")
	check(Epilogue.new().compose()["career"] == "lead_here", "choosing to lead outranks mentoring")
	_fresh("nexora", "undecided", "prevent")
	Story.career.st()["achievements"]["game_dev"] = Game.day()
	check(Epilogue.new().compose()["career"] == "own_path", "a game made after hours → the side-project scene")
	Game.reset_state()
	Story.evidence = Story.Evidence.new()
	check(Epilogue.new().compose()["service"] == "fragile", "no evidence at all → the fragile service afterword")


func _colleagues() -> void:
	_fresh("brightloop", "technical", "prevent")
	Epilogue.new().compose()  # first read creates the lazy desk/career defaults
	var before := JSON.stringify(Game.state)
	var lines: Array = Epilogue.new().compose()["colleagues"]
	check(JSON.stringify(Game.state) == before, "compose() changes nothing in the save")
	check(lines[0]["npc"] == "raon", "the best-known teammate comes first (%s)" % lines[0]["npc"])
	var ids: Array = lines.map(func(l: Dictionary) -> String: return l["npc"])
	check(not ids.has("hana") and not ids.has("taeseok"), "people the player never worked with are left out")
	check(Game.tx(lines[0]["text"]).contains("먼저 메시지"), "high trust reads as 'messages you first'")
	check(lines.size() == 6, "at most six colleague lines (%d)" % lines.size())


## The real path: chapter 6 ending → "See the ending so far" → ending screen → back.
func _in_game() -> void:
	_fresh("brightloop", "technical", "recover")
	Game.state["player_name"] = "Ending Tester"
	var main := MainScene.instantiate()
	get_tree().root.add_child(main)
	var deadline := Time.get_ticks_msec() + 15000
	while not main._screen_powered and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	await pause(0.9)
	var desktop = main._desktop
	desktop._boot.visible = false
	desktop._show_day_summary()
	desktop._show_chapter6_ending()
	await get_tree().process_frame
	var button := desktop.find_child("EpilogueButton", true, false) as Button
	check(button != null, "the chapter 6 ending offers the ending so far (no chapter 7 yet)")
	if button == null:
		main.queue_free()
		return
	button.pressed.emit()
	await get_tree().process_frame
	var view: Control = desktop.find_child("EpilogueView", true, false)
	check(view != null and view.find_child("CareerCard", true, false) != null, "the ending screen opens with the career scene")
	var texts: Array = view.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	var joined := " | ".join(texts)
	check(joined.contains("Brightloop에서 깊이 파는 사람") and joined.contains("한 번은 다시 무너졌다") and joined.contains("임시 결말"), "it shows the composed career, service and the provisional note")
	if "--screenshots" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("CODIEN_QA_OUTPUT").path_join("epilogue.png"))
	var back: Button = null
	for b in view.find_children("*", "Button", true, false):
		if (b as Button).text == "데스크톱으로 돌아가기":
			back = b
	back.pressed.emit()
	await get_tree().process_frame
	check(desktop._overlay == null and not desktop._day_transitioning, "'Back to the desktop' closes the ending")
	main.queue_free()
	await pause(0.5)


func finish() -> void:
	print("EPILOGUE_QA: %d checks, %d failures" % [_checks, _failures])
	await get_tree().create_timer(0.1, true, false, true).timeout
	Sfx.stop_all()
	for player in Sfx._players + [Sfx._featured] + Sfx._score_players.values():
		player.stream = null
	await get_tree().create_timer(0.3, true, false, true).timeout
	get_tree().quit(0 if _failures == 0 else 1)
