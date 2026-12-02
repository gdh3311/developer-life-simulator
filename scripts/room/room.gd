extends Control
## The desk and office around the monitor, in the toon look (docs/ART_DIRECTION.md).
## One time-of-day preset (scripts/room/lighting.gd) colours the wall, the sky, the city and the desk.

const VIEW := Vector2(1920, 1080)
const DeskItems := preload("res://scripts/room/desk_items.gd")
const DeskModels := preload("res://scripts/room/desk_models.gd")
const CityView := preload("res://scripts/room/city_view.gd")
const Lighting := preload("res://scripts/room/lighting.gd")
## World palette (docs/ART_DIRECTION.md 4.2) for the 2D parts of the room.
const INK := Color("23262e")
const GRAPHITE := Color("474d5c")
const FOG := Color("b7bfcb")
const PAPER := Color("f2ece2")
const OAK := Color("c4945f")
const SAGE := Color("8daa8a")
const CORAL := Color("ff6b4a")
const MODEL_SLOTS := ["plant", "mug", "keyboard", "mouse"]

var monitor_rect := Rect2()   # outer frame of the monitor (set by main)
var screen_glow := 0.0        # 0..1, monitor light on the desk/wall
var time_override := -1.0     # minutes; set during day transitions
var tier := 0                 # workstation tier (0 intern, 1 side monitor, 2 desk mat + nameplate)
var highlight := ""           # toy being dragged in decorating mode (drawn with a glow)
var _models: SubViewport
var _city: SubViewport
var _preview := {}
var _preset := {}             # the current lighting preset


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = VIEW
	_models = DeskModels.new()
	add_child(_models)
	_city = CityView.new()
	add_child(_city)
	Game.time_changed.connect(func(_d: int, _m: int) -> void: refresh_props())
	Game.event.connect(func(kind: String, d: Dictionary) -> void:
		if kind == "purchase":
			# A new keyboard goes straight onto the desk.
			if String(d.get("item", d.get("id", ""))) == "keyboard_rgb":
				DeskItems.equip("keyboard", "kb_rgb")
			refresh_props()
		elif kind == "desk_changed":
			refresh_props()
		if kind in ["ticket_done", "achievement", "pr_merged", "purchase", "promoted", "skill_up", "ai_used", "form_submitted", "arc_stage"]:
			_announce_new_items())
	Game.state_reset.connect(refresh_props)
	refresh_props()


func refresh_props() -> void:
	_models.sync(MODEL_SLOTS, placements(), tier)
	queue_redraw()


func set_preview(placement: Dictionary) -> void:
	_preview = placement
	refresh_props()


func placements() -> Array:
	if _preview.is_empty():
		return DeskItems.placed()
	var current := DeskItems.placed().filter(func(p: Dictionary) -> bool: return p["id"] != _preview["id"])
	current.append(_preview)
	return current


func set_camera_depth(closer: bool) -> void:
	_city.lean(closer)


func prop_bounds(key: String, fallback: Rect2) -> Rect2:
	return _models.bounds_for(key, fallback)


func layout_point(pixel: Vector2) -> Vector2:
	return _models.layout_point(pixel)


func canvas_point(layout: Vector2) -> Vector2:
	return _models.canvas_point(layout)


func pick_prop(pixel: Vector2, keys: Array) -> String:
	return _models.pick(pixel, keys)


## "New desk toy!" — tell the player when something they did unlocked a mat or a toy.
func _announce_new_items() -> void:
	for it in DeskItems.newly_unlocked():
		if it["slot"] in ["decor", "mat"] and it["id"] != "mat_none":
			Sfx.play("promote", 1.3, -8.0)
			Game.notify("dashboard", Game.L("🎁 새 책상 소품", "🎁 New desk item"),
				Game.L("%s · Dashboard의 내 책상에서 배치하세요.", "%s · Arrange it under My desk in Dashboard.") % Game.tx(it["name"]))


func _owns(item: String) -> bool:
	return Game.state["owned"].has(item)


