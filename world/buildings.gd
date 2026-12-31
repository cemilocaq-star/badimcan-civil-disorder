extends RefCounted
# Procedural architecture. Every building is generated from a spec, so shapes, heights,
# colours and details differ. Geometry goes into the batches of its city cell.
#
# spec: {kind, x, z, w, d, floors, face (0 +Z, 1 +X, 2 -Z, 3 -X), seed, [name], [sign], [interior]}
const P = preload("res://world/palette.gd")

const GLASS := 0
const OFFICE := 1
const APARTMENT := 2
const STONE := 3
const BRICK := 4
const PLASTER := 5
const INDUSTRIAL := 6
const NEON := 7

const FLOOR := 3.4
const GROUND := 4.6

# cell: {near: Mesher (details, hidden when far), main: Mesher (walls, roofs), body: StaticBody3D,
#        node: Node3D, roofs: Array, doors: Array}
var cell
var rng := RandomNumberGenerator.new()

func pick(list: Array):
	return list[rng.randi() % list.size()]

static func yaw_of(face: int) -> float:
	return face * PI / 2.0

# ------------------------------------------------------------------ primitives

static func rect(x: float, z: float, w: float, d: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x - w / 2, z + d / 2), Vector2(x + w / 2, z + d / 2), Vector2(x + w / 2, z - d / 2), Vector2(x - w / 2, z - d / 2)])

static func chamfer(x: float, z: float, w: float, d: float, c: float) -> PackedVector2Array:
	var hw := w / 2
	var hd := d / 2
	return PackedVector2Array([Vector2(x - hw + c, z + hd), Vector2(x + hw - c, z + hd), Vector2(x + hw, z + hd - c),
		Vector2(x + hw, z - hd + c), Vector2(x + hw - c, z - hd), Vector2(x - hw + c, z - hd), Vector2(x - hw, z - hd + c), Vector2(x - hw, z + hd - c)])

static func ellipse(x: float, z: float, w: float, d: float, n := 20) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		out.append(Vector2(x + sin(a) * w / 2, z + cos(a) * d / 2))
	return out

# walls around a footprint (counter-clockwise seen from above with +Z towards the viewer)
func walls(poly: PackedVector2Array, y0: float, y1: float, style: int, color: Color, spacing: float, floor_h := FLOOR, v0 := 0.0, skip := -1) -> void:
	var tag := Color(color.r, color.g, color.b, style / 16.0)
	var mat: Material = P.get_mat("facade")
	var run := 0.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var len := a.distance_to(b)
		if i == skip:
			run += len
			continue
		var u0 := 0.0
		var u1 := len
		var sp := spacing
		if poly.size() > 8:
			u0 = run
			u1 = run + len
		else:
			# a whole number of windows on every wall
			sp = len / maxf(1.0, round(len / spacing))
		cell.main.quad(mat, Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y),
			tag, Vector2(u0, v0), Vector2(u1, v0 + y1 - y0), Vector2(sp, floor_h))
		run += len

func cap(poly: PackedVector2Array, y: float, mat: Material, color: Color) -> void:
	var c := Vector2.ZERO
	for p in poly: c += p
	c /= poly.size()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		cell.main.tri(mat, Vector3(c.x, y, c.y), Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), color)

# a raised edge around a roof
func parapet(poly: PackedVector2Array, y: float, h: float, color: Color, mesher = null) -> void:
	var m = cell.main if mesher == null else mesher
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var mid := (a + b) / 2
		var dir := b - a
		m.box(P.get_mat("trim"), Vector3(mid.x, y + h / 2, mid.y), Vector3(dir.length() + 0.25, h, 0.3), color, -dir.angle())

func solid(center: Vector3, size: Vector3, yaw := 0.0) -> void:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	c.position = center
	c.rotation.y = yaw
	cell.body.add_child(c)

func occluder(center: Vector3, size: Vector3) -> void:
	if size.x < 6.0 or size.y < 6.0 or size.z < 6.0: return
	var o := OccluderInstance3D.new()
	var box := BoxOccluder3D.new()
	box.size = size - Vector3(1.2, 0.6, 1.2)
	o.occluder = box
	o.position = center
	cell.node.add_child(o)

# a prism of floors with collision
func mass(poly: PackedVector2Array, y0: float, y1: float, style: int, color: Color, spacing: float, roof := Color(0.42, 0.42, 0.44), round_shape := false, floor_h := FLOOR) -> void:
	walls(poly, y0, y1, style, color, spacing, floor_h, y0)
	cap(poly, y1, P.get_mat("roof"), roof)
	var lo := poly[0]
	var hi := poly[0]
	for p in poly:
		lo = lo.min(p)
		hi = hi.max(p)
	var size := Vector3(hi.x - lo.x, y1 - y0, hi.y - lo.y)
	var center := Vector3((lo.x + hi.x) / 2, (y0 + y1) / 2, (lo.y + hi.y) / 2)
	if round_shape:
		var c := CollisionShape3D.new()
		var s := CylinderShape3D.new()
		s.radius = minf(size.x, size.z) / 2
		s.height = size.y
		c.shape = s
		c.position = center
		cell.body.add_child(c)
	else:
		solid(center, size)
		occluder(center, size)

func sign_board(text: String, pos: Vector3, yaw: float, size: float, color: Color, board := true, width := 0.0) -> void:
	var w := width if width > 0.0 else text.length() * size * 0.62 + size
	if board:
		cell.near.box(P.get_mat("gloss"), pos - Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.09), Vector3(w, size * 1.5, 0.14), Color(0.08, 0.07, 0.1), yaw)
	var l := Label3D.new()
	l.text = text
	l.font = load("res://fonts/Nunito.ttf")
	l.font_size = 96
	l.pixel_size = size / 110.0
	l.modulate = color
	l.outline_size = 8
	l.position = pos + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.02)
	l.rotation.y = yaw
	l.visibility_range_end = 140.0
	cell.node.add_child(l)

func roof_spot(x: float, y: float, z: float, out_dir: Vector3) -> void:
	cell.roofs.append({"pos": Vector3(x, y, z), "out": out_dir})

