shader_type spatial;
// Building walls. Windows, frames and the rooms behind them are all computed here
// (interior mapping), so a whole city district is one draw call.
// UV = metres along the wall and up from the ground. UV2 = (window spacing, floor height).
// COLOR.rgb = wall colour, COLOR.a * 16 = style (0 glass tower, 1 office, 2 apartment,
// 3 old stone, 4 brick, 5 plaster, 6 industrial, 7 neon venue).

uniform sampler2D concrete_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D brick_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D plaster_tex : source_color, filter_linear_mipmap_anisotropic;
global uniform float night_amount;
global uniform float wetness;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float rect(vec2 f, vec2 lo, vec2 hi, vec2 aa) {
	vec2 a = smoothstep(lo - aa, lo + aa, f);
	vec2 b = 1.0 - smoothstep(hi - aa, hi + aa, f);
	return a.x * a.y * b.x * b.y;
}

// colour of the room seen through a window; p in the unit cell, d = view ray in cell space
vec3 room(vec2 p, vec3 d, vec2 id, out float ceiling_hit) {
	float depth = 1.1;
	d.z = max(d.z, 0.05);
	vec3 o = vec3(p, 0.0);
	float tx = d.x > 0.0 ? (1.0 - o.x) / d.x : -o.x / min(d.x, -1e-4);
	float ty = d.y > 0.0 ? (1.0 - o.y) / d.y : -o.y / min(d.y, -1e-4);
	float tz = depth / d.z;
	float t = min(tz, min(abs(tx), abs(ty)));
	vec3 h = o + d * t;
	float pick = hash(id);
	vec3 wall = mix(vec3(0.62, 0.55, 0.45), vec3(0.42, 0.5, 0.56), step(0.5, pick));
	wall = mix(wall, vec3(0.55, 0.38, 0.34), step(0.8, pick));
	vec3 col = wall;
	ceiling_hit = 0.0;
	if (t == tz) {
		// back wall: a door or picture and one piece of furniture
		float f = hash(id + 3.1);
		col = mix(col, wall * 0.45, rect(h.xy, vec2(0.12 + f * 0.4, 0.0), vec2(0.3 + f * 0.4, 0.62), vec2(0.005)));
		col = mix(col, vec3(0.2, 0.12, 0.08), rect(h.xy, vec2(0.6 - f * 0.45, 0.0), vec2(0.92 - f * 0.45, 0.28), vec2(0.005)));
		col = mix(col, vec3(0.75, 0.7, 0.55), rect(h.xy, vec2(0.62 - f * 0.4, 0.55), vec2(0.8 - f * 0.4, 0.75), vec2(0.005)));
	} else if (abs(tx) < abs(ty)) {
		col = wall * 0.8;
	} else if (d.y > 0.0) {
		col = vec3(0.8, 0.78, 0.74);
		ceiling_hit = rect(vec2(h.x, h.z / depth), vec2(0.35, 0.3), vec2(0.65, 0.7), vec2(0.02));
	} else {
		col = vec3(0.3, 0.2, 0.13) * (0.85 + 0.3 * step(0.5, fract(h.x * 6.0)));
	}
	// corners are darker
	col *= mix(1.0, 0.65, smoothstep(0.55, 1.1, h.z) * 0.6 + smoothstep(0.35, 0.5, abs(h.x - 0.5)) * 0.4);
	// half-drawn blinds or curtains
	float blind = hash(id + 9.7);
	if (blind > 0.62) {
		float level = 1.0 - (blind - 0.62) * 1.6;
		if (p.y > level) col = mix(vec3(0.8, 0.76, 0.66), vec3(0.55, 0.62, 0.7), step(0.8, blind)) * (0.85 + 0.15 * step(0.5, fract(p.y * 14.0)));
	}
	return col;
}

