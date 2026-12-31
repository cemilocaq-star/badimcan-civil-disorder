extends Node3D
# Time of day, weather, lightning, sky and post-processing. The host owns time and weather;
# clients receive them, so rain and lightning happen for everyone at once.
signal lightning(direction: Vector3)
signal weather_changed(kind: String)

const A = preload("res://assets.gd")
const Settings = preload("res://core/settings.gd")
const DAY_SECONDS := 720.0
# name -> [cloud cover, rain, fog density, sun strength]
const WEATHER := {"clear": [0.3, 0.0, 0.0009, 1.0], "cloudy": [0.62, 0.0, 0.0014, 0.75], "rain": [0.85, 0.75, 0.0032, 0.35],
	"storm": [1.0, 1.0, 0.0045, 0.2], "fog": [0.7, 0.0, 0.016, 0.45]}
const NAMES := {"clear": "Aydın", "cloudy": "Buludlu", "rain": "Yağışlı", "storm": "Tufan", "fog": "Dumanlı"}

var main
var time := 0.0          # seconds of world time, shared by every peer
var start_clock := 9.0
var clock := 9.0
var day := 1.0
var night_count := 0     # how many nights have started; used for rare events
var weather := "clear"
var cover := 0.3
var rain := 0.0
var wet := 0.0
var fog := 0.0009
var dim := 1.0
var flash := 0.0
var indoors := false
var env := Environment.new()
var sun := DirectionalLight3D.new()
var moon := DirectionalLight3D.new()
var sky_mat: ShaderMaterial
var attributes := CameraAttributesPractical.new()
var drops: GPUParticles3D
var rng := RandomNumberGenerator.new()
var _weather_left := 200.0
var _next_flash := 6.0
var _sky_at := [-1.0, -1.0]
var _was_night := false
var _roof_check := 0.0
var _sun_factor := 1.0

func _ready() -> void:
	name = "World"
	add_to_group("replicated")
	add_to_group("quality")
	rng.randomize()
	sky_mat = A.shader("sky", {"clouds": A.tex("clouds.jpg")})
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.22, 0.28, 0.52)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_sky_affect = 0.12
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.2
	env.glow_intensity = 0.75
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.05
	env.sdfgi_use_occlusion = true
	env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
	env.volumetric_fog_length = 90.0
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	we.camera_attributes = attributes
	add_child(we)
	sun.shadow_enabled = true
	sun.light_angular_distance = 0.6
	sun.shadow_blur = 1.3
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	moon.light_color = Color(0.56, 0.68, 1.0)
	moon.light_energy = 0.0
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	moon.rotation = Vector3(-0.9, -0.7, 0)
	add_child(moon)
	_make_rain()
	apply_quality()

func _make_rain() -> void:
	drops = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22, 1.0, 22)
	pm.direction = Vector3(0.08, -1, 0.03)
	pm.spread = 1.0
	pm.initial_velocity_min = 22.0
	pm.initial_velocity_max = 26.0
	pm.gravity = Vector3(0, -4, 0)
	drops.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.015, 0.75)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.8, 0.95, 0.32)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = m
	drops.draw_pass_1 = quad
	drops.lifetime = 0.75
	drops.amount = 4000
	drops.visibility_aabb = AABB(Vector3(-40, -30, -40), Vector3(80, 40, 80))
	drops.local_coords = false
	drops.emitting = false
	add_child(drops)

