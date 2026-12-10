shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/occlusion_cutout.gdshaderinc"
#include "res://shaders/dream3d/surface_relief.gdshaderinc"
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform vec4 face_colour : source_color = vec4(.64, .60, .53, 1.0);
uniform vec4 joint_colour : source_color = vec4(.25, .23, .20, 1.0);
uniform vec4 skirting_colour : source_color = vec4(.22, .20, .17, 1.0);
uniform vec2 tile_span = vec2(.34);
uniform float joint_width = .014;
uniform float finish_roughness = .58;
uniform float wear = .25;
uniform float terrazzo = 0.0;
uniform float drip_strength : hint_range(0.0, 1.0) = 0.0;
uniform bool wall_surface = false;
uniform bool occlusion_cutout_enabled = false;
uniform vec2 west_fade = vec2(0.0);
uniform vec2 north_fade = vec2(0.0);
uniform vec2 south_fade = vec2(0.0);
varying vec3 surface_world;
varying vec3 surface_normal;
varying flat float cutout_camera_pass;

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
	surface_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	surface_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	cutout_camera_pass = float(all(equal(INV_VIEW_MATRIX[3], MAIN_CAM_INV_VIEW_MATRIX[3])));
}

void fragment() {
	if (occlusion_cutout_enabled && main_camera_cutout(SCREEN_UV, cutout_camera_pass)) {
		discard;
	}
	vec3 direction = abs(surface_normal);
	vec2 uv = surface_world.xz;
	if (wall_surface) {
		uv = direction.x > direction.z ? surface_world.zy : surface_world.xy;
	}
	vec2 tile = uv / tile_span;
	vec2 inset = (.5 - abs(fract(tile) - .5)) * tile_span;
	vec2 half_pixel = max(fwidth(uv) * .5, vec2(.001));
	vec2 edges = 1.0 - smoothstep(vec2(joint_width) - half_pixel, vec2(joint_width) + half_pixel, inset);
	float joint = max(edges.x, edges.y);

	// Analytical anti-aliased ceramic/stone tile bevel shoulders!
	float bevel_w = clamp(min(tile_span.x, tile_span.y) * 0.085, 0.012, 0.032);
	vec3 bv = sbw_grid_bevel(uv, tile_span, joint_width, bevel_w, 0.40);

	vec2 texel = floor(uv * 32.0);
	float grain = hash_cell(texel);
	float micro = sbw_fbm(uv * 7.2 + vec2(6.3, 14.1));
	float patches = stain(texel * .036 + vec2(11, 29));
	float tracked = stain(texel * .012 + vec2(2, 37));
	float edge_wear = (1.0 - smoothstep(.015, .10, min(inset.x, inset.y))) * patches;
	float dirt = mix(tracked, edge_wear, .32) * wear;
	float low_damp = wall_surface ? (1.0 - smoothstep(0.18, 0.85, max(0.0, surface_world.y))) * patches * wear : 0.0;
	float shade = 1.0 + (hash_cell(floor(tile)) - .5) * .18 + (grain - .5) * .095 - dirt - low_damp * 0.20;
	vec3 colour = face_colour.rgb * shade;
	colour *= 1.0 + terrazzo * (step(.93, grain) * .73 - (1.0 - step(.08, grain)) * .25);
	colour = mix(colour, colour * 1.10, bv.z * 0.30 * (1.0 - dirt));
	ALBEDO = mix(colour, joint_colour.rgb * (.80 + patches * .23), joint);

	float glazed = smoothstep(0.56, 0.24, finish_roughness);
	float face_r = clamp(finish_roughness * mix(0.84, 0.94, terrazzo) + dirt * .32 + (micro - .5) * .12, .14, .92);
	ROUGHNESS = mix(face_r, .95, joint);
	SPECULAR = mix(mix(0.38, 0.56, glazed), .10, joint);
	CLEARCOAT = (1.0 - joint) * clamp((0.18 + 0.50 * glazed) * (1.0 - dirt * 0.72), 0.0, 0.68);
	CLEARCOAT_ROUGHNESS = mix(0.32, 0.14, glazed);

	float relief = -.008 * joint + mix(.0035, .0065, terrazzo) * (micro - .5);
	bool in_skirting = wall_surface && surface_world.y < .19;
	if (in_skirting) {
		ALBEDO = skirting_colour.rgb * (.83 + patches * .23);
		ROUGHNESS = .56 + dirt * .20;
		SPECULAR = .30;
		CLEARCOAT = .14;
		float lip = 1.0 - smoothstep(0.004, 0.020, abs(surface_world.y - 0.19));
		relief = .003 * (micro - .5) + lip * 0.008;
	}
	NORMAL = surface_relief_normal(NORMAL, VERTEX, relief);
	if (!in_skirting) {
		vec3 world_bv = wall_surface
			? (direction.x > direction.z ? vec3(0.0, bv.y, bv.x) : vec3(bv.x, bv.y, 0.0))
			: vec3(bv.x, 0.0, bv.y);
		NORMAL = sbw_apply_world_slope(NORMAL, world_bv, mat3(VIEW_MATRIX));
	}
	if (!wall_surface && drip_strength > 0.001) {
		float wet_spot = smoothstep(0.28, 0.72, patches);
		if (wet_spot > 0.06) {
			vec2 drip = sbw_rain_ripples(surface_world.xz, TIME, 0.65, 0.90, 0.70, drip_strength * 0.42 * wet_spot);
			NORMAL = sbw_apply_world_slope(NORMAL, vec3(drip.x, 0.0, drip.y), mat3(VIEW_MATRIX));
		}
	}
	ROUGHNESS = sbw_aa_roughness(NORMAL, ROUGHNESS);

	float fade = 1.0;
	if (west_fade.x < west_fade.y) {
		fade *= smoothstep(west_fade.x, west_fade.y, surface_world.x);
	}
	if (north_fade.x < north_fade.y) {
		fade *= smoothstep(north_fade.x, north_fade.y, surface_world.z);
	}
	if (south_fade.x < south_fade.y) {
		fade *= 1.0 - smoothstep(south_fade.x, south_fade.y, surface_world.z);
	}
	ALBEDO *= fade;
	ROUGHNESS = mix(1.0, ROUGHNESS, fade);
	SPECULAR *= fade;
	CLEARCOAT *= fade;
}
