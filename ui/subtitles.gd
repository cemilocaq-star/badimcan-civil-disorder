extends CanvasLayer
# Optional subtitles for nearby speech, in the BADIMCAN language (never translated).
# Settings: on/off, size, background opacity and position.
const T = preload("res://ui/theme.gd")
const Settings = preload("res://core/settings.gd")
const MAX_LINES := 3

var main
var box := VBoxContainer.new()

func _ready() -> void:
	layer = 4
	box.theme = T.get_theme()
	box.alignment = BoxContainer.ALIGNMENT_END
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	add_child(box)

func _place() -> void:
	var where: int = Settings.get_value("subtitle_position")
	box.set_anchors_preset(Control.PRESET_CENTER_TOP if where == 2 else Control.PRESET_CENTER_BOTTOM)
	box.offset_left = -310
	box.offset_right = 310
	box.grow_vertical = Control.GROW_DIRECTION_END if where == 2 else Control.GROW_DIRECTION_BEGIN
	# below the prompt when low; clear of it and of the touch buttons when raised
	box.offset_top = [-24.0, -196.0, 84.0][where]
	box.offset_bottom = box.offset_top

func line(who: String, text: String, seconds: float) -> void:
	if not Settings.get_value("subtitles"): return
	_place()
	while box.get_child_count() >= MAX_LINES:
		var old := box.get_child(0)
		box.remove_child(old)
		old.queue_free()
	var size: int = [15, 19, 24][clampi(Settings.get_value("subtitle_size"), 0, 2)]
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", T.box(Color(T.INK, Settings.get_value("subtitle_opacity")), 8, 12))
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("normal_font", T.font(650))
	label.add_theme_font_override("bold_font", T.font(900))
	label.add_theme_font_size_override("normal_font_size", size)
	label.add_theme_font_size_override("bold_font_size", size)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	var width := T.font(900).get_string_size(who + ":  " + text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	label.custom_minimum_size.x = minf(width + 6.0, 580.0)
	label.text = "[b][color=#%s]%s:[/color][/b]  %s" % [T.ACCENT.to_html(false), who.replace("[", ""), text.replace("[", "")]
	panel.add_child(label)
	box.add_child(panel)
	var tween := panel.create_tween()
	tween.tween_interval(seconds + 1.1)
	tween.tween_property(panel, "modulate:a", 0.0, 0.35)
	tween.tween_callback(panel.queue_free)

func _process(_dt: float) -> void:
	var on: bool = Settings.get_value("subtitles") and not (main.menu.is_open)
	visible = on
	if not Settings.get_value("subtitles"):
		for c in box.get_children(): c.queue_free()
