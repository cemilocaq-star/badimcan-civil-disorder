extends RefCounted
# One design system for every screen: eggplant night, calyx green accent, rounded Nunito.
const INK := Color("150c22")
const PANEL := Color(0.086, 0.05, 0.13, 0.88)
const RAISED := Color("2a1a40")
const HOVER := Color("3a2458")
const ACCENT := Color("b7ec3a")    # calyx green
const PURPLE := Color("9d4edd")
const TEXT := Color("f4eefc")
const MUTED := Color("a99cbd")
const DANGER := Color("ff6b6b")

static var _theme: Theme
static var _fonts := {}

static func font(weight: int) -> Font:
	if not _fonts.has(weight):
		var f := FontVariation.new()
		f.base_font = load("res://fonts/Nunito.ttf")
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[weight] = f
	return _fonts[weight]

static func box(color: Color, radius := 12, pad := 12.0, border := Color.TRANSPARENT, width := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	s.border_color = border
	s.set_border_width_all(width)
	return s

static func get_theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new()
	t.default_font = font(600)
	t.default_font_size = 18
	t.set_color("font_color", "Label", TEXT)
	for kind in ["Button", "OptionButton", "CheckButton"]:
		t.set_stylebox("normal", kind, box(RAISED, 10, 14))
		t.set_stylebox("hover", kind, box(HOVER, 10, 14))
		t.set_stylebox("pressed", kind, box(PURPLE, 10, 14))
		t.set_stylebox("disabled", kind, box(Color(RAISED, 0.4), 10, 14))
		t.set_stylebox("focus", kind, box(Color.TRANSPARENT, 10, 14, ACCENT, 2))
		t.set_color("font_color", kind, TEXT)
		t.set_color("font_hover_color", kind, Color.WHITE)
		t.set_color("font_pressed_color", kind, Color.WHITE)
		t.set_color("font_focus_color", kind, Color.WHITE)
		t.set_color("font_disabled_color", kind, Color(MUTED, 0.5))
	t.set_stylebox("normal", "LineEdit", box(INK, 10, 12, Color(PURPLE, 0.5), 1))
	t.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, 10, 12, ACCENT, 2))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(MUTED, 0.6))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 16, 18))
	t.set_stylebox("panel", "PopupMenu", box(INK, 10, 8, Color(PURPLE, 0.6), 1))
	t.set_stylebox("hover", "PopupMenu", box(HOVER, 6, 6))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_constant("v_separation", "PopupMenu", 8)
	var slider := box(INK, 4, 0)
	slider.content_margin_top = 3
	slider.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", slider)
	var fill := box(PURPLE, 4, 0)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_stylebox("scroll", "VScrollBar", box(Color(INK, 0.6), 4, 3))
	t.set_stylebox("grabber", "VScrollBar", box(PURPLE, 4, 3))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(ACCENT, 4, 3))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(ACCENT, 4, 3))
	for kind in ["TooltipPanel"]:
		t.set_stylebox("panel", kind, box(INK, 8, 10, PURPLE, 1))
	t.set_color("font_color", "TooltipLabel", TEXT)
	_theme = t
	return t

static func label(text: String, size := 18, color := TEXT, weight := 600) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_override("font", font(weight))
	return l

static func button(text: String, action: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 44
	b.pressed.connect(action)
	if primary:
		b.add_theme_stylebox_override("normal", box(ACCENT, 10, 14))
		b.add_theme_stylebox_override("hover", box(ACCENT.lightened(0.2), 10, 14))
		for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			b.add_theme_color_override(c, INK)
		b.add_theme_font_override("font", font(800))
	return b
