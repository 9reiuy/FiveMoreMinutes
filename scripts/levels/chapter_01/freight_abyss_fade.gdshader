shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform vec4 albedo_tint : source_color = vec4(0.24, 0.27, 0.30, 1.0);
uniform float metallic_amt = 0.45;
uniform float roughness_amt = 0.65;
uniform float fade_top = -0.9;
uniform float fade_bottom = -8.5;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float vis = smoothstep(fade_bottom, fade_top, world_pos.y);
	vec3 an = abs(world_normal);
	vec2 muv = an.y > 0.65 ? world_pos.xz : (an.x > an.z ? world_pos.zy : world_pos.xy);
	float mottle = sbw_fbm(muv * 1.45 + vec2(3.7, 9.2));
	float grain = sbw_noise(muv * 18.0);
	float rust = smoothstep(0.52, 0.84, sbw_fbm(muv * 2.2 + vec2(17.1, 4.3)));
	vec3 bv = sbw_grid_bevel(muv, vec2(1.4, 1.4), 0.010, 0.028, 0.32);

	vec3 col = albedo_tint.rgb * mix(0.80, 1.16, mottle);
	col = mix(col, vec3(0.22, 0.11, 0.06), rust * 0.42);
	col = mix(col, max(col * 1.45, vec3(0.28, 0.31, 0.34)), bv.z * 0.48 * (1.0 - rust));

	vec3 world_bv = an.y > 0.65
		? vec3(bv.x + (grain - 0.5) * 0.12, 0.0, bv.y + (mottle - 0.5) * 0.10)
		: (an.x > an.z ? vec3(0.0, bv.y + (mottle - 0.5) * 0.10, bv.x + (grain - 0.5) * 0.12)
			: vec3(bv.x + (grain - 0.5) * 0.12, bv.y + (mottle - 0.5) * 0.10, 0.0));
	NORMAL = sbw_apply_world_slope(NORMAL, world_bv * vis, mat3(VIEW_MATRIX));

	ALBEDO = col * vis;
	METALLIC = clamp(mix(max(metallic_amt, 0.42), 0.82, bv.z * 0.65) * (1.0 - rust * 0.65), 0.05, 0.88) * vis;
	float r_base = clamp(roughness_amt * 0.86 + rust * 0.22 + (mottle - 0.5) * 0.16 - bv.z * 0.18, 0.24, 0.94);
	ROUGHNESS = sbw_aa_roughness(NORMAL, mix(1.0, r_base, vis));
	SPECULAR = mix(0.42, 0.64, bv.z) * (1.0 - rust * 0.35) * vis;
}
