shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/levels/chapter_01/air_chase/chase_street_bounce.gdshaderinc"

uniform sampler2D concrete_color : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_roughness : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float wet_sheen : hint_range(0.0, 1.0) = 0.0;
uniform float service_wear : hint_range(0.0, 1.0) = 0.0;
uniform bool project_world = false;
uniform bool bank_wear = false;
uniform float circuit_length = 1008.0;
uniform vec4 paving_tint : source_color = vec4(1.0);
varying vec2 deck_metres;
varying vec3 bounce_position;

float cell_value(vec2 p) {
	vec3 h = fract(p.xyx * vec3(.1031, .0973, .11369));
	h += dot(h, h.yzx + 19.19);
	return fract((h.x + h.y) * h.z);
}

float puddle_profile(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(cell_value(cell), cell_value(cell + vec2(1, 0)), f.x),
		mix(cell_value(cell + vec2(0, 1)), cell_value(cell + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	bounce_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Each market deck is baked in route coordinates, so its wear follows the deck across laps.
	deck_metres = VERTEX.xz;
	if (project_world) {
		deck_metres = bounce_position.xz;
		deck_metres.y -= ceil((MODEL_MATRIX[3].z - .002) / circuit_length) * circuit_length;
	}
}

void fragment() {
	vec2 detail_uv = deck_metres * .31;
	vec2 weather_uv = mat2(vec2(.7986, .6018), vec2(-.6018, .7986)) * deck_metres * .123 + vec2(.43, .71);
	float weather = texture(concrete_roughness, weather_uv).r;
	float damp = smoothstep(.51, .78, weather) * .56;
	vec3 concrete = texture(concrete_color, detail_uv).rgb;
	vec3 alternate = texture(concrete_color, weather_uv).rgb;
	vec3 stain = mix(vec3(1.26, 1.21, 1.14), vec3(.68, .75, .79), damp);
	vec3 paving = mix(concrete, alternate, weather * .27) * stain * paving_tint.rgb;
	float rough = mix(.73 + .23 * texture(concrete_roughness, detail_uv).r, .54, damp);
	float specular = mix(.17, .29, damp);
	vec3 world_normal = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	if (service_wear > 0.0 && world_normal.y > .76) {
		// Water and tracked-in grit collect in irregular spots beside the market counters.
		float runoff = puddle_profile(deck_metres * vec2(.58, .14) + vec2(12.31, 6.5));
		float dirt = puddle_profile(deck_metres * vec2(.31, .46) + vec2(3.22, 8.61));
		float deposits = smoothstep(.43, .70, runoff * .53 + dirt * .35 + weather * .12);
		paving *= mix(vec3(1.0), vec3(.45, .46, .42), deposits * service_wear);
		// Previous utility cuts were patched in asphalt. Leave most of the concrete exposed.
		vec2 repair_grid = (deck_metres + vec2(2.68, 1.41)) * vec2(.252, .205);
		vec2 repair_pos = fract(repair_grid) - .5;
		float repair_seed = cell_value(floor(repair_grid));
		vec2 repair_size = vec2(.24, .335) + (repair_seed - .5) * vec2(.17, -.09);
		vec2 repair_edge = abs(repair_pos) - repair_size;
		float repair_outline = max(repair_edge.x, repair_edge.y) + (weather - .5) * .092;
		float blend_width = max(fwidth(repair_outline), .012);
		float repair = step(.76, repair_seed) *
			(1.0 - smoothstep(-.012 - blend_width, .013 + blend_width, repair_outline));
		paving *= mix(vec3(1.0), vec3(.54, .55, .54), repair * service_wear);
		rough = mix(rough, .92, repair * service_wear);
		if (bank_wear) {
			// Grease and water settle at the stall fronts, beyond the clear strip at the rail.
			float spill = puddle_profile(UV * vec2(1.22, .27) + vec2(12.8, 9.7));
			float edge_dirt = smoothstep(.42, 1.20, UV.x) * (1.0 - smoothstep(2.52, 4.24, UV.x));
			float tracked = smoothstep(.40, .75, spill * .72 + runoff * .28) * edge_dirt;
			paving *= mix(vec3(1.0), vec3(.44, .47, .45), tracked * .74);
			rough = mix(rough, .36, tracked);
			specular = mix(specular, .39, tracked);
		}
	}
	float water = 0.0;
	if (wet_sheen > 0.0 && world_normal.y > .76) {
		// Standing water stays on the top of the deck. The softer rim is just damp concrete.
		vec2 rotated = mat2(vec2(.7986, .6018), vec2(-.6018, .7986)) * deck_metres;
		float hollows = puddle_profile(rotated * vec2(.233, .361) + vec2(8.31, 12.44));
		float broken_edge = puddle_profile(deck_metres * .86 + vec2(15.7, 3.11));
		float runoff = puddle_profile(deck_metres * vec2(.60, .162) + vec2(4.54, 6.38));
		float basin = hollows * .66 + broken_edge * .15 + runoff * .19;
		float footprint = min(fwidth(basin), .085);
		float rim = smoothstep(.36 - footprint, .555 + footprint, basin) * wet_sheen;
		float pooled = smoothstep(.496 - footprint, .624 + footprint, basin);
		water = pooled * wet_sheen * wet_sheen;
		paving *= mix(vec3(1.0), vec3(.47, .51, .56), rim);
		rough = mix(rough, .36, rim * .86);
		rough = mix(rough, .095, water);
		specular = mix(specular, .38, rim);
		specular = mix(specular, .67, water);
	}
	ALBEDO = paving;
	EMISSION = ALBEDO * street_bounce(bounce_position, world_normal) * mix(1.0, .41, water);
	ROUGHNESS = rough;
	SPECULAR = specular;
	CLEARCOAT = water * .72;
	CLEARCOAT_ROUGHNESS = .16;

	vec2 slope = texture(concrete_normal, detail_uv).rg * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(slope.x, 0.0, -slope.y) * mix(.43, .049, water));
}
