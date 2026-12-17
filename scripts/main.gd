extends Control
## First-person desk view. The workstation is interactive inside the physical monitor.
## The in-game OS renders into a 2x supersampled SubViewport shown on the monitor.

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const BuildInfo := preload("res://scripts/services/build_info.gd")
const SmokeCheck := preload("res://scripts/services/smoke_check.gd")
const Desktop := preload("res://scripts/desktop/desktop.gd")
const Room := preload("res://scripts/room/room.gd")
const DeskItems := preload("res://scripts/room/desk_items.gd")
const SideScreen := preload("res://scripts/room/side_screen.gd")
const ScreenShader := preload("res://shaders/screen.gdshader")

const VIEW := Vector2(1920, 1080)
const SCREEN := Vector2(1280, 720)
const SUPERSAMPLE := 2
const BEZEL := 14.0
const CHIN := 30.0
const MONITOR_TOP := 98.0
const FOCUS_SCALE := 1.25
const DESK_SCREEN_TOP := 40.0
const CLOSE_SCREEN_TOP := 27.0
## Portrait side monitor (workstation tier 1+), right of the main monitor.
const SIDE_SCREEN := Vector2(264, 470)
const SIDE_BEZEL := 12.0
const SIDE_POS := Vector2(1632, 300)

var _rig: Control
var _room: Control
var _screen_off: ColorRect
var _led: ColorRect
var _desktop: Control
var _screen_vp: SubViewport
var _view := "desk"
var _screen_powered := false
var _camera_motion: Tween
var _side: Control             # side monitor rig (null below tier 1)
var _tier := -1
var _visitor: Control          # a teammate standing beside the desk (event cards)
var _visitor_npc := ""
var _fade: ColorRect
var _shadow: Control
var _todo_label: Label
var _git_label: Label


func _ready() -> void:
	if SmokeCheck.requested():
		SmokeCheck.run.call_deferred(get_tree())
		return
	theme = UITheme.build()
	var bg := ColorRect.new()
	bg.color = Color("07080b")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_rig = Control.new()
	_rig.size = VIEW
	_rig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rig)

	_room = Room.new()
	_rig.add_child(_room)
	_build_monitor()
	_build_props()
	_update_workstation(true)
	Game.state_reset.connect(func() -> void: _update_workstation(true))
	# load_game() replaces the state and announces it through time_changed.
	Game.time_changed.connect(func(_d: int, _m: int) -> void: _update_workstation(true))
	Game.event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "promoted":
			_update_workstation(false)
		elif kind in ["event_card", "event_resolved"]:
			_update_visitor()
		elif kind == "desk_studio_requested" and _screen_powered:
			open_studio())
	_visitor = _make_visitor()
	_rig.add_child(_visitor)
	_add_vignette()
	_shadow = _make_shadow()
	add_child(_shadow)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	add_child(_build_label())
	_rig.pivot_offset = _screen_center()
	_apply_view("desk", true)
	_power_on()


## The build number, dim in the bottom-right corner, so screenshots in bug reports carry it.
func _build_label() -> Label:
	var l := Label.new()
	l.name = "BuildLabel"
	l.text = BuildInfo.label()
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.28))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	l.grow_vertical = Control.GROW_DIRECTION_BEGIN
	return l


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and Workspace.is_ready and Game.has_save():
		Game._save()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F2:
		if not is_instance_valid(_studio):
			_toggle_view()
		get_viewport().set_input_as_handled()


func _screen_center() -> Vector2:
	return Vector2(VIEW.x / 2.0, MONITOR_TOP + BEZEL + SCREEN.y / 2.0)


