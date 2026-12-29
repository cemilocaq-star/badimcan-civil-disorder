shader_type spatial;
uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
varying vec3 wpos;
varying float flatness;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	flatness = (MODEL_MATRIX * vec4(NORMAL, 0.0)).y;
}

void fragment() {
	vec2 uv = wpos.xz;
	float m = texture(macro, uv * 0.0057).r;
	vec3 near = texture(grass, uv * 0.27).rgb;
	vec3 far = texture(grass, uv * 0.041 + 0.3).rgb;
	vec3 g = mix(near, near * far * 4.0, 0.45) * mix(0.75, 1.25, m);
	vec3 r = texture(rock, uv * 0.11).rgb;
	float slope = 1.0 - flatness;
	float k = smoothstep(0.1, 0.28, slope + (m - 0.5) * 0.12);
	float snow = smoothstep(48.0, 62.0, wpos.y + (m - 0.5) * 16.0) * (1.0 - smoothstep(0.35, 0.6, slope));
	ALBEDO = mix(mix(g, r, k), vec3(0.88, 0.91, 0.95), snow);
	NORMAL_MAP = mix(texture(grass_n, uv * 0.27).rgb, texture(rock_n, uv * 0.11).rgb, k);
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = 0.95 - snow * 0.35;
	SPECULAR = 0.25;
}