func apply_quality() -> void:
	var forward := Settings.unsupported("gi") == ""
	env.ssao_enabled = forward and Settings.get_value("ssao") > 0
	env.ssr_enabled = forward and Settings.get_value("ssr") > 0
	env.ssr_max_steps = [0, 24, 48, 96][Settings.get_value("ssr")]
	var gi: int = Settings.get_value("gi")
	env.sdfgi_enabled = forward and gi > 0
	env.sdfgi_cascades = 3 if gi == 1 else 5
	env.sdfgi_min_cell_size = 0.5 if gi == 2 else 0.8
	env.volumetric_fog_enabled = forward and Settings.get_value("volumetric_fog")
	var bloom: bool = Settings.get_value("bloom") and Settings.get_value("post_processing")
	env.glow_enabled = bloom
	env.adjustment_enabled = Settings.get_value("color_grading") and Settings.get_value("post_processing")
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if Settings.get_value("reflections") > 0 else Environment.REFLECTION_SOURCE_DISABLED
	env.sky.radiance_size = [Sky.RADIANCE_SIZE_32, Sky.RADIANCE_SIZE_64, Sky.RADIANCE_SIZE_128, Sky.RADIANCE_SIZE_256][Settings.get_value("reflections")]
	var q: int = Settings.get_value("shadow_quality")
	sun.shadow_enabled = q > 0
	# OpenGL draws shadowed sunlight in a second pass that comes out much brighter
	var bright: bool = q > 0 and Settings.method() == "gl_compatibility"
	_sun_factor = 0.55 if bright else 1.0
	env.tonemap_exposure = 0.78 if bright else 0.92
	env.adjustment_saturation = 1.0 if bright else 1.12
	sun.directional_shadow_max_distance = Settings.get_value("shadow_distance")
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if q < 2 else (DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q < 3 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS)
	sun.light_angular_distance = 0.9 if Settings.get_value("soft_shadows") else 0.0
	attributes.dof_blur_far_enabled = Settings.get_value("depth_of_field")
	attributes.dof_blur_far_distance = 60.0
	attributes.dof_blur_far_transition = 80.0
	attributes.dof_blur_amount = 0.06
	sky_mat.set_shader_parameter("cloud_quality", float(Settings.get_value("clouds")))
	var particles: int = Settings.get_value("particles")
	drops.amount = [600, 1500, 3000, 6000, 10000][particles]
	_sky_at = [-1.0, -1.0]

func set_weather(kind: String) -> void:
	if not WEATHER.has(kind) or kind == weather: return
	weather = kind
	weather_changed.emit(kind)

# host: pick what comes next, mostly fair weather
func _roll_weather() -> void:
	var next := {"clear": ["clear", "cloudy", "cloudy", "fog"], "cloudy": ["clear", "clear", "rain", "rain", "storm"],
		"rain": ["cloudy", "storm", "cloudy"], "storm": ["rain", "rain", "cloudy"], "fog": ["clear", "cloudy"]}
	var list: Array = next[weather]
	set_weather(list[rng.randi() % list.size()])
	_weather_left = rng.randf_range(110.0, 240.0)

func strike() -> void:
	if main.net.client: return
	var a := rng.randf() * TAU
	main.net.event("World", "strike", [Vector3(sin(a), 0.45, cos(a)), rng.randf_range(0.2, 1.6)])

func is_night() -> bool:
	return clock >= 21.0 or clock < 5.0

func advance(dt: float) -> void:
	time += dt
	clock = fposmod(start_clock + time * 24.0 / DAY_SECONDS, 24.0)
	var authority: bool = not main.net.client
	if authority:
		_weather_left -= dt
		if _weather_left <= 0.0: _roll_weather()
		if weather in ["storm", "rain"]:
			_next_flash -= dt
			if _next_flash <= 0.0:
				strike()
				_next_flash = rng.randf_range(5.0, 14.0) if weather == "storm" else rng.randf_range(14.0, 34.0)
	var night_now := is_night()
	if night_now and not _was_night: night_count += 1
	_was_night = night_now
	var w: Array = WEATHER[weather]
	var k := minf(1.0, dt * 0.25)
	cover = lerpf(cover, w[0], k)
	rain = move_toward(rain, w[1], dt * 0.14)
	fog = lerpf(fog, w[2], k)
	dim = lerpf(dim, w[3], k)
	# streets soak quickly and dry slowly
	wet = move_toward(wet, 1.0 if rain > 0.05 else 0.0, dt * (0.09 * maxf(rain, 0.4) if rain > 0.05 else 0.012))
	flash = maxf(0.0, flash - dt * 4.5)
	_apply_light()

