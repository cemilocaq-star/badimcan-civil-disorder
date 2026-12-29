// grass, palm leaflets: two sided, root-to-tip gradient and wind
shader_type spatial;
render_mode cull_disabled;
uniform vec3 base_color : source_color = vec3(0.09, 0.18, 0.03);
uniform vec3 tip_color : source_color = vec3(0.42, 0.56, 0.16);
uniform float wind = 0.07;
varying float tint;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 2.0 + w.x * 0.7 + w.z * 0.9) + 0.4 * sin(TIME * 4.3 + w.x * 2.1);
	VERTEX.xz += vec2(sway, sway * 0.5) * wind * UV.y * UV.y;
	tint = fract(sin(dot(floor(w.xz * 1.7), vec2(12.9898, 78.233))) * 43758.5453);
}
void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = mix(base_color, tip_color, UV.y) * (0.8 + 0.4 * tint);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	BACKLIGHT = ALBEDO * 0.4;
}
