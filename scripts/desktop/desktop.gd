extends Control
## WORKSTATION OS — the in-game operating system shown on the monitor.

signal booted

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Icon := preload("res://scripts/ui/icon.gd")
const OSWindow := preload("res://scripts/desktop/os_window.gd")
const Apps := preload("res://scripts/desktop/apps.gd")

const TOPBAR_H := 32.0
const DOCK_H := 86.0

var apps: Array[Dictionary] = [
	{"id": "ide", "name": "DevIDE", "icon": "code", "color": Color("5b8cff"), "size": Vector2(900, 540)},
	{"id": "terminal", "name": "Terminal", "icon": "terminal", "color": Color("3ddc84"), "size": Vector2(720, 420)},
	{"id": "codehub", "name": "CodeHub", "icon": "pr", "color": Color("a78bfa"), "size": Vector2(940, 560)},
	{"id": "chat", "name": "TeamChat", "icon": "chat", "color": Color("f5a524"), "size": Vector2(800, 520)},
	{"id": "tasks", "name": "TaskBoard", "icon": "tasks", "color": Color("ec4899"), "size": Vector2(900, 520)},
	{"id": "lab", "name": "Request Lab", "icon": "lab", "color": Color("2dd4bf"), "size": Vector2(860, 560)},
	{"id": "docs", "name": "Docs", "icon": "doc", "color": Color("fbbf24"), "size": Vector2(820, 560)},
	{"id": "wiki", "name": "Wiki", "icon": "wiki", "color": Color("22c3c3"), "size": Vector2(800, 540)},
	{"id": "monitor", "name": "Monitor", "icon": "monitor", "color": Color("ff6b6b"), "size": Vector2(860, 520)},
	{"id": "ai", "name": "AICode", "icon": "ai", "color": Color("c084fc"), "size": Vector2(850, 560)},
	{"id": "browser", "name": "Relay Browser", "icon": "relay", "color": Color("87dcc7"), "size": Vector2(940, 572)},
	{"id": "dashboard", "name": "Dashboard", "icon": "dashboard", "color": Color("94a3b8"), "size": Vector2(860, 540)},
	{"id": "pork", "name": "Pork Git", "icon": "pork", "color": Color("f39677"), "size": Vector2(960, 565)},
]

var _windows: Control
var _toasts: VBoxContainer
var event_ui: Control         # pending event card (call / desk visit / popup)
var _pills: VBoxContainer
var _clock: Label
var _mission_pill: PanelContainer
var _mission_dot: Control
var _mission_chip: Label
var _status_label: Label
var _cond_fill: Panel
var _cond_label: Label
var _money_label: Label
var _end_day_btn: Button
var _guide: PanelContainer
var _guide_body: VBoxContainer
var _boot: ColorRect
var _boot_log: Label
var _boot_logo: Control
var _overlay: Control
var _alert: ColorRect
var _open := {}
var _dots := {}
var _badges := {}
var _dock_buttons := {}
var _dock_tooltip: PanelContainer
var _dock_tooltip_label: Label
var _wallpaper_canvas: Control
var _cascade := 0
var _chapter_done := false
var _content_done := false
var _slack_time := 0.0
var _walkby_cooldown := 25.0
var _walkby_active := false
var _highlight := ""
var _pulse := 0.0
var _day_transitioning := false
var _wallpaper_logo: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_wallpaper()
	_windows = Control.new()
	_windows.set_anchors_preset(Control.PRESET_FULL_RECT)
	_windows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_windows)
	_windows.child_order_changed.connect(_sync_window_focus)
	_build_topbar()
	_build_dock()
	_build_guide()
	_build_toasts()
	event_ui = preload("res://scripts/desktop/event_card_ui.gd").new()
	add_child(event_ui)
	_alert = ColorRect.new()
	_alert.set_anchors_preset(Control.PRESET_FULL_RECT)
	_alert.color = Color(1, 0.2, 0.2, 0)
	_alert.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_alert)
	_build_boot_screen()

	Game.time_changed.connect(func(_d: int, _m: int) -> void:
		_clock.text = Game.clock_text()
		_wallpaper_logo.text = Game.employer_name())
	Game.event.connect(_on_desktop_event)
	Game.toast.connect(notify)
	Game.relation_changed.connect(_on_relation)
	Game.chat_added.connect(func(_m: Dictionary) -> void: _update_badges())
	Game.chat_updated.connect(_update_badges)
	Game.condition_changed.connect(_update_status)
	Game.wallet_changed.connect(_update_status)
	CodeHub.pr_changed.connect(func(_id: int) -> void: _update_badges())
	CodeHub.prs_changed.connect(_update_badges)
	Story.objectives_changed.connect(_on_objectives_changed)
	Game.day_finished.connect(_on_day_finished)
	Story.chapter_finished.connect(func() -> void: _chapter_done = true)
	Story.content_paused.connect(func() -> void: _content_done = true)


func _process(delta: float) -> void:
	# Tutorial: pulse the dock icon of the app the current step needs.
	_pulse += delta
	for id in _dock_buttons:
		var b: Control = _dock_buttons[id]
		if id == _highlight and not _open.has(id):
			b.modulate = Color(1, 1, 1).lerp(Color(1.6, 1.6, 1.6), 0.5 + 0.5 * sin(_pulse * 5.0))
		else:
			b.modulate = Color.WHITE
	_check_slacking(delta)


## Clicking anywhere on a window brings it to the front.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode != KEY_F2:
		if key.keycode == KEY_F3 and _overlay == null and not (is_instance_valid(_boot) and _boot.visible and not _boot.is_queued_for_deletion()):
			open_resource("browser", "arcade")
			get_viewport().set_input_as_handled()
			return
		var focused := get_viewport().gui_get_focus_owner()
		if not key.is_command_or_control_pressed() and not key.alt_pressed:
			var typing: bool = (focused is LineEdit and focused.editable) or (focused is TextEdit and focused.editable)
			if typing and (key.unicode >= 32 or key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_BACKSPACE, KEY_DELETE]):
				Sfx.type_key(key.keycode)
		if key.ctrl_pressed and _overlay == null and not (is_instance_valid(_boot) and _boot.visible and not _boot.is_queued_for_deletion()):
			# Ctrl+1..0 opens dock apps, Ctrl+W closes, Ctrl+M minimizes the front window.
			var digit := key.keycode - KEY_1 if key.keycode >= KEY_1 and key.keycode <= KEY_9 else (9 if key.keycode == KEY_0 else -1)
			if digit >= 0 and digit < apps.size():
				open_app(apps[digit]["id"])
				get_viewport().set_input_as_handled()
				return
			var front := top_window_app()
			if front != "" and key.keycode == KEY_W:
				(_open[front] as Control).close()
				get_viewport().set_input_as_handled()
				return
			if front != "" and key.keycode == KEY_M:
				minimize(front)
				get_viewport().set_input_as_handled()
				return
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	var count := _windows.get_child_count()
	for i in range(count - 1, -1, -1):
		var w := _windows.get_child(i) as Control
		if w.visible and not w._closing and not w.is_queued_for_deletion() and w.get_global_rect().has_point(mb.position):
			if i != count - 1:
				w.move_to_front()
			return


# --- Apps & windows ---------------------------------------------------------

func open_app(id: String) -> void:
	Game.emit_event("app_opened", {"app": id})
	if _open.has(id):
		var w: Control = _open[id]
		if not w.visible:
			w.visible = true
			w.move_to_front()
			Sfx.play("window", 1.1, -8.0)
			w.pop_in()
		elif top_window_app() == id:
			minimize(id)
		else:
			w.move_to_front()
		return
	var app := _app(id)
	var pos := Vector2(40 + _cascade * 30, TOPBAR_H + 14 + _cascade * 22)
	# With larger text the desktop has fewer logical pixels: keep every new window on screen.
	var win_size: Vector2 = app["size"]
	if size.x > pos.x + 400 and size.y > pos.y + 300:
		win_size = win_size.min(size - pos - Vector2(12, 8))
	var win := OSWindow.new()
	win.setup(id, app["name"], app["color"], app["icon"], Apps.build(id, self), win_size)
	win.position = pos
	_cascade = (_cascade + 1) % 6
	_windows.add_child(win)
	win.closed.connect(_on_window_closed.bind(id))
	win.minimized.connect(minimize.bind(id))
	win.visibility_changed.connect(_sync_window_focus)
	_open[id] = win
	(_dots[id] as Control).modulate.a = 1.0
	Sfx.play("window", 1.1, -6.0)
	win.pop_in()


## Hide a window into the dock (click the dock icon to bring it back).
func minimize(id: String) -> void:
	if not _open.has(id):
		return
	var w: Control = _open[id]
	Sfx.play("window", 0.85, -10.0)
	w.pivot_offset = Vector2(w.size.x / 2.0, w.size.y)
	var t := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_property(w, "scale", Vector2.ONE * 0.6, 0.16)
	t.parallel().tween_property(w, "modulate:a", 0.0, 0.16)
	t.tween_callback(func() -> void:
		w.visible = false
		w.scale = Vector2.ONE
		w.modulate.a = 1.0)


func close_all() -> void:
	for id in _open.keys():
		(_open[id] as Control).queue_free()
		_on_window_closed(id)
	_open.clear()


## Source shortcuts only navigate; they never execute terminal commands.
func open_resource(app_id: String, target: String) -> void:
	if _app(app_id).is_empty():
		return
	if top_window_app() != app_id:
		open_app(app_id)
	if app_id == "codehub" and target.begins_with("ci:"):
		var ci = _find_method(_open[app_id], "open_ci")
		if ci != null:
			ci.open_ci(target.trim_prefix("ci:").to_int())
		return
	var method := {"wiki": "open_page", "ide": "open_file", "codehub": "open_mission_diff", "browser": "open_page", "tasks": "open_product_tab", "chat": "open_channel", "monitor": "open_archive", "dashboard": "open_board"}.get(app_id, "") as String
	if method != "" and not target.is_empty():
		var content := _find_method(_open[app_id], method)
		if content != null:
			content.call(method, target)


func next_action(m: RefCounted) -> Dictionary:
	if m == null or not m.is_current():
		return {}
	var pr: Dictionary = m.pr()
	if pr.get("state") == "open" and pr["ci"]["state"] == "fail":
		return {"app": "codehub", "target": "ci:%d" % int(pr["id"]), "label": Game.L("실패한 CI 보기", "Open failed CI")}
	var step: Dictionary = m.current_objective()
	var standard := {"pr": "codehub", "ci": "codehub", "merged": "codehub", "approved": "codehub", "tests": "terminal",
		"branch": "pork", "commit": "pork", "push": "pork", "sync": "pork"}
	var app_id: String = step.get("app", standard.get(step.get("id"), ""))
	var app := _app(app_id)
	if app.is_empty():
		return {}
	return {"app": app_id, "target": step.get("target", ""), "label": Game.L("%s 열기", "Open %s") % app["name"]}


func _on_window_closed(id: String) -> void:
	if _open.has(id):
		Sfx.play("window", 0.8, -8.0)
	_open.erase(id)
	(_dots[id] as Control).modulate.a = 0.0
	_sync_window_focus()


func _app(id: String) -> Dictionary:
	for a in apps:
		if a["id"] == id:
			return a
	return {}


func top_window_app() -> String:
	var n := _windows.get_child_count()
	for i in range(n - 1, -1, -1):
		var w = _windows.get_child(i)
		if not w.is_queued_for_deletion() and not w._closing and w.visible:
			return w.app_id
	return ""


func _on_desktop_event(kind: String, _d: Dictionary) -> void:
	if kind == "wallpaper_changed" and is_instance_valid(_wallpaper_canvas):
		_wallpaper_canvas.queue_redraw()


func _sync_window_focus() -> void:
	if is_queued_for_deletion() or not is_inside_tree():
		return
	var front := top_window_app()
	for window in _windows.get_children():
		if is_instance_valid(window) and not window.is_queued_for_deletion():
			window.set_active(window.app_id == front and not window._closing)
	for id in _dots:
		if not is_instance_valid(_dots[id]):
			continue
		var dot: Panel = _dots[id]
		var is_open := _open.has(id)
		var is_front: bool = id == front and is_open
		dot.modulate.a = 1.0 if is_open else 0.0
		dot.custom_minimum_size = Vector2(14, 3) if is_front else Vector2(5, 3)
		dot.add_theme_stylebox_override("panel", UITheme.box(UITheme.ACCENT if is_front else UITheme.INK3, 2))
		if _dock_buttons.has(id) and is_instance_valid(_dock_buttons[id]):
			var btn: Button = _dock_buttons[id]
			btn.add_theme_stylebox_override("normal", UITheme.box(UITheme.ACCENT_SOFT if is_front else Color.TRANSPARENT, 12))


