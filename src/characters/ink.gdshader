shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

uniform bool fine_ink = false;
uniform bool fade_distance = true;

uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	// Device depth is affine across a flat face. Second differences reject sloping floors.
	vec2 step_uv = vec2(fine_ink ? 1.0 : max(1.0, floor(VIEWPORT_SIZE.y / 540.0 + 0.5))) / VIEWPORT_SIZE;
	float d = texture(depth_map, SCREEN_UV).r;
	float x = texture(depth_map, SCREEN_UV + vec2(step_uv.x, 0)).r
			+ texture(depth_map, SCREEN_UV - vec2(step_uv.x, 0)).r;
	float y = texture(depth_map, SCREEN_UV + vec2(0, step_uv.y)).r
			+ texture(depth_map, SCREEN_UV - vec2(0, step_uv.y)).r;
	// Reverse-Z. Ink only the nearer face in fine mode so distant gaps stay open.
	vec2 delta = vec2(2.0*d - x, 2.0*d - y);
	if (!fine_ink) { delta = abs(delta); }
	float edge = max(delta.x, delta.y) / max(d, 0.0004);
	ALBEDO = vec3(0.002, 0.002, 0.004);
	// Reduce subpixel flicker on remote railings and roof silhouettes.
	float distance_m = 1.0 / max((INV_PROJECTION_MATRIX * vec4(0.0, 0.0, d, 1.0)).w, 0.00001);
	float far_weight = fade_distance ? smoothstep(12.0, 46.0, distance_m) : 0.0;
	ALPHA = mix(0.94, 0.26, far_weight) * smoothstep(0.012, 0.075 + far_weight * 0.09, edge);
}
