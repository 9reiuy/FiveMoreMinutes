shader_type canvas_item;
render_mode unshaded, blend_disabled;

void fragment() {
	vec4 encoded = texture(TEXTURE, UV);
	if (encoded.a < 0.05) { discard; }

	// Direction of increasing UV in the captured card. This follows both
	// mirrored sprites and the individual triangles of the moving hair strip.
	vec2 d_u = vec2(dFdx(UV.x), dFdy(UV.x));
	vec2 d_v = vec2(dFdx(UV.y), dFdy(UV.y));
	float handedness = sign(d_u.x * d_v.y - d_u.y * d_v.x);
	vec2 right = vec2(d_v.y, -d_v.x) * handedness / max(length(d_v), 0.00001);
	vec2 down = vec2(-d_u.y, d_u.x) * handedness / max(length(d_u), 0.00001);
	vec2 slope = encoded.rg * 2.0 - 1.0;
	vec2 captured_slope = right * slope.x - down * slope.y;
	COLOR = vec4(vec2(captured_slope.x, -captured_slope.y) * 0.5 + 0.5, encoded.b, 1.0);
}