# --- Slacking & the boss walk-by -----------------------------------------------------

func _is_slacking() -> bool:
	if top_window_app() != "browser" or not _open.has("browser"):
		return false
	var b = _find_method(_open["browser"], "is_slacking")
	return b != null and b.is_slacking()


func _check_slacking(delta: float) -> void:
	if _walkby_active or _overlay != null or Story.active == null or Game.state["day_done"] or not Game.walkby_enabled:
		return
	_walkby_cooldown -= delta
	if not _is_slacking():
		_slack_time = maxf(0.0, _slack_time - delta)
		return
	_slack_time += delta
	if _walkby_cooldown <= 0.0 and _slack_time > 6.0 and randf() < delta / 12.0:
		_walkby()


func _walkby() -> void:
	_walkby_active = true
	var boss := "alex" if Game.day() >= 4 else "daniel"
	Sfx.footsteps(7, 0.45)
	Sfx.play("heart", 1.0, -2.0)
	_main_call("boss_pass")
	notify("dashboard", Game.L("누군가 다가오는 발소리...", "Footsteps behind you..."), Game.L("%s 님이 자리 쪽으로 걸어옵니다! 업무 화면으로 바꾸세요!", "%s is walking toward your desk! Switch to something work-related!") % Game.npc_name(boss))
	var t := create_tween().set_loops(3)
	t.tween_property(_alert, "color:a", 0.16, 0.35)
	t.tween_property(_alert, "color:a", 0.0, 0.35)
	await get_tree().create_timer(3.2).timeout
	if _is_slacking():
		Game.emit_event("caught", {})
		_main_call("shake", 14.0)
		Game.inc_stat("caught_slacking")
		var n := Game.stat("caught_slacking")
		Game.relate(boss, {"work": -6 * n, "agree": -2})
		Game.say(boss, Game.LL("...업무 시간이에요. 지금 하는 일부터 마무리해 주세요." if n == 1 else "또요? 이건 평가에 반영할 수밖에 없어요.",
			"...It's work time. Please finish what you're on first." if n == 1 else "Again? I'll have to factor this into your review."))
	else:
		Sfx.play("relief")
		notify("dashboard", Game.L("휴...", "Phew..."), Game.L("안 들켰다.", "Not caught."))
	_slack_time = 0.0
	_walkby_cooldown = 45.0
	_walkby_active = false


func _find_method(n: Node, method: String) -> Node:
	if n.has_method(method):
		return n
	for c in n.get_children():
		var f := _find_method(c, method)
		if f != null:
			return f
	return null


# --- Notifications ----------------------------------------------------------

func notify(app_id: String, title: String, body: String) -> void:
	var app := _app(app_id)
	if app.is_empty():
		app = {"name": "NEXORA", "color": UITheme.TEXT2, "icon": "bell"}
	# Toasts are raised cards with an ink glyph; records and achievements (Dashboard) get coral.
	var accent: Color = UITheme.ACCENT if app_id == "dashboard" else UITheme.INK
	var card := PanelContainer.new()
	var sb := UITheme.box(UITheme.RAISED, 12, UITheme.LINE, 12, 1, 0)
	sb.shadow_size = 14
	sb.shadow_color = Color(0.09, 0.10, 0.14, 0.14 if UITheme.is_light() else 0.4)
	card.add_theme_stylebox_override("panel", sb)
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var row := UITheme.hbox(10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var npc := _npc_from_title(title)
	if (app_id == "chat" or app_id == "browser") and npc != "":
		row.add_child(UITheme.avatar(npc, 30))
	else:
		var holder := PanelContainer.new()
		holder.add_theme_stylebox_override("panel", UITheme.box(UITheme.ACCENT_SOFT if app_id == "dashboard" else UITheme.wash(0.06), 8, Color(0, 0, 0, 0), 6))
		holder.add_child(Icon.make(app["icon"], accent, 18))
		holder.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(holder)
	var v := UITheme.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := UITheme.hbox(6)
	head.add_child(UITheme.bold(title, 12, UITheme.INK))
	head.add_child(UITheme.label("· " + String(app["name"]), 11, UITheme.MUTED))
	v.add_child(head)
	var text := UITheme.label(body if body.length() < 140 else body.left(137) + "...", 13, UITheme.TEXT)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 250
	v.add_child(text)
	row.add_child(v)
	card.add_child(row)
	card.gui_input.connect(func(e: InputEvent) -> void:
		var click := e as InputEventMouseButton
		if click != null and click.pressed:
			if _app(app_id).size() > 0:
				open_app(app_id)
			_dismiss(card)
	)
	card.modulate.a = 0.0
	var live := _toasts.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())
	if live.size() >= 3:
		live[0].queue_free()
	_toasts.add_child(card)
	card.pivot_offset = Vector2(330, 0)
	card.scale = Vector2(0.92, 0.92)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 1.0, 0.25)
	tw.tween_property(card, "scale", Vector2.ONE, 0.3)
	get_tree().create_timer(7.0).timeout.connect(_dismiss.bind(card))


func _npc_from_title(title: String) -> String:
	for id in Game.NPCS:
		if Game.npc_name(id) == title:
			return id
	return ""


func _dismiss(card) -> void:  # untyped: the card may already be freed
	if not is_instance_valid(card) or (card as Node).is_queued_for_deletion():
		return
	var t := create_tween()
	t.tween_property(card, "modulate:a", 0.0, 0.2)
	t.tween_callback(card.queue_free)


func _on_relation(npc: String, key: String, delta: int) -> void:
	if delta == 0:
		return
	var good := delta > 0
	var pill := PanelContainer.new()
	var c := UITheme.OK if good else UITheme.ERR
	var sb := UITheme.box(Color(UITheme.RAISED, 0.96), 14, Color(c, 0.55), 0, 1, 0)
	sb.shadow_size = 10
	sb.shadow_color = Color(0.09, 0.10, 0.14, 0.14 if UITheme.is_light() else 0.4)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pill.add_theme_stylebox_override("panel", sb)
	pill.add_child(UITheme.bold("%s  ·  %s %s%d" % [Game.npc_name(npc), Game.rel_label(key), "+" if good else "", delta], 12, UITheme.tint(c)))
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pills.add_child(pill)
	var t := create_tween()
	t.tween_interval(2.6)
	t.tween_property(pill, "modulate:a", 0.0, 0.4)
	t.tween_callback(pill.queue_free)


func _update_badges() -> void:
	var unread := 0
	for ch in Game.state["unread"]:
		if ch != "connectly":
			unread += int(Game.state["unread"][ch])
	_set_badge("chat", unread)
	_set_badge("browser", int(Game.state["unread"].get("connectly", 0)))
	var pending := 0
	for p in CodeHub.prs():
		if p["state"] != "open":
			continue
		if p["flags"].get("needs_my_comment", false):
			pending += 1
		elif p["author"] == "me" and p["review"]["state"] == "changes":
			pending += 1
	_set_badge("codehub", pending)


func _set_badge(id: String, n: int) -> void:
	if not _badges.has(id):
		return
	var b: PanelContainer = _badges[id]
	b.visible = n > 0
	(b.get_child(0) as Label).text = str(n) if n < 10 else "9+"


func _update_status() -> void:
	var c := Game.condition()
	var col := UITheme.OK if c >= 60 else (UITheme.WARN if c >= 25 else UITheme.ERR)
	_status_label.text = "%s %d%%   %s" % [Game.L("컨디션", "Energy"), c, Game.won(Game.money())]
	if _cond_label != null:
		_cond_label.text = "%d%%" % c
		_cond_label.add_theme_color_override("font_color", UITheme.tint(col))
	if _cond_fill != null:
		_cond_fill.anchor_right = clampf(float(c) / 100.0, 0.04, 1.0)
		_cond_fill.add_theme_stylebox_override("panel", UITheme.box(UITheme.tint(col) if UITheme.is_light() else col, 3))
	if _money_label != null:
		_money_label.text = Game.won(Game.money())


func _on_objectives_changed() -> void:
	var m = Story.active
	if m == null:
		var done_day := bool(Game.state["day_done"])
		_mission_chip.text = Game.L("오늘 업무 완료", "Done for today") if done_day else ""
		_mission_pill.visible = done_day
		if _mission_dot != null:
			_mission_dot.color = UITheme.OK
			_mission_dot.queue_redraw()
	else:
		var done: int = m.objectives.filter(func(o: Dictionary) -> bool: return m.is_done(o["id"])).size()
		_mission_chip.text = "%s%s  ·  %d/%d" % [(m.issue + " ") if m.issue != "" else "", m.title_text(), done, m.objectives.size()]
		_mission_pill.visible = true
		if _mission_dot != null:
			_mission_dot.color = UITheme.ACCENT
			_mission_dot.queue_redraw()
	_render_guide()


# --- Tutorial guide ---------------------------------------------------------------

func _build_guide() -> void:
	_guide = PanelContainer.new()
	var sb := UITheme.box(Color(UITheme.RAISED, 0.97), 12, UITheme.LINE, 14, 1, 0)
	sb.border_width_left = 4
	sb.border_color = UITheme.ACCENT
	sb.content_margin_left = 16
	sb.shadow_size = 18
	sb.shadow_color = Color(0.09, 0.10, 0.14, 0.18 if UITheme.is_light() else 0.45)
	_guide.add_theme_stylebox_override("panel", sb)
	_guide.anchor_top = 1.0
	_guide.anchor_bottom = 1.0
	_guide.offset_left = 12
	_guide.offset_top = -DOCK_H - 10
	_guide.offset_right = 358
	_guide.offset_bottom = -DOCK_H - 10
	_guide.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_guide.visible = false
	_guide_body = UITheme.vbox(6)
	_guide.add_child(_guide_body)
	add_child(_guide)


func _render_guide() -> void:
	var m = Story.active
	if m == null or not m.tutorial:
		_guide.visible = false
		_highlight = ""
		return
	var o: Dictionary = m.current_objective()
	if o.is_empty():
		_guide.visible = false
		_highlight = ""
		return
	_guide.visible = true
	_highlight = String(o.get("app", ""))
	UITheme.clear(_guide_body)
	var head := UITheme.hbox(8)
	head.add_child(Icon.make("ai", UITheme.ACCENT, 14))
	var done: int = m.objectives.filter(func(x: Dictionary) -> bool: return m.is_done(x["id"])).size()
	head.add_child(UITheme.bold(Game.L("튜토리얼  %d/%d", "Tutorial  %d/%d") % [done + 1, m.objectives.size()], 12, UITheme.shift(UITheme.ACCENT, 0.3)))
	head.add_child(UITheme.spacer())
	var details := UITheme.button(Game.L("접기", "Collapse") if Game.tutorial_details else Game.L("자세히", "Details"))
	details.pressed.connect(func() -> void:
		Game.set_tutorial_details(not Game.tutorial_details)
		_render_guide())
	head.add_child(details)
	_guide_body.add_child(head)
	_guide_body.add_child(UITheme.wrap(Game.tx(o["text"]), 14, UITheme.TEXT))
	if Game.tutorial_details and o.has("guide"):
		var g := UITheme.label(Game.tx(o["guide"]), 12, UITheme.TEXT2)
		g.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		g.custom_minimum_size.x = 300
		if "\n  " in Game.tx(o["guide"]):
			g.add_theme_font_override("font", UITheme.font(true))
		_guide_body.add_child(g)
	var row := HFlowContainer.new()
	_guide_body.add_child(row)
	var action := next_action(m)
	if not action.is_empty():
		var jump := UITheme.button(action["label"], "primary")
		jump.pressed.connect(open_resource.bind(action["app"], action["target"]))
		row.add_child(jump)
	if o.get("alternative") == "pork":
		var git_client := UITheme.button(Game.L("Pork Git 열기", "Open Pork Git"))
		git_client.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		git_client.pressed.connect(open_resource.bind("pork", ""))
		row.add_child(git_client)
	_guide.modulate.a = 0.0
	create_tween().tween_property(_guide, "modulate:a", 1.0, 0.3)


# --- Boot ---------------------------------------------------------------------

