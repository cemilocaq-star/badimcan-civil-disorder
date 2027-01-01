extends RefCounted
# Keyboard, mouse and gamepad bindings. Every action is remappable; the choice is saved in settings.
const Settings = preload("res://core/settings.gd")
const Loc = preload("res://core/loc.gd")

# action -> [label, default key, default mouse button, default gamepad button]
const ACTIONS := {
	"move_forward": ["İrəli", KEY_W, 0, -1], "move_back": ["Geri", KEY_S, 0, -1],
	"move_left": ["Sola", KEY_A, 0, -1], "move_right": ["Sağa", KEY_D, 0, -1],
	"jump": ["Tullan", KEY_SPACE, 0, JOY_BUTTON_A], "slide": ["Sürüş", KEY_SHIFT, 0, JOY_BUTTON_B],
	"grab": ["Götür / at", KEY_G, 0, JOY_BUTTON_X], "interact": ["İstifadə et", KEY_E, 0, JOY_BUTTON_Y],
	"ragdoll": ["Yıxıl", KEY_R, 0, JOY_BUTTON_DPAD_DOWN], "dance": ["Rəqs", KEY_B, 0, JOY_BUTTON_DPAD_UP],
	"car": ["Maşın", KEY_C, 0, JOY_BUTTON_LEFT_SHOULDER], "camera": ["Kamera", KEY_V, 0, JOY_BUTTON_RIGHT_STICK],
	"fire": ["Atəş", KEY_F, MOUSE_BUTTON_LEFT, JOY_BUTTON_RIGHT_SHOULDER],
	"next_weapon": ["Silah dəyiş", KEY_Q, 0, JOY_BUTTON_DPAD_RIGHT],
	"next_skin": ["Skin dəyiş", KEY_K, 0, -1], "inspect": ["Silaha bax", KEY_I, 0, JOY_BUTTON_DPAD_LEFT],
	"map": ["Xəritə", KEY_M, 0, JOY_BUTTON_BACK], "menu": ["Menyu", KEY_ESCAPE, 0, JOY_BUTTON_START],
}

static func binding(action: String) -> Array:
	var saved: Dictionary = Settings.get_value("bindings")
	var d: Array = ACTIONS[action]
	var v = saved.get(action)
	return v if v is Array and v.size() == 3 else [d[1], d[2], d[3]]

static func apply() -> void:
	for action in ACTIONS:
		if InputMap.has_action(action): InputMap.action_erase_events(action)
		else: InputMap.add_action(action, 0.25)
		var b := binding(action)
		if b[0] > 0:
			var k := InputEventKey.new()
			k.physical_keycode = b[0]
			InputMap.action_add_event(action, k)
		if b[1] > 0:
			var m := InputEventMouseButton.new()
			m.button_index = b[1]
			InputMap.action_add_event(action, m)
		if b[2] >= 0:
			var j := InputEventJoypadButton.new()
			j.button_index = b[2]
			InputMap.action_add_event(action, j)
	# sticks
	var axes := {"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"move_forward": [JOY_AXIS_LEFT_Y, -1.0], "move_back": [JOY_AXIS_LEFT_Y, 1.0]}
	for action in axes:
		var a := InputEventJoypadMotion.new()
		a.axis = axes[action][0]
		a.axis_value = axes[action][1]
		InputMap.action_add_event(action, a)

# slot: 0 key, 1 mouse button, 2 gamepad button. An input is taken from whatever had it before.
static func rebind(action: String, slot: int, code: int) -> void:
	var saved: Dictionary = Settings.get_value("bindings").duplicate(true)
	if code > 0 or (slot == 2 and code >= 0):
		for other in ACTIONS:
			var b := binding(other)
			if other != action and b[slot] == code:
				b[slot] = -1 if slot == 2 else 0
				saved[other] = b
	var mine := binding(action)
	mine[slot] = code
	saved[action] = mine
	Settings.set_value("bindings", saved)
	Settings.save()
	apply()

static func reset() -> void:
	Settings.set_value("bindings", {})
	Settings.save()
	apply()

static func key_name(action: String) -> String:
	var b := binding(action)
	if b[0] > 0:
		var code: int = DisplayServer.keyboard_get_label_from_physical(b[0]) if DisplayServer.get_name() != "headless" else b[0]
		return OS.get_keycode_string(code)
	if b[1] > 0: return "%s %d" % [Loc.t("Siçan"), b[1]]
	return "-"

static func pad_name(button: int) -> String:
	var names := ["A", "B", "X", "Y", "Back", "Guide", "Start", "L3", "R3", "LB", "RB", "D-yuxarı", "D-aşağı", "D-sol", "D-sağ"]
	return Loc.t(names[button]) if button >= 0 and button < names.size() else "-"
