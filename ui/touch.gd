extends CanvasLayer
# On-screen controls: floating joystick on the left, look area on the right, action buttons.
# Positions are stored per button as an offset from its nearest corner, in screen heights,
# so a saved layout survives any aspect ratio.
const T = preload("res://ui/theme.gd")
const Settings = preload("res://core/settings.gd")
const Loc = preload("res://core/loc.gd")

# id -> [label, corner, x, y, radius]  corner: 0 bottom-left, 1 bottom-right, 2 top-right, 3 top-left
const BUTTONS := {
	"jump": ["TULLAN", 1, 0.13, 0.17, 0.068],
	"slide": ["SÜRÜŞ", 1, 0.31, 0.10, 0.052],
	"grab": ["GÖTÜR", 1, 0.14, 0.37, 0.052],
	"interact": ["İŞLƏT", 1, 0.32, 0.27, 0.056],
	"fire": ["ATƏŞ", 1, 0.49, 0.14, 0.052],
	"ragdoll": ["YIXIL", 1, 0.09, 0.53, 0.040],
	"dance": ["RƏQS", 1, 0.21, 0.55, 0.040],
	"car": ["MAŞIN", 1, 0.33, 0.47, 0.040],
	"next_weapon": ["SİLAH", 1, 0.47, 0.31, 0.040],
	"camera": ["KAMERA", 2, 0.09, 0.40, 0.036],
	"menu": ["≡", 3, 0.47, 0.07, 0.036],
}
const STICK_HOME := Vector2(0.24, 0.24)   # from the bottom-left corner
const STICK_RADIUS := 0.12

var main
var pad := Control.new()
var editing := false
var selected := ""
var _stick_id := -1
var _stick_at := Vector2.ZERO
var _knob := Vector2.ZERO
var _look_id := -1
var _held := {}          # finger -> button id
var _bar: HBoxContainer
var _hint: Label
var _done: Button

func _ready() -> void:
	layer = 6
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(_draw_pad)
	add_child(pad)
	_bar = HBoxContainer.new()
	_bar.theme = T.get_theme()
	_bar.add_theme_constant_override("separation", 8)
	_bar.visible = false
	add_child(_bar)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.offset_top = 10
	_hint = T.label("", 16, T.TEXT, 800)
	_bar.add_child(_hint)
	_bar.add_child(T.button("−", _resize.bind(-0.1)))
	_bar.add_child(T.button("+", _resize.bind(0.1)))
	_done = T.button("", edit.bind(false), true)
	_bar.add_child(_done)

func enabled() -> bool:
	return main.touch_controls()

func edit(on: bool) -> void:
	editing = on
	_bar.visible = on
	_hint.text = Loc.t("Düyməni sürüşdürün")
	_done.text = Loc.t("Hazırdır")
	selected = ""
	_release_all()
	main.set_menu(on)
	if not on: Settings.save()

func _release_all() -> void:
	_stick_id = -1
	_look_id = -1
	_held.clear()
	_knob = Vector2.ZERO
	main.stick = Vector2.ZERO

# where a button sits right now, and how big it is
func place(id: String) -> Array:
	var size := pad.size
	var d: Array = BUTTONS[id]
	var saved = Settings.get_value("touch_layout").get(id)
	var offset := Vector2(d[2], d[3])
	var scale := 1.0
	if saved is Array and saved.size() == 3:
		offset = Vector2(saved[0], saved[1])
		scale = saved[2]
	var corner: int = d[1]
	var at := offset * size.y
	if corner == 1 or corner == 2: at.x = size.x - at.x
	if corner == 0 or corner == 1: at.y = size.y - at.y
	return [at, d[4] * size.y * scale * Settings.get_value("button_scale")]

func _store(id: String, at: Vector2, scale: float) -> void:
	var size := pad.size
	var corner: int = BUTTONS[id][1]
	var offset := at
	if corner == 1 or corner == 2: offset.x = size.x - at.x
	if corner == 0 or corner == 1: offset.y = size.y - at.y
	offset /= size.y
	var layout: Dictionary = Settings.get_value("touch_layout").duplicate()
	layout[id] = [offset.x, offset.y, scale]
	Settings.set_value("touch_layout", layout)

func _scale_of(id: String) -> float:
	var saved = Settings.get_value("touch_layout").get(id)
	return saved[2] if saved is Array and saved.size() == 3 else 1.0