func boot() -> void:
	if not Workspace.slot_locked:
		var picker := preload("res://scripts/desktop/slot_picker.gd").new()
		_boot.add_child(picker)
		await picker.chosen
		picker.queue_free()
	var continuing := Workspace.exists() and Game.has_save()
	if Workspace.exists() != Game.has_save() or (not continuing and Game.Slots.inspect(Workspace.slot).status != "empty"):
		_boot_log.text += Game.L("작업 저장소와 진행 파일 중 하나를 찾을 수 없습니다. 기존 파일은 유지했습니다.\n", "The repository or progress file is missing. Existing files were retained.\n")
		_show_load_recovery()
		return
	if not continuing:
		await _first_run_setup()
	_boot_log.text += Game.L("슬롯 %d\n", "Slot %d\n") % Workspace.slot
	var lines := [
		"NEXORA Workstation BIOS v2.6.1",
		"CPU: 12-Core @ 3.8GHz .............. OK",
		"Memory: 32768 MB ................... OK",
		"Network: corp-lan .................. CONNECTED",
	]
	for line in lines:
		_boot_log.text += str(line) + "\n"
		await get_tree().create_timer(0.1).timeout
	var status: String = Game.Slots.inspect(Workspace.slot).status
	if (continuing and status != "ready") or (not continuing and status != "empty"):
		_show_load_recovery()
		return
	if Game.last_load_recovered:
		_boot_log.text += Game.L("이전 백업에서 진행을 복구했습니다.\n", "Progress recovered from the previous backup.\n")
	_boot_log.text += "Mounting /home/newhire ................ "
	var ws := await Workspace.prepare()
	_boot_log.text += ("OK" if ws["ok"] else "FAILED") + "\n"
	if not ws["ok"]:
		_boot_log.text += "\n[!] %s\n" % ws["message"]
		_show_load_recovery()
		return
	if not continuing and not Game.save_initial():
		_boot_log.text += Game.L("첫 저장 실패\n", "Initial save failed\n")
		_show_load_recovery()
		return
	var runtime_ready := Workspace.has_node_runtime()
	if continuing:
		_boot_log.text += "Restoring session (DAY %d) ............. OK\n" % Game.day()
	_boot_log.text += "\nBooting WORKSTATION OS...\n"
	await get_tree().create_timer(0.3).timeout
	var t := create_tween()
	t.tween_property(_boot_log, "modulate:a", 0.0, 0.3)
	t.tween_callback(func() -> void: Sfx.play("boot"))
	t.tween_property(_boot_logo, "modulate:a", 1.0, 0.5)
	t.tween_interval(0.7)
	t.tween_property(_boot, "modulate:a", 0.0, 0.6)
	await t.finished
	_boot.queue_free()
	_clock.text = Game.clock_text()
	_update_status()
	_end_day_btn.text = Game.L("퇴근하기", "Clock out")
	Sfx.start_music()
	Game.event.connect(_on_fx_event)
	booted.emit()
	if continuing and Workspace.restore_changed:
		Game.notify("dashboard", Game.L("저장된 상태와 Git 상태가 다릅니다", "Git changed since the saved checkpoint"), Game.L("현재 파일과 커밋은 유지했습니다. 진행 중인 PR과 CI를 다시 확인합니다.", "Current files and commits were preserved. Pending PRs and CI will be checked again."))
	_update_badges()
	if not runtime_ready:
		Game.notify("terminal", Game.L("테스트 준비", "Test setup"),
			Game.L("Node.js가 필요합니다. 설치한 뒤 게임을 다시 열면 테스트를 실행할 수 있어요.",
				"Install Node.js, then reopen the game to run tests."))
	if continuing:
		Story.resume()
		if Game.state["day_done"]:
			_on_day_finished(Game.day())
	else:
		Story.start_new()
	_on_objectives_changed()


func _show_load_recovery() -> void:
	var help := UITheme.wrap(Game.L("파일과 권한을 확인한 뒤 게임을 다시 실행해 슬롯을 선택하세요.", "Check the files and permissions, then restart the game to choose a slot."), 15, UITheme.TEXT2)
	help.position = Vector2(36, 280)
	help.custom_minimum_size.x = 650
	_boot.add_child(help)


