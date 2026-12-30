shader_type sky;
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float day = 1.0;
uniform float cloud_cover = 0.35;   // 0 clear .. 1 overcast
uniform float cloud_quality = 2.0;  // 0 none, 1 flat, 2 layered, 3 layered and lit
uniform float flash = 0.0;          // lightning
uniform vec3 flash_dir = vec3(0.3, 0.5, -0.8);

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	float grey = smoothstep(0.55, 0.95, cloud_cover);
	vec3 top = mix(vec3(0.006, 0.011, 0.036), vec3(0.09, 0.27, 0.66), day);
	vec3 horizon = mix(vec3(0.045, 0.055, 0.105), vec3(0.52, 0.70, 0.88), day);
	float dusk = clamp(1.0 - abs(day - 0.3) * 3.0, 0.0, 1.0);
	horizon = mix(horizon, vec3(0.96, 0.48, 0.22), dusk * 0.65);
	vec3 col = mix(horizon, top, pow(h, 0.45));
	vec3 overcast = mix(vec3(0.028, 0.033, 0.05), vec3(0.36, 0.39, 0.44), day);
	col = mix(col, overcast, grey * 0.85);
	float night = 1.0 - smoothstep(0.0, 0.45, day);
	if (night > 0.0 && EYEDIR.y > 0.0) {
		// stars
		vec3 cell = floor(EYEDIR * 260.0);
		float s = hash(cell);
		float twinkle = 0.75 + 0.25 * sin(TIME * 2.0 + s * 700.0);
		col += vec3(smoothstep(0.9965, 1.0, s) * twinkle * night * (1.0 - grey) * smoothstep(0.02, 0.3, EYEDIR.y));
	}
	if (LIGHT0_ENABLED) {
		float a = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		col += LIGHT0_COLOR * (smoothstep(0.9995, 0.9998, a) * 6.0 + pow(a, 90.0) * 0.25) * day * (1.0 - grey);
	}
	// moon
	vec3 moon_dir = normalize(vec3(-0.45, 0.55, -0.7));
	float m = dot(EYEDIR, moon_dir);
	float disc = smoothstep(0.99955, 0.99968, m);
	float craters = texture(clouds, EYEDIR.xy * 14.0).r;
	col = mix(col, vec3(0.85, 0.87, 0.95) * (0.7 + craters * 0.5) * 1.4, disc * night * (1.0 - grey));
	col += vec3(0.1, 0.13, 0.22) * pow(max(m, 0.0), 200.0) * night * (1.0 - grey);
	if (EYEDIR.y > 0.0 && cloud_quality > 0.5) {
		vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.14) * 0.34 + TIME * vec2(0.0016, 0.0009);
		float c = texture(clouds, uv).r * 0.72;
		c += (cloud_quality > 1.5) ? texture(clouds, uv * 2.9 + 0.37 + TIME * 0.001).r * 0.38 : 0.19;
		float edge = mix(0.78, 0.18, cloud_cover);
		c = smoothstep(edge - 0.16, edge + 0.2, c) * smoothstep(0.0, 0.16, EYEDIR.y);
		float shade = texture(clouds, uv * 1.6 + 0.12).r;
		vec3 lit = mix(vec3(0.68, 0.73, 0.82), vec3(1.05, 1.02, 0.98), shade);
		lit = mix(lit, lit * 0.45, grey);
		if (cloud_quality > 2.5 && LIGHT0_ENABLED) {
			// silver lining towards the sun
			lit += LIGHT0_COLOR * pow(max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0), 8.0) * 0.35 * (1.0 - shade);
		}
		lit = mix(lit, lit * vec3(1.1, 0.72, 0.55), dusk * 0.7);
		col = mix(col, mix(vec3(0.05, 0.062, 0.1), lit, day), c * 0.92);
	} else if (EYEDIR.y <= 0.0) {
		col = mix(mix(horizon, overcast, grey), vec3(0.17, 0.18, 0.15) * (0.15 + 0.85 * day), clamp(-EYEDIR.y * 7.0, 0.0, 1.0));
	}
	col += vec3(0.55, 0.62, 0.9) * flash * (0.25 + 1.4 * pow(max(dot(EYEDIR, normalize(flash_dir)), 0.0), 6.0));
	COLOR = col;
}