func _build_monitor() -> void:
	var frame_size := Vector2(SCREEN.x + BEZEL * 2.0, SCREEN.y + BEZEL + CHIN)
	var frame_pos := Vector2((VIEW.x - frame_size.x) / 2.0, MONITOR_TOP)
	_room.monitor_rect = Rect2(frame_pos, frame_size)

	var frame := Panel.new()
	var sb := UITheme.box(Color("16181d"), 12, Color("2b2e36"), 0, 2, 0)
	sb.shadow_size = 50
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_offset = Vector2(0, 14)
	frame.add_theme_stylebox_override("panel", sb)
	frame.position = frame_pos
	frame.size = frame_size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rig.add_child(frame)
	# brushed chin highlight
	var chin := ColorRect.new()
	chin.color = Color(1, 1, 1, 0.025)
	chin.position = frame_pos + Vector2(14, frame_size.y - CHIN + 2)
	chin.size = Vector2(frame_size.x - 28, CHIN - 6)
	chin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rig.add_child(chin)

	var brand := UITheme.label("NEXORA", 11, Color("5a606c"))
	brand.add_theme_font_override("font", UITheme.font(false, true))
	brand.position = Vector2(VIEW.x / 2.0 - 26, frame_pos.y + frame_size.y - CHIN + 6)
	_rig.add_child(brand)

	_led = ColorRect.new()
	_led.color = Color("2a2d33")
	_led.position = Vector2(frame_pos.x + frame_size.x - 46, frame_pos.y + frame_size.y - CHIN / 2.0 - 2)
	_led.size = Vector2(12, 3)
	_led.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rig.add_child(_led)

	# Screen: SubViewport rendered at 2x, displayed at 1x for crisp text and shapes.
	var screen_pos := frame_pos + Vector2(BEZEL, BEZEL)
	var container := SubViewportContainer.new()
	container.stretch = false
	container.position = screen_pos
	container.size = SCREEN * SUPERSAMPLE
	container.scale = Vector2.ONE / SUPERSAMPLE
	container.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var vp := SubViewport.new()
	vp.size = Vector2i(SCREEN * SUPERSAMPLE)
	vp.size_2d_override = Vector2i(SCREEN)
	vp.size_2d_override_stretch = true
	container.add_child(vp)
	_rig.add_child(container)

	_desktop = Desktop.new()
	_desktop.theme = theme
	_desktop.size = SCREEN
	_desktop.focus_view_requested.connect(_toggle_view)
	vp.add_child(_desktop)
	_screen_vp = vp
	_apply_text_scale()
	Game.display_changed.connect(_apply_text_scale)

	var fx := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = ScreenShader
	_screen_fx_for_mode(mat)
	fx.material = mat
	fx.position = screen_pos
	fx.size = SCREEN
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rig.add_child(fx)

	_screen_off = ColorRect.new()
	_screen_off.color = Color(0.02, 0.02, 0.025, 1.0)
	_screen_off.position = screen_pos
	_screen_off.size = SCREEN
	_rig.add_child(_screen_off)


func _build_props() -> void:
	var frame: Rect2 = _room.monitor_rect
	# Both sticky notes adhere directly onto the physical monitor bezel (no floating gap, no shelf overlap)
	_todo_label = _sticky(Vector2(frame.end.x - 12, frame.position.y + 24), "", Color("f2ece2"), 0.055, 118.0)
	_git_label = _sticky(Vector2(frame.position.x - 98, frame.position.y + 428), "", Color("d4e2d2"), -0.05, 106.0)
	_refresh_stickies()
	Story.objectives_changed.connect(_refresh_stickies)
	Game.state_reset.connect(_refresh_stickies)
	Game.time_changed.connect(_on_time_changed_stickies)

	# Coffee steam with a soft procedural puff texture (no square pixels)
	var steam := CPUParticles2D.new()
	var position_steam := func() -> void:
		var mug := DeskItems.equipped("mug")
		var bounds: Rect2 = _room.prop_bounds("mug", DeskItems.rect_for(mug)) if not mug.is_empty() else Rect2(372, 830, 96, 70)
		steam.position = Vector2(bounds.position.x + bounds.size.x * 0.44, bounds.position.y + 8.0)
	position_steam.call()
	Game.state_reset.connect(position_steam)
	Game.event.connect(func(kind: String, _data: Dictionary) -> void:
		if kind == "desk_changed":
			position_steam.call())
	var puff_grad := Gradient.new()
	puff_grad.set_color(0, Color(1, 1, 1, 0.85))
	puff_grad.add_point(0.45, Color(1, 1, 1, 0.35))
	puff_grad.set_color(puff_grad.get_point_count() - 1, Color(1, 1, 1, 0.0))
	var puff_tex := GradientTexture2D.new()
	puff_tex.gradient = puff_grad
	puff_tex.fill = GradientTexture2D.FILL_RADIAL
	puff_tex.fill_from = Vector2(0.5, 0.5)
	puff_tex.fill_to = Vector2(1.0, 0.5)
	puff_tex.width = 32
	puff_tex.height = 32
	steam.texture = puff_tex
	steam.amount = 16
	steam.lifetime = 2.8
	steam.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	steam.emission_rect_extents = Vector2(12, 2)
	steam.direction = Vector2(0.08, -1)
	steam.spread = 16
	steam.gravity = Vector2(2, -9)
	steam.initial_velocity_min = 12
	steam.initial_velocity_max = 22
	steam.scale_amount_min = 0.55
	steam.scale_amount_max = 1.25
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.add_point(0.28, Color(0.98, 0.96, 0.92, 0.22))
	grad.set_color(grad.get_point_count() - 1, Color(1, 1, 1, 0.0))
	steam.color_ramp = grad
	_rig.add_child(steam)