## First run: pick a language and enter your name.
func _first_run_setup() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boot.add_child(center)
	var v := UITheme.vbox(14)
	v.custom_minimum_size.x = 420
	center.add_child(v)
	var title := UITheme.bold("", 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	v.add_child(UITheme.label("Language / 언어", 12, UITheme.MUTED))
	var langs := UITheme.hbox(10)
	var ko := UITheme.button("한국어")
	var en := UITheme.button("English")
	for b in [ko, en]:
		b.custom_minimum_size = Vector2(0, 40)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		langs.add_child(b)
	v.add_child(langs)
	var name_label := UITheme.label("", 12, UITheme.MUTED)
	v.add_child(name_label)
	var name_edit := LineEdit.new()
	name_edit.max_length = 20
	name_edit.custom_minimum_size.y = 38
	v.add_child(name_edit)
	var start := UITheme.button("", "ok")
	start.custom_minimum_size.y = 42
	v.add_child(start)
	var refresh := func() -> void:
		name_label.text = Game.L("이름 (사내 메신저와 커밋에 표시됩니다)", "Your name (shown in chat and commits)")
		name_edit.placeholder_text = Game.L("예: 김개발", "e.g. Alex Doe")
		start.text = Game.L("입사하기  →", "Start your first day  →")
		title.text = Game.L("NEXORA 입사를 환영합니다", "Welcome to NEXORA")
		var on := UITheme.box(UITheme.ACCENT, 7, Color(0, 0, 0, 0), 7)
		var off := UITheme.box(UITheme.BG3, 7, UITheme.LINE, 7)
		ko.add_theme_stylebox_override("normal", on if Game.lang == "ko" else off)
		en.add_theme_stylebox_override("normal", on if Game.lang == "en" else off)
	ko.pressed.connect(func() -> void:
		Game.set_language("ko")
		refresh.call())
	en.pressed.connect(func() -> void:
		Game.set_language("en")
		refresh.call())
	refresh.call()
	var done := [false]
	var submit := func() -> void:
		Game.set_language(Game.lang)
		var n := name_edit.text.strip_edges()
		Game.state["player_name"] = n if n != "" else "New Hire"
		Game.state["repo_lang"] = Game.lang
		done[0] = true
	start.pressed.connect(submit)
	name_edit.text_submitted.connect(func(_t: String) -> void: submit.call())
	name_edit.call_deferred("grab_focus")
	while not done[0]:
		await get_tree().process_frame
	center.queue_free()


# --- Day cycle ----------------------------------------------------------------

func _on_day_finished(_d: int) -> void:
	_end_day_btn.visible = true
	_on_objectives_changed()
	notify("dashboard", Game.L("오늘 업무 완료", "Done for today"), Game.L("상단의 '퇴근하기' 버튼을 눌러 하루를 마무리하세요.", "Press 'Clock out' at the top to wrap up the day."))


func _show_day_summary() -> void:
	if _overlay != null:
		return
	_overlay = ColorRect.new()
	(_overlay as ColorRect).color = Color(UITheme.DESK, 0.0)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var card := UITheme.panel(UITheme.BG1, 16, 26, UITheme.wash(0.08))
	card.custom_minimum_size = Vector2(900, 0)
	center.add_child(card)
	var v := UITheme.vbox(12)
	card.add_child(v)
	v.add_child(UITheme.label(Game.date_text(), 12, UITheme.MUTED))
	v.add_child(UITheme.bold(Game.L("업무 종료  ·  %s 퇴근", "Clocking out at %s") % Game.time_text(), 24))
	var cols := UITheme.hbox(22)
	v.add_child(cols)
	cols.add_child(_grade_panel())
	var right := UITheme.vbox(12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)

	var today: Dictionary = Game.state["stats_today"]
	var stats := UITheme.hbox(8)
	for s in [["commits", Game.L("커밋", "Commits")], ["test_runs", Game.L("테스트", "Test runs")], ["ci_pass", Game.L("CI 통과", "CI green")],
			["ci_fail", Game.L("CI 실패", "CI red")], ["merges", Game.L("병합", "Merged")], ["caught_slacking", Game.L("딴짓 적발", "Caught")]]:
		var box := UITheme.panel(UITheme.BG2, 10, 10, Color(0, 0, 0, 0))
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bv := UITheme.vbox(0)
		var val := int(today.get(s[0], 0))
		var n := UITheme.bold(str(val), 22, UITheme.ERR if s[0] == "caught_slacking" and val > 0 else UITheme.TEXT)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bv.add_child(n)
		var l := UITheme.label(s[1], 11, UITheme.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bv.add_child(l)
		box.add_child(bv)
		stats.add_child(box)
	right.add_child(stats)
	if Game.day() == 1 and Story.status("d1_02") == "done":
		var first_pr := Story.mission("d1_02").pr() as Dictionary
		if first_pr.get("state") == "merged":
			right.add_child(UITheme.wrap(Game.L("첫 PR #%d 병합 · 팀의 README에 제품명이 바로잡혔어요.",
				"First PR #%d merged · The team README now shows the correct product name.") % int(first_pr["id"]), 13, UITheme.OK))
		right.add_child(UITheme.wrap(Game.L("내일 · 달빛상점 손님이 주문을 확인하다 프로필에 이상한 이름이 뜬다고 제보했어요.",
			"Tomorrow · A Moonlight shopper reported a strange profile name while checking an order."), 13, UITheme.TEXT2))
		var preview := UITheme.button(Game.L("제보 화면 미리 보기", "Preview the reported screen"))
		preview.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		preview.pressed.connect(func() -> void:
			_overlay.queue_free()
			_overlay = null
			open_resource("browser", "portal/profile"))
		right.add_child(preview)
	var investigations_today := Cases.archive().filter(func(id: String) -> bool: return int(Cases.record(id)["day"]) == Game.day()).size()
	if investigations_today > 0:
		right.add_child(UITheme.wrap(Game.L("오늘 조사 %d개를 정리했어요. Dashboard에서 가설과 배운 점을 다시 볼 수 있습니다.", "Filed %d investigations today. Revisit your hypotheses and lessons in Dashboard.") % investigations_today, 13, UITheme.shift(UITheme.ACCENT, 0.3)))

	right.add_child(UITheme.label(Game.L("오늘의 팀 관계 변화", "Team relationships today"), 12, UITheme.MUTED))
	var rel_today: Dictionary = Game.state["rel_today"]
	if rel_today.is_empty():
		right.add_child(UITheme.label(Game.L("변화 없음", "No change"), 13, UITheme.TEXT2))
	for npc in rel_today:
		var row := UITheme.hbox(10)
		row.add_child(UITheme.avatar(npc, 26))
		var nl := UITheme.label(Game.npc_name(npc), 13, UITheme.TEXT)
		nl.custom_minimum_size.x = 110
		row.add_child(nl)
		var chips := HFlowContainer.new()
		chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for key in rel_today[npc]:
			var dv := int(rel_today[npc][key])
			if dv != 0:
				chips.add_child(UITheme.chip("%s %s%d" % [Game.rel_label(key), "+" if dv > 0 else "", dv], UITheme.OK if dv > 0 else UITheme.ERR))
		row.add_child(chips)
		right.add_child(row)
	var salary: int = Game.SALARY[clampi(Game.state["rank"], 0, Game.SALARY.size() - 1)]
	right.add_child(UITheme.label((Game.L("오늘 급여 지급 완료 · %s", "Today's pay already received · %s") if Game.state["salary_days"].has(str(Game.day())) else Game.L("오늘 급여 +%s", "Today's pay +%s")) % Game.won(salary), 13, UITheme.OK))

	var btn := UITheme.button(Game.L("챕터 결과 보기", "Chapter result") if _chapter_done else (Game.L("현재 구간 정리", "Review this segment") if _content_done else Game.L("다음 날 출근하기  →", "Next day  →")), "primary")
	btn.custom_minimum_size = Vector2(0, 40)
	btn.pressed.connect(_on_next_day)
	v.add_child(btn)
	card.modulate.a = 0.0
	var t := create_tween().set_parallel(true)
	t.tween_property(_overlay, "color:a", 0.85, 0.4)
	t.tween_property(card, "modulate:a", 1.0, 0.4)


const GRADE_COLORS := {"S": Color("f4c95d"), "A": Color("3ddc84"), "B": Color("e8563a"), "C": Color("8a93a6")}


## Left column of the day summary: grade, daily goals, XP gained per skill.
func _grade_panel() -> Control:
	var career = Story.career
	var g: String = career.grade(Game.day())
	if g == "":
		g = career.grade_for_today()
	var col: Color = GRADE_COLORS.get(g, UITheme.MUTED)
	var box := UITheme.panel(UITheme.BG2, 14, 16, UITheme.recede(col, 0.55))
	box.custom_minimum_size.x = 300
	var v := UITheme.vbox(10)
	box.add_child(v)
	v.add_child(UITheme.label(Game.L("오늘의 평가", "Today's grade"), 11, UITheme.MUTED))
	var badge := Control.new()
	badge.custom_minimum_size = Vector2(0, 112)
	badge.draw.connect(func() -> void:
		var c := Vector2(badge.size.x / 2.0, 56)
		badge.draw_circle(c, 52, UITheme.recede(col, 0.7))
		badge.draw_arc(c, 52, 0, TAU, 64, col, 4.0, true)
		badge.draw_arc(c, 44, -PI * 0.85, -PI * 0.15, 32, UITheme.shift(col, 0.3), 2.0, true)
		var font := UITheme.font(false, true)
		var size := 64
		var w := font.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		badge.draw_string(font, c + Vector2(-w / 2.0, 22), g, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col))
	badge.pivot_offset = Vector2(150, 56)
	badge.scale = Vector2.ONE * 0.4
	create_tween().tween_property(badge, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.25)
	v.add_child(badge)
	var verdict: String = {"S": Game.L("완벽한 하루. 팀이 오늘 당신 이야기를 했어요.", "A perfect day. The team talked about you today."),
		"A": Game.L("좋은 하루였어요. 내일도 이 리듬으로.", "A good day. Keep this rhythm tomorrow."),
		"B": Game.L("할 일은 했어요. 목표 하나를 더 챙겨 봐요.", "The work got done. Aim for one more goal."),
		"C": Game.L("버틴 하루. 내일은 목표부터 확인해요.", "You got through it. Check the goals first tomorrow.")}.get(g, "")
	var vl := UITheme.wrap(verdict, 12, UITheme.TEXT2)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(vl)
	v.add_child(UITheme.label(Game.L("오늘의 목표", "Daily goals"), 11, UITheme.MUTED))
	for id in career.goals():
		var status: String = career.goal_status(id)
		var row := UITheme.hbox(8)
		row.add_child(UITheme.label("✓" if status == "done" else "✕", 14, UITheme.OK if status == "done" else UITheme.ERR.darkened(0.2)))
		var gl := UITheme.wrap(Game.tx(career.GOALS[id]["text"]), 12, UITheme.TEXT if status == "done" else UITheme.MUTED)
		gl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(gl)
		if status == "done":
			row.add_child(UITheme.label("+" + Game.won(career.GOAL_REWARD), 11, UITheme.OK))
		v.add_child(row)
	var gained: Dictionary = career.st()["xp_today"]
	if not gained.is_empty():
		v.add_child(UITheme.label(Game.L("오늘 얻은 경험치", "XP today"), 11, UITheme.MUTED))
		var chips := HFlowContainer.new()
		chips.add_theme_constant_override("h_separation", 6)
		chips.add_theme_constant_override("v_separation", 6)
		for skill in career.SKILLS:
			if int(gained.get(skill, 0)) > 0:
				chips.add_child(UITheme.chip("%s +%d" % [Game.tx(career.SKILLS[skill]["name"]), int(gained[skill])], Color(career.SKILLS[skill]["color"])))
		v.add_child(chips)
	return box


func _on_next_day() -> void:
	if _day_transitioning:
		return
	_day_transitioning = true
	if _chapter_done:
		Game.claim_salary()
		_show_ending()
		return
	if _content_done:
		Game.claim_salary()
		_show_content_summary()
		return
	_advance_workday()


func _continue_chapter() -> void:
	if not Story.can_continue_chapter() or not _chapter_done or not _day_transitioning:
		return
	_chapter_done = false
	_content_done = false
	_advance_workday()


func _advance_workday() -> void:
	var t := create_tween()
	t.tween_property(_overlay, "color:a", 1.0, 0.5)
	t.parallel().tween_property(_overlay.get_child(0), "modulate:a", 0.0, 0.3)
	await t.finished
	close_all()
	var main := get_tree().current_scene
	if main != null and main.has_method("night_transition"):
		await main.night_transition()
	Game.next_day()
	if main != null and main.has_method("morning_transition"):
		await main.morning_transition()
	Sfx.play("morning")
	_end_day_btn.visible = false
	UITheme.clear(_overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	var title := UITheme.bold(Game.date_text() + "   09:00", 30, UITheme.TEXT)
	center.add_child(title)
	_overlay.add_child(center)
	title.modulate.a = 0.0
	var t2 := create_tween()
	t2.tween_property(title, "modulate:a", 1.0, 0.5)
	t2.tween_interval(1.2)
	t2.tween_property(_overlay, "modulate:a", 0.0, 0.6)
	await t2.finished
	_overlay.queue_free()
	_overlay = null
	_day_transitioning = false
	Story.start_day(Game.day())
	_on_objectives_changed()


func _show_ending() -> void:
	if Game.chapter() == 12:
		# The last chapter closes on the ending itself (not provisional any more).
		Sfx.play("promote")
		show_epilogue()
		return
	if Game.chapter() == 11:
		_show_chapter11_ending()
		return
	if Game.chapter() == 10:
		_show_chapter10_ending()
		return
	if Game.chapter() == 9:
		_show_chapter9_ending()
		return
	if Game.chapter() == 8:
		_show_chapter8_ending()
		return
	if Game.chapter() == 7:
		_show_chapter7_ending()
		return
	if Game.chapter() == 6:
		_show_chapter6_ending()
		return
	if Game.chapter() == 5:
		_show_chapter5_ending()
		return
	if Game.chapter() == 4:
		_show_chapter4_ending()
		return
	if Game.chapter() == 3:
		_show_chapter3_ending()
		return
	if Game.chapter() == 2:
		_show_chapter2_ending()
		return
	UITheme.clear(_overlay)
	Sfx.play("promote")
	confetti(220)
	(_overlay as ColorRect).color = Color(UITheme.DESK, 0.96)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var v := UITheme.vbox(14)
	center.add_child(v)
	var left: bool = Game.state["flags"].get("ending", "") == "left"
	var promoted: bool = int(Game.state["rank"]) >= 1
	var interviewing: bool = left and Game.state["flags"].get("offer_stage", "") == "interview"
	var headline := (Game.L("Brightloop 면담을 이어 갑니다", "Continuing talks with Brightloop") if interviewing else Game.L("Brightloop으로 이직합니다", "You're moving to Brightloop")) if left else (
		Game.L("NEXORA 정규직 전환!", "Full-time at NEXORA!") if promoted else Game.L("인턴 기간이 연장되었습니다", "Your internship was extended"))
	var sub := (Game.L("현재 업무를 이어 가며 다음 기회를 알아봅니다.", "Keep building experience while exploring the next opportunity.") if interviewing else Game.L("NEXORA에서 배운 것들이 다음 커리어의 밑거름이 될 거예요.", "What you learned at NEXORA will carry your next role.")) if left else (
		Game.L("인턴으로 시작해 4일 만에 팀의 신뢰를 얻었습니다.", "You started as an intern and earned the team's trust in four days.") if promoted
		else Game.L("다음 달에는 더 많은 신뢰를 쌓아 보세요.", "Build more trust next month."))
	for lab in [
		UITheme.label("CHAPTER 1  —  " + Game.L("인턴의 첫 주", "THE INTERN WEEK"), 13, UITheme.ACCENT),
		UITheme.bold(headline, 28),
		UITheme.label(sub, 15, UITheme.TEXT2),
		UITheme.label(Game.L("직급: %s   ·   팀 평균 신뢰도 %d점   ·   잔액 %s", "Rank: %s   ·   Avg. team trust %d   ·   Balance %s") % [Game.rank_name(), roundi(float(Game.state["flags"].get("review_avg", Game.avg_trust()))), Game.won(Game.money())], 13, UITheme.MUTED),
		UITheme.label(Game.L("커밋 %d · PR %d · CI 통과 %d / 실패 %d · 리뷰 %d · 딴짓 적발 %d", "Commits %d · PRs %d · CI %d green / %d red · Reviews %d · Caught slacking %d") % [Game.stat("commits"), Game.stat("prs"), Game.stat("ci_pass"), Game.stat("ci_fail"), Game.stat("reviews"), Game.stat("caught_slacking")], 13, UITheme.MUTED),
		UITheme.label(Game.L("챕터 2 · 달빛상점에서 주문을 한 번 눌렀는데 두 건이 접수됐어요. 이번 고객 문의에는 내 이름이 담당자로 올라갑니다.",
			"Chapter 2 · One click at Moonlight produced two orders. Your name goes on the customer ticket this time."), 13, UITheme.TEXT2),
	]:
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(lab)
	if left and not interviewing:
		v.add_child(UITheme.label(Game.L("기존 이직 선택을 유지합니다. 다음 장은 이직 전 NEXORA 업무 기록으로 이어집니다.", "Your saved career choice is preserved. The next chapter revisits your NEXORA work before that move."), 12, UITheme.MUTED))
	if Story.can_continue_chapter():
		var next := UITheme.button(Game.L("챕터 2 시작하기  →", "Start Chapter 2  →"), "primary")
		next.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		next.custom_minimum_size = Vector2(260, 42)
		next.pressed.connect(_continue_chapter)
		v.add_child(next)
	var btn := UITheme.button(Game.L("현재 데스크톱 둘러보기", "Review this desktop"))
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size = Vector2(240, 40)
	btn.pressed.connect(func() -> void:
		_overlay.queue_free()
		_overlay = null
		_day_transitioning = false
		_end_day_btn.visible = true)
	v.add_child(btn)


func _show_chapter2_ending() -> void:
	UITheme.clear(_overlay)
	Sfx.play("promote")
	confetti(160)
	(_overlay as ColorRect).color = Color(UITheme.DESK, 0.96)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var v := UITheme.vbox(14)
	center.add_child(v)
	var r: Dictionary = Game.state["flags"].get("c02_rollout", {})
	var reply: Dictionary = Game.state["flags"].get("c02_reply", {})
	for lab in [
		UITheme.label("CHAPTER 2  —  " + Game.L("내 이름이 적힌 업무", "A TASK WITH MY NAME ON IT"), 13, UITheme.ACCENT),
		UITheme.bold(Game.L("오늘 저녁, 달빛상점은 주문 목록을 대조하지 않았습니다", "Tonight, Moonlight didn't cross-check its order list"), 26),
		UITheme.label(Game.L("고객 기록 → 재현 → 순차·동시 요청 계약 → 로그 · 화면 상태 → 제한 적용과 관찰 → 고객 답장", "Customer records → reproduction → sequential & concurrent contracts → logs · screen states → limited rollout → customer reply"), 14, UITheme.TEXT2),
		UITheme.label(Game.L("관찰 담당 %s · 되돌림 %d회 · 답장 시도 %d회   ·   팀 평균 신뢰도 %d점   ·   잔액 %s", "Observation owner %s · Rollbacks %d · Reply drafts %d   ·   Avg. team trust %d   ·   Balance %s") % [String(r.get("owner", "-")), int(r.get("rollbacks", 0)), int(reply.get("attempts", 0)), roundi(Game.avg_trust()), Game.won(Game.money())], 13, UITheme.MUTED),
		UITheme.label(Game.L("커밋 %d · PR %d · CI 통과 %d / 실패 %d · 리뷰 %d", "Commits %d · PRs %d · CI %d green / %d red · Reviews %d") % [Game.stat("commits"), Game.stat("prs"), Game.stat("ci_pass"), Game.stat("ci_fail"), Game.stat("reviews")], 13, UITheme.MUTED),
		UITheme.label(_payday_line(), 13, UITheme.TEXT2),
		UITheme.label(Game.L("다음: 챕터 3 처음부터 끝까지 — 첫 기능을 출시하고, Jamie와 Taeseok이 각자의 이야기를 들고 온다", "Next: Chapter 3 From start to finish — ship a first feature while Jamie and Taeseok bring their own stories"), 13, UITheme.WARN),
	]:
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(lab)
	_add_continue_button(v, Game.L("챕터 3 시작하기  →", "Start Chapter 3  →"))
	var btn := UITheme.button(Game.L("현재 데스크톱 둘러보기", "Review this desktop"))
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size = Vector2(240, 40)
	btn.pressed.connect(func() -> void:
		_overlay.queue_free()
		_overlay = null
		_day_transitioning = false
		_end_day_btn.visible = true)
	v.add_child(btn)


func _add_continue_button(v: VBoxContainer, text: String) -> void:
	if not Story.can_continue_chapter():
		return
	var next := UITheme.button(text, "primary")
	next.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	next.custom_minimum_size = Vector2(260, 42)
	next.pressed.connect(_continue_chapter)
	v.add_child(next)


func _show_chapter3_ending() -> void:
	UITheme.clear(_overlay)
	Sfx.play("promote")
	confetti(160)
	(_overlay as ColorRect).color = Color(UITheme.DESK, 0.96)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var v := UITheme.vbox(12)
	center.add_child(v)
	var review: Dictionary = Game.state["flags"].get("c03_review", {})
	var lines: Array = [
		UITheme.label("CHAPTER 3  —  " + Game.L("처음부터 끝까지", "FROM START TO FINISH"), 13, UITheme.ACCENT),
		UITheme.bold(Game.L("출시 공지에 내 이름이 올라갔다", "My name is on the launch notice"), 26),
		UITheme.label(Game.L("범위 6일 → 판매자 시간대 마감 → 취소·환불 분리 → 작은 베타 → 문구 수정 → 출시 → 담당 정리", "Six-day scope → seller-time deadlines → cancel/refund split → small beta → wording fix → launch → ownership"), 14, UITheme.TEXT2),
		UITheme.label((Game.L("평가: %s로 승진", "Review: promoted to %s") % Game.rank_name()) if review.get("promoted", false) else Game.L("평가: 직급 유지 · 두 달 뒤 재평가와 주간 페어링", "Review: same level · re-review in two months with weekly pairing"), 13, UITheme.TEXT),
	]
	for a in Story.arcs.all():
		lines.append(UITheme.label("%s  ·  %s" % [Game.tx(a.title), a.summary()], 13, UITheme.MUTED))
	lines.append(UITheme.label(Game.L("커밋 %d · PR %d · CI 통과 %d / 실패 %d · 리뷰 %d   ·   팀 평균 신뢰도 %d점   ·   잔액 %s", "Commits %d · PRs %d · CI %d green / %d red · Reviews %d   ·   Avg. team trust %d   ·   Balance %s") % [Game.stat("commits"), Game.stat("prs"), Game.stat("ci_pass"), Game.stat("ci_fail"), Game.stat("reviews"), roundi(Game.avg_trust()), Game.won(Game.money())], 12, UITheme.MUTED))
	lines.append(UITheme.label(Game.L("다음: 챕터 4 오래된 결정 — 환불 코드의 작성자를 만난다", "Next: Chapter 4 An old decision — meet the author of the refund code"), 13, UITheme.WARN))
	for lab in lines:
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(lab)
	_add_continue_button(v, Game.L("챕터 4 시작하기  →", "Start Chapter 4  →"))
	var btn := UITheme.button(Game.L("현재 데스크톱 둘러보기", "Review this desktop"), "primary")
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size = Vector2(240, 40)
	btn.pressed.connect(func() -> void:
		_overlay.queue_free()
		_overlay = null
		_day_transitioning = false
		_end_day_btn.visible = true)
	v.add_child(btn)


func _show_chapter5_ending() -> void:
	UITheme.clear(_overlay)
	Sfx.play("promote")
	confetti(120)
	(_overlay as ColorRect).color = Color(UITheme.DESK, 0.96)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var v := UITheme.vbox(12)
	center.add_child(v)
	var flags: Dictionary = Game.state["flags"]
	var rush: Dictionary = flags.get("c05_rush", {}) if flags.get("c05_rush") is Dictionary else {}
	var employer := String(flags.get("employer", "nexora"))
	var decision := {"accept": Game.L("Brightloop로 이동", "moving to Brightloop"), "stay": Game.L("NEXORA 잔류 · 역할 확대", "staying at NEXORA · broader role"),
		"hold": Game.L("오퍼 보류 · NEXORA 잔류", "offer on hold · staying at NEXORA")}.get(String(flags.get("c05_offer", "")), Game.L("NEXORA 잔류", "staying at NEXORA")) as String
	var lines: Array = [
		UITheme.label("CHAPTER 5  —  " + Game.L("사람들이 몰려오는 날", "THE DAY EVERYONE SHOWS UP"), 13, UITheme.ACCENT),
		UITheme.bold(Game.L("행사가 끝난 평범한 월요일, 알림 없이 점심을 먹었다", "An ordinary Monday after the campaign: lunch with no alerts"), 24),
		UITheme.label(Game.L("분당 시나리오 → 재고 예약 → 가격 캐시 → 결제 웹훅 → 운영표 → 단계별 개방 → 종료 보고서 → 오퍼와 인수인계", "Per-minute scenario → inventory holds → price cache → payment webhooks → on-call rota → staged opening → close report → offer and handoff"), 14, UITheme.TEXT2),
		UITheme.label(Game.L("20시 러시: 판매 %d · 초과 판매 %d · 중복 청구 %d · 조정 목록 %d · 매출 %s", "20:00 rush: sold %d · oversold %d · double charges %d · reconciliation %d · revenue %s")
			% [int(rush.get("sold", 0)), int(rush.get("oversold", 0)), int(rush.get("duplicateCharges", 0)), (rush.get("reconcile", []) as Array).size(), Game.won(int(rush.get("revenue", 0)))], 13, UITheme.TEXT),
		UITheme.label(Game.L("다음 자리: %s", "Next desk: %s") % decision, 13, UITheme.TEXT),
		UITheme.label(Game.L("Hana: \"제일 높은 숫자가 나온 날보다, 아무 알림 없이 점심 먹은 오늘이 더 오래 기억날 것 같아요.\"",
			"Hana: \"I think I'll remember today, lunch with no alerts, longer than the day of the biggest number.\""), 13, UITheme.MUTED),
	]
	for a in Story.arcs.all():
		lines.append(UITheme.label("%s  ·  %s" % [Game.tx(a.title), a.summary()], 13, UITheme.MUTED))
	lines.append(UITheme.label(Game.L("커밋 %d · PR %d · CI 통과 %d / 실패 %d · 리뷰 %d   ·   팀 평균 신뢰도 %d점   ·   잔액 %s", "Commits %d · PRs %d · CI %d green / %d red · Reviews %d   ·   Avg. team trust %d   ·   Balance %s") % [Game.stat("commits"), Game.stat("prs"), Game.stat("ci_pass"), Game.stat("ci_fail"), Game.stat("reviews"), roundi(Game.avg_trust()), Game.won(Game.money())], 12, UITheme.MUTED))
	lines.append(UITheme.label(Game.L("다음: 챕터 6 같은 업계 다른 책상 (%s)", "Next: Chapter 6 Same industry, different desk (%s)") % ("Brightloop" if employer == "brightloop" else "NEXORA"), 13, UITheme.WARN))
	for lab in lines:
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(lab)
	_add_continue_button(v, Game.L("챕터 6 시작하기  →", "Start Chapter 6  →"))
	var btn := UITheme.button(Game.L("현재 데스크톱 둘러보기", "Review this desktop"), "primary")
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size = Vector2(240, 40)
	btn.pressed.connect(func() -> void:
		_overlay.queue_free()
		_overlay = null
		_day_transitioning = false
		_end_day_btn.visible = true)
	v.add_child(btn)


func _show_chapter6_ending() -> void:
	UITheme.clear(_overlay)
	(_overlay as ColorRect).color = Color(UITheme.DESK, 0.96)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var v := UITheme.vbox(12)
	center.add_child(v)
	var flags: Dictionary = Game.state["flags"]
	var moved: bool = flags.get("employer", "nexora") == "brightloop"
	var friday: bool = flags.get("c06_pilot_window") == "friday"
	for line in [
		UITheme.label("CHAPTER 6  —  " + Game.L("같은 업계 다른 책상", "SAME INDUSTRY, DIFFERENT DESK"), 13, UITheme.ACCENT),
		UITheme.bold(Game.L("같은 주문을, 이제 다른 회사에서 본다", "The same order, across two desks"), 24),
		UITheme.label(Game.L("Brightloop · 인수 어댑터", "Brightloop · Receiving adapter") if moved else Game.L("NEXORA · 내보내기 어댑터", "NEXORA · Export adapter"), 14, UITheme.TEXT2),
		UITheme.label(Game.L("판매자별 주문 대조 완료 · 전환 및 원복 누락 0건", "Seller orders reconciled · zero missing at cutover and rollback"), 14, UITheme.OK),
		UITheme.label(Game.L("금요일 파일럿 · AUR-01만 시작", "Friday pilot · AUR-01 only") if friday else Game.L("월요일 파일럿 · 판매자 확인 후 시작", "Monday pilot · seller sign-off first"), 13, UITheme.TEXT2),
		UITheme.label(_payday_line(), 13, UITheme.MUTED),
	]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(line)
	var receipt := UITheme.button(Game.L("이관 기록 열기", "Open transfer record"), "primary")
	receipt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	receipt.custom_minimum_size = Vector2(240, 40)
	receipt.pressed.connect(func() -> void:
		_overlay.queue_free()
		_overlay = null
		_day_transitioning = false
		_end_day_btn.visible = true
		open_resource("browser", "aurora"))
	v.add_child(receipt)
	_add_continue_button(v, Game.L("챕터 7 시작하기  →", "Start Chapter 7  →"))
	if not Story.can_continue_chapter():
		# No later chapter yet: the story so far closes with the (provisional) composed ending.
		var epilogue := UITheme.button(Game.L("지금까지의 결말 보기", "See the ending so far"))
		epilogue.name = "EpilogueButton"
		epilogue.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		epilogue.custom_minimum_size = Vector2(240, 40)
		epilogue.pressed.connect(show_epilogue)
		v.add_child(epilogue)


## Chapter 11's last scene: the service graph that keeps moving after you leave.
func _show_chapter11_ending() -> void:
	UITheme.clear(_overlay)
	(_overlay as ColorRect).color = Color(UITheme.DESK, 0.96)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var v := UITheme.vbox(12)
	center.add_child(v)
	var Cutover := preload("res://scripts/story/missions/c11_cutover.gd")
	var c11: Dictionary = Cutover.state()
	var outcome := Cutover.outcome()
	v.add_child(UITheme.label("CHAPTER 11  —  " + Game.tx(Story.Chapters.DATA[11].title), 14, UITheme.ACCENT))
	v.add_child(UITheme.bold(Game.L("퇴근 후에도 움직이는 서비스 그래프", "The service graph, still moving after you leave"), 24))
	# Two lines: orders on the old system and on ATLAS. The outcome decides how the load is split.
	var share: float = {"complete": 1.0, "phased": 0.18, "restored": 0.0}.get(outcome, 0.0)
	var graph := Control.new()
	graph.name = "ServiceGraph"
	graph.custom_minimum_size = Vector2(560, 150)
	graph.set_meta("t", 0.0)
	graph.draw.connect(func() -> void:
		var w := graph.size.x
		var h := graph.size.y
		graph.draw_rect(Rect2(Vector2.ZERO, graph.size), Color(UITheme.TEXT, 0.05))
		var phase: float = graph.get_meta("t")
		for line in [[1.0 - share, UITheme.MUTED], [share, UITheme.OK]]:
			if float(line[0]) <= 0.0:
				continue
			var pts := PackedVector2Array()
			for i in 57:
				var x := float(i) / 56.0
				var load := 0.55 + 0.25 * sin(x * 7.0 + phase) + 0.08 * sin(x * 23.0 + phase * 1.7)
				pts.append(Vector2(x * w, h - 8.0 - load * float(line[0]) * (h - 20.0)))
			graph.draw_polyline(pts, line[1], 2.0, true))
	var tick := Timer.new()
	tick.wait_time = 0.05
	tick.autostart = true
	tick.timeout.connect(func() -> void:
		graph.set_meta("t", float(graph.get_meta("t")) + 0.05)
		graph.queue_redraw())
	graph.add_child(tick)
	v.add_child(graph)
	var legend := {"complete": Game.L("ATLAS가 모든 판매자의 주문을 받는다", "ATLAS takes every seller's orders"),
		"phased": Game.L("M17은 ATLAS, 나머지는 기존 시스템 · 다음 창을 기다린다", "M17 on ATLAS, the rest on the old system · waiting for the next window"),
		"restored": Game.L("기존 시스템이 그대로 돈다 · 잃은 주문 없이 다음 창으로", "The old system keeps running · on to the next window with no orders lost")}
	v.add_child(UITheme.label(legend.get(outcome, ""), 15, UITheme.TEXT2))
	var items: Array = [
		Game.L("· 전환 결과: ", "· Cutover: ") + Game.tx(Story.evidence.label("atlas_outcome")),
		Game.L("· 첫 판매자 원장 대조: ", "· First seller's ledger: ") + (Game.L("자동", "automatic") if c11.get("first", {}).get("auto", false) else Game.L("표본 %d건을 손으로", "%d samples by hand") % int(c11.get("first", {}).get("samples", 0))),
		Game.L("· 인계: ", "· Handover: ") + Game.tx(Story.evidence.label("handoff_quality")),
		Game.L("· 판매자 공지: 쓰기 지연 40분과 영향 주문 목록 공개", "· Seller notice: 40 minutes of delayed writes and the affected orders, published"),
	]
	if c11.get("breach", false):
		items.append(Game.L("· 중단 기준을 넘은 숫자 앞에서 멈췄다", "· Stopped when a number crossed the stop criteria"))
	var list := UITheme.vbox(6)
	list.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(list)
	for text in items:
		list.add_child(UITheme.label(text, 14, UITheme.TEXT))
	var back := UITheme.button(Game.L("파일과 기록 돌아보기", "Review files and records"), "primary" if not Story.can_continue_chapter() else "default")
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void:
		_overlay.queue_free()
		_overlay = null
		_day_transitioning = false
		_end_day_btn.visible = true)
	v.add_child(back)
	_add_continue_button(v, Game.L("챕터 12 시작하기  →", "Start Chapter 12  →"))
	if not Story.can_continue_chapter():
		var epilogue := UITheme.button(Game.L("지금까지의 결말 보기", "See the ending so far"))
		epilogue.name = "EpilogueButton"
		epilogue.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		epilogue.pressed.connect(show_epilogue)
		v.add_child(epilogue)


func _show_chapter10_ending() -> void:
	UITheme.clear(_overlay)
	(_overlay as ColorRect).color = Color(UITheme.DESK, 0.96)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var v := UITheme.vbox(12)
	center.add_child(v)
	var contract: Dictionary = Game.state.flags.c10_mosaic
	var mosaic := preload("res://scripts/story/missions/c10_mosaic.gd")
	v.add_child(UITheme.label("CHAPTER 10  —  " + Game.tx(Story.Chapters.DATA[10].title), 14, UITheme.ACCENT))
	v.add_child(UITheme.bold(Game.L("모자이크 마켓 · 공동 운영 문서", "Mosaic Market · shared runbook"), 24))
	v.add_child(UITheme.label(Game.L("서명", "Signed") + "    NEXORA / Mina    ·    Brightloop / Raon", 16, UITheme.OK))
	for key in contract.risks:
		var risk: Dictionary = contract.risks[key]
		var label := Game.L(mosaic.RISKS[key][0], mosaic.RISKS[key][1])
		var status := Game.L("확인 필요", "Needs verification") if risk.needs_check else Game.L("자동 대조", "Automatic")
		v.add_child(UITheme.label("%s · %s · %s · %s" % [label, Game.npc_name(risk.owner), Game.L(risk.criterion, risk.criterion_en), status], 14))
	v.add_child(UITheme.label(Game.L("다음 전환 · 판매자 진행 표시와 추가 검토 %d건", "Next cutover · seller progress and %d additional reviews") % contract.extra_checks.size(), 14, UITheme.TEXT2))
	var back := UITheme.button(Game.L("파일과 기록 돌아보기", "Review files and records"), "primary")
	back.pressed.connect(func() -> void:
		_overlay.queue_free()
		_overlay = null
		_day_transitioning = false
		_end_day_btn.visible = true)
	v.add_child(back)
	_add_continue_button(v, Game.L("챕터 11 시작하기  →", "Start Chapter 11  →"))
	if not Story.can_continue_chapter():
		var epilogue := UITheme.button(Game.L("지금까지의 결말 보기", "See the ending so far"))
		epilogue.name = "EpilogueButton"
		epilogue.pressed.connect(show_epilogue)
		v.add_child(epilogue)


## Chapter 9's last scene: an empty desk, and a personal chat that keeps answering.
func _show_chapter9_ending() -> void:
	UITheme.clear(_overlay)
	(_overlay as ColorRect).color = Color(UITheme.DESK, 0.96)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var v := UITheme.vbox(12)
	center.add_child(v)
	var Org := preload("res://scripts/story/org_chart.gd")
	var NameTags := preload("res://scripts/story/missions/c09_08_name_tags.gd")
	var leaver := preload("res://scripts/story/missions/c09_05_last_day.gd").leaving()
	var flags: Dictionary = Game.state["flags"]
	for line in [
		UITheme.label("CHAPTER 9  —  " + Game.L("이름이 바뀐 팀", "THE TEAM WITH A NEW NAME"), 13, UITheme.ACCENT),
		UITheme.bold(Game.L("%s의 책상은 비어 있다", "%s's desk is empty") % Game.npc_name(leaver), 24),
		UITheme.label("💬 %s · %s" % [Game.npc_name(leaver), Game.tx(NameTags.leaver_message())], 15, UITheme.TEXT2),
	]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(line)
	var list := UITheme.vbox(6)
	list.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(list)
	var cut: Array = Org.plan_cards().filter(func(c: Dictionary) -> bool: return String(flags.get("c09_org", {}).get("plan", {}).get(c["id"], {}).get("level", "keep")) != "keep")
	var items: Array = [
		Game.L("· 담당이 비어 있던 일 %d개에 이름이 생겼다", "· %d pieces of work nobody owned now have names") % int((flags.get("c09_org", {}).get("gaps", []) as Array).size()),
		Game.L("· 다 할 수 없다는 표: 줄이거나 멈춘 일 %d개", "· The table that says we can't do it all: %d pieces shrunk or stopped") % cut.size(),
		Game.L("· 입고 알림 문자: 모자이크에만, 30일 뒤 종료", "· Restock texts: Mosaic only, ending after 30 days"),
		Game.L("· 인계: ", "· Handoffs: ") + Game.tx(Story.Evidence.KEYS["handoff_quality"]["labels"].get(Story.evidence.grade("handoff_quality"), {"ko": "-", "en": "-"})),
		Game.L("· 일의 분담: ", "· Shared ownership: ") + Game.tx(Story.Evidence.KEYS["shared_ownership"]["labels"].get(Story.evidence.grade("shared_ownership"), {"ko": "-", "en": "-"})),
	]
	if flags.get("c08_report", {}).get("corrected", false):
		items.append(Game.L("· 지난 보고서의 변환기 숫자를 실측으로 바로잡았다", "· The converters' number from the last report was corrected with measured time"))
	var move: Dictionary = flags.get("c09_move", {})
	if move.get("decision", "") == "move":
		items.append(Game.L("· 다음 달부터 %s · 공동 계약의 반대편", "· From next month: %s · the other side of the joint contract") % Game.employer_name())
	else:
		items.append(Game.L("· %s에 남아 다음 분기도 표 안에서", "· Staying at %s, next quarter inside the table too") % Game.employer_name())
	for text in items:
		list.add_child(UITheme.label(text, 14, UITheme.TEXT))
	var quiet := UITheme.label(Game.L("조직도에서 사라진 사람이 이야기에서 사라지지는 않는다", "Someone gone from the org chart isn't gone from the story"), 13, UITheme.MUTED)
	quiet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(quiet)
	var back := UITheme.button(Game.L("파일과 기록 돌아보기", "Review files and records"), "primary" if not Story.can_continue_chapter() else "default")
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size = Vector2(240, 40)
	back.pressed.connect(func() -> void:
		_overlay.queue_free()
		_overlay = null
		_day_transitioning = false
		_end_day_btn.visible = true)
	v.add_child(back)
	_add_continue_button(v, Game.L("챕터 10 시작하기  →", "Start Chapter 10  →"))
	if not Story.can_continue_chapter():
		var epilogue := UITheme.button(Game.L("지금까지의 결말 보기", "See the ending so far"))
		epilogue.name = "EpilogueButton"
		epilogue.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		epilogue.custom_minimum_size = Vector2(240, 40)
		epilogue.pressed.connect(show_epilogue)
		v.add_child(epilogue)


## Chapter 8's last scene: the green badge, and beside it what the badge doesn't explain.
func _show_chapter8_ending() -> void:
	UITheme.clear(_overlay)
	(_overlay as ColorRect).color = Color(UITheme.DESK, 0.96)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var v := UITheme.vbox(12)
	center.add_child(v)
	var Whose := preload("res://scripts/story/missions/c08_07_whose_time.gd")
	var flags: Dictionary = Game.state["flags"]
	var tools: Dictionary = flags.get("c08_tools", {})
	var pilot: Dictionary = flags.get("c08_pilot", {})
	var grade: String = Story.evidence.grade("automation_report")
	for line in [
		UITheme.label("CHAPTER 8  —  " + Game.L("초록색으로 가득한 대시보드", "A DASHBOARD FULL OF GREEN"), 13, UITheme.ACCENT),
		UITheme.bold(Game.L("✓  PR 작성 %d분 · CI 3/3 초록", "✓  PRs written in %d min · CI 3/3 green") % Whose.written_minutes(), 24),
		UITheme.label(Game.L("배지가 설명하지 않는 것", "What the badge doesn't explain"), 15, UITheme.TEXT2),
	]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(line)
	var list := UITheme.vbox(6)
	list.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(list)
	var items: Array = [Game.L("· 사람 검토 %s (22일 차 실측)", "· Human review %s (measured on day 22)") % Game.tx(Whose.duration_text(Whose.review_seconds()))]
	if pilot.get("caught", false):
		items.append(Game.L("· 주문 시각의 시간대 가정은 리뷰에서 사람이 짚었다", "· A human flagged the order-time zone assumption in review"))
	else:
		items.append(Game.L("· 주문 시각의 시간대 가정은 사람이 쓴 계약 테스트가 잡았다", "· A human-written contract test caught the order-time zone assumption"))
	items.append(Game.L("· 다른 판매자의 공지가 보인 이틀: 조사, 한 곳 재개, 고객 공지", "· Two days of another seller's notice: scoping, one shop restored, a customer notice"))
	if tools.get("tests", "") == "limit":
		items.append(Game.L("· AI 테스트는 사람이 쓴 계약 테스트와 함께일 때만 병합", "· AI tests merge only alongside a human-written contract test"))
	if tools.get("tenancy", "") != "":
		items.append(Game.L("· 판매자 데이터: 나경의 검토 · 확실/아마/모름", "· Seller data: Nakyung reviews · sure / maybe / unknown") if tools["tenancy"] == "limit"
			else Game.L("· 판매자 데이터: AI 도구 중단", "· Seller data: AI tools stopped"))
	for text in items:
		list.add_child(UITheme.label(text, 14, UITheme.TEXT))
	var shown := Game.L("이 목록은 경영진 대시보드 배지 옆에 링크로 붙었다", "This list is linked next to the badge on the leadership dashboard") if grade in ["qualified", "measured"] 		else Game.L("이 목록은 아직 당신 메모장에만 있다", "So far this list lives only in your notes")
	var shown_label := UITheme.label(shown, 13, UITheme.OK if grade in ["qualified", "measured"] else UITheme.MUTED)
	shown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(shown_label)
	var evidence_label := UITheme.label(Game.L("자동화 보고 기록: ", "Automation report: ") + Game.tx(preload("res://scripts/story/evidence.gd").KEYS["automation_report"]["labels"].get(grade, {"ko": "-", "en": "-"})), 14, UITheme.TEXT2)
	evidence_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(evidence_label)
	var back := UITheme.button(Game.L("파일과 기록 돌아보기", "Review files and records"), "primary" if not Story.can_continue_chapter() else "default")
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size = Vector2(240, 40)
	back.pressed.connect(func() -> void:
		_overlay.queue_free()
		_overlay = null
		_day_transitioning = false
		_end_day_btn.visible = true)
	v.add_child(back)
	_add_continue_button(v, Game.L("챕터 9 시작하기  →", "Start Chapter 9  →"))
	if not Story.can_continue_chapter():
		var epilogue := UITheme.button(Game.L("지금까지의 결말 보기", "See the ending so far"))
		epilogue.name = "EpilogueButton"
		epilogue.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		epilogue.custom_minimum_size = Vector2(240, 40)
		epilogue.pressed.connect(show_epilogue)
		v.add_child(epilogue)


func _show_chapter7_ending() -> void:
	UITheme.clear(_overlay)
	(_overlay as ColorRect).color = Color(UITheme.DESK, 0.96)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var v := UITheme.vbox(12)
	center.add_child(v)
	var lead: bool = Story.evidence.grade("career_focus") == "lead"
	var mentoring: String = Story.evidence.grade("mentoring_evidence")
	var dropped := String(Game.state["flags"].get("c07_dropped", ""))
	var dropped_name: String = {"feature": Game.L("주문 메모 기능", "order memo feature"), "refactor": Game.L("결제 모듈 정리", "payment module cleanup"),
		"ops": Game.L("야간 알림 줄이기", "fewer night alerts")}.get(dropped, "")
	var lines: Array = [
		UITheme.label("CHAPTER 7  —  " + Game.L("누군가의 첫 PR", "SOMEONE'S FIRST PR"), 13, UITheme.ACCENT),
		UITheme.bold(Game.L("지우는 오늘 문서만 보고 혼자 배포했다", "Today Jiwoo deployed alone, from the docs"), 24),
		UITheme.label(Game.L("다음 분기 · 환불 개선 프로젝트 리드", "Next quarter · Refund project lead") if lead
			else Game.L("다음 분기 · 정산 엔진 기술 담당", "Next quarter · Settlement engine owner"), 14, UITheme.TEXT2),
		UITheme.label(Game.L("멘토링 기록: ", "Mentoring: ") + Game.tx(preload("res://scripts/story/evidence.gd").KEYS["mentoring_evidence"]["labels"].get(mentoring, {"ko": "-", "en": "-"})), 14, UITheme.OK),
	]
	if dropped_name != "":
		lines.append(UITheme.label(Game.L("미룬 카드: %s · 다시 볼 날짜가 적혀 있다", "Card left for later: %s · a revisit date is on it") % dropped_name, 13, UITheme.TEXT2))
	lines.append(UITheme.label(_payday_line(), 13, UITheme.MUTED))
	for line in lines:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(line)
	var back := UITheme.button(Game.L("파일과 기록 돌아보기", "Review files and records"), "primary" if not Story.can_continue_chapter() else "default")
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size = Vector2(240, 40)
	back.pressed.connect(func() -> void:
		_overlay.queue_free()
		_overlay = null
		_day_transitioning = false
		_end_day_btn.visible = true)
	v.add_child(back)
	_add_continue_button(v, Game.L("챕터 8 시작하기  →", "Start Chapter 8  →"))
	if not Story.can_continue_chapter():
		var epilogue := UITheme.button(Game.L("지금까지의 결말 보기", "See the ending so far"))
		epilogue.name = "EpilogueButton"
		epilogue.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		epilogue.custom_minimum_size = Vector2(240, 40)
		epilogue.pressed.connect(show_epilogue)
		v.add_child(epilogue)


## The composed ending (scripts/story/epilogue.gd) on the overlay.
func show_epilogue() -> void:
	if _overlay == null:
		_overlay = ColorRect.new()
		_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(_overlay)
	UITheme.clear(_overlay)
	(_overlay as ColorRect).color = Color(UITheme.DESK, 0.98)
	var view: Control = preload("res://scripts/apps/epilogue_view.gd").new()
	view.name = "EpilogueView"
	_overlay.add_child(view)
	Game.emit_event("epilogue_shown", {"career": view.get("ending").get("career", "")})
	view.closed.connect(func() -> void:
		_overlay.queue_free()
		_overlay = null
		_day_transitioning = false
		_end_day_btn.visible = true)


func _show_chapter4_ending() -> void:
	UITheme.clear(_overlay)
	Sfx.play("promote")
	confetti(140)
	(_overlay as ColorRect).color = Color(UITheme.DESK, 0.96)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var v := UITheme.vbox(12)
	center.add_child(v)
	var flags: Dictionary = Game.state["flags"]
	var scope := {"phased": Game.L("단계별 교체 (환불부터)", "phased (refunds first)"), "status_quo": Game.L("현상 유지 + 재검토", "status quo + review")}.get(String(flags.get("c04_scope", "")), "-") as String
	var lines: Array = [
		UITheme.label("CHAPTER 4  —  " + Game.L("오래된 결정", "AN OLD DECISION"), 13, UITheme.ACCENT),
		UITheme.bold(Game.L("다른 팀이 내 결정 기록에 질문을 달았다", "Another team commented on my decision record"), 26),
		UITheme.label(Game.L("특성 테스트 → 작성자의 배경 → 이중 기록 → 대조 보고서 → 범위 결정 → 시범 → 리뷰 분담 → 결정 기록", "Characterization tests → the author's context → dual write → reconciliation → scope → pilot → review rotation → decision record"), 14, UITheme.TEXT2),
		UITheme.label(Game.L("ATLAS 1단계: %s  ·  남긴 질문 %d개  ·  정직하게 답한 질문 %d / 3", "ATLAS stage 1: %s  ·  open questions %d  ·  honest answers %d / 3") % [scope, (flags.get("c04_open_questions", []) as Array).size(), int(flags.get("c04_honest_answers", 0))], 13, UITheme.TEXT),
	]
	for a in Story.arcs.all():
		lines.append(UITheme.label("%s  ·  %s" % [Game.tx(a.title), a.summary()], 13, UITheme.MUTED))
	lines.append(UITheme.label(Game.L("커밋 %d · PR %d · CI 통과 %d / 실패 %d · 리뷰 %d   ·   팀 평균 신뢰도 %d점   ·   잔액 %s", "Commits %d · PRs %d · CI %d green / %d red · Reviews %d   ·   Avg. team trust %d   ·   Balance %s") % [Game.stat("commits"), Game.stat("prs"), Game.stat("ci_pass"), Game.stat("ci_fail"), Game.stat("reviews"), roundi(Game.avg_trust()), Game.won(Game.money())], 12, UITheme.MUTED))
	lines.append(UITheme.label(Game.L("다음: 챕터 5 사람들이 몰려오는 날 — 성수기 캠페인과 Brightloop의 오퍼", "Next: Chapter 5 The day everyone shows up — the peak campaign and Brightloop's offer"), 13, UITheme.WARN))
	for lab in lines:
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(lab)
	_add_continue_button(v, Game.L("챕터 5 시작하기  →", "Start Chapter 5  →"))
	var btn := UITheme.button(Game.L("현재 데스크톱 둘러보기", "Review this desktop"), "primary")
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size = Vector2(240, 40)
	btn.pressed.connect(func() -> void:
		_overlay.queue_free()
		_overlay = null
		_day_transitioning = false
		_end_day_btn.visible = true)
	v.add_child(btn)


func _payday_line() -> String:
	match Game.state["flags"].get("c02_payday", ""):
		"gear":
			return Game.L("책상 위 새 라이트바가 오늘도 켜져 있다.", "The new light bar on your desk is still on.")
		"desk":
			return Game.L("책상 위 몬스테라가 조금 자랐다.", "The monstera on your desk has grown a little.")
		"save":
			return Game.L("첫 월급은 통장에 그대로 있다.", "Your first paycheck is sitting safely in the bank.")
		"rest":
			return Game.L("이번 주말은 쉬는 날로 비워 뒀다.", "This weekend is blocked off as a day off.")
	return ""


func _show_content_summary() -> void:
	UITheme.clear(_overlay)
	(_overlay as ColorRect).color = Color(UITheme.DESK, 0.96)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var v := UITheme.vbox(16)
	center.add_child(v)
	var info: Dictionary = preload("res://scripts/story/chapters.gd").DATA[Game.chapter()]
	var available := Story.chapter_missions(Game.chapter()).size()
	var planned := int(info["planned"])
	for item in [
		UITheme.label("CHAPTER %d · %d / %d" % [Game.chapter(), available, planned], 14, UITheme.ACCENT),
		UITheme.bold(Game.tx(info["title"]), 28),
		UITheme.label(Game.L("현재 제공되는 %d개 업무를 마쳤습니다. 계획된 %d개 중 나머지는 개발 중입니다.", "You finished the %d available tasks. The rest of the %d planned are in development.") % [available, planned], 13, UITheme.MUTED),
	]:
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(item)
	var back := UITheme.button(Game.L("파일과 기록 돌아보기", "Review files and records"), "primary")
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void:
		_overlay.queue_free()
		_overlay = null
		_day_transitioning = false
		_end_day_btn.visible = true)
	v.add_child(back)
	var epilogue := UITheme.button(Game.L("지금까지의 결말 보기", "See the ending so far"))
	epilogue.name = "EpilogueButton"
	epilogue.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	epilogue.pressed.connect(show_epilogue)
	v.add_child(epilogue)

# --- Effects ------------------------------------------------------------------

func _main_call(method: String, arg = null) -> void:
	var main := get_tree().current_scene
	if main != null and main.has_method(method):
		if arg == null:
			main.call(method)
		else:
			main.call(method, arg)


func _on_fx_event(kind: String, d: Dictionary) -> void:
	match kind:
		"pr_merged":
			var merged := CodeHub.get_pr(int(d["pr"]))
			# A newcomer's first PR (chapter 12) gets the same celebration as the player's on day one.
			if merged.get("author", "") == "me" or merged.get("flags", {}).get("first_pr", false):
				confetti()
		"ci":
			if CodeHub.get_pr(int(d["pr"])).get("author", "") == "me" and not d["ok"]:
				_main_call("shake", 6.0)
		"promoted":
			Sfx.play("promote")
			confetti(200)
		"purchase":
			confetti(40)


func confetti(amount := 120) -> void:
	if Game.reduce_motion:
		return
	var p := CPUParticles2D.new()
	p.position = Vector2(size.x / 2.0, -10)
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.85
	p.lifetime = 2.6
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(size.x / 2.0, 4)
	p.direction = Vector2(0, 1)
	p.spread = 30
	p.gravity = Vector2(0, 260)
	p.initial_velocity_min = 60
	p.initial_velocity_max = 220
	p.angular_velocity_min = -360
	p.angular_velocity_max = 360
	p.scale_amount_min = 4
	p.scale_amount_max = 8
	var g := Gradient.new()
	g.set_color(0, Color("5b8cff"))
	g.add_point(0.25, Color("3ddc84"))
	g.add_point(0.5, Color("f5a524"))
	g.add_point(0.75, Color("ff6b8a"))
	g.set_color(g.get_point_count() - 1, Color("c084fc"))
	p.color_initial_ramp = g
	add_child(p)
	p.emitting = true
	get_tree().create_timer(3.5).timeout.connect(p.queue_free)


# --- Layout -----------------------------------------------------------------

## Flat desk colour with optional architectural wallpaper pattern and quiet employer watermark.
func _build_wallpaper() -> void:
	var wp := ColorRect.new()
	wp.color = UITheme.DESK
	wp.set_anchors_preset(Control.PRESET_FULL_RECT)
	wp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wp)
	_wallpaper_canvas = Control.new()
	_wallpaper_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wallpaper_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wallpaper_canvas.draw.connect(_draw_wallpaper)
	add_child(_wallpaper_canvas)
	var logo := UITheme.bold("NEXORA", 84, UITheme.wash(0.055))
	_wallpaper_logo = logo
	logo.set_anchors_preset(Control.PRESET_FULL_RECT)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(logo)


