extends Node3D
# Builds Badımcan City from world/layout.gd: ground, buildings, street furniture, water,
# bridges, highway, car park and landmarks. Static geometry is batched per 96 m cell.
const A = preload("res://assets.gd")
const P = preload("res://world/palette.gd")
const L = preload("res://world/layout.gd")
const Surface = preload("res://world/surface.gd")
const Buildings = preload("res://world/buildings.gd")
const Mesher = preload("res://world/mesher.gd")
const Streets = preload("res://world/streets.gd")
const Interiors = preload("res://world/interiors.gd")
const Settings = preload("res://core/settings.gd")
const CELL := 96.0
const SEA_END := 116.0  # the sand starts to slope into the water here

var main
var cells := {}             # Vector2i -> cell dictionary
var roof_spots: Array = []  # {pos, out} on top of buildings
var lamp_heads: Array[Vector3] = []
var alley_spots: Array[Vector3] = []
var wall_spots: Array = []  # {pos, normal} flat walls at street level
var lights: Array[OmniLight3D] = []
var interiors: Node3D
var streets                 # street level detail, see world/streets.gd
var ground_mat: ShaderMaterial
var water_mat: ShaderMaterial
var _props := {}            # [cell, name] -> Array[Transform3D]
var _prop_meshes := {}
var _prop_nodes: Array = [] # [node, kind range]
var _detail_nodes: Array = []
var _main_nodes: Array = []
var _wheel: Node3D
var _jacks: Array = []
var _light_wait := 0.0
var _light_count := 12

# prop name -> [draw distance, casts shadows, collision radius, collision height]
const PROPS := {
	"lamp": [260.0, true, 0.22, 4.4], "tree": [700.0, true, 0.35, 3.0], "tree_hi": [130.0, true, 0.35, 3.0],
	"palm": [500.0, true, 0.3, 3.0], "bench": [90.0, true, 0.0, 0.0], "bin": [80.0, true, 0.3, 1.0],
	"busstop": [200.0, true, 0.0, 0.0], "trafficlight": [180.0, true, 0.2, 3.0], "hydrant": [70.0, false, 0.25, 0.8],
	"planter": [90.0, true, 0.0, 0.0], "bush": [110.0, true, 0.0, 0.0], "flowers": [50.0, false, 0.0, 0.0],
	"bollard": [80.0, false, 0.15, 0.9], "fence": [90.0, false, 0.0, 0.0], "rock": [90.0, true, 0.0, 0.0],
	"cafeset": [90.0, true, 0.5, 0.8], "beachset": [200.0, true, 0.0, 0.0], "car_lod": [420.0, true, 0.0, 0.0],
}

func _ready() -> void:
	name = "City"
	add_to_group("quality")
	_materials()
	_ground()
	_canal()
	_bridges()
	_sea()
	_outer()
	_buildings()
	interiors = Interiors.new()
	interiors.city = self
	interiors.main = main
	add_child(interiors)
	_highway()
	_car_park()
	_street_furniture()
	_districts()
	_landmarks()
	streets = Streets.new()
	streets.build(self)
	_commit()
	for i in 16:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.77, 0.45)
		l.omni_range = 15.0
		l.omni_attenuation = 0.8
		l.visible = false
		add_child(l)
		lights.append(l)
	apply_quality()

func _materials() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = L.SEED
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var noise_tex := ImageTexture.create_from_image(noise.get_seamless_image(512, 512))
	var img := Surface.build()
	var map := img.duplicate()
	ground_mat = A.shader("ground", {"surface_map": ImageTexture.create_from_image(map),
		"map_rect": Vector4(L.BOUNDS.position.x, L.BOUNDS.position.y, L.BOUNDS.size.x, L.BOUNDS.size.y),
		"grass": A.tex("grass.jpg"), "grass_n": A.tex("grass_n.jpg"), "asphalt": A.tex("asphalt.jpg"), "asphalt_n": A.tex("asphalt_n.jpg"),
		"paving": A.tex("paving.jpg"), "paving_n": A.tex("paving_n.jpg"), "concrete": A.tex("concrete.jpg"),
		"sand": A.tex("sand.jpg"), "sand_n": A.tex("sand_n.jpg"), "noise_tex": noise_tex})
	water_mat = A.shader("sea", {"ripples": A.tex("water_n.jpg"), "noise_tex": noise_tex, "shore_z": 126.0})

# ------------------------------------------------------------------ helpers

func cell_at(x: float, z: float) -> Dictionary:
	var key := Vector2i(floori(x / CELL), floori(z / CELL))
	if not cells.has(key):
		var node := Node3D.new()
		node.name = "Cell_%d_%d" % [key.x, key.y]
		add_child(node)
		var body := StaticBody3D.new()
		node.add_child(body)
		cells[key] = {"node": node, "body": body, "main": Mesher.new(), "near": Mesher.new(), "roofs": [], "doors": []}
	return cells[key]

func _solid(center: Vector3, size: Vector3, basis := Basis(), group := "") -> void:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	c.transform = Transform3D(basis, center)
	if group == "":
		cell_at(center.x, center.z).body.add_child(c)
	else:
		var body := StaticBody3D.new()
		body.add_to_group(group)
		body.add_child(c)
		add_child(body)

func box(mat: String, center: Vector3, size: Vector3, color: Color, solid := false, yaw := 0.0, detail := false) -> void:
	var cell := cell_at(center.x, center.z)
	cell["near" if detail else "main"].box(P.get_mat(mat), center, size, color, yaw, true)
	if solid: _solid(center, size, Basis(Vector3.UP, yaw))

# a mesh that is not batched: large flat sheets with their own material
func _sheet(quads: Array, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in quads:  # [a, b, c, d] counter-clockwise seen from above
		var n: Vector3 = (q[1] - q[0]).cross(q[3] - q[0]).normalized()
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_normal(n)
			st.set_tangent(Plane(1, 0, 0, 1))
			st.set_uv(Vector2(q[i].x, q[i].z))
			st.add_vertex(q[i])
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(m)
	return m

static func _flat(x0: float, z0: float, x1: float, z1: float, y: float) -> Array:
	return [Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0)]

# ------------------------------------------------------------------ ground

func _ground() -> void:
	var holes := [L.CANAL, L.RAMP]
	var xs := [L.BOUNDS.position.x, L.BOUNDS.end.x]
	var zs := [L.BOUNDS.position.y, SEA_END]
	for h in holes:
		xs.append_array([h.position.x, h.end.x])
		zs.append_array([clampf(h.position.y, zs[0], SEA_END), clampf(h.end.y, zs[0], SEA_END)])
	for x in range(-384, 420, 96): xs.append(float(x))
	for z in range(-384, 100, 96): zs.append(float(z))
	xs.sort()
	zs.sort()
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var r := Rect2(xs[i], zs[j], xs[i + 1] - xs[i], zs[j + 1] - zs[j])
			if r.size.x < 0.01 or r.size.y < 0.01: continue
			var c := r.get_center()
			if holes.any(func(h: Rect2): return h.has_point(c)): continue
			var m := _sheet([_flat(r.position.x, r.position.y, r.end.x, r.end.y, 0.0)], ground_mat)
			m.layers = 4
			_solid(Vector3(c.x, -0.2, c.y), Vector3(r.size.x, 0.4, r.size.y))

