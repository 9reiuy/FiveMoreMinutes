shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/occlusion_cutout.gdshaderinc"
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float roughness = 1.0;
uniform float metallic = 0.0;
uniform float metallic_specular = 0.5;
uniform vec4 emission : source_color = vec4(0.0);
uniform float emission_energy_multiplier = 0.0;

uniform bool textured = false;
uniform bool has_roughness_texture = false;
uniform bool has_metallic_texture = false;
uniform bool has_emission_texture = false;
uniform int emission_operator = 0;
uniform bool uv1_triplanar = false;
uniform bool uv1_world_triplanar = false;
uniform sampler2D albedo_texture : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_texture : hint_roughness_r, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D metallic_texture : hint_default_white, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D emission_texture : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 metallic_channel = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec4 roughness_channel = vec4(1.0, 0.0, 0.0, 0.0);
uniform bool normal_enabled = false;
uniform float normal_scale = 1.0;
uniform vec3 uv1_scale = vec3(1.0);
uniform vec3 uv1_offset = vec3(0.0);

uniform bool ao_enabled = false;
uniform sampler2D ao_texture : hint_default_white, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 ao_channel = vec4(1.0, 0.0, 0.0, 0.0);
uniform float ao_light_affect = 0.0;
uniform bool clearcoat_enabled = false;
uniform sampler2D clearcoat_texture : hint_default_white, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float clearcoat = 0.0;
uniform float clearcoat_roughness = 0.0;

uniform bool edge_bevel_enabled = true;
uniform float edge_bevel_width = 0.022;
uniform float edge_bevel_strength = 0.28;
uniform float edge_wear_strength = 0.26;
instance uniform vec3 cutout_bounds_center : instance_index(8) = vec3(0.0);
instance uniform vec3 cutout_bounds_half : instance_index(9) = vec3(0.0);

varying flat float cutout_camera_pass;
varying vec3 local_pos;
varying vec3 local_normal;
varying vec3 world_pos;
varying vec3 world_normal;
varying vec3 obj_axis_x;
varying vec3 obj_axis_y;
varying vec3 obj_axis_z;

vec4 sample_triplanar(sampler2D tex, vec3 pos, vec3 wn) {
	vec3 w = pow(max(abs(wn), vec3(0.0001)), vec3(8.0));
	w /= (w.x + w.y + w.z);
	vec2 ux = pos.zy * uv1_scale.zy + uv1_offset.zy;
	vec2 uy = pos.xz * uv1_scale.xz + uv1_offset.xz;
	vec2 uz = pos.xy * uv1_scale.xy + uv1_offset.xy;
	return texture(tex, ux) * w.x + texture(tex, uy) * w.y + texture(tex, uz) * w.z;
}

void vertex() {
	UV = UV * uv1_scale.xy + uv1_offset.xy;
	local_pos = VERTEX;
	local_normal = normalize(NORMAL);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	obj_axis_x = normalize(MODEL_NORMAL_MATRIX[0]);
	obj_axis_y = normalize(MODEL_NORMAL_MATRIX[1]);
	obj_axis_z = normalize(MODEL_NORMAL_MATRIX[2]);
	cutout_camera_pass = float(all(equal(INV_VIEW_MATRIX[3], MAIN_CAM_INV_VIEW_MATRIX[3])));
}