func _draw_wallpaper() -> void:
	var c := _wallpaper_canvas
	var w := c.size.x
	var h := c.size.y
	match UITheme.wallpaper:
		"paper_grid":
			# Subtle architectural dot matrix + quiet corner marks
			var dot_col := UITheme.wash(0.07 if UITheme.is_light() else 0.08)
			var step := 28.0
			var y := 48.0
			while y < h - 96.0:
				var x := 24.0
				while x < w - 20.0:
					c.draw_rect(Rect2(x, y, 1.8, 1.8), dot_col)
					x += step
				y += step
			var mark_col := UITheme.wash(0.11)
			for pt: Vector2 in [Vector2(28, 52), Vector2(w - 28, 52), Vector2(28, h - 104), Vector2(w - 28, h - 104)]:
				c.draw_line(pt - Vector2(6, 0), pt + Vector2(6, 0), mark_col, 1.0)
				c.draw_line(pt - Vector2(0, 6), pt + Vector2(0, 6), mark_col, 1.0)
		"horizon":
			# Layered warm diorama horizon arcs in soft tone-on-tone bands
			var b1 := UITheme.ACCENT.lerp(UITheme.DESK, 0.88 if UITheme.is_light() else 0.86)
			var b2 := Color("8daa8a").lerp(UITheme.DESK, 0.86 if UITheme.is_light() else 0.88)
			var b3 := UITheme.SUNKEN.lerp(UITheme.DESK, 0.3)
			c.draw_circle(Vector2(w * 0.78, h * 0.28), 110.0, Color(UITheme.ACCENT, 0.07 if UITheme.is_light() else 0.09))
			c.draw_circle(Vector2(w * 0.25, h * 1.18), w * 0.62, b1)
			c.draw_circle(Vector2(w * 0.78, h * 1.24), w * 0.58, b2)
			c.draw_circle(Vector2(w * 0.50, h * 1.38), w * 0.68, b3)
		"blueprint":
			# Fine technical grid with major/minor lines and subtle Coral axis highlight
			var minor := UITheme.wash(0.035)
			var major := UITheme.wash(0.075)
			var step := 24.0
			var xi := 0
			while xi * step < w:
				var x := xi * step
				c.draw_line(Vector2(x, 32), Vector2(x, h), major if xi % 4 == 0 else minor, 1.0)
				xi += 1
			var yi := 0
			while yi * step < h:
				var y := yi * step
				c.draw_line(Vector2(0, y), Vector2(w, y), major if yi % 4 == 0 else minor, 1.0)
				yi += 1
			c.draw_rect(Rect2(24, 52, w - 48, h - 152), Color(UITheme.ACCENT, 0.10), false, 1.0)
		_:
			pass


