extends RefCounted
# Shared PBR materials, assigned to GLB surfaces by material name ("kind" or "kind_rrggbb").
static var cache := {}
static var darkness := 0.0  # 0 noon .. 1 night

static func tex(file: String) -> Texture2D:
	return load("res://textures/" + file)

static func std(color: Color, rough := .8, metal := 0.0, albedo := "", normal := "", scale := 1.0, depth := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if albedo != "": m.albedo_texture = tex(albedo)
	if normal != "":
		m.normal_enabled = true
		m.normal_texture = tex(normal)
		m.normal_scale = depth
	m.uv1_scale = Vector3(scale, scale, 1)
	# baked ambient occlusion lives in vertex colours (white where a mesh has none)
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

static func coat(m: StandardMaterial3D, amount := 1.0, rough := .08) -> StandardMaterial3D:
	m.clearcoat_enabled = true
	m.clearcoat = amount
	m.clearcoat_roughness = rough
	return m

static func glow(m: StandardMaterial3D, color: Color, energy := 2.5) -> StandardMaterial3D:
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

static func glass(color: Color, alpha: float) -> StandardMaterial3D:
	var m := std(Color(color, alpha), .03, .35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

static func skin(color: Color) -> StandardMaterial3D:
	var m := std(color, 1.0, 0.0, "skin.jpg", "skin_n.jpg", 1.0, .55)
	m.roughness_texture = tex("skin_r.jpg")
	m.metallic_specular = .6
	m.rim_enabled = true
	m.rim = .18
	m.rim_tint = .8
	return coat(m, .35, .12)

static func shader(file: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/" + file + ".gdshader")
	for key in params:
		m.set_shader_parameter(key, params[key])
	return m

static func mat(name: String) -> Material:
	if not cache.has(name):
		var m := make(name)
		m.resource_name = name
		cache[name] = m
	return cache[name]

static func make(name: String) -> Material:
	match name:
		"leaves": return shader("foliage", {"albedo_tex": tex("leaves.png")})
		"grassblade": return shader("blade")
		"palmleaf": return shader("blade", {"base_color": Color(.11, .24, .04), "tip_color": Color(.34, .5, .1), "wind": .12})
	var kind := name
	var tint := Color.WHITE
	var cut := name.rfind("_")
	if cut > 0 and name.length() - cut == 7 and name.substr(cut + 1).is_valid_hex_number():
		kind = name.substr(0, cut)
		tint = Color(name.substr(cut + 1))
	match kind:
		# --- eggplant ---
		"skin": return skin(Color(.30, .055, .40))
		"lid": return std(Color(.25, .045, .33), .5, 0, "skin.jpg", "skin_n.jpg", 1.0, .4)
		"lid_edge": return std(Color(.11, .015, .15), .55)
		"limb": return skin(Color(.20, .04, .27))
		"calyx": return std(Color(.95, 1.0, .85), .72, 0, "calyx.jpg", "calyx_n.jpg", 2.0, .9)
		"calyx_in": return std(Color(.55, .65, .4), .85, 0, "calyx.jpg", "calyx_n.jpg", 2.0)
		"stem": return std(Color(.92, .95, .72), .7, 0, "calyx.jpg", "calyx_n.jpg", 3.0, 1.2)
		"stem_cut": return std(Color(.62, .55, .3), .9, 0, "", "rock_n.jpg", 4.0)
		"eye_white": return coat(std(Color(.9, .89, .87), .12))
		"iris_rim": return coat(std(Color(.09, .04, .015), .05))
		"iris": return coat(std(Color(.42, .23, .06), .05))
		"pupil": return coat(std(Color(.004, .003, .003), .02))
		"eye_glint": return glow(std(Color.WHITE, .1), Color.WHITE, .8)
		"brow": return std(Color(.035, .008, .04), .55)
		"mouth": return std(Color(.07, .003, .015), .45)
		"lip": return coat(std(Color(.34, .035, .17), .28), .6)
		"tongue": return std(Color(.68, .17, .22), .35)
		"teeth": return coat(std(Color(.9, .87, .77), .2))
		"glove": return std(Color(.84, .83, .8), .85, 0, "", "fabric_n.jpg", 9.0, .7)
		"glove_seam": return std(Color(.45, .44, .42), .8)
		"sock": return std(Color(.88, .88, .86), .9, 0, "", "fabric_n.jpg", 12.0)
		"shoe_out": return std(Color(.05, .045, .045), .92)
		"shoe_sole": return std(Color(.86, .84, .78), .55, 0, "", "concrete_n.jpg", 5.0, .25)
		"shoe_upper": return std(Color(.56, .035, .05), .62, 0, "", "fabric_n.jpg", 10.0, .8)
		"shoe_trim": return std(Color(.9, .9, .88), .4)
		"lace": return std(Color(.92, .91, .86), .8, 0, "", "fabric_n.jpg", 16.0)
		# --- outfits ---
		"hat": return std(tint, .8, 0, "", "fabric_n.jpg", 8.0, .8)
		"hat_dark": return std(tint, .6, 0, "", "fabric_n.jpg", 8.0, .8)
		"gold": return std(Color(1.0, .74, .3), .24, 1.0)
		"frame_dark": return std(Color(.025, .025, .03), .2, .4)
		"glass_clear": return glass(Color(.72, .85, .95), .16)
		"shirt": return std(Color(.86, .89, .93), .85, 0, "", "fabric_n.jpg", 10.0)
		"gloss_black": return coat(std(Color(.012, .012, .015), .14))
		"cushion": return std(Color(.03, .03, .035), .92, 0, "", "fabric_n.jpg", 12.0)
		"neon": return glow(std(Color(.0, .9, 1.0), .3), Color(.0, .9, 1.0), 2.5)
		"straw": return std(Color(.77, .6, .28), .82, 0, "", "fabric_n.jpg", 3.0, 2.0)
		"straw_dark": return std(Color(.52, .37, .14), .85)
		# --- weapons ---
		"wpaint": return coat(std(tint, .34, .45), .6)
		"gunmetal": return std(Color(.085, .09, .1), .33, .85, "", "concrete_n.jpg", 3.0, .15)
		"polymer": return std(Color(.04, .04, .045), .6, 0, "", "concrete_n.jpg", 8.0, .35)
		"steel": return std(Color(.55, .57, .6), .27, 1.0)
		"lens": return coat(std(Color(.05, .11, .2), .02, .9))
		# --- light cars (colour of "paint" comes from the instance) ---
		"carglass": return plain(std(Color(.03, .05, .07), .05, .7))
		"cardark": return plain(std(Color(.015, .015, .017), .8))
		"carchrome": return plain(std(Color(.6, .61, .65), .25, 1.0))
		"cartail": return plain(glow(std(Color(.5, .02, .02), .2), Color(.6, .02, .02), .35))
		"carhead": return plain(std(Color(.85, .87, .82), .1, .4))
		# --- moving surfaces ---
		"belt": return shader("belt")
		"fountainwater": return glass(Color(.35, .65, .8), .7)
		"waterjet": return glass(Color(.8, .92, 1.0), .45)
		# --- world ---
		"frame": return std(Color(.86, .84, .78), .42)
		"palmbark": return std(Color(.95, .82, .62), .95, 0, "bark.jpg", "bark_n.jpg", 1.2, 1.2)
		"coconut": return std(Color(.28, .17, .07), .75, 0, "bark.jpg", "bark_n.jpg", 2.0)
		"palmstem": return std(Color(.2, .36, .08), .7)
		"petal": return std(tint, .6)
		"brick": return rough(std(tint, 1.0, 0, "brick.jpg", "brick_n.jpg", .5), "brick_r.jpg")
		"plaster": return std(tint, .88, 0, "plaster.jpg", "plaster_n.jpg", .35, .8)
		"concrete": return std(tint, .86, 0, "concrete.jpg", "concrete_n.jpg", .6)
		"stone": return std(tint * Color(1.04, 1.0, .94), .78, 0, "concrete.jpg", "concrete_n.jpg", .9, .6)
		"paving": return rough(std(tint, 1.0, 0, "paving.jpg", "paving_n.jpg", .42), "paving_r.jpg")
		"asphalt": return rough(std(tint, 1.0, 0, "asphalt.jpg", "asphalt_n.jpg", .28), "asphalt_r.jpg")
		"wood": return rough(std(tint, 1.0, 0, "wood.jpg", "wood_n.jpg" if ResourceLoader.exists("res://textures/wood_n.jpg") else "bark_n.jpg", .7, .6), "wood_r.jpg")
		"sand": return std(tint, .95, 0, "sand.jpg", "sand_n.jpg", .3)
		"rock": return std(tint, .9, 0, "rock.jpg", "rock_n.jpg", .5)
		"bark": return std(tint, .95, 0, "bark.jpg", "bark_n.jpg", 1.0, 1.4)
		"tile": return std(tint, .55, 0, "concrete.jpg", "concrete_n.jpg", 1.4, .5)
		"fabric": return std(tint, .85, 0, "", "fabric_n.jpg", 6.0)
		"glossy": return coat(std(tint, .3), .5)
		"matte": return std(tint, .85, 0, "", "concrete_n.jpg", 2.0, .3)
		"metal": return std(tint, .32, 1.0, "", "concrete_n.jpg", 1.0, .12)
		"paint": return coat(std(tint, .35, .55))
		"rubber": return std(Color(.022, .022, .024), .9, 0, "", "concrete_n.jpg", 4.0, .5)
		"emit": return glow(std(tint, .3), tint, 2.0)
		"lampglass": return glow(std(Color(1.0, .93, .75), .15), Color(1.0, .8, .45), 0.0)
		"winlit": return glow(std(Color(.09, .12, .15), .04, .75), Color(1.0, .74, .42), 0.0)
		"windark": return std(Color(.17, .24, .31), .04, .85)
		"glass": return glass(Color(.55, .72, .82), .3)
	push_warning("unknown material " + name)
	return std(tint)

# ignores per-instance colours
static func plain(m: StandardMaterial3D) -> StandardMaterial3D:
	m.vertex_color_use_as_albedo = false
	return m

static func rough(m: StandardMaterial3D, file: String) -> StandardMaterial3D:
	if ResourceLoader.exists("res://textures/" + file):
		m.roughness_texture = tex(file)
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	return m

static func apply(node: Node) -> void:
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := part.mesh
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i)
			if m and not m.resource_path.begins_with("res://models/car"):
				mesh.surface_set_material(i, mat(m.resource_name))

static func model(scene: PackedScene) -> Node3D:
	var node: Node3D = scene.instantiate()
	apply(node)
	return node

# recolour every surface of a given material name on one instance
static func tint(node: Node, names: Array, material: Material) -> void:
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var m := part.mesh.surface_get_material(i)
			if m and m.resource_name in names:
				part.set_surface_override_material(i, material)

# outfit colours for one character
static func recolor(model: Node, color: Color) -> void:
	var id := color.to_html(false)
	if not cache.has("who_" + id):
		cache["who_" + id] = [skin(color), std(color.darkened(.12), .5, 0, "skin.jpg", "skin_n.jpg", 1.0, .4),
			skin(color.darkened(.3)), std(color.darkened(.55), .55)]
	var m: Array = cache["who_" + id]
	tint(model, ["skin"], m[0])
	tint(model, ["lid"], m[1])
	tint(model, ["limb"], m[2])
	tint(model, ["lid_edge"], m[3])

static func car(paint := Color(.55, .012, .012), parked := false) -> Node3D:
	var c: Node3D = load("res://models/car.glb").instantiate()
	if not cache.has("car_glass"):
		var g := std(Color(.1, .17, .22, .26), .02, .4)
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g.cull_mode = BaseMaterial3D.CULL_DISABLED
		cache["car_glass"] = g
	for part: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var m := part.mesh.surface_get_material(i)
			if m.resource_name == "Glass":
				part.set_surface_override_material(i, cache["car_glass"])
			elif m.resource_name.begins_with("Paint 1"):
				var key := "car_" + paint.to_html(false)
				if not cache.has(key):
					var p: StandardMaterial3D = m.duplicate()
					p.albedo_color = paint
					p.metallic = .55
					p.roughness = .24
					cache[key] = coat(p, 1.0, .05)
				part.set_surface_override_material(i, cache[key])
	if not parked: return c
	# solid while parked, out of the way while somebody drives it
	var solid := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.7, 1.4, 5.0)
	shape.shape = box
	shape.position = Vector3(0, .75, .3)
	solid.add_child(shape)
	c.add_child(solid)
	c.visibility_changed.connect(func(): shape.set_deferred("disabled", not c.visible))
	return c

# windows and street lamps light up after dark (day: 0 night .. 1 noon)
static func night(day: float) -> void:
	var k := clampf(1.0 - day * 1.6, 0.0, 1.0)
	darkness = k
	(mat("winlit") as StandardMaterial3D).emission_energy_multiplier = k * 2.2
	(mat("lampglass") as StandardMaterial3D).emission_energy_multiplier = k * 5.0
