shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/surface_relief.gdshaderinc"
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

const float TEXELS_PER_METRE = 32.0;
const int CONCRETE_WALL = 1;
const int HALL_FLOOR = 2;
const int CAR_DECK = 3;
const int TRACK_BED = 4;

uniform sampler2D surface_colour : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_roughness : hint_roughness_r, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_patina : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear_map : filter_nearest_mipmap_anisotropic, repeat_disable;
uniform vec4 paint : source_color = vec4(.31, .34, .35, 1.0);
uniform int surface_layout = 0;
uniform float reference_tone = .58;
uniform float relief = .21;
uniform float roughness = .83;
uniform vec2 roughness_range = vec2(.32, .82);
uniform float chip_strength = .0;
uniform float wall_grade = .0;
uniform vec2 panel_span = vec2(3.6, 3.2);
uniform vec2 deck_half = vec2(14., 10.6);
uniform vec2 wear_origin;
uniform vec2 wear_span = vec2(1.0);

varying vec3 local_metres;
varying vec3 local_normal;

float hash_cell(vec2 cell) {
	return fract(sin(dot(cell, vec2(27.17, 71.53))) * 29157.35);
}

float line_at(float d, float width, float aa) {
	return 1.0 - smoothstep(width, width + aa, abs(d));
}

// A flat-bottomed recess with rounded transitions onto the surrounding panel.
float joint_recess(float distance, float half_gap, float shoulder, float footprint) {
	float resolved = 1.0 - smoothstep(shoulder, (half_gap + shoulder) * 2.0, footprint);
	return (1.0 - smoothstep(half_gap, half_gap + shoulder, abs(distance))) * resolved;
}

float hatch_edge(vec2 p) {
	vec2 inset = deck_half * vec2(.68, .61) - abs(p);
	return min(inset.x, inset.y) - max(1.1 - max(inset.x, inset.y), 0.0);
}

void vertex() {
	// Object-relative coordinates keep the scratches attached to the moving car.
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	local_metres = VERTEX * scale;
	local_normal = normalize(NORMAL / max(scale, vec3(.001)));
}

vec2 surface_plane(vec3 p, vec3 n) {
	vec3 axis = abs(n);
	if (axis.y > max(axis.x, axis.z)) {
		vec3 x_axis = normalize(vec3(1., 0., 0.) - n * n.x);
		vec3 z_axis = cross(x_axis, n) * (n.y > 0.0 ? 1.0 : -1.0);
		return vec2(dot(p, x_axis), dot(p, z_axis));
	}
	vec3 across = axis.x >= axis.z ? vec3(0., 0., 1.) : vec3(1., 0., 0.);
	across = normalize(across - n * dot(n, across));
	vec3 up = normalize(vec3(0., 1., 0.) - n * n.y);
	return vec2(dot(p, across), dot(p, up));
}

