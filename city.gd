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
	l.outline_size = 36
	l.modulate = Color(1.0, .9, .55)
	add_child(l)

func mover(pos: Vector3, size: Vector3, name: String, axis: Vector3, period: float) -> Node3D:
	var b := body(AnimatableBody3D.new(), pos, size)
	dress(b, name)
	movers.append([b, pos, axis, period])
	return b

func pad(pos: Vector3, size: Vector3, name: String, group: String) -> Node3D:
	var b := solid(pos, size)
	var model := dress(b, name)
	if name == "trampoline": model.scale = Vector3(size.x / 5.0, 1, size.z / 5.0)
	b.add_to_group(group)
	return b

func _ready() -> void:
	for s in [["Əyləncə parkı", 90, 15, 0], ["Yaşayış məhəlləsi", -90, 13, 0], ["Çimərlik", 0, 9, 80], ["Sənaye zonası", 0, 26, -96]]:
		sign_text(s[0], Vector3(s[1], s[2], s[3]))
	# əyləncə parkı
	for i in 5:
		pad(Vector3(74 + i * 7, .3, 20), Vector3(5, .6, 5), "trampoline", "bounce")
	pad(Vector3(100, 5, -15), Vector3(6, .5, 22), "chute", "chute").rotation.x = .45
	solid(Vector3(100, 9.6, -28), Vector3(6, .5, 6), "tower")
	pad(Vector3(94, .3, -28), Vector3(4, .6, 4), "trampoline", "bounce")
	spinner = mover(Vector3(80, .9, -16), Vector3(14, .8, .6), "spinner", Vector3.ZERO, 4.0)
	for i in 3:
		mover(Vector3(72 + i * 7, 2, -40), Vector3(5, .5, 5), "mover", Vector3(0, 0, 6), 6.0 + i * 2)
	# yaşayış: ev və qaraj
	for i in 6:
		var p := Vector3(-84 - (i % 2) * 22, 2.5, -30 + (i / 2) * 28)
		solid(p, Vector3(8, 5, 8))
		var house := dress(self, "house", Vector3(p.x, 0, p.z))
		A.tint(house, ["plaster_d8977a"], A.mat("plaster_" + ["d8977a", "97b3c9", "e6d79a"][i % 3]))
		solid(p + Vector3(0, -1, 7), Vector3(4, 3, 4))
		dress(self, "garage", Vector3(p.x, 0, p.z + 7))
	# çimərlik
	preload("res://scenery.gd").slab(self, -45, 45, 65, 99, .025, A.mat("sand_d2bb8c"))
	var water := preload("res://reflection.gd").new()
	water.main = main
	water.position = Vector3(0, .06, 116)
	add_child(water)
	for i in 7:
		solid(Vector3(-36 + i * 12, .6, 86 + (i % 2) * 8), Vector3(.8, 1.2, .8), "buoy")
	# sənaye: konveyer, preslər, yeşiklər
	preload("res://scenery.gd").slab(self, -36, 36, -114, -80, .02, A.mat("concrete_a5a29c"))
	var belt := solid(Vector3(0, .4, -84), Vector3(30, .8, 4), "conveyor") as StaticBody3D
	dress(belt, "belt")
	belt.constant_linear_velocity = Vector3(5, 0, 0)
	for i in 5:
		loose(Vector3(-12 + i * 5, 2, -84), Vector3.ONE, 2.0, "crate")
	for i in 3:
		mover(Vector3(-8 + i * 8, 4, -84), Vector3(3, 1.5, 5), "press", Vector3(0, 2.2, 0), 3.0 + i)
	for x in [-25, 25]:
		solid(Vector3(x, 6, -106), Vector3(20, 12, 14))
		dress(self, "factory", Vector3(x, 0, -106))
	# maşınlar
	var paints := [Color(.55, .012, .012), Color(.02, .1, .45), Color(.75, .5, .02), Color(.8, .8, .82), Color(.015, .25, .12)]
	var spots := [Vector3(6, 0, 12), Vector3(-72, 0, 12), Vector3(-72, 0, -12), Vector3(72, 0, 8), Vector3(10, 0, -68)]
	for i in spots.size():
		var c := A.car(paints[i], true)
		c.position = spots[i]
		c.add_to_group("parked")
		add_child(c)
	bus = mover(PATH[0] + Vector3(0, 1.7, 0), Vector3(3, 2.6, 7), "bus", Vector3.ZERO, 60.0)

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
		l.outline_size = 16
		l.visibility_range_end = 24.0
		b.add_child(l)
		n.say = l
		var zones := {1: Vector3(70, 0, 0), 2: Vector3(-72, 0, 8), 4: Vector3(0, 0, -68), 5: Vector3(0, 0, 68)}
		if zones.has(n.type):
			n.work = zones[n.type] + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
		n.home = Vector3(randf_range(-76, -70), 0, randf_range(-30, 30))
	if hour >= 12.0 and hour < 13.0 and n.type != 3:
		goal = Vector3(-30 + sin(n.phase) * 4.0, 0, -22)
	if n.get("riding", false):
		b.position = bus.position + Vector3(sin(n.phase), 1.4, cos(n.phase) * 2.0)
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