func _on_time_changed_stickies(_d: int, _m: int) -> void:
	_refresh_stickies()


func _refresh_stickies() -> void:
	if is_instance_valid(_git_label):
		_git_label.text = Game.L("git pull\n먼저!!", "git pull\nfirst!!")
	if not is_instance_valid(_todo_label):
		return
	var m = Story.active
	if m == null:
		_todo_label.text = Game.L("TODO\n- 위키 읽기\n- 첫 PR 올리기!", "TODO\n- Read Wiki\n- Open 1st PR!")
		return
	var step: Dictionary = m.current_objective()
	var head: String = String(m.issue) if String(m.issue) != "" else "TODO"
	var body: String = Game.tx(step["text"]) if not step.is_empty() else String(m.title_text())
	if body.length() > 36:
		body = body.left(35) + "…"
	_todo_label.text = "%s\n- %s" % [head, body]


func _sticky(pos: Vector2, text: String, color: Color, rot: float, width := 120.0) -> Label:
	var note := PanelContainer.new()
	# Toon look: warm palette paper with subtle adhesive strip and tinted shadow.
	var sb := UITheme.box(color, 3, Color("23262e").lerp(color, 0.42), 10, 2)
	sb.content_margin_top = 12
	sb.shadow_size = 5
	sb.shadow_color = Color(0.16, 0.19, 0.28, 0.24)
	sb.shadow_offset = Vector2(3, 5)
	note.add_theme_stylebox_override("panel", sb)
	note.position = pos
	note.rotation = rot
	note.custom_minimum_size.x = width
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := UITheme.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Top adhesive band
	var strip := ColorRect.new()
	strip.color = color.darkened(0.09)
	strip.custom_minimum_size = Vector2(width - 24, 4)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(strip)
	var lbl := UITheme.wrap(text, 12, Color("23262e"))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(lbl)
	note.add_child(v)
	_rig.add_child(note)
	return lbl


func _add_vignette() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0))
	grad.add_point(0.65, Color(0, 0, 0, 0.0))
	grad.set_color(grad.get_point_count() - 1, Color(0.14, 0.15, 0.18, 0.16))  # light: the room is bright by day
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.45)
	tex.fill_to = Vector2(1.05, 0.45)
	var v := TextureRect.new()
	v.texture = tex
	v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)


## The player is already seated when the monitor wakes.
func _power_on() -> void:
	var t := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_interval(0.45)
	t.tween_callback(func() -> void:
		_led.color = Color("3ddc84")
		Sfx.play("power"))
	t.tween_interval(0.18)
	t.tween_property(_screen_off, "color:a", 0.0, 0.45)
	t.parallel().tween_method(func(v: float) -> void:
		_room.screen_glow = v
		_room.queue_redraw(), 0.0, 1.0, 0.8)
	t.tween_callback(_on_screen_on)


