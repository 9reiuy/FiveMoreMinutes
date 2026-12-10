shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/dream3d/passage_end_fade.gdshaderinc"
#include "res://shaders/dream3d/surface_relief.gdshaderinc"
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform vec4 tile_colour : source_color = vec4(.43, .46, .44, 1.0);
uniform vec4 grout_colour : source_color = vec4(.19, .21, .20, 1.0);
const float TILE_SIZE = .78;
varying vec2 world_floor;

float hash_cell(vec2 point) {
	uvec2 cell = uvec2(ivec2(point));
	uint h = cell.x * 374761393u + cell.y * 668265263u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	return float((h ^ (h >> 16u)) & 16777215u) / 16777216.0;
}

float stain(vec2 point) {
	vec2 cell = floor(point);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	return mix(mix(hash_cell(cell), hash_cell(cell + vec2(1, 0)), f.x),
		mix(hash_cell(cell + vec2(0, 1)), hash_cell(cell + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world_floor = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 tiles = world_floor / TILE_SIZE;
	vec2 from_seam = (.5 - abs(fract(tiles) - .5)) * TILE_SIZE;
	vec2 half_pixel = max(fwidth(world_floor) * .5, vec2(.001));
	vec2 seam = 1.0 - smoothstep(vec2(.017) - half_pixel, vec2(.017) + half_pixel, from_seam);
	float grout = max(seam.x, seam.y);
	vec3 bv = sbw_grid_bevel(world_floor, vec2(TILE_SIZE), 0.017, 0.032, 0.36);

	vec2 texel = floor(world_floor * 32.0);
	float mineral = hash_cell(texel + vec2(7, 15)) - .5;
	float micro = sbw_fbm(world_floor * 6.5 + vec2(11.3, 4.7));
	float wear = stain(texel * .078 + vec2(16.0, 31.0));
	float grime = smoothstep(.45, .86, stain(texel * .024 + vec2(3.0, 17.0)));
	float chip = bv.z * smoothstep(0.55, 0.84, sbw_noise(world_floor * 9.0 + vec2(2.0, 14.0)));
	float variation = .92 + (hash_cell(floor(tiles)) - .5) * .23 + mineral * .13 + wear * .19;
	vec3 ceramic = tile_colour.rgb * variation * (1.0 - grime * .28);
	ceramic = mix(ceramic, ceramic * 1.16, chip * 0.42);

	ALBEDO = mix(ceramic, grout_colour.rgb * (.80 + wear * .27), grout);
	ROUGHNESS = mix(clamp(.36 + wear * .22 + grime * .24 + (micro - .5) * .12 - chip * .08, .22, .92), .97, grout);
	SPECULAR = mix(clamp(.42 - grime * .12, .18, .48), .08, grout);
	CLEARCOAT = (1.0 - grout) * clamp(0.28 - grime * 0.22 - wear * 0.12, 0.0, 0.30);
	CLEARCOAT_ROUGHNESS = 0.28;

	float relief = -.012 * grout + .005 * (micro - .5) - chip * .006;
	NORMAL = surface_relief_normal(NORMAL, VERTEX, relief);
	NORMAL = sbw_apply_world_slope(NORMAL, vec3(bv.x, 0.0, bv.y), mat3(VIEW_MATRIX));
	ROUGHNESS = sbw_aa_roughness(NORMAL, ROUGHNESS);
	apply_passage_end_fade(world_floor.x, ALBEDO, ROUGHNESS, SPECULAR);
}
