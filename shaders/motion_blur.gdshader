shader_type spatial;
// Camera motion blur: each pixel is smeared along the way it travelled since the last frame.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform mat4 previous_view_projection;
uniform float strength = 0.45;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	vec4 world = INV_VIEW_MATRIX * vec4(view.xyz, 1.0);
	vec4 before = previous_view_projection * world;
	vec2 previous = vec2(before.x, -before.y) / before.w * 0.5 + 0.5;
	// the player stays sharp: nearby pixels hardly blur
	vec2 velocity = (SCREEN_UV - previous) * strength * smoothstep(6.0, 16.0, length(view.xyz));
	velocity *= min(1.0, 0.03 / max(length(velocity), 0.0001));
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		sum += texture(screen_tex, SCREEN_UV - velocity * (float(i) / 7.0 - 0.5)).rgb;
	}
	ALBEDO = sum / 8.0;
}
