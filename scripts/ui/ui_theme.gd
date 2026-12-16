extends RefCounted
## Shared palette, fonts, theme and small UI building blocks.
## Colours are semantic tokens (docs/ART_DIRECTION.md 5.1) with a light (paper) and a dark set.
## The old names (BG0..BG3, LINE, TEXT, TEXT2, MUTED, ACCENT, OK, WARN, ERR) point at the tokens,
## so existing screens follow the mode. Call set_mode() before building UI; build() reads the tokens.

## Bundled fonts (content/fonts, SIL OFL); system fonts are the fallback for missing glyphs.
const FONT_FILES := {
	"ui": "res://content/fonts/Pretendard-Regular.otf",
	"ui_bold": "res://content/fonts/Pretendard-SemiBold.otf",
	"mono": "res://content/fonts/D2Coding-Regular.ttf",
	"mono_bold": "res://content/fonts/D2Coding-Bold.ttf",
}
const UI_FONTS := ["Pretendard", "Malgun Gothic", "Segoe UI", "Apple SD Gothic Neo", "Noto Sans CJK KR", "Segoe UI Emoji", "Apple Color Emoji", "Noto Color Emoji", "sans-serif"]
const MONO_FONTS := ["D2Coding", "Cascadia Mono", "Consolas", "Menlo", "Segoe UI Emoji", "monospace"]

const MODES := {
	"light": {
		"desk": Color("efe9df"), "surface": Color("fbf8f3"), "raised": Color("ffffff"), "sunken": Color("f1ece3"),
		"line": Color("e2dacd"), "ink": Color("22252c"), "ink2": Color("5b606b"), "ink3": Color("9097a3"),
		"accent": Color("e8563a"), "accent_soft": Color("fce3dc"), "on_accent": Color("ffffff"),
		"ok": Color("2f9461"), "warn": Color("c7811f"), "err": Color("d1433f"),
	},
	"dark": {
		"desk": Color("14161b"), "surface": Color("1d2026"), "raised": Color("262a32"), "sunken": Color("181a1f"),
		"line": Color("343944"), "ink": Color("ece7df"), "ink2": Color("a9aeb8"), "ink3": Color("6e7480"),
		"accent": Color("ff7a5c"), "accent_soft": Color("3a2620"), "on_accent": Color("1d2026"),
		"ok": Color("4cc48a"), "warn": Color("f0ae4a"), "err": Color("ff6e66"),
	},
}

static var mode := "dark"
static var wallpaper := "paper_grid"
static var weather := "auto"
static var DESK: Color
static var SURFACE: Color
static var RAISED: Color
static var SUNKEN: Color
static var INK: Color
static var INK2: Color
static var INK3: Color
static var ACCENT_SOFT: Color
static var ON_ACCENT: Color
# Old names, kept so every screen follows the tokens.
static var BG0: Color
static var BG1: Color
static var BG2: Color
static var BG3: Color
static var LINE: Color
static var TEXT: Color
static var TEXT2: Color
static var MUTED: Color
static var ACCENT: Color
static var OK: Color
static var WARN: Color
static var ERR: Color

static var _cache := {}


## The player's screen choice is kept apart from the save (it is a device setting, like volume).
const MODE_PATH := "user://ui_theme.json"
const WALLPAPERS := ["paper_grid", "horizon", "blueprint", "minimal"]
const WEATHERS := ["auto", "clear", "cloudy", "rain"]


static func _static_init() -> void:
	_load_prefs()
	set_mode(mode)


static func _load_prefs() -> void:
	mode = "light"
	wallpaper = "paper_grid"
	weather = "auto"
	if FileAccess.file_exists(MODE_PATH):
		var data = JSON.parse_string(FileAccess.get_file_as_string(MODE_PATH))
		if typeof(data) == TYPE_DICTIONARY:
			if MODES.has(String(data.get("mode", ""))):
				mode = String(data["mode"])
			if String(data.get("wallpaper", "")) in WALLPAPERS:
				wallpaper = String(data["wallpaper"])
			if String(data.get("weather", "")) in WEATHERS:
				weather = String(data["weather"])


