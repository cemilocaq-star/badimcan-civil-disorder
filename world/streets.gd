extends RefCounted
# Street level: kerbs, drains, road signs, and the things that give each district its own look.
# Runs after the rest of the city is built, and only puts something down where the ground is
# still free, so it cannot block a door, a pavement route or a road. Same on every machine.
const L = preload("res://world/layout.gd")
const P = preload("res://world/palette.gd")

const STALL_CLOTH := [Color(0.75, 0.06, 0.05), Color(0.04, 0.25, 0.6), Color(0.05, 0.4, 0.15), Color(0.8, 0.5, 0.02), Color(0.4, 0.05, 0.35)]
const PRODUCE := [Color(0.9, 0.35, 0.02), Color(0.7, 0.03, 0.02), Color(0.16, 0.02, 0.22), Color(0.12, 0.35, 0.04), Color(0.85, 0.7, 0.05)]
const CARGO := [Color(0.5, 0.06, 0.03), Color(0.03, 0.18, 0.35), Color(0.05, 0.25, 0.14), Color(0.55, 0.35, 0.02), Color(0.35, 0.36, 0.38)]
const STEEL := Color(0.28, 0.3, 0.33)
const WOOD := Color(0.55, 0.36, 0.2)
const STONE := Color(0.62, 0.6, 0.56)

var city
var rng := RandomNumberGenerator.new()
var taken: Array[Rect2] = []   # ground something already stands on
var keep: Array[Rect2] = []    # ground that has to stay open
var counts := {}               # what was placed, for checking

func build(c) -> void:
	city = c
	rng.seed = L.SEED + 3
	_survey()
	_kerbs()
	_road_signs()
	_square()
	_bazaar()
	_neon()
	_downtown()
	_industry()
	_old_town()
	_slabs()
	_commercial()
	_park()
	_seafront()
	_car_parks()

# ------------------------------------------------------------------ what is in the way

func _survey() -> void:
	for cell in city.cells.values():
		for shape: CollisionShape3D in cell.body.get_children():
			var s: Shape3D = shape.shape
			var half := Vector3.ZERO
			if s is BoxShape3D: half = s.size / 2.0
			elif s is CylinderShape3D: half = Vector3(s.radius, s.height / 2.0, s.radius)
			else: continue
			var b: Basis = shape.transform.basis
			var reach := b.x.abs() * half.x + b.y.abs() * half.y + b.z.abs() * half.z
			# floors and the ground itself are not in the way
			if shape.position.y - reach.y > 3.0 or shape.position.y + reach.y < 0.35: continue
			taken.append(Rect2(shape.position.x - reach.x, shape.position.z - reach.z, reach.x * 2, reach.z * 2))
	# models with no collision still must not overlap
	for key in city._props:
		for t: Transform3D in city._props[key]:
			taken.append(Rect2(t.origin.x - 0.7, t.origin.z - 0.7, 1.4, 1.4))
	var people = load("res://npc/population.gd")
	for loop in people.LOOPS:
		var w: float = loop[2] - loop[0]
		var h: float = loop[3] - loop[1]
		keep.append(Rect2(loop[0] - 1.2, loop[1] - 1.2, w + 2.4, 2.4))
		keep.append(Rect2(loop[0] - 1.2, loop[3] - 1.2, w + 2.4, 2.4))
		keep.append(Rect2(loop[0] - 1.2, loop[1], 2.4, h))
		keep.append(Rect2(loop[2] - 1.2, loop[1], 2.4, h))
	for spot in people.SPOTS: keep.append(Rect2(spot[0] - 3.5, spot[1] - 3.5, 7, 7))
	for p in L.SPAWNS: keep.append(Rect2(p.x - 6, p.z - 6, 12, 12))
	# cars are added after this, so hold their places
	for p in load("res://city.gd").CAR_SPOTS: keep.append(Rect2(p.x - 3.5, p.z - 4.0, 7, 8))
	# doors, and the pavement townsfolk arrive along
	for e in L.ENTERABLE:
		keep.append(Rect2(e.x - e.w / 2 - 1.5, e.z - e.d / 2 - 1.5, e.w + 3, e.d + 3))
		var front: float = e.z + (e.d / 2.0 if e.face == 0 else -e.d / 2.0 - 5.0)
		keep.append(Rect2(e.x - e.w / 2 - 13, front, e.w + 26, 5.0))
	keep.append_array([
		Rect2(-18, -58, 22, 22), Rect2(12, 36, 22, 22),                 # from the bus to a shop
		Rect2(-44, -120, 88, 46),                                       # factory yard machines
		Rect2(-115, -39, 40, 80),                                       # houses with garages
		Rect2(64, -46, 46, 74),                                         # rides
		Rect2(-266, -441, 82, 12), Rect2(244, -441, 92, 12),            # highway ramps
		L.CANAL.grow(3.0), L.RAMP.grow(3.0),
	])

func _free(r: Rect2) -> bool:
	for road in L.ROADS:
		# the road and its pavement
		if L.road_rect(road).grow(3.2).intersects(r): return false
	for k in keep:
		if k.intersects(r): return false
	for t in taken:
		if t.intersects(r): return false
	return true

# tries random places in an area until `want` of them have room, calling make(position)
func _scatter(area: Rect2, size: Vector2, want: int, what: String, make: Callable) -> void:
	var made := 0
	for attempt in want * 40:
		if made >= want: break
		var at := Vector2(rng.randf_range(area.position.x, area.end.x - size.x), rng.randf_range(area.position.y, area.end.y - size.y))
		var r := Rect2(at, size)
		if not _free(r): continue
		taken.append(r.grow(0.8))
		make.call(Vector3(r.get_center().x, 0, r.get_center().y))
		made += 1
	counts[what] = counts.get(what, 0) + made

# fills an area row by row, wherever there is room; for markets, which are laid out
func _rows(area: Rect2, size: Vector2, step: Vector2, what: String, make: Callable) -> void:
	var made := 0
	var z := area.position.y
	while z + size.y <= area.end.y:
		var x := area.position.x
		while x + size.x <= area.end.x:
			var r := Rect2(Vector2(x, z), size)
			if _free(r):
				taken.append(r.grow(0.5))
				make.call(Vector3(r.get_center().x, 0, r.get_center().y))
				made += 1
			x += step.x
		z += step.y
	counts[what] = counts.get(what, 0) + made

