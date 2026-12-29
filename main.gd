extends Node3D
const CH := 128.0
const A = preload("res://assets.gd")
const SCENERY = preload("res://scenery.gd")
const PUPPET = preload("res://puppet.gd")
const EGG = preload("res://models/eggplant.glb")
# ad, forma rəngi, papaq rəngi, sürət
const TYPES = [["Satıcı","7b2a8c","ff9800",2.0],["İdmançı","1f6fb5","ff1744",7.0],
	["Nənə","a08ac0","e91e63",1.3],["Polis","1a237e","121a4a",3.5],["Ofisçi","4a4a66","2a2a30",3.0],
	["Rəqqas","d92f86","00e5ff",3.0],["Fermer","4d6b22","d9a93e",2.2]]
# model, x, z, hündürlük, dönüş
const BLOCKS := [["shop",-30,-30,9,0.0],["restaurant",0,-32,14,0.0],["bank",30,-30,7,0.0],
	["police",-32,0,6,PI / 2],["office",32,2,11,-PI / 2],["cafe",-28,32,5,PI]]
var noise := FastNoiseLite.new()
var chunks := {}
var npcs := []
var buttons := {}
var player: CharacterBody3D
var net
var playground: Node3D
var city
var weapons
var car: Node3D
var cam := Camera3D.new()
var sun := DirectionalLight3D.new()
var moon := DirectionalLight3D.new()
var env := Environment.new()
var label := Label.new()
var tree_mesh: Mesh
var tree_hi: Mesh
var ground_mat: ShaderMaterial
var sky_mat: ShaderMaterial
var sky_day := -1.0
var day := 1.0
var stick := Vector2.ZERO
var origin := Vector2.ZERO
var move_id := -1
var look_id := -1
var yaw := 0.0
var pitch := .3
var clock := 9.0
var time := 0.0
var driving := false
var first_person := false

func hgt(x: float, z: float) -> float:
	var mask := clampf((Vector2(x, z).length() - 150.0) / 80.0, 0.0, 1.0)
	return mask * pow(noise.get_noise_2d(x, z) * .5 + .5, 3) * 90.0

func mesh(m: Mesh, material: Material, pos: Vector3, parent: Node) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = material
	i.position = pos
	parent.add_child(i)
	return i

func make_body(pos: Vector3) -> CharacterBody3D:
	var b := CharacterBody3D.new()
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = .7
	s.height = 2.2
	c.shape = s
	c.position.y = 1.1
	b.add_child(c)
	var pivot := Node3D.new()
	b.add_child(pivot)
	var egg := A.model(EGG)
	egg.set_script(PUPPET)
	pivot.add_child(egg)
	b.position = pos
	b.floor_snap_length = .6
	add_child(b)
	return b

func block(d: Array) -> void:
	var size := Vector3(10, d[3], 10)
	var body := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	c.shape = shape
	c.position.y = size.y / 2.0
	body.add_child(c)
	var model := A.model(load("res://models/%s.glb" % d[0]))
	model.rotation.y = d[4]
	body.add_child(model)
	body.position = Vector3(d[1], 0, d[2])
	add_child(body)

func npc_hat(egg: Node3D, t: int) -> void:
	var hat := A.model(load("res://models/hat_%d.glb" % t))
	egg.add_child(hat)
	var color := Color(TYPES[t][2])
	A.tint(hat, ["hat"], A.mat("hat_" + color.to_html(false)))
	A.tint(hat, ["hat_dark"], A.mat("hat_dark_" + color.darkened(.45).to_html(false)))