static func _save_prefs() -> void:
	var f := FileAccess.open(MODE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"mode": mode, "wallpaper": wallpaper, "weather": weather}))
		f.close()


## Light (paper) unless the player chose dark in Dashboard settings.
static func saved_mode() -> String:
	_load_prefs()
	return mode


static func save_mode(m: String) -> void:
	set_mode(m)
	_save_prefs()


static func save_wallpaper(wp: String) -> void:
	if wp in WALLPAPERS:
		wallpaper = wp
		_save_prefs()


static func save_weather(w: String) -> void:
	if w in WEATHERS:
		weather = w
		_save_prefs()


static func set_mode(m: String) -> void:
	mode = m if MODES.has(m) else "dark"
	var c: Dictionary = MODES[mode]
	DESK = c["desk"]
	SURFACE = c["surface"]
	RAISED = c["raised"]
	SUNKEN = c["sunken"]
	INK = c["ink"]
	INK2 = c["ink2"]
	INK3 = c["ink3"]
	ACCENT_SOFT = c["accent_soft"]
	ON_ACCENT = c["on_accent"]
	BG0 = DESK
	BG1 = SUNKEN
	BG2 = SURFACE
	BG3 = RAISED
	LINE = c["line"]
	TEXT = INK
	TEXT2 = INK2
	MUTED = INK3
	ACCENT = c["accent"]
	OK = c["ok"]
	WARN = c["warn"]
	ERR = c["err"]


static func is_light() -> bool:
	return mode == "light"


## A hover/pressed step: lighter on dark surfaces, darker on light ones.
static func shift(c: Color, amount: float) -> Color:
	return c.darkened(amount) if is_light() else c.lightened(amount)


## A tinted background from a colour: darker on dark surfaces, a soft wash of it on paper.
static func recede(c: Color, amount: float) -> Color:
	return c.lerp(SURFACE, clampf(amount + 0.2, 0.0, 0.92)) if is_light() else c.darkened(amount)


## A colour made readable as text or an icon on the current surface: pastels darken on paper.
static func tint(c: Color) -> Color:
	if is_light() and c.get_luminance() > 0.45:
		return c.darkened(clampf((c.get_luminance() - 0.4) * 1.4, 0.0, 0.6))
	return c


static var _color_tag: RegEx


## Rich text written for a dark screen, made readable on the current one: every [color=#rrggbb]
## goes through tint(). Apps pass their BBCode through this before showing it.
static func bbcode(text: String) -> String:
	if not is_light():
		return text
	if _color_tag == null:
		_color_tag = RegEx.create_from_string("\\[color=#([0-9a-fA-F]{6})\\]")
	var out := ""
	var last := 0
	for m in _color_tag.search_all(text):
		out += text.substr(last, m.get_start() - last)
		out += "[color=#%s]" % tint(Color(m.get_string(1))).to_html(false)
		last = m.get_end()
	return out + text.substr(last)


## A translucent ink wash (scrollbars, empty bar tracks) that shows on either mode.
static func wash(alpha: float) -> Color:
	return Color(INK, alpha)


static func font(mono := false, bold := false) -> Font:
	var key := "%s-%s" % [mono, bold]
	if not _cache.has(key):
		var fallback := SystemFont.new()
		fallback.font_names = PackedStringArray(MONO_FONTS if mono else UI_FONTS)
		fallback.font_weight = 600 if bold else 400
		fallback.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		fallback.hinting = TextServer.HINTING_LIGHT
		fallback.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		var path: String = FONT_FILES[("mono" if mono else "ui") + ("_bold" if bold else "")]
		var f: Font = fallback
		if ResourceLoader.exists(path):
			var file := load(path) as FontFile
			if file != null:
				file.fallbacks = [fallback]
				file.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
				file.hinting = TextServer.HINTING_LIGHT
				file.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
				f = file
		_cache[key] = f
	return _cache[key]

