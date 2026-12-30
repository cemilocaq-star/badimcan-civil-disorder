shader_type spatial;
// City ground drawn from the surface map (world/surface.gd):
// R = surface id, G = road axis (1 along X, 2 along Z, 3 crossing), B = position across the road,
// A = zebra crossing. The same map drives footstep sounds.

uniform sampler2D surface_map : filter_linear, repeat_disable;
uniform vec4 map_rect;  // x, z, width, depth in metres
uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D paving : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D paving_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D concrete : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
global uniform float wetness;
global uniform float rain_amount;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float line_at(float value, float at, float half_width) {
	float aa = fwidth(value);
	return 1.0 - smoothstep(half_width - aa, half_width + aa, abs(value - at));
}

void fragment() {
	vec2 uv = wpos.xz;
	ivec2 size = textureSize(surface_map, 0);
	vec2 muv = (uv - map_rect.xy) / map_rect.zw;
	ivec2 px = clamp(ivec2(muv * vec2(size)), ivec2(0), size - 1);
	vec4 here = texelFetch(surface_map, px, 0);
	int id = int(here.r * 255.0 + 0.5);
	int axis = int(here.g * 255.0 + 0.5);
	float macro = texture(noise_tex, uv * 0.0057).r;
	float detail = texture(noise_tex, uv * 0.047).r;

	vec3 col;
	vec3 nm = vec3(0.5, 0.5, 1.0);
	float rough = 0.9;
	float puddle_bias = 0.0;
	if (id == 1 || id == 9) {
		col = texture(asphalt, uv * 0.22).rgb * mix(0.82, 1.12, macro);
		nm = texture(asphalt_n, uv * 0.22).rgb;
		rough = 0.82;
		puddle_bias = 0.08;
		vec3 paint = vec3(0.82, 0.8, 0.74);
		float mark = 0.0;
		if (id == 1 && (axis == 1 || axis == 2)) {
			float across = texture(surface_map, muv).b * 2.0 - 1.0;  // -1 .. 1 across the road
			float along = axis == 1 ? uv.x : uv.y;
			float dash = step(fract(along / 6.0), 0.55);
			float centre = line_at(across, 0.0, 0.028) * dash;
			col = mix(col, vec3(0.86, 0.66, 0.1), centre * 0.92);
			mark = line_at(abs(across), 0.82, 0.022);
			if (here.a > 0.5) {
				mark = step(fract((axis == 1 ? uv.y : uv.x) / 1.2), 0.55) * (1.0 - smoothstep(0.8, 0.84, abs(across)));
			}
		} else if (id == 9) {
			float bay = max(step(fract(uv.x / 3.0), 0.04) * step(fract(uv.y / 12.0), 0.42), step(fract(uv.y / 12.0), 0.012));
			mark = bay;
		}
		// worn paint
		col = mix(col, paint, mark * (0.65 + 0.35 * detail));
		rough = mix(rough, 0.6, mark);
	} else if (id == 2) {
		col = texture(paving, uv * 0.42).rgb * vec3(0.93, 0.91, 0.87) * mix(0.9, 1.1, macro);
		nm = texture(paving_n, uv * 0.42).rgb;
		rough = 0.86;
	} else if (id == 3) {
		col = texture(paving, uv * 0.36).rgb * vec3(1.0, 0.86, 0.7);
		// lighter bands cross the square
		float band = max(line_at(fract(uv.x / 12.0), 0.5, 0.035), line_at(fract(uv.y / 12.0), 0.5, 0.035));
		col = mix(col, texture(concrete, uv * 0.5).rgb * vec3(1.15, 1.08, 0.95), band);
		nm = texture(paving_n, uv * 0.36).rgb;
		rough = 0.82;
	} else if (id == 4) {
		// old-town limestone setts
		vec2 cell = uv / vec2(0.62, 0.44);
		cell.x += 0.5 * step(1.0, mod(cell.y, 2.0));
		vec2 f = fract(cell);
		float shade = fract(sin(dot(floor(cell), vec2(12.99, 78.23))) * 43758.5453);
		float edge = min(min(f.x, 1.0 - f.x) * 1.4, min(f.y, 1.0 - f.y));
		float stone = smoothstep(0.03, 0.14, edge);
		col = texture(concrete, uv * 0.7).rgb * mix(vec3(1.05, 0.88, 0.66), vec3(0.8, 0.7, 0.56), shade);
		col *= mix(0.45, 1.05, stone);
		nm = vec3(0.5 + (f.x - 0.5) * (1.0 - stone) * -0.8, 0.5 + (f.y - 0.5) * (1.0 - stone) * -0.8, 1.0);
		rough = 0.78;
	} else if (id == 5) {
		col = texture(concrete, uv * 0.28).rgb * mix(0.75, 1.0, macro);
		float joint = max(step(fract(uv.x / 4.0), 0.008), step(fract(uv.y / 4.0), 0.008));
		col *= 1.0 - joint * 0.4;
	} else if (id == 6) {
		col = texture(sand, uv * 0.3).rgb * vec3(1.05, 0.97, 0.82) * mix(0.9, 1.1, macro);
		nm = texture(sand_n, uv * 0.3).rgb;
		rough = 0.97;
		puddle_bias = -0.5;
	} else if (id == 7) {
		vec2 cell = uv / 2.4;
		float shade = fract(sin(dot(floor(cell), vec2(41.3, 17.9))) * 9631.7);
		float joint = max(step(fract(cell.x), 0.012), step(fract(cell.y), 0.012));
		col = texture(concrete, uv * 0.9).rgb * mix(vec3(0.62, 0.64, 0.68), vec3(0.8, 0.79, 0.78), shade) * (1.0 - joint * 0.5);
		rough = 0.55;
	} else if (id == 8) {
		col = texture(sand, uv * 0.21).rgb * vec3(0.55, 0.43, 0.32) * mix(0.6, 1.15, macro);
		float oil = smoothstep(0.66, 0.74, texture(noise_tex, uv * 0.021).r);
		col = mix(col, vec3(0.03, 0.025, 0.02), oil);
		nm = texture(sand_n, uv * 0.21).rgb;
		rough = mix(0.95, 0.15, oil);
	} else {
		vec3 near_g = texture(grass, uv * 0.27).rgb;
		vec3 far_g = texture(grass, uv * 0.041 + 0.3).rgb;
		col = mix(near_g, near_g * far_g * 4.0, 0.45) * mix(0.75, 1.25, macro);
		nm = texture(grass_n, uv * 0.27).rgb;
		rough = 0.95;
		puddle_bias = -0.3;
	}
	// rain: everything darkens, low spots fill with mirror-like water
	float puddle = smoothstep(0.56, 0.62, texture(noise_tex, uv * 0.013).r + puddle_bias + (detail - 0.5) * 0.1) * wetness;
	col *= mix(1.0, 0.68, wetness);
	rough = mix(rough, 0.32, wetness * 0.8);
	col = mix(col, col * 0.55, puddle);
	rough = mix(rough, 0.02, puddle);
	nm = mix(nm, vec3(0.5, 0.5, 1.0), puddle);
	if (rain_amount > 0.01) {
		// drop rings
		vec2 g = uv * 2.2;
		vec2 c = floor(g);
		float t = fract(TIME * 1.6 + fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453));
		vec2 o = fract(g) - 0.5;
		float d = length(o);
		float ring = smoothstep(0.05, 0.0, abs(d - t * 0.45)) * (1.0 - t) * puddle * rain_amount;
		nm.xy += normalize(o + 1e-4) * ring * 0.45;
	}
	ALBEDO = col;
	NORMAL_MAP = nm;
	ROUGHNESS = rough;
	SPECULAR = mix(0.3, 0.6, wetness);
}
