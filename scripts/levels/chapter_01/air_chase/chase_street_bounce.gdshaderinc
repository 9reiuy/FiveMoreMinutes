uniform sampler2D street_bounce_field : hint_default_black, filter_linear, repeat_enable;
uniform vec4 street_bounce_grid = vec4(0.0);

vec3 street_bank_bounce(vec4 sample_at, float x, vec3 normal, float inward) {
	float luminance = dot(sample_at.rgb, vec3(.2126, .7152, .0722));
	// Alpha holds the luminance-weighted wall coordinate, including between sample cells.
	float center = sample_at.a / max(luminance, .0001);
	float reach = 1.0 - smoothstep(.9, 6.8, abs(x - center));
	float incidence = clamp(.29 + .71 * normal.x * inward + .18 * normal.y, 0.0, 1.0);
	return sample_at.rgb * (reach * incidence / (1.0 + 1.22 * luminance));
}

vec3 street_bounce(vec3 point, vec3 normal) {
	if (street_bounce_grid.w <= 0.0) {
		return vec3(0.0);
	}
	float row = point.y - street_bounce_grid.y;
	float rows = street_bounce_grid.z;
	if (row < .5 || row > rows - .5) {
		return vec3(0.0);
	}
	vec2 grid = vec2(-point.z / street_bounce_grid.x, row / (rows * 2.0));
	vec4 west = texture(street_bounce_field, grid);
	vec4 east = texture(street_bounce_field, grid + vec2(0.0, .5));
	vec3 fill = street_bank_bounce(west, point.x, normal, 1.0)
		+ street_bank_bounce(east, point.x, normal, -1.0);
	return fill * street_bounce_grid.w;
}