# clutter that gives roofs a silhouette
func roof_clutter(x: float, z: float, w: float, d: float, y: float, amount := 4) -> void:
	for i in amount:
		var px := x + rng.randf_range(-w * 0.3, w * 0.3)
		var pz := z + rng.randf_range(-d * 0.3, d * 0.3)
		match rng.randi() % 5:
			0:  # water tank on legs
				for k in 4:
					cell.near.box(P.get_mat("metal"), Vector3(px + (-0.8 if k < 2 else 0.8), y + 0.6, pz + (-0.8 if k % 2 == 0 else 0.8)), Vector3(0.14, 1.2, 0.14), Color(0.25, 0.22, 0.2))
				cell.main.cylinder(P.get_mat("wood"), Vector3(px, y + 1.2, pz), 1.25, 1.9, Color(0.75, 0.55, 0.38), 12)
				cell.main.cylinder(P.get_mat("metal"), Vector3(px, y + 3.1, pz), 1.4, 0.7, Color(0.3, 0.3, 0.33), 12, 0.0, false)
			1:  # stair head with a door
				cell.main.box(P.get_mat("trim"), Vector3(px, y + 1.2, pz), Vector3(2.6, 2.4, 2.2), Color(0.55, 0.52, 0.5))
				cell.near.box(P.get_mat("metal"), Vector3(px, y + 1.0, pz + 1.12), Vector3(0.9, 2.0, 0.06), Color(0.2, 0.25, 0.3))
			2, 3:  # air conditioning units
				for k in 2:
					cell.near.box(P.get_mat("metal"), Vector3(px + k * 1.5, y + 0.45, pz), Vector3(1.2, 0.9, 0.9), Color(0.72, 0.73, 0.75))
					cell.near.cylinder(P.get_mat("metal"), Vector3(px + k * 1.5, y + 0.9, pz), 0.32, 0.08, Color(0.12, 0.12, 0.13), 10)
			4:  # antenna mast
				var h := rng.randf_range(2.5, 6.0)
				cell.main.cylinder(P.get_mat("metal"), Vector3(px, y, pz), 0.07, h, Color(0.6, 0.6, 0.62), 6)
				for k in 3:
					cell.near.box(P.get_mat("metal"), Vector3(px, y + h - k * 0.5, pz), Vector3(1.1 - k * 0.25, 0.05, 0.05), Color(0.6, 0.6, 0.62))

func balcony(pos: Vector3, yaw: float, width: float, rail: Color, glass_rail: bool, laundry := false) -> void:
	var b := Basis(Vector3.UP, yaw)
	cell.near.box(P.get_mat("trim"), pos + b * Vector3(0, -0.08, 0.55), Vector3(width, 0.16, 1.1), Color(0.78, 0.76, 0.72), yaw, true)
	if glass_rail:
		cell.near.box(P.get_mat("glass"), pos + b * Vector3(0, 0.55, 1.07), Vector3(width, 1.0, 0.04), Color.WHITE, yaw)
		cell.near.box(P.get_mat("metal"), pos + b * Vector3(0, 1.08, 1.07), Vector3(width, 0.07, 0.09), rail, yaw)
	else:
		cell.near.box(P.get_mat("metal"), pos + b * Vector3(0, 1.0, 1.07), Vector3(width, 0.07, 0.07), rail, yaw)
		var n := int(width / 0.22)
		for i in n + 1:
			cell.near.box(P.get_mat("metal"), pos + b * Vector3(-width / 2 + i * width / maxi(n, 1), 0.5, 1.07), Vector3(0.035, 1.0, 0.035), rail, yaw, false, false)
		for s in [-1.0, 1.0]:
			cell.near.box(P.get_mat("metal"), pos + b * Vector3(s * width / 2, 1.0, 0.55), Vector3(0.06, 0.06, 1.1), rail, yaw)
	if laundry and rng.randf() < 0.45:
		for i in rng.randi_range(2, 4):
			var cloth: Color = pick([Color(0.8, 0.2, 0.2), Color(0.2, 0.4, 0.75), Color(0.9, 0.9, 0.86), Color(0.95, 0.72, 0.2), Color(0.35, 0.6, 0.35)])
			cell.near.box(P.get_mat("cloth"), pos + b * Vector3(-width / 2 + 0.4 + i * 0.55, 0.78, 1.14), Vector3(0.38, rng.randf_range(0.4, 0.62), 0.03), cloth, yaw)
	elif rng.randf() < 0.2:
		cell.near.box(P.get_mat("metal"), pos + b * Vector3(width / 2 - 0.45, 0.35, 0.25), Vector3(0.7, 0.5, 0.35), Color(0.8, 0.8, 0.8), yaw)

# zig-zag iron stairs on a wall
func fire_escape(base: Vector3, yaw: float, floors: int) -> void:
	var b := Basis(Vector3.UP, yaw)
	var iron := Color(0.11, 0.1, 0.1)
	var metal: Material = P.get_mat("metal")
	for i in range(1, floors):
		var y := GROUND + (i - 1) * FLOOR
		var side := 1.0 if i % 2 == 0 else -1.0
		cell.near.box(metal, base + b * Vector3(0, y, 0.6), Vector3(3.4, 0.08, 1.15), iron, yaw, true)
		cell.near.box(metal, base + b * Vector3(0, y + 1.0, 1.16), Vector3(3.4, 0.06, 0.06), iron, yaw)
		for k in 8:
			cell.near.box(metal, base + b * Vector3(-1.65 + k * 0.47, y + 0.5, 1.16), Vector3(0.035, 1.0, 0.035), iron, yaw, false, false)
		if i < floors - 1:
			for k in 10:
				cell.near.box(metal, base + b * Vector3(side * (-1.3 + k * 0.28), y + 0.17 + k * 0.33, 0.55), Vector3(0.3, 0.06, 0.7), iron, yaw)

func awning(pos: Vector3, yaw: float, width: float, color: Color) -> void:
	var b := Basis(Vector3.UP, yaw)
	var n := maxi(2, int(width / 0.55))
	var step := width / n
	var mat: Material = P.get_mat("cloth")
	for i in n:
		var x0 := -width / 2 + i * step
		var c := color if i % 2 == 0 else Color(0.93, 0.91, 0.85)
		var a := pos + b * Vector3(x0, -0.55, 1.3)
		var bb := pos + b * Vector3(x0 + step, -0.55, 1.3)
		var cc := pos + b * Vector3(x0 + step, 0.1, 0.02)
		var d := pos + b * Vector3(x0, 0.1, 0.02)
		cell.near.quad(mat, a, bb, cc, d, c)
		cell.near.quad(mat, d, cc, bb, a, c.darkened(0.35))
		cell.near.quad(mat, pos + b * Vector3(x0, -0.75, 1.3), pos + b * Vector3(x0 + step, -0.75, 1.3), bb, a, c)

