extends Node
const PORT := 24545
const ACTS := ["jump", "grab", "slide", "ragdoll", "dance", "use_car"]
const CAR = preload("res://models/car.glb")
var main
var client := false
var hosting := false
var frame := 0
var avatars := {}
var inputs := {}
var status := Label.new()

func _ready() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var row := HBoxContainer.new()
	row.position = Vector2(24, 70)
	ui.add_child(row)
	var ip := LineEdit.new()
	ip.placeholder_text = "Host IP"
	ip.custom_minimum_size = Vector2(260, 60)
	button(row, "Host", host)
	row.add_child(ip)
	button(row, "Qoşul", func(): join(ip.text.strip_edges()))
	row.add_child(status)
	multiplayer.peer_connected.connect(_joined)
	multiplayer.peer_disconnected.connect(_left)
	multiplayer.connected_to_server.connect(func(): status.text = "Qoşuldu")
	multiplayer.connection_failed.connect(_lost)
	multiplayer.server_disconnected.connect(_lost)

func button(row: Node, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(130, 60)
	b.pressed.connect(action)
	row.add_child(b)

func host() -> void:
	if client or hosting: return
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, 7) != OK:
		status.text = "Host alınmadı"
		return
	multiplayer.multiplayer_peer = peer
	hosting = true
	var local := Array(IP.get_local_addresses()).filter(func(a): return a.begins_with("192.") or a.begins_with("10.") or a.begins_with("172."))
	status.text = "IP: " + ", ".join(PackedStringArray(local))

func join(address: String) -> void:
	if client or hosting: return
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, PORT) != OK:
		status.text = "IP səhvdir"
		return
	multiplayer.multiplayer_peer = peer
	client = true
	for b in things():
		b.freeze = true

func things() -> Array:
	return (main.playground.get_children() + main.city.get_children()).filter(func(n): return n is RigidBody3D)

func avatar(id: int) -> CharacterBody3D:
	var a: CharacterBody3D = main.make_body(Vector3(randf_range(-3, 3), 1, 12))
	a.set_script(preload("res://player.gd"))
	var car: Node3D = CAR.instantiate()
	car.name = "Car"
	preload("res://details.gd").car(car)
	car.visible = false
	a.get_child(1).add_child(car)
	a.call("setup")
	var skin: MeshInstance3D = a.get_child(1).get_child(0).find_children("*", "MeshInstance3D", true, false)[0]
	skin.set_surface_override_material(0, main.mat(Color.from_hsv(fmod(id * .618, 1.0), .7, .7), .2))
	skin.get_surface_override_material(0).vertex_color_use_as_albedo = true
	preload("res://details.gd").coat(skin.get_surface_override_material(0))
	return a

func _joined(id: int) -> void:
	if hosting:
		avatars[id] = avatar(id)

func _left(id: int) -> void:
	if avatars.has(id):
		avatars[id].leave()
		avatars[id].queue_free()
		avatars.erase(id)
		inputs.erase(id)

func _lost() -> void:
	multiplayer.multiplayer_peer = null
	get_tree().reload_current_scene()

func act(a: String) -> void:
	if client:
		remote_act.rpc_id(1, a)
	else:
		main.player.call(a)

@rpc("any_peer", "call_remote", "reliable")
func remote_act(a: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if hosting and a in ACTS and avatars.has(id):
		avatars[id].call(a)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func send_input(dir: Vector3, driving: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if hosting and avatars.has(id) and dir.is_finite():
		inputs[id] = [dir.limit_length(), driving]

func pack(p) -> Array:
	var h: Node3D = main.weapons.holder(p)
	return [p.position, p.pivot.global_transform, p.model.transform, p.mouth.visible, p.pivot.get_node("Car").visible, h.get_meta("w"), h.get_meta("s")]

func tick(dir: Vector3, dt: float) -> void:
	if client:
		if multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			send_input.rpc_id(1, dir, main.driving)
		return
	main.player.call("drive", dir, dt, main.driving)
	if not hosting: return
	for id in avatars:
		var i = inputs.get(id, [Vector3.ZERO, false])
		avatars[id].drive(i[0], dt, i[1])
	frame += 1
	if frame % 2: return
	var list := {1: pack(main.player)}
	for id in avatars:
		list[id] = pack(avatars[id])
	state.rpc(list)
	var crowd := []
	for n in main.npcs:
		var piv = n.body.get_child(1)
		crowd.append([n.body.position, piv.rotation, piv.position])
	world.rpc(crowd, things().map(func(b): return b.global_transform), main.clock, get_tree().get_nodes_in_group("parked").map(func(v): return [v.position, v.visible]))

@rpc("authority", "call_remote", "unreliable_ordered")
func state(list: Dictionary) -> void:
	if not client: return
	for id in list:
		var p = main.player
		if id != multiplayer.get_unique_id():
			if not avatars.has(id):
				avatars[id] = avatar(id)
			p = avatars[id]
		var d = list[id]
		p.position = d[0]
		p.pivot.global_transform = d[1]
		p.model.transform = d[2]
		p.mouth.visible = d[3]
		p.pivot.get_node("Car").visible = d[4]
		main.weapons.show_weapon(p, d[5], d[6])
	for id in avatars.keys():
		if not list.has(id):
			avatars[id].queue_free()
			avatars.erase(id)

@rpc("authority", "call_remote", "unreliable_ordered")
func world(crowd: Array, moved: Array, clock: float, cars: Array) -> void:
	if not client: return
	var parked := get_tree().get_nodes_in_group("parked")
	for i in mini(cars.size(), parked.size()):
		parked[i].position = cars[i][0]
		parked[i].visible = cars[i][1]
	main.clock = clock
	for i in mini(crowd.size(), main.npcs.size()):
		var b = main.npcs[i].body
		b.position = crowd[i][0]
		b.get_child(1).rotation = crowd[i][1]
		b.get_child(1).position = crowd[i][2]
	var list := things()
	for i in mini(moved.size(), list.size()):
		list[i].global_transform = moved[i]
