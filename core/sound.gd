extends Node
# Footsteps, the sound of places and engines. Everything here is local: each player hears
# what is around their own camera. The sounds are synthesised by tools/make_audio.py.
const L = preload("res://world/layout.gd")
const Surface = preload("res://world/surface.gd")
const Interiors = preload("res://world/interiors.gd")

const STEP_RANGE := 22.0
const ENGINE_RANGE := 55.0
const BEDS := ["city", "sea", "birds", "night", "rain", "crowd", "industry", "room"]
const LEVELS := {"city": 0.5, "sea": 0.75, "birds": 0.45, "night": 0.35, "rain": 0.8, "crowd": 0.55, "industry": 0.6, "room": 0.5}
const BUSY := ["mall", "supermarket", "restaurant", "teahouse", "arcade", "bowling"]
const FLOOR_STEP := {"wood": "wood", "tiles": "tile", "cloth": "carpet", "trim": "hard"}
const SURFACE_STEP := {Surface.GRASS: "grass", Surface.ASPHALT: "hard", Surface.SIDEWALK: "hard", Surface.SQUARE: "stone",
	Surface.COBBLE: "stone", Surface.CONCRETE: "hard", Surface.SAND: "sand", Surface.GRANITE: "stone",
	Surface.DIRT: "sand", Surface.PARKING: "hard"}

static var instance: Node    # puppet.gd has no other way to reach us

var main
var level := {}              # bed -> loudness now, 0..1
var _beds := {}
var _steps := {}             # kind -> [streams]
var _pool: Array = []
var _next := 0
var _engines: Array = []     # [node to follow, player, base pitch]
var _driving := {}           # player body -> engine player
var _engine: AudioStream
var _wait := 0.0

func _ready() -> void:
	name = "Sound"
	instance = self
	add_to_group("audio")
	for bed in BEDS:
		var player := AudioStreamPlayer.new()
		player.bus = "Ambience"
		player.stream = _loop("amb_" + bed)
		add_child(player)
		_beds[bed] = player
		level[bed] = 0.0
	for kind in ["hard", "stone", "wood", "tile", "carpet", "grass", "sand", "water"]:
		_steps[kind] = []
		for i in 3: _steps[kind].append(load("res://audio/world/step_%s%d.wav" % [kind, i]))
	for i in 16:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 4.0
		p.max_distance = STEP_RANGE
		add_child(p)
		_pool.append(p)
	_engine = _loop("engine")
	_add_engines.call_deferred()

static func _loop(file: String) -> AudioStreamWAV:
	var stream: AudioStreamWAV = load("res://audio/world/%s.wav" % file)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	return stream

