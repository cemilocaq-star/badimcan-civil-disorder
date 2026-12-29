extends Node3D
# Streets, pavements, street furniture and planting around the city.
const A = preload("res://assets.gd")
var heads: Array[Vector3] = []  # lamp heads that can cast light
var lights: Array[OmniLight3D] = []
var wait := 0.0

func model(name: String, pos: Vector3, ry := 0.0, size := 1.0) -> Node3D:
	var n: Node3D = A.model(load("res://models/%s.glb" % name))
	n.position = pos
	n.rotation.y = ry
	n.scale = Vector3.ONE * size
	add_child(n)
	if name == "lamp": heads.append(pos + Vector3(0, 4.2, .85).rotated(Vector3.UP, ry))
	return n

func post(pos: Vector3, radius: float, height: float) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = height
	c.shape = s
	c.position.y = height / 2.0
	b.add_child(c)
	b.position = pos
	add_child(b)

# flat rectangle with UVs in metres, so tiling materials keep their real size
static func slab(parent: Node, x0: float, x1: float, z0: float, z1: float, y: float, material: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]:
		st.set_normal(Vector3.UP)
		st.set_uv(p)
		st.add_vertex(Vector3(p.x, y, p.y))
	st.generate_tangents()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = material
	m.layers = 4  # not drawn into the water mirror
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

func kerb(x0: float, x1: float, z0: float, z1: float) -> void:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(maxf(x1 - x0, .18), .12, maxf(z1 - z0, .18))
	m.mesh = box
	var mat: StandardMaterial3D = A.mat("concrete").duplicate()
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	m.material_override = mat
	m.position = Vector3((x0 + x1) / 2.0, .06, (z0 + z1) / 2.0)
	add_child(m)

func _ready() -> void:
	streets()
	furniture()
	planting()
	for i in (6 if OS.has_feature("mobile") else 12):
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, .78, .46)
		l.omni_range = 13.0
		l.visible = false
		add_child(l)
		lights.append(l)

# a small pool of real lights follows the camera from lamp to lamp
func _process(dt: float) -> void:
	wait -= dt
	if wait > 0.0: return
	wait = .25
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var eye := cam.global_position
	if A.darkness > 0.0:
		heads.sort_custom(func(a, b): return a.distance_squared_to(eye) < b.distance_squared_to(eye))
	for i in lights.size():
		lights[i].visible = A.darkness > 0.0
		lights[i].position = heads[i]
		lights[i].light_energy = A.darkness * 3.5

func streets() -> void:
	var asphalt := A.mat("asphalt")
	var paving := A.mat("paving_b4ada2")
	var square := A.mat("paving_c4ab92")
	var line := A.mat("matte_e6e4da")
	var yellow := A.mat("matte_e8b21e")
	# downtown square
	slab(self, -38, 38, -38.5, 38.5, .015, square)
	# ring road along the bus route
	for s in [-1.0, 1.0]:
		slab(self, -64, 64, s * 45 - 4, s * 45 + 4, .026, asphalt)
		slab(self, s * 60 - 4, s * 60 + 4, -41, 41, .026, asphalt)
		# pavements and kerbs, outer and inner
		slab(self, -66.5, 66.5, s * 50.25 - 1.25, s * 50.25 + 1.25, .055, paving)
		slab(self, s * 65.25 - 1.25, s * 65.25 + 1.25, -49, 49, .055, paving)
		slab(self, -56, 56, s * 39.75 - 1.25, s * 39.75 + 1.25, .055, paving)
		slab(self, s * 54.75 - 1.25, s * 54.75 + 1.25, -38.5, 38.5, .055, paving)
		kerb(-64, 64, s * 49, s * 49)
		kerb(s * 64, s * 64, -49, 49)
		kerb(-56, 56, s * 41, s * 41)
		kerb(s * 56, s * 56, -41, 41)
		# centre lines and crossings
		for x in range(-54, 55, 4):
			if absf(x) > 4: slab(self, x - 1.0, x + 1.0, s * 45 - .08, s * 45 + .08, .033, yellow)
		for z in range(-36, 37, 4):
			if absf(z) > 4: slab(self, s * 60 - .08, s * 60 + .08, z - 1.0, z + 1.0, .033, yellow)
		for i in range(-3, 4):
			slab(self, i * 1.05 - .28, i * 1.05 + .28, s * 45 - 3.4, s * 45 + 3.4, .034, line)
			slab(self, s * 60 - 3.4, s * 60 + 3.4, i * 1.05 - .28, i * 1.05 + .28, .034, line)
		for e in [-3.6, 3.6]:
			slab(self, -56, 56, s * 45 + e - .06, s * 45 + e + .06, .032, line)
			slab(self, s * 60 + e - .06, s * 60 + e + .06, -41, 41, .032, line)

