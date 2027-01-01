extends RefCounted

## Shared visual language for REWIND: earthy charcoal + amber, condensed display
## type, handwritten notes. Every panel and button in the game comes from here.

const AMBER := Color("d6a041")
const AMBER_BRIGHT := Color("f0be58")
const CREAM := Color("ebe4d2")
const TEXT := Color("d3cec0")
const MUTED := Color("8c949b")
const BG := Color("0d1216")
const PANEL := Color("141b21")
const PANEL_LIGHT := Color("1d262e")
const BORDER := Color("2c3944")
const DANGER := Color("cf5b42")
const GOOD := Color("82b8a1")
const FONT_DIR := "res://assets/fonts/"
const FONT_FILES := {
	"display": "BarlowCondensed-700-normal.woff2",
	"heading": "BarlowCondensed-600-normal.woff2",
	"sub": "BarlowCondensed-500-normal.woff2",
	"body": "Inter-400-normal.woff2",
	"body_m": "Inter-500-normal.woff2",
	"type": "SpecialElite-400-normal.woff2",
	"hand": "Caveat-700-normal.woff2",
	"hand_m": "Caveat-500-normal.woff2",
}
static var _font_cache: Dictionary = {}

static func font(kind: String) -> Font:
	if _font_cache.has(kind):
		return _font_cache[kind]
	var path: String = FONT_DIR + str(FONT_FILES.get(kind, FONT_FILES["body"]))
	var f: Font = null
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is Font:
			f = res
	if f == null:
		f = ThemeDB.fallback_font
	_font_cache[kind] = f
	return f

