shader_type spatial;
#include "res://art/h06_lift_exterior/window_coverage.gdshaderinc"

uniform sampler2DArray city_paint : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray city_grain : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray roof_surfaces : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D roof_membrane : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
instance uniform float variation = 0.0;
instance uniform float office = 0.2;
instance uniform float roof_bounce = 0.0;
instance uniform float floor_height = 2.8;
instance uniform float haze_depth = 0.12;
instance uniform float distant_windows : hint_range(0.0, 1.0) = 0.0;
instance uniform float skyline_glazing : hint_range(0.0, 1.0) = 0.0;
instance uniform float window_brightness = 1.0;
instance uniform float roof_service_height = 1.1;
varying vec3 building_metres;
varying vec3 wall_normal;
varying float world_height;
varying float model_height;

float district_hash(vec2 p) {
	vec3 h = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

void vertex() {
	building_metres = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	wall_normal = NORMAL;
	world_height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	model_height = VERTEX.y;
}

void fragment() {
	// The imported façade atlas also maps onto parapets and rooftop machinery.
	vec2 origin = MODEL_MATRIX[3].xz;
	vec3 normal_axis = normalize(wall_normal);
	bool service_deck = roof_service_height <= 1.0 && model_height >= roof_service_height;
	if (normal_axis.y >= 0.50 || service_deck) {
		float lot = district_hash(floor(origin * 0.19) + variation);
		float membrane = step(0.61, lot);
		vec2 at = building_metres.xz;
		if (abs(normal_axis.y) < 0.50) {
			at = vec2(abs(normal_axis.x) > abs(normal_axis.z) ? building_metres.z : building_metres.x,
					building_metres.y);
			membrane = 0.0;
		}
		at += origin * 0.13;
		vec4 finish = texture(roof_surfaces, vec3(at / mix(vec2(8.4, 7.6), vec2(5.8, 6.4), membrane), 0.0));
		vec3 felt = texture(roof_membrane, at / vec2(6.4, 8.7)).rgb;
		float wear = texture(roof_surfaces, vec3(at / vec2(22.1, 29.3), 0.0)).r;
		vec3 slab = mix(vec3(0.058, 0.066, 0.078), vec3(0.027, 0.033, 0.043), membrane);
		float grain = mix(finish.r,dot(felt,vec3(0.2126, 0.7152, 0.0722))*1.9,membrane);
		vec3 tone = slab * clamp(0.49 + grain * 0.67 + wear * 0.38, 0.48, 1.21);
		ALBEDO = tone;
		ROUGHNESS = clamp(finish.a + 0.21, 0.68, 0.96);
		NORMAL_MAP = vec3(finish.gb, 1.0);
		NORMAL_MAP_DEPTH = mix(0.24,0.13,membrane);
		SPECULAR = 0.075;
		EMISSION = tone * (0.51 + min(roof_bounce, 1.0) * 0.48);
	} else {
		// UV2.x identifies the source material. UV remains the asset's original
		// repeating or unwrapped mapping, including its authored window emission.
		vec3 texel = vec3(UV, round(UV2.x));
		vec4 paint = texture(city_paint, texel);
		vec4 surface = texture(city_grain, texel);
		NORMAL_MAP = vec3(surface.rg, 1.0);
		NORMAL_MAP_DEPTH = 0.54;
		ROUGHNESS = clamp(surface.b, 0.50, 0.98);
		SPECULAR = 0.075;
		float occlusion = mix(0.58, 1.0, surface.a);
		float tone = dot(paint.rgb, vec3(0.23, 0.64, 0.13));
		vec3 steel = mix(vec3(tone), paint.rgb, 0.29);
		ALBEDO = (vec3(0.014, 0.020, 0.023) + steel * vec3(0.095, 0.12, 0.13)) * occlusion;
		float side_m = abs(wall_normal.x) > abs(wall_normal.z) ? building_metres.z : building_metres.x;
		float circuit_seed = variation;
		if (roof_service_height <= 1.0) {
			circuit_seed += district_hash(floor(origin * 0.23)) * 68.0;
		}
		vec2 rooms = vec2(floor(side_m / 3.1), floor(building_metres.y / floor_height));
		float room = district_hash(rooms + vec2(circuit_seed, 23.0));
		float bank = district_hash(vec2(floor(rooms.x * 0.32) + circuit_seed, rooms.y));
		float occupied = mix(0.24, 1.0, smoothstep(0.14, 0.73, room * 0.25 + bank * 0.75));
		// Leased office floors have continuous ribbon glazing. Small suites share
		// the same lighting circuit, while the mullions still separate the panes.
		vec2 facade = vec2(side_m / 1.85 + circuit_seed, building_metres.y / floor_height);
		float ribbon = city_window_coverage(facade.y, 0.52, 0.115);
		float mullions = city_window_coverage(facade.x, 0.5, 0.445);
		float suite = district_hash(vec2(floor(facade.x/3.0),floor(facade.y)+circuit_seed));
		float occupancy = smoothstep(0.29,0.90,suite*0.78+room*0.22);
		float row = district_hash(vec2(floor(facade.y),13.0+circuit_seed));
		float glazing = ribbon * mullions * occupancy * (0.28+0.72*smoothstep(0.16,0.66,row));
		glazing *= smoothstep(0.40,0.82,office) * (1.0-smoothstep(0.10,0.50,abs(normalize(wall_normal).y)));
		// Groups of offices share a lighting circuit. Long dark runs and the
		// occasional occupied transfer floor break up the repeated strips.
		vec2 block = floor((rooms + vec2(circuit_seed, circuit_seed * .17)) / vec2(5., 4.));
		float circuit = district_hash(block + vec2(19., 41.));
		float lit_floor = smoothstep(.80, .946, district_hash(vec2(floor(rooms.y / 2.), circuit_seed + 43.)));
		float windows_power = mix(.28, 1.24, smoothstep(.20, .76, circuit)) + lit_floor * .95;
		float warm = smoothstep(.83, .99, district_hash(block + vec2(65., 9.)));
		vec3 glow = mix(vec3(.122, .197, .235), vec3(.224, .318, .348), office);
		glow = mix(glow, vec3(.47, .275, .138), warm);
		glow = mix(glow, mix(vec3(.71, .45, .25), vec3(1.58, .91, .38), warm), distant_windows);
		float lower_air = 1.0 - smoothstep(-55.0, 48.0, world_height);
		vec3 bounce = vec3(0.0027, 0.0044, 0.005) + steel * vec3(0.008, 0.014, 0.014);
		vec3 rooms_light = glow * windows_power * (paint.a * paint.a * occupied * mix(.72, .39, office) + glazing);
		if (skyline_glazing > 0.0) {
			// Treat each window as a metre-scale opening, independent of the size
			// of the original material atlas and of the depth of the city block.
			vec2 pitch = vec2(2.05 + fract(circuit_seed * .83) * .68, floor_height);
			vec2 grid = vec2(side_m, building_metres.y) / pitch + vec2(.11 * circuit_seed, 0.);
			vec2 cell = floor(grid);
			float circuits = district_hash(floor(cell / vec2(5., 3.)) + circuit_seed);
			float room_lit = smoothstep(.53, .80, .73 * district_hash(cell + circuit_seed) + .27 * circuits);
			float width = mix(.17, .28, fract(circuit_seed * .37));
			float window = city_window_coverage(grid.x, .5, width)
					* city_window_coverage(grid.y, .58, .16);
			float service_floor = 1.0 - smoothstep(.10, .88, mod(cell.y + circuit_seed, 12.));
			float occupied_grid = mix(room_lit, .10, smoothstep(.35, .83, max(fwidth(grid.x), fwidth(grid.y))));
			float height_face = 1.0 - smoothstep(.10, .50, abs(normalize(wall_normal).y));
			vec3 tint = mix(vec3(.23, .34, .39), vec3(.84, .54, .27), smoothstep(.60, .92, circuits));
			vec3 fine_glazing = tint * window * occupied_grid * (1.0 - service_floor * .76)
					* height_face * (.34 + .77 * district_hash(cell + vec2(19., 41.)));
			rooms_light = mix(rooms_light, fine_glazing, skyline_glazing);
		}
		float vertical_face = 1.0 - smoothstep(0.25, 0.52, abs(normalize(wall_normal).y));
		EMISSION = bounce * occlusion + haze_depth * mix(vec3(0.0012, 0.002, 0.003), vec3(0.014, 0.030, 0.023), lower_air * lower_air)
				+ rooms_light * (window_brightness * vertical_face);
	}
}