# a raised lawn with trees and a bench, to break up bare paving
func _pocket_park(at: Vector3) -> void:
	_box("trim", at + Vector3(0, 0.07, 0), Vector3(9.4, 0.14, 7.4), STONE)
	_box("lawn", at + Vector3(0, 0.1, 0), Vector3(9.0, 0.16, 7.0), Color(0.8, 0.9, 0.75))
	for x in [-2.8, 2.8]:
		city.prop("tree", at + Vector3(x + rng.randf_range(-0.5, 0.5), 0.15, rng.randf_range(-1.5, 1.5)), rng.randf() * TAU, rng.randf_range(0.7, 1.0))
	for k in 6:
		city.prop("flowers" if k < 4 else "bush", at + Vector3(rng.randf_range(-4.0, 4.0), 0.17, rng.randf_range(-3.0, 3.0)), rng.randf() * TAU, rng.randf_range(0.8, 1.4))
	_box("wood", at + Vector3(0, 0.62, 2.9), Vector3(2.4, 0.1, 0.55), WOOD)
	_box("wood", at + Vector3(0, 0.98, 3.18), Vector3(2.4, 0.45, 0.08), WOOD)
	for x in [-1.0, 1.0]: _bit("metal", at + Vector3(x, 0.38, 2.9), Vector3(0.08, 0.44, 0.5), STEEL)

# ------------------------------------------------------------------ small helpers

func _box(mat: String, at: Vector3, size: Vector3, color: Color, solid := false, yaw := 0.0) -> void:
	city.box(mat, at, size, color, solid, yaw)

# small things are only drawn near the camera
func _bit(mat: String, at: Vector3, size: Vector3, color: Color, yaw := 0.0) -> void:
	city.box(mat, at, size, color, false, yaw, true)

func _tube(mat: String, base: Vector3, r: float, h: float, color: Color, detail := true, top := -1.0) -> void:
	city.cell_at(base.x, base.z)["near" if detail else "main"].cylinder(P.get_mat(mat), base, r, h, color, 8, top)

func _ball(mat: String, base: Vector3, rx: float, ry: float, color: Color, detail := true) -> void:
	city.cell_at(base.x, base.z)["near" if detail else "main"].dome(P.get_mat(mat), base, rx, ry, color, 6, 2)

func _pole(at: Vector3, h: float, r := 0.07) -> void:
	_tube("metal", at, r, h, STEEL, false)

# ------------------------------------------------------------------ roads

func _crossed(p: Vector2, own: Array) -> bool:
	for road in L.ROADS:
		if road != own and L.road_rect(road).grow(3.2).has_point(p): return true
	return false

func _kerbs() -> void:
	for road in L.ROADS:
		var flat: bool = road[1] == road[3]
		var from: float = road[0] if flat else road[1]
		var to: float = road[2] if flat else road[3]
		var line: float = road[1] if flat else road[0]
		var half: float = road[4] / 2.0
		for side in [-1.0, 1.0]:
			var off: float = line + side * (half + 0.09)
			var at := from
			var n := 0
			while at < to - 0.5:
				var length := minf(6.0, to - at)
				var mid := at + length / 2.0
				var pos := Vector3(mid, 0.06, off) if flat else Vector3(off, 0.06, mid)
				at += length
				n += 1
				if _crossed(Vector2(pos.x, pos.z), road) or L.CANAL.has_point(Vector2(pos.x, pos.z)): continue
				var size := Vector3(length - 0.06, 0.12, 0.18) if flat else Vector3(0.18, 0.12, length - 0.06)
				_bit("trim", pos, size, Color(0.72, 0.71, 0.68))
				var inward := Vector3(0, 0, -side) if flat else Vector3(-side, 0, 0)
				if n % 4 == 1:
					# a drain grate in the gutter
					var grate := Vector3(pos.x, 0.012, pos.z) + inward * 0.35
					_bit("metal", grate, Vector3(0.8, 0.02, 0.4) if flat else Vector3(0.4, 0.02, 0.8), Color(0.08, 0.08, 0.09))
					for k in [-0.22, 0.0, 0.22]:
						_bit("metal", grate + (Vector3(k, 0.014, 0) if flat else Vector3(0, 0.014, k)),
							Vector3(0.05, 0.01, 0.38) if flat else Vector3(0.38, 0.01, 0.05), STEEL)
				if side > 0 and n % 7 == 3:
					_tube("metal", Vector3(pos.x, 0.002, pos.z) + inward * (half * 0.55), 0.42, 0.016, Color(0.16, 0.15, 0.14))

func _road_signs() -> void:
	var i := 0
	for h in L.ROADS:
		if h[1] != h[3]: continue
		for v in L.ROADS:
			if v[0] != v[2] or v[0] < h[0] or v[0] > h[2] or h[1] < v[1] - 1 or h[1] > v[3] + 1: continue
			i += 1
			for corner in [Vector2(-1, 1), Vector2(1, -1)]:
				var at := Vector3(v[0] + corner.x * (v[4] / 2.0 + 0.5), 0, h[1] + corner.y * (h[4] / 2.0 + 5.5))
				var clear := true
				for road in L.ROADS:
					if L.road_rect(road).has_point(Vector2(at.x, at.z)): clear = false
				if not clear or L.CANAL.grow(1.0).has_point(Vector2(at.x, at.z)): continue
				_pole(at, 2.7, 0.05)
				var face := 0.0 if corner.y > 0 else PI
				var front := Vector3(0, 0, 0.05 * corner.y)
				match (i + int(corner.x > 0)) % 3:
					0:   # pedestrian crossing
						_bit("gloss", at + Vector3(0, 2.35, 0), Vector3(0.62, 0.62, 0.05), Color(0.02, 0.15, 0.6))
						_bit("glow", at + Vector3(0, 2.33, 0) + front * 0.7, Vector3(0.34, 0.34, 0.02), Color(0.92, 0.92, 0.9))
						_bit("glow", at + Vector3(0, 2.33, 0) + front, Vector3(0.09, 0.22, 0.02), Color(0.03, 0.03, 0.03))
					1:   # speed limit
						_bit("gloss", at + Vector3(0, 2.35, 0), Vector3(0.66, 0.66, 0.05), Color(0.7, 0.03, 0.02))
						_bit("glow", at + Vector3(0, 2.35, 0) + front * 0.7, Vector3(0.5, 0.5, 0.02), Color(0.92, 0.92, 0.9))
						city._label("40" if h[4] < 9 else "60", at + Vector3(0, 2.35, 0) + front * 1.4, face, 0.34, Color(0.05, 0.05, 0.05))
					2:   # the name of the place
						_bit("gloss", at + Vector3(0, 2.55, 0), Vector3(1.9, 0.38, 0.05), Color(0.015, 0.22, 0.1))
						city._label(L.district_at(at), at + Vector3(0, 2.55, 0) + front * 0.8, face, 0.2, Color(0.95, 0.95, 0.9))
	counts["junctions"] = i