## 0 = night, 1 = full day, with warm tones near sunrise/sunset.
func _now() -> float:
	return time_override if time_override >= 0.0 else float(Game.minutes())


func _daylight() -> float:
	var h := _now() / 60.0
	if h < 6.0 or h > 20.0:
		return 0.0
	if h < 8.0:
		return (h - 6.0) / 2.0
	if h > 17.5:
		return clampf(1.0 - (h - 17.5) / 2.5, 0.0, 1.0)
	return 1.0


func _draw() -> void:
	var day := _daylight()
	_preset = Lighting.at(_now())
	_draw_wall(_preset)
	_draw_window(Rect2(34, 90, 506, 560), _preset)
	_draw_shelf(Rect2(1420, 210, 360, 14), _preset)
	_draw_cork_board(Rect2(1470, 360, 240, 190), _preset)

	# Monitor spill on the wall. The worktop and its lighting are in the desk viewport.
	var desk_y := 900.0
	if screen_glow > 0.0:
		_radial(Vector2(VIEW.x / 2.0, 470), Vector2(1050, 620), Color(0.62, 0.77, 1.0, 0.10 * float(_preset["monitor"]) * screen_glow))
	_models.lighting(_preset, screen_glow)
	draw_texture_rect(_models.get_texture(), DeskModels.AREA, false)
	_draw_room_items(day, desk_y)


## Wall colour of the hour, with a slightly deeper band behind the desk and a skirting line.
func _draw_wall(p: Dictionary) -> void:
	var wall: Color = p["wall"]
	draw_rect(Rect2(-400, -400, VIEW.x + 800, 1400), wall)
	draw_rect(Rect2(-400, 700, VIEW.x + 800, 400), wall.darkened(0.06))
	draw_rect(Rect2(-400, 696, VIEW.x + 800, 4), wall.darkened(0.14))


## Things on the wall share the room's light: their colours are multiplied by this.
func _wall_light(p: Dictionary) -> Color:
	return (p["shadow"] as Color).lerp(Color.WHITE, 0.55)


func _draw_shelf(r: Rect2, p: Dictionary) -> void:
	var shade := _wall_light(p)
	draw_rect(Rect2(r.position + Vector2(6, r.size.y), Vector2(r.size.x, 6)), (p["wall"] as Color).darkened(0.18))
	draw_rect(r, OAK * shade)
	var x := r.position.x + 16
	var colors := [GRAPHITE, PAPER, SAGE, FOG, CORAL, GRAPHITE, OAK.darkened(0.25), PAPER, SAGE.darkened(0.3)]
	for i in 9:
		var w := 14.0 + (i * 7 % 9)
		var h := 70.0 + (i * 13 % 30)
		var book := Rect2(x, r.position.y - h, w, h)
		draw_rect(book, (colors[i] as Color) * shade)
		draw_rect(book, INK.lerp(colors[i], 0.4) * shade, false, 2.0)
		x += w + 3
	var clock := Vector2(r.end.x - 60, r.position.y - 26)
	draw_circle(clock, 26, GRAPHITE * shade)
	draw_circle(clock, 20, PAPER * shade)
	var minutes := _now()
	var hour_angle := TAU * fmod(minutes / 720.0, 1.0) - PI / 2
	var minute_angle := TAU * fmod(minutes / 60.0, 1.0) - PI / 2
	draw_line(clock, clock + Vector2(cos(hour_angle), sin(hour_angle)) * 10, INK, 3.0, true)
	draw_line(clock, clock + Vector2(cos(minute_angle), sin(minute_angle)) * 15, CORAL, 2.0, true)


