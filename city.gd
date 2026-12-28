extends "res://playground.gd"
const PATH := [Vector3(60, 0, 45), Vector3(-60, 0, 45), Vector3(-60, 0, -45), Vector3(60, 0, -45)]
const LINES := ["Növbə mənimdir!", "Yox, mənimdir!", "Dolma bahalaşıb!"]
var main
var bus: Node3D
var spinner: Node3D
var movers := []

func sign_text(text: String, pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.font_size = 128
	l.pixel_size = .015
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(l)

func mover(pos: Vector3, size: Vector3, color: String, axis: Vector3, period: float) -> Node3D:
	var b := body(AnimatableBody3D.new(), pos, size)
	vis(b, size, Vector3.ZERO, color)
	movers.append([b, pos, axis, period])
	return b

func pad(pos: Vector3, size: Vector3, color: String, group: String) -> Node3D:
	var b := solid(pos, size, color)
	b.add_to_group(group)
	return b

func _ready() -> void:
	for s in [["Mağaza", -30, 11, -30], ["Restoran", 0, 16, -32], ["Bank", 30, 9, -30], ["Polis", -32, 8, 0], ["Ofis", 32, 13, 2], ["Kafe", -28, 7, 32],
			["Əyləncə parkı", 90, 15, 0], ["Yaşayış məhəlləsi", -90, 12, 0], ["Çimərlik", 0, 8, 80], ["Sənaye zonası", 0, 16, -90]]:
		sign_text(s[0], Vector3(s[1], s[2], s[3]))
	# əyləncə parkı
	for i in 5:
		pad(Vector3(74 + i * 7, .3, 20), Vector3(5, .6, 5), "ff4081", "bounce")
	pad(Vector3(100, 5, -15), Vector3(6, .5, 22), "40c4ff", "chute").rotation.x = .45
	solid(Vector3(100, 9.6, -28), Vector3(6, .5, 6), "7c4dff")
	pad(Vector3(94, .3, -28), Vector3(4, .6, 4), "ff4081", "bounce")
	spinner = mover(Vector3(80, .9, -16), Vector3(14, .8, .6), "ff1744", Vector3.ZERO, 4.0)
	for i in 3:
		mover(Vector3(72 + i * 7, 2, -40), Vector3(5, .5, 5), "ffd600", Vector3(0, 0, 6), 6.0 + i * 2)
	# yaşayış: ev, dam, qaraj
	for i in 6:
		var p := Vector3(-84 - (i % 2) * 22, 2.5, -30 + (i / 2) * 28)
		solid(p, Vector3(8, 5, 8), ["ffab91", "90caf9", "fff59d"][i % 3])
		var roof := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(9, 3, 9)
		roof.mesh = prism
		roof.position = p + Vector3(0, 4, 0)
		add_child(roof)
		preload("res://details.gd").tiles(self, p + Vector3(0, 2.5, 0))
		preload("res://details.gd").facade(self, Vector3(p.x, 0, p.z), Vector3(8, 5, 8))
		solid(p + Vector3(0, -1, 7), Vector3(4, 3, 4), "90a4ae")
		vis(self, Vector3(12, .05, 6), p + Vector3(0, -2.45, -7), "66bb6a")
	# çimərlik
	vis(self, Vector3(90, .03, 34), Vector3(0, .02, 82), "e8d38a")
	var water := preload("res://reflection.gd").new()
	water.main = main
	water.position = Vector3(0, .06, 116)
	add_child(water)
	for i in 7:
		solid(Vector3(-36 + i * 12, .6, 86 + (i % 2) * 8), Vector3(.8, 1.2, .8), "ff5722")
	# sənaye: konveyer, preslər, yeşiklər
	var belt := solid(Vector3(0, .4, -84), Vector3(30, .8, 4), "37474f") as StaticBody3D
	belt.constant_linear_velocity = Vector3(5, 0, 0)
	for i in 5:
		vis(loose(Vector3(-12 + i * 5, 2, -84), Vector3.ONE, 2.0), Vector3.ONE, Vector3.ZERO, "b07a3c")
	for i in 3:
		mover(Vector3(-8 + i * 8, 4, -84), Vector3(3, 1.5, 5), "f9a825", Vector3(0, 2.2, 0), 3.0 + i)
	for x in [-25, 25]:
		solid(Vector3(x, 6, -106), Vector3(20, 12, 14), "8d6e63")
	# maşınlar
	for p in [Vector3(6, 0, 12), Vector3(-72, 0, 12), Vector3(-72, 0, -12), Vector3(68, 0, 8), Vector3(10, 0, -68)]:
		var c: Node3D = preload("res://models/car.glb").instantiate()
		c.position = p
		preload("res://details.gd").car(c)
		c.add_to_group("parked")
		add_child(c)
	bus = mover(PATH[0] + Vector3(0, 1.7, 0), Vector3(3, 2.6, 7), "43a047", Vector3.ZERO, 60.0)
	for z in [-2.2, 0.0, 2.2]:
		vis(bus, Vector3(3.1, .9, 1.5), Vector3(0, .4, z), "b3e5fc")

# hərəkət saata bağlıdır, ona görə hamıda eynidir
func _physics_process(_dt: float) -> void:
	var s: float = main.clock * 10.0
	for m in movers:
		if m[2] != Vector3.ZERO:
			m[0].position = m[1] + m[2] * sin(s * TAU / m[3])
	spinner.rotation.y = s * TAU / 4.0
	var t := fmod(s, 60.0) / 15.0
	var a: Vector3 = PATH[int(t) % 4]
	var d: Vector3 = PATH[(int(t) + 1) % 4] - a
	bus.position = a + d * fmod(t, 1.0) + Vector3(0, 1.7, 0)
	bus.rotation.y = atan2(d.x, d.z)
	if main.net.client: return
	for p: Node3D in get_tree().get_nodes_in_group("player"):
		var q := spinner.to_local(p.global_position)
		if absf(q.x) < 7.0 and absf(q.z) < 1.0 and q.y < .4 and q.y > -1.5:
			p.ragdoll(spinner.global_basis.z * signf(q.z) * 14.0 + Vector3.UP * 8.0)
		var r := bus.to_local(p.global_position)
		if absf(r.x) < 2.0 and absf(r.z) < 4.2 and r.y < 0.0 and not p.ride:
			p.ragdoll(d.normalized() * 16.0 + Vector3.UP * 9.0)

# canlı NPC: nahar alış-verişi, avtobus, mübahisə
func life(n: Dictionary, goal: Vector3, hour: float) -> Vector3:
	var b: CharacterBody3D = n.body
	if not n.has("say"):
		var l := Label3D.new()
		l.position.y = 3.5
		l.font_size = 64
		l.pixel_size = .008
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		b.add_child(l)
		n.say = l
		var zones := {1: Vector3(70, 0, 0), 2: Vector3(-72, 0, 8), 4: Vector3(0, 0, -68), 5: Vector3(0, 0, 68)}
		if zones.has(n.type):
			n.work = zones[n.type] + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
		n.home = Vector3(randf_range(-76, -70), 0, randf_range(-30, 30))
	if hour >= 12.0 and hour < 13.0 and n.type != 3:
		goal = Vector3(-30 + sin(n.phase) * 4.0, 0, -22)
	if n.get("riding", false):
		b.position = bus.position + Vector3(sin(n.phase), 2.0, cos(n.phase) * 2.0)
		b.velocity = Vector3.ZERO
		if bus.position.distance_to(goal) < 30.0:
			n.riding = false
			b.position = bus.position + (goal - bus.position).normalized() * 4.0
		return b.position
	if goal.distance_to(b.position) > 40.0 and bus.position.distance_to(b.position) < 18.0:
		n.riding = true
	var text := ""
	if (hour >= 22.0 or hour < 6.0) and n.type != 3 and n.type != 5:
		text = "Zzz"
	else:
		for m in main.npcs:
			if m.body != b and m.body.position.distance_to(b.position) < 2.2:
				text = LINES[n.type % 3]
				if fmod(hour * 10.0, 8.0) < 4.0: goal = b.position
				break
		if text == "" and main.player.position.distance_to(b.position) < 3.5:
			text = "Sənədlərin!" if n.type == 3 else "Salam, badımcan!"
	n.say.text = text
	return goal
