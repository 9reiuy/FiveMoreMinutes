shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weather : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 concrete_tint : source_color;
uniform vec2 panel_size = vec2(1.67, 1.58);
uniform float dampness : hint_range(0.0, 1.0) = 1.0;
uniform float age : hint_range(0.0, 1.0) = 0.28;
uniform vec2 city_loop = vec2(0.0);
uniform float world_repeat_z = 0.0;
uniform mat4 world_to_patio = mat4(1.0);
varying vec2 deck_metres;
varying vec2 patio_metres;

float panel_variation(vec2 point) {
	uvec2 cell = uvec2(ivec2(point));
	uint seed = cell.x * 374761393u + cell.y * 668265263u + 2246822519u;
	seed = (seed ^ (seed >> 13u)) * 1274126177u;
	return float((seed ^ (seed >> 16u)) & 16777215u) / 16777216.0;
}

void vertex() {
	deck_metres = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	if (city_loop.y > 0.0) {
		deck_metres.x -= floor((MODEL_MATRIX[3].x - city_loop.x) / city_loop.y) * city_loop.y;
	}
	if (world_repeat_z > 0.0) {
		deck_metres.y -= floor((MODEL_MATRIX[3].z + .002) / world_repeat_z) * world_repeat_z;
	}
	patio_metres = (world_to_patio * vec4(deck_metres.x, 0.0, deck_metres.y, 1.0)).xz;
}

void fragment() {
	vec2 panel = (deck_metres + vec2(.28, 1.27)) / panel_size;
	vec2 cell = fract(panel);
	vec2 from_joint = min(cell, 1.0 - cell) * panel_size;
	vec2 aa = max(fwidth(deck_metres) * .5, vec2(.001));
	vec2 edge = smoothstep(.014 - aa, .014 + aa, from_joint);
	vec2 flat_face = smoothstep(.042 - aa, .042 + aa, from_joint);

	// The occasional chipped corner exposes the dark joint where four slabs meet.
	vec2 junction = floor(panel) + step(vec2(.5), cell);
	float chip = .026 + .094 * smoothstep(.61, .96, panel_variation(junction + vec2(5.0, 7.0)));
	float corner = dot(from_joint, vec2(.83, 1.0));
	float corner_aa = aa.x + aa.y;
	float corner_cover = smoothstep(chip - corner_aa, chip + corner_aa, corner);
	float corner_face = smoothstep(chip + .022 - corner_aa, chip + .022 + corner_aa, corner);
	float slab = edge.x * edge.y * corner_cover;
	float face = flat_face.x * flat_face.y * corner_face;

	vec2 uv = deck_metres * .54;
	float grain = dot(texture(concrete, uv).rgb, vec3(.25, .58, .17));
	float grit = texture(weather, deck_metres * 2.01).r;
	float wear = texture(weather, deck_metres * .40 + vec2(.62, .27)).r;
	float batch = panel_variation(floor(panel));
	float mottling = smoothstep(.30, .73, wear * .72 + grit * .28);
	float directional_grain = texture(weather, deck_metres * vec2(1.69, .29) + vec2(.13, .76)).r;
	float fine_dirt = smoothstep(.29, .69, directional_grain * .61 + wear * .39);

	float drain = 1.0 - smoothstep(.57, 1.36, length((patio_metres - vec2(-.16, 3.68)) * vec2(.52, .81)));
	float landing = 1.0 - smoothstep(.38, 1.33, length((patio_metres - vec2(4.18, -3.77)) * vec2(.83, .70)));
	float entry = 1.0 - smoothstep(.22, 1.18, length((patio_metres - vec2(.36, -3.26)) * vec2(.79, 1.0)));
	float wetness = max(max(drain, landing), entry * .73) * smoothstep(.25, .63, wear + .12) * dampness;

	vec3 colour = concrete_tint.rgb * (.82 + .22 * batch);
	vec3 faded_sealant = concrete_tint.rgb * vec3(.64, 1.01, .96);
	colour = mix(colour, faded_sealant, step(.93, batch) * (.53 + .35 * mottling));
	colour *= (.85 + .15 * mottling + .40 * grain) * mix(1.07, 1.0, face) * (1.0 - wetness * .18);
	float planter = 1.0 - smoothstep(.25, 1.05, length((deck_metres - vec2(-7.57, -.51)) * vec2(.70, 1.40)));
	float wall_foot = 1.0 - smoothstep(.18, .91, length((deck_metres - vec2(-8.22, -3.81)) * vec2(.65, 1.60)));
	float drainage = max(drain * .72, landing * .53);
	float deposit = max(drainage, max(planter * .73, wall_foot * .63)) * fine_dirt * dampness;
	float traffic = 1.0 - smoothstep(.16, 1.0, length((deck_metres - vec2(-.65, -2.83)) * vec2(1.23, .53)));
	colour = mix(colour, colour * vec3(.66, .59, .50), deposit);
	colour *= 1.0 + traffic * fine_dirt * dampness * .15;
	vec2 damage_seed = floor(panel) + vec2(67.0, 39.0);
	float damage = panel_variation(damage_seed);
	float path_step = cell.y * (4.0 + 3.0 * damage);
	vec2 segment = damage_seed + vec2(13.0 * floor(path_step), 31.0);
	float offset = mix(panel_variation(segment), panel_variation(segment + vec2(13.0, 0.0)), fract(path_step));
	float diagonal = mix(-.42, .38, panel_variation(damage_seed + vec2(19.0, 27.0)));
	float fissure = abs(cell.x - (.32 + batch * .26 + (cell.y - .5) * diagonal + (offset - .5) * .13));
	float fissure_width = max(fwidth(cell.x), .002) + .003;
	float crack = (1.0 - smoothstep(.002, fissure_width, fissure)) * step(mix(.95, .66, age), damage);
	crack *= smoothstep(.10, .22, cell.y) * (1.0 - smoothstep(.70, .86, cell.y)) * age;
	colour *= 1.0 - crack * .50;
	vec3 joint = vec3(.042, .035, .032) * mix(.73, 1.19, grit);
	ALBEDO = mix(joint, colour, slab);
	float rough = .66 + .16 * grit + .09 * deposit;
	ROUGHNESS = mix(.96, mix(rough, .24 + .16 * grit, wetness), slab);
	SPECULAR = mix(.09, .32 + .17 * wetness, slab);
	CLEARCOAT = slab * wetness * .28;
	CLEARCOAT_ROUGHNESS = .32;

	vec2 inward = sign(.5 - cell);
	vec2 slope = (edge - flat_face) * edge.yx * corner_cover * .36;
	slope += (corner_cover - corner_face) * edge.x * edge.y * .26;
	vec2 texture_normal = (texture(concrete_normal, uv).rg * 2.0 - 1.0) * vec2(.28, -.28);
	vec2 rain_rip = sbw_rain_ripples(deck_metres, TIME, 1.05, 1.45, 0.36, 0.42) * slab * smoothstep(0.08, 0.65, wetness);
	vec2 relief = texture_normal * slab - inward * slope + rain_rip;
	mat3 world_to_view = mat3(VIEW_MATRIX);
	float normal_weight = max(0.0, dot(NORMAL, world_to_view[1]));
	NORMAL = normalize(NORMAL + world_to_view * vec3(relief.x, 0.0, relief.y) * normal_weight);
	ROUGHNESS = sbw_aa_roughness(NORMAL, ROUGHNESS);
}