# ------------------------------------------------------------------ the central square

func _square() -> void:
	# flags along the north and south edges
	for x in [-34.0, -28.0, 28.0, 34.0]:
		for z in [-35.5, 35.0]:
			if not _free_here(Vector2(x, z), 0.6): continue
			_pole(Vector3(x, 0, z), 6.0)
			_box("cloth", Vector3(x + 0.75, 5.45, z), Vector3(1.4, 0.85, 0.04), STALL_CLOTH[int(absf(x + z)) % STALL_CLOTH.size()])
	# a monument to the city's vegetable
	var at := Vector3(30.0, 0, -29.0)
	_box("trim", at + Vector3(0, 0.35, 0), Vector3(3.2, 0.7, 3.2), STONE, true)
	_box("trim", at + Vector3(0, 1.1, 0), Vector3(2.0, 0.8, 2.0), Color(0.72, 0.7, 0.66), true)
	_tube("gloss", at + Vector3(0, 1.5, 0), 0.5, 0.9, Color(0.16, 0.02, 0.22), false, 0.9)
	_tube("gloss", at + Vector3(0, 2.4, 0), 0.9, 1.1, Color(0.16, 0.02, 0.22), false, 0.55)
	_ball("gloss", at + Vector3(0, 3.5, 0), 0.55, 0.55, Color(0.16, 0.02, 0.22), false)
	_tube("gloss", at + Vector3(0, 3.9, 0), 0.45, 0.25, Color(0.08, 0.3, 0.04), false, 0.2)
	_tube("gloss", at + Vector3(0.05, 4.15, 0), 0.08, 0.4, Color(0.08, 0.3, 0.04), false)
	city._label("BADIMCAN", at + Vector3(0, 1.1, 1.02), 0.0, 0.42, Color(0.15, 0.1, 0.05))
	taken.append(Rect2(at.x - 2, at.z - 2, 4, 4))
	counts["monument"] = 1

# free of solid things, ignoring the keep-open areas (for the few hand placed objects)
func _free_here(p: Vector2, r: float) -> bool:
	var area := Rect2(p - Vector2(r, r), Vector2(r, r) * 2)
	return not taken.any(func(t): return t.intersects(area))

# ------------------------------------------------------------------ bazaar

func _stall(at: Vector3) -> void:
	var cloth: Color = STALL_CLOTH[rng.randi() % STALL_CLOTH.size()]
	_box("wood", at + Vector3(0, 0.5, 0), Vector3(2.6, 1.0, 1.1), WOOD, true)
	for x in [-1.35, 1.35]:
		for z in [-0.7, 0.7]:
			_pole(at + Vector3(x, 0, z), 2.35, 0.045)
	# a striped canopy
	for k in 6:
		_box("cloth", at + Vector3(-1.25 + k * 0.5, 2.42, 0), Vector3(0.5, 0.09, 1.9), cloth if k % 2 == 0 else Color(0.9, 0.88, 0.8))
		_bit("cloth", at + Vector3(-1.25 + k * 0.5, 2.26, 0.95), Vector3(0.44, 0.24, 0.04), cloth if k % 2 == 0 else Color(0.9, 0.88, 0.8))
	# goods in trays
	for tray in 3:
		var colour: Color = PRODUCE[(rng.randi() + tray) % PRODUCE.size()]
		var centre := at + Vector3(-0.85 + tray * 0.85, 1.04, 0)
		_bit("wood", centre, Vector3(0.75, 0.08, 0.9), Color(0.35, 0.22, 0.12))
		for i in 3:
			for j in 3:
				_ball("gloss", centre + Vector3(-0.22 + i * 0.22, 0.03, -0.27 + j * 0.27), 0.1, 0.12, colour)
	_crates(at + Vector3(1.9, 0, -0.2), 2)

func _crates(at: Vector3, high: int) -> void:
	for k in high:
		var yaw := rng.randf_range(-0.3, 0.3)
		_box("wood", at + Vector3(0, 0.22 + k * 0.45, 0), Vector3(0.7, 0.44, 0.6), WOOD.darkened(rng.randf() * 0.3), k == 0, yaw)
		_bit("wood", at + Vector3(0, 0.45 + k * 0.45, 0), Vector3(0.74, 0.04, 0.64), Color(0.3, 0.2, 0.1), yaw)

func _bazaar() -> void:
	var size := Vector2(5.0, 2.6)
	_rows(Rect2(-52, -207, 104, 40), size, Vector2(7.0, 7.5), "stalls", _stall)
	_rows(Rect2(-52, -172, 20, 38), size, Vector2(7.0, 7.5), "stalls", _stall)
	_rows(Rect2(32, -172, 20, 38), size, Vector2(7.0, 7.5), "stalls", _stall)
	_scatter(Rect2(-53, -207, 106, 72), Vector2(1.4, 1.4), 26, "crates", func(at): _crates(at, 1 + rng.randi() % 3))
	_scatter(Rect2(-53, -207, 106, 72), Vector2(1.6, 1.6), 14, "pot groups", _pots)
	_scatter(Rect2(-53, -207, 106, 72), Vector2(5.4, 1.0), 6, "carpet racks", _carpets)

# ------------------------------------------------------------------ neon quarter