# shop windows, door and sign along the front of a ground floor
func storefront(front_center: Vector3, yaw: float, width: float, color: Color, text: String) -> void:
	var b := Basis(Vector3.UP, yaw)
	var frame := color.darkened(0.45)
	var bays := maxi(2, int(width / 3.2))
	var step := width / bays
	for i in bays:
		var x := -width / 2 + (i + 0.5) * step
		var door := i == bays / 2
		var h := 2.9 if door else 2.5
		var y := h / 2 if door else 1.75
		# dim interior seen through the glass, lit at night by the facade light strip
		cell.near.box(P.get_mat("gloss"), front_center + b * Vector3(x, y, 0.03), Vector3(step - 0.35, h, 0.04), Color(0.07, 0.09, 0.12), yaw)
		cell.near.box(P.get_mat("glass"), front_center + b * Vector3(x, y, 0.09), Vector3(step - 0.4, h - 0.1, 0.03), Color.WHITE, yaw)
		for s in [-1.0, 1.0]:
			cell.near.box(P.get_mat("metal"), front_center + b * Vector3(x + s * (step - 0.35) / 2, y, 0.11), Vector3(0.09, h, 0.09), frame, yaw)
		cell.near.box(P.get_mat("metal"), front_center + b * Vector3(x, y + h / 2, 0.11), Vector3(step - 0.3, 0.1, 0.1), frame, yaw)
		if door:
			cell.near.box(P.get_mat("metal"), front_center + b * Vector3(x + 0.18, 1.15, 0.16), Vector3(0.05, 0.5, 0.05), Color(0.85, 0.7, 0.35), yaw)
		else:
			cell.near.box(P.get_mat("trim"), front_center + b * Vector3(x, 0.25, 0.1), Vector3(step - 0.35, 0.5, 0.16), frame, yaw)
	if text != "":
		sign_board(text, front_center + b * Vector3(0, 3.75, 0.2), yaw, 0.62, Color(1.0, 0.86, 0.45))
	if rng.randf() < 0.75:
		awning(front_center + b * Vector3(0, 3.2, 0.05), yaw, width * 0.92, pick([Color(0.62, 0.12, 0.14), Color(0.1, 0.35, 0.3), Color(0.14, 0.22, 0.5), Color(0.5, 0.2, 0.55), Color(0.85, 0.5, 0.1)]))

# front wall centre and outward yaw of a rectangular footprint
static func front(spec: Dictionary) -> Array:
	var yaw := yaw_of(spec.face)
	var half: float = (spec.d if spec.face % 2 == 0 else spec.w) / 2.0
	var width: float = spec.w if spec.face % 2 == 0 else spec.d
	return [Vector3(spec.x, 0, spec.z) + Basis(Vector3.UP, yaw) * Vector3(0, 0, half), yaw, width]

# ------------------------------------------------------------------ building types

func build(spec: Dictionary, into) -> void:
	cell = into
	rng.seed = spec.seed
	call("_" + spec.kind, spec)
	if WALL_DETAILS.has(spec.kind) and not spec.has("id"):
		wall_details(spec)

# kind -> [window spacing, floor height, chance of an air conditioner under a window]
const WALL_DETAILS := {"brick": [2.7, FLOOR, 0.14], "flats": [3.4, FLOOR, 0.12], "massiv": [3.0, FLOOR, 0.16],
	"old": [2.6, 3.2, 0.07], "house": [2.8, 3.2, 0.1]}

static func wall_height(spec: Dictionary) -> float:
	match spec.kind:
		"old": return 4.0 + 3.2 * (spec.floors - 1)
		"house": return 3.2 * spec.floors + 0.3
		"flats": return GROUND + FLOOR * (spec.floors - 2)
	return GROUND + FLOOR * (spec.floors - 1)