static func style(bg: Color, border: Color = BORDER, radius: int = 6, margin: int = 14, border_w: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin
	s.content_margin_bottom = margin
	s.anti_aliasing = true
	return s

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = 16
	# Labels
	t.set_color("font_color", "Label", TEXT)
	# Buttons
	var b_normal := style(PANEL_LIGHT, BORDER, 5, 12)
	b_normal.content_margin_top = 9
	b_normal.content_margin_bottom = 9
	var b_hover := style(Color("25323c"), AMBER, 5, 12)
	b_hover.content_margin_top = 9
	b_hover.content_margin_bottom = 9
	var b_pressed := style(AMBER, AMBER_BRIGHT, 5, 12)
	b_pressed.content_margin_top = 9
	b_pressed.content_margin_bottom = 9
	var b_disabled := style(Color("161d23"), Color("222c34"), 5, 12)
	b_disabled.content_margin_top = 9
	b_disabled.content_margin_bottom = 9
	var b_focus := StyleBoxEmpty.new()
	t.set_stylebox("normal", "Button", b_normal)
	t.set_stylebox("hover", "Button", b_hover)
	t.set_stylebox("pressed", "Button", b_pressed)
	t.set_stylebox("disabled", "Button", b_disabled)
	t.set_stylebox("focus", "Button", b_focus)
	t.set_font("font", "Button", font("heading"))
	t.set_font_size("font_size", "Button", 19)
	t.set_color("font_color", "Button", CREAM)
	t.set_color("font_hover_color", "Button", AMBER_BRIGHT)
	t.set_color("font_pressed_color", "Button", Color("1b1408"))
	t.set_color("font_disabled_color", "Button", Color("5c666e"))
	# Panels
	t.set_stylebox("panel", "PanelContainer", style(PANEL, BORDER, 6, 16))
	t.set_stylebox("panel", "Panel", style(PANEL, BORDER, 6, 16))
	# Line edit
	var le := style(Color("0c1115"), BORDER, 4, 10)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", style(Color("0c1115"), AMBER, 4, 10))
	t.set_color("font_color", "LineEdit", CREAM)
	t.set_color("font_placeholder_color", "LineEdit", Color("6b747c"))
	t.set_color("caret_color", "LineEdit", AMBER)
	t.set_font("font", "LineEdit", font("body"))
	t.set_font_size("font_size", "LineEdit", 16)
	# Tabs
	var tab_sel := style(AMBER, AMBER, 4, 10)
	tab_sel.content_margin_top = 8
	tab_sel.content_margin_bottom = 8
	var tab_unsel := style(Color("1a232b"), BORDER, 4, 10)
	tab_unsel.content_margin_top = 8
	tab_unsel.content_margin_bottom = 8
	t.set_stylebox("tab_selected", "TabContainer", tab_sel)
	t.set_stylebox("tab_unselected", "TabContainer", tab_unsel)
	t.set_stylebox("tab_hovered", "TabContainer", style(Color("25323c"), AMBER, 4, 10))
	t.set_stylebox("panel", "TabContainer", style(Color("10171c"), BORDER, 4, 12))
	t.set_font("font", "TabContainer", font("heading"))
	t.set_font_size("font_size", "TabContainer", 18)
	t.set_color("font_selected_color", "TabContainer", Color("1b1408"))
	t.set_color("font_unselected_color", "TabContainer", TEXT)
	t.set_color("font_hovered_color", "TabContainer", AMBER_BRIGHT)
	# Check box
	t.set_font("font", "CheckBox", font("body"))
	t.set_font_size("font_size", "CheckBox", 16)
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_color("font_pressed_color", "CheckBox", CREAM)
	t.set_color("font_hover_color", "CheckBox", AMBER_BRIGHT)
	# Sliders
	t.set_stylebox("slider", "HSlider", style(Color("0c1115"), BORDER, 4, 2))
	t.set_stylebox("grabber_area", "HSlider", style(AMBER, AMBER, 4, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", style(AMBER_BRIGHT, AMBER_BRIGHT, 4, 2))
	# Rich text
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_font("normal_font", "RichTextLabel", font("body"))
	t.set_font_size("normal_font_size", "RichTextLabel", 16)
	# Scroll bars
	t.set_stylebox("scroll", "VScrollBar", style(Color("0c1115"), Color("0c1115"), 3, 2, 0))
	t.set_stylebox("grabber", "VScrollBar", style(Color("394854"), Color("394854"), 3, 2, 0))
	t.set_stylebox("grabber_highlight", "VScrollBar", style(AMBER, AMBER, 3, 2, 0))
	t.set_stylebox("grabber_pressed", "VScrollBar", style(AMBER_BRIGHT, AMBER_BRIGHT, 3, 2, 0))
	return t

static func label(text: String, size: int = 16, color: Color = TEXT, kind: String = "body") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(kind))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func wrapped(text: String, size: int = 16, color: Color = TEXT, kind: String = "body") -> Label:
	var l := label(text, size, color, kind)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func button(text: String, primary: bool = false, min_height: float = 48.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_height)
	b.focus_mode = Control.FOCUS_ALL
	if primary:
		b.add_theme_stylebox_override("normal", style(AMBER, AMBER_BRIGHT, 5, 12))
		b.add_theme_color_override("font_color", Color("1b1408"))
		b.add_theme_stylebox_override("hover", style(AMBER_BRIGHT, AMBER_BRIGHT, 5, 12))
		b.add_theme_color_override("font_hover_color", Color("1b1408"))
	return b

static func pill(text: String, color: Color = AMBER, bg: Color = Color(0.83, 0.63, 0.25, 0.14)) -> PanelContainer:
	var p := PanelContainer.new()
	var s := style(bg, Color(color.r, color.g, color.b, 0.45), 4, 6, 1)
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	s.content_margin_left = 8
	s.content_margin_right = 8
	p.add_theme_stylebox_override("panel", s)
	p.add_child(label(text, 14, color, "heading"))
	return p

static func divider(color: Color = BORDER) -> ColorRect:
	var c := ColorRect.new()
	c.color = color
	c.custom_minimum_size = Vector2(0, 1)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c
