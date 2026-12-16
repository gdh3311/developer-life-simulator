extends ScrollContainer
## The ending screen (roadmap 3.6) built from Epilogue.compose(): career scene, service afterword,
## colleagues, life, the desk, and the record. Shown full-screen on the OS overlay.

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Epilogue := preload("res://scripts/story/epilogue.gd")
const DeskItems := preload("res://scripts/room/desk_items.gd")

signal closed

var ending := {}


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ending = Epilogue.new().compose()
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(center)
	var v := UITheme.vbox(14)
	v.custom_minimum_size.x = 640
	center.add_child(UITheme.margin(v, 28))

	v.add_child(UITheme.label(Game.L("에필로그", "EPILOGUE"), 13, UITheme.ACCENT))
	if ending["provisional"]:
		v.add_child(UITheme.wrap(Game.L("지금까지(챕터 %d)의 기록으로 만든 임시 결말입니다. 뒤 챕터가 나오면 같은 기록에서 이어집니다.",
			"A provisional ending built from your record so far (Chapter %d). Later chapters continue from the same record.") % int(ending["chapter"]), 12, UITheme.MUTED))
	var career: Dictionary = ending["career_text"]
	var now := UITheme.card_now(18)
	now.name = "CareerCard"
	var cv := UITheme.vbox(6)
	cv.add_child(UITheme.bold(Game.tx(career["title"]), 24))
	cv.add_child(UITheme.wrap(Game.tx(career["body"]), 15, UITheme.TEXT))
	now.add_child(cv)
	v.add_child(now)

	v.add_child(_section(Game.L("서비스", "The service"), [Game.tx(ending["service_text"])]))
	var people: Array = []
	for c in ending["colleagues"]:
		people.append(Game.tx(c["text"]))
	v.add_child(_section(Game.L("동료들", "The team"), people))
	v.add_child(_section(Game.L("생활", "Life"), [Game.tx(ending["life"])]))
	v.add_child(_section(Game.L("책상", "The desk"), [Game.tx(ending["desk"])]))
	var record: Array = (ending["record"] as Array).map(func(r: Dictionary) -> String: return Game.tx(r))
	if not record.is_empty():
		v.add_child(_section(Game.L("내 기록", "My record"), record))

	if not ending["provisional"]:
		v.add_child(_last_look())
		v.add_child(_credits())

	var close := UITheme.button(Game.L("데스크톱으로 돌아가기", "Back to the desktop"), "primary")
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.custom_minimum_size = Vector2(240, 40)
	close.pressed.connect(func() -> void: closed.emit())
	v.add_child(close)


func _section(title: String, lines: Array) -> Control:
	var card := UITheme.card_record(14)
	card.name = "Section_" + title
	var v := UITheme.vbox(6)
	v.add_child(UITheme.label(title, 12, UITheme.MUTED))
	for line in lines:
		v.add_child(UITheme.wrap(String(line), 14, UITheme.TEXT))
	card.add_child(v)
	return card


## The last image (chapter 12): the monitor switched off and the props the player actually put on the desk.
func _last_look() -> Control:
	var given := String(Game.state["flags"].get("c12", {}).get("gift", {}).get("item", ""))
	var panel := PanelContainer.new()
	panel.name = "LastLook"
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.06, 0.08)
	bg.set_corner_radius_all(10)
	bg.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", bg)
	var v := UITheme.vbox(10)
	panel.add_child(v)
	var monitor := ColorRect.new()
	monitor.name = "MonitorOff"
	monitor.color = Color(0.02, 0.02, 0.03)
	monitor.custom_minimum_size = Vector2(260, 120)
	monitor.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(monitor)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	var items: Array = []
	for slot in ["keyboard", "mug", "plant"]:
		items.append(DeskItems.equipped(slot))
	for p in DeskItems.placed():
		items.append(DeskItems.item(String(p["id"])))
	for it in items:
		if it.is_empty() or String(it.get("id", "")) == given:
			continue
		var tex := DeskItems.texture(it)
		if tex == null:
			continue
		var pic := TextureRect.new()
		pic.name = "Prop_" + String(it["id"])
		pic.texture = tex
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(72, 72)
		pic.modulate = Color(0.75, 0.75, 0.8)   # lights off, only the lamp's last glow
		row.add_child(pic)
	var caption := UITheme.label(Game.L("꺼진 모니터, 책상 위에 남은 것들.", "The monitor off, and what stays on the desk."), 12, UITheme.MUTED)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(caption)
	return panel


func _credits() -> Control:
	var lines := [
		Game.L("Developer Life Simulator", "Developer Life Simulator"),
		Game.L("인턴의 첫 주부터 다음 사람의 첫날까지, 열두 챕터.", "Twelve chapters, from the intern week to the next person's first day."),
		Game.L("함께한 사람들: ", "With: ") + ", ".join(["Daniel", "Mina", "Alex", "Sophie", "Jiwoo", "Raon", "Hana", "Yuri", "Taeseok", Game.npc_name("seojin"), Game.npc_name("bom")]),
		Game.L("플레이해 주셔서 고맙습니다.", "Thank you for playing."),
	]
	var card := _section(Game.L("크레딧", "Credits"), lines)
	card.name = "Credits"
	return card
