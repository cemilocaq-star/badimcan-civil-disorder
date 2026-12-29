shader_type spatial;
render_mode unshaded;
// planar reflection rippled by two scrolling normal maps
uniform sampler2D reflection : source_color, filter_linear;
uniform sampler2D ripples : repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.02, 0.2, 0.32);
uniform float day = 1.0;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 a = texture(ripples, world.xz * 0.09 + TIME * vec2(0.021, 0.013)).rg * 2.0 - 1.0;
	vec2 b = texture(ripples, world.xz * 0.23 - TIME * vec2(0.017, 0.029)).rg * 2.0 - 1.0;
	vec2 wave = a + b * 0.6;
	vec3 eye = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - eye);
	vec3 n = normalize(vec3(wave.x * 0.22, 1.0, wave.y * 0.22));
	float fresnel = 0.12 + 0.82 * pow(1.0 - clamp(dot(n, to_cam), 0.0, 1.0), 3.0);
	vec3 mirror = texture(reflection, vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + wave * 0.018).rgb;
	float glint = pow(clamp(dot(reflect(-to_cam, n), normalize(vec3(0.45, 0.55, 0.7))), 0.0, 1.0), 220.0);
	ALBEDO = mix(deep * (0.15 + 0.85 * day), mirror, fresnel) + vec3(glint * 1.6 * day);
}
