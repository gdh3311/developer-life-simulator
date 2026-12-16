extends SubViewport
## The desktop, mat, stands and props share one perspective camera and receive the same lights.
## Everything wears the toon look (docs/ART_DIRECTION.md): toon shader, outlines, palette colours,
## and one time-of-day preset from scripts/room/lighting.gd for the lights and the shadow tint.

const DeskItems := preload("res://scripts/room/desk_items.gd")
const Lighting := preload("res://scripts/room/lighting.gd")
const TOON := preload("res://shaders/toon.gdshader")
const OUTLINE := preload("res://shaders/toon_outline.gdshader")
const AREA := Rect2(-260, 420, 2440, 1080)
const MODEL_DIR := "res://content/models/desk/"
## World palette (docs/ART_DIRECTION.md 4.2).
const INK := Color("23262e")
const GRAPHITE := Color("474d5c")
const FOG := Color("b7bfcb")
const PAPER := Color("f2ece2")
const OAK := Color("c4945f")
const OAK_EDGE := Color("9a6e45")
const SAGE := Color("8daa8a")
const CORAL := Color("ff6b4a")
const PALETTE := [INK, GRAPHITE, FOG, PAPER, OAK, SAGE, CORAL]
## How far a prop's own colour moves toward its nearest palette shade (1 = exactly the palette).
const SNAP := 0.65
const TOP := Rect2(-0.87, -0.37, 1.74, 0.555)
const PLACEMENT := Rect2(-0.77, -0.295, 1.54, 0.445)
const SLOT_POS := {"keyboard": Vector2(0, 0.028), "mouse": Vector2(0.348, 0.044),
	"mug": Vector2(-0.362, 0.056), "plant": Vector2(-0.688, -0.150)}
const SLOT_SCALE := {"keyboard": 1.15, "mouse": 0.98, "mug": 0.74, "plant": 0.76}

var _camera: Camera3D
var _props: Node3D
var _window: DirectionalLight3D
var _lamp: OmniLight3D
var _monitor_light: OmniLight3D
var _ambience: Environment
var _side_stand: Node3D
var _nameplate: Label3D
var _plate: Array = []       # nameplate [face, border] materials, restyled by rank
var _mat_height := 0.002
var _instances := {}
var _scenes := {}
var _toon_cache := {}        # original material id -> toon ShaderMaterial
var _outlines: Array = []    # every outline pass, dimmed at night
var _last_lighting := {}
var _last_monitor := -1.0
static var _shades: Array = []


func _ready() -> void:
	size = Vector2i(AREA.size)
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_ambience = Environment.new()
	_ambience.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var environment := WorldEnvironment.new()
	environment.environment = _ambience
	add_child(environment)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = rad_to_deg(2.0 * atan(AREA.size.y / (2.0 * 1460.0)))
	_camera.near = 0.1
	_camera.far = 10.0
	add_child(_camera)
	_camera.position = Vector3(0, 0.50, 1.02)
	_camera.rotation_degrees.x = -25
	_camera.current = true
	_props = Node3D.new()
	add_child(_props)
	_build_worktop()
	_window = DirectionalLight3D.new()
	_window.shadow_enabled = true
	_window.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_window.directional_shadow_max_distance = 2.4
	_window.shadow_bias = 0.05
	_window.shadow_normal_bias = 0.21
	_window.shadow_blur = 0.35
	add_child(_window)
	_monitor_light = OmniLight3D.new()
	_monitor_light.position = Vector3(0.0, 0.22, -0.215)
	_monitor_light.light_color = Color("9fc4ff")
	_monitor_light.omni_range = 1.0
	add_child(_monitor_light)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("ffc98a")
	_lamp.light_energy = 0.6
	_lamp.omni_range = 0.26
	_lamp.omni_attenuation = 1.5
	_lamp.hide()
	add_child(_lamp)
	lighting(Lighting.at(Game.minutes()), 0.0)