func _neon_post(at: Vector3) -> void:
	var colours := [Color(1.0, 0.05, 0.55), Color(0.05, 0.85, 1.0), Color(0.55, 1.0, 0.1), Color(1.0, 0.55, 0.02), Color(0.65, 0.2, 1.0)]
	var glow: Color = colours[rng.randi() % colours.size()]
	var text: String = ["OYUN", "24/7", "DOLMA", "KARAOKE", "BOULİNQ", "NEON", "ÇAY"][rng.randi() % 7]
	_pole(at, 5.2, 0.09)
	_box("metal", at + Vector3(0, 4.2, 0), Vector3(1.9, 1.0, 0.22), Color(0.04, 0.03, 0.08))
	for y in [4.74, 3.66]:
		_box("glow", at + Vector3(0, y, 0), Vector3(2.0, 0.09, 0.28), glow)
	for x in [-0.98, 0.98]:
		_box("glow", at + Vector3(x, 4.2, 0), Vector3(0.09, 1.16, 0.28), glow)
	for side in [1.0, -1.0]:
		city._label(text, at + Vector3(0, 4.2, 0.125 * side), 0.0 if side > 0 else PI, 0.42, glow)

func _vending(at: Vector3) -> void:
	var body: Color = STALL_CLOTH[rng.randi() % STALL_CLOTH.size()]
	_box("gloss", at + Vector3(0, 1.0, 0), Vector3(1.1, 2.0, 0.8), body, true)
	_bit("glow", at + Vector3(-0.15, 1.15, 0.41), Vector3(0.7, 1.3, 0.02), Color(0.5, 0.75, 0.85))
	for row in 4:
		for col in 3:
			_bit("gloss", at + Vector3(-0.35 + col * 0.2, 0.75 + row * 0.3, 0.43), Vector3(0.1, 0.18, 0.04), PRODUCE[(row + col) % PRODUCE.size()])
	_bit("metal", at + Vector3(0.38, 1.1, 0.41), Vector3(0.18, 0.5, 0.03), STEEL)
	_bit("metal", at + Vector3(-0.15, 0.3, 0.41), Vector3(0.6, 0.18, 0.03), Color(0.03, 0.03, 0.03))

# two poles with a sagging line of bulbs between them
func _lights_string(at: Vector3) -> void:
	for x in [-3.5, 3.5]: _pole(at + Vector3(x, 0, 0), 3.8, 0.05)
	for i in 15:
		var t := float(i) / 14.0
		var p := at + Vector3(-3.5 + t * 7.0, 3.75 - sin(t * PI) * 0.55, 0)
		_bit("metal", p + Vector3(0.25, 0.05, 0), Vector3(0.52, 0.015, 0.015), Color(0.05, 0.05, 0.05))
		_bit("glow", p, Vector3(0.11, 0.15, 0.11), [Color(1, 0.8, 0.3), Color(1, 0.3, 0.4), Color(0.4, 0.9, 1)][i % 3])

func _neon() -> void:
	var area := Rect2(-53, -292, 106, 72)
	# strings of bulbs over a night market, signs around it
	_rows(Rect2(-48, -284, 96, 56), Vector2(8.0, 1.0), Vector2(11.0, 14.0), "light strings", _lights_string)
	_rows(Rect2(-46, -280, 92, 50), Vector2(5.0, 2.6), Vector2(9.0, 14.0), "night stalls", _stall)
	_scatter(area, Vector2(2.6, 1.4), 26, "neon signs", _neon_post)
	_scatter(area, Vector2(1.5, 1.2), 10, "vending machines", _vending)

# ------------------------------------------------------------------ downtown towers

func _planter(at: Vector3) -> void:
	_box("trim", at + Vector3(0, 0.25, 0), Vector3(3.6, 0.5, 3.6), STONE, true)
	_bit("cloth", at + Vector3(0, 0.52, 0), Vector3(3.2, 0.06, 3.2), Color(0.1, 0.28, 0.05))
	city.prop("tree", at + Vector3(0, 0.5, 0), rng.randf() * TAU, rng.randf_range(0.65, 0.85), false)
	for k in 5:
		city.prop("flowers", at + Vector3(rng.randf_range(-1.3, 1.3), 0.52, rng.randf_range(-1.3, 1.3)), rng.randf() * TAU, 1.4)
	for x in [-2.2, 2.2]:
		_box("wood", at + Vector3(x, 0.45, 0), Vector3(0.5, 0.09, 2.6), WOOD)
		for z in [-1.0, 1.0]: _bit("metal", at + Vector3(x, 0.21, z), Vector3(0.4, 0.42, 0.08), STEEL)

func _kiosk(at: Vector3) -> void:
	var colour: Color = CARGO[rng.randi() % CARGO.size()]
	_box("gloss", at + Vector3(0, 1.35, 0), Vector3(2.8, 2.7, 2.2), colour, true)
	_box("metal", at + Vector3(0, 2.8, 0.2), Vector3(3.4, 0.16, 3.0), STEEL)
	_bit("glass", at + Vector3(0, 1.55, 1.11), Vector3(2.0, 1.1, 0.03), Color.WHITE)
	_bit("wood", at + Vector3(0, 0.98, 1.25), Vector3(2.2, 0.1, 0.35), WOOD)
	var text: String = ["QƏHVƏ", "QƏZET", "DONDURMA", "BİLET", "SU"][rng.randi() % 5]
	_box("glow", at + Vector3(0, 2.38, 1.13), Vector3(2.2, 0.4, 0.04), Color(0.95, 0.9, 0.7))
	city._label(text, at + Vector3(0, 2.38, 1.18), 0.0, 0.3, Color(0.1, 0.08, 0.05))

func _sculpture(at: Vector3) -> void:
	_box("trim", at + Vector3(0, 0.15, 0), Vector3(4.0, 0.3, 4.0), STONE, true)
	var gold := Color(0.85, 0.6, 0.1)
	for k in 5:
		_box("metal", at + Vector3(0, 0.75 + k * 0.85, 0), Vector3(1.6 - k * 0.22, 0.7, 1.6 - k * 0.22), gold if k % 2 == 0 else STEEL, k == 0, k * 0.4)
	_ball("metal", at + Vector3(0, 4.65, 0), 0.5, 0.8, gold, false)

