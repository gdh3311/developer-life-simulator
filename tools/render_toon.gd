extends Node
## Art direction step 5: every picture in the game comes out of the same toon pipeline as the desk.
## Renders, with the desk's own shader, outlines, palette and time-of-day presets:
##   - one transparent thumbnail per desk item (content/desk/<id>.png, same pixel size as before),
##   - content/web/editorial.png: four article pictures in a 2×2 sheet (the browser crops quadrants).
## Needs a window (not --headless) and the autoloads, so it runs as a scene. From a copy of the
## project that has been imported once:
##   godot --path <project> res://tools/render_toon.tscn -- <out_dir> [ids...]
## (with ids, only those desk thumbnails are rendered and the editorial sheet is skipped)
## then copy <out_dir>/desk/*.png to content/desk/ and <out_dir>/editorial.png to content/web/.

const DeskModels := preload("res://scripts/room/desk_models.gd")
const Lighting := preload("res://scripts/room/lighting.gd")
const CityView := preload("res://scripts/room/city_view.gd")
const MODELS := "res://content/models/desk/"
const SCALE := 2            # supersampling; images are rendered larger and scaled down
const OUTLINE_PX := 1.6     # outline width in final pixels

var _out := ""
var _only: Array = []
var _cache := {}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://renders"
	_only = args.slice(1)
	DirAccess.make_dir_recursive_absolute(_out.path_join("desk"))
	_run.call_deferred()


func _run() -> void:
	for f in DirAccess.get_files_at("res://content/desk"):
		if not f.ends_with(".png") or f in ["mat_none.png", "walnut-surface.png"]:
			continue
		var id := f.get_basename()
		if not ResourceLoader.exists(MODELS + id + ".glb") or (not _only.is_empty() and not (id in _only)):
			continue
		var old := Image.load_from_file(ProjectSettings.globalize_path("res://content/desk/" + f))
		var image := await _thumbnail(id, old.get_size())
		image.save_png(_out.path_join("desk/" + f))
		print("RENDER desk ", f, " ", image.get_size())
	if _only.is_empty():
		var sheet := await _editorial()
		sheet.save_png(_out.path_join("editorial.png"))
		print("RENDER editorial ", sheet.get_size())
	print("RENDER_DONE")
	get_tree().quit()


# --- shared stage ----------------------------------------------------------------------

## A viewport with the preset's key light (with shadows) and shadow-tint ambient.
func _stage(size: Vector2i, preset: Dictionary, transparent: bool, background := Color.BLACK) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.own_world_3d = true
	vp.transparent_bg = transparent
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = preset["shadow"]
	env.ambient_light_energy = preset["shadow_energy"]
	if not transparent:
		env.background_mode = Environment.BG_COLOR
		env.background_color = background
	var world := WorldEnvironment.new()
	world.environment = env
	vp.add_child(world)
	var key := DirectionalLight3D.new()
	key.light_color = preset["key"]
	key.light_energy = preset["key_energy"]
	key.rotation_degrees = Vector3(preset["key_pitch"], -38, 0)
	key.shadow_enabled = true
	key.shadow_blur = 0.35
	key.shadow_bias = 0.08
	key.shadow_normal_bias = 0.21
	key.directional_shadow_max_distance = 4.0
	vp.add_child(key)
	add_child(vp)
	return vp


func _snap(vp: SubViewport) -> Image:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := vp.get_texture().get_image()
	vp.queue_free()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _prop(id: String, outline := true) -> Node3D:
	var model := (load(MODELS + id + ".glb") as PackedScene).instantiate() as Node3D
	var outlines: Array = []
	DeskModels.style_tree(model, outline, _cache, outlines)
	for o: ShaderMaterial in outlines:
		o.set_shader_parameter("width_px", OUTLINE_PX * SCALE)
	return model


## Places a prop with its base centred on (x, z) at height y and a uniform scale.
func _place(parent: Node3D, id: String, at: Vector3, scale := 1.0, yaw := 0.0, outline := true) -> Node3D:
	var pivot := Node3D.new()
	var model := _prop(id, outline)
	pivot.add_child(model)
	var b := _bounds(model, Transform3D.IDENTITY)
	model.position -= Vector3(b.get_center().x, b.position.y, b.get_center().z)
	pivot.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled(Vector3.ONE * scale), at)
	parent.add_child(pivot)
	return pivot


## Floors and flat cards don't cast shadows (on themselves they only make stripes).
func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color, outline := true, yaw := 0.0) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	var outlines: Array = []
	piece.material_override = DeskModels.toon_material(color, outline, null, outlines)
	for o: ShaderMaterial in outlines:
		o.set_shader_parameter("width_px", OUTLINE_PX * SCALE)
	piece.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)