signal focus_view_requested

var _view_action: Button
var arranging_desk := false


func set_focus_view(closer: bool) -> void:
	_view_action.text = Game.L("책상 보기", "Desk view") if closer else Game.L("가까이 보기", "Look closer")
	_view_action.tooltip_text = _view_action.text + " (F2)"


func _build_topbar() -> void:
	var bar := PanelContainer.new()
	var sb := UITheme.box(Color(UITheme.SURFACE, 0.96), 0)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.border_color = UITheme.LINE
	sb.border_width_bottom = 1
	bar.add_theme_stylebox_override("panel", sb)
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.custom_minimum_size.y = TOPBAR_H
	add_child(bar)
	var row := UITheme.hbox(12)
	bar.add_child(row)
	var logo := Icon.make("dot", UITheme.ACCENT, 12)
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(logo)
	row.add_child(UITheme.bold("WORKSTATION OS", 12, UITheme.TEXT2))
	row.add_child(UITheme.spacer())
	_mission_pill = PanelContainer.new()
	var msb := UITheme.box(UITheme.wash(0.055), 10, UITheme.LINE, 0)
	msb.content_margin_left = 10
	msb.content_margin_right = 12
	msb.content_margin_top = 2
	msb.content_margin_bottom = 2
	_mission_pill.add_theme_stylebox_override("panel", msb)
	_mission_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var mrow := UITheme.hbox(6)
	mrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mission_dot = Icon.make("dot", UITheme.ACCENT, 9)
	_mission_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mrow.add_child(_mission_dot)
	_mission_chip = UITheme.label("", 12, UITheme.TEXT)
	mrow.add_child(_mission_chip)
	_mission_pill.add_child(mrow)
	_mission_pill.visible = false
	_mission_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	_mission_pill.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_mission_pill.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			open_app("tasks"))
	row.add_child(_mission_pill)
	row.add_child(UITheme.spacer())
	_end_day_btn = UITheme.button("Clock out", "ok")
	_end_day_btn.visible = false
	_end_day_btn.custom_minimum_size.y = 24
	_end_day_btn.add_theme_font_size_override("font_size", 12)
	_end_day_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_end_day_btn.pressed.connect(_show_day_summary)
	row.add_child(_end_day_btn)
	# Hidden combined status label kept for any compatibility reads; visual chips sit right beside it
	_status_label = UITheme.label("", 12, UITheme.TEXT2)
	_status_label.visible = false
	row.add_child(_status_label)
	var cond_wrap := UITheme.hbox(5)
	cond_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cond_track := Panel.new()
	cond_track.custom_minimum_size = Vector2(36, 6)
	cond_track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cond_track.add_theme_stylebox_override("panel", UITheme.box(UITheme.wash(0.10), 3))
	_cond_fill = Panel.new()
	_cond_fill.anchor_bottom = 1.0
	_cond_fill.anchor_right = 1.0
	_cond_fill.add_theme_stylebox_override("panel", UITheme.box(UITheme.OK, 3))
	cond_track.add_child(_cond_fill)
	cond_wrap.add_child(cond_track)
	_cond_label = UITheme.label("100%", 11, UITheme.OK, true)
	cond_wrap.add_child(_cond_label)
	row.add_child(cond_wrap)
	_money_label = UITheme.label("", 12, UITheme.TEXT2, true)
	row.add_child(_money_label)
	var wifi := Icon.make("wifi", UITheme.TEXT2, 14)
	wifi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(wifi)
	_clock = UITheme.label(Game.clock_text(), 13, UITheme.TEXT, true)
	row.add_child(_clock)
	# Quick light/dark mode switch
	var mode_btn := Button.new()
	mode_btn.custom_minimum_size = Vector2(26, 22)
	mode_btn.focus_mode = Control.FOCUS_NONE
	mode_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mode_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mode_btn.tooltip_text = Game.L("다크 모드로 전환", "Switch to Dark mode") if UITheme.is_light() else Game.L("라이트 모드로 전환", "Switch to Light mode")
	mode_btn.add_theme_stylebox_override("normal", UITheme.box(Color.TRANSPARENT, 6))
	mode_btn.add_theme_stylebox_override("hover", UITheme.box(UITheme.wash(0.08), 6))
	var mc := CenterContainer.new()
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.add_child(Icon.make("moon" if UITheme.is_light() else "sun", UITheme.INK2, 13))
	mode_btn.add_child(mc)
	mode_btn.pressed.connect(func() -> void:
		UITheme.save_mode("dark" if UITheme.is_light() else "light")
		Game._save()
		get_tree().reload_current_scene())
	row.add_child(mode_btn)
	_view_action = UITheme.button("")
	_view_action.add_theme_font_size_override("font_size", 12)
	_view_action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_view_action.pressed.connect(func() -> void: focus_view_requested.emit())
	row.add_child(_view_action)
	set_focus_view(false)
	_update_status()


