extends Node3D
# Builds the game and runs the local player: input, camera, interactions.
const A = preload("res://assets.gd")
const L = preload("res://world/layout.gd")
const PUPPET = preload("res://puppet.gd")
const EGG = preload("res://models/eggplant.glb")
const Settings = preload("res://core/settings.gd")
const Profile = preload("res://core/profile.gd")
const Controls = preload("res://core/controls.gd")
const Loc = preload("res://core/loc.gd")
const Interiors = preload("res://world/interiors.gd")
const Veg = preload("res://characters/veg.gd")

var player: CharacterBody3D
var net
var world
var city
var playground: Node3D
var rides
var weapons
var economy
var objects
var hud
var menu
var people
var games
var rounds
var sound
var subtitles
var touch
var _blur: MeshInstance3D
var _previous := Projection()
var cam := Camera3D.new()
var yaw := 0.0
var pitch := 0.25
var zoom := 8.0
var driving := false
var first_person := false
var menu_open := false
var stick := Vector2.ZERO        # from the on-screen joystick
var target := {}                 # what "interact" would do now: {text, act}
var _target_wait := 0.0
var _arm := 8.0                  # current camera distance after collision
var _scale := 1.0
var _scale_wait := 2.0

func _ready() -> void:
	randomize()
	Settings.load_file()
	Controls.apply()
	first_person = Settings.get_value("first_person")
	world = _child(preload("res://world/day.gd"))
	city = _child(preload("res://world/city_gen.gd"))
	player = make_player(spawn_point(0), Profile.get_data())
	playground = _child(preload("res://playground.gd"))
	rides = _child(preload("res://city.gd"))
	cam.fov = 70.0
	cam.near = 0.1
	add_child(cam)
	cam.current = true
	net = preload("res://net.gd").new()
	net.name = "Net"
	net.main = self
	add_child(net)
	economy = _child(preload("res://core/economy.gd"))
	weapons = preload("res://weapons/system.gd").new()
	weapons.name = "Weapons"
	weapons.main = self
	add_child(weapons)
	objects = _child(preload("res://world/objects.gd"))
	hud = _child(preload("res://ui/hud.gd"))
	touch = _child(preload("res://ui/touch.gd"))
	subtitles = _child(preload("res://ui/subtitles.gd"))
	people = _child(preload("res://npc/population.gd"))
	menu = _child(preload("res://ui/menu.gd"))
	games = _child(preload("res://ui/minigames.gd"))
	rounds = _child(preload("res://core/rounds.gd"))
	sound = _child(preload("res://core/sound.gd"))
	_make_blur()
	if touch_controls(): get_tree().root.content_scale_factor = 1.15
	apply_settings()
	menu.open("home")

func _make_blur() -> void:
	_blur = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/motion_blur.gdshader")
	mat.render_priority = 100
	quad.material = mat
	_blur.mesh = quad
	_blur.extra_cull_margin = 16384.0
	_blur.position.z = -1.0
	_blur.visible = false
	cam.add_child(_blur)

func notify(text: String) -> void:
	hud.toast(text)

func _child(script: Script) -> Node:
	var node: Node = script.new()
	if "main" in node: node.main = self
	add_child(node)
	return node

func apply_settings() -> void:
	Settings.apply(get_tree())
	_scale = Settings.get_value("render_scale")
	cam.far = maxf(Settings.get_value("view_distance") * 1.6, 1400.0)
	first_person = Settings.get_value("first_person")
	if _blur: _blur.visible = Settings.get_value("motion_blur")
	_show_body()

# ------------------------------------------------------------------ players

func spawn_point(district: int) -> Vector3:
	var at: Vector3 = L.SPAWNS[clampi(district, 0, L.SPAWNS.size() - 1)]
	return at + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.0, 2.0))

func make_player(pos: Vector3, info: Dictionary) -> CharacterBody3D:
	var b := CharacterBody3D.new()
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.7
	s.height = 2.2
	c.shape = s
	c.position.y = 1.1
	b.add_child(c)
	var pivot := Node3D.new()
	b.add_child(pivot)
	var egg := A.model(EGG)
	egg.set_script(PUPPET)
	pivot.add_child(egg)
	var car := A.car()
	car.name = "Car"
	car.visible = false
	pivot.add_child(car)
	b.position = pos
	b.floor_snap_length = 0.6
	b.floor_max_angle = deg_to_rad(50)
	b.set_script(preload("res://player.gd"))
	add_child(b)
	b.setup()
	dress_player(b, info)
	return b

