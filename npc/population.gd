extends Node
# The townsfolk: groups chatting at fixed places and walkers on the pavements.
# Walkers are a function of the shared world time, so every peer sees them in the same place
# without any traffic. The host picks conversations and tells the others what to play.
# Speech is in the BADIMCAN language: audio and optional subtitles, never floating text.

var main
const L = preload("res://world/layout.gd")
const V = preload("res://characters/veg.gd")
const Interiors = preload("res://world/interiors.gd")
const Rides = preload("res://city.gd")
const Settings = preload("res://core/settings.gd")
const DATA := "res://npc/dialogue.json"
const ENV_HZ := 15.0
const HEAR := 16.0            # subtitles only for what the listener can plausibly hear
const WALK_SPEED := 1.25

# [x, z, place, size, seated yaw (null = standing)]
const SPOTS := [
	[-12.0, 14.0, "square", 3, null], [16.0, -28.0, "square", 2, null], [30.0, 20.0, "square", 2, null],
	[-23.0, -3.0, "square", 2, PI / 2], [23.0, 12.0, "square", 2, -PI / 2],
	[-40.0, 56.0, "beach", 2, null], [52.0, 56.0, "beach", 3, null], [-140.0, 55.0, "beach", 2, null], [128.0, 55.0, "beach", 2, null],
	[-178.0, -172.0, "oldtown", 3, null], [-188.0, -162.0, "oldtown", 2, null], [-105.0, -100.0, "oldtown", 2, null],
	[106.0, -52.0, "downtown", 2, null], [140.0, -52.0, "downtown", 3, null], [270.0, -52.0, "downtown", 2, null],
	[10.0, -131.0, "market", 3, null], [-22.0, -131.0, "market", 2, null], [0.0, -221.0, "square", 2, null],
	[2.0, -100.0, "industry", 2, null], [101.0, 12.0, "park", 3, null], [126.0, -22.0, "park", 2, null],
	[-150.0, 39.0, "any", 2, null], [104.0, -327.0, "industry", 2, null],
]
# pavement loops [x0, z0, x1, z1, walkers]
const LOOPS := [
	[-53.7, -38.2, 53.7, 37.0, 9], [65.5, -124.5, 144.5, -50.5, 7], [235.5, -124.5, 314.5, -50.5, 6],
	[65.5, -209.5, 144.5, -135.5, 6], [325.5, -124.5, 394.5, -50.5, 5], [-209.0, -37.0, -131.0, 37.0, 5],
	[-54.4, -209.5, 54.4, -135.5, 7], [-170.0, 53.4, 170.0, 54.6, 10],
]

# who goes shopping or eating: [building, how many, what they do there]
const VISITS := [["market", 3, "browse"], ["clothes", 2, "browse"], ["weapons", 1, "browse"], ["teahouse", 3, "sit"],
	["seafood", 2, "sit"], ["mall", 4, "browse"], ["mall", 2, "sit"], ["arcade", 2, "browse"], ["bowling", 2, "browse"],
	["hotel", 1, "sit"], ["police", 1, "browse"]]
# bus trips: [stop they start at, where they go, what they do there, how many]
const TRIPS := [[0, "market", "browse", 3], [1, "seafood", "sit", 3]]
# waiting places on the pavement and the bus door, for the two stops
const STOP_WAIT := [Vector3(16.0, 0, 39.4), Vector3(-14.0, 0, -39.4)]
const STOP_DOOR := [Vector3(14.0, 0, 43.4), Vector3(-14.0, 0, -43.4)]
# people who work behind the counters
const STAFF := {"weapons": "Mexanik", "market": "Bağban", "clothes": "Rəssam", "seafood": "Aşpaz", "teahouse": "Nənə",
	"arcade": "Tələbə", "bowling": "İdmançı", "mall": "İşadamı", "police": "Polis", "garage": "Mexanik",
	"office": "İşadamı", "hotel": "Poçtalyon"}
enum {WALK, STAND, SIT, RIDE}
const HIT_LAYER := 2       # seen by shots, not by players, cameras or the world
const DOWN_SECONDS := 3.0
const KERBSIDE := 0.9        # how far past a door townsfolk walk, short of the parked cars
const SAFE_SECONDS := 5.0

var npcs: Array = []
var _bends := {}              # loop -> per direction, how far to step off its line every half metre
var errands: Array = []       # people with somewhere to be
var groups: Array = []
var lines := {}               # conversation id -> data
var reactions := {}
var clips := {}
var _built := false
var _think := 0.0
var _recent: Array = []       # conversations used lately, anywhere
var _was_raining := false
var _watch := 0.0