func _build_worktop() -> void:
	var center := TOP.get_center()
	var top := PlaneMesh.new()
	top.size = TOP.size
	var surface := MeshInstance3D.new()
	surface.mesh = top
	var oak_top := _toon_material(OAK, false)
	oak_top.set_shader_parameter("surface_pattern", 1)
	oak_top.set_shader_parameter("pattern_tint", OAK_EDGE)
	surface.material_override = oak_top
	surface.position = Vector3(center.x, 0.001, center.y)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	var oak_edge_mat := _toon_material(OAK_EDGE, false)
	oak_edge_mat.set_shader_parameter("surface_pattern", 1)
	oak_edge_mat.set_shader_parameter("pattern_tint", OAK_EDGE.darkened(0.25))
	_slab(self, Vector3(center.x, -0.023, center.y), Vector3(TOP.size.x, 0.046, TOP.size.y), oak_edge_mat)
	var graphite := _toon_material(GRAPHITE, true)
	for x in [-0.76, 0.76]:
		_slab(self, Vector3(x, -0.16, 0.103), Vector3(0.045, 0.29, 0.047), graphite)
	_stand(Vector2(0, -0.218), Vector2(0.305, 0.137), 0.165, graphite)
	_side_stand = _stand(Vector2(0.692, -0.178), Vector2(0.155, 0.108), 0.25, graphite)
	# Nameplate: sleek coral-edged desk plate tucked cleanly between the mat and side monitor stand
	_nameplate = Label3D.new()
	_nameplate.position = Vector3(0.578, 0.022, -0.058)
	_nameplate.rotation_degrees = Vector3(0.0, -10.0, 0.0)
	_nameplate.pixel_size = 0.00046
	_nameplate.font_size = 30
	_nameplate.outline_size = 0
	_nameplate.modulate = INK
	add_child(_nameplate)
	var face := _toon_material(PAPER, true)
	var border := _toon_material(CORAL, false)
	_plate = [face, border]
	_slab(_nameplate, Vector3(0, -0.005, -0.011), Vector3(0.144, 0.036, 0.018), face)
	_slab(_nameplate, Vector3(0, -0.005, -0.0125), Vector3(0.151, 0.043, 0.016), border)


func _stand(point: Vector2, base: Vector2, height: float, material: Material) -> Node3D:
	var stand := Node3D.new()
	stand.position = Vector3(point.x, 0.004, point.y)
	add_child(stand)
	_slab(stand, Vector3(0, 0.006, 0.022), Vector3(base.x, 0.012, base.y), material)
	_slab(stand, Vector3(0, height * 0.5, -0.012), Vector3(0.043, height, 0.032), material)
	return stand


