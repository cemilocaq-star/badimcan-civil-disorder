extends RefCounted
# The townsfolk of Badımcan City: vegetables with jobs. A character is a species (body,
# skin and crown) combined with a profession (clothes, headwear, accessory), built from
# vertex-coloured meshes. Part names match the eggplant, so puppet.gd can animate them.

const SPECIES := {
	# name: [skin, profile as [height, radius], crown, crown colour, ripple count, ripple depth]
	"Badımcan": [Color("5b2a86"), [[0.0, 0.2], [0.12, 0.52], [0.45, 0.66], [0.85, 0.54], [1.15, 0.4], [1.4, 0.3], [1.52, 0.12]], "calyx", Color("5a9e2f"), 0, 0.0],
	"Pomidor": [Color("d8341f"), [[0.0, 0.22], [0.1, 0.55], [0.45, 0.74], [0.9, 0.7], [1.18, 0.5], [1.3, 0.16]], "calyx", Color("3f8a2a"), 6, 0.035],
	"Bibər": [Color("2f9e3a"), [[0.0, 0.3], [0.14, 0.52], [0.6, 0.5], [1.15, 0.6], [1.4, 0.46], [1.48, 0.12]], "stem", Color("5f7a22"), 4, 0.08],
	"Soğan": [Color("c98a3b"), [[0.0, 0.2], [0.12, 0.5], [0.48, 0.66], [0.85, 0.5], [1.15, 0.26], [1.42, 0.1], [1.5, 0.05]], "sprout", Color("8fae3a"), 14, 0.012],
	"Kök": [Color("ee7b16"), [[0.0, 0.12], [0.25, 0.28], [0.7, 0.44], [1.2, 0.54], [1.42, 0.46], [1.5, 0.14]], "fronds", Color("4e9a2b"), 0, 0.0],
	"Xiyar": [Color("4b7f2b"), [[0.0, 0.18], [0.12, 0.36], [0.5, 0.42], [1.2, 0.4], [1.56, 0.3], [1.68, 0.08]], "flower", Color("f2d230"), 9, 0.03],
	"Kartof": [Color("b98a55"), [[0.0, 0.25], [0.15, 0.55], [0.5, 0.6], [0.85, 0.66], [1.2, 0.5], [1.38, 0.2]], "sprout", Color("b9c86a"), 3, 0.06],
	"Balqabaq": [Color("e8741a"), [[0.0, 0.3], [0.14, 0.68], [0.52, 0.8], [0.9, 0.7], [1.1, 0.4], [1.16, 0.12]], "stem", Color("6d5a22"), 9, 0.09],
	"Göbələk": [Color("efe2c8"), [[0.0, 0.34], [0.2, 0.42], [0.7, 0.34], [1.1, 0.36], [1.25, 0.3]], "cap", Color("c0392b"), 0, 0.0],
	"Turp": [Color("d6336c"), [[0.0, 0.05], [0.14, 0.26], [0.42, 0.62], [0.9, 0.62], [1.2, 0.42], [1.32, 0.14]], "fronds", Color("5c9e34"), 0, 0.0],
	"Qarğıdalı": [Color("f3c523"), [[0.0, 0.24], [0.2, 0.46], [0.7, 0.5], [1.2, 0.42], [1.55, 0.2], [1.62, 0.06]], "husk", Color("8fb04a"), 16, 0.03],
	"Çuğundur": [Color("7a1638"), [[0.0, 0.06], [0.16, 0.3], [0.48, 0.66], [0.95, 0.6], [1.18, 0.36], [1.26, 0.1]], "fronds", Color("8a2a3f"), 0, 0.0],
	"Sarımsaq": [Color("ece6dc"), [[0.0, 0.3], [0.14, 0.6], [0.5, 0.66], [0.9, 0.4], [1.2, 0.16], [1.42, 0.07]], "tip", Color("cdbfa4"), 7, 0.07],
	"Limon": [Color("f4dc2a"), [[0.0, 0.08], [0.1, 0.26], [0.45, 0.6], [0.95, 0.6], [1.3, 0.28], [1.42, 0.08]], "leaf", Color("4f9a30"), 0, 0.0],
}
const JOBS := {
	# name: [cloth, trim, hat, accessory, description]
	"Aşpaz": [Color("f4f4f4"), Color("c0392b"), "toque", "apron", "Dolmanı hər şeydən çox sevir."],
	"Polis": [Color("1f3a68"), Color("e8c547"), "police", "badge", "Papaq oğrularını axtarır."],
	"Həkim": [Color("f7fbff"), Color("2a9d8f"), "mirror", "stethoscope", "Hər xəstəliyə çay yazır."],
	"İnşaatçı": [Color("e8741a"), Color("f2d230"), "helmet", "tool", "Heç nəyi axıra qədər tikmir."],
	"Balıqçı": [Color("31705a"), Color("c9b458"), "bucket", "net", "Tutduğu balıq hər gün böyüyür."],
	"Müəllim": [Color("7a4e9e"), Color("f4eefc"), "none", "glasses_tie", "Hər sözü iki dəfə izah edir."],
	"Nənə": [Color("9e3d5b"), Color("f2c6cf"), "scarf", "glasses", "Hər şeyi eşidir."],
	"İşadamı": [Color("262a33"), Color("d62f2f"), "none", "briefcase_tie", "Milyonları var, xərcləmir."],
	"Bağban": [Color("8a6f3a"), Color("5a9e2f"), "straw", "apron", "Qohumlarını becərmir."],
	"Rəssam": [Color("2b2b2b"), Color("e63b7a"), "beret", "palette", "Yalnız badımcan rəngi ilə işləyir."],
	"İdmançı": [Color("1c9ed6"), Color("ffffff"), "band", "stripes", "Qaçır, çünki kölgəsi arxadadır."],
	"Musiqiçi": [Color("6b2d2d"), Color("f2d230"), "flat", "bowtie", "Bir mahnı bilir."],
	"Poçtalyon": [Color("2f5fae"), Color("f4f4f4"), "police", "bag", "Məktubları özü də oxuyur."],
	"Tələbə": [Color("446b3a"), Color("ffb703"), "beanie", "backpack", "İmtahan sabahdır, həmişə."],
	"Mexanik": [Color("3d5a73"), Color("ff7b00"), "cap", "tool", "Səsindən xarabı tapır."],
	"Turist": [Color("e5904a"), Color("2a9d8f"), "panama", "camera", "Hər qutunu şəkil çəkir."],
}
const NAMES := ["Zizi", "Pomo", "Gugu", "Lolo", "Buba", "Vava", "Toto", "Shushu", "Koko", "Mimi", "Dudu", "Nana",
	"Fifi", "Bobo", "Kiki", "Zuzu", "Momo", "Pipi", "Gaga", "Lulu", "Riri", "Sasa", "Tata", "Chacha"]

