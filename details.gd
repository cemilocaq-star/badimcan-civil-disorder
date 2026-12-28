extends RefCounted
# pəncərə, qapı, kirəmit və maşın detalları
const HP = preload("res://highpoly.gd")
static var mats := {}

static func mat(color: String, metal := .1) -> StandardMaterial3D:
	if not mats.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(color)
		m.metallic = metal
		m.roughness = .3 if metal > .5 else .7
		if m.albedo_color.a < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		preload("res://roughness.gd").apply(m)
		mats[color] = m
	return mats[color]

static func add(p: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> void:
	var n := MeshInstance3D.new()
	n.mesh = HP.box(size, 6)
	n.material_override = m
	n.position = pos
	n.rotation = rot
	n.visibility_range_end = 100.0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(n)

static func facade(p: Node3D, base: Vector3, size: Vector3) -> void:
	var trim := mat("eceff1")
	for face in [1.0, -1.0]:
		var z: float = base.z + face * (size.z / 2.0 + .05)
		var y := 1.6
		while y < size.y - .8:
			for x in [-.3, 0.0, .3]:
				if x == 0.0 and y < 2.0: continue
				var at := Vector3(base.x + x * size.x, y, z)
				add(p, Vector3(1.5, 1.6, .14), at, trim)
				add(p, Vector3(1.2, 1.3, .2), at, mat("4fc3f7", .8))
				add(p, Vector3(.08, 1.3, .24), at, trim)
				add(p, Vector3(1.7, .14, .36), at + Vector3(0, -.86, 0), trim)
			y += 2.4
		add(p, Vector3(1.6, 2.3, .16), Vector3(base.x, 1.15, z), mat("5d4037"))
		add(p, Vector3(.16, .16, .16), Vector3(base.x + .5, 1.1, z + face * .12), mat("ffc107", 1.0))
	add(p, Vector3(size.x + .6, .35, size.z + .6), base + Vector3(0, size.y + .1, 0), trim)

static func tiles(p: Node3D, base: Vector3) -> void:
	var angle := atan2(3.0, 4.5)
	for side in [-1.0, 1.0]:
		for k in 7:
			var t := (k + .5) / 7.0
			add(p, Vector3(.82, .12, 9.3), base + Vector3(side * 4.5 * (1.0 - t), 3.0 * t + .08, 0), mat("c0392b" if k % 2 else "a93226"), Vector3(0, 0, -side * angle))

static func car(c: Node3D) -> void:
	var dark := mat("263238", .8)
	var lamp := mat("fff8e1")
	glow(lamp, Color("fff3c4"), 3.0)
	glow(mat("d50000", .2), Color("ff1744"), 2.5)
	for x in [-.75, .75]:
		add(c, Vector3(.3, .16, .08), Vector3(x, .76, 1.98), lamp)
	add(c, Vector3(1.7, .6, .08), Vector3(0, 1.38, .95), mat("b3e5fc66", .6), Vector3(-.35, 0, 0))
	add(c, Vector3(2.0, .08, .35), Vector3(0, 1.42, -1.7), dark)
	for z in [-1.95, 1.95]:
		add(c, Vector3(2.3, .2, .2), Vector3(0, .5, z), dark)
	for k in 3:
		add(c, Vector3(.9, .05, .08), Vector3(0, .62 + k * .09, 1.93), dark)
	for x in [-1.0, 1.0]:
		add(c, Vector3(.35, .22, .14), Vector3(x * 1.35, 1.18, .8), dark)
		add(c, Vector3(.35, .18, .1), Vector3(x * .75, .76, -1.9), mat("d50000", .2))
		add(c, Vector3(.08, .34, .08), Vector3(x * .75, 1.24, -1.7), dark)

static var ball := SphereMesh.new()
static var tuft: ArrayMesh

static func blob(p: Node3D, size: Vector3, pos: Vector3, m: Material) -> void:
	var n := MeshInstance3D.new()
	n.mesh = ball
	n.scale = size
	n.position = pos
	n.material_override = m
	n.visibility_range_end = 35.0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(n)

# əlcəklər, ayaqqabı altlığı, bağlar, yanaqlar
static func eggplant(e: Node3D) -> void:
	var white := mat("fafafa")
	for x in [-1.0, 1.0]:
		blob(e, Vector3(.22, .24, .22), Vector3(x * .8, .58, 0), white)
		for k in 3:
			blob(e, Vector3(.08, .2, .08), Vector3(x * .8 + (k - 1) * .07, .45, .03), white)
		blob(e, Vector3(.09, .17, .09), Vector3(x * .69, .56, .09), white)
		blob(e, Vector3(.46, .08, .7), Vector3(x * .32, .03, .14), white)
		for k in 3:
			blob(e, Vector3(.2, .035, .04), Vector3(x * .32, .2, .2 + k * .07), white)
		blob(e, Vector3(.17, .11, .05), Vector3(x * .38, 1.22, .63), mat("ff6f9c"))

static func tuft_mesh() -> ArrayMesh:
	if tuft: return tuft
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 9:
		var dir := Vector3(cos(b * TAU / 9.0), 0, sin(b * TAU / 9.0))
		var side := dir.cross(Vector3.UP) * .035
		for s in 4:
			var pts := []
			for t in [s / 4.0, (s + 1) / 4.0]:
				var c: Vector3 = dir * (.1 + .28 * t * t) + Vector3.UP * (.55 * t * (1.0 - .3 * t))
				pts.append(c - side * (1.0 - t))
				pts.append(c + side * (1.0 - t))
			for i in [0, 2, 1, 1, 2, 3]:
				st.set_normal(Vector3.UP)
				st.add_vertex(pts[i])
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("66bb4a")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	tuft = st.commit()
	return tuft

static func multi(parent: Node3D, mesh: Mesh, spots: Array, size: Vector3, lift: float, m: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		var basis := Basis(Vector3.UP, i * 2.4).scaled(size * (.8 + fmod(i * .37, .7)))
		mm.set_instance_transform(i, Transform3D(basis, spots[i] + Vector3.UP * lift))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 100.0 if OS.has_feature("mobile") else 170.0
	parent.add_child(node)

static func scatter(ground: Node3D, cell: Vector2i, hgt: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cell) + 7
	var spots := []
	for i in 300:
		var p := Vector2(rng.randf_range(-64, 64), rng.randf_range(-64, 64))
		var w := p + Vector2(cell) * 128.0
		if w.length() < 40.0 or (absf(w.x) < 47.0 and w.y > 63.0 and w.y < 135.0): continue
		var y: float = hgt.call(w.x, w.y)
		if y < 30.0: spots.append(Vector3(p.x, y, p.y))
	multi(ground, tuft_mesh(), spots, Vector3.ONE, 0.0, null)
	multi(ground, ball, spots.slice(0, 40), Vector3(.14, .08, .14), .46, mat("ffeb3b"))
	multi(ground, ball, spots.slice(40, 58), Vector3(.8, .45, .65), .08, mat("8d8f92"))

# clearcoat: boya/qabıq üstündə parlaq lak qatı
static func coat(m) -> void:
	if m is StandardMaterial3D:
		m.clearcoat_enabled = true
		m.clearcoat = 1.0
		m.clearcoat_roughness = .08

# emissive: bloom bu parlaq səthlərdən yaranır
static func glow(m, color: Color, energy := 2.5) -> void:
	if m is StandardMaterial3D:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = energy

# pəncərələr gecə yanır
static func night(day: float) -> void:
	if mats.has("4fc3f7"): glow(mats["4fc3f7"], Color("ffd27f"), lerpf(2.5, 0.0, day))