func _build_dock() -> void:
	var holder := CenterContainer.new()
	holder.anchor_left = 0.0
	holder.anchor_right = 1.0
	holder.anchor_top = 1.0
	holder.anchor_bottom = 1.0
	holder.offset_top = -DOCK_H
	holder.offset_bottom = -8.0
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	var dock := PanelContainer.new()
	var sb := UITheme.box(Color(UITheme.RAISED, 0.94), 18, UITheme.LINE, 8, 1, 0)
	sb.shadow_size = 18
	sb.shadow_color = Color(0.09, 0.10, 0.14, 0.15 if UITheme.is_light() else 0.48)
	sb.shadow_offset = Vector2(0, 4)
	dock.add_theme_stylebox_override("panel", sb)
	holder.add_child(dock)
	var row := UITheme.hbox(8)
	dock.add_child(row)
	for i in apps.size():
		row.add_child(_dock_item(apps[i]))
		if i == 1 or i == 7:
			var sep := ColorRect.new()
			sep.color = UITheme.LINE
			sep.custom_minimum_size = Vector2(1, 38)
			sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(sep)
	# Floating hover label pill shown smoothly above the hovered dock icon
	_dock_tooltip = PanelContainer.new()
	var tsb := UITheme.box(UITheme.INK, 8, Color(0, 0, 0, 0), 0)
	tsb.content_margin_left = 10
	tsb.content_margin_right = 10
	tsb.content_margin_top = 4
	tsb.content_margin_bottom = 4
	tsb.shadow_size = 8
	tsb.shadow_color = Color(0, 0, 0, 0.22)
	_dock_tooltip.add_theme_stylebox_override("panel", tsb)
	_dock_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock_tooltip_label = UITheme.bold("", 11, UITheme.RAISED)
	_dock_tooltip.add_child(_dock_tooltip_label)
	_dock_tooltip.visible = false
	add_child(_dock_tooltip)