static var _meshes := {}
static var _materials: Array = []

static func count() -> int:
	return SPECIES.size() * JOBS.size()

# character number -> [species, job]; consecutive numbers look as different as possible
static func pick(index: int) -> Array:
	var n := posmod(index, count())
	var species: int = (n * 5) % SPECIES.size()
	var job: int = (n / SPECIES.size() + n * 3) % JOBS.size()
	return [SPECIES.keys()[species], JOBS.keys()[job]]

static func title(index: int) -> String:
	var p := pick(index)
	return "%s %s" % [p[0], p[1].to_lower()]

# ------------------------------------------------------------------ mesh building

class Shape:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

	func grid(points: Array, normals: Array, colors: Array) -> void:
		var rows := points.size()
		var cols: int = points[0].size()
		var base := v.size()
		for r in rows:
			for k in cols:
				v.append(points[r][k])
				n.append(normals[r][k])
				c.append(colors[r][k])
		for r in rows - 1:
			for k in cols - 1:
				var a := base + r * cols + k
				i.append_array([a, a + cols, a + 1, a + 1, a + cols, a + cols + 1])

	# surface of revolution around Y. profile: [[y, radius]], paint(y) -> colour
	func lathe(profile: Array, paint: Callable, ripples := 0, depth := 0.0, segments := 28, offset := Vector3.ZERO, sub := 3) -> void:
		var rings := []
		for s in profile.size() - 1:
			for k in sub:
				var t := float(k) / sub
				var p0: Array = profile[maxi(s - 1, 0)]
				var p1: Array = profile[s]
				var p2: Array = profile[s + 1]
				var p3: Array = profile[mini(s + 2, profile.size() - 1)]
				rings.append([cubic_interpolate(p1[0], p2[0], p0[0], p3[0], t), maxf(cubic_interpolate(p1[1], p2[1], p0[1], p3[1], t), 0.02)])
		rings.append(profile[profile.size() - 1])
		rings.push_front([rings[0][0], 0.001])
		rings.append([rings[rings.size() - 1][0] + 0.02, 0.001])
		var points := []
		var normals := []
		var colors := []
		for r in rings.size():
			var y: float = rings[r][0]
			var before: Array = rings[maxi(r - 1, 0)]
			var after: Array = rings[mini(r + 1, rings.size() - 1)]
			var slope := Vector2(after[0] - before[0], before[1] - after[1]).normalized()
			var row := []
			var nrow := []
			var crow := []
			for k in segments + 1:
				var a := TAU * k / segments
				var bump := 1.0 + (absf(cos(a * ripples * 0.5)) - 0.6) * depth if ripples > 0 else 1.0
				var radial := Vector3(sin(a), 0.0, cos(a))
				row.append(radial * rings[r][1] * bump + Vector3(0, y, 0) + offset)
				nrow.append((radial * slope.x + Vector3.UP * slope.y).normalized())
				crow.append(paint.call(y))
			points.append(row)
			normals.append(nrow)
			colors.append(crow)
		grid(points, normals, colors)

	func ball(at: Vector3, radii: Vector3, color: Color, basis := Basis(), rows := 8, cols := 12, from := -PI / 2, to := PI / 2) -> void:
		var points := []
		var normals := []
		var colors := []
		for r in rows + 1:
			var lat := lerpf(from, to, float(r) / rows)
			var row := []
			var nrow := []
			var crow := []
			for k in cols + 1:
				var a := TAU * k / cols
				var unit := Vector3(cos(lat) * sin(a), sin(lat), cos(lat) * cos(a))
				row.append(at + basis * (unit * radii))
				nrow.append((basis * (unit / radii)).normalized())
				crow.append(color)
			points.append(row)
			normals.append(nrow)
			colors.append(crow)
		grid(points, normals, colors)

	func tube(path: Array, radius: float, color: Color, end_radius := -1.0, sides := 8) -> void:
		var points := []
		var normals := []
		var colors := []
		for s in path.size():
			var ahead: Vector3 = (path[mini(s + 1, path.size() - 1)] - path[maxi(s - 1, 0)]).normalized()
			var side := ahead.cross(Vector3.FORWARD if absf(ahead.z) < 0.9 else Vector3.RIGHT).normalized()
			var up := side.cross(ahead)
			var r: float = lerpf(radius, radius if end_radius < 0 else end_radius, float(s) / maxi(path.size() - 1, 1))
			var row := []
			var nrow := []
			var crow := []
			for k in sides + 1:
				var a := TAU * k / sides
				var out := side * cos(a) + up * sin(a)
				row.append(path[s] + out * r)
				nrow.append(out)
				crow.append(color)
			points.append(row)
			normals.append(nrow)
			colors.append(crow)
		grid(points, normals, colors)

	func box(at: Vector3, size: Vector3, color: Color, basis := Basis()) -> void:
		var h := size / 2.0
		for axis in 3:
			for side in [-1.0, 1.0]:
				var normal := Vector3.ZERO
				normal[axis] = side
				var a := Vector3.ZERO
				a[(axis + 1) % 3] = 1.0
				var b := normal.cross(a)
				var base := v.size()
				for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
					v.append(at + basis * ((normal + a * q[0] + b * q[1]) * h))
					n.append(basis * normal)
					c.append(color)
				i.append_array([base, base + 2, base + 1, base, base + 3, base + 2])

	func mesh(material: Material) -> ArrayMesh:
		var out := ArrayMesh.new()
		if v.is_empty(): return out
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_COLOR] = c
		arrays[Mesh.ARRAY_INDEX] = i
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(0, material)
		return out

