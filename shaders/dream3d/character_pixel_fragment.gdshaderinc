vec2 texture_size = vec2(textureSize(capture_texture, 0));
vec2 lo;
vec2 hi;
vec4 weights;
float outline;
float rear_coverage;
vec2 pose_uv = breath_source(UV * texture_size) / texture_size;
float wet;
vec4 body = character_coverage(pose_uv, texture_size, lo, hi, weights, outline, rear_coverage, wet);
float coverage = clamp(body.a + outline, 0.0, 1.0);
#ifdef CHARACTER_PIXEL_EDGE_PASS
if (coverage <= 0.001 || coverage >= 0.999) { discard; }
#else
if (coverage < 0.999) { discard; }
#endif

// The fully covered body owns depth. The partial edge tests the same depth
// plane, and blends only in uncovered parts of the current screen pixel.
vec3 spatial_position = reference_view_position(VERTEX, INV_VIEW_MATRIX, VIEW_MATRIX);
vec3 draw_position = spatial_position;
if (body.a - rear_coverage > 0.05) { draw_position = held_weapon_draw_position(spatial_position, VERTEX, UV, INV_VIEW_MATRIX); }
DEPTH = reference_fragment_depth(draw_position, FRAGCOORD.z, PROJECTION_MATRIX);
ALBEDO = capture_albedo(body.rgb / max(body.a, 0.0001));
ALPHA = coverage;
EMISSION = ALBEDO * (office_power_cut ? 0.0 : max(character_emission_strength, 0.0));
if (wet > 0.0) {
	float fraction = clamp(wet / max(body.a, 0.0001), 0.0, 1.0) * stain_pigment.a;
	ALBEDO = mix(ALBEDO, stain_pigment.rgb, fraction);
	EMISSION = mix(EMISSION, stain_pigment.rgb * (office_power_cut ? 0.0 : 0.42), fraction);
}

if (phone_glow_enabled && !office_power_cut) {
	vec2 p = mat2(phone_glow_inverse.xy, phone_glow_inverse.zw) * (pose_uv * texture_size - phone_glow_origin) / 32.0;
	if (all(greaterThanEqual(p, vec2(0.0))) && all(lessThan(p, vec2(1.0)))) {
		vec4 glow = texture(phone_glow_mask, p);
		EMISSION += ALBEDO * glow.rgb * glow.a * phone_glow_strength;
	}
}
if (hurt_flash_amount > 0.5 && body.a > 0.05) {
	ALBEDO = vec3(1.0);
	EMISSION = vec3(1.0);
}
float outline_fraction = outline / coverage;
ALBEDO = mix(ALBEDO, enemy_rim_color.rgb * (enemy_rim_self_emission ? 0.15 : 1.0), outline_fraction);
EMISSION = mix(EMISSION, enemy_rim_self_emission ? enemy_rim_color.rgb * 0.85 : vec3(0.0), outline_fraction);
if (smoke_silhouette) {
	ALBEDO = vec3(0.0);
	EMISSION = vec3(0.0);
}
ROUGHNESS = 1.0;

// Do not sample the four rim neighborhoods for pixels rejected by either pass.
character_rim_weights = weights / coverage;
character_rim_00 = character_texel_rim(lo, texture_size, weights.x);
character_rim_10 = character_texel_rim(vec2(hi.x, lo.y), texture_size, weights.y);
character_rim_01 = character_texel_rim(vec2(lo.x, hi.y), texture_size, weights.z);
character_rim_11 = character_texel_rim(hi, texture_size, weights.w);
