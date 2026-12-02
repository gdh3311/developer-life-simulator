extends Node
## Art direction (docs/ART_DIRECTION.md): the seated desk at four times of day, plain and decorated
## with shop props. Checks the presets, the palette snapping, the toon materials on every prop, the
## city and the nameplate. With --screenshots it saves each frame and one sheet (art_compare.png:
## plain desk on top, decorated below, morning → night).

const MainScene := preload("res://scenes/main.tscn")
const Lighting := preload("res://scripts/room/lighting.gd")
const DeskItems := preload("res://scripts/room/desk_items.gd")
const DeskModels := preload("res://scripts/room/desk_models.gd")
const TIMES := [["morning", 8 * 60 + 30], ["day", 13 * 60], ["dusk", 18 * 60 + 15], ["night", 21 * 60 + 30]]
const ROWS := ["plain", "decorated"]
var _checks := 0
var _failures := 0
var _main: Control
var _shots := {}


func _ready() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	_checks += 1
	print("ART_CHECK: ", message, " = ", ok)
	if not ok:
		_failures += 1
		push_error(message)


func pause(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _screens() -> bool:
	return "--screenshots" in OS.get_cmdline_user_args()


func _run() -> void:
	if not String(ProjectSettings.get_setting("application/config/name")).begins_with("codien-gameplay-qa-"):
		get_tree().quit(2)
		return
	_presets()
	_palette()
	Game.reset_state()
	Game.state["player_name"] = "Art Tester"
	Game.state["rank"] = 2
	Game.set_time(9 * 60)
	_main = MainScene.instantiate()
	get_tree().root.add_child.call_deferred(_main)
	var deadline := Time.get_ticks_msec() + 15000
	while (_main == null or not _main.is_inside_tree() or not _main._screen_powered) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	await pause(0.9)
	_main._desktop._boot.visible = false
	_main._desktop._toasts.hide()
	Game.emit_event("promoted", {})
	await pause(0.8)
	check(_main._room.tier == 2, "the desk has the mat, nameplate and side monitor")
	var models = _main._room._models
	check((models._plate[0] as ShaderMaterial).get_shader_parameter("albedo") == DeskModels.PAPER, "a Junior II nameplate is paper with a coral edge")
	check(_main._room._city.available, "the 3D city is in the window")

	for t: Array in TIMES:
		await _shoot("plain", t[0], float(t[1]))
	_decorate()
	await pause(0.4)
	for t: Array in TIMES:
		await _shoot("decorated", t[0], float(t[1]))

	var toon := 0
	var other := 0
	for mesh: MeshInstance3D in models._props.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.get_surface_override_material_count():
			var m := mesh.get_active_material(i)
			if m is ShaderMaterial and (m as ShaderMaterial).shader == models.TOON:
				toon += 1
			elif m is BaseMaterial3D and (m as BaseMaterial3D).albedo_color.a >= 0.99:
				other += 1
	check(toon > 30 and other == 0, "every opaque prop surface uses the toon shader (%d toon, %d other)" % [toon, other])
	Game.state["rank"] = 3
	_main._room.refresh_props()
	check((models._plate[0] as ShaderMaterial).get_shader_parameter("albedo") == DeskModels.FOG, "from Mid-level the nameplate turns metal")
	if _screens():
		_sheet()
	await _ui_modes()
	finish()


## The OS in both colour modes: a fresh desk per mode with three apps open and a toast.
func _ui_modes() -> void:
	const UITheme := preload("res://scripts/ui/ui_theme.gd")
	check((await Workspace.prepare()).get("ok", false), "the company repository is mounted for DevIDE")
	for mode in ["light", "dark"]:
		_main.queue_free()
		await get_tree().process_frame
		UITheme.set_mode(mode)
		check(UITheme.TEXT == UITheme.INK and UITheme.BG2 == UITheme.SURFACE, "%s: old colour names follow the tokens" % mode)
		check((UITheme.TEXT.get_luminance() < 0.3) == (mode == "light"), "%s: text is dark on paper, light on ink" % mode)
		_main = MainScene.instantiate()
		get_tree().root.add_child(_main)
		var deadline := Time.get_ticks_msec() + 15000
		while not _main._screen_powered and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
		await pause(0.9)
		_main._desktop._boot.visible = false
		_main._room.time_override = 13 * 60 if mode == "light" else 21 * 60 + 30
		_main._apply_view("close", true)
		for app in ["dashboard", "docs", "ide"]:
			_main._desktop.open_app(app)
			await pause(0.25)
		Game.notify("dashboard", "📒 내 기록", "중복 요청 처리 → 동시 요청까지 확인")
		await pause(0.6)
		check(_main._desktop.top_window_app() == "ide", "%s: apps open on the desk" % mode)
		check(UITheme.font() is FontFile and UITheme.font(true) is FontFile, "bundled Pretendard and D2Coding load")
		if _screens():
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			check(image.save_png(OS.get_environment("CODIEN_QA_OUTPUT").path_join("ui_%s.png" % mode)) == OK, "exported ui " + mode)
		# Each app on its own, maximized, for a closer look at the colours inside it.
		_main._desktop._toasts.hide()
		Story.delegation.open({"id": "art_check", "title": {"ko": "이 확인은 누가 할까요?", "en": "Who takes these checks?"},
			"intro": {"ko": "반나절 자리를 비우기 전에 확인을 나눕니다.", "en": "Split the checks before half a day away."},
			"people": ["mina", "daniel"], "pieces": [{"id": "smoke", "text": {"ko": "배송비 스모크 테스트", "en": "Shipping fee smoke test"}, "kind": "tech", "size": 2, "hours": 1}]})
		Game.say("daniel", "PR 올라오면 알려 주세요. 오늘은 리뷰 시간이 있어요.")
		for app in ["dashboard", "docs", "chat", "codehub", "terminal", "browser", "tasks", "monitor"]:
			_main._desktop.open_app(app)
			await pause(0.3)
			var win = _main._desktop._open.get(app)
			if win != null and not win._maximized:
				win.toggle_maximize()
				await pause(0.2)
			if _screens():
				await RenderingServer.frame_post_draw
				var shot := get_viewport().get_texture().get_image()
				shot.save_png(OS.get_environment("CODIEN_QA_OUTPUT").path_join("ui_%s_%s.png" % [mode, app]))
	UITheme.set_mode("light")
	# Close the windows and free the desk before quitting so nothing is left for the exit leak check.
	_main.queue_free()
	await pause(0.5)


func _presets() -> void:
	var day := Lighting.at(13 * 60)
	var night := Lighting.at(23 * 60)
	check((day["wall"] as Color).get_luminance() > (night["wall"] as Color).get_luminance() + 0.3, "the wall is light by day and dark at night")
	check(float(night["monitor"]) > float(day["monitor"]) and float(night["night"]) == 1.0, "the monitor is the main light at night, and the city's windows are lit")
	var dusk := Lighting.at(18 * 60 + 15)
	check((dusk["key"] as Color).r > (dusk["key"] as Color).b + 0.3, "dusk light is warm")
	var mid := Lighting.at(17 * 60)
	check(mid["wall"] != day["wall"] and mid["wall"] != dusk["wall"], "the clock blends between presets")


func _palette() -> void:
	var yellow := Color("ffd21f")
	var snapped := DeskModels.palette_color(yellow)
	check(snapped != yellow and snapped.s < yellow.s, "a saturated yellow is pulled toward the palette (less saturated)")
	check(DeskModels.palette_color(DeskModels.CORAL).is_equal_approx(DeskModels.CORAL), "palette colours stay as they are")
	check(DeskModels.palette_shades().size() == DeskModels.PALETTE.size() * 7, "seven lightness steps per palette colour")


## Shop props on the desk: an RGB keyboard, a gaming mouse, a cactus and four toys.
func _decorate() -> void:
	Game.state["owned"]["keyboard_rgb"] = true
	Game.state["tickets"] = {"done": {"t1": true}}
	for a in ["moonlight", "launch", "game_dev", "perfect_day", "specialist"]:
		Story.career.st()["achievements"][a] = Game.day()
	DeskItems.equip("keyboard", "kb_rgb")
	DeskItems.equip("mouse", "mouse_gaming")
	DeskItems.equip("plant", "plant_cactus")
	var spots := {"decor_duck": Vector2(270, 1050), "decor_lucky_cat": Vector2(1610, 1000), "decor_rocket": Vector2(1790, 1030), "decor_trophy": Vector2(1530, 1068)}
	for id in spots:
		check(DeskItems.place(id, spots[id]), "placed " + id)
	_main._room.refresh_props()


func _shoot(row: String, name: String, minutes: float) -> void:
	_main._room.time_override = minutes
	_main._room.queue_redraw()
	for i in 4:
		await get_tree().process_frame
	if not _screens():
		return   # headless runs never draw, so frame_post_draw would never come
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	_shots[row + "_" + name] = image
	check(image.save_png(OS.get_environment("CODIEN_QA_OUTPUT").path_join("art_%s_%s.png" % [row, name])) == OK, "exported %s %s" % [row, name])


func _sheet() -> void:
	var cell := Vector2i(480, 270)
	var gap := 8
	var sheet := Image.create(cell.x * 4 + gap * 5, cell.y * ROWS.size() + gap * (ROWS.size() + 1), false, Image.FORMAT_RGBA8)
	sheet.fill(Color("1b1d22"))
	for row in ROWS.size():
		for col in TIMES.size():
			var shot: Image = _shots.get(ROWS[row] + "_" + String(TIMES[col][0]))
			if shot != null:
				var small := shot.duplicate() as Image
				small.convert(Image.FORMAT_RGBA8)
				small.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(small, Rect2i(Vector2i.ZERO, cell), Vector2i(gap + col * (cell.x + gap), gap + row * (cell.y + gap)))
	check(sheet.save_png(OS.get_environment("CODIEN_QA_OUTPUT").path_join("art_compare.png")) == OK, "exported the comparison sheet")


func finish() -> void:
	print("ART_QA: %d checks, %d failures" % [_checks, _failures])
	await get_tree().create_timer(0.1, true, false, true).timeout
	Sfx.stop_all()
	for player in Sfx._players + [Sfx._featured] + Sfx._score_players.values():
		player.stream = null
	await get_tree().create_timer(0.3, true, false, true).timeout
	get_tree().quit(0 if _failures == 0 else 1)
