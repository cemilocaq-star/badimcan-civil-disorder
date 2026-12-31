extends RefCounted
# All user settings: stored in user://settings.cfg, applied to the running game.
# Every graphics value here changes real rendering state; see apply() and the "quality" group.
const PATH := "user://settings.cfg"
const PRESETS := ["Çox aşağı", "Aşağı", "Orta", "Yüksək", "Çox yüksək", "Ultra", "Kinematoqrafik", "Fərdi"]
const CUSTOM := 7

# one column per preset, very low .. cinematic
const GRAPHICS := {
	"texture_quality": [0, 1, 2, 2, 3, 3, 3],
	"texture_filter": [0, 1, 1, 2, 2, 2, 2],
	"anisotropy": [0, 1, 2, 3, 4, 4, 4],
	"shadow_quality": [0, 1, 2, 3, 3, 4, 5],
	"shadow_resolution": [1024, 1024, 2048, 4096, 4096, 8192, 8192],
	"shadow_distance": [30, 45, 70, 110, 140, 180, 240],
	"soft_shadows": [false, false, false, false, true, true, true],
	"gi": [0, 0, 0, 0, 0, 1, 2],
	"ssao": [0, 0, 0, 1, 2, 2, 3],
	"ssr": [0, 0, 0, 1, 2, 2, 3],
	"reflections": [0, 0, 1, 2, 2, 3, 3],
	"light_quality": [0, 1, 1, 2, 2, 3, 3],
	"volumetric_fog": [false, false, false, false, true, true, true],
	"volumetric_light": [false, false, false, false, false, true, true],
	"clouds": [0, 1, 1, 2, 2, 3, 3],
	"water": [0, 1, 1, 2, 2, 3, 3],
	"vegetation": [0, 1, 2, 2, 3, 3, 4],
	"particles": [0, 1, 2, 2, 3, 3, 4],
	"antialiasing": [0, 1, 1, 2, 2, 3, 5],
	"render_scale": [0.55, 0.7, 0.85, 1.0, 1.0, 1.0, 1.25],
	"view_distance": [220, 320, 450, 650, 850, 1100, 1500],
	"lod_quality": [0, 0, 1, 2, 2, 3, 4],
	"geometry_detail": [0, 0, 1, 2, 2, 3, 3],
	"post_processing": [false, true, true, true, true, true, true],
	"motion_blur": [false, false, false, false, false, false, true],
	"depth_of_field": [false, false, false, false, false, false, true],
	"bloom": [false, false, true, true, true, true, true],
	"color_grading": [false, true, true, true, true, true, true],
}
# settings that are not part of a quality preset
const OTHER := {
	"preset": 3, "fps_limit": 0, "vsync": true, "dynamic_resolution": false, "target_fps": 60,
	"show_stats": false, "show_frame_graph": false,
	"volume_master": 0.9, "volume_music": 0.7, "volume_effects": 0.9, "volume_ambience": 0.8,
	"volume_voice": 1.0, "volume_ui": 0.7, "dialogue_density": 1.0,
	"subtitles": true, "subtitle_size": 1, "subtitle_opacity": 0.55, "subtitle_position": 0,
	"mouse_sensitivity": 1.0, "touch_sensitivity": 1.0, "gamepad_sensitivity": 1.0, "invert_y": false,
	"touch_always": false, "button_scale": 1.0, "button_opacity": 0.6, "touch_layout": {}, "bindings": {},
	"language": "az", "first_person": false, "relay_url": "", "advanced_network": false,
}
static var values := {}
static var loaded := false
static var path := PATH

static func is_mobile() -> bool:
	return OS.has_feature("mobile")

static func method() -> String:
	return RenderingServer.get_current_rendering_method()

# Godot features that exist only in some renderers. Returns "" when usable, else the reason.
static func unsupported(key: String) -> String:
	if key in ["gi", "ssao", "ssr", "volumetric_fog", "volumetric_light"] and method() != "forward_plus":
		return "yalnız PC (Forward+) rendererində"
	if key in ["soft_shadows", "depth_of_field"] and method() == "gl_compatibility":
		return "OpenGL rendererində yoxdur"
	return ""

static func default_preset() -> int:
	return 1 if is_mobile() else 3

