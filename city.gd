extends "res://playground.gd"
# The original playground quarter: amusement rides, houses, factory yard, drivable cars and the bus.
const PATH := [Vector3(60, 0, 45), Vector3(-60, 0, 45), Vector3(-60, 0, -45), Vector3(60, 0, -45)]
# the bus timetable: drive, wait at a stop, drive on. Everything follows from world time,
# so every player and every passenger agrees about where the bus is.
const BUS_SPEED := 8.0
const BUS_DWELL := 6.0
const BUS_LENGTH := 420.0                  # once round PATH
const BUS_STOPS := [46.0, 256.0]           # metres along PATH: by (14, 45) and (-14, -45)
const BUS_PERIOD := 64.5                   # BUS_LENGTH / BUS_SPEED + 2 * BUS_DWELL
const TRAFFIC := [
	# rectangles driven anticlockwise: west, east, north, south, speed
	[-400.0, -300.0, -390.0, -45.0, 13.0], [-215.0, -125.0, -390.0, -300.0, 11.0], [-60.0, 150.0, -390.0, -300.0, 14.0],
	[150.0, 230.0, -300.0, -130.0, 12.0], [230.0, 320.0, -215.0, -45.0, 12.0], [320.0, 400.0, -300.0, 45.0, 15.0],
	[60.0, 150.0, -215.0, -45.0, 11.0], [-300.0, -215.0, -390.0, -300.0, 12.0],
]
# where the cars that can be driven wait (the street detail leaves them room)
const CAR_SPOTS := [Vector3(6, 0, 12), Vector3(-72, 0, 12), Vector3(-72, 0, -12), Vector3(72, 0, 8), Vector3(15, 0, -66),
		Vector3(-12, 0, 58), Vector3(108, 0, -122), Vector3(-170, 0, -130), Vector3(256, 0, -30), Vector3(52, 0, -178),
		Vector3(336, 0, -20), Vector3(-330, 0, -52)]
var main
var bus: Node3D
var spinner: Node3D
var movers := []
var traffic := []  # [body, loop, offset]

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
	name = "Rides"
	# amusement park
	for i in 5:
		pad(Vector3(74 + i * 7, .3, 20), Vector3(5, .6, 5), "trampoline", "bounce")
	pad(Vector3(100, 5, -15), Vector3(6, .5, 22), "chute", "chute").rotation.x = .45
	solid(Vector3(100, 9.6, -28), Vector3(6, .5, 6), "tower")
	pad(Vector3(94, .3, -28), Vector3(4, .6, 4), "trampoline", "bounce")
	spinner = mover(Vector3(80, .9, -16), Vector3(14, .8, .6), "spinner", Vector3.ZERO, 4.0)
	for i in 3:
		mover(Vector3(72 + i * 7, 2, -40), Vector3(5, .5, 5), "mover", Vector3(0, 0, 6), 6.0 + i * 2)
	# houses and garages
	for i in 6:
		var p := Vector3(-84 - (i % 2) * 22, 2.5, -30 + (i / 2) * 28)
		solid(p, Vector3(8, 5, 8))
		var house := dress(self, "house", Vector3(p.x, 0, p.z))
		A.tint(house, ["plaster_d8977a"], A.mat("plaster_" + ["d8977a", "97b3c9", "e6d79a"][i % 3]))
		solid(p + Vector3(0, -1, 7), Vector3(4, 3, 4))
		dress(self, "garage", Vector3(p.x, 0, p.z + 7))
	for i in 7:
		solid(Vector3(-36 + i * 12, -.3, 136 + (i % 2) * 8), Vector3(.8, 1.2, .8), "buoy")
	# factory yard: conveyor, presses, crates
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
	# cars that can be driven
	var paints := [Color(.55, .012, .012), Color(.02, .1, .45), Color(.75, .5, .02), Color(.8, .8, .82), Color(.015, .25, .12), Color(.35, .05, .45), Color(.03, .03, .04)]
	var spots := CAR_SPOTS
	for i in spots.size():
		var c := A.car(paints[i % paints.size()], true)
		c.position = spots[i]
		c.add_to_group("parked")
		add_child(c)
	bus = mover(PATH[0] + Vector3(0, 1.7, 0), Vector3(3, 2.6, 7), "bus", Vector3.ZERO, 60.0)
	_make_traffic()

