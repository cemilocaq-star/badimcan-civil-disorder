extends RefCounted
# yuvarlaq kənarlı, yüksək poliqonlu qutu
static var cache := {}

static func steps(h: float, r: float, s: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in s + 1: out.append(-h + r * k / s)
	for k in s + 1: out.append(h - r + r * k / s)
	return out

static func box(size: Vector3, s := 8) -> ArrayMesh:
	var id := [size, s]
	if cache.has(id): return cache[id]
	var h := size / 2.0
	var r := minf(.12, minf(h.x, minf(h.y, h.z)) * .8)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	for axis in 3:
		for side in [-1.0, 1.0]:
			var u: int = (axis + 1) % 3
			var v: int = (axis + 2) % 3
			var a := steps(h[u], r, s)
			var b := steps(h[v], r, s)
			for j in b.size():
				for i in a.size():
					var p := Vector3.ZERO
					p[axis] = h[axis] * side
					p[u] = a[i]
					p[v] = b[j]
					var inner := p.clamp(-h + Vector3.ONE * r, h - Vector3.ONE * r)
					var n := (p - inner).normalized()
					st.set_normal(n)
					st.set_uv(Vector2(a[i] / size[u] + .5, b[j] / size[v] + .5))
					st.add_vertex(inner + n * r)
			var w := a.size()
			for j in b.size() - 1:
				for i in w - 1:
					var q: int = base + j * w + i
					var tri := [q, q + 1, q + w, q + 1, q + w + 1, q + w]
					if side > 0: tri.reverse()
					for k in tri: st.add_index(k)
			base += w * b.size()
	st.generate_tangents()
	cache[id] = st.commit()
	return cache[id]