static func material(gloss: bool) -> StandardMaterial3D:
	if _materials.is_empty():
		for rough in [0.62, 0.18]:
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
			m.roughness = rough
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.rim_enabled = true
			m.rim = 0.25
			_materials.append(m)
	return _materials[1 if gloss else 0]

# the body's radius at a height: the same curve the lathe draws, so clothes sit on the skin
static func _radius(profile: Array, y: float) -> float:
	var last := profile.size() - 1
	for i in last:
		if y <= profile[i + 1][0]:
			var t: float = clampf((y - profile[i][0]) / (profile[i + 1][0] - profile[i][0]), 0.0, 1.0)
			return cubic_interpolate(profile[i][1], profile[i + 1][1], profile[maxi(i - 1, 0)][1], profile[mini(i + 2, last)][1], t)
	return profile[last][1]

# ------------------------------------------------------------------ the parts

static func _crown(s: Shape, kind: String, color: Color, top: float, wide: float) -> void:
	match kind:
		"calyx", "stem":
			if kind == "calyx":
				for k in 6:
					var a := TAU * k / 6
					var out := Vector3(sin(a), 0, cos(a))
					s.tube([Vector3(0, top, 0), out * 0.2 + Vector3(0, top + 0.02, 0), out * 0.36 + Vector3(0, top - 0.14, 0)], 0.1, color, 0.01, 6)
			s.tube([Vector3(0, top - 0.04, 0), Vector3(0.02, top + 0.14, 0), Vector3(0.09, top + 0.26, 0)], 0.07, color.darkened(0.15), 0.045)
		"sprout":
			for k in 3:
				var x := (k - 1) * 0.09
				s.tube([Vector3(x * 0.4, top - 0.03, 0), Vector3(x, top + 0.18, 0.02), Vector3(x * 2.2, top + 0.34 - absf(x), 0)], 0.035, color, 0.008, 6)
		"fronds":
			for k in 5:
				var a := TAU * k / 5
				var out := Vector3(sin(a), 0, cos(a))
				s.tube([Vector3(0, top - 0.05, 0), out * 0.1 + Vector3(0, top + 0.22, 0), out * 0.27 + Vector3(0, top + 0.34, 0)], 0.035, color.darkened(0.1), 0.02, 6)
				s.ball(out * 0.3 + Vector3(0, top + 0.38, 0), Vector3(0.1, 0.035, 0.16), color, Basis(Vector3.UP, a))
		"flower":
			for k in 6:
				var a := TAU * k / 6
				s.ball(Vector3(sin(a) * 0.12, top + 0.04, cos(a) * 0.12), Vector3(0.06, 0.02, 0.12), color, Basis(Vector3.UP, a))
			s.ball(Vector3(0, top + 0.06, 0), Vector3(0.07, 0.05, 0.07), color.darkened(0.3))
		"cap":
			s.lathe([[top - 0.1, 0.45], [top - 0.04, 0.84], [top + 0.12, 0.76], [top + 0.34, 0.46], [top + 0.42, 0.08]], func(_y): return color)
			for k in 9:
				var a := TAU * k / 9 + 0.3
				var high := k % 2 == 0
				var r := 0.42 if high else 0.68
				s.ball(Vector3(sin(a) * r, top + (0.33 if high else 0.17), cos(a) * r), Vector3(0.09, 0.04, 0.09), Color("f6efe2"))
		"husk":
			for k in 4:
				var a := TAU * k / 4 + PI / 4
				var out := Vector3(sin(a), 0, cos(a))
				s.tube([out * wide * 0.5 + Vector3(0, 0.2, 0), out * (wide + 0.08) + Vector3(0, 0.7, 0), out * (wide + 0.2) + Vector3(0, 1.0, 0)], 0.12, color, 0.01, 6)
			s.tube([Vector3(0, top - 0.02, 0), Vector3(0.05, top + 0.18, 0)], 0.04, Color("e8d9a0"), 0.01)
		"tip":
			s.tube([Vector3(0, top - 0.06, 0), Vector3(0.03, top + 0.14, 0), Vector3(0.1, top + 0.22, 0)], 0.06, color, 0.02)
		"leaf":
			s.tube([Vector3(0, top - 0.02, 0), Vector3(0, top + 0.1, 0)], 0.03, Color("6b4a22"), 0.025)
			s.ball(Vector3(0.18, top + 0.1, 0), Vector3(0.2, 0.025, 0.1), color, Basis(Vector3.FORWARD, -0.35))