# ------------------------------------------------------------------ canal, bridges, sea

func _canal() -> void:
	var x0 := L.CANAL.position.x
	var x1 := L.CANAL.end.x
	var z0 := L.BOUNDS.position.y
	var z1 := SEA_END
	var stone := Color(0.55, 0.5, 0.45)
	var at := z0
	while at < z1 - 0.1:
		var to := minf(at + 24.0, z1)
		var mid := (at + to) / 2.0
		for side in [[x0, 1.0], [x1, -1.0]]:
			var x: float = side[0]
			var inward: float = side[1]
			# quay wall (climbable so nobody gets stuck), coping stone, dark tide line
			cell_at(x - inward * 0.4, mid).main.box(P.get_mat("trim"), Vector3(x - inward * 0.4, -1.55, mid), Vector3(0.8, 3.1, to - at), stone)
			_solid(Vector3(x - inward * 0.4, -1.55, mid), Vector3(0.8, 3.1, to - at), Basis(), "climb")
			box("trim", Vector3(x - inward * 0.25, 0.06, mid), Vector3(0.7, 0.12, to - at - 0.05), Color(0.78, 0.74, 0.68))
			box("gloss", Vector3(x + inward * 0.02, -1.15, mid), Vector3(0.04, 0.5, to - at), Color(0.06, 0.1, 0.06), false, 0.0, true)
		# iron ladder, mooring rings
		for k in 5:
			box("metal", Vector3(x0 + 0.1, -2.2 + k * 0.5, mid), Vector3(0.08, 0.05, 0.7), Color(0.2, 0.2, 0.22), false, 0.0, true)
		at = to
	cell_at(x0, 0).main.floor_rect(P.get_mat("roof"), x0, z0, x1, z1, -2.6, Color(0.16, 0.2, 0.17))
	_solid(Vector3((x0 + x1) / 2, -2.8, (z0 + z1) / 2), Vector3(x1 - x0, 0.4, z1 - z0))
	var water := _sheet([_flat(x0, z0, x1, z1 + 8.0, -0.85)], water_mat.duplicate())
	water.material_override.set_shader_parameter("shore_z", 1e9)
	water.material_override.set_shader_parameter("swell", 0.0)
	water.layers = 2

func _bridges() -> void:
	var x0 := L.CANAL.position.x
	var x1 := L.CANAL.end.x
	for r in L.ROADS:
		if r[1] != r[3]: continue
		var z: float = r[1]
		var half: float = r[4] / 2.0 + 3.0
		var deck := _sheet([_flat(x0, z - half, x1, z + half, 0.004)], ground_mat)
		deck.layers = 4
		_solid(Vector3((x0 + x1) / 2, -0.3, z), Vector3(x1 - x0, 0.6, half * 2.0))
		var mid := (x0 + x1) / 2.0
		box("trim", Vector3(mid, -0.33, z), Vector3(x1 - x0, 0.62, half * 2.0 - 0.1), Color(0.6, 0.56, 0.5))
		# arch underneath, built from short stones
		for i in 12:
			var t := (i + 0.5) / 12.0
			var y := -0.65 - 1.5 * pow(t * 2.0 - 1.0, 2.0)
			for side in [-1.0, 1.0]:
				box("trim", Vector3(x0 + t * (x1 - x0), y - 0.1, z + side * (half - 0.35)), Vector3(2.1, 0.5 - y * 0.15, 0.6), Color(0.68, 0.62, 0.54))
		# railings with lantern posts
		for side in [-1.0, 1.0]:
			var rz: float = z + side * (half - 0.2)
			_solid(Vector3(mid, 0.6, rz), Vector3(x1 - x0, 1.2, 0.25))
			box("metal", Vector3(mid, 1.12, rz), Vector3(x1 - x0, 0.09, 0.14), Color(0.16, 0.14, 0.2))
			box("metal", Vector3(mid, 0.3, rz), Vector3(x1 - x0, 0.06, 0.08), Color(0.16, 0.14, 0.2), false, 0.0, true)
			for i in 61:
				box("metal", Vector3(x0 + i * 0.4, 0.58, rz), Vector3(0.05, 1.1, 0.05), Color(0.16, 0.14, 0.2), false, 0.0, true)
			for x in [x0, mid, x1]:
				box("trim", Vector3(x, 0.75, rz), Vector3(0.55, 1.5, 0.55), Color(0.72, 0.66, 0.56))
				box("glow", Vector3(x, 1.68, rz), Vector3(0.24, 0.34, 0.24), Color(1.0, 0.75, 0.4))

func _sea() -> void:
	# sand sloping into the water, sea bed beyond
	var west := L.BOUNDS.position.x - 500.0
	var east := L.BOUNDS.end.x + 500.0
	var shelf := 152.0
	var deep := -3.4
	for r in [[L.BOUNDS.position.x, L.CANAL.position.x], [L.CANAL.end.x, L.BOUNDS.end.x]]:
		var slope := [Vector3(r[0], deep + 1.0, shelf), Vector3(r[1], deep + 1.0, shelf), Vector3(r[1], 0, SEA_END), Vector3(r[0], 0, SEA_END)]
		var m := _sheet([slope], ground_mat)
		m.layers = 4
		var run := shelf - SEA_END
		var drop := -(deep + 1.0)
		var angle := atan(drop / run)
		_solid(Vector3((r[0] + r[1]) / 2, -drop / 2 - 0.2 * cos(angle), (SEA_END + shelf) / 2 - 0.2 * sin(angle)),
			Vector3(r[1] - r[0], 0.4, sqrt(run * run + drop * drop)), Basis(Vector3.RIGHT, angle))
	var bed := _sheet([_flat(L.BOUNDS.position.x, shelf, L.BOUNDS.end.x, 200.0, deep + 1.0)], ground_mat)
	bed.layers = 4
	_solid(Vector3(0, deep + 0.8, 176), Vector3(L.BOUNDS.size.x, 0.4, 48))
	# invisible breakwater: swimming further out is not possible
	_solid(Vector3(0, 2, 178), Vector3(L.BOUNDS.size.x, 14, 1))
	var quads := []
	var zs := [121.0, 140.0, 170.0, 220.0, 320.0, 520.0, 900.0, 1600.0]
	for j in zs.size() - 1:
		var step := 6.0 if j < 2 else (16.0 if j < 4 else 160.0)
		var x := west
		while x < east:
			var nx := minf(x + step, east)
			quads.append(_flat(x, zs[j], nx, zs[j + 1], -0.55))
			x = nx
	var sea := _sheet(quads, water_mat)
	sea.layers = 2

# hills and fields around the city
func height(x: float, z: float) -> float:
	var dx := maxf(maxf(L.BOUNDS.position.x - x, x - L.BOUNDS.end.x), 0.0)
	var dz := maxf(L.BOUNDS.position.y - z, 0.0)
	var mask := clampf((Vector2(dx, dz).length() - 6.0) / 120.0, 0.0, 1.0)
	var h := mask * pow(_noise.get_noise_2d(x, z) * 0.5 + 0.5, 2.6) * 120.0
	var sea := clampf((z - SEA_END) / 40.0, 0.0, 1.0)
	return lerpf(h, -3.4, sea)