void fragment() {
	int style = int(COLOR.a * 16.0 + 0.5);
	vec2 spacing = UV2;
	vec2 cell = vec2(UV.x / spacing.x, UV.y / spacing.y);
	vec2 id = floor(cell);
	vec2 f = fract(cell);
	vec2 aa = clamp(fwidth(cell), vec2(0.001), vec2(0.5));

	vec2 lo = vec2(0.24, 0.25);
	vec2 hi = vec2(0.76, 0.8);
	float frame = 0.035;
	if (style == 0) { lo = vec2(0.025, 0.06); hi = vec2(0.975, 0.985); frame = 0.012; }
	else if (style == 1) { lo = vec2(0.07, 0.28); hi = vec2(0.93, 0.88); frame = 0.02; }
	else if (style == 2) { lo = vec2(0.2, 0.3); hi = vec2(0.8, 0.82); }
	else if (style == 3) { lo = vec2(0.33, 0.26); hi = vec2(0.67, 0.78); frame = 0.05; }
	else if (style == 6) { lo = vec2(0.12, 0.55); hi = vec2(0.88, 0.86); }
	else if (style == 7) { lo = vec2(0.1, 0.2); hi = vec2(0.9, 0.75); }

	float outer = rect(f, lo - frame, hi + frame, aa);
	float inner = rect(f, lo, hi, aa);
	if (style == 3 || style == 5) {
		// arched tops
		vec2 c = vec2((f.x - 0.5) * spacing.x, (f.y - hi.y) * spacing.y);
		float r = (hi.x - lo.x) * 0.5 * spacing.x;
		if (f.y > hi.y && style == 3) {
			inner = 1.0 - smoothstep(r - 0.02, r + 0.02, length(c));
			outer = 1.0 - smoothstep(r + frame * spacing.x - 0.02, r + frame * spacing.x + 0.02, length(c));
		}
	}
	float mullion = 0.0;
	if (style != 0 && style != 3) mullion = max(mullion, 1.0 - step(frame * 0.6, abs(f.x - 0.5)));
	// no windows below a parapet or on a blank gable strip
	float open_band = step(0.0, UV.y);

	vec3 wall;
	float rough = 0.85;
	if (style == 4) wall = texture(brick_tex, UV * 0.5).rgb * 1.25;
	else if (style == 3) wall = texture(stone_tex, UV * 0.33).rgb * 1.35;
	else if (style == 5 || style == 7) wall = texture(plaster_tex, UV * 0.3).rgb * 1.15;
	else wall = texture(concrete_tex, UV * 0.4).rgb * 1.3;
	wall *= COLOR.rgb;
	// floor slabs, a ledge under each window and rain streaks
	float slab = 1.0 - smoothstep(0.035, 0.05, f.y);
	wall *= mix(1.0, 1.18, slab * step(0.5, float(style != 0)));
	float ledge = rect(f, vec2(lo.x - frame * 2.0, lo.y - 0.07), vec2(hi.x + frame * 2.0, lo.y - frame), aa);
	wall = mix(wall, COLOR.rgb * 1.15, ledge * step(1.5, float(style)));
	float under = rect(f, vec2(lo.x, 0.05), vec2(hi.x, lo.y - 0.07), aa + 0.02);
	wall *= 1.0 - under * 0.12 * hash(id + 1.7);
	wall *= mix(0.72, 1.0, smoothstep(0.0, 1.6, UV.y));

	vec3 frame_col = style == 0 || style == 1 ? vec3(0.09, 0.11, 0.13) : (style == 3 ? COLOR.rgb * 0.7 : vec3(0.82, 0.8, 0.74));
	vec3 albedo = mix(wall, frame_col, outer * open_band);
	vec3 emission = vec3(0.0);
	float metal = 0.0;

	float glass = inner * (1.0 - mullion * step(0.5, float(style != 0))) * open_band;
	if (glass > 0.001) {
		vec3 n = normalize(world_normal);
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), n));
		vec3 view = normalize(world_pos - CAMERA_POSITION_WORLD);
		vec3 d = vec3(dot(view, right) / spacing.x, view.y / spacing.y, -dot(view, n) / 4.0);
		float lamp;
		vec3 inside = room(f, d, id + floor(world_pos.xz * 0.05) * step(0.5, float(style == 0)), lamp);
		float lit = step(0.62, hash(id + floor(world_pos.xz / 9.0) * 3.7)) * night_amount;
		vec3 light = mix(vec3(1.0, 0.72, 0.42), vec3(0.75, 0.85, 1.0), step(0.82, hash(id + 5.5)));
		float fres = pow(1.0 - clamp(dot(-view, n), 0.0, 1.0), 3.0);
		float see = (style == 0 ? 0.3 : 0.55) * (1.0 - fres * 0.8);
		vec3 interior = inside * mix(0.28 * (1.0 - night_amount * 0.9), 1.5, lit) * mix(vec3(1.0), light, lit) + lamp * lit * light * 2.0;
		vec3 glass_tint = style == 0 ? COLOR.rgb * 0.55 : vec3(0.05, 0.07, 0.09);
		albedo = mix(albedo, glass_tint, glass);
		emission = interior * see * glass + interior * lit * 0.35 * glass;
		metal = glass * (style == 0 ? 0.75 : 0.35);
		rough = mix(rough, 0.04, glass);
	}
	if (style == 7) {
		// neon strips between floors
		float strip = 1.0 - smoothstep(0.02, 0.035, abs(f.y - 0.92));
		vec3 neon = 0.5 + 0.5 * cos(6.2832 * (hash(floor(world_pos.xz / 20.0)) + vec3(0.0, 0.33, 0.67)));
		emission += neon * strip * (0.3 + night_amount * 2.5);
		albedo = mix(albedo, neon, strip);
	}
	float wet = wetness * (1.0 - glass);
	ALBEDO = albedo * mix(1.0, 0.72, wet);
	ROUGHNESS = mix(rough, 0.3, wet * 0.7);
	METALLIC = metal;
	EMISSION = emission;
}