static func _hat(s: Shape, kind: String, cloth: Color, trim: Color, y: float, r: float) -> void:
	var white := Color("f6f6f6")
	match kind:
		"toque":
			s.lathe([[y - 0.06, r], [y + 0.18, r], [y + 0.24, r * 1.35], [y + 0.44, r * 1.3], [y + 0.52, r * 0.4]], func(_y): return white, 10, 0.08)
		"police", "cap", "flat":
			var tone := cloth if kind != "flat" else trim.darkened(0.45)
			s.lathe([[y - 0.05, r * 1.05], [y + 0.1, r * 1.12], [y + 0.18, r * 0.75], [y + 0.21, r * 0.1]], func(_y): return tone)
			s.ball(Vector3(0, y - 0.01, r * 0.98), Vector3(r * 0.85, 0.025, r * 0.55), tone.darkened(0.3))
			if kind == "police":
				s.ball(Vector3(0, y + 0.07, r * 1.08), Vector3(0.06, 0.06, 0.02), trim)
		"helmet":
			s.lathe([[y - 0.06, r * 1.35], [y - 0.02, r * 1.12], [y + 0.14, r * 0.98], [y + 0.26, r * 0.55], [y + 0.29, r * 0.1]], func(_y): return trim)
		"bucket", "panama", "straw":
			var tone := {"bucket": trim, "panama": Color("efe6cf"), "straw": Color("d9b64c")}[kind] as Color
			var brim := 1.45 if kind == "bucket" else 1.75
			s.lathe([[y - 0.08, r * brim], [y - 0.02, r * 1.04], [y + 0.18, r * 0.9], [y + 0.24, r * 0.6], [y + 0.25, r * 0.05]],
				func(h): return trim.darkened(0.35) if kind != "bucket" and h > y - 0.01 and h < y + 0.05 else tone)
		"beret":
			s.ball(Vector3(0.05, y + 0.06, -0.02), Vector3(r * 1.35, 0.11, r * 1.35), trim, Basis(Vector3.FORWARD, 0.18))
			s.tube([Vector3(0.08, y + 0.14, -0.02), Vector3(0.1, y + 0.22, -0.02)], 0.02, trim.darkened(0.3))
		"beanie":
			s.lathe([[y - 0.08, r * 1.08], [y + 0.04, r * 1.04], [y + 0.2, r * 0.7], [y + 0.27, r * 0.1]], func(h): return trim if h < y else cloth)
			s.ball(Vector3(0, y + 0.31, 0), Vector3(0.09, 0.09, 0.09), trim)
		"scarf":
			s.lathe([[y - 0.24, r * 1.25], [y - 0.04, r * 1.2], [y + 0.12, r * 0.85], [y + 0.18, r * 0.1]], func(_y): return trim)
			s.tube([Vector3(0, y - 0.24, -r * 1.2), Vector3(0, y - 0.55, -r * 1.35)], 0.1, trim, 0.02, 6)
		"band":
			s.lathe([[y - 0.1, r * 1.1], [y, r * 1.08]], func(_y): return trim)
		"mirror":
			s.lathe([[y - 0.08, r * 1.08], [y - 0.02, r * 1.06]], func(_y): return white)
			s.ball(Vector3(0, y - 0.04, r * 1.14), Vector3(0.11, 0.11, 0.03), Color("cfe4ee"))