static func load_file() -> void:
	values = OTHER.duplicate(true)
	values.preset = default_preset()
	_fill(values.preset)
	var f := ConfigFile.new()
	if f.load(path) == OK:
		for key in f.get_section_keys("settings") if f.has_section("settings") else []:
			if values.has(key):
				var v = f.get_value("settings", key)
				if typeof(v) == typeof(values[key]) or (v is float and values[key] is int) or (v is int and values[key] is float):
					values[key] = v
	values.preset = clampi(int(values.preset), 0, CUSTOM)
	loaded = true

static func save() -> void:
	var f := ConfigFile.new()
	for key in values:
		f.set_value("settings", key, values[key])
	f.save(path)

static func get_value(key: String):
	if not loaded: load_file()
	return values[key]

static func _fill(preset: int) -> void:
	for key in GRAPHICS:
		values[key] = GRAPHICS[key][preset]

static func set_preset(preset: int) -> void:
	if not loaded: load_file()
	values.preset = preset
	if preset != CUSTOM:
		_fill(preset)
		# phones cannot afford the desktop shadow atlas at any preset
		if is_mobile(): values.shadow_resolution = mini(values.shadow_resolution, 4096)

# changing one graphics option turns the preset into "custom"
static func set_value(key: String, v) -> void:
	if not loaded: load_file()
	values[key] = v
	if GRAPHICS.has(key): values.preset = CUSTOM

static func apply(tree: SceneTree) -> void:
	if not loaded: load_file()
	var view := tree.root
	Engine.max_fps = int(values.fps_limit)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED)
	view.texture_mipmap_bias = [1.6, 0.7, 0.0, -0.4][values.texture_quality]
	view.anisotropic_filtering_level = values.anisotropy
	var aa: int = values.antialiasing  # 0 off, 1 FXAA, 2 MSAA 2x, 3 MSAA 4x, 4 TAA, 5 MSAA 4x + FXAA
	# OpenGL has neither FXAA nor TAA: use the nearest MSAA instead of doing nothing
	if method() == "gl_compatibility": aa = [0, 2, 2, 3, 3, 3][aa]
	view.msaa_3d = [0, 0, 1, 2, 0, 2][aa]
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa == 1 or aa == 5 else Viewport.SCREEN_SPACE_AA_DISABLED
	view.use_taa = aa == 4 and method() == "forward_plus"
	set_scale(tree, float(values.render_scale))
	# above 2.5 px thin parts such as chair legs come apart
	view.mesh_lod_threshold = [2.5, 2.0, 1.5, 1.0, 0.5][values.lod_quality]
	var q: int = values.shadow_quality
	RenderingServer.directional_soft_shadow_filter_set_quality([0, 1, 2, 3, 4, 5][q])
	RenderingServer.positional_soft_shadow_filter_set_quality([0, 1, 2, 3, 4, 5][q])
	RenderingServer.directional_shadow_atlas_set_size(int(values.shadow_resolution), true)
	view.positional_shadow_atlas_size = 1024 if q < 3 else 2048
	RenderingServer.environment_set_ssao_quality(clampi(values.ssao, 0, 3), values.ssao < 3, 0.5, 2, 50, 300)
	RenderingServer.environment_set_ssr_roughness_quality(clampi(values.ssr, 0, 3))
	RenderingServer.camera_attributes_set_dof_blur_quality(2 if values.preset >= 5 else 1, false)
	apply_audio()
	tree.call_group("quality", "apply_quality")

const BUSES := {"Music": "volume_music", "SFX": "volume_effects", "Ambience": "volume_ambience", "Voice": "volume_voice", "UI": "volume_ui"}

static func _bus(name: String) -> int:
	var i := AudioServer.get_bus_index(name)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, name)
		AudioServer.set_bus_send(i, "Master")
	return i

static func apply_audio() -> void:
	if not loaded: load_file()
	var levels := {"Master": values.volume_master}
	for name in BUSES:
		_bus(name)
		levels[name] = values[BUSES[name]]
	for name in levels:
		var i := AudioServer.get_bus_index(name)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(float(levels[name]), 0.0001)))
		AudioServer.set_bus_mute(i, float(levels[name]) <= 0.001)

static func set_scale(tree: SceneTree, scale: float) -> void:
	var view := tree.root
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 0.99 and method() == "forward_plus" else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = clampf(scale, 0.4, 1.5)