var _noise := FastNoiseLite.new()

func _outer() -> void:
	_noise.seed = L.SEED
	_noise.frequency = 0.0045
	var xs: Array[float] = []
	var zs: Array[float] = []
	for i in range(28, 0, -1): xs.append(L.BOUNDS.position.x - i * 40.0)
	for i in 41: xs.append(L.BOUNDS.position.x + i * L.BOUNDS.size.x / 40.0)
	for i in range(1, 29): xs.append(L.BOUNDS.end.x + i * 40.0)
	for i in range(28, 0, -1): zs.append(L.BOUNDS.position.y - i * 40.0)
	for i in 25: zs.append(L.BOUNDS.position.y + i * (SEA_END - L.BOUNDS.position.y) / 24.0)
	for i in range(1, 9): zs.append(SEA_END + i * 30.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verts := {}
	var count := 0
	var add := func(i: int, j: int) -> int:
		var key := Vector2i(i, j)
		if not verts.has(key):
			st.set_uv(Vector2(xs[i], zs[j]) / 128.0)
			st.add_vertex(Vector3(xs[i], height(xs[i], zs[j]) - 0.03, zs[j]))
			verts[key] = verts.size()
		return verts[key]
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var cx := (xs[i] + xs[i + 1]) / 2.0
			var cz := (zs[j] + zs[j + 1]) / 2.0
			if cx > L.BOUNDS.position.x and cx < L.BOUNDS.end.x and cz > L.BOUNDS.position.y: continue
			var a: int = add.call(i, j)
			var b: int = add.call(i + 1, j)
			var c: int = add.call(i + 1, j + 1)
			var d: int = add.call(i, j + 1)
			for q in [a, b, d, b, c, d]:
				st.add_index(q)
	st.generate_normals()
	st.generate_tangents()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = A.shader("terrain", {"grass": A.tex("grass.jpg"), "grass_n": A.tex("grass_n.jpg"),
		"rock": A.tex("rock.jpg"), "rock_n": A.tex("rock_n.jpg"), "macro": A.tex("clouds.jpg")})
	m.layers = 4
	add_child(m)
	m.create_trimesh_collision()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var spots := 0
	while spots < 900:
		var x := rng.randf_range(-1000, 1000)
		var z := rng.randf_range(-1000, 110)
		if L.BOUNDS.grow(8).has_point(Vector2(x, z)): continue
		var y := height(x, z)
		if y > 45.0 or y < -0.5: continue
		prop("tree", Vector3(x, y, z), rng.randf() * TAU, rng.randf_range(0.8, 1.4), false)
		spots += 1

# ------------------------------------------------------------------ buildings

func _buildings() -> void:
	var builder := Buildings.new()
	for spec in L.buildings():
		var cell := cell_at(spec.x, spec.z)
		var before: int = cell.roofs.size()
		builder.build(spec, cell)
		for i in range(before, cell.roofs.size()):
			roof_spots.append(cell.roofs[i])
		# a wall at street level for graffiti-like symbols
		if spec.kind in ["old", "brick", "shed", "massiv"]:
			var f: Array = Buildings.front(spec)
			var b := Basis(Vector3.UP, f[1] + PI)
			var back: float = (spec.d if spec.face % 2 == 0 else spec.w) / 2.0
			wall_spots.append({"pos": Vector3(spec.x, 2.2, spec.z) + b * Vector3(0, 0, back + 0.04), "normal": b * Vector3(0, 0, 1)})

func _highway() -> void:
	var z := L.HIGHWAY_Z
	var y := L.HIGHWAY_Y
	var x := L.BOUNDS.position.x
	var asphalt := Color(0.14, 0.14, 0.155)
	while x < L.BOUNDS.end.x - 1.0:
		var w := minf(30.0, L.BOUNDS.end.x - x)
		var mid := x + w / 2.0
		box("roof", Vector3(mid, y - 0.4, z), Vector3(w, 0.8, 13.0), asphalt, true)
		box("trim", Vector3(mid, y - 1.05, z), Vector3(w, 0.5, 6.0), Color(0.6, 0.58, 0.55))
		for side in [-1.0, 1.0]:
			# barriers, gapped where the ramps join
			var open: bool = side > 0 and ((mid > -212.0 and mid < -182.0) or (mid > 242.0 and mid < 272.0))
			if not open:
				box("trim", Vector3(mid, y + 0.5, z + side * 6.3), Vector3(w, 1.0, 0.4), Color(0.72, 0.7, 0.66), true)
			box("glow", Vector3(mid, y + 0.015, z + side * 5.4), Vector3(w, 0.01, 0.16), Color(0.55, 0.55, 0.5), false, 0.0, true)
		for k in 5:
			box("glow", Vector3(x + 3.0 + k * 6.0, y + 0.015, z), Vector3(3.0, 0.01, 0.16), Color(0.65, 0.5, 0.08), false, 0.0, true)
		if absf(mid - 192.0) > 20.0:
			box("trim", Vector3(mid, (y - 1.3) / 2.0, z), Vector3(1.6, y - 1.3, 2.6), Color(0.62, 0.6, 0.57), true)
			box("trim", Vector3(mid, y - 1.55, z), Vector3(2.2, 0.55, 9.0), Color(0.62, 0.6, 0.57))
		x += w
	# two access ramps running alongside
	for ramp in [[-260.0, -200.0, 1.0], [320.0, 260.0, -1.0]]:
		var from: float = ramp[0]
		var to: float = ramp[1]
		var length := absf(to - from)
		var angle := atan(y / length) * signf(to - from)
		var basis := Basis(Vector3.BACK, angle)
		var centre := Vector3((from + to) / 2.0, y / 2.0, z + 9.5) - basis * Vector3(0, 0.3, 0)
		var size := Vector3(sqrt(length * length + y * y), 0.6, 6.0)
		var m := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		m.mesh = mesh
		m.material_override = A.std(asphalt, 0.9, 0.0, "asphalt.jpg", "asphalt_n.jpg", 8.0)
		m.transform = Transform3D(basis, centre)
		add_child(m)
		_solid(centre, size, basis)
		for side in [-1.0, 1.0]:
			var rail := Transform3D(basis, centre + basis * Vector3(0, 0.75, side * 3.1))
			if side > 0:
				var r := MeshInstance3D.new()
				var rm := BoxMesh.new()
				rm.size = Vector3(size.x, 0.9, 0.3)
				r.mesh = rm
				r.material_override = P.get_mat("trim")
				r.transform = rail
				add_child(r)
				_solid(rail.origin, rm.size, basis)
		var sign := signf(to - from)
		box("roof", Vector3(to + sign * 6.0, y - 0.3, z + 9.5), Vector3(12.0, 0.6, 6.4), asphalt, true)
		box("trim", Vector3(to + sign * 6.0, y + 0.45, z + 12.7), Vector3(12.0, 0.9, 0.3), Color(0.72, 0.7, 0.66), true)
		box("trim", Vector3(to + sign * 6.0, (y - 0.6) / 2.0, z + 9.5), Vector3(1.4, y - 0.6, 1.4), Color(0.62, 0.6, 0.57), true)

# underground car park with a ramp down from the plaza
func _car_park() -> void:
	var y := -L.PARKING_DEPTH
	var floor_col := Color(0.2, 0.2, 0.22)
	var wall_col := Color(0.62, 0.6, 0.55)
	var x0 := -46.0
	var x1 := 46.0
	var z0 := -206.0
	var z1 := -166.0
	box("roof", Vector3(0, y - 0.3, (z0 + z1) / 2), Vector3(x1 - x0, 0.6, z1 - z0), floor_col, true)
	box("roof", Vector3(50, y - 0.3, -203), Vector3(8, 0.6, 6), floor_col, true)
	for w in [[Vector3(0, y / 2 - 0.2, z0 - 0.2), Vector3(x1 - x0, -y - 0.4, 0.4)], [Vector3(0, y / 2 - 0.2, z1 + 0.2), Vector3(x1 - x0, -y - 0.4, 0.4)],
			[Vector3(x0 - 0.2, y / 2 - 0.2, (z0 + z1) / 2), Vector3(0.4, -y - 0.4, z1 - z0)], [Vector3(x1 + 0.2, y / 2 - 0.2, (-200 + z1) / 2.0), Vector3(0.4, -y - 0.4, z1 + 200.0)],
			[Vector3(50, y / 2 - 0.2, -206.2), Vector3(8, -y - 0.4, 0.4)], [Vector3(54.2, y / 2, -187), Vector3(0.4, -y, 38)],
			[Vector3(47.8, y / 2, -187), Vector3(0.4, -y, 26)]]:
		box("trim", w[0], w[1], wall_col, true)
	# the ramp: from the plaza (z = -174) down to the passage (z = -200)
	var run := 26.0
	var angle := atan(L.PARKING_DEPTH / run)
	var basis := Basis(Vector3.RIGHT, -angle)
	var size := Vector3(6.0, 0.5, sqrt(run * run + L.PARKING_DEPTH * L.PARKING_DEPTH))
	var centre := Vector3(51, y / 2, -187) - basis * Vector3(0, 0.25, 0)
	cell_at(51, -187).main.quad(P.get_mat("roof"), Vector3(48, 0, -174), Vector3(54, 0, -174), Vector3(54, y, -200), Vector3(48, y, -200), floor_col)
	_solid(centre, size, basis)
	# railing around the opening
	for r in [[Vector3(47.9, 0.55, -187), Vector3(0.12, 1.1, 26)], [Vector3(54.1, 0.55, -187), Vector3(0.12, 1.1, 26)], [Vector3(51, 0.55, -200.1), Vector3(6.3, 1.1, 0.12)]]:
		box("metal", r[0], r[1], Color(0.85, 0.65, 0.1), true)
	box("gloss", Vector3(51, 2.9, -200.1), Vector3(6.3, 0.7, 0.2), Color(0.05, 0.12, 0.3))
	for x in [48.2, 53.8]:
		box("metal", Vector3(x, 1.5, -200.1), Vector3(0.15, 3.0, 0.15), Color(0.3, 0.3, 0.32))
	_label("P  AVTOPARK", Vector3(51, 2.9, -199.98), 0.0, 0.42, Color(0.9, 0.95, 1.0))
	# pillars, bay lines, ceiling strip lights
	for x in range(-36, 40, 12):
		for z in [-196.0, -176.0]:
			box("trim", Vector3(x, y / 2 - 0.2, z), Vector3(0.7, -y - 0.4, 0.7), wall_col, true)
			box("glow", Vector3(x, y + 1.1, z), Vector3(0.74, 0.25, 0.74), Color(0.8, 0.62, 0.05), false, 0.0, true)
		box("glow", Vector3(x + 6, -0.44, -186), Vector3(0.25, 0.04, 14), Color(0.92, 0.95, 1.0))
	for i in range(-15, 16):
		for z in [-202.5, -169.5]:
			box("glow", Vector3(i * 3.0, y + 0.012, z), Vector3(0.1, 0.01, 5.0), Color(0.5, 0.5, 0.46), false, 0.0, true)
	for x in [-33.0, -11.0, 11.0, 33.0]:
		var l := OmniLight3D.new()
		l.position = Vector3(x, -1.0, -186)
		l.omni_range = 16.0
		l.light_energy = 1.6
		l.light_color = Color(0.85, 0.9, 1.0)
		l.distance_fade_enabled = true
		l.distance_fade_begin = 50.0
		l.distance_fade_length = 15.0
		add_child(l)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in 18:
		var x := -43.5 + 3.0 * rng.randi_range(0, 29)
		var z := -202.5 if rng.randf() < 0.5 else -169.5
		prop("car_lod", Vector3(x, y, z), 0.0 if z < -186.0 else PI, 1.0, false)

func _label(text: String, pos: Vector3, yaw: float, size: float, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = load("res://fonts/Nunito.ttf")
	l.font_size = 96
	l.pixel_size = size / 110.0
	l.modulate = color
	l.outline_size = 8
	l.position = pos
	l.rotation.y = yaw
	l.visibility_range_end = 90.0
	cell_at(pos.x, pos.z).node.add_child(l)

# ------------------------------------------------------------------ props

func prop(kind: String, pos: Vector3, yaw := 0.0, size := 1.0, collide := true) -> void:
	var key := [Vector2i(floori(pos.x / CELL), floori(pos.z / CELL)), kind]
	if not _props.has(key): _props[key] = []
	_props[key].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), pos))
	if kind == "lamp": lamp_heads.append(pos + Vector3(0, 4.2, 0.85).rotated(Vector3.UP, yaw) * size)
	var info: Array = PROPS[kind]
	if collide and info[2] > 0.0:
		var c := CollisionShape3D.new()
		var s := CylinderShape3D.new()
		s.radius = info[2]
		s.height = info[3]
		c.shape = s
		c.position = pos + Vector3(0, info[3] / 2.0, 0)
		cell_at(pos.x, pos.z).body.add_child(c)