# who the player chose to be: 0 is the eggplant, 1.. are the townsfolk (characters/veg.gd)
func character_model(index: int, colors: Dictionary) -> Node3D:
	var model: Node3D
	if index <= 0:
		model = A.model(EGG)
		var skin := str(colors.get("skin", ""))
		if skin.is_valid_html_color(): A.recolor(model, Color(skin))
	else:
		model = Veg.avatar(index - 1)
	return model

func dress_player(body: CharacterBody3D, info: Dictionary) -> void:
	var index := clampi(int(info.get("character", 0)), 0, Veg.count())
	var colors = info.get("colors", info.get("character_colors", {}))
	if not colors is Dictionary: colors = {}
	var look := "%d %s" % [index, colors.get("skin", "")]
	if look == body.get_meta("look", "0 "): return
	body.set_meta("look", look)
	var old: Node3D = body.model
	var model := character_model(index, colors)
	model.set_script(PUPPET)
	old.get_parent().add_child(model)
	old.get_parent().move_child(model, 0)
	old.get_parent().remove_child(old)
	old.queue_free()
	body.model = model
	body.brows.assign([model.get_node("BrowL"), model.get_node("BrowR")])
	body.mouth = model.get_node("MouthOpen")

func set_client(on: bool) -> void:
	objects.set_client(on)
	economy.set_client(on)

# ------------------------------------------------------------------ rules the host checks

func _near_entry(peer: int, id: String, reach: float) -> bool:
	var body = net.player_node(peer)
	if body == null: return false
	var e: Dictionary = Interiors.entry(id)
	return not e.is_empty() and Vector2(body.position.x - e.x, body.position.z - e.z).length() < reach

func can_shop(peer: int) -> bool:
	return _near_entry(peer, "weapons", 12.0)

func can_order(peer: int, id: String) -> bool:
	return _near_entry(peer, id, 14.0)

# mini game payouts only count for somebody standing at a machine
func near_game(peer: int, id: String) -> bool:
	var body = net.player_node(peer)
	return body != null and city.interiors.game_distance(id, body.position) < 5.0

func collectible_position(id: String):
	return Interiors.collectibles().get(id)

func collectible_taken(_id: String) -> void:
	city.interiors.refresh_loot()

# ------------------------------------------------------------------ screens opened from the world

func open_shop() -> void:
	menu.open("shop")

func open_characters() -> void:
	menu.open("character")

func play_game(kind: String) -> void:
	games.start(kind)

# ------------------------------------------------------------------ input

func touch_controls() -> bool:
	return Settings.get_value("touch_always") or DisplayServer.is_touchscreen_available()

func act(a: String) -> void:
	net.act(a)

func jump() -> void:
	act("jump")

func toggle_camera() -> void:
	first_person = not first_person
	Settings.set_value("first_person", first_person)
	_show_body()

func _show_body() -> void:
	if player: player.pivot.visible = not first_person

func toggle_car() -> void:
	act("use_car")

func interact() -> void:
	if target.has("act"): target.act.call()

func set_menu(open: bool) -> void:
	menu_open = open
	if open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		stick = Vector2.ZERO
	hud.root.visible = not (menu and menu.is_open)

# one-shot actions, shared by keys, pad and touch buttons
func perform(action: String) -> void:
	match action:
		"jump": jump()
		"slide", "grab", "ragdoll", "dance": act(action)
		"car": toggle_car()
		"camera": toggle_camera()
		"interact": interact()
		"fire": weapons.fire()
		"next_weapon": weapons.next_weapon()
		"next_skin": weapons.next_skin()
		"inspect": weapons.inspect()

func _unhandled_input(e: InputEvent) -> void:
	if menu_open: return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if e is InputEventMouseMotion and (captured or e.button_mask & MOUSE_BUTTON_MASK_RIGHT):
		look(e.relative * 0.0045 * Settings.get_value("mouse_sensitivity"))
		return
	if e is InputEventMouseButton:
		if e.device == InputEvent.DEVICE_ID_EMULATION: return
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP: zoom = maxf(4.0, zoom - 0.8)
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom = minf(14.0, zoom + 0.8)
		if e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not captured:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED  # first click takes the mouse, the next one fires
			return
	for action in Controls.ACTIONS:
		if action.begins_with("move_") or action in ["map", "menu"]: continue
		if e.is_action_pressed(action, false):
			perform(action)

func look(r: Vector2) -> void:
	yaw = wrapf(yaw - r.x, -PI, PI)
	var invert: float = -1.0 if Settings.get_value("invert_y") else 1.0
	pitch = clampf(pitch + r.y * 0.75 * invert, -0.9 if first_person else -0.45, 1.2)

# ------------------------------------------------------------------ simulation