func _apply_light() -> void:
	day = clampf(sin((clock - 6.0) / 24.0 * TAU) * 1.6 + 0.35, 0.0, 1.0)
	var elevation := sin((clock - 6.0) / 24.0 * TAU)
	sun.rotation = Vector3(-asin(clampf(elevation * 0.92, -1.0, 1.0)) - 0.02, (clock - 12.0) / 24.0 * TAU * 0.8 + 0.55, 0)
	var warm := clampf(1.0 - elevation * 2.2, 0.0, 1.0)
	sun.light_color = Color(1.0, 0.96, 0.9).lerp(Color(1.0, 0.62, 0.34), warm)
	sun.light_energy = day * 1.15 * dim * _sun_factor
	sun.visible = sun.light_energy > 0.01
	moon.light_energy = (1.0 - day) * 0.3 * maxf(dim, 0.45) + flash * 1.6
	moon.shadow_enabled = not sun.visible and Settings.get_value("shadow_quality") > 1
	env.background_energy_multiplier = 1.0 + flash * 0.8
	env.ambient_light_sky_contribution = lerpf(0.25, 1.0, day)
	env.ambient_light_energy = lerpf(0.9, 1.0, day) + flash
	var grey := smoothstep(0.55, 0.95, cover)
	env.fog_light_color = Color(0.05, 0.07, 0.13).lerp(Color(0.6, 0.73, 0.86).lerp(Color(0.45, 0.48, 0.52), grey), day)
	env.fog_density = fog
	env.fog_sky_affect = clampf(fog * 30.0, 0.05, 0.85)
	env.volumetric_fog_density = clampf(fog * 3.0, 0.004, 0.05)
	env.volumetric_fog_albedo = env.fog_light_color.lightened(0.3)
	moon.light_volumetric_fog_energy = 1.0 if Settings.get_value("volumetric_light") else 0.0
	sun.light_volumetric_fog_energy = 1.0 if Settings.get_value("volumetric_light") else 0.0
	# the sky only re-renders its radiance map when it visibly changed
	if absf(day - _sky_at[0]) > 0.01 or absf(cover - _sky_at[1]) > 0.02:
		_sky_at = [day, cover]
		sky_mat.set_shader_parameter("day", day)
		sky_mat.set_shader_parameter("cloud_cover", cover)
	sky_mat.set_shader_parameter("flash", flash)
	A.night(day * lerpf(1.0, 0.55, grey))
	RenderingServer.global_shader_parameter_set("night_amount", A.darkness)
	RenderingServer.global_shader_parameter_set("wetness", wet)
	RenderingServer.global_shader_parameter_set("rain_amount", rain)

func _process(dt: float) -> void:
	var cam: Camera3D = main.cam
	_roof_check -= dt
	if _roof_check <= 0.0 and rain > 0.0:
		_roof_check = 0.3
		var from := cam.global_position
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 30.0, 1)
		indoors = not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	drops.emitting = rain > 0.05 and not indoors and Settings.get_value("particles") > 0
	drops.amount_ratio = clampf(rain, 0.05, 1.0)
	drops.global_position = cam.global_position + Vector3(0, 10, 0) - cam.global_basis.z * 8.0 * Vector3(1, 0, 1)

# ------------------------------------------------------------------ replication

func net_full() -> Variant:
	return [time, start_clock, weather, cover, rain, wet, fog, dim, night_count]

func net_apply_full(d) -> void:
	time = d[0]
	start_clock = d[1]
	weather = d[2]
	cover = d[3]
	rain = d[4]
	wet = d[5]
	fog = d[6]
	dim = d[7]
	night_count = d[8]

func net_delta(_peer: int, _centre: Vector3) -> Variant:
	return [time, start_clock, weather, night_count]

func net_apply_delta(d) -> void:
	if absf(time - d[0]) > 0.3: time = d[0]
	start_clock = d[1]
	set_weather(d[2])
	night_count = d[3]

func net_event(method: String, args: Array) -> void:
	if method == "strike":
		flash = 1.0
		sky_mat.set_shader_parameter("flash_dir", args[0])
		lightning.emit(args[0])
		get_tree().call_group("audio", "thunder", args[1])
		get_tree().create_timer(0.14).timeout.connect(func(): flash = maxf(flash, 0.8))
