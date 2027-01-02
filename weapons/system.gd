extends Node
const Loc = preload("res://core/loc.gd")
const D = preload("res://weapons/data.gd")
const M = preload("res://weapons/model.gd")
const MEMES := ["BRUH", "OOF!", "STONKS", "DOLMA?!"]
signal changed(text: String)  # what the local player is holding, for the HUD

var main
var current := -1
var skin := 0
var hits := {}   # host: peer -> hit count
var shots := []
var ready_at := {}
var view: Node3D

func _ready() -> void:
	add_to_group("replicated")

func who(id: int):
	return main.player if id == multiplayer.get_unique_id() else main.net.avatars.get(id)

func holder(p) -> Node3D:
	var h: Node3D = p.pivot.get_node_or_null("Holder")
	if h == null:
		h = Node3D.new()
		h.name = "Holder"
		h.position = Vector3(-.95, 1.2, .62)  # in the raised left hand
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
	if current >= 0:
		changed.emit("%s | %s (%s)" % [Loc.t(D.WEAPONS[current].name), Loc.t(D.SKINS[skin][0]), Loc.t(D.RARITY[D.SKINS[skin][3]][0])])
	else:
		changed.emit("")

func owned_weapons() -> Array:
	var out := []
	for i in D.WEAPONS.size():
		if D.WEAPONS[i].id in main.economy.mine.weapons: out.append(i)
	return out

# cycles through empty hands and everything bought so far
func next_weapon() -> void:
	var list := [-1]
	list.append_array(owned_weapons())
	current = list[(list.find(current) + 1) % list.size()]
	skin = 0
	select()

func equip(w: int, s: int) -> void:
	current = w
	skin = s
	select()

func next_skin() -> void:
	if current < 0: return
	var list: Array = [0]
	for s in main.economy.mine.skins.get(D.WEAPONS[current].id, []): list.append(int(s))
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
		dir = Vector3(-sin(main.yaw), .3 - main.pitch, -cos(main.yaw)).normalized()
	if main.net.client: request_fire.rpc_id(1, dir)
	else: server_fire(main.player, 1, dir)

func server_fire(p, id: int, dir: Vector3) -> void:
	var w: int = holder(p).get_meta("w")
	var now := Time.get_ticks_msec()
	if w < 0 or p.rag or p.carrier or p.pose != 0 or now < ready_at.get(id, 0): return
	ready_at[id] = now + int(D.WEAPONS[w].cool * 1000)
	p.pivot.rotation.y = atan2(dir.x, dir.z)
	var from: Vector3 = p.position + Vector3.UP * 1.5 + dir
	var sd := randi()
	fx(id, w, from, dir, sd)
	if main.net.hosting: fx.rpc(id, w, from, dir, sd)

@rpc("any_peer", "call_remote", "reliable")
func set_weapon(w: int, s: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if main.net.hosting and main.net.avatars.has(id) and w >= -1 and w < D.WEAPONS.size() and s >= 0 and s < D.SKINS.size() \
			and (w < 0 or main.economy.owns(id, D.WEAPONS[w].id, s)):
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
	audio.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	audio.finished.connect(audio.queue_free)
	main.add_child(audio)
	audio.play()
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	for i in d.n:
		var jitter := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		var color := Color.from_hsv(rng.randf(), .8, 1.0) if d.id == "confetti" else Color(d.proj[2])
		var node: MeshInstance3D = M.part(d.proj[0], d.proj[1], color, 16 if d.id == "confetti" else 48)
		node.position = from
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
	if c.is_in_group("player"):
		var lying: bool = c.rag != null
		c.ragdoll(push)
		if lying: return      # hitting somebody who is already down earns nothing
	elif not (c is CharacterBody3D and c.has_meta("npc") and main.people and main.people.knock(c)): return
	main.rounds.knocked(s.owner, c)
	scored(s.owner)

# every hit pays a little; every fifth one also drops a skin, rarer ones less often
func scored(peer: int) -> void:
	if peer != 1 and not main.net.avatars.has(peer): return
	hits[peer] = hits.get(peer, 0) + 1
	main.economy.reward(peer, main.economy.HIT_REWARD)
	var p = main.net.player_node(peer)
	var w: int = holder(p).get_meta("w") if p else -1
	if hits[peer] % 5 != 0 or w < 0: return
	var roll := randi() % 40
	var won := 1 if roll < 25 else (2 if roll < 37 else 3)
	var id: String = D.WEAPONS[w].id
	var wallet: Dictionary = main.economy.wallet(peer)
	if main.economy.owns(peer, id, won): return
	if not wallet.skins.has(id): wallet.skins[id] = []
	wallet.skins[id].append(won)
	main.economy.reward(peer, 0)  # saves and sends the wallet
	main.net.event("Weapons", "won", [w, won], peer)

func net_event(method: String, args: Array) -> void:
	if method == "won":
		changed.emit("%s %s (%s)" % [Loc.t("Yeni skin:"), Loc.t(D.SKINS[args[1]][0]), Loc.t(D.RARITY[D.SKINS[args[1]][3]][0])])

func net_player_left(peer: int) -> void:
	hits.erase(peer)
	ready_at.erase(peer)