static func _clothes(s: Shape, gloss: Shape, job: Array, profile: Array, face_y: float, ripples: int, depth: float) -> void:
	var cloth: Color = job[0]
	var trim: Color = job[1]
	var waist := face_y - 0.36
	# the garment hugs the lower body, a little proud of the skin
	var shell := []
	var y := 0.06
	while y < waist - 0.02:
		shell.append([y, _radius(profile, y) + 0.035])
		y += 0.05
	shell.append([waist, _radius(profile, waist) + 0.035])
	# same ripples as the body underneath, or the skin would poke through
	s.lathe(shell, func(h): return trim if h > waist - 0.07 else cloth, ripples, depth, 36 if ripples > 0 else 28, Vector3.ZERO, 1)
	var swell := 1.0 + depth * 0.4 if ripples > 0 else 1.0
	var front := func(h: float) -> float: return _radius(profile, h) * swell + 0.055
	match job[3]:
		"apron":
			# a curved panel that follows the belly
			var tone := Color("fdfdfd") if cloth.v < 0.8 else trim
			var low := maxf(waist - 0.44, 0.08)
			var points := []
			var normals := []
			var colors := []
			for r in 7:
				var h := lerpf(low, waist - 0.02, r / 6.0)
				var row := []
				var nrow := []
				var crow := []
				for k in 9:
					var a := lerpf(-0.5, 0.5, k / 8.0) * lerpf(1.0, 0.7, r / 6.0)
					var out := Vector3(sin(a), 0, cos(a))
					row.append(out * (_radius(profile, h) * swell + 0.064) + Vector3(0, h, 0))
					nrow.append(out)
					crow.append(tone)
				points.append(row)
				normals.append(nrow)
				colors.append(crow)
			s.grid(points, normals, colors)
		"badge":
			s.ball(Vector3(0.18, waist - 0.12, front.call(waist - 0.12)), Vector3(0.07, 0.08, 0.02), trim)
			s.lathe([[0.3, _radius(profile, 0.3) + 0.06], [0.38, _radius(profile, 0.38) + 0.06]], func(_y): return Color("1a1a1a"), 0, 0.0, 28, Vector3.ZERO, 1)
		"stethoscope":
			for side in [-1.0, 1.0]:
				s.tube([Vector3(side * 0.22, waist, front.call(waist) - 0.02), Vector3(side * 0.12, waist - 0.18, front.call(waist - 0.18)),
					Vector3(0, waist - 0.3, front.call(waist - 0.3))], 0.018, Color("2b2b33"))
			gloss.ball(Vector3(0, waist - 0.34, front.call(waist - 0.34)), Vector3(0.06, 0.06, 0.025), Color("c9ced6"))
		"glasses_tie", "briefcase_tie":
			# the tie lies on the shirt, however the belly curves
			var path := []
			for k in 6:
				var h := maxf(waist - 0.02 - k * 0.06, 0.07)
				path.append(Vector3(0, h, front.call(h) - 0.02))
			s.tube(path, 0.035, trim, 0.065, 6)
		"bowtie":
			for side in [-1.0, 1.0]:
				s.ball(Vector3(side * 0.09, waist - 0.02, front.call(waist)), Vector3(0.09, 0.055, 0.03), trim)
		"stripes":
			for h in [waist - 0.18, waist - 0.3]:
				if h > 0.1:
					s.lathe([[h, _radius(profile, h) + 0.05], [h + 0.055, _radius(profile, h + 0.055) + 0.05]], func(_y): return trim, 0, 0.0, 28, Vector3.ZERO, 1)
		"backpack":
			var h := waist - 0.1
			s.box(Vector3(0, h, -_radius(profile, h) - 0.16), Vector3(0.52, 0.52, 0.28), trim)
			for side in [-1.0, 1.0]:
				s.tube([Vector3(side * 0.25, waist + 0.04, -_radius(profile, waist)), Vector3(side * 0.27, waist, front.call(waist) - 0.04),
					Vector3(side * 0.25, waist - 0.28, front.call(waist - 0.28))], 0.028, trim.darkened(0.25))
		"camera":
			var h := waist - 0.16
			s.box(Vector3(0, h, front.call(h) + 0.04), Vector3(0.24, 0.16, 0.1), Color("23232b"))
			gloss.ball(Vector3(0, h, front.call(h) + 0.1), Vector3(0.055, 0.055, 0.04), Color("20303c"))
			for side in [-1.0, 1.0]:
				s.tube([Vector3(side * 0.1, h + 0.08, front.call(h)), Vector3(side * 0.28, waist + 0.02, front.call(waist) - 0.08)], 0.014, Color("151515"))

