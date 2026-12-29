// alpha-tested leaf cards: soft crown normals on both sides, back light and wind
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform float cutoff = 0.42;
uniform float wind = 0.05;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 1.7 + w.x * 0.9 + w.y * 1.3) + 0.5 * sin(TIME * 3.1 + w.z * 2.0);
	VERTEX.x += sway * wind * clamp(VERTEX.y / 4.0, 0.0, 1.0);
	VERTEX.z += sway * wind * 0.6 * clamp(VERTEX.y / 4.0, 0.0, 1.0);
}
void fragment() {
	vec4 c = texture(albedo_tex, UV);
	if (c.a < cutoff) discard;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = c.rgb * tint;
	ROUGHNESS = 0.78;
	SPECULAR = 0.25;
	BACKLIGHT = c.rgb * 0.35;
}