func _physics_process(dt: float) -> void:
	world.advance(dt)
	var v := Vector2.ZERO
	if not menu_open:
		v = (stick + Input.get_vector("move_left", "move_right", "move_forward", "move_back")).limit_length()
	var dir := Vector3(v.x, 0, v.y).rotated(Vector3.UP, yaw)
	net.tick(dir, dt)
	# the edge of the world
	player.position.x = clampf(player.position.x, -1400.0, 1400.0)
	player.position.z = clampf(player.position.z, -1400.0, 176.0)
	if player.position.y < -30.0:
		player.position = spawn_point(0)
		player.velocity = Vector3.ZERO
	_target_wait -= dt
	if _target_wait <= 0.0:
		_target_wait = 0.15
		target = find_target()
		hud.set_prompt(target.get("text", ""))

# the thing within reach that "interact" acts on
func find_target() -> Dictionary:
	if player.rag or player.carrier: return {}
	if player.pose == 1: return {"text": Loc.t("Ayağa qalx"), "act": jump}
	if player.ride: return {"text": Loc.t("Maşından düş"), "act": toggle_car}
	var best := {}
	var best_d := 3.2
	for node in get_tree().get_nodes_in_group("interactable"):
		var d: float = node.reach(player)
		if d < best_d:
			var text: String = node.prompt(player)
			if text != "":
				best_d = d
				best = {"text": text, "act": node.interact.bind(player)}
	if not best.is_empty(): return best
	for car: Node3D in get_tree().get_nodes_in_group("parked"):
		if car.visible and car.global_position.distance_to(player.position) < 5.0:
			return {"text": Loc.t("Maşına min"), "act": toggle_car}
	if player.held or player.friend: return {"text": Loc.t("Tulla"), "act": act.bind("grab")}
	for b: Node3D in get_tree().get_nodes_in_group("grab"):
		if b.global_position.distance_to(player.global_position + Vector3.UP) < 2.8:
			return {"text": Loc.t("Götür"), "act": act.bind("grab")}
	return {}

func _process(dt: float) -> void:
	if not menu_open:
		var pad := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if pad.length() > 0.18:
			look(pad * pad.length() * 3.0 * dt * Settings.get_value("gamepad_sensitivity"))
	if menu.is_open and menu.at_title: yaw = wrapf(yaw + dt * 0.04, -PI, PI)
	_camera(dt)
	if _blur.visible:
		(_blur.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("previous_view_projection", _previous)
		_previous = cam.get_camera_projection() * Projection(cam.global_transform.affine_inverse())
	_dynamic_resolution(dt)

func _camera(dt: float) -> void:
	var seated: bool = player.pose == 1
	var head: Vector3 = player.get_global_transform_interpolated().origin + Vector3.UP * (1.5 if seated else 1.85)
	if first_person and player.rag == null:
		var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
		cam.global_position = head + fwd * 0.25
		cam.rotation = Vector3(-pitch, yaw, 0)
		return
	if player.rag: head = player.rag.global_position + Vector3.UP * 0.8
	var length: float = zoom * (1.25 if player.ride else 1.0)
	var back := Vector3(0, 0, 1).rotated(Vector3.RIGHT, -pitch).rotated(Vector3.UP, yaw)
	# pull the camera in front of walls instead of looking through them
	var space := get_world_3d().direct_space_state
	var free := length
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	for offset in [Vector3.ZERO, side * 0.35, -side * 0.35, Vector3.UP * 0.3]:
		var q := PhysicsRayQueryParameters3D.create(head, head + back * length + offset, 1)
		var exclude: Array[RID] = [player.get_rid()]
		if player.rag: exclude.append(player.rag.get_rid())
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if hit and not (hit.collider is RigidBody3D or hit.collider is CharacterBody3D):
			free = minf(free, head.distance_to(hit.position) - 0.3)
	free = maxf(free, 0.6)
	# snap in at once, ease back out
	_arm = free if free < _arm else lerpf(_arm, free, minf(1.0, dt * 5.0))
	cam.global_position = head + back * _arm
	cam.look_at(head + Vector3.UP * 0.25 * clampf(_arm / 6.0, 0.0, 1.0))
	player.pivot.visible = _arm > 1.4

# lower the 3D resolution when frames are slow, restore it when there is headroom
func _dynamic_resolution(dt: float) -> void:
	if not Settings.get_value("dynamic_resolution"): return
	_scale_wait -= dt
	if _scale_wait > 0.0: return
	_scale_wait = 0.5
	var fps := Engine.get_frames_per_second()
	var goal: float = Settings.get_value("target_fps")
	var top: float = Settings.get_value("render_scale")
	if fps < goal * 0.9: _scale -= 0.06
	elif fps > goal * 0.98: _scale += 0.03
	_scale = clampf(_scale, 0.5, top)
	Settings.set_scale(get_tree(), _scale)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		Settings.save()