func _bike_rack(at: Vector3) -> void:
	for k in 4:
		var x := -1.2 + k * 0.8
		for z in [-0.35, 0.35]: _bit("metal", at + Vector3(x, 0.4, z), Vector3(0.05, 0.8, 0.05), STEEL)
		_bit("metal", at + Vector3(x, 0.8, 0), Vector3(0.05, 0.05, 0.75), STEEL)

func _flags(at: Vector3) -> void:
	for k in 3:
		_pole(at + Vector3((k - 1) * 1.6, 0, 0), 8.0, 0.08)
		_box("cloth", at + Vector3((k - 1) * 1.6 + 0.65, 7.35, 0), Vector3(1.2, 1.0, 0.04), STALL_CLOTH[(k * 2) % STALL_CLOTH.size()])

func _downtown() -> void:
	for area in [Rect2(66, -294, 108, 243), Rect2(236, -294, 78, 243)]:
		_scatter(area, Vector2(2.4, 2.4), 2, "sculptures", func(at): _sculpture(at))
		_scatter(area, Vector2(9.4, 7.4), 10, "pocket parks", _pocket_park)
		_scatter(area, Vector2(5.0, 5.0), 16, "planters", _planter)
		_scatter(area, Vector2(3.6, 3.4), 6, "kiosks", _kiosk)
		_scatter(area, Vector2(5.0, 1.2), 4, "flag groups", _flags)
		_scatter(area, Vector2(3.4, 1.2), 8, "bike racks", _bike_rack)

# ------------------------------------------------------------------ industry

# a shipping container, with the ribs on its long sides
func _container(at: Vector3) -> void:
	var high := 1 + int(rng.randf() < 0.4)
	for level in high:
		var colour: Color = CARGO[rng.randi() % CARGO.size()]
		var mid := at + Vector3(0, 1.3 + level * 2.62, 0)
		_box("metal", mid, Vector3(6.0, 2.6, 2.4), colour, true)
		for k in 11:
			for z in [-1.22, 1.22]:
				_bit("metal", mid + Vector3(-2.6 + k * 0.52, 0, z), Vector3(0.14, 2.4, 0.05), colour.darkened(0.25))
		for z in [-0.55, 0.55]:
			_bit("metal", mid + Vector3(3.02, 0, z), Vector3(0.06, 2.3, 0.06), STEEL)

func _barrels(at: Vector3) -> void:
	var colour: Color = CARGO[rng.randi() % CARGO.size()]
	for p in [Vector3(-0.5, 0, -0.35), Vector3(0.5, 0, -0.3), Vector3(0, 0, 0.45)]:
		_tube("metal", at + p, 0.42, 1.15, colour, false)
		for y in [0.3, 0.8]: _tube("metal", at + p + Vector3(0, y, 0), 0.44, 0.05, colour.darkened(0.4))
	city._solid(at + Vector3(0, 0.6, 0), Vector3(1.6, 1.2, 1.5))

func _pallets(at: Vector3) -> void:
	for k in 3 + rng.randi() % 4:
		var yaw := rng.randf_range(-0.15, 0.15)
		_box("wood", at + Vector3(0, 0.1 + k * 0.17, 0), Vector3(1.4, 0.05, 1.2), WOOD, false, yaw)
		for x in [-0.6, 0.0, 0.6]: _bit("wood", at + Vector3(x, 0.04 + k * 0.17, 0), Vector3(0.14, 0.08, 1.2), WOOD.darkened(0.2), yaw)
	city._solid(at + Vector3(0, 0.4, 0), Vector3(1.4, 0.8, 1.2))

func _chimney(at: Vector3) -> void:
	for k in 9:
		_tube("trim", at + Vector3(0, k * 2.6, 0), 1.35 - k * 0.07, 2.6,
			Color(0.75, 0.1, 0.07) if k >= 6 and k % 2 == 0 else Color(0.62, 0.36, 0.28), false, 1.35 - (k + 1) * 0.07)
	_tube("metal", at + Vector3(0, 23.4, 0), 0.8, 0.5, Color(0.1, 0.1, 0.1), false)
	city._solid(at + Vector3(0, 4, 0), Vector3(2.4, 8, 2.4))

# a run of pipes on trestles
func _pipe_rack(at: Vector3) -> void:
	for x in [-5.0, 0.0, 5.0]:
		for z in [-0.9, 0.9]:
			_box("metal", at + Vector3(x, 1.5, z), Vector3(0.18, 3.0, 0.18), STEEL, true)
		_box("metal", at + Vector3(x, 3.0, 0), Vector3(0.2, 0.16, 2.2), STEEL)
	for k in 3:
		_box("gloss", at + Vector3(0, 3.28, -0.65 + k * 0.65), Vector3(11.0, 0.38, 0.38), CARGO[(k * 2 + 1) % CARGO.size()])

func _floodlight(at: Vector3) -> void:
	_pole(at, 9.0, 0.12)
	_box("metal", at + Vector3(0, 9.1, 0), Vector3(1.6, 0.5, 0.3), STEEL)
	for x in [-0.5, 0.0, 0.5]: _box("glow", at + Vector3(x, 9.1, 0.17), Vector3(0.38, 0.34, 0.02), Color(1.0, 0.95, 0.75))

func _industry() -> void:
	for area in [Rect2(-54, -126, 108, 75), Rect2(70, -432, 390, 122)]:
		var big: bool = area.size.x > 200
		_scatter(area, Vector2(2.8, 2.8), 5 if big else 1, "chimneys", _chimney)
		_scatter(area, Vector2(11.6, 2.6), 10 if big else 2, "pipe racks", _pipe_rack)
		_scatter(area, Vector2(7.0, 3.4), 30 if big else 6, "containers", _container)
		_scatter(area, Vector2(2.0, 2.0), 36 if big else 8, "barrel groups", _barrels)
		_scatter(area, Vector2(1.8, 1.6), 24 if big else 6, "pallet stacks", _pallets)
		_scatter(area, Vector2(2.0, 1.0), 10 if big else 3, "floodlights", _floodlight)