func _on_screen_on() -> void:
	_screen_off.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_powered = true
	_desktop.boot()


# --- Effects -----------------------------------------------------------------

## Larger text: the desktop gets fewer logical pixels on the same physical screen.
func _apply_text_scale() -> void:
	var logical := (SCREEN / Game.text_scale).floor()
	_screen_vp.size_2d_override = Vector2i(logical)
	_desktop.size = logical


func shake(strength := 8.0) -> void:
	if Game.reduce_motion:
		return
	var base := _rig.position
	var t := create_tween()
	for i in 7:
		var k := 1.0 - i / 7.0
		t.tween_property(_rig, "position", base + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * k, 0.035)
	t.tween_property(_rig, "position", base, 0.05)


## A silhouette walking behind the chair (reflected over the whole view).
func _make_shadow() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = Vector2(420, 1000)
	c.position = Vector2(-700, 280)
	c.modulate = Color(0, 0, 0, 0.0)
	c.draw.connect(func() -> void:
		c.draw_circle(Vector2(210, 120), 85, Color.WHITE)
		c.draw_colored_polygon(PackedVector2Array([Vector2(80, 230), Vector2(340, 230), Vector2(400, 1000), Vector2(20, 1000)]), Color.WHITE)
		c.draw_circle(Vector2(210, 250), 130, Color.WHITE))
	return c


func boss_pass() -> void:
	_shadow.position = Vector2(-700, 300)
	var t := create_tween()
	t.tween_property(_shadow, "modulate:a", 0.32, 0.6)
	t.parallel().tween_property(_shadow, "position:x", VIEW.x + 300, 3.6).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_method(func(v: float) -> void: _shadow.position.y = 300 + sin(v * 18.0) * 10.0, 0.0, 1.0, 3.6)
	t.tween_property(_shadow, "modulate:a", 0.0, 0.3)


## Clock-out: return to the desk framing, then power off the monitor.
func night_transition() -> void:
	_screen_powered = false
	_screen_off.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_view("desk")
	await get_tree().create_timer(0.6).timeout
	Sfx.play("power", 0.8)
	Sfx.muffle(true)
	_led.color = Color("2a2d33")
	var t := create_tween()
	t.tween_property(_screen_off, "color:a", 1.0, 0.4)
	t.parallel().tween_method(func(v: float) -> void:
		_room.screen_glow = v
		_room.queue_redraw(), 1.0, 0.0, 0.6)
	t.tween_method(func(v: float) -> void:
		_room.time_override = v
		_room.queue_redraw(), float(Game.minutes()), 23.0 * 60.0, 2.2)
	t.tween_interval(0.5)
	t.tween_property(_fade, "color:a", 1.0, 0.7)
	await t.finished


## Next morning: sunrise and power-on from the familiar desk framing.
func morning_transition() -> void:
	_apply_view("desk", true)
	_room.time_override = 6.0 * 60.0
	_room.queue_redraw()
	var t := create_tween()
	t.tween_property(_fade, "color:a", 0.0, 0.7)
	t.tween_method(func(v: float) -> void:
		_room.time_override = v
		_room.queue_redraw(), 6.0 * 60.0, float(Game.minutes()), 1.8)
	t.tween_callback(func() -> void:
		_room.time_override = -1.0
		_led.color = Color("3ddc84")
		Sfx.play("power")
		Sfx.muffle(false))
	t.tween_property(_screen_off, "color:a", 0.0, 0.4)
	t.parallel().tween_method(func(v: float) -> void:
		_room.screen_glow = v
		_room.queue_redraw(), 0.0, 1.0, 0.6)
	await t.finished
	_screen_off.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_powered = true
	await get_tree().create_timer(0.5).timeout


var _studio: Control


