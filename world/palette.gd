extends RefCounted
# Materials shared by the procedural city. Colour comes from vertex colours.
const A = preload("res://assets.gd")
static var cache := {}

static func get_mat(name: String) -> Material:
	if cache.has(name): return cache[name]
	var m: Material
	match name:
		"facade":
			var s := A.shader("facade", {"concrete_tex": A.tex("concrete.jpg"), "brick_tex": A.tex("brick.jpg"),
				"stone_tex": A.tex("paving.jpg"), "plaster_tex": A.tex("plaster.jpg")})
			m = s
		"trim": m = A.std(Color.WHITE, 0.8, 0.0, "", "concrete_n.jpg", 0.8, 0.5)
		"metal": m = A.std(Color.WHITE, 0.38, 0.75)
		"gloss": m = A.std(Color.WHITE, 0.15, 0.3)
		"lawn": m = A.std(Color.WHITE, 0.95, 0.0, "grass.jpg", "grass_n.jpg", 0.27)
		"wood": m = A.std(Color.WHITE, 0.7, 0.0, "wood.jpg", "bark_n.jpg", 1.0, 0.4)
		"cloth": m = A.std(Color.WHITE, 0.95, 0.0, "", "fabric_n.jpg", 4.0)
		"roof": m = A.std(Color.WHITE, 0.95, 0.0, "concrete.jpg", "concrete_n.jpg", 0.25)
		"tiles": m = A.std(Color.WHITE, 0.75, 0.0, "brick.jpg", "brick_n.jpg", 0.8)
		"glow":
			var g := StandardMaterial3D.new()
			g.vertex_color_use_as_albedo = true
			g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m = g
		"glass":
			var gl := A.std(Color(0.7, 0.85, 0.95, 0.22), 0.03, 0.4)
			gl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gl.cull_mode = BaseMaterial3D.CULL_DISABLED
			m = gl
		_:
			m = A.std(Color.WHITE, 0.85)
	cache[name] = m
	return m
