extends Node
const D = preload("res://weapons/data.gd")
const M = preload("res://weapons/model.gd")
const SAVE := "user://inventory.json"
const MEMES := ["BRUH", "OOF!", "STONKS", "DOLMA?!"]
var main
var owned := {}
var current := -1
var skin := 0
var hits := 0
var shots := []
var ready_at := {}
var view: Node3D
var info := Label.new()

func _ready() -> void:
	if FileAccess.file_exists(SAVE):
		var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if data is Dictionary: owned = data
	var ui := CanvasLayer.new()
	add_child(ui)
	info.position = Vector2(24, 140)
	info.add_theme_font_size_override("font_size", 26)
	ui.add_child(info)
	var i := 0
	for entry in [["Atəş", fire], ["Silah", next_weapon], ["Bax", inspect], ["Skin", next_skin]]:
		var b := Button.new()
		b.text = entry[0]
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(b)
		b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		b.offset_left = -170 * (i + 1)
		b.offset_right = -170 * (i + 1) + 160
		b.offset_top = 20
		b.offset_bottom = 110
		main.buttons[b] = entry[1]
		i += 1

func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_F: fire()
			KEY_Q: next_weapon()
			KEY_I: inspect()
			KEY_K: next_skin()

func who(id: int):
	return main.player if id == multiplayer.get_unique_id() else main.net.avatars.get(id)

func holder(p) -> Node3D:
	var h: Node3D = p.pivot.get_node_or_null("Holder")
	if h == null:
		h = Node3D.new()
		h.name = "Holder"
		h.position = Vector3(-.95, 1.0, .35)
		h.set_meta("w", -1)
		h.set_meta("s", 0)
		p.pivot.add_child(h)
	return h

func animate(n: Node3D, kind: String, troll: bool) -> void:
	if n.has_meta("tw"): n.get_meta("tw").kill()
	var t := n.create_tween().set_parallel()
	n.set_meta("tw", t)
	n.position = Vector3.ZERO
	n.rotation = Vector3.ZERO
	n.scale = Vector3.ONE
	if kind == "inspect":
		t.tween_property(n, "rotation:y", TAU, 1.3).set_trans(Tween.TRANS_SINE)
		if troll: t.tween_property(n, "rotation:z", TAU, 1.3).set_trans(Tween.TRANS_BACK)
		return
	var time := .25
	if kind == "equip":
		time = .6
		n.position.y = -1.2
		n.rotation.x = -TAU if troll else -1.2
	else:
		n.position.z = -.35
		n.rotation.x = -.5
		if troll: n.scale = Vector3(1.5, 1.5, .6)
	var trans := Tween.TRANS_ELASTIC if troll else Tween.TRANS_BACK
	for prop in [["position", Vector3.ZERO], ["rotation", Vector3.ZERO], ["scale", Vector3.ONE]]:
		t.tween_property(n, prop[0], prop[1], time).set_trans(trans).set_ease(Tween.EASE_OUT)

func swap(parent: Node3D, w: int, s: int) -> void:
	for c in parent.get_children():
		var out := c.create_tween()
		out.tween_property(c, "scale", Vector3.ONE * .01, .18)
		out.parallel().tween_property(c, "rotation:z", TAU, .18)
		out.tween_callback(c.queue_free)
	if w < 0: return
	var m: Node3D = M.build(D.WEAPONS[w], D.SKINS[s])
	parent.add_child(m)
	animate(m, "equip", D.WEAPONS[w].troll)

func show_weapon(p, w: int, s: int) -> void:
	var h := holder(p)
	if h.get_meta("w") == w and h.get_meta("s") == s: return
	h.set_meta("w", w)
	h.set_meta("s", s)
	swap(h, w, s)
	if p == main.player:
		if view == null:
			view = Node3D.new()
			view.position = Vector3(.45, -.4, -1.1)
			view.rotation.y = PI
			main.cam.add_child(view)
		swap(view, w, s)

func select() -> void:
	if main.net.client: set_weapon.rpc_id(1, current, skin)
	else: show_weapon(main.player, current, skin)
	info.text = ""
	if current >= 0:
		info.text = "%s | %s (%s)" % [D.WEAPONS[current].name, D.SKINS[skin][0], D.RARITY[D.SKINS[skin][3]][0]]

func next_weapon() -> void:
	current = current + 1 if current + 1 < D.WEAPONS.size() else -1
	skin = 0
	select()

func next_skin() -> void:
	if current < 0: return
	var list: Array = [0]
	for s in owned.get(D.WEAPONS[current].id, []): list.append(int(s))
	skin = list[(list.find(skin) + 1) % list.size()]
	select()

func inspect() -> void:
	if current < 0: return
	for h in [holder(main.player), view]:
		if h == null: continue
		for m in h.get_children():
			animate(m, "inspect", D.WEAPONS[current].troll)

func fire() -> void:
	if current < 0: return
	var dir: Vector3 = -main.cam.global_basis.z
	if not main.first_person:
		dir = Vector3(-sin(main.yaw), .35 - main.pitch, -cos(main.yaw)).normalized()
	if main.net.client: request_fire.rpc_id(1, dir)
	else: server_fire(main.player, 1, dir)

