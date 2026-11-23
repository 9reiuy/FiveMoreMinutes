shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_test_disabled, depth_draw_never, cull_disabled;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform mat4 world_to_train;
uniform vec3 train_axis = vec3(1.0, 0.0, 0.0);
// min X, max X, min Z, max Z in the train root's space.
uniform vec4 player_train_bounds;
uniform vec4 rival_train_bounds;
uniform bool rival_visible = false;
uniform float travel_during_exposure = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 view_position(vec2 uv, float depth, mat4 inverse_projection) {
	vec4 point = inverse_projection * vec4(uv * 2.0 - 1.0, depth, 1.0);
	return point.xyz / point.w;
}

bool inside_train(vec3 point, vec4 bounds) {
	return point.y > -0.32 && point.x >= bounds.x && point.x <= bounds.y
		&& point.z >= bounds.z && point.z <= bounds.w;
}

bool is_exterior(vec3 point) {
	return !inside_train(point, player_train_bounds)
		&& !(rival_visible && inside_train(point, rival_train_bounds));
}

void fragment() {
	float depth = texture(scene_depth, SCREEN_UV).r;
	if (depth <= 0.000001) {
		discard;
	}
	mat4 view_to_train = world_to_train * INV_VIEW_MATRIX;
	vec3 point = view_position(SCREEN_UV, depth, INV_PROJECTION_MATRIX);
	if (!is_exterior((view_to_train * vec4(point, 1.0)).xyz)) {
		discard;
	}
	vec3 movement = (VIEW_MATRIX * vec4(train_axis * travel_during_exposure, 0.0)).xyz;
	vec4 displaced = PROJECTION_MATRIX * vec4(point + movement, 1.0);
	if (displaced.w <= 0.001) {
		discard;
	}
	vec2 span = displaced.xy / displaced.w * 0.5 + 0.5 - SCREEN_UV;
	float pixels = length(span * VIEWPORT_SIZE);
	span *= min(1.0, 27.0 / max(pixels, 0.001));
	vec3 sum = texture(scene_color, SCREEN_UV).rgb * 2.0;
	float weight = 2.0;
	for (int tap = -3; tap <= 3; tap++) {
		if (tap == 0) {
			continue;
		}
		vec2 uv = clamp(SCREEN_UV + span * (float(tap) / 6.0), vec2(0.0), vec2(1.0));
		float tap_depth = texture(scene_depth, uv).r;
		if (tap_depth <= 0.000001) {
			continue;
		}
		vec3 sample_point = view_position(uv, tap_depth, INV_PROJECTION_MATRIX);
		// Do not smear pixels from a nearer train or across a depth edge.
		if (abs(sample_point.z - point.z) > max(0.45, -point.z * 0.08)
				|| !is_exterior((view_to_train * vec4(sample_point, 1.0)).xyz)) {
			continue;
		}
		float tap_weight = 1.5 - abs(float(tap)) * 0.25;
		sum += texture(scene_color, uv).rgb * tap_weight;
		weight += tap_weight;
	}
	ALBEDO = sum / weight;
	ALPHA = 1.0;
}