func _dock_item(app: Dictionary) -> Control:
	var col := UITheme.vbox(4)
	var btn := Button.new()
	btn.tooltip_text = app["name"]
	btn.custom_minimum_size = Vector2(50, 50)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# Unified monochrome glyphs across all 13 apps (ART_DIRECTION 5.4).
	btn.add_theme_stylebox_override("normal", UITheme.box(Color.TRANSPARENT, 12))
	btn.add_theme_stylebox_override("hover", UITheme.box(UITheme.wash(0.08), 12))
	btn.add_theme_stylebox_override("pressed", UITheme.box(UITheme.wash(0.14), 12))
	var glyph_name: String = "relay_glyph" if app["icon"] == "relay" else String(app["icon"])
	var icon_size := 24.0
	var ic := Icon.make(glyph_name, UITheme.INK, icon_size)
	ic.position = Vector2.ONE * (50.0 - icon_size) * 0.5
	btn.add_child(ic)
	var badge := PanelContainer.new()
	var bsb := UITheme.box(UITheme.ACCENT, 8, Color(0, 0, 0, 0), 0)
	bsb.content_margin_left = 5
	bsb.content_margin_right = 5
	badge.add_theme_stylebox_override("panel", bsb)
	badge.add_child(UITheme.bold("0", 10, UITheme.ON_ACCENT))
	badge.position = Vector2(34, -4)
	badge.visible = false
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(badge)
	_badges[app["id"]] = badge
	_dock_buttons[app["id"]] = btn
	btn.pressed.connect(open_app.bind(app["id"]))
	var app_name := String(app["name"])
	btn.mouse_entered.connect(func() -> void:
		_bounce(btn, 1.12)
		_show_dock_tip(btn, app_name))
	btn.mouse_exited.connect(func() -> void:
		_bounce(btn, 1.0)
		if is_instance_valid(_dock_tooltip):
			_dock_tooltip.visible = false)
	btn.resized.connect(func() -> void: btn.pivot_offset = Vector2(btn.size.x / 2.0, btn.size.y))
	col.add_child(btn)
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(5, 3)
	dot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dot.add_theme_stylebox_override("panel", UITheme.box(UITheme.ACCENT, 2))
	dot.modulate.a = 0.0
	col.add_child(dot)
	_dots[app["id"]] = dot
	return col


func _show_dock_tip(btn: Control, label_text: String) -> void:
	if not is_instance_valid(_dock_tooltip):
		return
	_dock_tooltip_label.text = label_text
	_dock_tooltip.visible = true
	_dock_tooltip.reset_size()
	var rect := btn.get_global_rect()
	var tip_w := _dock_tooltip.get_combined_minimum_size().x
	_dock_tooltip.position = Vector2(clampf(rect.get_center().x - tip_w * 0.5, 12.0, size.x - tip_w - 12.0), rect.position.y - 34.0)


func _bounce(node: Control, s: float) -> void:
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
		.tween_property(node, "scale", Vector2.ONE * s, 0.16)


func _build_toasts() -> void:
	_toasts = UITheme.vbox(8)
	_toasts.anchor_left = 1.0
	_toasts.anchor_right = 1.0
	_toasts.offset_left = -340.0
	_toasts.offset_right = -12.0
	_toasts.offset_top = TOPBAR_H + 10.0
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toasts)
	_pills = UITheme.vbox(6)
	_pills.anchor_left = 0.5
	_pills.anchor_right = 0.5
	_pills.offset_left = -200
	_pills.offset_right = 200
	_pills.offset_top = TOPBAR_H + 10.0
	_pills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pills)


func _build_boot_screen() -> void:
	_boot = ColorRect.new()
	_boot.color = Color("050608")
	_boot.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boot.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_boot)
	_boot_log = UITheme.label("", 14, Color("9aa4b5"), true)
	_boot_log.position = Vector2(36, 30)
	_boot.add_child(_boot_log)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := UITheme.vbox(10)
	var ic := Icon.make("dot", UITheme.ACCENT, 28)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var title := UITheme.bold("WORKSTATION OS", 30, UITheme.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub := UITheme.label("NEXORA Inc.", 13, UITheme.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	center.add_child(v)
	center.modulate.a = 0.0
	_boot_logo = center
	_boot.add_child(center)