func server_fire(p, id: int, dir: Vector3) -> void:
	var w: int = holder(p).get_meta("w")
	var now := Time.get_ticks_msec()
	if w < 0 or p.rag or p.carrier or now < ready_at.get(id, 0): return
	ready_at[id] = now + int(D.WEAPONS[w].cool * 1000)
	p.pivot.rotation.y = atan2(dir.x, dir.z)
	var from: Vector3 = p.position + Vector3.UP * 1.5 + dir
	var sd := randi()
	fx(id, w, from, dir, sd)
	if main.net.hosting: fx.rpc(id, w, from, dir, sd)

@rpc("any_peer", "call_remote", "reliable")
func set_weapon(w: int, s: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if main.net.hosting and main.net.avatars.has(id) and w >= -1 and w < D.WEAPONS.size() and s >= 0 and s < D.SKINS.size():
		show_weapon(main.net.avatars[id], w, s)

@rpc("any_peer", "call_remote", "reliable")
func request_fire(dir: Vector3) -> void:
	var id := multiplayer.get_remote_sender_id()
	if main.net.hosting and main.net.avatars.has(id) and dir.is_finite() and dir.length() > .5:
		server_fire(main.net.avatars[id], id, dir.normalized())

@rpc("authority", "call_remote", "reliable")
func fx(id: int, w: int, from: Vector3, dir: Vector3, sd: int) -> void:
	var d: Dictionary = D.WEAPONS[w]
	var p = who(id)
	if p:
		for m in holder(p).get_children(): animate(m, "fire", d.troll)
		if p == main.player and view:
			for m in view.get_children(): animate(m, "fire", d.troll)
	var audio := AudioStreamPlayer3D.new()
	audio.stream = load("res://weapons/sfx/%s.wav" % d.id)
	audio.position = from
	audio.max_distance = 60.0
	audio.finished.connect(audio.queue_free)
	main.add_child(audio)
	audio.play()
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	for i in d.n:
		var jitter := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		var color := Color.from_hsv(rng.randf(), .8, 1.0) if d.id == "confetti" else Color(d.proj[2])
		var node: MeshInstance3D = M.part(d.proj[0], d.proj[1], color, .1, 16 if d.id == "confetti" else 48)
		node.position = from
		preload("res://details.gd").glow(node.material_override, color, 3.0)
		main.add_child(node)
		if d.life > .3: node.look_at(from + dir)
		node.visible = d.life > .1
		shots.append({"node": node, "v": (dir + jitter * d.spread).normalized() * d.speed, "life": d.life, "d": d, "owner": id, "hit": i < 7 and (d.id != "confetti" or i < 3)})

func _physics_process(dt: float) -> void:
	if view: view.visible = main.first_person and main.player.rag == null
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]
		var node: Node3D = s.node
		s.v.y -= s.d.grav * dt
		var to: Vector3 = node.position + s.v * dt
		var query := PhysicsRayQueryParameters3D.create(node.position, to)
		var shooter = who(s.owner)
		if shooter: query.exclude = [shooter.get_rid()]
		var res: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(query)
		s.life -= dt
		if res:
			if s.hit:
				if s.d.id == "meme": pop(res.position)
				if not main.net.client: impact(res.collider, s)
		if res or s.life <= 0.0:
			node.queue_free()
			shots.remove_at(i)
		else:
			node.position = to
			if s.d.troll: node.rotate_object_local(Vector3.RIGHT, dt * 9.0)

func pop(at: Vector3) -> void:
	var l := Label3D.new()
	l.text = MEMES.pick_random()
	l.font_size = 160
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = at + Vector3.UP
	main.add_child(l)
	var t := l.create_tween()
	t.tween_property(l, "position:y", at.y + 4.0, 1.0)
	t.tween_callback(l.queue_free)

func impact(c, s: Dictionary) -> void:
	var push: Vector3 = s.v.normalized() * s.d.power + Vector3.UP * s.d.lift
	if c is RigidBody3D:
		c.apply_central_impulse(push * minf(c.mass, 3.0))
		return
	if c.is_in_group("player"): c.ragdoll(push)
	elif c is CharacterBody3D:
		c.set_meta("stun", 1.5)
		c.velocity = push
	else: return
	if s.owner == 1: scored()
	elif main.net.avatars.has(s.owner): scored.rpc_id(s.owner)

# hər 5 isabətdə nadirliyə görə skin qazanılır
@rpc("authority", "call_remote", "reliable")
func scored() -> void:
	hits += 1
	if hits % 5 != 0 or current < 0: return
	var roll := randi() % 40
	var won := 1 if roll < 25 else (2 if roll < 37 else 3)
	var id: String = D.WEAPONS[current].id
	if not owned.has(id): owned[id] = []
	if not owned[id].any(func(s): return int(s) == won):
		owned[id].append(won)
		var file := FileAccess.open(SAVE, FileAccess.WRITE)
		if file: file.store_string(JSON.stringify(owned))
	info.text = "Yeni skin: %s (%s)" % [D.SKINS[won][0], D.RARITY[D.SKINS[won][3]][0]]
