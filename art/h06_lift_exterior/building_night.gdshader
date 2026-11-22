shader_type spatial;
#include "res://art/h06_lift_exterior/window_coverage.gdshaderinc"

uniform sampler2DArray city_paint : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray city_grain : filter_nearest_mipmap_anisotropic, repeat_enable;
instance uniform float variation = 0.0;
instance uniform float office = 0.2;
instance uniform float roof_bounce = 0.0;
instance uniform float floor_height = 2.8;
instance uniform float haze_depth = 0.12;
varying vec3 building_metres;
varying vec3 wall_normal;
varying float world_height;

float district_hash(vec2 p) {
	vec3 h = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

void vertex() {
	building_metres = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	wall_normal = NORMAL;
	world_height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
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
	vec2 rooms = vec2(floor(side_m / 3.1), floor(building_metres.y / floor_height));
	float room = district_hash(rooms + vec2(variation, 23.0));
	float bank = district_hash(vec2(floor(rooms.x * 0.32) + variation, rooms.y));
	float occupied = mix(0.24, 1.0, smoothstep(0.14, 0.73, room * 0.25 + bank * 0.75));
	// Leased office floors have continuous ribbon glazing. Small suites share
	// the same lighting circuit, while the mullions still separate the panes.
	vec2 facade = vec2(side_m / 1.85 + variation, building_metres.y / floor_height);
	float ribbon = city_window_coverage(facade.y, 0.52, 0.115);
	float mullions = city_window_coverage(facade.x, 0.5, 0.445);
	float suite = district_hash(vec2(floor(facade.x/3.0),floor(facade.y)+variation));
	float occupancy = smoothstep(0.29,0.90,suite*0.78+room*0.22);
	float row = district_hash(vec2(floor(facade.y),13.0+variation));
	float glazing = ribbon * mullions * occupancy * (0.28+0.72*smoothstep(0.16,0.66,row));
	glazing *= smoothstep(0.40,0.82,office) * (1.0-smoothstep(0.10,0.50,abs(normalize(wall_normal).y)));
	// Groups of offices share a lighting circuit. Long dark runs and the
	// occasional occupied transfer floor break up the repeated strips.
	vec2 block = floor((rooms + vec2(variation, variation * .17)) / vec2(5., 4.));
	float circuit = district_hash(block + vec2(19., 41.));
	float lit_floor = smoothstep(.80, .946, district_hash(vec2(floor(rooms.y / 2.), variation + 43.)));
	float windows_power = mix(.28, 1.24, smoothstep(.20, .76, circuit)) + lit_floor * .95;
	float warm = smoothstep(.83, .99, district_hash(block + vec2(65., 9.)));
	vec3 glow = mix(vec3(.122, .197, .235), vec3(.224, .318, .348), office);
	glow = mix(glow, vec3(.47, .275, .138), warm);
	float lower_air = 1.0 - smoothstep(-55.0, 48.0, world_height);
	vec3 bounce = vec3(0.0027, 0.0044, 0.005) + steel * vec3(0.008, 0.014, 0.014);
	EMISSION = bounce * occlusion + haze_depth * mix(vec3(0.0012, 0.002, 0.003), vec3(0.014, 0.030, 0.023), lower_air * lower_air)
			+ glow * windows_power * (paint.a * paint.a * occupied * mix(.72, .39, office) + glazing);
	float roof = smoothstep(0.55, 0.90, normalize(wall_normal).y);
	EMISSION += roof * roof_bounce * occlusion * (0.19 + 0.81 * tone) * vec3(0.16, 0.185, 0.193);
}