static func _build(species: String, job_name: String) -> Dictionary:
	var spec: Array = SPECIES[species]
	var job: Array = JOBS[job_name]
	var skin: Color = spec[0]
	var profile: Array = spec[1]
	var top: float = profile[profile.size() - 1][0]
	var face_y: float = minf(top * 0.68, 1.02)
	var body := Shape.new()
	var gloss := Shape.new()
	var wide := 0.0
	for p in profile: wide = maxf(wide, p[1])
	body.lathe(profile, func(y): return skin.lightened(clampf((y / top - 0.5) * 0.14, 0.0, 0.1)).darkened(clampf(0.16 - y * 0.3, 0.0, 0.16)), spec[4], spec[5])
	_crown(body, spec[2], spec[3], top, wide)
	_clothes(body, gloss, job, profile, face_y, spec[4], spec[5])
	var hat_y := top - 0.06
	var hat_r := maxf(_radius(profile, hat_y - 0.04), 0.22) + 0.03
	if spec[2] == "cap":
		hat_y = top + 0.4
		hat_r = 0.3
	_hat(body, job[2], job[0], job[1], hat_y, hat_r)
	# face, on the surface of the body at eye height
	var front: float = _radius(profile, face_y) * (1.0 + spec[5] * 0.42)
	var gap := minf(front * 0.36, 0.2)
	var eye_z := sqrt(maxf(front * front - gap * gap, 0.01)) - 0.035
	var cheek := skin.lerp(Color("ff5d73"), 0.35)
	for side in [-1.0, 1.0]:
		var eye := Vector3(side * gap, face_y, eye_z)
		gloss.ball(eye, Vector3(0.115, 0.135, 0.085), Color("fbfbf7"))
		gloss.ball(eye + Vector3(-side * 0.012, -0.012, 0.072), Vector3(0.058, 0.07, 0.025), Color("3a2210"))
		gloss.ball(eye + Vector3(-side * 0.012, -0.012, 0.092), Vector3(0.032, 0.04, 0.012), Color("0a0604"))
		gloss.ball(eye + Vector3(-side * 0.035, 0.022, 0.1), Vector3(0.016, 0.018, 0.008), Color.WHITE)
		body.tube([eye + Vector3(-0.09, 0.15, 0.045), eye + Vector3(0, 0.185, 0.07), eye + Vector3(0.09, 0.15, 0.045)], 0.022, skin.darkened(0.55), -1.0, 6)
		body.ball(Vector3(side * (gap + 0.14), face_y - 0.17, sqrt(maxf(front * front - pow(gap + 0.14, 2), 0.01)) - 0.02), Vector3(0.065, 0.04, 0.035), cheek)
		if job[3] in ["glasses", "glasses_tie"]:
			var rim := []
			for k in 17:
				var a := TAU * k / 16
				rim.append(eye + Vector3(cos(a) * 0.14, sin(a) * 0.14, 0.11))
			body.tube(rim, 0.015, Color("2a2a2a"), -1.0, 6)
	if job[3] in ["glasses", "glasses_tie"]:
		body.tube([Vector3(-gap + 0.14, face_y, eye_z + 0.11), Vector3(gap - 0.14, face_y, eye_z + 0.11)], 0.012, Color("2a2a2a"))
	body.ball(Vector3(0, face_y - 0.1, front + 0.01), Vector3(0.055, 0.045, 0.05), skin.darkened(0.1))
	var mouth_y := face_y - 0.23
	var mouth_z: float = _radius(profile, mouth_y) * (1.0 + spec[5] * 0.42) + (0.06 if mouth_y < face_y - 0.36 else 0.012)
	var parts := {}
	var smile := Shape.new()
	smile.tube([Vector3(-0.13, 0.03, -0.035), Vector3(-0.06, -0.025, 0.004), Vector3(0.06, -0.025, 0.004), Vector3(0.13, 0.03, -0.035)], 0.022, Color("32101a"), -1.0, 6)
	var open := Shape.new()
	open.ball(Vector3.ZERO, Vector3(0.11, 0.085, 0.04), Color("32101a"))
	open.ball(Vector3(0, -0.035, 0.022), Vector3(0.065, 0.03, 0.025), Color("d65a6a"))
	open.ball(Vector3(0, 0.055, 0.025), Vector3(0.075, 0.018, 0.015), Color("fbfbf4"))
	parts["Smile"] = [smile.mesh(material(false)), Vector3(0, mouth_y, mouth_z)]
	parts["MouthOpen"] = [open.mesh(material(false)), Vector3(0, mouth_y - 0.01, mouth_z - 0.015)]
	for side in [["LidL", -1.0], ["LidR", 1.0]]:
		var lid := Shape.new()
		# a cap resting above the eye; rotating it forward shuts the eye
		lid.ball(Vector3.ZERO, Vector3(0.127, 0.148, 0.108), skin.darkened(0.05), Basis(Vector3.RIGHT, 0.32), 5, 14, 0.75, PI / 2)
		parts[side[0]] = [lid.mesh(material(false)), Vector3(side[1] * gap, face_y, eye_z)]
	# limbs hang from their joints
	var shoulder_y := face_y - 0.3
	var shoulder: float = _radius(profile, shoulder_y) * (1.0 + spec[5] * 0.2)
	var leg_colour := skin.darkened(0.3)
	for side in [["ArmL", -1.0], ["ArmR", 1.0]]:
		var arm := Shape.new()
		var x: float = side[1]
		arm.tube([Vector3.ZERO, Vector3(x * 0.16, -0.16, 0.02), Vector3(x * 0.19, -0.4, 0.05)], 0.07, job[0], 0.06)
		arm.tube([Vector3(x * 0.19, -0.4, 0.05), Vector3(x * 0.2, -0.5, 0.06)], 0.05, leg_colour)
		arm.ball(Vector3(x * 0.205, -0.56, 0.065), Vector3(0.085, 0.095, 0.075), Color("f4f1ea"))
		arm.ball(Vector3(x * 0.14, -0.53, 0.1), Vector3(0.035, 0.035, 0.05), Color("f4f1ea"))
		match job[3] if x > 0 else "":
			"briefcase_tie":
				arm.box(Vector3(x * 0.22, -0.78, 0.07), Vector3(0.12, 0.28, 0.4), Color("5a3a20"))
			"tool":
				arm.tube([Vector3(x * 0.21, -0.57, -0.06), Vector3(x * 0.21, -0.57, 0.32)], 0.025, Color("8a5a2b"))
				arm.box(Vector3(x * 0.21, -0.57, 0.34), Vector3(0.09, 0.22, 0.09), Color("8f969e"))
			"net":
				arm.tube([Vector3(x * 0.21, -0.75, 0.0), Vector3(x * 0.25, 0.55, 0.3)], 0.018, Color("7a5a30"))
			"palette":
				arm.ball(Vector3(x * 0.27, -0.56, 0.08), Vector3(0.02, 0.17, 0.2), Color("caa26a"))
				for k in 4:
					arm.ball(Vector3(x * 0.3, -0.5 - k % 2 * 0.1, -0.02 + k * 0.06), Vector3(0.012, 0.03, 0.03), [Color("d62f2f"), Color("2f7ad6"), Color("f2d230"), Color("3fae4a")][k])
			"bag":
				arm.box(Vector3(x * 0.3, -0.45, -0.06), Vector3(0.18, 0.3, 0.34), Color("8a5a2b"))
		parts[side[0]] = [arm.mesh(material(false)), Vector3(x * shoulder * 0.93, shoulder_y, 0)]
	for side in [["LegL", -1.0], ["LegR", 1.0]]:
		var leg := Shape.new()
		leg.tube([Vector3(0, 0.08, 0), Vector3(0, -0.24, 0)], 0.085, leg_colour, 0.07)
		leg.ball(Vector3(0, -0.3, 0.06), Vector3(0.14, 0.11, 0.21), job[1].darkened(0.25))
		leg.ball(Vector3(0, -0.375, 0.06), Vector3(0.15, 0.04, 0.22), Color("eeeae0"))
		parts[side[0]] = [leg.mesh(material(false)), Vector3(side[1] * minf(wide * 0.38, 0.24), 0.09, 0)]
	parts["Body"] = [body.mesh(material(false)), Vector3.ZERO]
	parts["Gloss"] = [gloss.mesh(material(true)), Vector3.ZERO]
	return parts

