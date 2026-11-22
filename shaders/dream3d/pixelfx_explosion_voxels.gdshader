shader_type spatial;
render_mode unshaded, shadows_disabled;

// PixelFX core/sim.js fire and smoke ramps, stored in sRGB.
const vec3 FIRE[9] = vec3[](
	vec3(255.0, 255.0, 255.0), vec3(255.0, 243.0, 166.0), vec3(255.0, 226.0, 107.0),
	vec3(255.0, 194.0, 61.0), vec3(255.0, 138.0, 42.0), vec3(242.0, 86.0, 29.0),
	vec3(201.0, 40.0, 31.0), vec3(138.0, 31.0, 23.0), vec3(74.0, 23.0, 18.0)
);
const vec3 SMOKE[5] = vec3[](
	vec3(123.0, 111.0, 114.0), vec3(93.0, 86.0, 96.0), vec3(67.0, 61.0, 72.0),
	vec3(43.0, 38.0, 48.0), vec3(26.0, 23.0, 30.0)
);

// x: cooling age (1+ means smoke), y: seed, z: erosion, w: spark flag.
varying flat vec4 flight;
varying vec3 puff_normal;

void vertex() {
	flight = INSTANCE_CUSTOM;
	puff_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

vec3 ink(vec3 srgb) {
	return pow(srgb / 255.0, vec3(2.2));
}

void fragment() {
	if (flight.w > 0.5) {
		int tone = min(7, int(floor(1.5 + 6.0 * flight.x + flight.y)));
		ALBEDO = ink(FIRE[tone]) * mix(3.1, 1.0, flight.x);
		ALBEDO += vec3(5.4, 1.7, 0.23) * (1.0 - smoothstep(1.0, 3.6, float(tone)));
	} else {
		float voxel = COLOR.r;
		// Neighbouring cells peel off together as the smoke thins.
		if (clamp(COLOR.g + (voxel - 0.5) * 0.065, 0.02, 0.98) < flight.z) {
			discard;
		}
		float key = dot(normalize(puff_normal), normalize(vec3(-0.48, 0.82, 0.31)));
		float band = step(-0.32, key) + step(0.30, key);
		float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		float smoke_front = mix(0.90, 0.48, facing) + 0.08 * (flight.y - 0.5) + 0.04 * (voxel - 0.5);
		if (flight.x < smoke_front) {
			// The lobes darken inside first. A few exposed facets keep burning on their rims.
			float interior = smoothstep(0.17, 0.80, facing) * smoothstep(0.025, 0.34, flight.x);
			float cooling = 3.6 * flight.x + 3.8 * interior + (2.0 - band) * 0.56;
			int tone = int(clamp(floor(cooling + 0.40 * flight.y), 0.0, 8.0));
			ALBEDO = ink(FIRE[tone]) * mix(1.38, 1.04, smoothstep(0.08, 0.68, flight.x));
			ALBEDO += vec3(9.0, 3.3, 0.6) * (1.0 - smoothstep(1.0, 4.0, float(tone)));
		} else {
			float smoke_age = max(0.0, flight.x - 1.0);
			int tone = int(clamp(floor(1.85 - 1.50 * key + facing * 0.38 + flight.y * 0.35 + smoke_age * 0.68), 0.0, 4.0));
			float ash = dot(SMOKE[tone], vec3(0.299, 0.587, 0.114));
			ALBEDO = ink(ash * vec3(1.03, 0.98, 0.95));
		}
	}
}