func _ready() -> void:
	randomize()
	noise.seed = randi()
	noise.frequency = .008
	ground_mat = A.shader("terrain", {"grass": A.tex("grass.jpg"), "grass_n": A.tex("grass_n.jpg"),
		"rock": A.tex("rock.jpg"), "rock_n": A.tex("rock_n.jpg"), "macro": A.tex("clouds.jpg")})
	for pair in [["tree", false], ["tree_hi", true]]:
		var inst := A.model(load("res://models/%s.glb" % pair[0]))
		var m: Mesh = inst.find_children("*", "MeshInstance3D", true, false)[0].mesh
		if pair[1]: tree_hi = m
		else: tree_mesh = m
		inst.free()
	sky_mat = A.shader("sky", {"clouds": A.tex("clouds.jpg")})
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = .9
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_density = .0016
	env.fog_sky_affect = .15
	# SSAO yalnız Forward+ (PC) rendererində işləyir
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.0
	env.glow_enabled = true
	env.glow_intensity = .7
	env.glow_bloom = .03
	env.glow_hdr_threshold = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.shadow_enabled = true
	# yumşaq kölgə: PC-də PCSS, hamıda filtrlənmiş kənar
	sun.light_angular_distance = 1.0
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 120.0
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	moon.light_color = Color(.55, .68, 1.0)
	moon.light_energy = 0.0
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	moon.rotation = Vector3(-.9, -.7, 0)
	add_child(moon)
	env.ambient_light_color = Color(.16, .22, .42)
	cam.far = 600.0
	add_child(cam)
	for d in BLOCKS:
		block(d)
	add_child(SCENERY.new())
	player = make_body(Vector3(0, .5, 9))
	car = A.car()
	car.name = "Car"
	car.visible = false
	player.get_child(1).add_child(car)
	player.set_script(preload("res://player.gd"))
	player.call("setup")
	playground = preload("res://playground.gd").new()
	add_child(playground)
	city = preload("res://city.gd").new()
	city.main = self
	add_child(city)
	get_viewport().mesh_lod_threshold = 4.0 if OS.has_feature("mobile") else 1.0
	for i in 14:
		var t := i % TYPES.size()
		var b := make_body(Vector3(randf_range(-22, 22), .5, randf_range(4, 14)))
		var egg: Node3D = b.get_child(1).get_child(0)
		A.recolor(egg, Color(TYPES[t][1]))
		npc_hat(egg, t)
		if OS.has_feature("mobile"):
			for part: MeshInstance3D in egg.find_children("*", "MeshInstance3D", true, false):
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		npcs.append({"body": b, "type": t, "work": b.position, "home": Vector3(randf_range(-22, 22), 0, randf_range(19, 26)), "phase": randf() * TAU})
	var ui := CanvasLayer.new()
	add_child(ui)
	label.position = Vector2(24, 20)
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, .6))
	ui.add_child(label)
	var actions := {"Tullan": jump, "Götür": act.bind("grab"), "Sürüş": act.bind("slide"), "Yıxıl": act.bind("ragdoll"), "Rəqs": act.bind("dance"), "Kamera": toggle_camera, "Maşın": toggle_car}
	var n := 0
	for title in actions:
		var btn := Button.new()
		btn.text = title
		btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(btn)
		btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		btn.offset_left = -220 - (n / 3) * 210
		btn.offset_right = -30 - (n / 3) * 210
		btn.offset_top = -130 - (n % 3) * 120
		btn.offset_bottom = -30 - (n % 3) * 120
		buttons[btn] = actions[title]
		n += 1
	stream(true)
	net = preload("res://net.gd").new()
	net.name = "Net"
	net.main = self
	add_child(net)
	weapons = preload("res://weapons/system.gd").new()
	weapons.name = "Weapons"
	weapons.main = self
	add_child(weapons)

func jump() -> void:
	act("jump")

func toggle_camera() -> void:
	first_person = not first_person
	player.get("pivot").visible = not first_person

func toggle_car() -> void:
	act("use_car")

func load_chunk(k: Vector2i) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 64
	for j in n + 1:
		for i in n + 1:
			var x := (float(i) / n - .5) * CH
			var z := (float(j) / n - .5) * CH
			var h := hgt(x + k.x * CH, z + k.y * CH)
			st.set_uv(Vector2(i, j) / float(n))
			st.add_vertex(Vector3(x, h, z))
	for j in n:
		for i in n:
			var a = j * (n + 1) + i
			for q in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				st.add_index(q)
	st.generate_normals()
	st.generate_tangents()
	var ground := mesh(st.commit(), ground_mat, Vector3(k.x * CH, 0, k.y * CH), self)
	ground.layers = 4
	ground.create_trimesh_collision()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k)
	var spots: Array[Transform3D] = []
	for t in 16:
		var p := Vector2(rng.randf_range(-64, 64), rng.randf_range(-64, 64))
		var w := p + Vector2(k) * CH
		var y := hgt(w.x, w.y) if w.length() > 155.0 else -100.0
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(.75, 1.25))
		spots.append(Transform3D(basis, Vector3(p.x, y, p.y)))
	# yaxında yüksək poliqonlu ağac, uzaqda yüngül
	var lod := 80.0 if OS.has_feature("mobile") else 160.0
	var near := forest(ground, tree_hi, spots)
	near.visibility_range_end = lod
	forest(ground, tree_mesh, spots).visibility_range_begin = lod
	chunks[k] = ground
	SCENERY.meadow(ground, k, hgt)

