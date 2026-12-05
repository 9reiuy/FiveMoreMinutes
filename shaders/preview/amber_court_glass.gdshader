shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;

uniform float reflection_strength : hint_range(0.0, 1.0) = 1.0;
varying vec3 glass_world;

void vertex() {
	glass_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float soft_rectangle(vec2 offset, vec2 half_size, float fade) {
	vec2 distance_to_edge = half_size - abs(offset);
	float edge = min(distance_to_edge.x, distance_to_edge.y);
	return smoothstep(0.0, fade, edge);
}

vec4 window_image(vec2 hit, vec2 center, vec2 size, vec2 divisions, vec3 glass_color) {
	vec2 offset = hit - center;
	vec2 cell_size = size / divisions;
	vec2 cell = fract((offset + size * 0.5) / cell_size);
	vec2 distance_to_bar = min(cell, 1.0 - cell) * cell_size;
	vec2 aa = clamp(fwidth(hit) * 0.5, vec2(0.014), vec2(0.20));
	vec2 open_cell = smoothstep(vec2(0.037) - aa, vec2(0.051) + aa, distance_to_bar);
	float pane = open_cell.x * open_cell.y;
	float coverage = soft_rectangle(offset, size * 0.5, 0.18);
	vec3 frame_color = glass_color * 0.19;
	vec3 reflected_color = mix(frame_color, glass_color, pane) * (0.94 + 0.06 * offset.y / size.y);
	return vec4(reflected_color * coverage, coverage);
}

vec4 lantern_image(vec2 hit, vec2 center, vec2 size) {
	vec2 offset = hit - center;
	float lens = soft_rectangle(offset, size * 0.5, 0.048);
	float radius = length(offset / (size * vec2(0.84, 0.92)));
	float falloff = 1.0 - smoothstep(0.12, 1.0, radius);
	float shade = 1.0 - 0.32 * (1.0 - smoothstep(0.018, 0.046, abs(offset.y)));
	float coverage = max(lens * shade, falloff * 0.29);
	return vec4(vec3(1.13, 0.71, 0.40) * coverage, coverage);
}

void fragment() {
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - glass_world);
	vec3 ray = reflect(-view_dir, vec3(0.0, 1.0, 0.0));
	float grazing = pow(1.0 - clamp(view_dir.y, 0.0, 1.0), 2.6);

	// Local reflection cards for the two sides of the room. Keep the silhouettes
	// near the glass rim where the overhead camera can see the reflected path.
	float west_t = (-5.43 - glass_world.x) / min(ray.x, -0.02);
	vec3 west = glass_world + ray * west_t;
	vec4 west_image = window_image(west.zy, vec2(-1.85, 2.83), vec2(3.93, 2.83),
			vec2(5.0, 4.0), vec3(0.33, 0.63, 0.70));
	west_image += window_image(west.zy, vec2(2.04, 2.95), vec2(3.33, 2.62),
			vec2(4.0, 4.0), vec3(0.25, 0.49, 0.54));
	west_image *= smoothstep(0.018, 0.075, -ray.x) * (0.142 + 0.12 * grazing);

	float rear_t = (-5.52 - glass_world.z) / min(ray.z, -0.02);
	vec3 rear = glass_world + ray * rear_t;
	float rear_visibility = smoothstep(0.018, 0.075, -ray.z);
	vec4 rear_image = window_image(rear.xy, vec2(-2.46, 3.13), vec2(3.26, 2.04),
			vec2(4.0, 3.0), vec3(0.65, 0.48, 0.29));
	rear_image *= rear_visibility * (0.117 + 0.09 * grazing);
	vec4 warm_lights = lantern_image(rear.xy, vec2(0.54, 4.16), vec2(0.37, 0.53));
	warm_lights += lantern_image(rear.xy, vec2(2.76, 3.28), vec2(0.26, 0.43));
	warm_lights *= rear_visibility * (0.23 + 0.13 * grazing);

	float clear_glass = 0.014 + 0.023 * grazing;
	vec4 reflected = (west_image + rear_image + warm_lights) * reflection_strength;
	float energy = clear_glass + reflected.a;
	ALBEDO = (vec3(0.19, 0.25, 0.25) * clear_glass + reflected.rgb) / energy;
	ALPHA = min(0.255, energy);
}
