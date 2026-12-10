shader_type spatial;
render_mode blend_add, depth_draw_never, skip_vertex_transform, cull_disabled, specular_disabled;

// The quad carries one exposure of a falling drop. Its entire path lives in this volume.
uniform vec3 box_size = vec3(18.0, 10.0, 14.0);
uniform float streak_length = 0.36;
uniform float streak_width = 0.021;
instance uniform float visibility_gain : hint_range(0.0, 4.0) = 1.0;

varying float coverage;
varying vec3 across_view;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	vec3 velocity = vec3(mix(-2.1, -1.35, seed.x), -mix(8.5, 13.0, seed.w), mix(0.5, 0.95, seed.z));
	float phase = TIME * 0.82 + dot(seed.xz, vec2(3.1, 2.3));
	vec3 gust = vec3(sin(phase) * 0.55, 0.0, cos(phase) * 0.24);
	vec3 drift = velocity + vec3(cos(phase) * 0.45, 0.0, -sin(phase) * 0.20);
	vec3 cell = fract(seed.xyz + (velocity * TIME + gust) / box_size);
	vec3 centre = (MODELVIEW_MATRIX * vec4((cell - 0.5) * box_size, 1.0)).xyz;
	vec3 axis = normalize(mat3(MODELVIEW_MATRIX) * drift);
	vec3 across = cross(axis, normalize(-centre));
	across_view = across / max(length(across), 0.001);
	NORMAL = normalize(cross(across_view, axis));
	float length_m = streak_length * mix(0.65, 1.26, seed.w);
	float width_m = streak_width * mix(0.74, 1.28, seed.w);
	// Give subpixel drops a sample footprint, conserving their screen coverage.
	float pixel_m = 2.0 * max(-centre.z, 0.01) / (VIEWPORT_SIZE.y * PROJECTION_MATRIX[1][1]);
	float raster_width = max(width_m, pixel_m * 1.55);
	VERTEX = centre + across_view * (VERTEX.x * raster_width) + axis * (VERTEX.y * length_m);
	vec3 edge = min(cell, 1.0 - cell);
	vec3 fade = smoothstep(vec3(0.0), vec3(0.12, 0.075, 0.12), edge);
	coverage = fade.x * fade.y * fade.z * min(1.0, width_m / raster_width)
			* smoothstep(1.1, 3.2, -centre.z) * mix(0.72, 1.0, seed.z);
}

void fragment() {
	float across = UV.x * 2.0 - 1.0;
	float core = max(0.0, 1.0 - across * across);
	float tip = smoothstep(0.0, 0.21, UV.y) * (1.0 - smoothstep(0.62, 1.0, UV.y));
	ALPHA = min(0.82, visibility_gain * coverage * core * tip * 0.62);
	// Round section across the filament. Light colour and shadows come from the scene.
	NORMAL = normalize(NORMAL * sqrt(max(core, 0.04)) + across_view * across);
	ALBEDO = vec3(0.57, 0.64, 0.69);
	ROUGHNESS = 1.0;
}

void light() {
	float backlit = max(dot(-LIGHT, VIEW), 0.0);
	float scatter = 0.24 + 0.88 * backlit * backlit + 0.26 * max(dot(NORMAL, LIGHT), 0.0);
	float response = LIGHT_IS_DIRECTIONAL ? 0.64 : 1.0;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (scatter * response);
}
