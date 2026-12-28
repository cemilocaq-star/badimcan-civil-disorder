extends RefCounted
static var bumps: NoiseTexture2D

static func mat(color: Color, metal: float) -> StandardMaterial3D:
	if bumps == null:
		bumps = NoiseTexture2D.new()
		bumps.noise = FastNoiseLite.new()
		bumps.noise.frequency = .08
		bumps.seamless = true
		bumps.as_normal_map = true
		bumps.bump_strength = 3.0
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = .25 if metal > .5 else .45
	preload("res://roughness.gd").apply(m)
	m.normal_enabled = true
	m.normal_texture = bumps
	m.normal_scale = .4
	m.uv1_triplanar = true
	return m

static func part(shape: String, size: Vector3, color: Color, metal := .1, seg := 48) -> MeshInstance3D:
	var mesh
	if shape == "b":
		mesh = preload("res://highpoly.gd").box(size, 8 if seg > 20 else 1)
	elif shape == "s":
		mesh = SphereMesh.new()
		mesh.radius = .5
		mesh.height = 1.0
		mesh.radial_segments = seg
		mesh.rings = seg / 2
	elif shape == "t":
		mesh = TorusMesh.new()
		mesh.inner_radius = size.x
		mesh.outer_radius = size.y
		mesh.rings = seg
		mesh.ring_segments = seg / 2
	else:
		mesh = CylinderMesh.new()
		mesh.bottom_radius = size.x
		mesh.top_radius = 0.0 if shape == "n" else size.x
		mesh.height = absf(size.z)
		mesh.radial_segments = seg
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat(color, metal)
	if shape == "s": m.scale = size
	if shape in ["c", "n", "t"]: m.rotation.x = -PI / 2 if size.z < 0 else PI / 2
	return m

# iki LOD: yaxında 96, uzaqda 10 seqment
static func build(w: Dictionary, skin: Array) -> Node3D:
	var root := Node3D.new()
	for p in w.parts:
		var painted: bool = p[8] and skin[1] != ""
		for lod in [[96, 0.0, 14.0], [10, 14.0, 90.0]]:
			var m := part(p[0], Vector3(p[1], p[2], p[3]), Color(skin[1] if painted else p[7]), skin[2] if painted else (.1 if w.troll or p[7] in ["5d4037", "6d4c41"] else .7), lod[0])
			m.position = Vector3(p[4], p[5], p[6])
			if p[8]: preload("res://details.gd").coat(m.material_override)
			if painted and skin[0] == "Neon": preload("res://details.gd").glow(m.material_override, Color(skin[1]), 1.8)
			m.visibility_range_begin = lod[1]
			m.visibility_range_end = lod[2]
			root.add_child(m)
	return root
