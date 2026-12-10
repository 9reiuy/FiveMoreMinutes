shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

// Detail packs tone, two signed height slopes, and finish wear in RGBA.
uniform sampler2D finish_detail : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D source_color_map : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D source_normal_map : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D source_roughness_map : hint_roughness_r, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 base_tint : source_color = vec4(0.46, 0.50, 0.48, 1.0);
uniform float finish_roughness = 0.75;
uniform float finish_metallic = 0.0;
uniform float finish_specular = 0.26;
uniform float finish_relief = 0.30;
uniform float edge_wear = 0.0;
uniform float source_weight = 0.0;
uniform bool stage_mapping = false;
uniform bool slab_floor = false;
uniform float damp_strength = 0.0;
uniform float lamp_energy = 0.0;

instance uniform vec3 box_half_extent = vec3(0.0);
instance uniform vec2 drain_center = vec2(8192.0);

varying vec3 stage_pos;
varying vec3 stage_normal;
varying vec3 object_pos;
varying vec3 object_normal;

void vertex() {
	stage_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	stage_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	object_pos = VERTEX;
	object_normal = NORMAL;
}

vec2 finish_plane(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.y >= max(a.x, a.z)) {
		return p.xz;
	}
	return a.x > a.z ? p.zy : p.xy;
}

void fragment() {
	vec3 layout_pos = stage_mapping ? stage_pos : object_pos;
	vec3 layout_normal = stage_mapping ? stage_normal : object_normal;
	vec2 metres = finish_plane(layout_pos, layout_normal);
	vec2 texel = (floor(metres * 32.0) + 0.5) / 32.0;
	vec2 dx = dFdx(metres);
	vec2 dy = dFdy(metres);
	vec2 detail_uv = texel * 0.5;
	vec4 detail = textureGrad(finish_detail, detail_uv, dx * 0.5, dy * 0.5);
	float roughness = finish_roughness + (detail.a - 0.5) * 0.17;
	float specular = finish_specular;
	float metal = finish_metallic;
	vec3 finish = base_tint.rgb * (0.68 + detail.r * 0.64);
	vec3 mapped = sbw_cotangent_normal(NORMAL, VERTEX, metres, vec3(detail.gb, 1.0), finish_relief);

	// Aggregate and trowel marks use the project's concrete and plaster scans.
	// All three channels are sampled onto the same metre-scale texel grid.
	if (source_weight > 0.0) {
		vec2 source_uv = texel / 3.75;
		vec2 source_dx = dx / 3.75;
		vec2 source_dy = dy / 3.75;
		vec3 texture_color = textureGrad(source_color_map, source_uv, source_dx, source_dy).rgb;
		float surface_tone = dot(texture_color, vec3(0.27, 0.55, 0.18));
		float contrast = clamp((surface_tone - 0.30) * 1.36, -0.38, 0.31);
		finish *= 1.0 + contrast * source_weight;
		vec3 scanned_normal = textureGrad(source_normal_map, source_uv, source_dx, source_dy).rgb;
		mapped = sbw_cotangent_normal(mapped, VERTEX, metres, scanned_normal, finish_relief * source_weight);
		float surface_roughness = textureGrad(source_roughness_map, source_uv, source_dx, source_dy).r;
		roughness += (surface_roughness - 0.5) * source_weight * 0.27;
	}
	if (stage_mapping && !slab_floor && abs(stage_normal.y) < 0.28) {
		float drip = sbw_fbm(texel * vec2(2.30, 0.72) + vec2(4.1, 1.5));
		float stain = smoothstep(0.49, 0.73, drip);
		float low_wear = (1.0 - smoothstep(0.12, 1.40, stage_pos.y)) * (0.36 + detail.a * 0.64);
		finish *= 1.0 - 0.19 * stain - 0.13 * low_wear;
		roughness += 0.09 * stain;
	}

	if (edge_wear > 0.0 && dot(box_half_extent, box_half_extent) > 0.0) {
		vec3 distance_to_face = max(box_half_extent - abs(object_pos), vec3(0.0));
		float least = min(min(distance_to_face.x, distance_to_face.y), distance_to_face.z);
		float most = max(max(distance_to_face.x, distance_to_face.y), distance_to_face.z);
		float distance_to_edge = distance_to_face.x + distance_to_face.y + distance_to_face.z - least - most;
		float edge = 1.0 - smoothstep(0.007, 0.036, distance_to_edge);
		float chips = edge * smoothstep(0.55, 0.88, detail.a + (detail.r - 0.5) * 0.5) * edge_wear;
		finish = mix(finish, finish * 1.32 + vec3(0.027, 0.024, 0.018), chips);
		roughness -= chips * 0.17;
		metal += chips * 0.16;
	}

	if (slab_floor && abs(stage_normal.y) > 0.62) {
		vec2 aligned = stage_pos.xz + vec2(0.48, 0.67);
		vec2 slab_size = vec2(3.90, 2.96);
		aligned.x += mod(floor(aligned.y / slab_size.y), 2.0) * 1.07;
		vec2 within = fract(aligned / slab_size) * slab_size;
		vec2 rim = min(within, slab_size - within);
		float joint_distance = min(rim.x, rim.y);
		float joint_aa = clamp(max(fwidth(aligned.x), fwidth(aligned.y)), 0.006, 0.045);
		float joint = 1.0 - smoothstep(0.007, 0.009 + joint_aa, joint_distance);
		float edge_dirt = (1.0 - smoothstep(0.022, 0.16, joint_distance)) * detail.a;
		float cast_tone = sbw_hash(floor(aligned / slab_size));
		float trowel = sbw_fbm(texel * vec2(2.60, 7.80) + vec2(texel.y * 1.21, 0.0));
		float mottling = sbw_fbm(texel * 1.48 + vec2(2.4, 6.9));
		float abrasion = smoothstep(0.47, 0.77, trowel * 0.62 + mottling * 0.38);
		finish *= (1.0 - joint * 0.16 - edge_dirt * 0.11) * mix(0.955, 1.034, cast_tone);
		finish *= mix(0.84, 1.19, abrasion);
		vec3 shoulder = sbw_grid_bevel(aligned, slab_size, 0.007, 0.028, 0.15);
		mapped = sbw_apply_world_slope(mapped, vec3(shoulder.x, 0.0, shoulder.y), mat3(VIEW_MATRIX));
		float stains = sbw_fbm(texel * vec2(0.91, 1.10) + vec2(7.2, 13.5));
		float damp = smoothstep(0.40, 0.70, stains * 0.82 + detail.a * 0.18) * damp_strength;
		if (drain_center.x < 8000.0) {
			vec2 drain_offset = (stage_pos.xz - drain_center) * vec2(1.25, 0.9);
			float drain_runoff = 1.0 - smoothstep(0.22, 1.10 + stains * 0.36, length(drain_offset));
			damp = max(damp, drain_runoff * (0.56 + stains * 0.41));
		}
		finish *= mix(1.0, 0.68, damp);
		roughness += abrasion * 0.07;
		roughness = mix(roughness + joint * 0.10, 0.48, damp * 0.84);
		specular += damp * 0.10;
		CLEARCOAT = damp * 0.06;
		CLEARCOAT_ROUGHNESS = 0.54;
	}

	ALBEDO = finish;
	NORMAL = mapped;
	ROUGHNESS = sbw_aa_roughness(NORMAL, clamp(roughness, 0.24, 0.96));
	METALLIC = metal;
	SPECULAR = specular;
	EMISSION = base_tint.rgb * lamp_energy * (0.90 + detail.r * 0.20);
}