# all the parts of a model as one mesh, one surface per part
func prop_mesh(kind: String) -> Mesh:
	if _prop_meshes.has(kind): return _prop_meshes[kind]
	var inst := A.model(load("res://models/%s.glb" % kind))
	var parts := inst.find_children("*", "MeshInstance3D", true, false)
	var result: Mesh
	if parts.size() == 1 and _relative(parts[0], inst).is_equal_approx(Transform3D.IDENTITY):
		result = parts[0].mesh
	else:
		var out := ArrayMesh.new()
		var by_mat := {}
		for part: MeshInstance3D in parts:
			var xform := _relative(part, inst)
			for i in part.mesh.get_surface_count():
				var m := part.mesh.surface_get_material(i)
				if not by_mat.has(m):
					by_mat[m] = SurfaceTool.new()
					by_mat[m].begin(Mesh.PRIMITIVE_TRIANGLES)
				by_mat[m].append_from(part.mesh, i, xform)
		for m in by_mat:
			by_mat[m].commit(out)
			out.surface_set_material(out.get_surface_count() - 1, m)
		result = out
	inst.free()
	if kind == "car_lod":
		for i in result.get_surface_count():
			var m: Material = result.surface_get_material(i)
			if m and m.resource_name == "paint":
				# every parked car takes its colour from the instance
				var paint: StandardMaterial3D = m.duplicate()
				paint.vertex_color_use_as_albedo = true
				paint.albedo_color = Color.WHITE
				paint.clearcoat_enabled = true
				result.surface_set_material(i, paint)
	_prop_meshes[kind] = result
	return result

