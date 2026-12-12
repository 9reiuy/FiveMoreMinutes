shader_type spatial;
// The carrier is alpha-tested pixel art.  A depth pre-pass keeps opaque
// furniture pixels as real occluders while the opt-in screen cutout can open
// only its circular hole; transparent actor pixels remain depth-safe too.
render_mode cull_disabled, blend_mix, depth_draw_opaque, diffuse_lambert, specular_disabled;
#include "res://shaders/dream3d/character_reference_depth.gdshaderinc"
#include "res://shaders/dream3d/humanoid_breath.gdshaderinc"
uniform sampler2D capture_texture : filter_nearest, repeat_disable;
#include "res://shaders/dream3d/enemy_readability_rim.gdshaderinc"
// Characters receive a tiny visibility floor, but this never becomes a
// Light3D and therefore cannot illuminate floors, walls, or other actors.
// The bridge leaves this at zero for furniture, weapons, blood, and effects.
uniform float character_emission_strength = 0.0;
// Opt out in fully dark spaces; the normal rim remains the shared default.
uniform bool enemy_rim_self_emission = true;
uniform float hurt_flash_amount = 0.0;
// Opt-in authored screen light, restricted to the phone pose's original mask.
uniform bool phone_glow_enabled = false;
uniform sampler2D phone_glow_mask : filter_nearest, repeat_disable;
uniform vec2 phone_glow_origin = vec2(0.0);
uniform vec4 phone_glow_inverse = vec4(1.0,0.0,0.0,1.0);
uniform float phone_glow_strength = 0.0;
uniform bool smoke_silhouette = false;
// Multiplier on 3D diffuse lighting (e.g. 0.50 for characters, 1.0 for props)
uniform bool legacy_prop_response = false;
uniform bool hdr_capture = false;
instance uniform bool office_power_cut = false;
uniform float character_light_scale : hint_range(0.0, 2.0) = 1.0;

global uniform vec4 occlusion_cutout_0;
global uniform vec4 occlusion_cutout_1;
global uniform vec4 occlusion_cutout_2;
global uniform vec4 occlusion_cutout_3;
global uniform vec4 occlusion_cutout_4;
global uniform vec4 occlusion_cutout_5;
global uniform vec4 occlusion_cutout_6;
global uniform vec4 occlusion_cutout_7;
global uniform vec2 occlusion_viewport_size;

// Only visual occluders such as high furniture opt in. Actor carriers keep
// their own pixels intact; the wall/door/furniture material receives the hole.
uniform bool occlusion_cutout_enabled = false;
#include "res://shaders/dream3d/character_pixel_rim.gdshaderinc"
#include "res://shaders/dream3d/lit_pixel_carrier_response.gdshaderinc"

// Cutouts use a stylized gradient circular halftone effect.
// The hole is fully transparent at the core and dissolves into a 45-degree
// circular halftone dot pattern that smoothly blends into the solid wall/furniture at the perimeter.
float cutout_factor(vec2 screen_uv, vec4 slot) {
	if (slot.w < 0.5 || slot.z <= 0.0) {
		return 1.0;
	}
	vec2 delta_px = (screen_uv - slot.xy) * occlusion_viewport_size;
	float distance_px = length(delta_px);
	if (distance_px >= slot.z) {
		return 1.0;
	}
	float norm_d = distance_px / slot.z;
	if (norm_d < 0.22) {
		return 0.0;
	}
	float t = (norm_d - 0.22) / 0.78;
	float density = 1.0 - (t * t * (3.0 - 2.0 * t));
	float dot_spacing = clamp(slot.z * 0.12, 5.0, 8.0);
	vec2 rot_px = vec2(
		delta_px.x * 0.7071068 - delta_px.y * 0.7071068,
		delta_px.x * 0.7071068 + delta_px.y * 0.7071068
	);
	vec2 cell = fract(rot_px / dot_spacing) - vec2(0.5);
	float dist_in_cell = length(cell) * dot_spacing;
	float max_hole_r = dot_spacing * 0.75;
	float hole_r = max_hole_r * density;
	float hole_factor = 1.0;
	if (hole_r > 0.05) {
		hole_factor = smoothstep(hole_r - 0.75, hole_r + 0.75, dist_in_cell);
	}
	float rim_mask = smoothstep(slot.z - 3.0, slot.z, distance_px);
	return max(hole_factor, rim_mask);
}

