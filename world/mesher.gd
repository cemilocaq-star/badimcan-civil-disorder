extends RefCounted
# Batches static geometry: everything that shares a material becomes one surface.
# Quads are given counter-clockwise as seen from the visible side.
var surfaces := {}  # material -> [verts, normals, uvs, uv2s, colors, indices, tangents]

func _surface(mat: Material) -> Array:
	if not surfaces.has(mat):
		surfaces[mat] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array(), PackedFloat32Array()]
	return surfaces[mat]

func _tangent(s: Array, t: Vector3, count: int) -> void:
	for k in count:
		s[6].append_array([t.x, t.y, t.z, -1.0])

func is_empty() -> bool:
	return surfaces.is_empty()

# a bottom-left, b bottom-right, c top-right, d top-left
func quad(mat: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color := Color.WHITE,
		uv0 := Vector2.ZERO, uv1 := Vector2(-1, -1), uv2 := Vector2.ZERO) -> void:
	var s := _surface(mat)
	var n := (b - a).cross(d - a).normalized()
	if uv1.x < 0.0: uv1 = uv0 + Vector2((b - a).length(), (d - a).length())
	var i: int = s[0].size()
	s[0].append_array([a, b, c, d])
	s[1].append_array([n, n, n, n])
	s[2].append_array([Vector2(uv0.x, uv0.y), Vector2(uv1.x, uv0.y), Vector2(uv1.x, uv1.y), Vector2(uv0.x, uv1.y)])
	s[3].append_array([uv2, uv2, uv2, uv2])
	s[4].append_array([color, color, color, color])
	s[5].append_array([i, i + 2, i + 1, i, i + 3, i + 2])
	_tangent(s, (b - a).normalized(), 4)

func tri(mat: Material, a: Vector3, b: Vector3, c: Vector3, color := Color.WHITE) -> void:
	var s := _surface(mat)
	var n := (b - a).cross(c - a).normalized()
	var i: int = s[0].size()
	s[0].append_array([a, b, c])
	s[1].append_array([n, n, n])
	s[2].append_array([Vector2(a.x, a.y + a.z), Vector2(b.x, b.y + b.z), Vector2(c.x, c.y + c.z)])
	s[3].append_array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	s[4].append_array([color, color, color])
	s[5].append_array([i, i + 2, i + 1])
	_tangent(s, (b - a).normalized(), 3)

# flat rectangle facing up, UVs in world metres
func floor_rect(mat: Material, x0: float, z0: float, x1: float, z1: float, y: float, color := Color.WHITE) -> void:
	quad(mat, Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0), color,
		Vector2(x0, -z1), Vector2(x1, -z0))

# box given by centre and size, optionally turned around Y; faces can be skipped
func box(mat: Material, center: Vector3, size: Vector3, color := Color.WHITE, yaw := 0.0, bottom := false, top := true) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var h := size / 2.0
	var p := func(x: float, y: float, z: float) -> Vector3:
		return center + basis * Vector3(x * h.x, y * h.y, z * h.z)
	quad(mat, p.call(-1, -1, 1), p.call(1, -1, 1), p.call(1, 1, 1), p.call(-1, 1, 1), color)
	quad(mat, p.call(1, -1, -1), p.call(-1, -1, -1), p.call(-1, 1, -1), p.call(1, 1, -1), color)
	quad(mat, p.call(1, -1, 1), p.call(1, -1, -1), p.call(1, 1, -1), p.call(1, 1, 1), color)
	quad(mat, p.call(-1, -1, -1), p.call(-1, -1, 1), p.call(-1, 1, 1), p.call(-1, 1, -1), color)
	if top: quad(mat, p.call(-1, 1, 1), p.call(1, 1, 1), p.call(1, 1, -1), p.call(-1, 1, -1), color)
	if bottom: quad(mat, p.call(-1, -1, -1), p.call(1, -1, -1), p.call(1, -1, 1), p.call(-1, -1, 1), color)

# vertical cylinder or cone (r_top = 0), smooth sides
func cylinder(mat: Material, base: Vector3, r: float, height: float, color := Color.WHITE, seg := 10, r_top := -1.0, cap := true) -> void:
	if r_top < 0.0: r_top = r
	var s := _surface(mat)
	var start: int = s[0].size()
	for i in seg + 1:
		var a := TAU * i / seg
		var dir := Vector3(sin(a), 0, cos(a))
		var n := (dir * height + Vector3.UP * (r - r_top)).normalized()
		for k in 2:
			s[0].append(base + dir * (r if k == 0 else r_top) + Vector3.UP * height * k)
			s[1].append(n)
			s[2].append(Vector2(a * r, height * k))
			s[3].append(Vector2.ZERO)
			s[4].append(color)
			_tangent(s, Vector3(cos(a), 0, -sin(a)), 1)
	for i in seg:
		var v := start + i * 2
		s[5].append_array([v, v + 1, v + 2, v + 2, v + 1, v + 3])
	if cap and r_top > 0.0:
		var top := base + Vector3.UP * height
		for i in seg:
			var a := TAU * i / seg
			var b := TAU * (i + 1) / seg
			tri(mat, top, top + Vector3(sin(a), 0, cos(a)) * r_top, top + Vector3(sin(b), 0, cos(b)) * r_top, color)

# half ellipsoid, for domes and crowns
func dome(mat: Material, base: Vector3, rx: float, ry: float, color := Color.WHITE, seg := 16, rings := 6, from := 0.0) -> void:
	var s := _surface(mat)
	var start: int = s[0].size()
	for j in rings + 1:
		var t := lerpf(from, PI / 2.0, float(j) / rings)
		for i in seg + 1:
			var a := TAU * i / seg
			var p := Vector3(sin(a) * cos(t) * rx, sin(t) * ry, cos(a) * cos(t) * rx)
			s[0].append(base + p)
			s[1].append(Vector3(p.x / (rx * rx), p.y / (ry * ry), p.z / (rx * rx)).normalized())
			s[2].append(Vector2(a * rx, t * ry))
			s[3].append(Vector2.ZERO)
			s[4].append(color)
			_tangent(s, Vector3(cos(a), 0, -sin(a)), 1)
	for j in rings:
		for i in seg:
			var v := start + j * (seg + 1) + i
			var u := v + seg + 1
			s[5].append_array([v, u, v + 1, v + 1, u, u + 1])

func commit(parent: Node3D, shadows := true, range_end := 0.0, layer := 1) -> MeshInstance3D:
	if surfaces.is_empty(): return null
	var mesh := ArrayMesh.new()
	for mat in surfaces:
		var s: Array = surfaces[mat]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s[0]
		arrays[Mesh.ARRAY_NORMAL] = s[1]
		arrays[Mesh.ARRAY_TEX_UV] = s[2]
		arrays[Mesh.ARRAY_TEX_UV2] = s[3]
		arrays[Mesh.ARRAY_COLOR] = s[4]
		arrays[Mesh.ARRAY_INDEX] = s[5]
		arrays[Mesh.ARRAY_TANGENT] = s[6]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.layers = layer
	if not shadows: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if range_end > 0.0:
		node.visibility_range_end = range_end
		node.visibility_range_end_margin = range_end * 0.08
	parent.add_child(node)
	return node