class Npc:
	var node: Node3D
	var lift: Node3D
	var parts := {}
	var name := ""
	var voice := "a0"
	var pitch := 1.0
	var audio: AudioStreamPlayer3D
	var envelope := ""
	var said := -1.0          # seconds into the current clip, -1 when silent
	var length := 0.0
	var gesture := ""
	var gesture_t := 0.0
	var yaw := 0.0
	var home_yaw := 0.0
	var turn_to := Vector3.INF
	var blink := 2.0
	var cooldown := 0.0       # until the next reaction
	var seated := false
	var walking := false
	var down := 0.0           # seconds left lying on the pavement after being hit
	var safe := 0.0           # cannot be knocked over again for this long
	var catching := false     # walking back to where the day says they should be
	var pace := 0             # steps taken, for the sound of feet
	var indoors := false
	var wide := 0.5           # widest body radius
	var group := -1
	var loop: Array = []      # walkers only
	var bend := Vector3.ZERO  # walkers: stepping round something on the pavement
	var phase := 0.0
	var direction := 1.0
	var side := Vector3.ZERO  # stepped aside to let somebody through
	var seed := 0.0

func _ready() -> void:
	name = "People"
	add_to_group("replicated")
	var data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if data is Dictionary:
		for c in data.conversations: lines[c.id] = c
		reactions = data.reactions
		clips = data.clips

# ------------------------------------------------------------------ building

func _build() -> void:
	_built = true
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = 4151
	var index := 0
	var slim := 120   # bench sitters come from further down the list: only the slim ones fit
	for spot in SPOTS:
		var seated: bool = spot[4] != null
		var centre := Vector3(spot[0], 0.0, spot[1])
		if not seated: centre = _free_spot(space, centre)
		var group := {"pos": centre, "place": spot[2], "members": [], "casting": "abc"[groups.size() % 3],
			"next": rng.randf_range(2.0, 12.0), "play": {}, "history": []}
		var size: int = spot[3]
		for k in size:
			if seated:
				while _width(slim) > 0.56: slim += 1
			var n := _person(slim if seated else index, rng)
			if seated: slim += 1
			n.group = groups.size()
			n.voice = group.casting + str(k % 2)
			n.seated = seated
			var at: Vector3
			if seated:
				# side by side on a bench
				var along := Vector3(cos(spot[4]), 0, -sin(spot[4]))
				at = centre + along * (k - (size - 1) * 0.5) * 1.1
				n.home_yaw = spot[4]
			else:
				var a := TAU * k / size + rng.randf_range(-0.2, 0.2) + PI / 2
				at = centre + Vector3(sin(a), 0, cos(a)) * (1.05 if size == 2 else 1.25)
				n.home_yaw = atan2(centre.x - at.x, centre.z - at.z)
				_body(n)
			n.yaw = n.home_yaw
			n.node.position = at
			n.node.rotation.y = n.yaw
			group.members.append(n)
			index += 1
		groups.append(group)
	for loop in LOOPS:
		_bends[loop] = [_bend(space, loop, 1.0), _bend(space, loop, -1.0)]
		var count: int = loop[4]
		for k in count:
			var n := _person(index, rng)
			n.voice = "abc"[index % 3] + str(index % 2)
			n.loop = loop
			n.direction = 1.0 if k % 2 == 0 else -1.0
			n.phase = float(k) / count
			n.walking = true
			_body(n, HIT_LAYER)
			index += 1
	index = _staff(index, rng)
	index = _visitors(index, rng)
	_bus_riders(index, rng)
	_walk(0.0)
	_run_errands(0.0)

func _person(index: int, rng: RandomNumberGenerator) -> Npc:
	var n := Npc.new()
	n.node = V.build(index)
	n.wide = _width(index)
	n.lift = n.node.get_node("Lift")
	for c in n.lift.get_children(): n.parts[str(c.name)] = c
	n.name = V.NAMES[(index * 7) % V.NAMES.size()]
	n.pitch = rng.randf_range(0.93, 1.09)
	n.seed = rng.randf() * 10.0
	n.blink = rng.randf_range(0.5, 4.0)
	n.node.scale = Vector3.ONE * rng.randf_range(0.92, 1.06)
	add_child(n.node)
	npcs.append(n)
	return n

func _width(index: int) -> float:
	var wide := 0.0
	for point in V.SPECIES[V.pick(index)[0]][1]: wide = maxf(wide, point[1])
	return wide

# ------------------------------------------------------------------ the walkers' line

# the point s metres round a loop and the way the line runs there
static func on_loop(loop: Array, s: float) -> Array:
	var w: float = loop[2] - loop[0]
	var h: float = loop[3] - loop[1]
	s = fposmod(s, 2.0 * (w + h))
	if s < w: return [Vector3(loop[0] + s, 0, loop[1]), Vector3.RIGHT]
	if s < w + h: return [Vector3(loop[2], 0, loop[1] + s - w), Vector3.BACK]
	if s < 2.0 * w + h: return [Vector3(loop[2] - (s - w - h), 0, loop[3]), Vector3.LEFT]
	return [Vector3(loop[0], 0, loop[3] - (s - 2.0 * w - h)), Vector3.FORWARD]