static func build() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 14
	t.set_color("font_color", "Label", TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_stylebox("panel", "TooltipPanel", box(BG3, 6, LINE, 6))
	t.set_color("font_color", "TooltipLabel", TEXT)
	# Buttons
	t.set_stylebox("normal", "Button", box(BG3, 7, LINE, 7))
	t.set_stylebox("hover", "Button", box(shift(BG3, 0.06), 7, shift(LINE, 0.2), 7))
	t.set_stylebox("pressed", "Button", box(BG2, 7, LINE, 7))
	t.set_stylebox("disabled", "Button", box(BG2, 7, BG3, 7))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", MUTED)
	# Inputs
	t.set_stylebox("normal", "LineEdit", box(BG1, 6, LINE, 8))
	t.set_stylebox("focus", "LineEdit", box(BG1, 6, ACCENT, 8))
	t.set_stylebox("normal", "TextEdit", box(BG1, 6, LINE, 8))
	t.set_stylebox("focus", "TextEdit", box(BG1, 6, ACCENT, 8))
	t.set_stylebox("normal", "OptionButton", box(BG3, 6, LINE, 7))
	t.set_stylebox("hover", "OptionButton", box(shift(BG3, 0.05), 6, LINE, 7))
	t.set_stylebox("panel", "PopupMenu", box(BG2, 6, LINE, 6))
	# Scrollbars
	var grab := box(wash(0.16), 4)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", box(wash(0.26), 4))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(wash(0.32), 4))
	t.set_stylebox("scroll", "VScrollBar", box(Color(0, 0, 0, 0), 4, Color(0, 0, 0, 0), 2))
	t.set_stylebox("grabber", "HScrollBar", grab)
	t.set_stylebox("scroll", "HScrollBar", box(Color(0, 0, 0, 0), 4, Color(0, 0, 0, 0), 2))
	# Tree / ItemList / tabs
	t.set_stylebox("panel", "Tree", box(BG1, 0, Color(0, 0, 0, 0), 6))
	t.set_stylebox("selected", "Tree", box(ACCENT_SOFT, 4))
	t.set_stylebox("selected_focus", "Tree", box(ACCENT_SOFT, 4))
	t.set_stylebox("focus", "Tree", StyleBoxEmpty.new())
	t.set_color("font_color", "Tree", TEXT2)
	t.set_color("font_selected_color", "Tree", INK)
	t.set_stylebox("tab_selected", "TabContainer", box(BG2, 0, Color(0, 0, 0, 0), 8))
	t.set_stylebox("tab_unselected", "TabContainer", box(BG1, 0, Color(0, 0, 0, 0), 8))
	t.set_stylebox("tab_hovered", "TabContainer", box(shift(BG2, 0.03), 0, Color(0, 0, 0, 0), 8))
	t.set_stylebox("panel", "TabContainer", box(BG2, 0))
	t.set_color("font_selected_color", "TabContainer", TEXT)
	t.set_color("font_unselected_color", "TabContainer", MUTED)
	t.set_stylebox("split_bar_background", "HSplitContainer", box(BG0, 0))
	return t


static func box(bg: Color, radius := 8, border := Color(0, 0, 0, 0), pad := 0, border_width := 1, shadow := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(border_width)
	s.set_content_margin_all(pad)
	if shadow > 0:
		s.shadow_size = shadow
		s.shadow_color = Color(0, 0, 0, 0.45)
		s.shadow_offset = Vector2(0, shadow / 4.0)
	s.anti_aliasing = true
	s.corner_detail = 10
	return s


static func label(text: String, size := 14, color := TEXT, mono := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if mono:
		l.add_theme_font_override("font", font(true))
	return l


static func bold(text: String, size := 14, color := TEXT) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", font(false, true))
	return l


static func wrap(text: String, size := 14, color := TEXT) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func chip(text: String, color: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := box(Color(color, 0.16), 10, Color(color, 0.45), 0)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(label(text, 11, color.darkened(0.25) if is_light() else color.lightened(0.25)))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


static func button(text: String, kind := "default") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var col: Color = {"primary": ACCENT, "ok": OK.darkened(0.25), "danger": ERR.darkened(0.2)}.get(kind, Color(0, 0, 0, 0))
	if col.a > 0.0:
		b.add_theme_stylebox_override("normal", box(col, 7, Color(0, 0, 0, 0), 7))
		b.add_theme_stylebox_override("hover", box(shift(col, 0.08), 7, Color(0, 0, 0, 0), 7))
		b.add_theme_stylebox_override("pressed", box(col.darkened(0.2), 7, Color(0, 0, 0, 0), 7))
		b.add_theme_stylebox_override("disabled", box(BG3, 7, Color(0, 0, 0, 0), 7))
		var on := ON_ACCENT if kind == "primary" else Color.WHITE
		b.add_theme_color_override("font_color", on)
		b.add_theme_color_override("font_hover_color", on)
		b.add_theme_font_override("font", font(false, true))
	return b


## A reply option the player can pick (outlined, so it never looks like a sent message).
static func choice_button(text: String) -> Button:
	var b := Button.new()
	b.text = "→  " + text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", box(Color(ACCENT, 0.06), 8, Color(ACCENT, 0.55), 9))
	b.add_theme_stylebox_override("hover", box(Color(ACCENT, 0.18), 8, ACCENT, 9))
	b.add_theme_stylebox_override("pressed", box(Color(ACCENT, 0.28), 8, ACCENT, 9))
	b.add_theme_color_override("font_color", shift(ACCENT, 0.3))
	b.add_theme_color_override("font_hover_color", INK)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return b


## Header shown above a set of reply options.
static func choice_header() -> Label:
	return label(Game.L("답장 고르기", "Choose a reply"), 11, MUTED)


## A horizontal bar for a 0..100 value.
static func bar(value: float, color: Color, width := 120.0, height := 7.0) -> Control:
	var r := int(ceilf(height / 2.0))
	var back := Panel.new()
	back.custom_minimum_size = Vector2(width, height)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.add_theme_stylebox_override("panel", box(wash(0.09), r))
	var fill := Panel.new()
	fill.add_theme_stylebox_override("panel", box(tint(color) if is_light() else color, r))
	fill.anchor_bottom = 1.0
	fill.anchor_right = clampf(value / 100.0, 0.02 if value > 0.0 else 0.0, 1.0)
	back.add_child(fill)
	return back


static func avatar(npc: String, size := 34.0) -> Control:
	var p := PanelContainer.new()
	var c: Color = Game.npc_color(npc) if npc != "me" else ACCENT
	var sb := box(c.darkened(0.35), int(size / 2.0), c.lightened(0.1), 0, 2)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(size, size)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var initial := Game.pname().left(1).to_upper() if npc == "me" else ("AI" if npc == "ai" else Game.npc_name(npc).left(1))
	var l := bold(initial, int(size * 0.42), Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


static func margin(child: Control, m := 12) -> MarginContainer:
	var mc := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		mc.add_theme_constant_override("margin_" + side, m)
	mc.add_child(child)
	return mc


static func vbox(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func panel(bg := BG2, radius := 10, pad := 12, border := LINE) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, radius, border, pad))
	return p


## Three card roles instead of one grey box (docs/ART_DIRECTION.md 5.3).
## "Now": what needs the player — a soft accent wash with a coral bar on the left.
static func card_now(pad := 14) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(ACCENT_SOFT, 0, ACCENT, pad)
	s.set_border_width_all(0)
	s.border_width_left = 4
	s.content_margin_left = pad + 4
	p.add_theme_stylebox_override("panel", s)
	return p


## "Info": a raised card with a soft shadow and no border.
static func card_info(pad := 12, radius := 10) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(RAISED, radius, Color(0, 0, 0, 0), pad)
	s.shadow_size = 3
	s.shadow_offset = Vector2(0, 1)
	s.shadow_color = Color(0.09, 0.10, 0.14, 0.07 if is_light() else 0.3)
	p.add_theme_stylebox_override("panel", s)
	return p


## "Record": flat on the surface with only a bottom rule (logs, history, filed documents).
static func card_record(pad := 12) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(SURFACE, 0, LINE, pad)
	s.set_border_width_all(0)
	s.border_width_bottom = 1
	p.add_theme_stylebox_override("panel", s)
	return p


static func scroll(content: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(content)
	return s


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
