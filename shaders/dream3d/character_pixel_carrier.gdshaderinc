#include "res://shaders/dream3d/humanoid_breath.gdshaderinc"
uniform sampler2D capture_texture : filter_nearest, repeat_disable;
// Bound only on a splashed actor. Transform captured texel centres back to
// the animated part's local artwork, before weighting its subpixel coverage.
uniform bool stain_active = false;
uniform sampler2D stain_mask : filter_nearest, repeat_disable;
uniform vec4 stain_axes;
uniform vec2 stain_offset;
uniform vec4 stain_pigment : source_color;
#include "res://shaders/dream3d/enemy_readability_rim.gdshaderinc"

uniform float character_emission_strength = 0.0;
uniform bool enemy_rim_self_emission = true;
uniform float hurt_flash_amount = 0.0;
uniform bool phone_glow_enabled = false;
uniform sampler2D phone_glow_mask : filter_nearest, repeat_disable;
uniform vec2 phone_glow_origin = vec2(0.0);
uniform vec4 phone_glow_inverse = vec4(1.0, 0.0, 0.0, 1.0);
uniform float phone_glow_strength = 0.0;
uniform bool smoke_silhouette = false;
uniform bool legacy_prop_response = false;
uniform bool hdr_capture = false;
instance uniform bool office_power_cut = false;
uniform float character_light_scale : hint_range(0.0, 2.0) = 1.0;

#include "res://shaders/dream3d/character_pixel_rim.gdshaderinc"
#include "res://shaders/dream3d/lit_pixel_carrier_response.gdshaderinc"

varying vec4 character_rim_weights;
varying vec4 character_rim_00;
varying vec4 character_rim_10;
varying vec4 character_rim_01;
varying vec4 character_rim_11;

vec4 character_texel(vec2 cell, vec2 size, float weight, inout float outline, inout float rear_coverage, inout float wet) {
	if (weight <= 0.0) { return vec4(0.0); }
	vec2 uv = (clamp(cell, vec2(0.0), size - 1.0) + 0.5) / size;
	vec4 texel = texture(capture_texture, uv);
	bool rear = held_weapon_rear_texel(texel.a);
	if (rear) { texel.a = held_weapon_rear_alpha(texel.a); }
	if (texel.a >= 0.05) {
		if (rear) {
			// Resolve owner coverage before blending edge texels. Otherwise a fragment
			// shared by two guns could paint the rear gun's colour over the jacket.
			if (held_weapon_overlaps_owner(uv)) { return vec4(0.0); }
			rear_coverage += weight;
		}
		if (stain_active) {
			vec2 local = mat2(stain_axes.xy, stain_axes.zw) * (cell + 0.5) + stain_offset;
			if (all(greaterThanEqual(local, vec2(0.0))) && all(lessThan(local, vec2(1.0)))) {
				wet += weight * textureLod(stain_mask, local, 0.0).r;
			}
		}
		return vec4(texel.rgb, 1.0) * weight;
	}
	if (enemy_rim_enabled) { outline += enemy_rim_alpha(uv) * weight; }
	return vec4(0.0);
}

// A screen pixel spans at most four source texels at native character scale.
// Keep nearest sampling in a texel's interior and integrate only the boundary.
vec4 character_coverage(vec2 uv, vec2 size, out vec2 lo, out vec2 hi, out vec4 weights, out float outline, out float rear_coverage, out float wet) {
	vec2 centre = uv * size;
	vec2 reach = clamp(fwidth(centre), vec2(0.001), vec2(1.0));
	vec2 end = centre + reach * 0.5;
	lo = floor(centre - reach * 0.5);
	hi = floor(end);
	vec2 fraction = (hi - lo) * clamp((end - hi) / reach, vec2(0.0), vec2(1.0));
	weights = vec4((1.0 - fraction.x) * (1.0 - fraction.y), fraction.x * (1.0 - fraction.y),
		(1.0 - fraction.x) * fraction.y, fraction.x * fraction.y);
	outline = 0.0;
	rear_coverage = 0.0;
	wet = 0.0;
	vec4 sample00 = character_texel(lo, size, weights.x, outline, rear_coverage, wet);
	vec4 sample10 = character_texel(vec2(hi.x, lo.y), size, weights.y, outline, rear_coverage, wet);
	vec4 sample01 = character_texel(vec2(lo.x, hi.y), size, weights.z, outline, rear_coverage, wet);
	vec4 sample11 = character_texel(hi, size, weights.w, outline, rear_coverage, wet);
	return sample00 + sample10 + sample01 + sample11;
}

vec4 character_texel_rim(vec2 cell, vec2 size, float weight) {
	if (weight <= 0.0) { return vec4(0.0); }
	return actor_pixel_rim_fragment((clamp(cell, vec2(0.0), size - 1.0) + 0.5) / size, 1.0);
}

// Resolve the existing response at each texel before mixing. Its nonlinear
// light curve must not be applied to averaged edge directions.
vec3 character_covered_rim_light(vec3 light, vec3 normal, vec3 color, float attenuation) {
	vec3 result = vec3(0.0);
	if (dot(character_rim_00, vec4(1.0)) > 0.0) {
		result += character_rim_weights.x * actor_pixel_rim_light(character_rim_00, light, normal, color, attenuation);
	}
	if (dot(character_rim_10, vec4(1.0)) > 0.0) {
		result += character_rim_weights.y * actor_pixel_rim_light(character_rim_10, light, normal, color, attenuation);
	}
	if (dot(character_rim_01, vec4(1.0)) > 0.0) {
		result += character_rim_weights.z * actor_pixel_rim_light(character_rim_01, light, normal, color, attenuation);
	}
	if (dot(character_rim_11, vec4(1.0)) > 0.0) {
		result += character_rim_weights.w * actor_pixel_rim_light(character_rim_11, light, normal, color, attenuation);
	}
	// Match the approved warehouse brightness after filling coverage gaps.
	return result * 0.67;
}

void light() {
	vec3 response = ALBEDO;
	#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	if (!legacy_prop_response) { response = vec3(1.0); }
	#endif
	DIFFUSE_LIGHT += response * LIGHT_COLOR * ATTENUATION * max(abs(dot(NORMAL, LIGHT)), 0.45) * character_light_scale / PI;
	SPECULAR_LIGHT += character_covered_rim_light(LIGHT, NORMAL, LIGHT_COLOR, ATTENUATION);
}