# For each half metre: the smallest sideways step that keeps a body out of anything solid.
# Every machine builds the same city, so every machine gets the same line.
func _bend(space: PhysicsDirectSpaceState3D, loop: Array, direction: float) -> PackedFloat32Array:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = capsule
	q.collision_mask = 1
	var out := PackedFloat32Array()
	var last := 0.0
	var steps := int(4.0 * (loop[2] - loop[0] + loop[3] - loop[1]))
	for i in steps:
		var here := on_loop(loop, i * 0.5)
		var ahead: Vector3 = here[1]
		var normal := ahead.cross(Vector3.UP)
		var lane: Vector3 = here[0] + normal * 0.45 * direction
		var best := 0.0
		var cost := INF
		for k in range(-12, 13):
			var step := k * 0.3
			var score := absf(step) + absf(step - last) * 2.0
			if score >= cost: continue
			var at := lane + normal * step
			if step != 0.0 and _on_road(at, ahead): continue
			q.transform = Transform3D(Basis(), at + Vector3.UP * 1.15)
			if space.intersect_shape(q, 4).any(func(x): return x.collider is StaticBody3D or x.collider is AnimatableBody3D): continue
			best = step
			cost = score
		out.append(best)
		last = best
	return out

# walking along a road, not just crossing it
static func _on_road(at: Vector3, ahead: Vector3) -> bool:
	for road in L.ROADS:
		if (road[1] == road[3]) == (absf(ahead.x) > 0.5) and L.road_rect(road).has_point(Vector2(at.x, at.z)): return true
	return false

# ------------------------------------------------------------------ work, shopping, the bus

func _staff(index: int, rng: RandomNumberGenerator) -> int:
	for id in STAFF:
		for post in Interiors.plan(id).staff:
			var who := index
			for k in V.count():
				if V.pick(index + k)[1] == STAFF[id]:
					who = index + k
					break
			var n := _person(who, rng)
			n.voice = "abc"[who % 3] + str(who % 2)
			n.indoors = true
			n.node.position = post.pos
			n.yaw = post.yaw
			n.home_yaw = post.yaw
			n.node.rotation.y = post.yaw
			_body(n)
			index += 1
	return index

# a character narrow enough for chairs and doorways
func _slim(index: int, rng: RandomNumberGenerator) -> Npc:
	while _width(index) > 0.56: index += 1
	var n := _person(index, rng)
	n.voice = "abc"[index % 3] + str(index % 2)
	n.set_meta("index", index)
	_body(n, HIT_LAYER)
	return n

# the way from the pavement to a place inside, then what to do there
func _inside(route: Route, id: String, what: String, which: int, rng: RandomNumberGenerator) -> void:
	var plan: Dictionary = Interiors.plan(id)
	var e: Dictionary = Interiors.entry(id)
	var places: Array = plan.seats if what == "sit" else plan.browse
	var place: Dictionary = places[which % places.size()]
	var xf := Interiors.transform_of(e)
	var local: Vector3 = xf.affine_inverse() * place.pos
	# the mall has a fountain and the bowling alley lanes in the middle, so walk beside them
	var aisle: float = 3.2 * (1.0 if local.x >= 0.0 else -1.0) if e.kind == "mall" else (1.6 if e.kind == "bowling" else 0.0)
	var target: Vector3 = place.exit if what == "sit" else place.pos
	var row_z: float = (xf.affine_inverse() * target).z
	var way := [plan.door_out, plan.door_in]
	if aisle != 0.0: way.append(xf * Vector3(aisle, 0, e.d / 2.0 - 2.2))
	way.append(xf * Vector3(aisle, 0, row_z))
	way.append(target)
	for p in way: route.walk(p)
	if what == "sit":
		route.walk(place.pos)
		route.wait(rng.randf_range(30.0, 55.0), place.yaw, SIT)
		route.walk(target)
	else:
		route.wait(rng.randf_range(9.0, 18.0), place.yaw)
	way.reverse()
	for i in range(1, way.size()): route.walk(way[i])

func _visitors(index: int, rng: RandomNumberGenerator) -> int:
	var seats := {}      # building -> next free place
	for visit in VISITS:
		var id: String = visit[0]
		var plan: Dictionary = Interiors.plan(id)
		var front: Vector3 = plan.door_out - plan.door_in
		var out := front.normalized()
		var along := out.cross(Vector3.UP)
		for k in visit[1]:
			var key: String = id + visit[2]
			var which: int = seats.get(key, 0)
			# spread people over the room
			seats[key] = which + 3 if visit[2] == "sit" else which + 1
			var side := 1.0 if (which + k) % 2 == 0 else -1.0
			var pavement: Vector3 = plan.door_out + out * KERBSIDE
			var start: Vector3 = pavement + along * side * rng.randf_range(7.0, 11.0)
			var end: Vector3 = pavement - along * side * rng.randf_range(7.0, 11.0)
			var route := Route.new(start)
			route.wait(rng.randf_range(2.0, 25.0), rng.randf() * TAU)
			_inside(route, id, visit[2], which, rng)
			route.walk(end)
			route.wait(rng.randf_range(2.0, 15.0), atan2(out.x, out.z))
			route.walk(start)
			var n := _slim(index, rng)
			index = n.get_meta("index") + 1
			errands.append({"npc": n, "legs": route.legs, "cycle": route.t, "offset": rng.randf() * route.t})
	return index