## Open a placement preview from the in-game apps.
func open_studio() -> Control:
	if _studio != null and is_instance_valid(_studio):
		return _studio
	var previous_view := _view
	_studio = preload("res://scripts/room/desk_studio.gd").new()
	_desktop.arranging_desk = true
	_studio.room = _room
	var layer := CanvasLayer.new()   # its own layer, sized to the window, above the desk and the monitor
	layer.layer = 40
	add_child(layer)
	layer.add_child(_studio)
	_studio.tree_exited.connect(layer.queue_free)
	_studio.closed.connect(func() -> void:
		_studio = null
		_desktop.arranging_desk = false
		_apply_view(previous_view))
	_apply_view("desk")
	Sfx.play("click", 1.1, -6.0)
	return _studio


func _toggle_view() -> void:
	if _screen_powered:
		_apply_view("desk" if _view == "close" else "close")


## Both views retain the screen bezel and the foreground of the desk.
func _apply_view(mode: String, instant := false) -> void:
	_view = mode
	var close := _view == "close"
	_desktop.set_focus_view(close)
	_room.set_camera_depth(close)
	var target_scale := FOCUS_SCALE if close else (0.95 if is_instance_valid(_studio) else 1.0)
	var screen_top := CLOSE_SCREEN_TOP if close else DESK_SCREEN_TOP
	var target_pos := Vector2(-76.0 if _side != null and not close else 0.0,
		screen_top - (_screen_center().y - SCREEN.y / 2.0 * target_scale))
	if _camera_motion != null:
		_camera_motion.kill()
	if instant:
		_rig.scale = Vector2.ONE * target_scale
		_rig.position = target_pos
		return
	_camera_motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_camera_motion.tween_property(_rig, "scale", Vector2.ONE * target_scale, 0.35)
	_camera_motion.parallel().tween_property(_rig, "position", target_pos, 0.35)


## Someone walks up and stands to the right of the monitor while a desk-visit card is open.
func _make_visitor() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = Vector2(360, 820)
	c.position = Vector2(VIEW.x + 40, 300)
	c.modulate.a = 0.0
	c.draw.connect(func() -> void:
		var base := Game.npc_color(_visitor_npc) if _visitor_npc != "" else Color("e8563a")
		var jacket := base.darkened(0.62)
		var shirt := Color("f2ece2").lerp(base, 0.18).darkened(0.28)
		var hair := Color("23262e")
		var rim := base.lightened(0.15)
		# Stylized shoulders & torso
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(44, 390), Vector2(88, 326), Vector2(150, 308), Vector2(210, 308),
			Vector2(272, 326), Vector2(316, 390), Vector2(342, 820), Vector2(18, 820)]), jacket)
		# Shirt collar V-neck & lapel accent
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(148, 308), Vector2(212, 308), Vector2(180, 394)]), shirt)
		# Neck
		c.draw_rect(Rect2(158, 250, 44, 68), jacket.lightened(0.12))
		# Head silhouette
		c.draw_circle(Vector2(180, 178), 78, jacket.lightened(0.16))
		# Stylized hair cap
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(102, 176), Vector2(106, 124), Vector2(142, 96), Vector2(186, 92),
			Vector2(236, 108), Vector2(258, 152), Vector2(252, 184), Vector2(238, 146),
			Vector2(194, 134), Vector2(138, 140), Vector2(114, 166)]), hair)
		# Toon rim highlight facing the monitor/window
		c.draw_arc(Vector2(180, 178), 78, -PI * 0.92, -PI * 0.25, 28, rim, 3.5, true)
		c.draw_polyline(PackedVector2Array([Vector2(46, 390), Vector2(88, 326), Vector2(148, 308)]), rim, 3.5, true)
		# Floating name tag pill beside visitor
		if _visitor_npc != "":
			var label_text := Game.npc_name(_visitor_npc)
			var f := UITheme.font(false, true)
			var tw := f.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			var pill := Rect2(180 - tw * 0.5 - 16, 62, tw + 32, 28)
			c.draw_rect(pill, Color("23262e").lerp(base, 0.2), true)
			c.draw_rect(pill, rim, false, 1.8)
			c.draw_string(f, Vector2(pill.position.x + 16, pill.position.y + 19), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("f2ece2")))
	return c


func visitor_npc() -> String:
	return _visitor_npc