## A cork board with pinned cards (it replaces the old poster).
func _draw_cork_board(r: Rect2, p: Dictionary) -> void:
	var shade := _wall_light(p)
	draw_rect(Rect2(r.position + Vector2(8, 8), r.size), (p["wall"] as Color).darkened(0.16))
	draw_rect(r.grow(8), OAK.darkened(0.3) * shade)
	draw_rect(r, OAK.lightened(0.18) * shade)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 70:
		draw_circle(r.position + Vector2(rng.randf() * r.size.x, rng.randf() * r.size.y), 1.6, OAK.darkened(0.12) * shade)
	draw_rect(r.grow(8), INK * shade, false, 2.0)
	var cards := [[Rect2(18, 16, 92, 70), PAPER, -0.05], [Rect2(126, 24, 96, 62), SAGE.lightened(0.35), 0.04],
		[Rect2(40, 104, 120, 66), OAK.lightened(0.5), 0.02]]
	for c: Array in cards:
		var card: Rect2 = c[0]
		var xf := Transform2D(float(c[2]), r.position + card.get_center())
		draw_set_transform_matrix(xf)
		var local := Rect2(-card.size / 2.0, card.size)
		draw_rect(Rect2(local.position + Vector2(3, 4), local.size), (p["wall"] as Color).darkened(0.25) * shade)
		draw_rect(local, (c[1] as Color) * shade)
		draw_rect(local, INK.lerp(c[1], 0.5) * shade, false, 1.5)
		for line in 3:
			var y := local.position.y + 18 + line * 12
			draw_line(Vector2(local.position.x + 10, y), Vector2(local.end.x - 14 - line * 10, y), GRAPHITE.lerp(c[1], 0.35) * shade, 2.0)
		draw_circle(Vector2(0, local.position.y + 5), 5, CORAL * shade)
		draw_set_transform_matrix(Transform2D.IDENTITY)




func _draw_room_items(day: float, desk_y: float) -> void:
	if _owns("neon"):
		_draw_neon(Vector2(1700, 120))
	if _owns("plant_big"):
		_draw_monstera(Vector2(1830, 1000))
	if tier < 1 and not _models.visible_model("work_lamp"):
		_draw_lamp(Vector2(1640, desk_y), day)
	var mat_item := DeskItems.equipped("mat")
	if not _models.visible_model("mat") and not mat_item.is_empty() and mat_item["id"] != "mat_none":
		_draw_slot("mat", func() -> void: pass)
	if _owns("coffee_machine"):
		_draw_coffee_machine(Vector2(560, desk_y))
	if _owns("figure"):
		_draw_figure(Vector2(1380, desk_y))
	if _owns("headphones"):
		_draw_headphones(Vector2(1500, desk_y))
	# Custom PNG/SVG items and missing model fallbacks retain their original footprint.
	var layers: Array = []
	var fallbacks := {
		"plant": func() -> void: _draw_plant(Vector2(250, desk_y)),
		"mug": func() -> void: _draw_mug(Vector2(420, desk_y)),
		"keyboard": func() -> void: _draw_keyboard(Vector2(VIEW.x / 2.0, desk_y + 58)),
		"mouse": func() -> void: _draw_mouse(Vector2(VIEW.x / 2.0 + 470, desk_y + 70)),
	}
	for slot in fallbacks:
		if not _models.visible_model(slot):
			var it := DeskItems.equipped(slot)
			var bottom := DeskItems.rect_for(it).end.y if not it.is_empty() else desk_y
			layers.append([bottom, slot, null])
	for p in placements():
		var it := DeskItems.item(String(p["id"]))
		if not it.is_empty() and DeskItems.unlocked(it) and not _models.visible_model(it["id"]):
			layers.append([float(p["y"]), "", p])
	layers.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for layer in layers:
		if layer[2] == null:
			_draw_slot(layer[1], fallbacks[layer[1]])
		else:
			_draw_decor(layer[2])
	if monitor_rect.size != Vector2.ZERO:
		if _owns("light_bar"):
			_draw_light_bar()
	if highlight != "" and _models.visible_model(highlight):
		var bounds := prop_bounds(highlight, Rect2())
		draw_line(bounds.end - Vector2(bounds.size.x, 0), bounds.end, Color("cdb280"), 1.5, true)