func _resize(step: float) -> void:
	if selected != "":
		_store(selected, place(selected)[0], clampf(_scale_of(selected) + step, 0.6, 1.8))
		pad.queue_redraw()

func _shown(id: String) -> bool:
	if editing: return true
	if id == "interact": return not main.target.is_empty()
	if id in ["fire", "next_weapon"]: return main.weapons.current >= 0 or id == "next_weapon"
	return true

func _hit(at: Vector2) -> String:
	for id in BUTTONS:
		var p := place(id)
		if _shown(id) and at.distance_to(p[0]) <= p[1] * 1.15: return id
	return ""

func _input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventScreenTouch:
		if e.pressed: _down(e.index, e.position)
		else: _up(e.index)
	elif e is InputEventScreenDrag:
		_drag(e.index, e.position, e.relative)

func _local(at: Vector2) -> Vector2:
	return pad.get_global_transform_with_canvas().affine_inverse() * at

func _down(finger: int, screen: Vector2) -> void:
	var at := _local(screen)
	var id := _hit(at)
	if editing:
		if id != "":
			selected = id
			_held[finger] = id
			get_viewport().set_input_as_handled()
		return
	if id != "":
		_held[finger] = id
		if id == "menu": main.menu.toggle()
		else: main.perform({"interact": "interact"}.get(id, id))
	elif at.x < pad.size.x * 0.42 and at.y > pad.size.y * 0.3 and _stick_id < 0:
		_stick_id = finger
		_stick_at = at
		_knob = Vector2.ZERO
	elif _look_id < 0:
		_look_id = finger
	pad.queue_redraw()

func _drag(finger: int, screen: Vector2, relative: Vector2) -> void:
	if editing:
		if _held.has(finger):
			var id: String = _held[finger]
			_store(id, _local(screen).clamp(Vector2.ZERO, pad.size), _scale_of(id))
			pad.queue_redraw()
		return
	if finger == _stick_id:
		var reach: float = STICK_RADIUS * pad.size.y * Settings.get_value("button_scale")
		_knob = ((_local(screen) - _stick_at) / reach).limit_length()
		main.stick = _knob if _knob.length() > 0.12 else Vector2.ZERO
		pad.queue_redraw()
	elif finger == _look_id:
		main.look(relative * 0.006 * Settings.get_value("touch_sensitivity"))

func _up(finger: int) -> void:
	_held.erase(finger)
	if finger == _stick_id:
		_stick_id = -1
		_knob = Vector2.ZERO
		main.stick = Vector2.ZERO
	if finger == _look_id: _look_id = -1
	pad.queue_redraw()

func _process(_dt: float) -> void:
	var show: bool = enabled() and (editing or not main.menu_open)
	if visible != show:
		visible = show
		if not show: _release_all()
	if visible: pad.queue_redraw()

func _draw_pad() -> void:
	var alpha: float = Settings.get_value("button_opacity")
	var size := pad.size
	var reach: float = STICK_RADIUS * size.y * Settings.get_value("button_scale")
	var home := _stick_at if _stick_id >= 0 else Vector2(STICK_HOME.x * size.y, size.y - STICK_HOME.y * size.y)
	pad.draw_circle(home, reach, Color(T.INK, 0.28 * alpha))
	pad.draw_arc(home, reach, 0.0, TAU, 48, Color(1, 1, 1, 0.45 * alpha), 2.0, true)
	pad.draw_circle(home + _knob * reach, reach * 0.42, Color(T.TEXT, 0.7 * alpha))
	var font := T.font(800)
	for id in BUTTONS:
		if not _shown(id): continue
		var p := place(id)
		var down: bool = id in _held.values()
		var r: float = p[1]
		pad.draw_circle(p[0], r, Color(T.PURPLE if down else T.INK, (0.75 if down else 0.42) * alpha))
		pad.draw_arc(p[0], r, 0.0, TAU, 40, Color(T.ACCENT if (editing and id == selected) else Color.WHITE, 0.8 * alpha), 2.0, true)
		var text: String = Loc.t(BUTTONS[id][0])
		var px := int(r * (0.9 if text.length() < 2 else 0.36))
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		pad.draw_string(font, p[0] + Vector2(-w / 2.0, px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, 1, 1, alpha))