func _bus_riders(index: int, rng: RandomNumberGenerator) -> int:
	var period: float = Rides.BUS_PERIOD
	# seconds into the timetable when the bus has just stopped at each stop
	var arrive := [Rides.BUS_STOPS[0] / Rides.BUS_SPEED, Rides.BUS_STOPS[1] / Rides.BUS_SPEED + Rides.BUS_DWELL]
	for trip in TRIPS:
		var from: int = trip[0]
		var to := 1 - from
		for k in trip[3]:
			var home: Vector3 = STOP_WAIT[from] + Vector3((9.0 + k * 3.0) * (1.0 if from == 0 else -1.0), 0, -2.0 if from == 0 else 2.0)
			var route := Route.new(home)
			route.wait(3.0 + k * 2.0, 0.0)
			var waiting: Vector3 = STOP_WAIT[from] + Vector3((k - 1) * 0.9, 0, 0)
			route.walk(waiting)
			var seat := Vector3(0.55 if k % 2 == 0 else -0.55, 0.75, 1.6 - k * 1.5)
			var face_road := atan2(0.0, STOP_DOOR[from].z - STOP_WAIT[from].z)
			# there, by bus
			route.until(arrive[from] + 0.3, period, face_road)
			route.walk(STOP_DOOR[from])
			route.ride(arrive[to] + 0.3, period, seat)
			route.at = STOP_DOOR[to]
			route.walk(STOP_WAIT[to])
			route.wait(2.5, face_road)   # let the bus leave before crossing
			var plan: Dictionary = Interiors.plan(trip[1])
			var out: Vector3 = (plan.door_out - plan.door_in).normalized()
			var corner := Vector3(STOP_WAIT[to].x, 0, plan.door_out.z + out.z * KERBSIDE)
			route.walk(corner)
			route.walk(Vector3(plan.door_out.x, 0, corner.z))
			_inside(route, trip[1], trip[2], 4 + k, rng)
			route.walk(Vector3(plan.door_out.x, 0, corner.z))
			route.walk(corner)
			route.walk(STOP_WAIT[to])
			# and home again
			route.until(arrive[to] + 0.3, period, atan2(0.0, STOP_DOOR[to].z - STOP_WAIT[to].z))
			route.walk(STOP_DOOR[to])
			route.ride(arrive[from] + 0.3, period, seat)
			route.at = STOP_DOOR[from]
			route.walk(STOP_WAIT[from])
			route.walk(home)
			route.until(0.0, period, 0.0)
			var n := _slim(index, rng)
			index = n.get_meta("index") + 1
			# whole timetables apart, so each still meets the bus
			var laps := roundi(route.t / period)
			errands.append({"npc": n, "legs": route.legs, "cycle": route.t, "offset": period * floorf(k * laps / float(trip[3]))})
	return index

# everyone with an errand is where the world time says they are
func _run_errands(dt: float) -> void:
	var time: float = main.world.time
	for errand in errands:
		var n: Npc = errand.npc
		if n.down > 0.0: continue
		var t: float = fposmod(time + errand.offset, errand.cycle)
		var legs: Array = errand.legs
		var i: int = errand.get("leg", 0)
		if i >= legs.size() or t < legs[i][0]: i = 0
		while i < legs.size() - 1 and t >= legs[i][1]: i += 1
		errand.leg = i
		var leg: Array = legs[i]
		var mode: int = leg[5]
		n.walking = mode == WALK
		n.seated = mode == SIT or mode == RIDE
		var yaw: float = leg[4]
		if mode == SIT and i > 0 and _taken_by_player(leg[2]):
			# a player got there first: stand beside the chair instead
			n.seated = false
			n.node.position = legs[i - 1][2]
			n.node.rotation.y = n.yaw
			continue
		if mode == RIDE:
			var bus: Transform3D = Rides.bus_transform(time)
			n.node.position = bus * (leg[2] as Vector3)
			n.catching = false
			n.yaw = bus.basis.get_euler().y
		else:
			var k: float = clampf((t - leg[0]) / maxf(leg[1] - leg[0], 0.001), 0.0, 1.0)
			_place_npc(n, (leg[2] as Vector3).lerp(leg[3], k), dt)
			# turn to somebody who got their attention, otherwise face the way of the errand
			if mode == STAND and n.turn_to != Vector3.INF and n.turn_to.distance_to(n.node.position) < 4.0:
				var d := n.turn_to - n.node.position
				yaw = atan2(d.x, d.z)
			n.yaw = lerp_angle(n.yaw, yaw, minf(1.0, dt * 9.0) if dt > 0.0 else 1.0)
		n.node.rotation.y = n.yaw

