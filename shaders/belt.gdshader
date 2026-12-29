shader_type spatial;
// conveyor surface: UVs are in metres, ribs travel at the belt speed
uniform float speed = 5.0;

void fragment() {
	float u = fract((UV.x - TIME * speed) * 2.2);
	float rib = smoothstep(0.1, 0.16, u) * (1.0 - smoothstep(0.34, 0.4, u));
	ALBEDO = mix(vec3(0.018), vec3(0.07), rib);
	ROUGHNESS = mix(0.85, 0.55, rib);
}