# ------------------------------------------------------------------ old town

func _pots(at: Vector3) -> void:
	for p in [Vector3(-0.4, 0, 0), Vector3(0.35, 0, 0.2), Vector3(0.1, 0, -0.4)]:
		var s := rng.randf_range(0.7, 1.2)
		var clay := Color(0.55, 0.22, 0.09).darkened(rng.randf() * 0.3)
		_tube("trim", at + p, 0.18 * s, 0.38 * s, clay, true, 0.34 * s)
		_tube("trim", at + p + Vector3(0, 0.38 * s, 0), 0.34 * s, 0.26 * s, clay, true, 0.16 * s)
		_tube("trim", at + p + Vector3(0, 0.64 * s, 0), 0.16 * s, 0.12 * s, clay, true, 0.2 * s)

# carpets hung out for sale
func _carpets(at: Vector3) -> void:
	for x in [-2.4, 2.4]: _pole(at + Vector3(x, 0, 0), 2.6, 0.06)
	_bit("wood", at + Vector3(0, 2.55, 0), Vector3(4.9, 0.08, 0.08), WOOD)
	for k in 3:
		var base: Color = [Color(0.45, 0.03, 0.03), Color(0.05, 0.08, 0.3), Color(0.35, 0.1, 0.02)][(k + rng.randi()) % 3]
		var mid := at + Vector3(-1.55 + k * 1.55, 1.55, 0)
		_box("cloth", mid, Vector3(1.3, 1.9, 0.05), base)
		for z in [-0.035, 0.035]:
			_bit("cloth", mid + Vector3(0, 0, z), Vector3(0.9, 1.45, 0.012), Color(0.8, 0.62, 0.3))
			_bit("cloth", mid + Vector3(0, 0, z * 1.4), Vector3(0.66, 1.15, 0.012), base.darkened(0.15))
			_bit("cloth", mid + Vector3(0, 0, z * 1.8), Vector3(0.28, 0.5, 0.012), Color(0.85, 0.75, 0.5))

func _laundry(at: Vector3) -> void:
	for x in [-2.8, 2.8]: _pole(at + Vector3(x, 0, 0), 2.4, 0.045)
	_bit("metal", at + Vector3(0, 2.33, 0), Vector3(5.6, 0.015, 0.015), Color(0.1, 0.1, 0.1))
	var x := -2.3
	while x < 2.1:
		var w := rng.randf_range(0.4, 0.9)
		var h := rng.randf_range(0.45, 1.0)
		var colour := Color.from_hsv(rng.randf(), rng.randf_range(0.1, 0.75), rng.randf_range(0.55, 0.9))
		_bit("cloth", at + Vector3(x + w / 2, 2.31 - h / 2, 0), Vector3(w, h, 0.025), colour)
		x += w + 0.16

func _lantern(at: Vector3) -> void:
	_pole(at, 3.0, 0.06)
	_box("metal", at + Vector3(0, 3.05, 0), Vector3(0.42, 0.08, 0.42), Color(0.08, 0.06, 0.04))
	_box("glow", at + Vector3(0, 3.3, 0), Vector3(0.3, 0.42, 0.3), Color(1.0, 0.75, 0.35))
	_box("metal", at + Vector3(0, 3.57, 0), Vector3(0.46, 0.1, 0.46), Color(0.08, 0.06, 0.04))

func _well(at: Vector3) -> void:
	_tube("trim", at, 1.05, 0.9, STONE, false)
	_tube("metal", at + Vector3(0, 0.9, 0), 0.8, 0.02, Color(0.02, 0.05, 0.08))
	for x in [-0.95, 0.95]: _box("wood", at + Vector3(x, 1.5, 0), Vector3(0.14, 1.4, 0.14), WOOD)
	_box("tiles", at + Vector3(0, 2.35, 0), Vector3(2.7, 0.18, 1.6), Color(0.62, 0.22, 0.12))
	_box("wood", at + Vector3(0, 1.85, 0), Vector3(2.0, 0.1, 0.1), WOOD)
	city._solid(at + Vector3(0, 0.5, 0), Vector3(2.0, 1.0, 2.0))

func _old_town() -> void:
	var area := Rect2(-292, -292, 224, 238)
	_scatter(area, Vector2(2.4, 2.4), 4, "wells", _well)
	_scatter(area, Vector2(5.4, 1.0), 18, "carpet racks", _carpets)
	_scatter(area, Vector2(6.2, 0.8), 22, "laundry lines", _laundry)
	_scatter(area, Vector2(1.6, 1.6), 45, "pot groups", _pots)
	_scatter(area, Vector2(1.0, 1.0), 30, "lanterns", _lantern)

# ------------------------------------------------------------------ apartment slabs

func _playground(at: Vector3) -> void:
	_box("cloth", at + Vector3(0, 0.015, 0), Vector3(9.0, 0.03, 6.0), Color(0.62, 0.16, 0.08))
	# swings
	for x in [-4.0, -1.0]:
		for z in [-0.7, 0.7]: _box("metal", at + Vector3(x, 1.25, z), Vector3(0.12, 2.5, 0.12), Color(0.05, 0.3, 0.6), true)
	_box("metal", at + Vector3(-2.5, 2.52, 0), Vector3(3.2, 0.12, 0.12), Color(0.05, 0.3, 0.6))
	for x in [-3.2, -1.8]:
		for dx in [-0.28, 0.28]: _bit("metal", at + Vector3(x + dx, 1.5, 0), Vector3(0.025, 2.0, 0.025), STEEL)
		_box("wood", at + Vector3(x, 0.52, 0), Vector3(0.7, 0.06, 0.35), Color(0.75, 0.5, 0.02))
	# a slide
	_box("metal", at + Vector3(1.2, 0.8, -1.2), Vector3(0.9, 1.6, 0.1), STEEL, true)
	for k in 5: _bit("metal", at + Vector3(1.2, 0.25 + k * 0.3, -1.4 - (4 - k) * 0.12), Vector3(0.9, 0.06, 0.2), STEEL)
	_box("gloss", at + Vector3(1.2, 1.6, -0.65), Vector3(1.0, 0.1, 1.0), Color(0.75, 0.05, 0.03))
	for k in 6: _box("gloss", at + Vector3(1.2, 1.45 - k * 0.25, -0.05 + k * 0.38), Vector3(0.9, 0.08, 0.5), Color(0.75, 0.5, 0.02))
	# a sandpit
	for side in [-1.0, 1.0]:
		_box("wood", at + Vector3(3.2, 0.12, side * 1.2), Vector3(2.4, 0.24, 0.16), WOOD)
		_box("wood", at + Vector3(3.2 + side * 1.2, 0.12, 0), Vector3(0.16, 0.24, 2.4), WOOD)
	_box("cloth", at + Vector3(3.2, 0.06, 0), Vector3(2.3, 0.08, 2.3), Color(0.82, 0.68, 0.38))

