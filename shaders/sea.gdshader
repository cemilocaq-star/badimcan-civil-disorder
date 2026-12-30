shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back;
// lit water: layered ripples, swell, sky and screen-space reflections, foam on the shore
uniform sampler2D ripples : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.015, 0.14, 0.2);
uniform vec3 shallow : source_color = vec3(0.08, 0.38, 0.36);
uniform float swell = 0.16;
uniform float shore_z = 1e9;  // foam and clearer water near this world z
global uniform float rain_amount;

varying vec3 world;

float wave(vec2 p) {
	return sin(p.y * 0.21 + TIME * 1.1 + sin(p.x * 0.07) * 2.0) * 0.6 + sin((p.x + p.y) * 0.13 - TIME * 0.8) * 0.4;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float calm = clamp((world.z - shore_z) / 25.0, 0.0, 1.0);
	VERTEX.y += wave(world.xz) * swell * calm;
}

void fragment() {
	vec2 p = world.xz;
	vec2 a = texture(ripples, p * 0.071 + TIME * vec2(0.019, 0.011)).rg * 2.0 - 1.0;
	vec2 b = texture(ripples, p * 0.19 - TIME * vec2(0.015, 0.027)).rg * 2.0 - 1.0;
	vec2 c = texture(ripples, p * 0.013 + TIME * vec2(0.004, -0.003)).rg * 2.0 - 1.0;
	float dist = length(world - CAMERA_POSITION_WORLD);
	float fade = 1.0 / (1.0 + dist * 0.006);
	vec2 n = (a * 0.55 + b * 0.35) * fade + c * 0.45;
	n += (texture(ripples, p * 0.9 + TIME * 0.25).rg * 2.0 - 1.0) * rain_amount * 0.5 * fade;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(n.x * 0.35, 1.0, n.y * 0.35)), 0.0)).xyz);
	float near_shore = 1.0 - clamp((world.z - shore_z) / 18.0, 0.0, 1.0);
	float froth = texture(noise_tex, p * 0.06 + vec2(TIME * 0.01, 0.0)).r;
	float tide = sin(TIME * 0.7 + p.x * 0.05) * 1.6;
	float foam = smoothstep(0.55, 0.75, froth) * (1.0 - smoothstep(1.0, 6.0, abs(world.z - shore_z - 3.0 - tide))) * step(shore_z, 1e8);
	vec3 body = mix(deep, shallow, near_shore * 0.8);
	ALBEDO = mix(body, vec3(0.85, 0.9, 0.9), foam);
	ROUGHNESS = mix(0.06, 0.7, foam);
	METALLIC = 0.0;
	SPECULAR = 0.65;
	ALPHA = mix(0.94, 0.55, near_shore) + foam * 0.4;
}