# host: a shot reached somebody. False if they are sitting, riding or only just got up.
func knock(body: Node) -> bool:
	var i: int = body.get_meta("npc", -1)
	if main.net.client or i < 0 or i >= npcs.size() or npcs[i].safe > 0.0 or npcs[i].seated: return false
	main.net.event("People", "knocked", [i])
	return true

func _fall(i: int) -> void:
	if i < 0 or i >= npcs.size(): return
	var n: Npc = npcs[i]
	n.down = DOWN_SECONDS
	n.safe = SAFE_SECONDS
	n.catching = true
	react(n, "hit", "surprise")

# where the timetable puts somebody; whoever was knocked down hurries back there
func _place_npc(n: Npc, at: Vector3, dt: float) -> void:
	if n.catching:
		n.node.position = n.node.position.move_toward(at, WALK_SPEED * 3.0 * dt)
		n.catching = n.node.position.distance_to(at) > 0.05
	else:
		n.node.position = at

func _taken_by_player(seat: Vector3) -> bool:
	for p in _players():
		if p.pose == 1 and Vector2(p.position.x - seat.x, p.position.z - seat.z).length() < 0.9: return true
	return false

# is somebody sitting on this chair?
func sitting_at(at: Vector3) -> bool:
	for errand in errands:
		var n: Npc = errand.npc
		if n.seated and n.node.position.distance_to(at) < 0.8: return true
	return false

func anyone_near(at: Vector3, radius: float) -> bool:
	return npcs.any(func(n): return n.node.position.distance_squared_to(at) < radius * radius)

# a walk through the city written down as timed legs: [start, end, from, to, yaw, mode]
class Route:
	var legs: Array = []
	var at := Vector3.ZERO
	var t := 0.0

	func _init(start: Vector3) -> void:
		at = start

	func walk(to: Vector3) -> void:
		var seconds := at.distance_to(to) / WALK_SPEED
		if seconds < 0.01: return
		var d := to - at
		legs.append([t, t + seconds, at, to, atan2(d.x, d.z), WALK])
		t += seconds
		at = to

	func wait(seconds: float, yaw: float, mode := STAND) -> void:
		if seconds <= 0.0: return
		legs.append([t, t + seconds, at, at, yaw, mode])
		t += seconds

	# wait for a moment of the repeating bus timetable
	func until(phase: float, period: float, yaw: float) -> void:
		wait(ceilf((t - phase) / period) * period + phase - t, yaw)

	func ride(phase: float, period: float, seat: Vector3) -> void:
		var end := ceilf((t - phase) / period) * period + phase
		legs.append([t, end, seat, seat, 0.0, RIDE])
		t = end

# standing people can be bumped into; a CharacterBody does not pull the camera forward
func _body(n: Npc, layer := 1) -> void:
	var body := CharacterBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.set_meta("npc", npcs.find(n))
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	body.add_child(shape)
	n.node.add_child(body)

# the nearest open, level ground to where a group would like to stand
func _free_spot(space: PhysicsDirectSpaceState3D, wish: Vector3) -> Vector3:
	var shape := SphereShape3D.new()
	shape.radius = 2.0
	for ring in 12:
		for k in 1 if ring == 0 else 12:
			var at := wish + Vector3(sin(k * TAU / 12), 0, cos(k * TAU / 12)) * ring * 1.5
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = shape
			q.transform = Transform3D(Basis(), at + Vector3.UP * 2.3)
			q.collision_mask = 1
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 30.0, at + Vector3.DOWN * 3.0, 1)
			var ground := space.intersect_ray(ray)
			if ground and absf(ground.position.y) < 0.35 and space.intersect_shape(q, 1).is_empty():
				return at
	return wish

# ------------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	if not _built:
		if Engine.get_physics_frames() < 3: return
		_build()
	var camera: Vector3 = main.cam.global_position
	_walk(dt)
	_run_errands(dt)
	for g in groups:
		if not g.play.is_empty(): _play(g, dt)
	for n: Npc in npcs:
		var far: float = n.node.position.distance_squared_to(camera)
		n.node.visible = far < 140.0 * 140.0
		n.cooldown -= dt
		if n.group < 0 and n.cooldown <= 0.0: n.turn_to = Vector3.INF
		if n.said >= 0.0:
			n.said += dt * n.audio.pitch_scale
			if n.said > n.length: n.said = -1.0
		if far < 45.0 * 45.0: _animate(n, dt)
		n.safe -= dt
		if n.down > 0.0:
			n.down -= dt
			# flat on their back, or upright again
			n.lift.rotation = Vector3(-PI / 2, 0, 0) if n.down > 0.0 else Vector3.ZERO
			n.lift.position = Vector3(0, 0.45, 0.8) if n.down > 0.0 else Vector3(0, 0.415, 0)
	_think -= dt
	if _think <= 0.0:
		_think = 0.25
		_react()
		if not main.net.client: _direct()