func _draw_window(r: Rect2, p: Dictionary) -> void:
	_vgradient(r, p["sky_top"], p["sky_bottom"])
	if _city.available:
		_city.light(p)
		draw_texture_rect(_city.get_texture(), r, false)
	_draw_window_frame(r, p)


## Blinds, a painted frame in the wall's light (Fog by day, darker at night) and the sill.
func _draw_window_frame(r: Rect2, p: Dictionary) -> void:
	var shade := _wall_light(p)
	var y := r.position.y + 8
	while y < r.position.y + r.size.y * 0.38:
		draw_rect(Rect2(r.position.x, y, r.size.x, 3), Color(PAPER * shade, 0.22))
		y += 14
	var frame := FOG * shade
	draw_rect(r, frame, false, 10.0)
	draw_rect(r.grow(6), INK.lerp(p["wall"], 0.35), false, 4.0)
	draw_line(r.position + Vector2(2, 3), Vector2(r.end.x - 2, r.position.y + 3), PAPER * shade, 2.0)
	draw_rect(Rect2(r.position.x + r.size.x / 2.0 - 4, r.position.y, 8, r.size.y), frame)
	draw_rect(Rect2(r.position.x - 18, r.end.y + 4, r.size.x + 36, 14), (p["wall"] as Color).darkened(0.12))
	draw_rect(Rect2(r.position.x - 18, r.end.y + 4, r.size.x + 36, 14), INK.lerp(p["wall"], 0.35), false, 2.0)




func _draw_lamp(base: Vector2, day: float) -> void:
	var on := 1.0 - day * 0.7
	# light cone
	draw_colored_polygon(PackedVector2Array([base + Vector2(-120, -330), base + Vector2(-60, -330), base + Vector2(60, 0), base + Vector2(-330, 0)]),
		Color(1.0, 0.82, 0.5, 0.06 * on))
	_radial(base + Vector2(-140, 6), Vector2(260, 40), Color(1.0, 0.8, 0.45, 0.25 * on))
	draw_rect(Rect2(base.x - 46, base.y - 12, 92, 12), Color("1c1f26"))
	draw_line(base + Vector2(0, -12), base + Vector2(40, -220), Color("2b2f38"), 8.0, true)
	draw_line(base + Vector2(40, -220), base + Vector2(-80, -320), Color("2b2f38"), 8.0, true)
	draw_colored_polygon(PackedVector2Array([base + Vector2(-140, -350), base + Vector2(-50, -330), base + Vector2(-70, -300), base + Vector2(-130, -315)]), Color("343a46"))
	draw_circle(base + Vector2(-95, -318), 9, Color(1.0, 0.9, 0.6, 0.4 + 0.6 * on))


## Draw the equipped asset for a desk slot; fall back to the vector drawing if it can't load.
func _draw_slot(slot: String, fallback: Callable) -> void:
	var it := DeskItems.equipped(slot)
	var tex := DeskItems.texture(it) if not it.is_empty() else null
	if tex == null:
		fallback.call()
		return
	var live: bool = _models.visible_model(slot)
	var r: Rect2 = prop_bounds(slot, DeskItems.rect_for(it))
	# Soft contact shadow so rendered items sit on the desk instead of floating over it.
	var foot := Vector2(r.get_center().x, r.end.y - r.size.y * (0.08 if slot in ["keyboard", "mouse"] else 0.03))
	_radial(foot, Vector2(r.size.x * 0.55, maxf(10.0, r.size.y * 0.12)), _contact_shadow(0.42))
	if live:
		return
	# Renders are lit like a bright room; dim them a little with the evening.
	var shade := lerpf(0.78, 1.0, _daylight())
	draw_texture_rect(tex, r, false, Color(shade, shade * 0.99, shade * 1.02))


