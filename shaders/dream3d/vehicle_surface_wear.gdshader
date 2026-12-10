shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/dream3d/reception_wear.gdshaderinc"
#include "res://shaders/dream3d/surface_relief.gdshaderinc"
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform vec4 finish_colour : source_color;
uniform float finish_roughness = .56;
uniform float finish_specular = .30;
uniform int finish_mode = 0;
uniform float wear_amount : hint_range(0.0, 1.0) = .88;
uniform vec2 stain_offset;
uniform vec4 upper_scrape;
uniform vec4 roof_scrape;
uniform vec4 flank_scrape;
uniform float flank_side = 1.0;
uniform float roof_height = 1.7;
instance uniform float reveal_after_z = -8192.0;

varying vec3 model_position;
varying vec3 model_normal;
varying vec3 world_normal;
varying float level_z;

float scrape(vec2 point, vec4 stroke, float half_width) {
	vec2 axis = stroke.zw - stroke.xy;
	float t = clamp(dot(point - stroke.xy, axis) / max(dot(axis, axis), .001), 0.0, 1.0);
	return 1.0 - smoothstep(half_width * .45, half_width, distance(point, stroke.xy + axis * t));
}

void vertex() {
	model_position = VERTEX;
	model_normal = NORMAL;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	level_z = (MODEL_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	if (level_z < reveal_after_z) {
		discard;
	}
	vec3 point = (floor(model_position * 32.0) + .5) / 32.0;
	vec3 n = abs(normalize(model_normal));
	vec2 panel = n.y > .64 ? point.xz : (n.x > n.z ? point.zy : point.xy);
	vec2 cont_panel = n.y > .64 ? model_position.xz : (n.x > n.z ? model_position.zy : model_position.xy);
	float blotch = reception_noise(panel * vec2(2.1, 1.38) + stain_offset);
	float residue = reception_noise(panel * vec2(6.2, 2.4) + stain_offset * 1.71);
	float micro = sbw_fbm(cont_panel * 7.5 + stain_offset * 3.1);
	float grit = reception_hash(floor(panel * 32.0) + stain_offset * 9.0);
	float lower = 1.0 - smoothstep(.34, .77, point.y);
	float dust = lower * (.25 + .75 * blotch) * (.70 + .30 * residue);

	ALBEDO = finish_colour.rgb;
	ROUGHNESS = finish_roughness;
	SPECULAR = finish_specular;
	METALLIC = 0.0;
	CLEARCOAT = 0.0;
	CLEARCOAT_ROUGHNESS = 0.20;

	if (finish_mode == 2) {
		// Smoked automotive safety glass: sharp reflection, Fresnel grazing sheen & dusty seal rim.
		float seal_dust = (1.0 - smoothstep(roof_height - .54, roof_height - .16, point.y)) * blotch;
		float edge_rim = 1.0 - smoothstep(0.02, 0.14, abs(model_position.y - (roof_height - 0.35)));
		ALBEDO = mix(finish_colour.rgb * 0.45, finish_colour.rgb * 0.92, seal_dust * wear_amount);
		ROUGHNESS = clamp(0.08 + wear_amount * (0.24 * seal_dust + 0.06 * residue), 0.06, 0.55);
		SPECULAR = 0.72;
		METALLIC = 0.14 * (1.0 - seal_dust * 0.65);
		CLEARCOAT = clamp(0.88 - seal_dust * 0.50 * wear_amount, 0.18, 0.92);
		CLEARCOAT_ROUGHNESS = clamp(0.06 + seal_dust * 0.22 * wear_amount, 0.05, 0.36);
		// Subtle beveled window seal transition.
		NORMAL = surface_relief_normal(NORMAL, VERTEX, -edge_rim * 0.004);
	} else if (finish_mode == 0) {
		// Automotive painted steel bodywork: metallic flake + clearcoat + panel shut-lines + chipped bare steel edges.
		vec3 road_dust = vec3(.174, .151, .115);
		float roof_fade = smoothstep(.67, .96, n.y) * smoothstep(roof_height - .27, roof_height - .04, point.y);
		float on_top = smoothstep(.63, .92, n.y);
		float top = scrape(point.xz, upper_scrape, .055) * on_top;
		float roof = scrape(point.xz, roof_scrape, .061) * roof_fade;
		float face = scrape(point.zy, flank_scrape, .058) * smoothstep(.64, .91, n.x) * step(0.0, point.x * flank_side);
		float nose_chips = on_top * smoothstep(1.73, 2.02, point.z) * smoothstep(.47, .67, abs(point.x));
		nose_chips *= smoothstep(.86, 1.0, grit) * smoothstep(.38, .75, blotch);
		float scuff = max(max(top, roof), face) * (.52 + .48 * smoothstep(.17, .78, grit)) + nose_chips * .72;

		// Panel shut-lines (hood, doors, trunk) + anti-aliased bevel shoulders.
		vec3 bv = sbw_grid_bevel(cont_panel, vec2(1.15, 1.35), 0.006, 0.022, 0.24);
		vec2 seam_d = abs(fract(cont_panel / vec2(1.15, 1.35) + 0.5) - 0.5) * vec2(1.15, 1.35);
		float shut_line = 1.0 - smoothstep(0.005, 0.013, min(seam_d.x, seam_d.y));
		float crease_edge = smoothstep(0.55, 0.92, length(fwidth(world_normal)) * 6.0);
		float edge_chip = clamp(bv.z * smoothstep(0.45, 0.80, micro) + crease_edge * 0.45, 0.0, 1.0) * wear_amount;

		vec3 worn = finish_colour.rgb * (1.0 + (blotch - .5) * (.18 + .26 * roof_fade));
		worn *= 1.0 - shut_line * 0.52;
		worn = mix(worn, road_dust, dust * .42);
		// Scrapes & chipped body edges expose raw galvanized steel beneath paint!
		float bare_metal = clamp(scuff * 0.78 + edge_chip * 0.42, 0.0, 0.95) * wear_amount;
		vec3 steel_col = vec3(0.42, 0.44, 0.47) * (0.85 + 0.30 * micro);
		worn = mix(worn, steel_col, bare_metal * 0.74);
		ALBEDO = mix(finish_colour.rgb, worn, wear_amount);

		float base_paint_r = clamp(finish_roughness * 0.62 + (micro - 0.5) * 0.08, 0.20, 0.46);
		ROUGHNESS = clamp(base_paint_r + wear_amount * (.28 * dust + .14 * roof_fade * residue) - bare_metal * 0.14 + shut_line * 0.35, 0.16, 0.95);
		METALLIC = clamp(mix(0.42, 0.86, bare_metal) * (1.0 - dust * 0.55 * wear_amount), 0.08, 0.90);
		SPECULAR = clamp(mix(0.54, 0.72, bare_metal) * (1.0 - dust * 0.35 * wear_amount), 0.16, 0.78);
		CLEARCOAT = clamp((0.72 - dust * 0.52 - bare_metal * 0.62 - roof_fade * 0.34) * (1.0 - shut_line), 0.0, 0.76);
		CLEARCOAT_ROUGHNESS = clamp(0.14 + dust * 0.32 + roof_fade * 0.22, 0.10, 0.55);

		float relief = (micro - 0.5) * 0.005 - scuff * 0.008 * wear_amount - shut_line * 0.010;
		NORMAL = surface_relief_normal(NORMAL, VERTEX, relief);
		vec3 world_bv = n.y > 0.64 ? vec3(bv.x, 0.0, bv.y) : (n.x > n.z ? vec3(0.0, bv.y, bv.x) : vec3(bv.x, bv.y, 0.0));
		NORMAL = sbw_apply_world_slope(NORMAL, world_bv, mat3(VIEW_MATRIX));
	} else {
		// Rubber bumpers, tyres, and matte exterior trim: textured matte rubber with road dust & scuffed corners.
		vec3 road_dust = vec3(.174, .151, .115);
		float corner = smoothstep(.57, .83, abs(point.x)) * smoothstep(1.82, 2.08, abs(point.z));
		float scuff = corner * smoothstep(.62, .86, blotch * .65 + residue * .35);
		vec3 worn = finish_colour.rgb * (1.0 + (blotch - .5) * .16);
		worn = mix(worn, road_dust, dust * .44);
		worn = mix(worn, vec3(.32, .30, .27), scuff * .48);
		ALBEDO = mix(finish_colour.rgb, worn, wear_amount);
		ROUGHNESS = clamp(max(finish_roughness, 0.78) + wear_amount * (.14 * dust - .08 * scuff) + (micro - 0.5) * 0.10, 0.58, 0.98);
		SPECULAR = clamp(0.16 * (1.0 - dust * 0.35), 0.06, 0.22);
		METALLIC = 0.0;
		float relief = (micro - 0.5) * 0.009 - scuff * 0.006;
		NORMAL = surface_relief_normal(NORMAL, VERTEX, relief);
	}
	ROUGHNESS = sbw_aa_roughness(NORMAL, ROUGHNESS);
}