func _walk(dt: float) -> void:
	var time: float = main.world.time
	var players := _players()
	for n: Npc in npcs:
		if n.loop.is_empty() or n.down > 0.0: continue
		var round: float = 2.0 * (n.loop[2] - n.loop[0] + n.loop[3] - n.loop[1])
		var along := fposmod(n.direction * time * WALK_SPEED + n.phase * round, round)
		var here := on_loop(n.loop, along)
		var at: Vector3 = here[0]
		var ahead: Vector3 = here[1]
		var line: PackedFloat32Array = _bends[n.loop][0 if n.direction > 0.0 else 1]
		var step: float = line[int(along * 2.0) % line.size()]
		var bend := ahead.cross(Vector3.UP) * step
		n.bend = n.bend.lerp(bend, minf(1.0, dt * 8.0)) if dt > 0.0 else bend
		ahead *= n.direction
		# the two directions keep to their own side
		at += ahead.cross(Vector3.UP) * 0.45 + n.bend
		var want := Vector3.ZERO
		for p in players:
			var away: Vector3 = at + n.side - p.global_position
			away.y = 0.0
			if away.length() < 1.5:
				want = ahead.cross(Vector3.UP) * (1.1 if away.dot(ahead.cross(Vector3.UP)) >= 0.0 else -1.1)
		n.side = n.side.lerp(want, minf(1.0, dt * 4.0))
		_place_npc(n, at + n.side, dt)
		n.yaw = lerp_angle(n.yaw, atan2(ahead.x, ahead.z), minf(1.0, dt * 8.0) if dt > 0.0 else 1.0)
		n.node.rotation.y = n.yaw

func _players() -> Array:
	var out: Array = [main.player]
	out.append_array(main.net.avatars.values())
	return out

# ------------------------------------------------------------------ body language

func _animate(n: Npc, dt: float) -> void:
	var t: float = main.world.time + n.seed
	var arm_l: Node3D = n.parts.ArmL
	var arm_r: Node3D = n.parts.ArmR
	var walking := n.walking
	var swing := sin(t * 7.5) * 0.65 if walking else 0.0
	var rot_l := Vector3(-swing * 0.8, 0, -sin(t * 1.7) * 0.04)
	var rot_r := Vector3(swing * 0.8, 0, sin(t * 1.7) * 0.04)
	var lift := Vector3(0, 0.415 + (absf(sin(t * 7.5)) * 0.05 if walking else 0.0), 0)
	var lean := Vector3(0, 0, sin(t * 7.5) * 0.05 if walking else 0.0)
	if walking and main.sound:
		var pace := floori(t * 7.5 / PI)
		if pace != n.pace:
			n.pace = pace
			main.sound.step(n.node.global_position, 0.3)
	n.parts.LegL.rotation.x = swing
	n.parts.LegR.rotation.x = -swing
	if n.seated:
		lift = Vector3(0, 0.47, n.wide - 0.3)   # back clear of the backrest
		n.parts.LegL.rotation.x = -1.4 + sin(t * 2.0) * 0.08
		n.parts.LegR.rotation.x = -1.4 - sin(t * 2.0) * 0.08
		rot_l = Vector3(-0.5, 0, -0.1)
		rot_r = Vector3(-0.5, 0, 0.1)
	if n.gesture != "":
		n.gesture_t += dt
		var k := sin(clampf(n.gesture_t / 1.6, 0.0, 1.0) * PI)
		var g := n.gesture_t
		match n.gesture:
			"wave":
				rot_r = rot_r.lerp(Vector3(-0.3, 0, 2.4 + sin(g * 12.0) * 0.35), k)
			"point":
				rot_r = rot_r.lerp(Vector3(-1.5, 0, 0.2), k)
			"shrug":
				rot_l = rot_l.lerp(Vector3(-0.5, 0, -1.1), k)
				rot_r = rot_r.lerp(Vector3(-0.5, 0, 1.1), k)
				lift.y += 0.04 * k
			"nod":
				lean.x = absf(sin(g * 7.0)) * 0.14 * k
			"no":
				lean.y = sin(g * 11.0) * 0.3 * k
			"think":
				rot_r = rot_r.lerp(Vector3(-2.0, 0, -0.35), k)
				lean.z = 0.08 * k
			"surprise":
				rot_l = rot_l.lerp(Vector3(0, 0, -1.9), k)
				rot_r = rot_r.lerp(Vector3(0, 0, 1.9), k)
				lift.y += maxf(sin(g * 9.0), 0.0) * 0.16 * k
			"facepalm":
				rot_r = rot_r.lerp(Vector3(-2.5, 0, -0.55), k)
				lean.x = 0.15 * k
			"look":
				lean.y = sin(g * 3.4) * 0.6 * k
			"dance":
				rot_l = rot_l.lerp(Vector3(sin(g * 9.0), 0, -1.8), k)
				rot_r = rot_r.lerp(Vector3(-sin(g * 9.0), 0, 1.8), k)
				lift.y += absf(sin(g * 9.0)) * 0.18 * k
				lean.y = sin(g * 4.5) * 0.7 * k
			"laugh":
				lift.y += absf(sin(g * 14.0)) * 0.08 * k
				lean.x = -0.12 * k
				rot_l = rot_l.lerp(Vector3(-0.7, 0, -0.3), k)
				rot_r = rot_r.lerp(Vector3(-0.7, 0, 0.3), k)
		if n.gesture_t > 1.6: n.gesture = ""
	arm_l.rotation = rot_l
	arm_r.rotation = rot_r
	n.lift.position = lift
	n.lift.rotation = lean
	n.lift.scale.y = 1.0 + sin(t * 2.3) * 0.012
	# mouth follows the loudness of the voice
	var open := 0
	if n.said >= 0.0 and not n.envelope.is_empty():
		open = n.envelope.substr(mini(int(n.said * ENV_HZ), n.envelope.length() - 1), 1).to_int()
	var mouth: Node3D = n.parts.MouthOpen
	mouth.visible = open > 1
	mouth.scale = Vector3(1.0 + open * 0.015, 0.35 + open * 0.11, 1.0)
	n.parts.Smile.visible = not mouth.visible
	n.blink -= dt
	var shut := 1.1 if n.blink < 0.13 else 0.0
	if n.blink < 0.0: n.blink = 1.5 + fposmod(t * 1.37, 3.5)
	n.parts.LidL.rotation.x = shut
	n.parts.LidR.rotation.x = shut
	# talkers turn towards whoever they are listening to
	if n.group >= 0 and not n.seated or n.indoors and n.loop.is_empty():
		var goal := n.home_yaw
		if n.turn_to != Vector3.INF:
			var d := n.turn_to - n.node.position
			if d.length_squared() > 0.04: goal = atan2(d.x, d.z)
		n.yaw = lerp_angle(n.yaw, goal, minf(1.0, dt * 6.0))
		n.node.rotation.y = n.yaw

