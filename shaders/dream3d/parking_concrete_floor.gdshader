shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/dream3d/reception_wear.gdshaderinc"
#include "res://shaders/dream3d/passage_end_fade.gdshaderinc"
#include "res://shaders/dream3d/surface_relief.gdshaderinc"
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform vec4 main_road;
uniform vec4 entry_turn;
uniform vec4 exit_turn;
uniform vec4 polished_concrete : source_color = vec4(.53, .55, .51, 1.0);
uniform vec4 lane_concrete : source_color = vec4(.25, .285, .272, 1.0);

varying vec2 surface_metres;

float inside_road(vec2 point, vec4 bounds) {
	vec2 inside = step(bounds.xy, point) * (vec2(1.0) - step(bounds.zw, point));
	return inside.x * inside.y;
}

void vertex() {
	surface_metres = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 texel = floor(surface_metres * 32.0);
	vec2 point = (texel + .5) / 32.0;
	float lane_span = inside_road(point, main_road);
	float road = max(lane_span, max(inside_road(point, entry_turn), inside_road(point, exit_turn)));
	float clouds = reception_noise(point * .83 + vec2(12.0, 4.0));
	float sand = reception_hash(texel + vec2(7.0, 23.0));
	float fine = reception_noise(point * 5.3);
	float micro = sbw_fbm(surface_metres * 4.5 + vec2(3.1, 8.7));
	float pitting = smoothstep(.952, 1.0, sand);

	// Large poured slabs with anti-aliased expansion-joint bevel shoulders & oil sheen.
	vec2 slab_span = vec2(5.0, 6.5);
	vec2 slab_pos = surface_metres + vec2(.52, .61);
	vec2 distance_to_joint = abs(fract(slab_pos / slab_span) - .5);
	float joint = max(smoothstep(.495, .5, distance_to_joint.x), smoothstep(.495, .5, distance_to_joint.y));
	vec3 bv = sbw_grid_bevel(slab_pos, slab_span, 0.012, 0.036, 0.36);

	float oil_field = sbw_fbm(surface_metres * 0.55 + vec2(19.3, 6.4));
	float oil_patch = smoothstep(0.64, 0.84, oil_field) * (1.0 - joint);
	float edge_chip = bv.z * smoothstep(0.45, 0.82, sbw_noise(point * 7.2));

	float polish_variation = .88 + clouds * .19 + (fine - .5) * .085 - pitting * .12;
	vec3 polish = polished_concrete.rgb * polish_variation * (1.0 - joint * .24);
	polish = mix(polish, polish * 1.14, edge_chip * 0.40);

	// The matte aisle is grippier and slightly darker where tyres run.
	float from_center = abs(point.x - (main_road.x + main_road.z) * .5);
	float track = (1.0 - smoothstep(.12, .57, abs(from_center - 1.19))) * lane_span;
	float lane_variation = .84 + clouds * .20 + (sand - .5) * .11 - pitting * .13;
	vec3 lane = lane_concrete.rgb * lane_variation * (1.0 - track * (.06 + clouds * .12));

	vec3 col = mix(polish, lane, road);
	col = mix(col, col * vec3(0.70, 0.74, 0.76), oil_patch * 0.42);
	ALBEDO = col;

	float r_polish = mix(.28, .48, clouds) + joint * .22 + (micro - .5) * .10;
	float r_lane = mix(.66, .88, fine) - track * .14 + (micro - .5) * .10;
	ROUGHNESS = mix(mix(r_polish, r_lane, road), 0.18, oil_patch * 0.70);
	SPECULAR = mix(mix(.44, .22, road), 0.58, oil_patch * 0.65);
	METALLIC = 0.0;
	CLEARCOAT = clamp(oil_patch * 0.44 + (1.0 - road) * (1.0 - joint) * 0.12, 0.0, 0.48);
	CLEARCOAT_ROUGHNESS = mix(0.32, 0.14, oil_patch);

	// Smooth continuous micro-grain relief (avoid quantized pitting spikes) + analytical joint bevels.
	float relief = -.008 * joint + mix(.0022, .0045, road) * (micro - .5);
	NORMAL = surface_relief_normal(NORMAL, VERTEX, relief * mix(1.0, 0.30, oil_patch));
	NORMAL = sbw_apply_world_slope(NORMAL, vec3(bv.x, 0.0, bv.y), mat3(VIEW_MATRIX));
	if (oil_patch > 0.08) {
		vec2 drip = sbw_rain_ripples(surface_metres, TIME, 0.62, 0.85, 0.72, 0.26 * oil_patch);
		NORMAL = sbw_apply_world_slope(NORMAL, vec3(drip.x, 0.0, drip.y), mat3(VIEW_MATRIX));
	}
	ROUGHNESS = sbw_aa_roughness(NORMAL, ROUGHNESS);
	apply_passage_end_fade(surface_metres.x, ALBEDO, ROUGHNESS, SPECULAR);
}