## A placed toy: base centre at (x, y), with the same contact shadow and evening shade as slot items.
func _draw_decor(p: Dictionary) -> void:
	var it := DeskItems.item(String(p["id"]))
	var tex := DeskItems.texture(it)
	if tex == null:
		return
	var id: String = p["id"]
	var r := prop_bounds(id, DeskItems.decor_rect(it, Vector2(float(p["x"]), float(p["y"]))))
	if String(p["id"]) == highlight:
		_radial(Vector2(r.get_center().x, r.end.y - 4), Vector2(r.size.x * 0.9, 18), Color(1.0, 0.85, 0.4, 0.35))
	_radial(Vector2(r.get_center().x, r.end.y - 3), Vector2(r.size.x * 0.55, maxf(8.0, r.size.y * 0.1)), _contact_shadow(0.45))
	if _models.visible_model(id):
		return
	var shade := lerpf(0.78, 1.0, _daylight())
	draw_texture_rect(tex, r, false, Color(shade, shade * 0.99, shade * 1.02))


## Soft shadow under a prop, in the hour's shadow tint.
func _contact_shadow(alpha: float) -> Color:
	if _preset.is_empty():
		return Color(0, 0, 0, alpha * 0.5)
	return Color((_preset["shadow"] as Color).darkened(0.45), alpha * 0.55)


func equipped_texture(slot: String) -> Texture2D:
	var it := DeskItems.equipped(slot)
	return DeskItems.texture(it) if not it.is_empty() else null


func _draw_plant(base: Vector2) -> void:
	var leaf := Color("2f6b45")
	for i in 7:
		var a := deg_to_rad(-150 + i * 20)
		var tip := base + Vector2(0, -60) + Vector2(cos(a), sin(a)) * (90 + (i % 3) * 18)
		var mid := (base + Vector2(0, -60) + tip) / 2.0
		var n := (tip - base).orthogonal().normalized() * 14
		draw_colored_polygon(PackedVector2Array([base + Vector2(0, -60), mid + n, tip, mid - n]), leaf.lightened(0.08 * (i % 3)))
	draw_colored_polygon(PackedVector2Array([base + Vector2(-44, -70), base + Vector2(44, -70), base + Vector2(34, 0), base + Vector2(-34, 0)]), Color("c2734f"))
	draw_rect(Rect2(base.x - 48, base.y - 78, 96, 10), Color("d48562"))


func _draw_mug(base: Vector2) -> void:
	draw_rect(Rect2(base.x - 30, base.y - 70, 60, 70), Color("e8e2d6"))
	draw_rect(Rect2(base.x - 30, base.y - 70, 60, 8), Color("cfc8bb"))
	draw_arc(base + Vector2(32, -36), 16, -PI / 2, PI / 2, 16, Color("e8e2d6"), 7.0, true)
	draw_string(get_theme_default_font(), base + Vector2(-20, -26), "{ }", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("4f8cff"))


func _draw_keyboard(c: Vector2) -> void:
	var top := 300.0
	var bottom := 340.0
	var h := 64.0
	draw_colored_polygon(PackedVector2Array([c + Vector2(-top, -h / 2), c + Vector2(top, -h / 2), c + Vector2(bottom, h / 2), c + Vector2(-bottom, h / 2)]), Color("1b1e25"))
	for row in 4:
		var t := (row + 0.5) / 4.0
		var y := c.y - h / 2 + 8 + row * 13.5
		var half := lerpf(top, bottom, t) - 14
		var keys := 15
		var kw := (half * 2) / keys
		for k in keys:
			var key_col := Color("2a2e38")
			if _owns("keyboard_rgb"):
				key_col = Color.from_hsv(fmod(float(k) / keys + row * 0.07, 1.0), 0.7, 0.9)
			draw_rect(Rect2(c.x - half + k * kw + 1.5, y, kw - 3, 10), key_col)
	draw_rect(Rect2(c.x - 120, c.y + h / 2 - 12, 240, 8), Color("2a2e38"))


func _draw_mouse(c: Vector2) -> void:
	draw_rect(Rect2(c.x - 70, c.y - 34, 140, 80), Color("15171d"))
	draw_circle(c, 18, Color("1f2229"))
	draw_rect(Rect2(c.x - 18, c.y - 4, 36, 22), Color("1f2229"))
	draw_line(c + Vector2(0, -16), c + Vector2(0, -2), Color("2e323c"), 2.0)


