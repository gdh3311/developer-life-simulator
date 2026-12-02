extends SubViewport
## The city GLB shares the room clock. Its façade material is evaluated in 3D at runtime and reads
## the same time-of-day preset as the desk (scripts/room/lighting.gd).

const CITY := "res://content/models/room/city.glb"
const FACADES := preload("res://shaders/city_facade.gdshader")
## Façade paints: Fog, Paper and Graphite in a few lightness steps, with one oak-tinted block.
const COLORS := ["b7bfcb", "d9d3c7", "8e96a6", "c9c2b4", "b49a7c", "e4ddd1"]

var _materials := {}
var _camera: Camera3D
var _last := {}
var available := false


func _ready() -> void:
	size = Vector2i(759, 840)
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_2X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not ResourceLoader.exists(CITY, "PackedScene"):
		return
	var scene := load(CITY) as PackedScene
	var skyline := scene.instantiate()
	add_child(skyline)
	for mesh: MeshInstance3D in skyline.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var original := mesh.get_active_material(i)
			if original != null:
				mesh.set_surface_override_material(i, _material(original.resource_name))
	_camera = Camera3D.new()
	_camera.fov = 63.0
	_camera.near = 1.0
	_camera.far = 2400.0
	_camera.position = Vector3(0, 65, 46)
	_camera.rotation_degrees.x = -4.0
	add_child(_camera)
	_camera.current = true
	available = true


func _material(label: String) -> ShaderMaterial:
	if not _materials.has(label):
		var material := ShaderMaterial.new()
		material.shader = FACADES
		var kind := {"ground": 1, "street": 2, "hill": 3, "warn": 4, "roof": 5, "equipment": 5, "trees": 5}.get(label, 0) as int
		var paint := COLORS[clampi(label.trim_prefix("facade").get_slice(".", 0).to_int(), 0, COLORS.size() - 1)] as String
		var color: String = {"trees": "6f8c6c", "roof": "8e96a6", "equipment": "b7bfcb", "ground": "a7a097", "street": "474d5c"}.get(label, "8e96a6") if kind != 0 else paint
		material.set_shader_parameter("paint", Color(color))
		material.set_shader_parameter("surface_kind", kind)
		_materials[label] = material
	return _materials[label]


## p: a lighting preset. The key light keeps the desk's angle, so shadows fall the same way outside.
func light(p: Dictionary) -> void:
	if not available or p == _last:
		return
	_last = p.duplicate()
	var pitch := deg_to_rad(float(p["key_pitch"]))
	var sun := Vector3(-0.67, sin(-pitch) * 1.4, 0.42).normalized()
	for material: ShaderMaterial in _materials.values():
		material.set_shader_parameter("key_color", p["key"])
		material.set_shader_parameter("key_energy", p["key_energy"])
		material.set_shader_parameter("shadow_color", p["shadow"])
		material.set_shader_parameter("shadow_energy", p["shadow_energy"])
		material.set_shader_parameter("haze", p["sky_bottom"])
		material.set_shader_parameter("night", p["night"])
		material.set_shader_parameter("sun_dir", sun)
	render_target_update_mode = SubViewport.UPDATE_ONCE


func lean(closer: bool) -> void:
	if available:
		_camera.position.x = 11.0 if closer else 0.0
		render_target_update_mode = SubViewport.UPDATE_ONCE
