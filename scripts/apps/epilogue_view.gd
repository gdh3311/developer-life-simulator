extends ScrollContainer
## The ending screen (roadmap 3.6) built from Epilogue.compose(): career scene, service afterword,
## colleagues, life, the desk, and the record. Shown full-screen on the OS overlay.

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Epilogue := preload("res://scripts/story/epilogue.gd")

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