static func _relative(node: Node3D, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != root and n != null:
		if n is Node3D: t = n.transform * t
		n = n.get_parent()
	return t

const PAINTS := [Color(0.55, 0.012, 0.012), Color(0.02, 0.1, 0.45), Color(0.75, 0.5, 0.02), Color(0.8, 0.8, 0.82), Color(0.015, 0.25, 0.12), Color(0.03, 0.03, 0.04), Color(0.35, 0.05, 0.45)]

func _commit_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for key in _props:
		var kind: String = key[1]
		var list: Array = _props[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = kind == "car_lod"
		mm.mesh = prop_mesh(kind)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
			if mm.use_colors: mm.set_instance_color(i, PAINTS[rng.randi() % PAINTS.size()])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		if not PROPS[kind][1]: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_prop_nodes.append([node, kind])
		if kind == "tree_hi":
			# the same trees with the light mesh, for the distance
			var far := MultiMesh.new()
			far.transform_format = MultiMesh.TRANSFORM_3D
			far.mesh = prop_mesh("tree")
			far.instance_count = list.size()
			for i in list.size():
				far.set_instance_transform(i, list[i])
			var low := MultiMeshInstance3D.new()
			low.multimesh = far
			add_child(low)
			_prop_nodes.append([low, "tree_far"])

# ------------------------------------------------------------------ street furniture

func _clear_of_roads(p: Vector2, skip: Array) -> bool:
	for r in L.ROADS:
		if r != skip and L.road_rect(r).grow(2.5).has_point(p): return false
	return not L.CANAL.grow(1.5).has_point(p) and not L.RAMP.grow(2.0).has_point(p)

func _clear_of_entries(p: Vector2) -> bool:
	for e in L.ENTERABLE:
		if Rect2(e.x - e.w / 2 - 1.0, e.z - e.d / 2 - 3.0, e.w + 2.0, e.d + 6.0).has_point(p): return false
	return true

func _street_furniture() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = L.SEED + 1
	for r in L.ROADS:
		var horizontal: bool = r[1] == r[3]
		var from: float = r[0] if horizontal else r[1]
		var to: float = r[2] if horizontal else r[3]
		var line: float = r[1] if horizontal else r[0]
		var half: float = r[4] / 2.0
		var at := from + 8.0
		var n := 0
		while at < to - 4.0:
			for side in [-1.0, 1.0]:
				var lamp_side: bool = (n % 2 == 0) == (side < 0)
				var off: float = line + side * (half + 0.7)
				var pos := Vector3(at, 0, off) if horizontal else Vector3(off, 0, at)
				var yaw: float = (PI if side > 0 else 0.0) if horizontal else (-PI / 2 if side > 0 else PI / 2)
				var flat := Vector2(pos.x, pos.z)
				if not _clear_of_roads(flat, r) or not _clear_of_entries(flat): continue
				if lamp_side:
					prop("lamp", pos, yaw)
				elif pos.x < 64.0 or pos.z > 40.0 or (pos.x > 318.0 and pos.x < 402.0):
					prop("tree", pos, rng.randf() * TAU, rng.randf_range(0.6, 0.85))
				elif rng.randf() < 0.4:
					prop("bin" if rng.randf() < 0.5 else "hydrant", pos, yaw)
			at += 13.0
			n += 1
	# traffic lights at the busier junctions
	for h in [45.0, -45.0, -130.0, -215.0, -300.0]:
		for v in [-60.0, 60.0, 150.0, 230.0, 320.0]:
			if v > -60.0 and h == -130.0 and v < 60.0: continue
			prop("trafficlight", Vector3(v - 4.8, 0, h - 4.8), 0.0)
			prop("trafficlight", Vector3(v + 4.8, 0, h + 4.8), PI)
	for p in [Vector3(14, 0, 39.4), Vector3(230, 0, 39.4), Vector3(-260, 0, 39.4), Vector3(105, 0, -50.6)]:
		prop("busstop", p, 0.0)
	for p in [Vector3(-14, 0, -39.4), Vector3(-150, 0, 50.6), Vector3(350, 0, -39.6)]:
		prop("busstop", p, PI)
	# parked cars along the kerbs
	for r in [L.ROADS[0], L.ROADS[2], L.ROADS[3], L.ROADS[4], L.ROADS[14], L.ROADS[15]]:
		var horizontal: bool = r[1] == r[3]
		var from: float = (r[0] if horizontal else r[1]) + 20.0
		var to: float = (r[2] if horizontal else r[3]) - 10.0
		var line: float = r[1] if horizontal else r[0]
		var at := from
		while at < to:
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var off: float = line + side * (r[4] / 2.0 - 1.2)
			var pos := Vector3(at, 0, off) if horizontal else Vector3(off, 0, at)
			var flat := Vector2(pos.x, pos.z)
			var bus_loop := absf(pos.x) < 66.0 and absf(pos.z) < 52.0
			# never in a lane that traffic drives along
			if _clear_of_roads(flat, r) and not bus_loop and not _driven(horizontal, line, at):
				prop("car_lod", pos, (PI / 2 if horizontal else 0.0) + (PI if side < 0 else 0.0), 1.0, false)
				_solid(pos + Vector3(0, 0.7, 0), Vector3(2.5, 1.4, 5.0), Basis(Vector3.UP, PI / 2 if horizontal else 0.0))
			at += rng.randf_range(16.0, 44.0)

func _driven(horizontal: bool, line: float, at: float) -> bool:
	for loop in load("res://city.gd").TRAFFIC:
		var along := [loop[0], loop[1]] if horizontal else [loop[2], loop[3]]
		var edges := [loop[2], loop[3]] if horizontal else [loop[0], loop[1]]
		if line in edges and at > along[0] - 4.0 and at < along[1] + 4.0: return true
	return false

# ------------------------------------------------------------------ districts

func _districts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = L.SEED + 2
	# the central square keeps its fountain, benches and cafés
	for x in [-1.0, 1.0]:
		for z in [-18.0, -3.0, 12.0]:
			prop("bench", Vector3(x * 23.0, 0, z), -x * PI / 2)
			prop("bin", Vector3(x * 23.2, 0, z + 2.0))
		for z in [-24.0, 18.0]:
			prop("planter", Vector3(x * 20.0, 0, z))
			prop("flowers", Vector3(x * 20.0, 0.5, z), 0.0, 1.8)
			prop("flowers", Vector3(x * 20.0 + 0.35, 0.5, z + 0.3), 2.0, 1.5)
		for i in 6:
			prop("bollard", Vector3(x * 37.6, 0, -37.0 + i * 3.0))
		for z in [-31.0, -20.0, -9.0, 2.0, 13.0, 24.0, 33.0]:
			prop("tree_hi", Vector3(x * 46.0, 0, z), rng.randf() * TAU, rng.randf_range(0.75, 1.0))
			prop("tree", Vector3(x * 46.0, 0, z), 0.0, 0.001, false)
			for k in 2:
				prop("bush", Vector3(x * 46.0 + rng.randf_range(-2.0, 2.0), 0, z + rng.randf_range(-2.5, 2.5)), rng.randf() * TAU, rng.randf_range(0.7, 1.2))
		for p in [Vector3(x * 22, 0, -21), Vector3(x * 22, 0, 17)]:
			prop("lamp", p, PI / 2 if x < 0 else -PI / 2)
	var fountain := A.model(load("res://models/fountain.glb"))
	fountain.position = Vector3(-18, 0, -15)
	add_child(fountain)
	_solid(Vector3(-18, 0.35, -15), Vector3(4.4, 0.7, 4.4))
	_solid(Vector3(-18, 1.3, -15), Vector3(1.1, 2.6, 1.1))
	for p in [Vector3(-33, 0, 23), Vector3(-24, 0, 23), Vector3(-5.5, 0, -23), Vector3(5.5, 0, -23)]:
		prop("cafeset", p)
	# sea front: palms, lamps, benches facing the water, beach sets
	for x in range(-450, 451, 22):
		var fx := float(x) + rng.randf_range(-3, 3)
		if L.CANAL.grow(3.0).has_point(Vector2(fx, 55.0)): continue
		prop("palm", Vector3(fx, 0, 71.0), rng.randf() * TAU, rng.randf_range(0.85, 1.2))
		prop("lamp", Vector3(fx + 11.0, 0, 68.0), PI)
		if rng.randf() < 0.7:
			prop("bench", Vector3(fx + 6.0, 0, 67.0), 0.0)
		if rng.randf() < 0.75:
			prop("beachset", Vector3(fx + 3.0, 0, rng.randf_range(84.0, 110.0)), PI + rng.randf_range(-0.3, 0.3))
		for k in 2:
			prop("flowers", Vector3(fx + rng.randf_range(-6, 6), 0, 71.0), rng.randf() * TAU, rng.randf_range(1.0, 1.6))
	# old town lanes: planters, café tables, lanterns
	for i in 70:
		var p := Vector3(rng.randf_range(-288, -72), 0, rng.randf_range(-288, -62))
		if _free(p, 0.9):
			prop(["planter", "bench", "bin", "cafeset", "bush"][rng.randi() % 5], p, rng.randf() * TAU)
			if i % 3 == 0: alley_spots.append(p)
	for p in [Vector3(-178, 0, -172), Vector3(-105, 0, -100)]:
		for k in 4:
			var at: Vector3 = p + Vector3(9, 0, 0).rotated(Vector3.UP, TAU * k / 4 + 0.4)
			prop("lamp", at, TAU * k / 4 + 0.4 - PI / 2)
			alley_spots.append(at)
	# courtyards between the apartment slabs
	for i in 160:
		var p := Vector3(rng.randf_range(-394, -306), 0, rng.randf_range(-292, -52))
		if _free(p, 1.2) and L.ROADS.all(func(r): return not L.road_rect(r).grow(3.5).has_point(Vector2(p.x, p.z))):
			var roll := rng.randf()
			if roll < 0.45: prop("tree", p, rng.randf() * TAU, rng.randf_range(0.7, 1.0))
			elif roll < 0.8: prop("bush", p, rng.randf() * TAU, rng.randf_range(0.8, 1.4))
			elif roll < 0.9: prop("bench", p, rng.randf() * TAU)
			else: prop("flowers", p, rng.randf() * TAU, 1.5)
	# lawns of the suburbs
	for bx in [[-394.0, -306.0], [-294.0, -221.0], [-209.0, -131.0]]:
		for cz in [-24.0, 24.0]:
			var x: float = bx[0] + 10.0
			while x < bx[1] - 6.0:
				var toward := signf(cz)
				for k in range(-3, 4):
					if k != 0: prop("fence", Vector3(x + k * 2.1, 0, cz + toward * 11.0))
				prop("tree", Vector3(x + 9.5, 0, cz - toward * rng.randf_range(2.0, 8.0)), rng.randf() * TAU, rng.randf_range(0.7, 1.0))
				for k in 3:
					prop("flowers", Vector3(x + rng.randf_range(-6, 6), 0, cz + toward * rng.randf_range(7.0, 10.0)), rng.randf() * TAU, 1.3)
				x += 19.0
	# playground quarter: the old houses' gardens
	for i in 6:
		var p := Vector3(-84 - (i % 2) * 22, 0, -30 + (i / 2) * 28)
		for k in range(-2, 3):
			prop("fence", p + Vector3(k * 2.1, 0, -10))
		for k in 3:
			prop("fence", p + Vector3(-6, 0, -9 + k * 2.1), PI / 2)
			prop("fence", p + Vector3(6, 0, -9 + k * 2.1), PI / 2)
		for k in 5:
			prop("flowers", p + Vector3(-4 + k * 2.0, 0, -8.8), k * 1.7, 1.3)
	# parkland behind the north quarter
	for i in 320:
		var p := Vector3(rng.randf_range(-466, 56), 0, rng.randf_range(-436, -398))
		if _free(p, 1.0) and L.ROADS.all(func(r): return not L.road_rect(r).grow(3.0).has_point(Vector2(p.x, p.z))):
			prop("tree" if rng.randf() < 0.6 else "bush", p, rng.randf() * TAU, rng.randf_range(0.8, 1.3))
	for i in 90:
		var p := Vector3(rng.randf_range(70, 460), 0, rng.randf_range(-430, -310))
		if _free(p, 1.0) and L.ROADS.all(func(r): return not L.road_rect(r).grow(3.0).has_point(Vector2(p.x, p.z))):
			prop("rock", p, rng.randf() * TAU, rng.randf_range(0.4, 1.3))

# nothing solid already there
func _free(p: Vector3, radius: float) -> bool:
	if not _clear_of_entries(Vector2(p.x, p.z)): return false
	for spec in _specs():
		if Rect2(spec.x - spec.w / 2 - radius, spec.z - spec.d / 2 - radius, spec.w + radius * 2, spec.d + radius * 2).has_point(Vector2(p.x, p.z)): return false
	return true

var _spec_cache: Array = []
func _specs() -> Array:
	if _spec_cache.is_empty(): _spec_cache = L.buildings()
	return _spec_cache

# ------------------------------------------------------------------ landmarks

func _landmarks() -> void:
	_old_wall()
	_tower()
	_ferris_wheel()
	_gas_station()
	for p in [Vector3(130, 0, -420), Vector3(190 + 40, 0, -415), Vector3(300, 0, -360), Vector3(370, 0, -418), Vector3(440, 0, -340), Vector3(180 - 40, 0, -370)]:
		_pumpjack(p)
	# storage tanks and pipes of the oil district
	for p in [Vector3(350, 0, -360), Vector3(372, 0, -350), Vector3(430, 0, -420)]:
		var cell := cell_at(p.x, p.z)
		cell.main.cylinder(P.get_mat("metal"), p, 8.0, 10.0, Color(0.75, 0.76, 0.78), 24)
		cell.main.dome(P.get_mat("metal"), p + Vector3(0, 10, 0), 8.0, 2.2, Color(0.66, 0.68, 0.72), 24, 4)
		cell.main.cylinder(P.get_mat("gloss"), p + Vector3(0, 6.5, 0), 8.05, 1.2, Color(0.7, 0.12, 0.1), 24, -1.0, false)
		_solid(p + Vector3(0, 5, 0), Vector3(12.5, 10, 12.5))
	for i in 24:
		if L.on_road(Vector2(100.0 + i * 12.0, -316.0), 6.0): continue
		box("metal", Vector3(100.0 + i * 12.0, 0.7, -316.0), Vector3(12.0, 0.6, 0.6), Color(0.5, 0.3, 0.15), true)
		box("trim", Vector3(100.0 + i * 12.0, 0.2, -316.0), Vector3(0.8, 0.4, 0.9), Color(0.5, 0.5, 0.5))

# a stretch of old fortress wall with gates and round towers
func _old_wall() -> void:
	var color := Color(0.82, 0.68, 0.46)
	var z := -292.2
	var x := -290.0
	while x < -72.0:
		var gate := absf(fposmod(x + 290.0, 72.0) - 36.0) < 4.0
		if not gate:
			box("trim", Vector3(x + 2.0, 2.6, z), Vector3(4.0, 5.2, 1.8), color, true)
			for k in [-1.2, 0.4]:
				box("trim", Vector3(x + 2.0 + k, 5.55, z + 0.6), Vector3(0.8, 0.7, 0.5), color)
		else:
			box("trim", Vector3(x + 2.0, 4.9, z), Vector3(4.0, 0.9, 2.0), color.darkened(0.1))
		x += 4.0
	for tx in [-290.0, -218.0, -146.0, -74.0]:
		var cell := cell_at(tx, z)
		cell.main.cylinder(P.get_mat("trim"), Vector3(tx, 0, z), 2.6, 7.4, color.darkened(0.05), 18)
		for k in 10:
			var a := TAU * k / 10
			cell.near.box(P.get_mat("trim"), Vector3(tx + sin(a) * 2.45, 7.75, z + cos(a) * 2.45), Vector3(0.8, 0.7, 0.5), color, a)
		_solid(Vector3(tx, 3.7, z), Vector3(4.4, 7.4, 4.4))
		roof_spots.append({"pos": Vector3(tx, 7.4, z + 2.0), "out": Vector3(0, 0, 1)})

# "Badımcan Bürcü": a stone tower with a buttress, on the old-town square
func _tower() -> void:
	var p := Vector3(-178, 0, -172)
	var color := Color(0.86, 0.72, 0.5)
	var cell := cell_at(p.x, p.z)
	cell.main.cylinder(P.get_mat("trim"), p, 5.6, 17.0, color, 28, 5.0)
	for i in 8:
		cell.main.cylinder(P.get_mat("trim"), p + Vector3(0, 1.9 + i * 1.9, 0), 5.72 - i * 0.075, 0.22, color.lightened(0.12), 28, -1.0, false)
	cell.main.box(P.get_mat("trim"), p + Vector3(5.6, 8.0, 0), Vector3(4.2, 16.0, 2.6), color.darkened(0.08))
	cell.main.cylinder(P.get_mat("trim"), p + Vector3(0, 17.0, 0), 5.4, 0.7, color.darkened(0.15), 28)
	for k in 16:
		var a := TAU * k / 16
		cell.near.box(P.get_mat("trim"), p + Vector3(sin(a) * 5.15, 18.15, cos(a) * 5.15), Vector3(0.9, 0.9, 0.5), color, a)
	for i in 4:
		cell.near.box(P.get_mat("gloss"), p + Vector3(0, 4.0 + i * 3.4, 5.42 - i * 0.14), Vector3(0.4, 1.3, 0.3), Color(0.06, 0.05, 0.08))
	cell.near.box(P.get_mat("wood"), p + Vector3(0, 1.3, 5.55), Vector3(1.6, 2.6, 0.3), Color(0.4, 0.24, 0.14))
	_solid(p + Vector3(0, 8.5, 0), Vector3(8.6, 17, 8.6))
	roof_spots.append({"pos": p + Vector3(0, 17.7, 4.6), "out": Vector3(0, 0, 1)})
	_label("BADIMCAN BÜRCÜ", p + Vector3(0, 3.2, 5.75), 0.0, 0.42, Color(1.0, 0.9, 0.65))

func _ferris_wheel() -> void:
	var at := Vector3(128, 0, -18)
	var hub := Vector3(0, 17.0, 0)
	_wheel = Node3D.new()
	_wheel.position = at + hub
	_wheel.rotation.y = -PI / 2
	add_child(_wheel)
	var m := Mesher.new()
	var r := 14.0
	var steel: Material = P.get_mat("metal")
	var white := Color(0.85, 0.86, 0.9)
	for side in [-0.9, 0.9]:
		for i in 32:
			var a := TAU * i / 32
			var b := TAU * (i + 1) / 32
			var pa := Vector3(sin(a) * r, cos(a) * r, side)
			var pb := Vector3(sin(b) * r, cos(b) * r, side)
			_beam(m, steel, pa, pb, 0.22, white)
			_beam(m, steel, pa * Vector3(0.55, 0.55, 1), pb * Vector3(0.55, 0.55, 1), 0.12, white)
		for i in 16:
			var a := TAU * i / 16
			_beam(m, steel, Vector3(0, 0, side), Vector3(sin(a) * r, cos(a) * r, side), 0.12, white)
	for i in 16:
		var a := TAU * i / 16
		m.box(P.get_mat("glow"), Vector3(sin(a) * (r + 0.25), cos(a) * (r + 0.25), 0), Vector3(0.3, 0.3, 2.0), Color.from_hsv(i / 16.0, 0.75, 1.0))
	m.cylinder(steel, Vector3(0, -0.6, 0), 1.2, 1.2, Color(0.6, 0.2, 0.7), 12)
	m.commit(_wheel)
	for i in 16:
		var car := Node3D.new()
		car.name = "Gondola%d" % i
		var g := Mesher.new()
		var tint := Color.from_hsv(i / 16.0, 0.6, 0.9)
		g.box(P.get_mat("gloss"), Vector3(0, -1.5, 0), Vector3(1.6, 0.9, 1.5), tint, 0.0, true)
		g.box(P.get_mat("gloss"), Vector3(0, -0.35, 0), Vector3(1.75, 0.18, 1.65), tint, 0.0, true)
		for k in [-0.7, 0.7]:
			g.box(steel, Vector3(k, -0.85, 0.65), Vector3(0.08, 0.9, 0.08), white)
			g.box(steel, Vector3(k, -0.85, -0.65), Vector3(0.08, 0.9, 0.08), white)
		g.commit(car)
		var a := TAU * i / 16
		car.position = Vector3(sin(a) * r, cos(a) * r, 0)
		_wheel.add_child(car)
	for side in [-1.0, 1.0]:
		for lean in [-1.0, 1.0]:
			var foot := at + Vector3(side * 1.8, 0, lean * 7.0)
			var top := at + hub + Vector3(side * 1.8, 0, 0)
			_beam(cell_at(at.x, at.z).main, steel, foot, top, 0.5, Color(0.55, 0.2, 0.65))
			_solid(foot + Vector3(0, 1.5, -lean * 0.6), Vector3(0.8, 3.0, 1.6))

static func _beam(m, mat: Material, a: Vector3, b: Vector3, thick: float, color: Color) -> void:
	var d := b - a
	var basis := Basis(Quaternion(Vector3.UP, d.normalized()))
	var mid := (a + b) / 2.0
	var h := Vector3(thick / 2.0, d.length() / 2.0, thick / 2.0)
	var p := func(x: float, y: float, z: float) -> Vector3:
		return mid + basis * Vector3(x * h.x, y * h.y, z * h.z)
	m.quad(mat, p.call(-1, -1, 1), p.call(1, -1, 1), p.call(1, 1, 1), p.call(-1, 1, 1), color)
	m.quad(mat, p.call(1, -1, -1), p.call(-1, -1, -1), p.call(-1, 1, -1), p.call(1, 1, -1), color)
	m.quad(mat, p.call(1, -1, 1), p.call(1, -1, -1), p.call(1, 1, -1), p.call(1, 1, 1), color)
	m.quad(mat, p.call(-1, -1, -1), p.call(-1, -1, 1), p.call(-1, 1, 1), p.call(-1, 1, -1), color)

func _gas_station() -> void:
	var at := Vector3(256, 0, -33)
	box("gloss", at + Vector3(0, 5.0, 0), Vector3(22, 0.9, 13), Color(0.55, 0.12, 0.62))
	box("glow", at + Vector3(0, 4.52, 0), Vector3(20, 0.05, 11), Color(1.0, 0.96, 0.85))
	_label("BADBENZİN", at + Vector3(0, 5.0, 6.55), 0.0, 0.8, Color(1.0, 0.9, 0.4))
	for x in [-9.0, 9.0]:
		box("metal", at + Vector3(x, 2.3, 0), Vector3(0.6, 4.6, 0.6), Color(0.85, 0.85, 0.88), true)
	for x in [-4.0, 4.0]:
		box("trim", at + Vector3(x, 0.12, 0), Vector3(1.6, 0.24, 5.0), Color(0.7, 0.7, 0.7), true)
		for z in [-1.2, 1.2]:
			box("gloss", at + Vector3(x, 1.0, z), Vector3(0.7, 1.6, 0.6), Color(0.85, 0.15, 0.12), true)
			box("glow", at + Vector3(x, 1.45, z + 0.31), Vector3(0.45, 0.3, 0.02), Color(0.3, 1.0, 0.5), false, 0.0, true)

func _pumpjack(p: Vector3) -> void:
	var rust := Color(0.32, 0.18, 0.1)
	var yellow := Color(0.85, 0.6, 0.08)
	box("roof", p + Vector3(0, 0.25, 0), Vector3(3.0, 0.5, 9.0), Color(0.35, 0.33, 0.3), true)
	var cell := cell_at(p.x, p.z)
	for s in [-1.0, 1.0]:
		_beam(cell.main, P.get_mat("metal"), p + Vector3(s * 1.0, 0.5, -1.2), p + Vector3(s * 0.25, 5.0, 0), 0.3, rust)
		_beam(cell.main, P.get_mat("metal"), p + Vector3(s * 1.0, 0.5, 1.2), p + Vector3(s * 0.25, 5.0, 0), 0.3, rust)
	box("metal", p + Vector3(0, 1.1, -3.0), Vector3(1.6, 1.2, 1.8), rust, true)
	var head := Node3D.new()
	head.position = p + Vector3(0, 5.1, 0)
	add_child(head)
	var m := Mesher.new()
	m.box(P.get_mat("metal"), Vector3(0, 0, 0.3), Vector3(0.45, 0.55, 7.4), yellow, 0.0, true)
	m.box(P.get_mat("metal"), Vector3(0, -0.7, 4.1), Vector3(0.6, 1.9, 0.8), yellow, 0.0, true)
	m.box(P.get_mat("metal"), Vector3(0, -0.3, -3.1), Vector3(1.1, 1.3, 1.0), rust, 0.0, true)
	m.cylinder(P.get_mat("metal"), Vector3(0, -4.6, 4.45), 0.05, 3.9, Color(0.6, 0.6, 0.62), 6)
	m.commit(head)
	_jacks.append(head)

# ------------------------------------------------------------------ finishing

func _commit() -> void:
	for cell in cells.values():
		var m: MeshInstance3D = cell.main.commit(cell.node, true)
		if m: _main_nodes.append(m)
		var n: MeshInstance3D = cell.near.commit(cell.node, false, 120.0)
		if n: _detail_nodes.append(n)
		# the vertex lists are in the meshes now; keeping a second copy costs a phone a lot of memory
		cell.main.surfaces.clear()
		cell.near.surfaces.clear()
	_commit_props()

func apply_quality() -> void:
	var detail: int = Settings.get_value("geometry_detail")
	var vegetation: int = Settings.get_value("vegetation")
	var view: float = Settings.get_value("view_distance")
	for n: MeshInstance3D in _detail_nodes:
		n.visibility_range_end = [60.0, 90.0, 140.0, 210.0][detail]
		n.visibility_range_end_margin = 10.0
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if detail >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for entry in _prop_nodes:
		var node: MultiMeshInstance3D = entry[0]
		var kind: String = entry[1]
		var scale: float = [0.55, 0.75, 1.0, 1.35, 1.7][vegetation]
		# only the closest trees use the detailed model
		var near_end: float = PROPS.tree_hi[0] * scale
		if kind == "tree_far":
			node.visibility_range_begin = near_end if vegetation >= 2 else 0.0
			node.visibility_range_end = view
			continue
		node.visibility_range_end = minf(PROPS[kind][0] * scale, view)
		node.visible = not (kind in ["flowers", "bush"] and vegetation == 0)
		if kind == "tree_hi": node.visible = vegetation >= 2
	for m: MeshInstance3D in _main_nodes:
		m.visibility_range_end = view + CELL
	var lq: int = Settings.get_value("light_quality")
	_light_count = [0, 6, 12, 16][lq]

# real lights follow the camera from lamp to lamp
func _process(dt: float) -> void:
	var t: float = main.world.time
	_wheel.rotation.z = t * 0.12
	for i in _wheel.get_child_count():
		var c := _wheel.get_child(i)
		if c.name.begins_with("Gondola"): c.rotation.z = -t * 0.12
	for i in _jacks.size():
		_jacks[i].rotation.x = sin(t * 1.1 + i * 1.7) * 0.17
	_light_wait -= dt
	if _light_wait > 0.0: return
	_light_wait = 0.25
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var eye := cam.global_position
	var dark: float = A.darkness
	if dark > 0.0:
		lamp_heads.sort_custom(func(a, b): return a.distance_squared_to(eye) < b.distance_squared_to(eye))
	for i in lights.size():
		lights[i].visible = dark > 0.0 and i < _light_count
		if lights[i].visible:
			lights[i].position = lamp_heads[i]
			lights[i].light_energy = dark * 3.2