# the character with this species and job
static func index_of(species: int, job: int) -> int:
	for n in count():
		var p := pick(n)
		if p[0] == SPECIES.keys()[posmod(species, SPECIES.size())] and p[1] == JOBS.keys()[posmod(job, JOBS.size())]:
			return n
	return 0

# the same character laid out like the eggplant (parts are direct children), so a player
# can wear it and puppet.gd can move it
static func avatar(index: int, size := 1.15) -> Node3D:
	var source := build(index)
	var root := Node3D.new()
	root.name = "Veg"
	var lift := source.get_node("Lift")
	for part: Node3D in lift.get_children():
		lift.remove_child(part)
		part.position = (part.position + Vector3(0, 0.415, 0)) * size
		part.scale = Vector3.ONE * size
		root.add_child(part)
	for brow in ["BrowL", "BrowR"]:
		var node := Node3D.new()
		node.name = brow
		root.add_child(node)
	source.free()
	return root

# A ready character standing on y = 0. Facing +Z.
static func build(index: int) -> Node3D:
	var p := pick(index)
	var key: String = p[0] + "/" + p[1]
	if not _meshes.has(key): _meshes[key] = _build(p[0], p[1])
	var root := Node3D.new()
	root.name = "Veg"
	var lift := Node3D.new()
	lift.name = "Lift"
	lift.position.y = 0.415   # the soles touch the ground
	root.add_child(lift)
	for part in _meshes[key]:
		var node := MeshInstance3D.new()
		node.name = part
		node.mesh = _meshes[key][part][0]
		node.position = _meshes[key][part][1]
		# small parts stop drawing first: nobody can see an eyelid across the square
		node.visibility_range_end = 130.0 if part == "Body" else (75.0 if part.begins_with("Arm") or part.begins_with("Leg") or part == "Gloss" else 35.0)
		if part not in ["Body", "ArmL", "ArmR", "LegL", "LegR"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lift.add_child(node)
	lift.get_node("MouthOpen").visible = false
	return root