float combined_cutout(vec2 screen_uv) {
	float f = cutout_factor(screen_uv, occlusion_cutout_0);
	f = min(f, cutout_factor(screen_uv, occlusion_cutout_1));
	f = min(f, cutout_factor(screen_uv, occlusion_cutout_2));
	f = min(f, cutout_factor(screen_uv, occlusion_cutout_3));
	f = min(f, cutout_factor(screen_uv, occlusion_cutout_4));
	f = min(f, cutout_factor(screen_uv, occlusion_cutout_5));
	f = min(f, cutout_factor(screen_uv, occlusion_cutout_6));
	f = min(f, cutout_factor(screen_uv, occlusion_cutout_7));
	return f;
}

void fragment() {
	vec2 pose_uv = UV;
	if (breath_pose.x > 0.00001) {
		vec2 size = vec2(textureSize(capture_texture, 0));
		pose_uv = breath_source(UV * size) / size;
	}
	vec4 pixel = texture(capture_texture, pose_uv);
	bool rear = held_weapon_rear_texel(pixel.a);
	if (rear && held_weapon_overlaps_owner(UV)) { discard; }
	if (rear) { pixel.a = held_weapon_rear_alpha(pixel.a); }
	vec3 spatial_position = reference_view_position(VERTEX, INV_VIEW_MATRIX, VIEW_MATRIX);
	vec3 draw_position = spatial_position;
	if (pixel.a > 0.05 && !rear) { draw_position = held_weapon_draw_position(spatial_position, VERTEX, UV, INV_VIEW_MATRIX); }
	DEPTH = reference_fragment_depth(draw_position, FRAGCOORD.z, PROJECTION_MATRIX);
	if (reference_depth_enabled) { LIGHT_VERTEX = spatial_position; }
	ALBEDO = capture_albedo(pixel.rgb);
	ALPHA = pixel.a;
	EMISSION = ALBEDO * (office_power_cut ? 0.0 : max(character_emission_strength, 0.0));
	if (phone_glow_enabled && !office_power_cut) {
		vec2 p = mat2(phone_glow_inverse.xy,phone_glow_inverse.zw) * (UV*vec2(textureSize(capture_texture,0))-phone_glow_origin) / 32.0;
		if (all(greaterThanEqual(p,vec2(0.0))) && all(lessThan(p,vec2(1.0)))) {
			vec4 glow = texture(phone_glow_mask,p);
			EMISSION += ALBEDO * glow.rgb * glow.a * phone_glow_strength;
		}
	}
	if (hurt_flash_amount > 0.5 && pixel.a > 0.05) {
		ALBEDO = vec3(1.0);
		EMISSION = vec3(1.0);
	}
	// Only fill formerly transparent edge texels: interior art, lighting and
	// gameplay silhouettes are unchanged. The existing reference DEPTH and
	// alpha scissor apply equally to the rim, so foreground cover still wins.
	if (enemy_rim_enabled && pixel.a < 0.05 && enemy_rim_alpha(pose_uv) > 0.5) {
		ALBEDO = enemy_rim_color.rgb * (enemy_rim_self_emission ? 0.15 : 1.0);
		EMISSION = enemy_rim_self_emission ? enemy_rim_color.rgb * 0.85 : vec3(0.0);
		ALPHA = 1.0;
	}
	if (occlusion_cutout_enabled) {
		ALPHA *= combined_cutout(SCREEN_UV);
	}
	if (smoke_silhouette) {
		ALBEDO=vec3(0.0);
		EMISSION=vec3(0.0);
	}
	ALPHA_SCISSOR_THRESHOLD = 0.05;
	ROUGHNESS = 1.0;
	actor_pixel_rim_sides = actor_pixel_rim_fragment(pose_uv, ALPHA);
}
void light() {
	// Paper art is readable from either lit face; shadow attenuation remains
	// the real engine shadow map, including walls and rotating door leaves.
	vec3 response = ALBEDO;
	#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	// The engine multiplies diffuse light by albedo during composition.
	if (!legacy_prop_response) { response = vec3(1.0); }
	#endif
	DIFFUSE_LIGHT += response * LIGHT_COLOR * ATTENUATION * max(abs(dot(NORMAL,LIGHT)),0.45) * character_light_scale / PI;
	SPECULAR_LIGHT += actor_pixel_rim_light(actor_pixel_rim_sides, LIGHT, NORMAL, LIGHT_COLOR, ATTENUATION);
}