func forest(parent: Node3D, m: Mesh, spots: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	parent.add_child(node)
	return node

func act(a: String) -> void:
	net.act(a)

func stream(all := false) -> void:
	var want := {}
	for p: Node3D in get_tree().get_nodes_in_group("player"):
		var c := Vector2i((Vector2(p.position.x, p.position.z) / CH).round())
		var r := 2 if p == player else 1
		for i in range(-r, r + 1):
			for j in range(-r, r + 1):
				want[c + Vector2i(i, j)] = true
	for old in chunks.keys():
		if not want.has(old):
			chunks[old].queue_free()
			chunks.erase(old)
	for cell in want:
		if not chunks.has(cell):
			load_chunk(cell)
			if not all:
				return

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			for b in buttons:
				if b.get_global_rect().has_point(e.position):
					buttons[b].call()
					return
			if e.position.x < get_viewport().get_visible_rect().size.x / 2 and move_id < 0:
				move_id = e.index
				origin = e.position
			else:
				look_id = e.index
		else:
			if e.index == move_id:
				move_id = -1
				stick = Vector2.ZERO
			if e.index == look_id:
				look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == move_id:
			stick = ((e.position - origin) / 90.0).limit_length()
		elif e.index == look_id:
			look(e.relative)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		look(e.relative)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_SPACE: jump()
		if e.physical_keycode == KEY_V: toggle_camera()
		if e.physical_keycode == KEY_C: toggle_car()
		if e.physical_keycode == KEY_E: act("grab")
		if e.physical_keycode == KEY_SHIFT: act("slide")
		if e.physical_keycode == KEY_R: act("ragdoll")

func look(r: Vector2) -> void:
	yaw -= r.x * .006
	pitch = clampf(pitch + r.y * .004, -.5, 1.1)

func key(k: Key) -> float:
	return float(Input.is_physical_key_pressed(k))

func _physics_process(dt: float) -> void:
	time += dt
	clock = fmod(clock + dt / 10.0, 24.0)
	var v := (stick + Vector2(key(KEY_D) - key(KEY_A), key(KEY_S) - key(KEY_W))).limit_length()
	var dir := Vector3(v.x, 0, v.y).rotated(Vector3.UP, yaw)
	net.tick(dir, dt)
	player.position.x = clampf(player.position.x, -30000.0, 30000.0)
	player.position.z = clampf(player.position.z, -30000.0, 30000.0)
	for n in ([] if net.client else npcs):
		var b: CharacterBody3D = n.body
		if b.position.distance_to(player.position) > 150.0:
			continue
		if b.get_meta("stun", 0.0) > 0.0:
			b.set_meta("stun", b.get_meta("stun") - dt)
			b.velocity.y -= 26.0 * dt
			b.move_and_slide()
			b.get_child(1).rotation.x += dt * 10.0
			continue
		var t: int = n.type
		var sleep := clock >= 22.0 or clock < 6.0
		if t == 3: sleep = false
		elif t == 5: sleep = clock >= 8.0 and clock < 16.0
		var goal: Vector3 = n.home if sleep else n.work
		if not sleep and (t == 1 or t == 3):
			var a = time * (.6 if t == 1 else .2) + n.phase
			goal += Vector3(cos(a), 0, sin(a)) * 11.0
		elif not sleep:
			goal.x += sin(time * .2 + n.phase) * 6.0
		goal = city.life(n, goal, clock)
		var d := goal - b.position
		d.y = 0
		var s: float = TYPES[t][3] if d.length() > 1.0 else 0.0
		d = d.normalized() * s
		b.velocity = Vector3(d.x, b.velocity.y - 26.0 * dt, d.z)
		b.move_and_slide()
		var pivot: Node3D = b.get_child(1)
		if s > 0: pivot.rotation.y = atan2(d.x, d.z)
		var lying := sleep and s == 0
		pivot.rotation.x = -1.4 if lying else 0.0
		pivot.position.y = .7 if lying else 0.0
	stream()
	day = clampf(sin((clock - 6.0) / 24.0 * TAU) + .4, 0.0, 1.0)
	sun.rotation = Vector3(-(clock - 6.0) / 24.0 * TAU, .6, 0)
	sun.light_energy = day * 1.05
	moon.light_energy = (1.0 - day) * .32
	env.background_energy_multiplier = lerpf(.5, 1.0, day)
	env.ambient_light_sky_contribution = lerpf(.3, 1.0, day)
	env.fog_light_color = Color(.04, .06, .12).lerp(Color(.58, .72, .86), day)
	if absf(day - sky_day) > .01:
		sky_day = day
		sky_mat.set_shader_parameter("day", day)
	A.night(day)
	label.text = "Saat %02d:00   Mərkəz: %.1f km" % [int(clock), Vector2(player.position.x, player.position.z).length() / 1000.0]
	var head := player.position + Vector3.UP * 1.8
	if first_person:
		cam.position = head
		cam.rotation = Vector3(-pitch, yaw, 0)
	else:
		var p := head + Vector3(0, 0, 9).rotated(Vector3.RIGHT, -pitch).rotated(Vector3.UP, yaw)
		p.y = maxf(p.y, hgt(p.x, p.z) + 1.0)
		cam.position = p
		cam.look_at(head)