func _draw_neon(p: Vector2) -> void:
	var font := get_theme_default_font()
	for i in 4:
		draw_string(font, p + Vector2(-i, i), "</>", HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color(1.0, 0.3, 0.8, 0.08))
	draw_string(font, p, "</>", HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color(1.0, 0.55, 0.9))
	_radial(p + Vector2(55, -20), Vector2(160, 90), Color(1.0, 0.3, 0.8, 0.12))


func _draw_monstera(base: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([base + Vector2(-50, -90), base + Vector2(50, -90), base + Vector2(40, 0), base + Vector2(-40, 0)]), Color("3f3f46"))
	for i in 6:
		var a := deg_to_rad(-160 + i * 28)
		var c := base + Vector2(0, -100) + Vector2(cos(a), sin(a)) * 150
		draw_circle(c, 52, Color("1f5f3a").lightened(0.06 * (i % 3)))
		draw_line(base + Vector2(0, -90), c, Color("2f6b45"), 5.0)


func _draw_coffee_machine(base: Vector2) -> void:
	draw_rect(Rect2(base.x - 40, base.y - 120, 80, 120), Color("1f2228"))
	draw_rect(Rect2(base.x - 30, base.y - 110, 60, 30), Color("3b3f4a"))
	draw_circle(base + Vector2(18, -95), 5, Color("3ddc84"))
	draw_rect(Rect2(base.x - 16, base.y - 40, 32, 34), Color("e8e2d6"))


func _draw_figure(base: Vector2) -> void:
	draw_rect(Rect2(base.x - 18, base.y - 46, 36, 30), Color("5b8cff"))
	draw_rect(Rect2(base.x - 14, base.y - 70, 28, 22), Color("94a3b8"))
	draw_circle(base + Vector2(-6, -60), 3, Color("38bdf8"))
	draw_circle(base + Vector2(6, -60), 3, Color("38bdf8"))
	draw_line(base + Vector2(0, -70), base + Vector2(0, -80), Color("94a3b8"), 2.0)
	draw_circle(base + Vector2(0, -82), 3, Color("ff6b8a"))
	draw_rect(Rect2(base.x - 14, base.y - 16, 10, 16), Color("334155"))
	draw_rect(Rect2(base.x + 4, base.y - 16, 10, 16), Color("334155"))


func _draw_headphones(base: Vector2) -> void:
	draw_arc(base + Vector2(0, -20), 44, PI, TAU, 24, Color("2b2f38"), 8.0, true)
	draw_rect(Rect2(base.x - 56, base.y - 34, 24, 34), Color("3b3f4a"))
	draw_rect(Rect2(base.x + 32, base.y - 34, 24, 34), Color("3b3f4a"))


func _draw_light_bar() -> void:
	var r := monitor_rect
	var bar := Rect2(r.position.x + r.size.x * 0.32, r.position.y - 14, r.size.x * 0.36, 12)
	draw_rect(bar, Color("1c1f26"))
	draw_rect(Rect2(bar.position.x + 6, bar.end.y - 3, bar.size.x - 12, 3), Color(1.0, 0.95, 0.85, 0.9))
	_radial(Vector2(bar.get_center().x, 900), Vector2(520, 70), Color(1.0, 0.95, 0.85, 0.12))


# --- drawing helpers ------------------------------------------------------------

func _vgradient(r: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))


func _radial(center: Vector2, radius: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var steps := 48
	pts.append(center)
	cols.append(color)
	for i in steps + 1:
		var a := TAU * i / steps
		pts.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
		cols.append(Color(color, 0.0))
	# triangle fan
	for i in range(1, steps + 1):
		draw_polygon(PackedVector2Array([pts[0], pts[i], pts[i + 1]]), PackedColorArray([cols[0], cols[i], cols[i + 1]]))