func _bounds(node: Node3D, parent: Transform3D) -> AABB:
	var local := parent * node.transform
	var b := AABB()
	if node is MeshInstance3D and node.mesh != null:
		b = local * node.get_aabb()
	for child in node.get_children():
		if child is Node3D:
			var other := _bounds(child, local)
			if other.has_surface():
				b = b.merge(other) if b.has_surface() else other
	return b


func _camera(parent: Node, at: Vector3, look: Vector3, fov := 30.0) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = fov
	cam.near = 0.01
	cam.far = 50.0
	parent.add_child(cam)
	cam.look_at_from_position(at, look)
	cam.current = true
	return cam


# --- desk thumbnails -------------------------------------------------------------------

## The item seen from the seated camera's angle, cropped to its silhouette and fitted (aspect kept)
## into the old thumbnail's pixel size so catalogue sizes and layouts stay the same.
func _thumbnail(id: String, target: Vector2i) -> Image:
	# A square view sized for the longer side; the bounding sphere always fits, the crop does the rest.
	var side := clampi(maxi(target.x, target.y) * SCALE + 80, 256, 3072)
	var px := Vector2i(side, side)
	var vp := _stage(px, Lighting.PRESETS["day"], true)
	var stage := Node3D.new()
	vp.add_child(stage)
	var pivot := _place(stage, id, Vector3.ZERO, 1.0, 0.0, not id.begins_with("mat_"))
	var b := _bounds(pivot, Transform3D.IDENTITY)
	var center := b.get_center()
	var radius := b.size.length() * 0.5
	var pitch := deg_to_rad(25.0)
	var dir := Vector3(0, sin(pitch), cos(pitch))
	_camera(vp, center + dir * radius / sin(deg_to_rad(15.0)) * 1.04, center, 30.0)
	var image: Image = await _snap(vp)
	var used := image.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return Image.create(target.x, target.y, false, Image.FORMAT_RGBA8)
	var crop := image.get_region(used)
	var fit := minf(float(target.x) / used.size.x, float(target.y) / used.size.y)
	var scaled := Vector2i(maxi(1, roundi(used.size.x * fit)), maxi(1, roundi(used.size.y * fit)))
	crop.resize(scaled.x, scaled.y, Image.INTERPOLATE_LANCZOS)
	var out := Image.create(target.x, target.y, false, Image.FORMAT_RGBA8)
	out.blit_rect(crop, Rect2i(Vector2i.ZERO, scaled), Vector2i((target.x - scaled.x) / 2, target.y - scaled.y))
	return out


# --- editorial sheet ---------------------------------------------------------------------

