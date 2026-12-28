extends MeshInstance3D
# planar əksetmə: güzgülənmiş kamera SubViewport-a çəkir, su shader-i onu göstərir
const SHADER := """
shader_type spatial;
render_mode unshaded;
uniform sampler2D reflection : source_color, filter_linear;
uniform vec3 deep : source_color = vec3(0.05, 0.3, 0.5);
void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 wave = vec2(sin(world.x * 1.7 + TIME * 1.3) + sin(world.z * 2.3 - TIME), cos(world.z * 1.9 + TIME * 1.1)) * 0.004;
	float fresnel = 0.35 + 0.6 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep, texture(reflection, vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + wave).rgb, fresnel);
}
"""
var main
var viewport := SubViewport.new()
var mirror := Camera3D.new()

func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(90, 34)
	mesh = plane
	layers = 2
	add_child(viewport)
	viewport.add_child(mirror)
	mirror.current = true
	# güzgü xətti çəkir ki, ACES iki dəfə tətbiq olunmasın
	mirror.environment = main.env.duplicate()
	mirror.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	mirror.environment.tonemap_white = 1.0
	mirror.cull_mask = 0xFFFFF & ~(2 | 4)  # suyun özü və torpaq görünməsin
	var shader := Shader.new()
	shader.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("reflection", viewport.get_texture())
	material_override = m

func _process(_dt: float) -> void:
	var cam: Camera3D = main.cam
	var active := cam.global_position.distance_to(global_position) < 100.0
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if not active: return
	var k := .35 if OS.has_feature("mobile") else .6
	viewport.size = Vector2i(get_viewport().get_visible_rect().size * k)
	var t := cam.global_transform
	var flip := Vector3(1, -1, 1)
	var basis_m := Basis(t.basis.x * flip, -(t.basis.y * flip), t.basis.z * flip)
	mirror.global_transform = Transform3D(basis_m, Vector3(t.origin.x, 2.0 * global_position.y - t.origin.y, t.origin.z))
	mirror.fov = cam.fov
	mirror.far = cam.far
	mirror.environment.background_energy_multiplier = main.env.background_energy_multiplier