func _garages(at: Vector3) -> void:
	for k in 4:
		var mid := at + Vector3(-4.8 + k * 3.2, 1.25, 0)
		var colour: Color = CARGO[rng.randi() % CARGO.size()]
		_box("metal", mid, Vector3(3.1, 2.5, 5.4), colour.darkened(0.15), true)
		_box("metal", mid + Vector3(0, 1.32, 0.1), Vector3(3.2, 0.12, 5.8), STEEL)
		for i in 9: _bit("metal", mid + Vector3(0, -1.05 + i * 0.24, 2.72), Vector3(2.5, 0.16, 0.04), colour)
		_bit("metal", mid + Vector3(0, -0.5, 2.76), Vector3(0.3, 0.06, 0.04), Color(0.05, 0.05, 0.05))

func _dumpster(at: Vector3) -> void:
	_box("metal", at + Vector3(0, 0.65, 0), Vector3(2.0, 1.1, 1.2), Color(0.04, 0.22, 0.1), true)
	_box("metal", at + Vector3(0, 1.27, -0.05), Vector3(2.1, 0.1, 1.34), Color(0.03, 0.14, 0.06))
	for x in [-0.75, 0.75]: _bit("metal", at + Vector3(x, 0.08, 0.5), Vector3(0.18, 0.16, 0.18), Color(0.03, 0.03, 0.03))

func _slabs() -> void:
	var area := Rect2(-396, -294, 92, 242)
	_scatter(area, Vector2(10.0, 6.4), 5, "playgrounds", _playground)
	_scatter(area, Vector2(13.0, 6.4), 5, "garage rows", _garages)
	_scatter(area, Vector2(6.2, 0.8), 12, "laundry lines", _laundry)
	_scatter(area, Vector2(2.6, 1.8), 14, "dumpsters", _dumpster)

# ------------------------------------------------------------------ commercial street

func _billboard(at: Vector3) -> void:
	var colour: Color = STALL_CLOTH[rng.randi() % STALL_CLOTH.size()]
	var text: String = ["BADBANK", "STONKS", "DOLMA KOLA", "ALO MOBİL", "XƏZƏR TUR", "BADIMCAN ÇİPSİ"][rng.randi() % 6]
	for x in [-2.0, 2.0]: _box("metal", at + Vector3(x, 2.0, 0), Vector3(0.22, 4.0, 0.22), STEEL, true)
	_box("metal", at + Vector3(0, 5.2, 0), Vector3(6.4, 2.7, 0.2), Color(0.05, 0.05, 0.06))
	for side in [1.0, -1.0]:
		_box("glow", at + Vector3(0, 5.2, 0.115 * side), Vector3(6.1, 2.4, 0.02), colour.lightened(0.12))
		_box("glow", at + Vector3(0, 4.35, 0.135 * side), Vector3(5.2, 0.28, 0.02), Color(0.95, 0.92, 0.82))
		city._label(text, at + Vector3(0, 5.35, 0.18 * side), 0.0 if side > 0 else PI, 0.72, Color(1, 1, 0.96))

func _sign_stand(at: Vector3) -> void:
	var yaw := rng.randf_range(-0.6, 0.6)
	_box("wood", at + Vector3(0, 0.55, 0), Vector3(0.9, 1.1, 0.1), WOOD, false, yaw)
	_bit("glow", at + Vector3(0, 0.62, 0) + Vector3(0, 0, 0.06).rotated(Vector3.UP, yaw), Vector3(0.74, 0.8, 0.02), Color(0.1, 0.12, 0.1), yaw)
	city._label(["ENDİRİM", "TƏZƏ", "AÇIQIQ", "-50%"][rng.randi() % 4], at + Vector3(0, 0.7, 0) + Vector3(0, 0, 0.085).rotated(Vector3.UP, yaw), yaw, 0.18, Color(0.95, 0.9, 0.6))

func _commercial() -> void:
	var area := Rect2(236, -40, 228, 80)
	_scatter(area, Vector2(9.4, 7.4), 4, "pocket parks", _pocket_park)
	_scatter(area, Vector2(7.0, 1.6), 6, "billboards", _billboard)
	_scatter(area, Vector2(3.6, 3.4), 5, "kiosks", _kiosk)
	_scatter(area, Vector2(2.6, 2.6), 16, "cafe tables", func(at): city.prop("cafeset", at, rng.randf() * TAU))
	_scatter(area, Vector2(1.2, 1.2), 14, "sign stands", _sign_stand)
	_scatter(area, Vector2(1.5, 1.2), 6, "vending machines", _vending)

# ------------------------------------------------------------------ amusement park

func _booth(at: Vector3) -> void:
	var colour: Color = STALL_CLOTH[rng.randi() % STALL_CLOTH.size()]
	_box("wood", at + Vector3(0, 0.55, 0), Vector3(2.8, 1.1, 2.2), colour, true)
	for x in [-1.3, 1.3]:
		for z in [-1.0, 1.0]: _pole(at + Vector3(x, 1.1, z), 1.5, 0.05)
	_tube("cloth", at + Vector3(0, 2.6, 0), 2.1, 1.1, colour, false, 0.06)
	_ball("gloss", at + Vector3(0, 3.7, 0), 0.18, 0.18, Color(0.9, 0.7, 0.05), false)
	# balloons on strings
	for k in 5:
		var p := at + Vector3(1.75, 2.5 + (k % 3) * 0.35, -0.6 + k * 0.3)
		_bit("metal", Vector3(p.x, (p.y + 1.1) / 2, p.z), Vector3(0.012, p.y - 1.1, 0.012), STEEL)
		_ball("gloss", p, 0.24, 0.34, Color.from_hsv(k * 0.19, 0.8, 0.9))
		_ball("gloss", p, 0.24, -0.26, Color.from_hsv(k * 0.19, 0.8, 0.9))