func _make_traffic() -> void:
	var mesh: Mesh = main.city.prop_mesh("car_lod")
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for loop in TRAFFIC:
		for k in 2:
			var b := AnimatableBody3D.new()
			b.sync_to_physics = false
			var c := CollisionShape3D.new()
			var s := BoxShape3D.new()
			s.size = Vector3(2.5, 1.4, 5.0)
			c.shape = s
			c.position.y = 0.75
			b.add_child(c)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = mesh
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D.IDENTITY)
			mm.set_instance_color(0, main.city.PAINTS[rng.randi() % main.city.PAINTS.size()])
			var car := MultiMeshInstance3D.new()
			car.multimesh = mm
			car.visibility_range_end = 420.0
			b.add_child(car)
			# headlights and tail lights after dark
			add_child(b)
			traffic.append([b, loop, k * 0.5 + rng.randf() * 0.2])

# position and heading a given distance along a rectangular loop, keeping to the right lane
func _on_loop(loop: Array, distance: float) -> Transform3D:
	var lane := 1.9
	var w: float = loop[0] + lane
	var e: float = loop[1] - lane
	var n: float = loop[2] + lane
	var s: float = loop[3] - lane
	var corners := [Vector3(w, 0, s), Vector3(e, 0, s), Vector3(e, 0, n), Vector3(w, 0, n)]
	var length := 2.0 * (e - w + s - n)
	var d := fposmod(distance, length)
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var side := a.distance_to(b)
		if d <= side:
			var dir := (b - a) / side
			# swing the nose round the corner
			var next: Vector3 = (corners[(i + 2) % 4] - b).normalized()
			var turn := clampf((d - (side - 5.0)) / 10.0, 0.0, 0.5)
			var prev: Vector3 = (a - corners[(i + 3) % 4]).normalized()
			var face := dir.slerp(next, turn)
			if d < 5.0: face = prev.slerp(dir, 0.5 + d / 10.0)
			return Transform3D(Basis(Vector3.UP, atan2(face.x, face.z)), a + dir * d)
		d -= side
	return Transform3D(Basis(), corners[0])

# [metres along PATH, index of the stop it is waiting at or -1]
static func bus_state(time: float) -> Array:
	var t := fposmod(time, BUS_PERIOD)
	var at := 0.0
	for i in BUS_STOPS.size():
		var drive: float = (BUS_STOPS[i] - at) / BUS_SPEED
		if t < drive: return [at + t * BUS_SPEED, -1]
		t -= drive
		at = BUS_STOPS[i]
		if t < BUS_DWELL: return [at, i]
		t -= BUS_DWELL
	return [at + t * BUS_SPEED, -1]

# where the bus is: origin at street level, +Z forwards
static func bus_transform(time: float) -> Transform3D:
	var d: float = bus_state(time)[0]
	for i in 4:
		var a: Vector3 = PATH[i]
		var b: Vector3 = PATH[(i + 1) % 4]
		var side := a.distance_to(b)
		if d <= side:
			var dir := (b - a) / side
			return Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), a + dir * d)
		d -= side
	return Transform3D(Basis(Vector3.UP, -PI / 2), PATH[0])

# movement depends only on world time, so it is the same for everyone
func _physics_process(_dt: float) -> void:
	var s: float = main.world.time
	for m in movers:
		if m[2] != Vector3.ZERO:
			m[0].position = m[1] + m[2] * sin(s * TAU / m[3])
	spinner.rotation.y = s * TAU / 4.0
	var ride := bus_transform(s)
	bus.position = ride.origin + Vector3(0, 1.7, 0)
	bus.basis = ride.basis
	var moving: bool = bus_state(s)[1] < 0
	for car in traffic:
		var loop: Array = car[1]
		var length: float = 2.0 * (loop[1] - loop[0] + loop[3] - loop[2])
		car[0].transform = _on_loop(loop, s * loop[4] + car[2] * length)
	if main.net.client: return
	for p: Node3D in get_tree().get_nodes_in_group("player"):
		var q := spinner.to_local(p.global_position)
		if absf(q.x) < 7.0 and absf(q.z) < 1.0 and q.y < .4 and q.y > -1.5:
			p.ragdoll(spinner.global_basis.z * signf(q.z) * 14.0 + Vector3.UP * 8.0)
		var r := bus.to_local(p.global_position)
		if moving and absf(r.x) < 2.0 and absf(r.z) < 4.2 and r.y < 0.0 and not p.ride:
			p.ragdoll(ride.basis.z * 16.0 + Vector3.UP * 9.0)
		for car in traffic:
			var body_: Node3D = car[0]
			if absf(body_.position.x - p.position.x) > 6.0 or absf(body_.position.z - p.position.z) > 6.0: continue
			var c := body_.to_local(p.global_position)
			if absf(c.x) < 1.9 and c.z > 1.0 and c.z < 3.4 and c.y < 1.2 and c.y > -1.0 and not p.ride and not p.rag:
				p.ragdoll(body_.global_basis.z * 15.0 + Vector3.UP * 8.0)