void fragment() {
	vec3 n = normalize(local_normal);
	vec2 metres = surface_plane(local_metres, n);
	vec2 p = (floor(metres * TEXELS_PER_METRE) + .5) / TEXELS_PER_METRE;
	vec2 dx = dFdx(metres), dy = dFdy(metres);
	float footprint = max(max(length(dx), length(dy)), .0001);
	// Even the 1K metal sources are sampled at the same physical texel rate
	// as the native 128px/4m concrete maps, with stable mipmaps in the distance.
	float mip_floor = max(1.0, 1.0 / (footprint * TEXELS_PER_METRE));
	vec2 uv_dx = dx * .25 * mip_floor, uv_dy = dy * .25 * mip_floor;
	vec2 uv = p * .25;
	vec3 grain = textureGrad(surface_colour, uv, uv_dx, uv_dy).rgb;
	float value = dot(grain, vec3(.27, .55, .18));
	float tone = clamp((value / reference_tone) - 1.0, -.67, .66);
	float raw_roughness = textureGrad(surface_roughness, uv, uv_dx, uv_dy).r;
	float pits = smoothstep(roughness_range.x, roughness_range.y, raw_roughness);
	// Same 32 texels/m: aggregate, pores, paint loss and water residue share a 12 m tile.
	vec4 patina = textureGrad(surface_patina, p / 12.0, dx / 12.0, dy / 12.0);
	float aggregate = patina.r - .49;
	vec3 finish = paint.rgb * (1.0 + .57 * tone + aggregate * .28);
	float gloss = roughness + (pits - .52) * .16;
	float normal_depth = relief * 1.75;
	float material_metal = .44;
	float specular = .42;
	float aa = clamp(footprint * .62, .012, .10);
	float joint = 0.0;
	float dirt = 0.0;
	float recess = 0.0;
	float wet_pool = 0.0;
	vec3 steel_bevel = vec3(0.0);
	if (surface_layout == 0) {
		// Structural steel trusses, rails, containers & breach doors: chamfered panel edges + bare-steel edge wear.
		steel_bevel = sbw_grid_bevel(metres, vec2(1.15, 0.95), 0.008, 0.024, 0.34);
		float edge_wear_n = smoothstep(0.38, 0.78, patina.b * 0.65 + pits * 0.35);
		float steel_chip = steel_bevel.z * edge_wear_n;
		float low_grime = (1.0 - smoothstep(0.04, 0.45, max(0.0, local_metres.y))) * patina.a * 0.45;
		finish *= 1.0 - low_grime * 0.40;
		finish = mix(finish, max(finish * 1.48, vec3(0.28, 0.31, 0.34)), steel_chip * 0.72);
		material_metal = clamp(mix(0.46, 0.86, steel_chip) * (1.0 - low_grime * 0.55), 0.16, 0.88);
		gloss = clamp(roughness * 0.68 + (pits - 0.5) * 0.24 + low_grime * 0.22 - steel_chip * 0.24, 0.24, 0.92);
		specular = clamp(mix(0.46, 0.70, steel_chip) * (1.0 - low_grime * 0.30), 0.18, 0.76);
	}

	if (surface_layout == CONCRETE_WALL) {
		float bay = floor((p.x + .86) / panel_span.x);
		float cast_tone = hash_cell(vec2(bay, floor(local_metres.x * .3 + local_metres.z * .063)));
		float edge = abs(fract((metres.x + .86) / panel_span.x + .5) - .5) * panel_span.x;
		float height = p.y + p.x * wall_grade;
		float sill = 1.0 - smoothstep(.18, 2.02, abs(height + .14));
		joint = line_at(edge, .022, aa) * .55;
		joint = max(joint, line_at(height - 3.08, .021, aa) * .33);
		float tie_row = abs(fract((height - .62) / 3.1 + .5) - .5) * 3.1;
		float tie_hole = 1.0 - smoothstep(.038, .059 + aa, length(vec2(edge - .33, tie_row)));
		joint = max(joint, tie_hole * .56);
		float wall_height = metres.y + metres.x * wall_grade;
		float hole_row = abs(fract((wall_height - .62) / 3.1 + .5) - .5) * 3.1;
		recess = max(.013 * joint_recess(edge, .022, .054, footprint),
				.009 * joint_recess(wall_height - 3.08, .021, .037, footprint));
		recess = max(recess, .008 * joint_recess(length(vec2(edge - .33, hole_row)), .038, .028, footprint));
		float at_drain = abs(fract((p.x + 1.12) / panel_span.x) - (.39 + .28 * cast_tone)) * panel_span.x;
		float leak = 1.0 - smoothstep(.06, .40 + cast_tone * .29, at_drain + .24 * aggregate);
		leak *= smoothstep(.25, 2.8, height) * (1.0 - smoothstep(4.8 + cast_tone * 3.5, 8.7 + cast_tone * 4.0, height));
		float runoff = clamp((leak * .75 + sill * .65) * (.43 + .35 * pits + .53 * patina.a), 0.0, .92);
		float rust = leak * patina.b * (.14 + .25 * patina.a);
		finish = mix(finish, finish * vec3(.49, .44, .38), runoff);
		finish = mix(finish, vec3(.095, .049, .026), rust);
		float pores = patina.g * (.29 + .25 * runoff + .11 * pits);
		finish *= (.87 + .23 * cast_tone + aggregate * .82) * (1.0 - pores);
		gloss += .15 * patina.g - .074 * runoff;
		normal_depth *= 1.0 + .85 * patina.g;
		material_metal = .0;
	}

	if (surface_layout >= HALL_FLOOR && n.y > .66) {
		vec2 distance_to_seam = abs(fract(metres / panel_span + .5) - .5) * panel_span;
		float seam = min(distance_to_seam.x, distance_to_seam.y);
		joint = line_at(seam, .021, aa) * .53;
		float seam_depth = surface_layout == HALL_FLOOR ? .010 : .012;
		recess = seam_depth * joint_recess(seam, .021, .046, footprint);
		dirt = (1.0 - smoothstep(.028, .24, seam)) * (.42 + .58 * pits);
		float lip = line_at(seam - .062, .019, aa) * (.32 + .68 * pits);
		float variation = hash_cell(floor(metres / panel_span + .5));
		finish *= .93 + .14 * variation + .13 * lip;
		if (surface_layout == HALL_FLOOR) {
			finish *= 1.0 - patina.g * (.15 + .20 * dirt);
			material_metal = 0.0;
		}
	}

	if (surface_layout == CAR_DECK && n.y > .66) {
		vec2 edge = deck_half - abs(p);
		float hatch_outline = hatch_edge(p);
		recess = max(recess, .014 * joint_recess(hatch_edge(metres), .031, .049, footprint));
		joint = max(joint, line_at(hatch_outline, .031, aa) * .7);
		float vent_bank = float(edge.x > .58 && edge.x < 1.23 && abs(abs(p.y) - deck_half.y * .50) < 2.1);
		float slots = abs(fract(p.y / .24 + .5) - .5) * .24;
		joint = max(joint, vent_bank * line_at(slots, .048, aa) * .86);
		vec2 vent = vec2(deck_half.x - abs(metres.x), abs(abs(metres.y) - deck_half.y * .50));
		float vent_ends = smoothstep(.58, .61, vent.x) * (1.0 - smoothstep(1.20, 1.23, vent.x))
				* (1.0 - smoothstep(2.07, 2.10, vent.y));
		float slot_edge = abs(fract(metres.y / .24 + .5) - .5) * .24;
		recess = max(recess, .008 * vent_ends * joint_recess(slot_edge, .038, .028, footprint));
		float painted_border = line_at(min(edge.x, edge.y) - .47, .029, aa);
		finish = mix(finish, vec3(.23, .246, .241), painted_border * (.22 + pits * .40));
		float rubbed_edge = (1.0 - smoothstep(.035, .23, abs(hatch_outline))) * patina.b;
		finish += vec3(.063, .067, .065) * rubbed_edge;
		gloss -= .16 * rubbed_edge;
	}
	if ((surface_layout == HALL_FLOOR || surface_layout == CAR_DECK) && n.y > .66) {
		vec2 patch_uv = (p - wear_origin) / wear_span;
		vec4 marks = textureGrad(wear_map, patch_uv, dx / wear_span, dy / wear_span);
		finish = mix(finish, finish * vec3(.36, .41, .42), marks.r * .90);
		finish += vec3(.084, .086, .076) * marks.g * (.45 + .38 * pits + .31 * patina.r);
		finish = mix(finish, finish * vec3(1.15, 1.10, .88) + vec3(.026, .018, .008), marks.b * .76);
		finish *= 1.0 - marks.a * .72;
		gloss -= .23 * marks.r + .08 * marks.g;
		specular += .12 * marks.r;
		wet_pool = clamp(marks.r * 0.95 + 0.14, 0.0, 1.0);
		if (surface_layout == CAR_DECK) {
			material_metal += .23 * marks.g;
		}
	}

	if (surface_layout == TRACK_BED && n.y > .66) {
		float oil_at_rail = 1.0 - smoothstep(.38, 1.57, abs(abs(p.x) - 4.70));
		float skirting = smoothstep(13.6, 16.0, abs(p.x));
		float oil = max(oil_at_rail * .56, skirting * .38) * (.37 + .63 * pits);
		finish *= 1.0 - oil;
		gloss -= oil * .22;
	}

	if (chip_strength > .001) {
		float nick = max(smoothstep(.54, .82, patina.b), .45 * smoothstep(.36, .76, pits) * smoothstep(.022, .18, abs(tone)));
		finish = mix(finish, vec3(.085, .084, .073), nick * chip_strength);
		gloss = mix(gloss, .74, nick * chip_strength);
	}

	ALBEDO = finish * (1.0 - joint) * (1.0 - dirt * .26);
	// Shape the recess in metres, then let the original scan supply the fine grain.
	if (surface_layout != 0) {
		NORMAL = surface_relief_normal(NORMAL, VERTEX, -recess);
	} else if (steel_bevel.z > 0.001) {
		vec3 ax = abs(n);
		vec3 wbv = ax.y > max(ax.x, ax.z)
			? vec3(steel_bevel.x, 0.0, steel_bevel.y)
			: (ax.x >= ax.z ? vec3(0.0, steel_bevel.y, steel_bevel.x) : vec3(steel_bevel.x, steel_bevel.y, 0.0));
		NORMAL = sbw_apply_world_slope(NORMAL, wbv, mat3(VIEW_MATRIX));
	}
	if (wet_pool > 0.05 && (surface_layout == HALL_FLOOR || surface_layout == CAR_DECK) && n.y > .66) {
		vec2 dock_rip = sbw_rain_ripples(metres, TIME, 0.72, 0.78, 0.56, 0.22 * wet_pool);
		NORMAL = sbw_apply_world_slope(NORMAL, vec3(dock_rip.x, 0.0, dock_rip.y), mat3(VIEW_MATRIX));
	}
	NORMAL_MAP = textureGrad(surface_normal, uv, uv_dx, uv_dy).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = sbw_aa_roughness(NORMAL, clamp(gloss + dirt * .055, surface_layout == 0 ? .24 : .34, .96));
	METALLIC = material_metal;
	SPECULAR = specular;
}