# ------------------------------------------------------------------ voices

# play one recorded line from a person's mouth
func say(n: Npc, clip: String, text: String, loudness := 0.0) -> float:
	var key := n.voice + "/" + clip
	if not clips.has(key): return 0.0
	if n.audio == null:
		n.audio = AudioStreamPlayer3D.new()
		n.audio.bus = "Voice"
		n.audio.unit_size = 5.0
		n.audio.max_distance = 28.0
		n.audio.position.y = 1.4
		n.node.add_child(n.audio)
	var stream: AudioStream = load("res://audio/voice/%s.ogg" % key)
	if stream == null: return 0.0
	var ear: Vector3 = main.cam.global_position
	var mouth := n.node.position + Vector3.UP * 1.4
	# a wall between them muffles the voice
	var ray := PhysicsRayQueryParameters3D.create(ear, mouth, 1)
	ray.exclude = [main.player.get_rid()]
	var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(ray)
	var muffled: bool = not hit.is_empty() and not hit.collider is CharacterBody3D
	n.audio.attenuation_filter_cutoff_hz = 1400.0 if muffled else 20500.0
	n.audio.volume_db = loudness - (7.0 if muffled else 0.0)
	n.audio.stream = stream
	n.audio.pitch_scale = n.pitch
	n.audio.play()
	n.said = 0.0
	n.length = clips[key][0]
	n.envelope = clips[key][1]
	var seconds: float = n.length / n.pitch
	if text != "" and ear.distance_to(mouth) < HEAR and not muffled:
		main.subtitles.line(n.name, text, seconds)
	return seconds

func react(n: Npc, kind: String, gesture: String) -> void:
	if n.cooldown > 0.0 or not reactions.has(kind): return
	n.cooldown = 7.0
	var i: int = randi() % reactions[kind].size()
	say(n, "r_%s%d" % [kind, i], reactions[kind][i])
	n.gesture = gesture
	n.gesture_t = 0.0

func _react() -> void:
	var raining: bool = main.world.rain > 0.25
	var started := raining and not _was_raining
	_was_raining = raining
	var me: CharacterBody3D = main.player
	var watched: Npc = null
	var rain_voices := 0
	for n: Npc in npcs:
		var mine: float = n.node.position.distance_to(me.position)
		if mine > 30.0: continue
		if started and rain_voices < 2 and mine < 14.0 and randf() < 0.5:
			rain_voices += 1
			react(n, "rain", "look")
		for p in _players():
			var flat := Vector2(p.position.x - n.node.position.x, p.position.z - n.node.position.z)
			var close: bool = flat.length() < 1.35 and absf(p.position.y) < 2.5
			if close:
				var fast: bool = p.velocity.length() > 9.0 or p.ride != null
				_interrupt(n.group)
				react(n, "hit" if fast else "bump", "surprise")
				n.turn_to = p.position
			elif p.dance_time > 0.0 and flat.length() < 4.0 and n.group >= 0 and groups[n.group].play.is_empty():
				n.turn_to = p.position
				react(n, "greet", "wave")
		if mine < 3.0 and me.velocity.length() < 0.5 and (n.group < 0 or groups[n.group].play.is_empty()):
			var to := n.node.position - me.position
			if to.normalized().dot(-main.cam.global_transform.basis.z) > 0.85: watched = n
	_watch = _watch + 0.25 if watched else 0.0
	if _watch > 3.5 and watched:
		_watch = -20.0
		watched.turn_to = me.position
		react(watched, "watched", "shrug")

