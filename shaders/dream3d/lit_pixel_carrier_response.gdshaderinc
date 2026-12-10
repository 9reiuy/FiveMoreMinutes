uniform float held_weapon_owner_order = 0.0;
uniform bool held_weapon_has_rear_texels = false;
uniform vec3 held_weapon_owner_origin = vec3(0.0);
uniform vec3 held_weapon_owner_normal = vec3(0.0, 0.0, 1.0);
uniform vec4 held_weapon_owner_uv_axes = vec4(1.0, 0.0, 0.0, 1.0);
uniform vec2 held_weapon_owner_uv_center = vec2(0.5);

bool held_weapon_rear_texel(float alpha) {
	return held_weapon_has_rear_texels && alpha >= 0.25 && alpha < 0.65;
}

float held_weapon_rear_alpha(float alpha) {
	return clamp((alpha - 0.25) / 0.375, 0.0, 1.0);
}

bool held_weapon_overlaps_owner(vec2 uv) {
	vec2 body_uv = held_weapon_owner_uv_center
		+ mat2(held_weapon_owner_uv_axes.xy, held_weapon_owner_uv_axes.zw) * (uv - vec2(0.5));
	if (any(lessThan(body_uv, vec2(0.0))) || any(greaterThanEqual(body_uv, vec2(1.0)))) { return false; }
	return texture(actor_pixel_rim_other_capture, body_uv).a >= 0.05;
}

vec3 held_weapon_draw_position(vec3 position, vec3 colour_view, vec2 uv, mat4 inverse_view) {
	if (held_weapon_owner_order == 0.0 || !held_weapon_overlaps_owner(uv)) { return position; }

	// Resolve only the overlapping pixels of these two sprites. The barrel
	// keeps its real horizontal plane everywhere else, including near cover.
	vec3 ray = mat3(inverse_view) * colour_view;
	float divisor = dot(held_weapon_owner_normal, ray);
	if (abs(divisor) < 0.00001) { return position; }
	float ratio = dot(held_weapon_owner_normal, held_weapon_owner_origin - inverse_view[3].xyz) / divisor;
	if (ratio <= 0.0) { return position; }
	vec3 ordered = colour_view * ratio - normalize(colour_view) * (0.004 * held_weapon_owner_order);
	return held_weapon_owner_order * (ordered.z - position.z) > 0.0 ? ordered : position;
}

// A standard 2D capture holds display-referred RGB. Forward+ needs linear
// albedo; HDR 2D captures already contain linear colour.
float _srgb_encode(float linear_value) {
	return linear_value <= 0.0031308 ? linear_value * 12.92 : 1.055 * pow(linear_value, 1.0 / 2.4) - 0.055;
}

vec3 capture_albedo(vec3 rgb) {
	#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	if (!legacy_prop_response) {
		if (hdr_capture) { return rgb; }
		return mix(rgb / 12.92, pow((rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), rgb));
	}
	#endif
	return vec3(_srgb_encode(rgb.r), _srgb_encode(rgb.g), _srgb_encode(rgb.b));
}
