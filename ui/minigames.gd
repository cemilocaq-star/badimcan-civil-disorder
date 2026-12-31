extends CanvasLayer
# The arcade and bowling machines: two short games that work with mouse, touch or pad.
# The pay-out is asked from the host, which checks that the player is at a machine.
const T = preload("res://ui/theme.gd")
const Loc = preload("res://core/loc.gd")

const CATCH_SECONDS := 20.0
const THROWS := 3

var main
var kind := ""               # "" when nothing is being played
var score := 0
var _root: Control
var _field: Control
var _info: Label
var _target: Button
var _action: Button
var _left := 0.0
var _move := 0.0
var _throws := 0
var _aim := 0.0

func _ready() -> void:
	layer = 9
	set_process(false)

func start(which: String) -> void:
	if kind != "" or which not in ["catch", "bowl"]: return
	kind = which
	score = 0
	_left = CATCH_SECONDS
	_throws = 0
	_aim = 0.0
	_move = 0.0
	main.set_menu(true)
	_root = Control.new()
	_root.theme = T.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(T.INK, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(centre)
	var panel := PanelContainer.new()
	centre.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	col.add_child(T.label(Loc.t("Dolma tut" if kind == "catch" else "Boulinq"), 30, T.ACCENT, 900))
	_info = T.label("", 17, T.TEXT, 700)
	col.add_child(_info)
	_field = Control.new()
	_field.custom_minimum_size = Vector2(460, 250)
	_field.clip_contents = true
	col.add_child(_field)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	if kind == "catch":
		_target = T.button(Loc.t("Dolma"), _caught, true)
		_target.custom_minimum_size = Vector2(96, 56)
		_field.add_child(_target)
		_jump()
		_action = null
	else:
		_field.custom_minimum_size.y = 90
		_field.draw.connect(_draw_lane)
		_action = T.button(Loc.t("At!"), _throw, true)
		_action.custom_minimum_size = Vector2(160, 52)
		row.add_child(_action)
	row.add_child(T.button(Loc.t("Bağla"), stop))
	_show_info()
	set_process(true)

func stop() -> void:
	if kind == "": return
	kind = ""
	set_process(false)
	_root.queue_free()
	_root = null
	main.set_menu(false)

func _show_info() -> void:
	if kind == "catch":
		_info.text = "%s: %d    %s: %d" % [Loc.t("Xal"), score, Loc.t("Vaxt"), int(ceil(maxf(_left, 0.0)))]
	else:
		_info.text = "%s: %d    %s: %d/%d" % [Loc.t("Kegl"), score, Loc.t("Atış"), _throws, THROWS]

func _jump() -> void:
	_target.position = Vector2(randf() * (460.0 - 96.0), randf() * (250.0 - 56.0))
	_move = 0.85

func _caught() -> void:
	if _left <= 0.0: return
	score += 2
	_jump()
	_show_info()

# the marker sweeps across: the nearer the middle, the more pins fall
func _draw_lane() -> void:
	var w := _field.size.x
	var h := _field.size.y
	_field.draw_rect(Rect2(0, h * 0.35, w, h * 0.3), Color(0.62, 0.44, 0.25))
	_field.draw_rect(Rect2(w * 0.44, h * 0.35, w * 0.12, h * 0.3), Color(T.ACCENT, 0.55))
	var x := (sin(_aim) * 0.5 + 0.5) * (w - 24.0) + 12.0
	_field.draw_circle(Vector2(x, h * 0.5), 12.0, T.PURPLE)

static func pins(marker: float, luck: float) -> int:
	var accuracy := clampf(1.0 - absf(marker - 0.5) * 2.0, 0.0, 1.0)
	return clampi(roundi(pow(accuracy, 1.4) * 10.0 + (luck - 0.5) * 2.0), 0, 10)

func _throw() -> void:
	if _throws >= THROWS: return
	_throws += 1
	var down := pins(sin(_aim) * 0.5 + 0.5, randf())
	score += down
	main.notify("%s: %d" % [Loc.t("Kegl"), down])
	_show_info()
	if _throws >= THROWS: _finish()

func reward() -> int:
	return mini(score if kind == "catch" else roundi(score * 4.0 / 3.0), main.economy.GAME_REWARD_MAX)

func _finish() -> void:
	var pay := reward()
	if pay > 0: main.net.request("Economy", "game", [kind, pay])
	_info.text += "\n" + Loc.t("Oyun bitdi. Mükafat 30 saniyədə bir verilir.")
	if _action: _action.disabled = true
	if _target: _target.disabled = true
	set_process(false)

func _process(dt: float) -> void:
	if kind == "catch":
		_left -= dt
		_move -= dt
		if _move <= 0.0: _jump()
		_show_info()
		if _left <= 0.0: _finish()
	else:
		_aim += dt * (3.0 + _throws)
		_field.queue_redraw()

func _input(e: InputEvent) -> void:
	if kind != "" and (e.is_action_pressed("menu") or e.is_action_pressed("ui_cancel")):
		stop()
		get_viewport().set_input_as_handled()