# ------------------------------------------------------------------ conversations

func _suits(c: Dictionary, place: String) -> bool:
	if not ("any" in c.places or place in c.places): return false
	match str(c.when):
		"day": return not main.world.is_night()
		"night": return main.world.is_night()
		"rain": return main.world.rain > 0.15
	return true

# host: start conversations where somebody is around to hear them
func _direct() -> void:
	var density: float = Settings.get_value("dialogue_density")
	var players := _players()
	var talking := 0
	for g in groups:
		if not g.play.is_empty(): talking += 1
	for i in groups.size():
		var g: Dictionary = groups[i]
		g.next -= 0.25
		if not g.play.is_empty() or g.next > 0.0 or density <= 0.0 or talking >= 3: continue
		if not players.any(func(p): return p.position.distance_to(g.pos) < 26.0): continue
		var pool: Array = []
		for id in lines:
			var c: Dictionary = lines[id]
			if _suits(c, g.place) and not id in g.history and not id in _recent:
				pool.append(id)
				# weather and place are worth talking about
				if str(c.when) != "any" or g.place in c.places:
					pool.append(id)
					pool.append(id)
		if pool.is_empty():
			g.history.clear()
			_recent.clear()
			continue
		var choice: String = pool[randi() % pool.size()]
		_start(i, choice)
		main.net.event("People", "talk", [i, choice])
		talking += 1

func _start(index: int, id: String) -> void:
	if not _built or index < 0 or index >= groups.size() or not lines.has(id): return
	var g: Dictionary = groups[index]
	g.play = {"id": id, "turn": -1, "wait": 0.0}
	g.history.append(id)
	if g.history.size() > 10: g.history.pop_front()
	_recent.append(id)
	if _recent.size() > 14: _recent.pop_front()

func _play(g: Dictionary, dt: float) -> void:
	var play: Dictionary = g.play
	play.wait -= dt
	if play.wait > 0.0: return
	var conv: Dictionary = lines[play.id]
	play.turn += 1
	if play.turn >= conv.turns.size():
		_end(g)
		return
	var turn: Dictionary = conv.turns[play.turn]
	var speaker: Npc = g.members[int(turn.s) % g.members.size()]
	var seconds := say(speaker, "%s_%d" % [play.id, play.turn], turn.text)
	speaker.gesture = turn.gesture
	speaker.gesture_t = 0.0
	for n: Npc in g.members:
		n.turn_to = g.pos if n == speaker and g.members.size() > 2 else speaker.node.position
		if n == speaker: n.turn_to = g.members[(int(turn.s) + 1) % g.members.size()].node.position
		elif n != speaker and turn.mood == "laugh" and randf() < 0.6:
			n.gesture = "laugh"
			n.gesture_t = 0.0
	# an angry answer cuts in before the other has finished
	var next: int = play.turn + 1
	var rude: bool = next < conv.turns.size() and conv.turns[next].mood == "angry"
	play.wait = maxf(seconds + (-0.2 if rude else 0.45), 0.6)

func _end(g: Dictionary) -> void:
	var density: float = maxf(Settings.get_value("dialogue_density"), 0.1)
	g.play = {}
	g.next = randf_range(14.0, 30.0) / density
	for n: Npc in g.members: n.turn_to = Vector3.INF

# somebody barged in: the conversation breaks off
func _interrupt(index: int) -> void:
	if index < 0 or groups[index].play.is_empty(): return
	if main.net.client: return
	_cut(index)
	main.net.event("People", "cut", [index])

func _cut(index: int) -> void:
	if not _built or index < 0 or index >= groups.size(): return
	var g: Dictionary = groups[index]
	if g.play.is_empty(): return
	for n: Npc in g.members:
		if n.said >= 0.0:
			n.audio.stop()
			n.said = -1.0
	var other: Npc = g.members[g.members.size() - 1]
	other.cooldown = 0.0
	react(other, "cut", "look")
	_end(g)

func net_event(method: String, args: Array) -> void:
	if method == "knocked" and args.size() == 1: _fall(int(args[0]))
	elif method == "talk" and args.size() == 2: _start(int(args[0]), str(args[1]))
	elif method == "cut" and args.size() == 1: _cut(int(args[0]))