# drainpipes, air conditioners and a back door, so side and rear walls are not bare.
# Has its own random stream: adding details must not reshuffle the buildings themselves.
func wall_details(spec: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = spec.seed ^ 0x5EED
	var info: Array = WALL_DETAILS[spec.kind]
	var h := wall_height(spec)
	var metal: Material = P.get_mat("metal")
	var pipe: Color = [Color(0.22, 0.23, 0.25), Color(0.45, 0.25, 0.18), Color(0.55, 0.57, 0.58)][r.randi() % 3]
	for k in 4:  # 0 front, 1 and 3 ends, 2 back
		var face: int = (spec.face + k) % 4
		var yaw := yaw_of(face)
		var b := Basis(Vector3.UP, yaw)
		var width: float = spec.w if face % 2 == 0 else spec.d
		var half: float = (spec.d if face % 2 == 0 else spec.w) / 2.0
		var mid: Vector3 = Vector3(spec.x, 0, spec.z) + b * Vector3(0, 0, half)
		if k == 2 or (k == 0 and spec.kind in ["brick", "old", "house"]):
			for side in [-1.0, 1.0]:
				var x: float = side * (width / 2 - 0.22)
				cell.near.cylinder(metal, mid + b * Vector3(x, 0.25, 0.13), 0.07, h - 0.3, pipe, 6)
				cell.near.box(metal, mid + b * Vector3(x, h - 0.1, 0.16), Vector3(0.3, 0.22, 0.28), pipe, yaw)
				cell.near.box(metal, mid + b * Vector3(x, 0.22, 0.26), Vector3(0.14, 0.14, 0.34), pipe, yaw)
		# the front has balconies and shops; a massiv keeps its fire escape on end 1
		if k == 0 or (k == 1 and spec.kind == "massiv"): continue
		var cols := int(maxf(1.0, round(width / info[0])))
		var step := width / cols
		for row in range(1, int((h - 1.6) / info[1]) + 1):
			for c in cols:
				if r.randf() >= info[2]: continue
				var at := mid + b * Vector3(-width / 2 + (c + 0.5) * step, row * info[1] + 0.45, 0.2)
				cell.near.box(metal, at, Vector3(0.82, 0.52, 0.34), Color(0.82, 0.83, 0.82).darkened(r.randf() * 0.25), yaw)
				cell.near.box(metal, at + b * Vector3(-0.1, 0, 0.18), Vector3(0.4, 0.4, 0.02), Color(0.14, 0.14, 0.15), yaw)
				cell.near.box(metal, at + b * Vector3(0.36, -0.45, -0.12), Vector3(0.05, 0.5, 0.05), pipe, yaw)
		if k == 2 and cols > 1:
			# stands on the pier between two windows, not across one
			var door := mid + b * Vector3(-width / 2 + r.randi_range(1, cols - 1) * step, 0, 0.07)
			cell.near.box(P.get_mat("trim"), door + b * Vector3(0, 1.18, -0.02), Vector3(1.14, 2.36, 0.08), Color(0.62, 0.6, 0.56), yaw)
			cell.near.box(metal, door + b * Vector3(0, 1.1, 0.04), Vector3(0.9, 2.2, 0.06), pipe.darkened(0.15), yaw)
			cell.near.box(metal, door + b * Vector3(0.28, 1.05, 0.1), Vector3(0.06, 0.18, 0.05), Color(0.8, 0.68, 0.35), yaw)
			cell.near.box(P.get_mat("glow"), door + b * Vector3(0, 2.6, 0.12), Vector3(0.34, 0.16, 0.2), Color(1.0, 0.78, 0.45), yaw)

func _tower(s: Dictionary) -> void:
	var x: float = s.x
	var z: float = s.z
	var w: float = s.w
	var d: float = s.d
	var floors: int = s.floors
	var tint: Color = pick([Color(0.35, 0.62, 0.72), Color(0.28, 0.42, 0.68), Color(0.55, 0.45, 0.72), Color(0.3, 0.55, 0.5), Color(0.75, 0.6, 0.4), Color(0.6, 0.66, 0.72)])
	var stone: Color = pick([Color(0.75, 0.72, 0.68), Color(0.45, 0.45, 0.48), Color(0.8, 0.7, 0.55)])
	# podium
	var podium := GROUND + FLOOR
	walls(rect(x, z, w + 3, d + 3), 0.0, podium, OFFICE, stone, 3.2, FLOOR, 0.0)
	cap(rect(x, z, w + 3, d + 3), podium, P.get_mat("roof"), Color(0.35, 0.36, 0.38))
	parapet(rect(x, z, w + 3, d + 3), podium, 0.7, stone)
	solid(Vector3(x, podium / 2, z), Vector3(w + 3, podium, d + 3))
	var f := front(s)
	var door_pos: Vector3 = f[0] + Basis(Vector3.UP, f[1]) * Vector3(0, 0, 1.5)
	storefront(door_pos, f[1], minf(f[2] * 0.7, 10.0), stone, s.get("sign", ""))
	var top := podium
	var style: int = rng.randi() % 4
	var tiers := 3 if floors > 18 else 2
	var cw := w
	var cd := d
	for t in tiers:
		var h := FLOOR * floors / tiers
		var poly: PackedVector2Array
		match style:
			0: poly = rect(x, z, cw, cd)
			1: poly = chamfer(x, z, cw, cd, minf(cw, cd) * 0.22)
			2: poly = ellipse(x, z, cw, cd, 24)
			_: poly = rect(x, z, cw, cd * 0.72)
		mass(poly, top, top + h, GLASS, tint, 1.6, Color(0.38, 0.4, 0.44), style == 2)
		if style == 3:
			# stone fins either side of the glass
			for side in [-1.0, 1.0]:
				cell.main.box(P.get_mat("trim"), Vector3(x + side * (cw / 2 + 0.35), top + h / 2 + 0.6, z), Vector3(0.7, h + 1.2, cd * 0.45), stone)
		top += h
		parapet(poly, top, 0.5, Color(0.7, 0.72, 0.75))
		if t < tiers - 1:
			cw *= rng.randf_range(0.76, 0.88)
			cd *= rng.randf_range(0.76, 0.88)
	match rng.randi() % 4:
		0:  # spire
			cell.main.cylinder(P.get_mat("metal"), Vector3(x, top, z), 1.3, 5.0, Color(0.75, 0.77, 0.8), 8, 0.35)
			cell.main.cylinder(P.get_mat("metal"), Vector3(x, top + 5.0, z), 0.22, 9.0, Color(0.75, 0.77, 0.8), 6, 0.04)
		1:  # sloped glass crown
			walls(rect(x, z, cw * 0.6, cd * 0.6), top, top + 5.0, GLASS, tint.lightened(0.2), 1.4, 1.7, 0.0)
			cell.main.cylinder(P.get_mat("gloss"), Vector3(x, top + 5.0, z), minf(cw, cd) * 0.42, 6.0, tint, 4, 0.0, false)
		2:  # helipad
			cell.main.cylinder(P.get_mat("roof"), Vector3(x, top + 0.1, z), minf(cw, cd) * 0.42, 0.4, Color(0.2, 0.2, 0.22), 20)
			sign_board("H", Vector3(x, top + 0.56, z), 0.0, 0.1, Color.WHITE, false)
			roof_clutter(x, z, cw, cd, top, 2)
		3:  # plant floor with screen wall
			walls(rect(x, z, cw * 0.7, cd * 0.7), top, top + 3.0, INDUSTRIAL, Color(0.5, 0.52, 0.55), 2.0, 3.0, 0.0)
			cap(rect(x, z, cw * 0.7, cd * 0.7), top + 3.0, P.get_mat("roof"), Color(0.3, 0.3, 0.32))
			roof_clutter(x, z, cw * 0.6, cd * 0.6, top + 3.0, 3)
	# red aviation light
	cell.main.box(P.get_mat("glow"), Vector3(x + cw / 2 - 0.3, top + 0.7, z + cd / 2 - 0.3) if style != 2 else Vector3(x, top + 0.7, z + cd / 2 - 0.4), Vector3(0.3, 0.3, 0.3), Color(1.0, 0.1, 0.08))
	roof_spot(x, top + 0.5, z + cd / 2 - 0.5 if style != 3 else z + cd * 0.36 - 0.5, Vector3(0, 0, 1))

# the city landmark: an eggplant-shaped crown above a ribbed glass shaft
func _landmark(s: Dictionary) -> void:
	var x: float = s.x
	var z: float = s.z
	var purple := Color(0.42, 0.16, 0.55)
	walls(ellipse(x, z, 30, 30, 8), 0.0, GROUND + FLOOR, STONE, Color(0.82, 0.74, 0.6), 3.0, FLOOR, 0.0)
	cap(ellipse(x, z, 30, 30, 8), GROUND + FLOOR, P.get_mat("roof"), Color(0.4, 0.38, 0.36))
	solid(Vector3(x, (GROUND + FLOOR) / 2, z), Vector3(26, GROUND + FLOOR, 26))
	var y := GROUND + FLOOR
	for i in 8:
		var k := float(i) / 7.0
		var r := 16.0 - 5.0 * sin(k * PI * 0.85)
		var h := 9.0
		mass(ellipse(x, z, r, r, 28), y, y + h, GLASS, purple.lerp(Color(0.3, 0.4, 0.7), 0.4 * sin(k * PI)), 1.8, Color(0.3, 0.2, 0.35), true)
		for n in 8:
			var a := TAU * n / 8 + i * 0.14
			cell.main.box(P.get_mat("metal"), Vector3(x + sin(a) * (r / 2 + 0.25), y + h / 2, z + cos(a) * (r / 2 + 0.25)), Vector3(0.45, h, 0.45), Color(0.82, 0.78, 0.85), a)
		y += h
	# observation ring
	cell.main.cylinder(P.get_mat("trim"), Vector3(x, y, z), 9.5, 0.9, Color(0.85, 0.8, 0.9), 28)
	cell.main.cylinder(P.get_mat("glow"), Vector3(x, y + 0.9, z), 9.2, 0.25, Color(0.75, 0.45, 1.0), 28)
	var roof_y := y + 1.15
	# the eggplant: body, calyx and stem
	cell.main.dome(P.get_mat("gloss"), Vector3(x, y + 9.0, z), 7.5, 8.0, Color(0.34, 0.07, 0.44), 28, 10, -PI / 2)
	cell.main.dome(P.get_mat("gloss"), Vector3(x, y + 12.5, z), 6.7, 5.6, Color(0.2, 0.45, 0.14), 28, 6, 0.0)
	for n in 6:
		var a := TAU * n / 6
		var tip := Vector3(x + sin(a) * 7.4, y + 10.8, z + cos(a) * 7.4)
		var l := Vector3(x + sin(a - 0.45) * 6.5, y + 14.0, z + cos(a - 0.45) * 6.5)
		var r2 := Vector3(x + sin(a + 0.45) * 6.5, y + 14.0, z + cos(a + 0.45) * 6.5)
		cell.main.tri(P.get_mat("gloss"), tip, r2, l, Color(0.22, 0.5, 0.15))
		cell.main.tri(P.get_mat("gloss"), tip, l, r2, Color(0.15, 0.35, 0.1))
	cell.main.cylinder(P.get_mat("wood"), Vector3(x, y + 17.6, z), 1.1, 5.0, Color(0.55, 0.7, 0.35), 10, 0.55)
	roof_spot(x, roof_y, z + 9.0, Vector3(0, 0, 1))
	roof_spot(x + 9.0, roof_y, z, Vector3(1, 0, 0))
	sign_board("BADIMCAN QÜLLƏSİ", Vector3(x, 6.3, z + 15.1), 0.0, 1.1, Color(0.95, 0.85, 1.0))

func _office(s: Dictionary) -> void:
	var color: Color = pick([Color(0.78, 0.74, 0.66), Color(0.55, 0.6, 0.66), Color(0.82, 0.62, 0.46), Color(0.9, 0.88, 0.84), Color(0.4, 0.42, 0.48), Color(0.6, 0.7, 0.62)])
	var x: float = s.x
	var z: float = s.z
	var h: float = GROUND + FLOOR * (s.floors - 1)
	walls(rect(x, z, s.w, s.d), 0.0, GROUND, OFFICE, color.darkened(0.3), 3.0, GROUND, 0.0)
	mass(rect(x, z, s.w, s.d), GROUND, h, OFFICE, color, pick([2.2, 3.0, 4.2]))
	solid(Vector3(x, GROUND / 2, z), Vector3(s.w, GROUND, s.d))
	# horizontal sun shades
	if rng.randf() < 0.5:
		for i in s.floors - 1:
			parapet(rect(x, z, s.w + 0.3, s.d + 0.3), GROUND + i * FLOOR, 0.14, color.lightened(0.25), cell.near)
	parapet(rect(x, z, s.w, s.d), h, 0.9, color.lightened(0.15))
	roof_clutter(x, z, s.w, s.d, h, 5)
	var f := front(s)
	storefront(f[0], f[1], f[2] * 0.75, color, s.get("sign", ""))
	roof_spot(x, h + 0.9, z + s.d / 2 - 0.3, Vector3(0, 0, 1))

# long Soviet-era slab with balcony columns and laundry
func _massiv(s: Dictionary) -> void:
	var color: Color = pick([Color(0.86, 0.78, 0.62), Color(0.72, 0.76, 0.78), Color(0.84, 0.66, 0.54), Color(0.78, 0.8, 0.68), Color(0.9, 0.86, 0.8)])
	var x: float = s.x
	var z: float = s.z
	var h: float = GROUND + FLOOR * (s.floors - 1)
	mass(rect(x, z, s.w, s.d), 0.0, h, APARTMENT, color, 3.0, Color(0.3, 0.3, 0.32))
	parapet(rect(x, z, s.w, s.d), h, 0.8, color.darkened(0.2))
	roof_clutter(x, z, s.w, s.d, h, 6)
	var f := front(s)
	var yaw: float = f[1]
	var b := Basis(Vector3.UP, yaw)
	var width: float = f[2]
	var rail: Color = pick([Color(0.2, 0.3, 0.45), Color(0.3, 0.45, 0.35), Color(0.5, 0.25, 0.2), Color(0.25, 0.25, 0.28)])
	var cols := int(width / 6.0)
	var step := width / maxi(cols, 1)
	for c in cols:
		var px := -width / 2 + (c + 0.5) * step
		var enclosed := rng.randf() < 0.35
		for i in range(1, s.floors):
			var pos: Vector3 = f[0] + b * Vector3(px, FLOOR * (i - 1) + GROUND - 0.1, 0)
			if enclosed and rng.randf() < 0.7:
				# residents glazed their balcony in their own colour
				var shade: Color = pick([color.lightened(0.2), Color(0.55, 0.68, 0.75), Color(0.8, 0.82, 0.85), Color(0.7, 0.5, 0.4)])
				cell.near.box(P.get_mat("trim"), pos + b * Vector3(0, 0.55, 0.55), Vector3(2.6, 1.1, 1.1), shade, yaw, true)
				cell.near.box(P.get_mat("glass"), pos + b * Vector3(0, 1.75, 1.05), Vector3(2.55, 1.3, 0.05), Color.WHITE, yaw)
				cell.near.box(P.get_mat("trim"), pos + b * Vector3(0, 2.5, 0.55), Vector3(2.7, 0.16, 1.15), shade.darkened(0.2), yaw, true)
			else:
				balcony(pos, yaw, 2.6, rail, false, true)
		# stair door
		cell.near.box(P.get_mat("metal"), f[0] + b * Vector3(px, 1.2, 0.06), Vector3(1.3, 2.4, 0.1), rail, yaw)
		cell.near.box(P.get_mat("trim"), f[0] + b * Vector3(px, 2.6, 0.55), Vector3(2.2, 0.18, 1.2), Color(0.6, 0.58, 0.55), yaw, true)
	# fire escape on one end wall
	var side := yaw + PI / 2
	var half: float = width / 2
	fire_escape(f[0] + b * Vector3(half, 0, -(s.d if s.face % 2 == 0 else s.w) / 2.0), side, mini(s.floors, 9))
	roof_spot(x, h + 0.8, z + (s.d / 2 - 0.3), Vector3(0, 0, 1))

# newer flats with glass balconies and a set-back top floor
func _flats(s: Dictionary) -> void:
	var color: Color = pick([Color(0.94, 0.92, 0.88), Color(0.3, 0.33, 0.4), Color(0.85, 0.55, 0.4), Color(0.7, 0.82, 0.84), Color(0.93, 0.83, 0.6)])
	var x: float = s.x
	var z: float = s.z
	var h: float = GROUND + FLOOR * (s.floors - 2)
	mass(rect(x, z, s.w, s.d), 0.0, h, PLASTER, color, 3.4)
	mass(rect(x, z, s.w * 0.7, s.d * 0.7), h, h + FLOOR, OFFICE, color.darkened(0.15), 2.6)
	parapet(rect(x, z, s.w, s.d), h, 0.9, color.darkened(0.25))
	roof_clutter(x, z, s.w * 0.6, s.d * 0.6, h + FLOOR, 3)
	var f := front(s)
	var b := Basis(Vector3.UP, f[1])
	var wide := rng.randf() < 0.5
	for i in range(1, s.floors - 1):
		var y := GROUND + FLOOR * (i - 1) - 0.1
		if wide:
			balcony(f[0] + b * Vector3(0, y, 0), f[1], f[2] * 0.92, Color(0.7, 0.72, 0.75), true)
		else:
			for k in [-1.0, 1.0]:
				balcony(f[0] + b * Vector3(k * f[2] * 0.27 + (0.6 if i % 2 == 0 else -0.6), y, 0), f[1], f[2] * 0.32, Color(0.7, 0.72, 0.75), true)
	storefront(f[0], f[1], f[2] * 0.6, color, s.get("sign", ""))
	roof_spot(x, h + 0.9, z + s.d / 2 - 0.3, Vector3(0, 0, 1))

func _brick(s: Dictionary) -> void:
	var color: Color = pick([Color(0.95, 0.62, 0.5), Color(0.78, 0.5, 0.4), Color(1.0, 0.86, 0.66), Color(0.66, 0.55, 0.5), Color(0.9, 0.72, 0.56)])
	var x: float = s.x
	var z: float = s.z
	var h: float = GROUND + FLOOR * (s.floors - 1)
	mass(rect(x, z, s.w, s.d), 0.0, h, BRICK, color, 2.7)
	# cornice and belt course
	parapet(rect(x, z, s.w + 0.5, s.d + 0.5), h - 0.15, 0.35, Color(0.85, 0.8, 0.7))
	parapet(rect(x, z, s.w + 0.2, s.d + 0.2), GROUND - 0.35, 0.3, Color(0.85, 0.8, 0.7))
	parapet(rect(x, z, s.w, s.d), h + 0.2, 0.6, color.darkened(0.3))
	roof_clutter(x, z, s.w, s.d, h, 4)
	var f := front(s)
	storefront(f[0], f[1], f[2] * 0.86, color, s.get("sign", ""))
	var b := Basis(Vector3.UP, f[1])
	if s.floors >= 3 and rng.randf() < 0.7:
		fire_escape(f[0] + b * Vector3(f[2] * rng.randf_range(-0.22, 0.22), 0, 0), f[1], s.floors)
	else:
		for i in range(1, s.floors):
			balcony(f[0] + b * Vector3(rng.randf_range(-2.0, 2.0), GROUND + FLOOR * (i - 1), 0), f[1], 2.4, Color(0.12, 0.1, 0.1), false)
	roof_spot(x, h + 0.8, z + s.d / 2 - 0.3, Vector3(0, 0, 1))

# old-town limestone house with arched windows and a wooden bay balcony
func _old(s: Dictionary) -> void:
	var color: Color = pick([Color(0.95, 0.82, 0.6), Color(0.88, 0.74, 0.55), Color(1.0, 0.9, 0.72), Color(0.82, 0.7, 0.56), Color(0.9, 0.78, 0.66)])
	var x: float = s.x
	var z: float = s.z
	var h: float = 4.0 + 3.2 * (s.floors - 1)
	mass(rect(x, z, s.w, s.d), 0.0, h, STONE, color, 2.6, Color(0.62, 0.52, 0.4), false, 3.2)
	parapet(rect(x, z, s.w, s.d), h, 0.55, color.darkened(0.1))
	# crenels
	var n := int(s.w / 1.2)
	for i in n:
		for side in [-1.0, 1.0]:
			cell.near.box(P.get_mat("trim"), Vector3(x - s.w / 2 + (i + 0.5) * s.w / n, h + 0.72, z + side * s.d / 2), Vector3(0.5, 0.34, 0.32), color)
	var f := front(s)
	var yaw: float = f[1]
	var b := Basis(Vector3.UP, yaw)
	# arched doorway
	cell.near.box(P.get_mat("trim"), f[0] + b * Vector3(0, 1.45, 0.05), Vector3(2.1, 2.9, 0.18), color.darkened(0.25), yaw)
	cell.near.box(P.get_mat("wood"), f[0] + b * Vector3(0, 1.3, 0.13), Vector3(1.5, 2.6, 0.14), Color(0.42, 0.26, 0.16), yaw)
	cell.near.box(P.get_mat("metal"), f[0] + b * Vector3(0.4, 1.25, 0.22), Vector3(0.09, 0.09, 0.09), Color(0.9, 0.72, 0.3), yaw)
	if s.floors >= 2 and rng.randf() < 0.65:
		# enclosed timber bay, carved rail below
		var w := minf(f[2] * 0.55, 4.6)
		var pos: Vector3 = f[0] + b * Vector3(rng.randf_range(-0.8, 0.8), 4.05, 0)
		var wood: Color = pick([Color(0.45, 0.28, 0.16), Color(0.25, 0.42, 0.45), Color(0.3, 0.45, 0.32)])
		cell.near.box(P.get_mat("wood"), pos + b * Vector3(0, 0.45, 0.45), Vector3(w, 0.9, 0.9), wood, yaw, true)
		for i in int(w / 0.75):
			cell.near.box(P.get_mat("glass"), pos + b * Vector3(-w / 2 + 0.42 + i * 0.75, 1.65, 0.86), Vector3(0.66, 1.5, 0.04), Color.WHITE, yaw)
			cell.near.box(P.get_mat("wood"), pos + b * Vector3(-w / 2 + 0.05 + i * 0.75, 1.65, 0.9), Vector3(0.1, 1.5, 0.1), wood, yaw)
		cell.near.box(P.get_mat("wood"), pos + b * Vector3(0, 2.55, 0.5), Vector3(w + 0.3, 0.28, 1.1), wood.darkened(0.25), yaw, true)
		for i in 3:
			cell.near.box(P.get_mat("wood"), pos + b * Vector3(-w / 2 + 0.3 + i * (w - 0.6) / 2, -0.35, 0.3), Vector3(0.18, 0.7, 0.6), wood.darkened(0.3), yaw)
	if rng.randf() < 0.22:
		cell.main.cylinder(P.get_mat("trim"), Vector3(x, h, z), minf(s.w, s.d) * 0.3, 0.8, color, 16)
		cell.main.dome(P.get_mat("tiles"), Vector3(x, h + 0.8, z), minf(s.w, s.d) * 0.3, minf(s.w, s.d) * 0.28, Color(0.9, 0.7, 0.5), 16, 6)
	if s.get("sign", "") != "":
		sign_board(s.sign, f[0] + b * Vector3(0, 3.35, 0.24), yaw, 0.42, Color(1.0, 0.88, 0.6))
	# copper lantern over the door
	cell.near.box(P.get_mat("glow"), f[0] + b * Vector3(1.35, 2.7, 0.3), Vector3(0.2, 0.3, 0.2), Color(1.0, 0.72, 0.35), yaw)
	roof_spot(x, h + 0.55, z + s.d / 2 - 0.3, Vector3(0, 0, 1))

func _house(s: Dictionary) -> void:
	var color: Color = pick([Color(0.95, 0.75, 0.62), Color(0.68, 0.8, 0.9), Color(0.96, 0.9, 0.66), Color(0.75, 0.88, 0.72), Color(0.92, 0.9, 0.88), Color(0.85, 0.66, 0.78)])
	var x: float = s.x
	var z: float = s.z
	var w: float = s.w
	var d: float = s.d
	var h: float = 3.2 * s.floors + 0.3
	mass(rect(x, z, w, d), 0.0, h, PLASTER, color, 2.8, color, false, 3.2)
	# gable roof along X
	var roof: Color = pick([Color(0.75, 0.32, 0.25), Color(0.4, 0.3, 0.32), Color(0.3, 0.38, 0.5), Color(0.55, 0.35, 0.22)])
	var ridge := h + d * 0.28
	var o := 0.45
	var a := Vector3(x - w / 2 - o, h - 0.1, z + d / 2 + o)
	var bb := Vector3(x + w / 2 + o, h - 0.1, z + d / 2 + o)
	var c := Vector3(x + w / 2 + o, ridge, z)
	var dd := Vector3(x - w / 2 - o, ridge, z)
	cell.main.quad(P.get_mat("tiles"), a, bb, c, dd, roof)
	var e := Vector3(x + w / 2 + o, h - 0.1, z - d / 2 - o)
	var g := Vector3(x - w / 2 - o, h - 0.1, z - d / 2 - o)
	cell.main.quad(P.get_mat("tiles"), e, g, dd, c, roof)
	cell.main.tri(P.get_mat("trim"), Vector3(x + w / 2, h, z + d / 2), Vector3(x + w / 2, h, z - d / 2), Vector3(x + w / 2, ridge - 0.15, z), color)
	cell.main.tri(P.get_mat("trim"), Vector3(x - w / 2, h, z - d / 2), Vector3(x - w / 2, h, z + d / 2), Vector3(x - w / 2, ridge - 0.15, z), color)
	cell.main.box(P.get_mat("tiles"), Vector3(x + w * 0.25, h + d * 0.24, z - d * 0.12), Vector3(0.7, 1.8, 0.7), Color(0.8, 0.45, 0.35))
	var f := front(s)
	var yaw: float = f[1]
	var bs := Basis(Vector3.UP, yaw)
	cell.near.box(P.get_mat("wood"), f[0] + bs * Vector3(0, 1.15, 0.08), Vector3(1.2, 2.3, 0.12), roof.darkened(0.2), yaw)
	cell.near.box(P.get_mat("metal"), f[0] + bs * Vector3(0.38, 1.1, 0.17), Vector3(0.08, 0.08, 0.08), Color(0.9, 0.75, 0.3), yaw)
	# porch
	cell.near.box(P.get_mat("trim"), f[0] + bs * Vector3(0, 0.09, 0.9), Vector3(3.6, 0.18, 1.8), Color(0.65, 0.62, 0.58), yaw)
	cell.near.box(P.get_mat("tiles"), f[0] + bs * Vector3(0, 2.75, 0.9), Vector3(3.8, 0.16, 1.9), roof, yaw, true)
	for k in [-1.6, 1.6]:
		cell.near.box(P.get_mat("trim"), f[0] + bs * Vector3(k, 1.4, 1.65), Vector3(0.16, 2.6, 0.16), Color(0.95, 0.94, 0.9), yaw)
	roof_spot(x, ridge + 0.05, z, Vector3(0, 0, 1))

func _hotel(s: Dictionary) -> void:
	var x: float = s.x
	var z: float = s.z
	var color := Color(0.96, 0.9, 0.78)
	var h: float = GROUND + FLOOR * (s.floors - 1)
	mass(rect(x, z, s.w, s.d), GROUND, h, PLASTER, color, 3.0)
	walls(rect(x, z, s.w, s.d), 0.0, GROUND, STONE, Color(0.8, 0.68, 0.5), 3.2, GROUND, 0.0)
	solid(Vector3(x, GROUND / 2, z), Vector3(s.w, GROUND, s.d))
	parapet(rect(x, z, s.w + 0.8, s.d + 0.8), h - 0.2, 0.5, Color(0.9, 0.78, 0.5))
	parapet(rect(x, z, s.w, s.d), h + 0.3, 0.7, color.darkened(0.2))
	# pilasters climbing the front
	var f := front(s)
	var b := Basis(Vector3.UP, f[1])
	var width: float = f[2]
	for i in 7:
		cell.main.box(P.get_mat("trim"), f[0] + b * Vector3(-width / 2 + i * width / 6.0, h / 2 + 1.0, 0.1), Vector3(0.5, h - 2.0, 0.3), Color(0.92, 0.82, 0.6), f[1])
	# canopy, columns and carpet
	cell.main.box(P.get_mat("metal"), f[0] + b * Vector3(0, 4.0, 2.4), Vector3(9.0, 0.45, 4.8), Color(0.75, 0.6, 0.28), f[1], true)
	for k in [-4.0, 4.0]:
		cell.near.cylinder(P.get_mat("metal"), f[0] + b * Vector3(k, 0, 4.4), 0.18, 3.9, Color(0.75, 0.6, 0.28), 10)
	cell.near.box(P.get_mat("cloth"), f[0] + b * Vector3(0, 0.07, 2.5), Vector3(3.0, 0.03, 4.8), Color(0.6, 0.06, 0.1), f[1])
	storefront(f[0], f[1], 8.0, color, "")
	sign_board(s.get("sign", "OTEL"), Vector3(x, h + 2.2, z) + b * Vector3(0, 0, (s.d if s.face % 2 == 0 else s.w) / 2.0 - 0.6), f[1], 2.2, Color(1.0, 0.8, 0.35))
	roof_clutter(x, z - 2.0, s.w, s.d * 0.5, h, 3)
	roof_spot(x + s.w * 0.3, h + 1.0, z + s.d / 2 - 0.3, Vector3(0, 0, 1))

func _venue(s: Dictionary) -> void:
	var x: float = s.x
	var z: float = s.z
	var color: Color = pick([Color(0.28, 0.14, 0.42), Color(0.12, 0.2, 0.4), Color(0.45, 0.1, 0.28), Color(0.1, 0.32, 0.34)])
	var h: float = GROUND + FLOOR * (s.floors - 1)
	mass(rect(x, z, s.w, s.d), 0.0, h, NEON, color, 3.6)
	parapet(rect(x, z, s.w, s.d), h, 1.0, color.darkened(0.3))
	var f := front(s)
	var yaw: float = f[1]
	var b := Basis(Vector3.UP, yaw)
	# marquee with chasing bulbs
	cell.main.box(P.get_mat("gloss"), f[0] + b * Vector3(0, 4.3, 1.0), Vector3(f[2] * 0.7, 1.4, 2.0), Color(0.08, 0.05, 0.12), yaw, true)
	var n := int(f[2] * 0.7 / 0.6)
	for i in n:
		for y in [3.68, 4.92]:
			cell.near.box(P.get_mat("glow"), f[0] + b * Vector3(-f[2] * 0.35 + 0.3 + i * 0.6, y, 2.02), Vector3(0.14, 0.14, 0.06), Color(1.0, 0.85, 0.3) if i % 2 == 0 else Color(1.0, 0.3, 0.75), yaw)
	sign_board(s.get("sign", "KLUB"), f[0] + b * Vector3(0, 4.3, 2.08), yaw, 0.85, Color(0.55, 1.0, 0.95), false)
	storefront(f[0], yaw, f[2] * 0.55, color, "")
	# rooftop star made of glowing bars
	for i in 5:
		var a := TAU * i / 5.0
		var r := Vector3(sin(a), cos(a), 0)
		cell.near.box(P.get_mat("glow"), Vector3(x, h + 2.4, z) + b * (r * 0.75 + Vector3(0, 0, 1.0)), Vector3(0.28 + absf(r.x) * 1.2, 0.28 + absf(r.y) * 1.2, 0.2), Color(1.0, 0.75, 0.2), yaw)
	roof_clutter(x, z, s.w, s.d, h, 4)
	roof_spot(x, h + 1.0, z + s.d / 2 - 0.3, Vector3(0, 0, 1))

func _shed(s: Dictionary) -> void:
	var x: float = s.x
	var z: float = s.z
	var color: Color = pick([Color(0.6, 0.65, 0.7), Color(0.75, 0.55, 0.35), Color(0.45, 0.55, 0.45), Color(0.7, 0.68, 0.62)])
	var h := 7.0
	mass(rect(x, z, s.w, s.d), 0.0, h, INDUSTRIAL, color, 4.0)
	# sawtooth roof with skylights
	var teeth := int(s.w / 5.0)
	var step: float = s.w / maxi(teeth, 1)
	for i in teeth:
		var x0: float = x - s.w / 2 + i * step
		var z0: float = z - s.d / 2
		var z1: float = z + s.d / 2
		cell.main.quad(P.get_mat("metal"), Vector3(x0, h, z1), Vector3(x0 + step, h + 2.2, z1), Vector3(x0 + step, h + 2.2, z0), Vector3(x0, h, z0), color.darkened(0.2))
		cell.main.quad(P.get_mat("glass"), Vector3(x0 + step, h, z1), Vector3(x0 + step, h, z0), Vector3(x0 + step, h + 2.2, z0), Vector3(x0 + step, h + 2.2, z1), Color.WHITE)
		cell.main.tri(P.get_mat("trim"), Vector3(x0, h, z1), Vector3(x0 + step, h, z1), Vector3(x0 + step, h + 2.2, z1), color)
		cell.main.tri(P.get_mat("trim"), Vector3(x0 + step, h, z0), Vector3(x0, h, z0), Vector3(x0 + step, h + 2.2, z0), color)
	var f := front(s)
	var b := Basis(Vector3.UP, f[1])
	cell.near.box(P.get_mat("metal"), f[0] + b * Vector3(0, 2.0, 0.08), Vector3(4.4, 4.0, 0.1), Color(0.35, 0.36, 0.4), f[1])
	for i in 8:
		cell.near.box(P.get_mat("metal"), f[0] + b * Vector3(0, 0.3 + i * 0.48, 0.15), Vector3(4.3, 0.06, 0.04), Color(0.22, 0.23, 0.26), f[1])
	if s.get("sign", "") != "":
		sign_board(s.sign, f[0] + b * Vector3(0, 5.0, 0.2), f[1], 0.8, Color(1.0, 0.8, 0.2))
	roof_spot(x, h + 2.3, z + s.d / 2 - 0.5, Vector3(0, 0, 1))