func _new_engine(volume: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = "SFX"
	p.stream = _engine
	p.unit_size = 5.0
	p.max_distance = ENGINE_RANGE
	p.volume_db = volume
	return p

func _add_engines() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	for car in main.rides.traffic:
		var p := _new_engine(-8.0)
		car[0].add_child(p)
		_engines.append([car[0], p, rng.randf_range(0.9, 1.25)])
	var bus := _new_engine(-3.0)
	main.rides.bus.add_child(bus)
	_engines.append([main.rides.bus, bus, 0.62])

# ------------------------------------------------------------------ footsteps

# what the ground sounds like at a point; inside a building the floor decides
static func ground_at(at: Vector3) -> String:
	for e in L.ENTERABLE:
		if at.y < 3.0 and absf(at.x - e.x) < e.w / 2.0 and absf(at.z - e.z) < e.d / 2.0:
			return FLOOR_STEP.get(Interiors.FLOORS[e.kind][0], "hard")
	if at.y > 1.5: return "hard"          # a roof, a balcony, a ramp
	if at.z > L.SEA_Z - 4.0: return "water"
	return SURFACE_STEP.get(Surface.at(at.x, at.z), "hard")

func step(at: Vector3, strength := 1.0) -> void:
	if at.distance_squared_to(main.cam.global_position) > STEP_RANGE * STEP_RANGE: return
	var p: AudioStreamPlayer3D = _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _steps[ground_at(at)][randi() % 3]
	p.position = at
	p.pitch_scale = randf_range(0.9, 1.1)
	p.volume_db = linear_to_db(clampf(strength, 0.05, 1.0)) - 4.0
	p.play()

# ------------------------------------------------------------------ places

# how loud each bed should be at a point
func mix(at: Vector3) -> Dictionary:
	var world = main.world
	var night: bool = world.is_night()
	var district: String = L.district_at(at)
	var inside := {}
	for e in L.ENTERABLE:
		if at.y < 6.0 and absf(at.x - e.x) < e.w / 2.0 and absf(at.z - e.z) < e.d / 2.0:
			inside = e
			break
	var out := {}
	for bed in BEDS: out[bed] = 0.0
	out.sea = clampf((at.z - 30.0) / 60.0, 0.0, 1.0)
	var quiet: bool = district in ["Bağlar", "Əyləncə parkı", "Şəhər kənarı", "Sahil"]
	out.city = 0.35 if quiet else 1.0
	if district in ["Bağlar", "Əyləncə parkı", "Şəhər kənarı", "Doqquzmərtəbəlilər"] and not night:
		out.birds = 1.0 - world.rain
	if night: out.night = (1.0 if quiet else 0.4) * (1.0 - world.rain)
	if district in ["Böyük Bazar", "Mərkəz meydanı", "Neon məhəlləsi", "Ticarət küçəsi"]:
		out.crowd = (0.25 if night and district != "Neon məhəlləsi" else 0.6) * (1.0 - world.rain * 0.7)
	if district in ["Neft mədənləri", "Sənaye həyəti"]: out.industry = 1.0
	out.rain = clampf(world.rain * 1.3, 0.0, 1.0)
	if not inside.is_empty():
		# walls keep most of the street out
		for bed in out: out[bed] *= 0.18
		out.rain = world.rain * 0.35
		if inside.kind != "ruin": out.room = 1.0
		out.crowd = 0.75 if inside.kind in BUSY else 0.0
	return out

func thunder(delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	var p := AudioStreamPlayer.new()
	p.bus = "Ambience"
	p.stream = load("res://audio/world/thunder.wav")
	p.pitch_scale = randf_range(0.8, 1.1)
	p.volume_db = -3.0
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()

# ------------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	var cam: Vector3 = main.cam.global_position
	var want := mix(cam)
	for bed in BEDS:
		level[bed] = move_toward(level[bed], want[bed], dt * 0.8)
		var player: AudioStreamPlayer = _beds[bed]
		if level[bed] <= 0.01:
			if player.playing: player.stop()
			continue
		player.volume_db = linear_to_db(level[bed] * LEVELS[bed])
		if not player.playing: player.play(randf() * 2.0)
	_wait -= dt
	if _wait > 0.0: return
	_wait = 0.2
	var stopped: bool = main.rides.bus_state(main.world.time)[1] >= 0
	for engine in _engines:
		var node: Node3D = engine[0]
		var p: AudioStreamPlayer3D = engine[1]
		var near: bool = node.global_position.distance_squared_to(cam) < ENGINE_RANGE * ENGINE_RANGE
		p.pitch_scale = engine[2] * (0.7 if node == main.rides.bus and stopped else 1.0)
		if near and not p.playing: p.play(randf())
		elif not near and p.playing: p.stop()
	_player_engines()

# the cars that players are driving
func _player_engines() -> void:
	var bodies: Array = get_tree().get_nodes_in_group("player")
	for body in bodies:
		if body.ride:
			if not _driving.has(body):
				var p := _new_engine(-6.0)
				body.add_child(p)
				_driving[body] = [p, body.position]
				p.play()
			var entry: Array = _driving[body]
			var speed: float = Vector2(body.position.x - entry[1].x, body.position.z - entry[1].z).length() / 0.2
			entry[0].pitch_scale = lerpf(entry[0].pitch_scale, 0.8 + clampf(speed / 45.0, 0.0, 1.0) * 1.2, 0.5)
			entry[1] = body.position
		elif _driving.has(body):
			_driving[body][0].queue_free()
			_driving.erase(body)
	for body in _driving.keys():
		if not is_instance_valid(body): _driving.erase(body)
