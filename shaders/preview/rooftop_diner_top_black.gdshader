shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled;

uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 room_bounds;
uniform vec4 doorway_bounds;
uniform float amount : hint_range(0.0, 1.0);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

bool within_bounds(vec2 point, vec4 bounds) {
	return all(greaterThanEqual(point, bounds.xy)) && all(lessThanEqual(point, bounds.zw));
}

void fragment() {
	float depth = texture(scene_depth, SCREEN_UV).r;
	vec4 point = INV_VIEW_MATRIX * INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec2 world_xz = point.xz / point.w;
	if (depth > 0.00001 && (within_bounds(world_xz, room_bounds) || within_bounds(world_xz, doorway_bounds))) {
		discard;
	}
	ALBEDO = vec3(0.0);
	ALPHA = amount;
}
