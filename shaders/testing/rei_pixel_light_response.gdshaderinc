uniform sampler2D rei_normal_capture : filter_nearest, repeat_disable;
uniform bool rei_pixel_normals_enabled = false;
uniform float rei_band_threshold : hint_range(0.0, 1.0) = 0.38;
uniform float rei_shadow_level : hint_range(0.0, 1.0) = 0.08;
uniform float rei_key_level : hint_range(0.0, 2.0) = 1.05;
uniform float rei_receiver_clearance : hint_range(0.0, 0.75) = 0.42;

varying vec4 rei_normal_00;
varying vec4 rei_normal_10;
varying vec4 rei_normal_01;
varying vec4 rei_normal_11;

vec4 rei_normal_texel(vec2 cell, vec2 size, float weight) {
	if (weight <= 0.0) { return vec4(0.0); }
	vec2 uv = (clamp(cell, vec2(0.0), size - 1.0) + 0.5) / size;
	return texture(rei_normal_capture, uv);
}

float rei_light_band(vec4 encoded, vec3 light_in_card, float original) {
	if (encoded.a < 0.5) { return original; }
	vec3 surface = encoded.rgb * 2.0 - 1.0;
	// The captured skin flag widens the blend between light bands over the
	// nose and cheeks. It does not interpolate the color sheet or silhouette.
	float band_width = surface.z < 0.0 ? 0.25 : 0.045;
	vec3 normal_in_card = normalize(vec3(surface.xy, abs(surface.z)));
	float incidence = dot(normal_in_card, light_in_card);
	float lit = smoothstep(rei_band_threshold - band_width, rei_band_threshold + band_width, incidence);
	return mix(rei_shadow_level, rei_key_level, lit);
}

float rei_light_response(vec3 normal, vec3 light, mat4 view) {
	float original = max(abs(dot(normal, light)), 0.45);
	if (!rei_pixel_normals_enabled) { return original; }

	// The normal map is keyed to the upright reference plane that receives
	// the light, so overhead light reads as overhead at any camera pitch.
	vec3 forward = normalize(reference_plane_normal);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), forward));
	vec3 up = cross(forward, right);
	vec3 world_light = transpose(mat3(view)) * light;
	vec3 light_in_card = vec3(dot(world_light, right), dot(world_light, up), dot(world_light, forward));

	// Match the formal carrier's texel coverage. Evaluate each band before
	// mixing so a light sweeping across a rounded lock keeps its pixel edge.
	vec4 response = vec4(
		rei_light_band(rei_normal_00, light_in_card, original),
		rei_light_band(rei_normal_10, light_in_card, original),
		rei_light_band(rei_normal_01, light_in_card, original),
		rei_light_band(rei_normal_11, light_in_card, original)
	);
	vec4 weights = character_rim_weights;
	return dot(response, weights) / max(dot(weights, vec4(1.0)), 0.0001);
}
