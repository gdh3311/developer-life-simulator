extends Control
## The portrait side monitor that arrives with the first promotion: a glanceable status board
## (clock, today's task, my latest PR's CI, unread messages, service health). Read-only.

const UITheme := preload("res://scripts/ui/ui_theme.gd")

var _root: VBoxContainer
var _dirty := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = UITheme.DESK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_root = UITheme.vbox(8)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := UITheme.margin(_root, 12)
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(m)
	Game.time_changed.connect(func(_d: int, _m: int) -> void: _dirty = true)
	Game.chat_added.connect(func(_msg: Dictionary) -> void: _dirty = true)
	Game.chat_updated.connect(func() -> void: _dirty = true)
	Game.event.connect(func(_k: String, _d: Dictionary) -> void: _dirty = true)
	Game.state_reset.connect(func() -> void: _dirty = true)
	Story.objectives_changed.connect(func() -> void: _dirty = true)
	CodeHub.prs_changed.connect(func() -> void: _dirty = true)
	CodeHub.pr_changed.connect(func(_id: int) -> void: _dirty = true)


func _process(_delta: float) -> void:
	if _dirty and is_visible_in_tree():
		_dirty = false
		_render()


func _card(title: String, parent: Control = null) -> VBoxContainer:
	var p := UITheme.card_info(9, 8)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UITheme.vbox(3)
	p.add_child(v)
	v.add_child(UITheme.bold(title, 10, UITheme.MUTED))
	(parent if parent != null else _root).add_child(p)
	return v


func _latest_pr() -> Dictionary:
	var best := {}
	for pr in CodeHub.prs():
		if pr.get("author", "") == "me" and (best.is_empty() or int(pr["id"]) > int(best["id"])):
			best = pr
	return best


func _render() -> void:
	UITheme.clear(_root)
	# Compact header: crisp clock + date + condition bar
	var header := UITheme.hbox(8)
	var left_h := UITheme.vbox(0)
	var clock := UITheme.bold("%02d:%02d" % [Game.minutes() / 60, Game.minutes() % 60], 28)
	clock.add_theme_font_override("font", UITheme.font(true, true))
	left_h.add_child(clock)
	left_h.add_child(UITheme.label(Game.date_text(), 11, UITheme.TEXT2))
	header.add_child(left_h)
	header.add_child(UITheme.spacer())
	var cond := Game.condition()
	var cond_col := UITheme.OK if cond >= 60 else (UITheme.WARN if cond >= 25 else UITheme.ERR)
	var cond_box := UITheme.vbox(3)
	cond_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cl := UITheme.label("%d%%" % cond, 11, UITheme.tint(cond_col), true)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cond_box.add_child(cl)
	cond_box.add_child(UITheme.bar(cond, cond_col, 56, 5))
	header.add_child(cond_box)
	_root.add_child(header)

	# NOW task card with Coral priority stripe & progress bar
	var m = Story.active
	var task_panel := UITheme.card_now(9) if m != null else UITheme.card_info(9, 8)
	task_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var task := UITheme.vbox(3)
	task_panel.add_child(task)
	task.add_child(UITheme.bold(Game.L("지금 업무", "NOW"), 10, UITheme.ACCENT if m != null else UITheme.MUTED))
	if m == null:
		task.add_child(UITheme.label(Game.L("대기 중 · 업무 없음", "Idle · No task"), 12, UITheme.TEXT2))
	else:
		var head_row := UITheme.hbox(6)
		head_row.add_child(UITheme.label(m.issue, 10, UITheme.ACCENT, true))
		head_row.add_child(UITheme.spacer())
		var done := 0
		for o in m.objectives:
			if m.is_done(o["id"]):
				done += 1
		head_row.add_child(UITheme.label("%d/%d" % [done, m.objectives.size()], 10, UITheme.OK if done == m.objectives.size() else UITheme.TEXT2, true))
		task.add_child(head_row)
		task.add_child(UITheme.wrap(m.title_text(), 12, UITheme.TEXT))
		var pct := 100.0 * done / maxf(m.objectives.size(), 1)
		var bar := UITheme.bar(pct, UITheme.OK if done == m.objectives.size() else UITheme.ACCENT, 200, 5)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		task.add_child(bar)
		var next: Dictionary = m.current_objective()
		if not next.is_empty():
			var txt := Game.tx(next["text"])
			if txt.length() > 38:
				txt = txt.left(37) + "…"
			task.add_child(UITheme.wrap("→ " + txt, 10, UITheme.TEXT2))
	_root.add_child(task_panel)

	# Side-by-side CI + INBOX row (compact so nothing overflows!)
	var mid := UITheme.hbox(8)
	_root.add_child(mid)
	var ci := _card("CI", mid)
	var pr := _latest_pr()
	if pr.is_empty():
		ci.add_child(UITheme.label(Game.L("PR 없음", "No PR"), 12, UITheme.MUTED))
	else:
		var state := String(pr["ci"].get("state", ""))
		var color: Color = UITheme.OK if state == "pass" else (UITheme.ERR if state == "fail" else UITheme.WARN)
		var text: String = {"pass": "● PASS", "fail": "● FAIL", "running": "● RUN"}.get(state, "● —")
		ci.add_child(UITheme.bold(text, 13, color))
		ci.add_child(UITheme.label("#%d" % int(pr["id"]), 10, UITheme.TEXT2, true))

	var inbox := _card(Game.L("알림", "INBOX"), mid)
	var unread := 0
	for ch in Game.state["unread"]:
		unread += int(Game.state["unread"][ch])
	inbox.add_child(UITheme.bold(str(unread), 18, UITheme.ACCENT if unread > 0 else UITheme.TEXT2))

	# Compact daily goals
	var goal_card := _card(Game.L("오늘의 목표", "GOALS"))
	for id in Story.career.goals():
		var status: String = Story.career.goal_status(id)
		var c: Color = UITheme.OK if status == "done" else (UITheme.ERR if status == "failed" else UITheme.TEXT2)
		goal_card.add_child(UITheme.wrap(("✓ " if status == "done" else ("✕ " if status == "failed" else "○ ")) + Game.tx(Story.career.GOALS[id]["text"]), 10, c))

	# Compact horizontal service health pills (guaranteed to fit!)
	var svc := _card(Game.L("서비스 상태", "SERVICES"))
	var pills := HFlowContainer.new()
	pills.add_theme_constant_override("h_separation", 6)
	pills.add_theme_constant_override("v_separation", 4)
	var statuses: Dictionary = Game.state["monitor"]["status"]
	for name in statuses:
		var s := String(statuses[name])
		var c: Color = UITheme.OK if s == "ok" else (UITheme.ERR if s == "down" else UITheme.WARN)
		var short_name := "pay" if String(name) == "payments" else String(name)
		pills.add_child(UITheme.chip("● " + short_name, c))
	svc.add_child(pills)