func _editorial() -> Image:
	var tile := Vector2i(836, 470)
	var tiles: Array = [await _review_table(tile), await _keyboard_close(tile), await _window_city(tile), await _product_flatlay(tile)]
	var sheet := Image.create(tile.x * 2, tile.y * 2 + 1, false, Image.FORMAT_RGBA8)
	for i in 4:
		var t: Image = tiles[i]
		t.resize(tile.x, tile.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(t, Rect2i(Vector2i.ZERO, tile), Vector2i(i % 2 * tile.x, i / 2 * tile.y))
	return sheet


## 0 — an incident review at dusk: an oak table with a notebook, cards, a mug and the clock.
func _review_table(tile: Vector2i) -> Image:
	var p: Dictionary = Lighting.PRESETS["dusk"]
	var vp := _stage(tile * SCALE, p, false, p["wall"])
	var s := Node3D.new()
	vp.add_child(s)
	_box(s, Vector3(0, -0.02, 0), Vector3(1.6, 0.04, 0.9), DeskModels.OAK, false)
	_place(s, "decor_notebook", Vector3(-0.12, 0, 0.02), 1.0, -12.0)
	_place(s, "mug_black", Vector3(0.22, 0, -0.08), 0.9, 20.0)
	_place(s, "decor_pen_cup", Vector3(-0.38, 0, -0.16), 0.9)
	_place(s, "decor_clock", Vector3(0.40, 0, -0.22), 0.9, -18.0)
	for c in [[Vector3(0.10, 0.002, 0.16), -8.0, DeskModels.PAPER], [Vector3(0.30, 0.004, 0.12), 14.0, DeskModels.SAGE.lightened(0.4)],
			[Vector3(-0.36, 0.002, 0.14), 6.0, DeskModels.OAK.lightened(0.5)]]:
		_box(s, c[0], Vector3(0.16, 0.003, 0.11), c[2], true, c[1])
	_camera(vp, Vector3(0.55, 0.55, 0.75), Vector3(0.0, 0.0, -0.02), 34.0)
	return await _snap(vp)


## 1 — a keyboard on a desk mat at night, lit by the monitor.
func _keyboard_close(tile: Vector2i) -> Image:
	var p: Dictionary = Lighting.PRESETS["night"]
	var vp := _stage(tile * SCALE, p, false, p["wall"])
	var s := Node3D.new()
	vp.add_child(s)
	_box(s, Vector3(0, -0.02, 0), Vector3(2.0, 0.04, 1.2), DeskModels.OAK, false)
	_place(s, "mat_navy", Vector3(0, 0, 0), 1.0, 0.0, false)
	_place(s, "kb_basic", Vector3(-0.02, 0.004, 0.02), 1.0, -6.0)
	_place(s, "mouse_basic", Vector3(0.36, 0.004, 0.06), 0.9, 8.0)
	var glow := OmniLight3D.new()
	glow.light_color = Color("9fc4ff")
	glow.light_energy = 0.55
	glow.omni_range = 1.4
	glow.position = Vector3(0.0, 0.35, -0.45)
	s.add_child(glow)
	_camera(vp, Vector3(-0.30, 0.20, 0.42), Vector3(0.05, 0.0, 0.0), 32.0)
	return await _snap(vp)


## 2 — the city at blue hour through a window with a mullion, the "window seat" view.
func _window_city(tile: Vector2i) -> Image:
	var city := CityView.new()
	add_child(city)
	var blue := Lighting.blend(Lighting.PRESETS["dusk"], Lighting.PRESETS["night"], 0.6)
	city.light(blue)
	city.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var view := city.get_texture().get_image()
	city.queue_free()
	view.convert(Image.FORMAT_RGBA8)
	# Sky behind the transparent city render, then the city, then the frame.
	var out := Image.create(tile.x, tile.y, false, Image.FORMAT_RGBA8)
	for y in tile.y:
		out.fill_rect(Rect2i(0, y, tile.x, 1), (blue["sky_top"] as Color).lerp(blue["sky_bottom"], float(y) / tile.y))
	var fit := maxf(float(tile.x) / view.get_width(), float(tile.y) / view.get_height())
	view.resize(roundi(view.get_width() * fit), roundi(view.get_height() * fit), Image.INTERPOLATE_LANCZOS)
	out.blend_rect(view, Rect2i((view.get_width() - tile.x) / 2, (view.get_height() - tile.y) / 2, tile.x, tile.y), Vector2i.ZERO)
	var frame := DeskModels.GRAPHITE.lerp(blue["wall"], 0.3)
	out.fill_rect(Rect2i(0, 0, tile.x, 22), frame)
	out.fill_rect(Rect2i(0, tile.y - 30, tile.x, 30), frame)
	out.fill_rect(Rect2i(0, 0, 22, tile.y), frame)
	out.fill_rect(Rect2i(tile.x - 22, 0, 22, tile.y), frame)
	out.fill_rect(Rect2i(tile.x / 2 - 7, 0, 14, tile.y), frame)
	out.fill_rect(Rect2i(0, tile.y - 30, tile.x, 3), DeskModels.INK)
	# Rain: short pale streaks on the glass.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 180:
		var x := rng.randi_range(24, tile.x - 24)
		var y := rng.randi_range(24, tile.y - 60)
		var length := rng.randi_range(6, 18)
		for k in length:
			var c := out.get_pixel(x, y + k)
			out.set_pixel(x, y + k, c.lerp(Color("dfe7f2"), 0.35 * (1.0 - float(k) / length)))
	return out


## 3 — an overhead product shot: a mug and a compact keyboard on paper.
func _product_flatlay(tile: Vector2i) -> Image:
	var p: Dictionary = Lighting.PRESETS["morning"].duplicate()
	p["key_energy"] = 0.6
	var ground := DeskModels.PAPER.darkened(0.1)
	var vp := _stage(tile * SCALE, p, false, ground)
	var s := Node3D.new()
	vp.add_child(s)
	_box(s, Vector3(0, -0.02, 0), Vector3(3.0, 0.04, 2.0), ground, false)
	_place(s, "kb_basic", Vector3(-0.06, 0, 0.03), 1.0, -4.0)
	_place(s, "mug_black", Vector3(0.30, 0, -0.08), 1.0)
	_place(s, "plant_succulent", Vector3(-0.36, 0, -0.12), 0.7)
	_camera(vp, Vector3(0.0, 0.78, 0.26), Vector3(0.0, 0.0, -0.02), 34.0)
	return await _snap(vp)