func _park() -> void:
	var area := Rect2(66, -39, 78, 78)
	_scatter(area, Vector2(4.2, 3.0), 9, "booths", _booth)
	_scatter(area, Vector2(1.5, 1.2), 3, "vending machines", _vending)

# ------------------------------------------------------------------ sea front

func _lifeguard(at: Vector3) -> void:
	for x in [-0.9, 0.9]:
		for z in [-0.9, 0.9]: _box("wood", at + Vector3(x, 0.9, z), Vector3(0.16, 1.8, 0.16), WOOD, true)
	_box("wood", at + Vector3(0, 1.85, 0), Vector3(2.4, 0.14, 2.4), WOOD)
	_box("gloss", at + Vector3(0, 2.55, -0.5), Vector3(2.0, 1.25, 1.2), Color(0.85, 0.85, 0.82))
	_bit("glass", at + Vector3(0, 2.65, 0.11), Vector3(1.5, 0.7, 0.02), Color.WHITE)
	_box("gloss", at + Vector3(0, 3.28, -0.3), Vector3(2.6, 0.12, 2.0), Color(0.75, 0.05, 0.03))
	_pole(at + Vector3(1.1, 1.9, 1.0), 2.4, 0.03)
	_box("cloth", at + Vector3(1.45, 4.0, 1.0), Vector3(0.7, 0.45, 0.03), Color(0.75, 0.05, 0.03))

func _hut(at: Vector3) -> void:
	var colour := Color.from_hsv(rng.randf(), 0.55, 0.85)
	_box("wood", at + Vector3(0, 1.2, 0), Vector3(2.2, 2.4, 2.0), colour, true)
	for k in 4: _bit("wood", at + Vector3(-0.82 + k * 0.55, 1.2, 1.015), Vector3(0.24, 2.4, 0.02), Color(0.92, 0.9, 0.84))
	_bit("wood", at + Vector3(0, 0.95, 1.03), Vector3(0.75, 1.8, 0.02), colour.darkened(0.35))
	for side in [-1.0, 1.0]:
		_box("wood", at + Vector3(side * 0.6, 2.72, 0), Vector3(1.35, 0.12, 2.3), Color(0.9, 0.88, 0.8), false, 0.0)
	_box("wood", at + Vector3(0, 2.9, 0), Vector3(0.5, 0.14, 2.3), colour.darkened(0.2))

func _net(at: Vector3) -> void:
	for x in [-4.0, 4.0]: _box("metal", at + Vector3(x, 1.25, 0), Vector3(0.12, 2.5, 0.12), STEEL, true)
	for y in [1.5, 1.75, 2.0, 2.25]: _bit("metal", at + Vector3(0, y, 0), Vector3(8.0, 0.015, 0.015), Color(0.8, 0.8, 0.8))
	for i in 27: _bit("metal", at + Vector3(-3.9 + i * 0.3, 1.88, 0), Vector3(0.012, 0.75, 0.012), Color(0.8, 0.8, 0.8))
	_box("cloth", at + Vector3(0, 2.34, 0), Vector3(8.0, 0.1, 0.03), Color(0.9, 0.9, 0.9))

# a wooden pier out over the water
func _pier(x: float) -> void:
	var z := 100.0
	while z < 176.0:
		_box("wood", Vector3(x, 0.08, z + 1.0), Vector3(5.0, 0.16, 1.94), WOOD.darkened(0.08 if int(z) % 4 == 0 else 0.0), true)
		for side in [-2.35, 2.35]:
			if int(z - 100) % 8 == 0:
				_box("wood", Vector3(x + side, -1.2, z + 1.0), Vector3(0.3, 2.6, 0.3), WOOD.darkened(0.35))
			if z > 118.0:
				_box("wood", Vector3(x + side, 0.65, z + 1.0), Vector3(0.12, 1.0, 0.12), WOOD.darkened(0.2))
				_box("wood", Vector3(x + side, 1.15, z + 1.0), Vector3(0.14, 0.1, 2.0), WOOD, true)
		z += 2.0
	for side in [-2.4, 0.0, 2.4]: _box("wood", Vector3(x + side, 0.65, 176.0), Vector3(0.12, 1.0, 0.12), WOOD.darkened(0.2))
	_box("wood", Vector3(x, 1.15, 176.0), Vector3(5.0, 0.1, 0.14), WOOD, true)
	for side in [-2.3, 2.3]: _lantern(Vector3(x + side, 0.16, 174.6))
	counts["pier"] = 1

func _seafront() -> void:
	var beach := Rect2(-440, 78, 880, 34)
	_pier(-100.0)
	taken.append(Rect2(-104, 96, 8, 20))
	_scatter(beach, Vector2(3.0, 3.0), 6, "lifeguard towers", _lifeguard)
	_scatter(beach, Vector2(3.0, 2.8), 22, "beach huts", _hut)
	_scatter(beach, Vector2(9.0, 5.0), 4, "volleyball nets", _net)

# ------------------------------------------------------------------ car parks

func _car_parks() -> void:
	var made := 0
	for lot in [Rect2(332, -207, 58, 68), Rect2(332, -12, 40, 24)]:
		var z: float = lot.position.y + 3.0
		while z < lot.end.y - 2.0:
			var x: float = lot.position.x + 1.8
			while x < lot.end.x - 1.5:
				var r := Rect2(x - 1.35, z - 2.6, 2.7, 5.2)
				if rng.randf() < 0.55 and _free(r):
					city.prop("car_lod", Vector3(x, 0, z), 0.0 if rng.randf() < 0.5 else PI, 1.0, false)
					city._solid(Vector3(x, 0.7, z), Vector3(2.5, 1.4, 5.0))
					taken.append(r)
					made += 1
				x += 3.0
			z += 12.0
	counts["cars in car parks"] = made