void fragment() {
	if (main_camera_cutout(SCREEN_UV, cutout_camera_pass)) {
		discard;
	}
	vec3 tri_pos = uv1_world_triplanar ? world_pos : local_pos;
	vec3 tri_n = uv1_world_triplanar ? world_normal : local_normal;

	ALBEDO = albedo_color.rgb;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = metallic_specular;
	vec3 emit_col = emission.rgb;
	if (has_emission_texture) {
		vec3 emit_tex = uv1_triplanar ? sample_triplanar(emission_texture, tri_pos, tri_n).rgb : texture(emission_texture, UV).rgb;
		emit_col = emission_operator == 1 ? (emit_col * emit_tex) : (emit_col + emit_tex);
	}
	EMISSION = emit_col * emission_energy_multiplier;

	if (textured) {
		vec3 tex_col = uv1_triplanar ? sample_triplanar(albedo_texture, tri_pos, tri_n).rgb : texture(albedo_texture, UV).rgb;
		ALBEDO *= tex_col;
	}
	if (has_roughness_texture) {
		vec4 r_sample = uv1_triplanar ? sample_triplanar(roughness_texture, tri_pos, tri_n) : texture(roughness_texture, UV);
		ROUGHNESS *= dot(r_sample, roughness_channel);
	}
	if (has_metallic_texture) {
		vec4 m_sample = uv1_triplanar ? sample_triplanar(metallic_texture, tri_pos, tri_n) : texture(metallic_texture, UV);
		METALLIC *= dot(m_sample, metallic_channel);
	}
	if (normal_enabled) {
		if (uv1_triplanar) {
			NORMAL = sbw_triplanar_normal(NORMAL, tri_n, tri_pos, normal_texture, uv1_scale.xy, uv1_offset.xy, normal_scale, mat3(VIEW_MATRIX));
		} else {
			NORMAL_MAP = texture(normal_texture, UV).rgb;
			NORMAL_MAP_DEPTH = normal_scale;
		}
	}

	// Analytical box/panel bevel + subtle edge wear & surface roughness breakup on non-emissive blockers.
	bool has_bounds = dot(cutout_bounds_half, cutout_bounds_half) > 0.0004;
	float emit_luma = dot(EMISSION, vec3(0.299, 0.587, 0.114));
	if (edge_bevel_enabled && has_bounds && emit_luma < 0.08) {
		mat3 basis_mat = mat3(obj_axis_x, obj_axis_y, obj_axis_z);
		vec4 bevel = sbw_box_bevel(local_pos, local_normal, cutout_bounds_center, cutout_bounds_half, basis_mat, edge_bevel_width, edge_bevel_strength);
		if (bevel.w > 0.001) {
			NORMAL = sbw_apply_world_slope(NORMAL, bevel.xyz, mat3(VIEW_MATRIX));
		}
		vec3 an = abs(world_normal);
		vec2 wuv = an.y > 0.65 ? world_pos.xz : (an.x > an.z ? world_pos.zy : world_pos.xy);
		float n_macro = sbw_fbm(wuv * 1.85 + vec2(3.1, 7.4));
		float n_chip = sbw_noise(wuv * 9.2 + vec2(11.3, 4.7));
		float edge_chip = bevel.w * smoothstep(0.36, 0.78, n_chip) * edge_wear_strength;
		float low_grime = (1.0 - smoothstep(0.02, 0.28, max(0.0, world_pos.y))) * smoothstep(0.35, 0.78, n_macro) * edge_wear_strength * 0.65;
		// Subtle mottled breakup so flat solid-color blockers stop reading like smooth plastic.
		if (!textured) {
			ALBEDO *= mix(0.91, 1.07, n_macro);
		}
		ALBEDO *= (1.0 - low_grime * 0.34);
		// Worn edges expose slightly brighter, smoother, more reflective substrate.
		float metal_hint = smoothstep(0.06, 0.45, METALLIC);
		vec3 wear_tint = mix(ALBEDO * 1.18 + vec3(0.03), max(ALBEDO * 1.45, vec3(0.24, 0.27, 0.30)), metal_hint);
		ALBEDO = mix(ALBEDO, wear_tint, edge_chip * 0.68);
		ROUGHNESS = clamp(ROUGHNESS + (n_macro - 0.5) * (has_roughness_texture ? 0.08 : 0.18) + low_grime * 0.14 - edge_chip * 0.22, 0.14, 0.96);
		METALLIC = clamp(METALLIC + edge_chip * mix(0.08, 0.38, metal_hint), 0.0, 0.94);
		SPECULAR = clamp(SPECULAR + edge_chip * 0.16 - low_grime * 0.08, 0.06, 0.75);
	}

	if (ao_enabled) {
		vec4 ao_sample = uv1_triplanar ? sample_triplanar(ao_texture, tri_pos, tri_n) : texture(ao_texture, UV);
		AO = dot(ao_sample, ao_channel);
		AO_LIGHT_AFFECT = ao_light_affect;
	}
	if (clearcoat_enabled) {
		vec2 coat_map = uv1_triplanar ? sample_triplanar(clearcoat_texture, tri_pos, tri_n).rg : texture(clearcoat_texture, UV).rg;
		CLEARCOAT = clearcoat * coat_map.r;
		CLEARCOAT_ROUGHNESS = clearcoat_roughness * coat_map.g;
	}
	ROUGHNESS = sbw_aa_roughness(NORMAL, ROUGHNESS);
}