func _update_visitor() -> void:
	var c: Dictionary = Story.events.pending()
	var npc := String(c.get("from", "")) if c.get("format", "") == "desk_visit" else ""
	if npc == _visitor_npc:
		return
	_visitor_npc = npc
	_visitor.queue_redraw()
	var t := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if npc != "":
		Sfx.footsteps(3, 0.2)
		_visitor.position = Vector2(VIEW.x + 40, 300)
		t.tween_property(_visitor, "position:x", 1500.0, 0.7)
		t.parallel().tween_property(_visitor, "modulate:a", 0.97, 0.4)
	else:
		t.tween_property(_visitor, "position:x", VIEW.x + 40, 0.5)
		t.parallel().tween_property(_visitor, "modulate:a", 0.0, 0.5)


func view_mode() -> String:
	return _view


# --- Workstation tiers ------------------------------------------------------------
## 0 intern: one monitor · 1 junior: + portrait side monitor · 2+: desk mat and nameplate.
static func tier_for(rank: int) -> int:
	return clampi(rank, 0, 2)


func _update_workstation(silent: bool) -> void:
	var tier := tier_for(int(Game.state.get("rank", 0)))
	if tier == _tier:
		return
	var upgraded := _tier >= 0 and tier > _tier
	_tier = tier
	_room.tier = tier
	_room.refresh_props()
	if tier >= 1 and _side == null:
		_build_side_monitor()
	elif tier < 1 and _side != null:
		_side.queue_free()
		_side = null
	if _screen_powered:
		_apply_view(_view)
	if upgraded and not silent:
		Game.notify("tasks", Game.L("워크스테이션 업그레이드", "Workstation upgrade"),
			Game.L("보조 모니터가 설치됐습니다. 업무 상태가 오른쪽 화면에 표시됩니다.", "A side monitor was installed. Your work status shows on the right.") if tier == 1
			else Game.L("모니터 암과 데스크 매트, 명패가 생겼습니다.", "You got a monitor arm, a desk mat and a nameplate."))


## Clean matte-glass finish on the monitor: crisp paper look in light mode, gentle depth in dark mode.
func _screen_fx_for_mode(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("vignette", 0.05 if UITheme.is_light() else 0.18)
	mat.set_shader_parameter("scanlines", 0.0 if UITheme.is_light() else 0.008)
	mat.set_shader_parameter("glare", 0.032 if UITheme.is_light() else 0.055)


func _build_side_monitor() -> void:
	_side = Control.new()
	_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rig.add_child(_side)
	_rig.move_child(_side, _room.get_index() + 1)
	var frame_size := SIDE_SCREEN + Vector2(SIDE_BEZEL * 2.0, SIDE_BEZEL * 2.0)
	var frame := Panel.new()
	var sb := UITheme.box(Color("16181d"), 10, Color("2b2e36"), 0, 2, 0)
	sb.shadow_size = 30
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_offset = Vector2(0, 10)
	frame.add_theme_stylebox_override("panel", sb)
	frame.position = SIDE_POS
	frame.size = frame_size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.add_child(frame)
	var container := SubViewportContainer.new()
	container.stretch = false
	container.position = SIDE_POS + Vector2(SIDE_BEZEL, SIDE_BEZEL)
	container.size = SIDE_SCREEN * SUPERSAMPLE
	container.scale = Vector2.ONE / SUPERSAMPLE
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var vp := SubViewport.new()
	vp.size = Vector2i(SIDE_SCREEN * SUPERSAMPLE)
	vp.size_2d_override = Vector2i(SIDE_SCREEN)
	vp.size_2d_override_stretch = true
	vp.gui_disable_input = true
	container.add_child(vp)
	_side.add_child(container)
	var screen := SideScreen.new()
	screen.theme = theme
	screen.size = SIDE_SCREEN
	vp.add_child(screen)
	var fx := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = ScreenShader
	_screen_fx_for_mode(mat)
	fx.material = mat
	fx.position = container.position
	fx.size = SIDE_SCREEN
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.add_child(fx)
