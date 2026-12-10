uniform bool taxi_cabin_clip_enabled = false;
uniform mat4 taxi_cabin_from_world;

bool taxi_cabin_hides(vec3 view_position, mat4 world_from_view) {
	if (!taxi_cabin_clip_enabled) {
		return false;
	}
	vec3 p = (taxi_cabin_from_world * world_from_view * vec4(view_position, 1.0)).xyz;
	// The rescue cab narrows above the door belt and again at the roof pillars.
	float side_distance = abs(p.x);
	float half_width = min(0.73, min(0.79 - 0.42 * p.y, 0.945 - 0.75 * p.y));
	float roof_height = min(0.66 - 0.055 * side_distance, 0.745 - 0.40 * side_distance);
	return side_distance > half_width || p.y > roof_height;
}
