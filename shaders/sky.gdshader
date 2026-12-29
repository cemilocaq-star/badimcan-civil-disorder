shader_type sky;
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float day = 1.0;

void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 top = mix(vec3(0.004, 0.008, 0.028), vec3(0.09, 0.27, 0.66), day);
	vec3 horizon = mix(vec3(0.028, 0.042, 0.09), vec3(0.52, 0.70, 0.88), day);
	float dusk = clamp(1.0 - abs(day - 0.3) * 3.0, 0.0, 1.0);
	horizon = mix(horizon, vec3(0.96, 0.48, 0.22), dusk * 0.65);
	vec3 col = mix(horizon, top, pow(h, 0.45));
	if (LIGHT0_ENABLED) {
		float a = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		col += LIGHT0_COLOR * (smoothstep(0.9995, 0.9998, a) * 6.0 + pow(a, 90.0) * 0.25) * day;
	}
	if (EYEDIR.y > 0.0) {
		vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.14) * 0.34;
		float c = texture(clouds, uv).r * 0.72 + texture(clouds, uv * 2.9 + 0.37).r * 0.38;
		c = smoothstep(0.52, 0.86, c) * smoothstep(0.0, 0.16, EYEDIR.y);
		float shade = texture(clouds, uv * 1.6 + 0.12).r;
		vec3 lit = mix(vec3(0.68, 0.73, 0.82), vec3(1.05, 1.02, 0.98), shade);
		col = mix(col, mix(vec3(0.05, 0.065, 0.11), lit, day), c * 0.9);
	} else {
		col = mix(horizon, vec3(0.17, 0.18, 0.15) * (0.15 + 0.85 * day), clamp(-EYEDIR.y * 7.0, 0.0, 1.0));
	}
	COLOR = col;
}