func _slab(parent: Node, point: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = material
	piece.position = point
	parent.add_child(piece)
	return piece


## One time-of-day preset sets every light and the shadow tint.
func lighting(p: Dictionary, monitor: float) -> void:
	if p == _last_lighting and is_equal_approx(monitor, _last_monitor):
		return
	_last_lighting = p.duplicate()
	_last_monitor = monitor
	_window.light_color = p["key"]
	_window.light_energy = p["key_energy"]
	_window.rotation_degrees = Vector3(p["key_pitch"], -38, 0)
	_monitor_light.light_energy = float(p["monitor"]) * (0.35 + 0.65 * monitor) * 1.15
	_ambience.ambient_light_color = p["shadow"]
	_ambience.ambient_light_energy = p["shadow_energy"]
	for o: ShaderMaterial in _outlines:
		o.set_shader_parameter("light", p["outline"])
	render_target_update_mode = SubViewport.UPDATE_ONCE


## Every palette colour in seven lightness steps; props snap toward the nearest one.
static func palette_shades() -> Array:
	if _shades.is_empty():
		for c: Color in PALETTE:
			for step: float in [-0.6, -0.4, -0.2, 0.0, 0.2, 0.4, 0.6]:
				if step < 0.0:
					_shades.append(c.darkened(-step))
				elif step > 0.0:
					_shades.append(c.lightened(step))
				else:
					_shades.append(c)
	return _shades


## A prop colour pulled toward the nearest palette shade. Lightness differences weigh less than hue,
## so a light yellow duck becomes a light oak duck rather than a paper one.
static func palette_color(c: Color) -> Color:
	var best := c
	var best_d := INF
	for s: Color in palette_shades():
		var d := Vector3(c.r - s.r, c.g - s.g, c.b - s.b)
		var lum := c.get_luminance() - s.get_luminance()
		var dist := d.length_squared() - 0.6 * lum * lum
		if dist < best_d:
			best_d = dist
			best = s
	return c.lerp(best, SNAP)


## A toon material with the given colour, optionally with an outline pass.
## Imported prop colours (base given) are pulled toward the palette.
func _toon_material(color: Color, outline: bool, base: BaseMaterial3D = null) -> ShaderMaterial:
	return toon_material(color, outline, base, _outlines)


## Static so the art render tool (tools/render_toon.gd) makes exactly the same materials.
## Outline passes are appended to `outlines` so their brightness can follow the time of day.
static func toon_material(color: Color, outline: bool, base: BaseMaterial3D = null, outlines: Array = [], pattern := 0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TOON
	if base != null:
		color = palette_color(color)
		if color.get_luminance() < 0.16:
			# Near-black plastics lose their form under toon bands; the palette's darkest body colour is Graphite.
			color = color.lerp(GRAPHITE, clampf((0.16 - color.get_luminance()) / 0.16, 0.0, 1.0) * 0.75)
	m.set_shader_parameter("albedo", color)
	if pattern != 0:
		m.set_shader_parameter("surface_pattern", pattern)
	if base != null:
		if base.albedo_texture != null:
			m.set_shader_parameter("use_tex", true)
			m.set_shader_parameter("albedo_tex", base.albedo_texture)
		if base.emission_enabled:
			# Glow follows the palette too: hue is mapped onto a Coral → Sage ramp (no rainbow RGB).
			var glow := base.emission
			if glow.s > 0.25:
				glow = CORAL.lerp(SAGE, glow.h).lightened(0.1)
				m.set_shader_parameter("albedo", palette_color(color.lerp(glow, 0.5)))
			m.set_shader_parameter("emission", glow)
			m.set_shader_parameter("emission_energy", base.emission_energy_multiplier)
		if base.roughness < 0.3:
			m.set_shader_parameter("gloss", 0.6)
	if outline:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		o.set_shader_parameter("color", Color(color.darkened(0.6), 1.0))
		m.next_pass = o
		outlines.append(o)
	return m


## Gives a prop toon versions of its imported materials. Transparent surfaces (glass) keep theirs.
func _style_instance(key: String) -> void:
	style_tree(_instances[key]["pivot"], key != "mat", _toon_cache, _outlines, 2 if key == "mat" else 0)


static func style_tree(root: Node, outline: bool, cache: Dictionary, outlines: Array = [], pattern := 0) -> void:
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.get_surface_override_material_count():
			var original := mesh.get_active_material(i)
			if not original is BaseMaterial3D:
				continue
			var base := original as BaseMaterial3D
			if base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and base.albedo_color.a < 0.99:
				continue
			var cache_key := "%d:%s:%d" % [base.get_instance_id(), outline, pattern]
			if not cache.has(cache_key):
				cache[cache_key] = toon_material(base.albedo_color, outline, base, outlines, pattern)
			mesh.set_surface_override_material(i, cache[cache_key])


func sync(slots: Array, placements: Array, tier: int) -> void:
	var keep := {}
	_lamp.hide()
	_side_stand.visible = tier >= 1
	_nameplate.visible = tier >= 2
	_nameplate.text = Game.pname().left(15)
	var metal := int(Game.state.get("rank", 0)) >= 3
	(_plate[0] as ShaderMaterial).set_shader_parameter("albedo", FOG if metal else PAPER)
	(_plate[0] as ShaderMaterial).set_shader_parameter("gloss", 0.6 if metal else 0.0)
	_mat_height = 0.002
	if tier < 1 and _pose("work_lamp", "scene_work_lamp", Vector2(0.715, -0.160), 0.0, Vector3.ONE * 0.78):
		keep["work_lamp"] = true
	var mat_id: String = DeskItems.equipped("mat").get("id", "mat_none")
	if mat_id == "mat_none" and tier >= 2:
		mat_id = "mat_navy"
	if mat_id != "mat_none" and _pose("mat", mat_id, Vector2(0, 0.004), 0.0, Vector3(1.68, 1.0, 1.23)):
		keep["mat"] = true
		_mat_height += _instances["mat"]["bounds"].size.y
	for slot: String in slots:
		var item := DeskItems.equipped(slot)
		if not item.is_empty() and not item.get("custom", false) and _pose(slot, item["id"], SLOT_POS[slot], 0.0, Vector3.ONE * float(SLOT_SCALE[slot])):
			keep[slot] = true
	for placement: Dictionary in placements:
		var id: String = placement["id"]
		var item := DeskItems.item(id)
		var point := Vector2(float(placement["x"]), float(placement["y"]))
		if not item.is_empty() and DeskItems.unlocked(item) and _pose(id, id, _world_position(point), float(placement.get("angle", 0)), Vector3.ONE * 0.70):
			keep[id] = true
			if id == "decor_task_lamp" and DeskItems.lamp_on():
				var record: Dictionary = _instances[id]
				var origin: Vector3 = record["pivot"].position
				_lamp.position = origin + Vector3.UP * record["pivot"].scale.y * record["bounds"].size.y * 0.70
				_lamp.show()
	for key in _instances.keys():
		if not keep.has(key):
			_instances[key]["pivot"].queue_free()
			_instances.erase(key)
	render_target_update_mode = SubViewport.UPDATE_ONCE


func visible_model(key: String) -> bool:
	return _instances.has(key)


func bounds_for(key: String, fallback: Rect2) -> Rect2:
	if not _instances.has(key):
		return fallback
	var record: Dictionary = _instances[key]
	return _project_bounds(record["bounds"], record["pivot"].transform)


func _world_position(point: Vector2) -> Vector2:
	var normalized := (point - DeskItems.DECOR_AREA.position) / DeskItems.DECOR_AREA.size
	return PLACEMENT.position + normalized * PLACEMENT.size


func canvas_point(point: Vector2) -> Vector2:
	var world := _world_position(point)
	return AREA.position + _camera.unproject_position(Vector3(world.x, 0.001, world.y))


func layout_point(pixel: Vector2) -> Vector2:
	var direction := _camera.project_ray_normal(pixel - AREA.position)
	if direction.y >= -0.0001:
		return Vector2(-INF, -INF)
	var hit := _camera.position + direction * ((_camera.position.y - 0.001) / -direction.y)
	return DeskItems.DECOR_AREA.position + (Vector2(hit.x, hit.z) - PLACEMENT.position) / PLACEMENT.size * DeskItems.DECOR_AREA.size


func pick(pixel: Vector2, candidates: Array) -> String:
	var direction := _camera.project_ray_normal(pixel - AREA.position)
	var best := INF
	var key := ""
	for candidate: String in candidates:
		if not _instances.has(candidate):
			continue
		var record: Dictionary = _instances[candidate]
		var pivot: Node3D = record["pivot"]
		var inverse := pivot.transform.affine_inverse()
		var ray := inverse * _camera.position
		var bounds: AABB = record["bounds"]
		var hit = bounds.grow(0.003).intersects_ray(ray, inverse.basis * direction)
		if hit is Vector3:
			var distance := _camera.position.distance_squared_to(pivot.transform * hit)
			if distance < best:
				best = distance
				key = candidate
	return key


func _scene(id: String) -> PackedScene:
	if not _scenes.has(id):
		var path := MODEL_DIR + id + ".glb"
		_scenes[id] = load(path) as PackedScene if ResourceLoader.exists(path, "PackedScene") else null
	return _scenes[id]


func _pose(key: String, id: String, point: Vector2, angle: float, dimensions: Vector3) -> bool:
	var scene := _scene(id)
	if scene == null:
		return false
	var record: Dictionary = _instances.get(key, {})
	if record.get("id", "") != id:
		if not record.is_empty():
			record["pivot"].queue_free()
		var pivot := Node3D.new()
		var model := scene.instantiate() as Node3D
		pivot.add_child(model)
		var bounds := _model_bounds(model, Transform3D.IDENTITY)
		var center := bounds.get_center()
		model.position -= Vector3(center.x, bounds.position.y, center.z)
		bounds.position -= Vector3(center.x, bounds.position.y, center.z)
		_props.add_child(pivot)
		record = {"id": id, "pivot": pivot, "bounds": bounds}
		_instances[key] = record
		_style_instance(key)
	var pivot: Node3D = record["pivot"]
	var on_mat := key != "mat" and Rect2(-0.45, -0.144, 0.90, 0.295).has_point(point)
	pivot.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(angle)) * Basis.from_scale(dimensions),
		Vector3(point.x, _mat_height if on_mat else 0.002, point.y))
	return true


func _project_bounds(bounds: AABB, pose: Transform3D) -> Rect2:
	var result := Rect2(_camera.unproject_position(pose * bounds.get_endpoint(0)), Vector2.ZERO)
	for i in range(1, 8):
		result = result.expand(_camera.unproject_position(pose * bounds.get_endpoint(i)))
	result.position += AREA.position
	return result


func _model_bounds(node: Node3D, parent_transform: Transform3D) -> AABB:
	var local := parent_transform * node.transform
	var bounds := AABB()
	if node is MeshInstance3D and node.mesh != null:
		bounds = local * node.get_aabb()
	for child in node.get_children():
		if child is Node3D:
			var other := _model_bounds(child, local)
			if other.has_surface():
				bounds = bounds.merge(other) if bounds.has_surface() else other
	return bounds


