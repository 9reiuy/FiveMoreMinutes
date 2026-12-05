shader_type sky;

// The inversion is lit from within the city. Above it the cloud deck turns steel blue.
float hash_point(vec2 p) {
	vec3 h = fract(p.xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float sky_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 t = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash_point(cell), hash_point(cell + vec2(1,0)), t.x),
			mix(hash_point(cell + vec2(0,1)), hash_point(cell + 1.), t.x), t.y);
}

void sky() {
	vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z), EYEDIR.y);
	// Two-layer slow-drifting low overcast night cloud deck bathed in multi-zone megacity light pollution:
	// Left Arcology = glacial cyan | Center-Left = furnace amber | Center Core = rose-magenta/violet
	// Right Title Pocket = moody deep emerald-teal & restrained crimson-rust (clean readable backdrop for Title!).
	vec2 drift_a = vec2(TIME * 0.0065, TIME * 0.0012);
	vec2 drift_b = vec2(-TIME * 0.0042, TIME * 0.0020);
	float cloud_lo = .52 * sky_noise(uv * vec2(3.6, 11.5) + vec2(1.7, 2.0) + drift_a)
			+ .32 * sky_noise(uv * vec2(8.5, 25.0) - 1.8 + drift_b)
			+ .16 * sky_noise(uv * vec2(19.0, 48.0) + drift_a * 1.6);
	float cloud_hi = .60 * sky_noise(uv * vec2(5.5, 16.0) + vec2(4.2, 7.1) + drift_b * 0.7)
			+ .40 * sky_noise(uv * vec2(13.0, 34.0) - vec2(2.3, 1.4) + drift_a);
	float folds = mix(cloud_lo, cloud_hi, smoothstep(0.06, 0.28, uv.y));
	float height = uv.y + (folds - 0.5) * 0.135;
	float horizon = 1.0 - smoothstep(-0.10, 0.32, height);
	float mid_deck = smoothstep(-0.04, 0.10, uv.y) * (1.0 - smoothstep(0.16, 0.42, uv.y));

	// Unified 65/25/10 theatrical film light-pollution sky:
	// 65% cohesive nocturnal steel-blue/slate-cyan overcast | 25% warm dusty sodium-amber horizon smog
	// 10% ultra-subtle dusty rose-violet undertone strictly behind the center signal district (zero rainbow!)
	float west_arcology = exp(-9.0 * pow(uv.x - 0.08, 2.0) - 24.0 * pow(height - 0.070, 2.0));
	float canyon_amber = exp(-9.5 * pow(uv.x - 0.30, 2.0) - 34.0 * pow(height - 0.008, 2.0));
	float center_rose = exp(-12.0 * pow(uv.x - 0.48, 2.0) - 36.0 * pow(height - 0.032, 2.0));
	float right_steel = exp(-8.5 * pow(uv.x - 0.78, 2.0) - 30.0 * pow(height - 0.015, 2.0));

	// Deep nocturnal obsidian-navy zenith transitioning into cohesive smoky blue-slate overcast
	vec3 vault = mix(vec3(0.0016, 0.0034, 0.0072), vec3(0.020, 0.034, 0.050), horizon);
	float cloud_underlit = smoothstep(0.32, 0.78, cloud_lo) * (0.52 + 0.48 * horizon) * mid_deck;
	vec3 cloud_tint = mix(vec3(0.024, 0.054, 0.078), vec3(0.038, 0.036, 0.052), smoothstep(0.22, 0.52, uv.x));
	cloud_tint = mix(cloud_tint, vec3(0.016, 0.032, 0.048), smoothstep(0.56, 0.85, uv.x));
	vec3 smog_bounce = cloud_tint * cloud_underlit * 1.10
			+ vec3(0.042, 0.024, 0.014) * smoothstep(0.40, 0.82, cloud_hi) * canyon_amber * 0.85;

	// Soft glowing searchlight & pyramid-beacon pools on the left/center overcast ceiling (right stays clean for Title)
	float cloud_spot_a = exp(-28.0 * pow(uv.x - 0.44, 2.0) - 105.0 * pow(uv.y - 0.21, 2.0)) * (0.55 + 0.65 * cloud_lo);
	float cloud_spot_b = exp(-24.0 * pow(uv.x - 0.10, 2.0) - 92.0 * pow(uv.y - 0.24, 2.0)) * (0.55 + 0.65 * cloud_hi);
	vec3 cloud_pools = vec3(0.038, 0.058, 0.082) * cloud_spot_a + vec3(0.032, 0.068, 0.092) * cloud_spot_b;

	float channels = 0.78 + 0.36 * sky_noise(uv * vec2(11.0, 5.0) + 6.3 + drift_a * 0.5);
	float star_cell = hash_point(floor(uv * vec2(260.0, 260.0)));
	float grain_speck = smoothstep(0.9965, 0.9998, star_cell) * smoothstep(0.14, 0.32, uv.y) * (1.0 - cloud_underlit) * 0.014;

	COLOR = vault * (0.72 + 0.54 * folds) + smog_bounce + cloud_pools
			+ west_arcology * channels * vec3(0.026, 0.062, 0.088)
			+ canyon_amber * channels * vec3(0.064, 0.034, 0.016)
			+ center_rose * channels * vec3(0.032, 0.018, 0.034)
			+ right_steel * vec3(0.018, 0.036, 0.052)
			+ vec3(0.58, 0.78, 0.92) * grain_speck;
}