func furniture() -> void:
	for x in range(-54, 55, 18):
		model("lamp", Vector3(x, 0, 50.6), PI)
		model("lamp", Vector3(x, 0, -50.6))
	for z in range(-36, 37, 18):
		model("lamp", Vector3(65.6, 0, z), -PI / 2)
		model("lamp", Vector3(-65.6, 0, z), PI / 2)
	for p in [Vector3(-22, 0, -21), Vector3(22, 0, -21), Vector3(-22, 0, 17), Vector3(22, 0, 17)]:
		model("lamp", p, PI / 2 if p.x < 0 else -PI / 2)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			model("trafficlight", Vector3(x * 55.2, .05, z * 40.2), PI if z > 0 else 0.0)
		for z in [-18.0, -3.0, 12.0]:
			model("bench", Vector3(x * 23.0, 0, z), -x * PI / 2)
			model("bin", Vector3(x * 23.2, 0, z + 2.0))
		for z in [-24.0, 18.0]:
			model("planter", Vector3(x * 20.0, 0, z))
			model("flowers", Vector3(x * 20.0, .5, z), 0.0, 1.8)
			model("flowers", Vector3(x * 20.0 + .35, .5, z + .3), 2.0, 1.5)
		for i in 6:
			model("bollard", Vector3(x * 37.6, 0, -37.0 + i * 3.0))
		model("hydrant", Vector3(x * 39.0, .05, 26.0))
	model("busstop", Vector3(14, .05, 39.4))
	model("busstop", Vector3(-14, .05, -39.4), PI)
	model("fountain", Vector3(-18, 0, -15))
	post(Vector3(-18, 0, -15), 2.75, .7)
	post(Vector3(-18, 0, -15), .55, 2.6)
	for p in [Vector3(-33, 0, 23), Vector3(-24, 0, 23), Vector3(-5.5, 0, -23), Vector3(5.5, 0, -23)]:
		model("cafeset", p)
		post(p, .55, .8)
	for i in 5:
		model("beachset", Vector3(-34 + i * 17, 0, 74 + (i % 2) * 4), PI + i * .13)
	# front gardens of the houses
	for i in 6:
		var p := Vector3(-84 - (i % 2) * 22, 0, -30 + (i / 2) * 28)
		for k in range(-2, 3):
			model("fence", p + Vector3(k * 2.1, 0, -10))
		for k in 3:
			model("fence", p + Vector3(-6, 0, -9 + k * 2.1), PI / 2)
			model("fence", p + Vector3(6, 0, -9 + k * 2.1), PI / 2)
		for k in 5:
			model("flowers", p + Vector3(-4 + k * 2.0, 0, -8.8), k * 1.7, 1.3)

func planting() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var spots: Array[Vector3] = []
	for x in [-1.0, 1.0]:
		for z in [-31.0, -20.0, -9.0, 2.0, 13.0, 24.0, 33.0]:
			spots.append(Vector3(x * 46.0, 0, z))
		for z in [-30.0, -5.0, 16.0, 40.0]:
			spots.append(Vector3(-95 + x * 1.5, 0, z + x * 2.0))
	for p in [Vector3(72, 0, 34), Vector3(86, 0, 36), Vector3(101, 0, 33), Vector3(106, 0, 2), Vector3(72, 0, -52), Vector3(98, 0, -50),
			Vector3(-52, 0, 58), Vector3(52, 0, 58), Vector3(-48, 0, -62), Vector3(48, 0, -62)]:
		spots.append(p)
	for p in spots:
		model("tree_hi" if absf(p.x) < 60.0 else "tree", p, rng.randf() * TAU, rng.randf_range(.75, 1.05))
		post(p, .35, 3.0)
		for k in 2:
			model("bush", p + Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5)), rng.randf() * TAU, rng.randf_range(.7, 1.3))
	for p in [Vector3(-46, 0, 68), Vector3(-30, 0, 93), Vector3(-12, 0, 68), Vector3(10, 0, 95), Vector3(26, 0, 67), Vector3(46, 0, 90), Vector3(44, 0, 68), Vector3(-45, 0, 95)]:
		model("palm", p, rng.randf() * TAU, rng.randf_range(.85, 1.15))
		post(p, .3, 3.0)

# where nothing should grow: streets, squares, sand, industrial floor and houses
static func paved(w: Vector2) -> bool:
	var a := w.abs()
	if a.x < 38.5 and a.y < 39.0: return true
	if a.x < 67.0 and a.y < 52.0 and (a.x > 53.0 or a.y > 38.0): return true
	if a.x < 47.0 and w.y > 63.0 and w.y < 135.0: return true
	if a.x < 37.0 and w.y > -115.0 and w.y < -80.0: return true
	for i in 6:
		var h := Vector2(-84 - (i % 2) * 22, -30 + (i / 2) * 28)
		if absf(w.x - h.x) < 5.0 and w.y > h.y - 5.0 and w.y < h.y + 9.5: return true
	return false

# grass, flowers and stones for one terrain chunk, in 32 m patches that fade out with distance
static func meadow(ground: Node3D, cell: Vector2i, hgt: Callable) -> void:
	var mobile := OS.has_feature("mobile")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cell) + 7
	var meshes := []
	for name in ["grass", "flowers", "rock"]:
		var inst: Node3D = A.model(load("res://models/%s.glb" % name))
		meshes.append(inst.find_children("*", "MeshInstance3D", true, false)[0].mesh)
		inst.free()
	var counts := [70 if mobile else 230, 1 if mobile else 3, 1]
	for px in 4:
		for pz in 4:
			var centre := Vector2(px * 32 - 48, pz * 32 - 48)
			for kind in 3:
				var list: Array[Transform3D] = []
				for i in counts[kind]:
					var p := centre + Vector2(rng.randf_range(-16, 16), rng.randf_range(-16, 16))
					var w := p + Vector2(cell) * 128.0
					if paved(w) or (kind == 2 and rng.randf() > .3): continue
					var y: float = hgt.call(w.x, w.y)
					if y > 30.0: continue
					var s: float = rng.randf_range(.8, 1.7) if kind < 2 else rng.randf_range(.2, .6)
					list.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x - centre.x, y - .02, p.y - centre.y)))
				if list.is_empty(): continue
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = meshes[kind]
				mm.instance_count = list.size()
				for i in list.size():
					mm.set_instance_transform(i, list[i])
				var node := MultiMeshInstance3D.new()
				node.multimesh = mm
				node.position = Vector3(centre.x, 0, centre.y)
				node.layers = 4
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.visibility_range_end = (45.0 if mobile else 75.0) + kind * 30.0
				ground.add_child(node)
