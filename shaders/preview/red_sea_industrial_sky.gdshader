shader_type sky;
render_mode use_half_res_pass;

uniform float seconds = 0.0;
uniform float clear_sky : hint_range(0.0, 1.0) = 1.0;
uniform sampler3D cloud_noise : repeat_enable, filter_linear;
uniform sampler2D cloud_relief : repeat_enable, filter_linear_mipmap;

vec3 linear_palette(vec3 rgb) {
	rgb /= 255.0;
	return mix(rgb / 12.92, pow((rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), rgb));
}

// Integrate through the ceiling over the sea. Positive X faces the harbor;
// the bank nearest the open water sits lower than the bank over the towers.
vec3 storm_ceiling(vec3 ray) {
	float toward_harbor = smoothstep(-0.70, 0.06, ray.x);
	float elevation = max(ray.y, 0.0);
	float low_haze = exp(-elevation * 3.1);
	float opening_x = (ray.x + 0.30) * 4.8;
	float haze_opening = exp(-opening_x * opening_x);
	vec3 air_horizon = mix(vec3(12.0, 30.0, 52.0), vec3(19.0, 41.0, 64.0), toward_harbor)
		+ haze_opening * vec3(5.0, 9.0, 13.0);
	vec3 air_aloft = mix(vec3(5.0, 14.0, 29.0), vec3(10.0, 22.0, 44.0), toward_harbor);
	vec2 port_offset = (ray.xy - vec2(0.055, 0.19)) * vec2(4.0, 5.3);
	float port_light = exp(-dot(port_offset, port_offset));
	vec3 air = linear_palette(mix(air_aloft, air_horizon, low_haze) + port_light * vec3(2.0, 4.0, 6.0));
	if (ray.y < -0.04) {
		return air;
	}

	// Measured cloud illumination from the existing CC0 Kloppenheim HDR.
	// Both readings are scalar; the night palette and silhouettes come from this volume.
	vec2 weather_uv = vec2(0.563 + atan(ray.x, -ray.z) * 0.265,
		clamp(0.465 - asin(clamp(ray.y, -1.0, 1.0)) * 0.72, 0.02, 0.49));
	weather_uv.x += seconds * 0.00008;
	float close_light = textureLod(cloud_relief, weather_uv, 0.7).g;
	float broad_light = max(textureLod(cloud_relief, weather_uv, 4.5).g, 0.01);
	float harbor_view = 1.0 - smoothstep(0.5, 0.95, ray.z);
	float texture_relief = clamp(log2(max(close_light, 0.01) / broad_light), -1.1, 1.1) * harbor_view;
	float weather_light = clamp(log2(broad_light / 0.355), -0.7, 0.7) * harbor_view;
	vec3 drift = vec3(seconds * 0.0015, 0.0, -seconds * 0.0009);
	vec3 core = linear_palette(vec3(2.0, 7.0, 16.0));
	vec3 flank = linear_palette(vec3(13.0, 28.0, 48.0));
	vec3 radiance = vec3(0.0);
	float transmission = 1.0;
	for (int i = 0; i < 12; i++) {
		float range = 0.52 + float(i) * 0.285;
		vec3 p = ray * range;
		vec3 uv = p * vec3(0.44, 1.10, 0.54) + vec3(0.16, 0.44, 0.31) + drift;
		float billow = textureLod(cloud_noise, uv, 0.0).r;
		float detail = textureLod(cloud_noise, uv * 2.89 + vec3(0.33, 0.72, 0.19), 0.0).r;
		float erosion = (billow - 0.5) * 0.38 + (detail - 0.5) * 0.071;
		float base = 0.068 + range * (mix(0.069, 0.224, smoothstep(-0.79, 0.01, ray.x))
			+ weather_light * 0.028 + texture_relief * 0.036);
		float depth = p.y - base + erosion;
		float local_density = smoothstep(-0.077, 0.185, depth)
			* smoothstep(0.16, 0.63, billow * 0.78 + detail * 0.22);
		float wisp = textureLod(cloud_noise, uv * vec3(1.72, 2.91, 1.3) + vec3(0.39, 0.12, 0.53), 0.0).r;
		float low_depth = p.y - (0.042 + range * mix(0.040, 0.159, toward_harbor))
			+ (billow - 0.5) * 0.16 + (wisp - 0.5) * 0.09;
		float scud = (1.0 - smoothstep(0.013, 0.125, abs(low_depth)))
			* smoothstep(0.41, 0.74, wisp * 0.65 + detail * 0.35);
		float absorb = 1.0 - exp(-(local_density + scud * 0.13 * smoothstep(0.025, 0.11, elevation)) * 1.16);
		// The broad open sky lights thin edges and projecting lobes from the port.
		float light_density = textureLod(cloud_noise, uv + vec3(0.072, 0.035, -0.030), 0.0).r;
		float open_water_base = (1.0 - toward_harbor) * smoothstep(0.06, 0.13, elevation)
			* (1.0 - smoothstep(0.18, 0.26, elevation));
		float relief = clamp(0.13 + 0.33 * texture_relief + 0.16 * weather_light
				+ 0.96 * (billow - light_density) + 0.35 * toward_harbor - 0.13 * open_water_base
				+ (1.0 - toward_harbor) * (-0.29 * smoothstep(0.15, 0.25, elevation) + 0.08 * smoothstep(0.29, 0.43, elevation))
				+ 0.28 * (1.0 - smoothstep(-0.04, 0.18, depth)), 0.0, 1.0);
		vec3 cloud_light = mix(core, flank, relief);
		radiance += transmission * absorb * cloud_light;
		transmission *= 1.0 - absorb;
	}
	// Bustling coastal metropolis light pollution rising strictly from behind the tall central/right seawall
	// (keeps left breakwater headland & open Red Sea sky dark ominous midnight!).
	float harbor_side = smoothstep(0.32, 0.85, -ray.z);
	float behind_city = smoothstep(-0.08, 0.16, ray.x);
	vec2 city_cool_uv = (ray.xy - vec2(0.22, 0.140)) * vec2(2.45, 2.85);
	float city_cool = harbor_side * behind_city * exp(-dot(city_cool_uv, city_cool_uv))
		* smoothstep(-0.04, 0.07, ray.y);
	vec2 city_warm_uv = (ray.xy - vec2(0.26, 0.095)) * vec2(2.70, 4.1);
	float city_warm = harbor_side * behind_city * exp(-dot(city_warm_uv, city_warm_uv))
		* smoothstep(-0.02, 0.06, ray.y);
	vec2 city_rose_uv = (ray.xy - vec2(0.32, 0.145)) * vec2(4.4, 5.0);
	float city_rose = harbor_side * behind_city * exp(-dot(city_rose_uv, city_rose_uv))
		* smoothstep(-0.02, 0.07, ray.y);
	vec3 cloud_bounce = linear_palette(vec3(50., 88., 122.)) * city_cool * 1.72
		+ linear_palette(vec3(165., 102., 52.)) * city_warm * 1.62
		+ linear_palette(vec3(90., 48., 64.)) * city_rose * 0.20;
	radiance += cloud_bounce * (0.36 + 0.64 * (1.0 - transmission));
	vec2 opening = (ray.xy - vec2(-0.25, 0.136)) * vec2(4.8, 13.9);
	vec3 scattered = mix(radiance + transmission * air, linear_palette(vec3(30.0, 50.0, 72.0)),
		0.15 * exp(-dot(opening, opening)));
	// Low horizon light-pollution glow band hugging strictly behind the central/right seawall
	float wall_glow_band = harbor_side * smoothstep(-0.06, 0.24, ray.x) * exp(-max(ray.y - 0.02, 0.0) * 9.5);
	scattered += (linear_palette(vec3(40., 72., 98.)) * 0.90 + linear_palette(vec3(136., 78., 40.)) * 0.74) * wall_glow_band;
	// At grazing angles the thin wind-sheared banks remain discernible below the main cloud mass.
	float mist_bank = textureLod(cloud_noise, ray * vec3(1.43, 7.2, 1.03) + vec3(0.35, 0.19, 0.75)
		+ drift * 0.37, 0.0).r;
	float near_horizon = smoothstep(0.002, 0.038, elevation) * (1.0 - smoothstep(0.13, 0.21, elevation));
	return scattered * exp2((texture_relief * (0.07 + 0.09 * (1.0 - transmission)) + weather_light * 0.09)
		* smoothstep(0.02, 0.12, elevation) + (mist_bank - 0.49) * 1.30 * near_horizon);
}

void sky() {
	vec3 ray = normalize(EYEDIR);
	if (AT_CUBEMAP_PASS) {
		// Stormy gunmetal steel-slate sky radiance for natural wet concrete, steel & puddle reflections.
		COLOR = mix(vec3(0.068, 0.092, 0.122), vec3(0.018, 0.028, 0.042),
			smoothstep(0.0, 0.42, ray.y)) * mix(0.74, 1.0, clear_sky);
	} else if (AT_HALF_RES_PASS) {
		COLOR = storm_ceiling(ray) * mix(0.72, 1.0, clear_sky);
	} else {
		COLOR = HALF_RES_COLOR.rgb;
	}
}
