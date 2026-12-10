shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/surface_relief.gdshaderinc"
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform vec4 finish_colour : source_color = vec4(.45, .49, .46, 1.0);
uniform float finish_roughness = .72;
uniform float finish_specular = .24;
uniform float finish_metallic = 0.0;
uniform float surface_wear = .34;
uniform bool use_stock_normal = true;
uniform sampler2D stock_normal : hint_normal, filter_nearest_mipmap, repeat_enable;

varying vec3 surface_world;
varying vec3 normal_world;
varying vec3 local_pos;
varying vec3 local_normal;

float grain(vec2 point) {
	uvec2 cell = uvec2(ivec2(point));
	uint h = cell.x * 374761393u + cell.y * 668265263u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	return float((h ^ (h >> 16u)) & 16777215u) / 16777216.0;
}

void vertex() {
	surface_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	local_pos = VERTEX;
	local_normal = normalize(NORMAL);
}

void fragment() {
	vec3 n = abs(normal_world);
	bool is_top = n.y > max(n.x, n.z);
	vec2 uv = is_top ? surface_world.xz : (n.x > n.z ? surface_world.zy : surface_world.xy);
	vec2 texel = floor(uv * 32.0);
	float fine = grain(texel) - .5;
	float grain_band = grain(floor(texel / vec2(2.0, 6.0))) - .5;
	float mottle = sbw_fbm(uv * 2.8 + vec2(5.1, 11.7));
	float mark = smoothstep(.76, .98, grain(floor(texel / vec2(3.0, 2.0)) + 13.0));
	float worn = surface_wear * mark;

	// Subtle panel seam bevels & edge-scraped wear.
	vec2 span = finish_metallic > 0.15 ? vec2(0.85, 0.58) : vec2(0.55, 0.36);
	vec3 bv = sbw_grid_bevel(uv, span, 0.006, 0.020, finish_metallic > 0.15 ? 0.30 : 0.22);
	float edge_scrape = bv.z * smoothstep(0.40, 0.80, sbw_noise(uv * 9.5 + vec2(4.2, 8.3))) * surface_wear;
	float low_grime = (1.0 - smoothstep(0.02, 0.32, max(0.0, surface_world.y))) * mottle * surface_wear;

	vec3 col = finish_colour.rgb * (1.0 + (fine * .20 + grain_band * .42 + (mottle - .5) * .22) * surface_wear - worn * .32 - low_grime * .28);
	float is_metal = smoothstep(0.12, 0.45, finish_metallic);
	vec3 edge_tint = mix(col * 1.18 + vec3(0.03), max(col * 1.48, vec3(0.36, 0.39, 0.41)), is_metal);
	ALBEDO = mix(col, edge_tint, edge_scrape * 0.72);

	ROUGHNESS = clamp(finish_roughness + worn * .18 + low_grime * .14 + (mottle - .5) * .16 - edge_scrape * (0.24 * is_metal + 0.08), 0.16, 0.98);
	METALLIC = clamp(mix(finish_metallic, min(finish_metallic + 0.36, 0.92), edge_scrape * is_metal) * (1.0 - low_grime * 0.35), 0.0, 0.94);
	SPECULAR = clamp(mix(finish_specular, 0.62, edge_scrape * is_metal) * (1.0 - worn * .20 - low_grime * .18), 0.06, 0.76);
	CLEARCOAT = (1.0 - is_metal) * smoothstep(0.40, 0.75, 1.0 - finish_roughness) * 0.24;
	CLEARCOAT_ROUGHNESS = 0.32;

	if (use_stock_normal) {
		vec2 slope = texture(stock_normal, uv * .72).rg * 2.0 - 1.0;
		NORMAL = surface_detail_normal(NORMAL, VERTEX, uv, slope * (.32 + surface_wear * .30));
	} else {
		float relief = (mottle - 0.5) * 0.008 + fine * 0.004;
		NORMAL = surface_relief_normal(NORMAL, VERTEX, relief);
	}
	vec3 world_bv = is_top ? vec3(bv.x, 0.0, bv.y) : (n.x > n.z ? vec3(0.0, bv.y, bv.x) : vec3(bv.x, bv.y, 0.0));
	NORMAL = sbw_apply_world_slope(NORMAL, world_bv, mat3(VIEW_MATRIX));
	ROUGHNESS = sbw_aa_roughness(NORMAL, ROUGHNESS);
}
