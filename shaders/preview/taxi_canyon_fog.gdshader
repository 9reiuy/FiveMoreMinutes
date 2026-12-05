shader_type fog;

uniform float concentration;
uniform vec3 scattering : source_color = vec3(1.0);
uniform vec3 glow : source_color = vec3(0.0);
uniform vec3 feather = vec3(0.08, 0.28, 0.23);
uniform float drift_strength : hint_range(0.0, 1.0) = 0.0;
uniform float wind = 1.0;
uniform vec2 city_loop = vec2(0.0);
uniform float world_repeat_z = 0.0;

float lattice_value(vec3 cell) {
	vec3 p = fract(cell * vec3(0.1031, 0.11369, 0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float air_noise(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float low_near = mix(lattice_value(cell), lattice_value(cell + vec3(1, 0, 0)), f.x);
	float high_near = mix(lattice_value(cell + vec3(0, 1, 0)), lattice_value(cell + vec3(1, 1, 0)), f.x);
	float low_far = mix(lattice_value(cell + vec3(0, 0, 1)), lattice_value(cell + vec3(1, 0, 1)), f.x);
	float high_far = mix(lattice_value(cell + vec3(0, 1, 1)), lattice_value(cell + vec3(1, 1, 1)), f.x);
	return mix(mix(low_near, high_near, f.y), mix(low_far, high_far, f.y), f.z);
}

void fog() {
	vec2 sides = smoothstep(vec2(0.0), feather.xz, min(UVW.xz, 1.0 - UVW.xz));
	float base = smoothstep(0.0, feather.y, UVW.y);
	float top = 1.0 - smoothstep(1.0 - feather.y, 1.0, UVW.y);
	float density_mask = base * top * mix(1.0, 0.65, UVW.y);
	float drift_weight = drift_strength;
	if (city_loop.y > 0.0) {
		float lap_x = mod(WORLD_POSITION.x - city_loop.x, city_loop.y);
		float from_join = min(lap_x, city_loop.y - lap_x);
		drift_weight *= smoothstep(22.0, 58.0, from_join);
	}
	if (drift_weight > 0.0) {
		// Broad, low-contrast variations drift along the canyon.
		float cycle = TIME * TAU / 3600.0;
		vec3 drift = vec3(186.0, 0.0, -41.0) * sin(cycle) * wind;
		vec3 sample_position = WORLD_POSITION;
		if (world_repeat_z > 0.0) {
			sample_position.z = mod(sample_position.z, world_repeat_z);
			float from_join = min(sample_position.z, world_repeat_z - sample_position.z);
			drift_weight *= smoothstep(9.0, 29.0, from_join);
		}
		vec3 p = (sample_position - drift) * vec3(0.059, 0.17, 0.151);
		float current = air_noise(p);
		float ripples = air_noise(p * vec3(2.06, 1.74, 1.62) + vec3(5.3, 3.1, 7.7));
		float variation = 0.61 + 0.78 * mix(current, ripples, 0.32);
		density_mask *= mix(1.0, variation, drift_weight);
	}
	DENSITY = concentration * sides.x * sides.y * density_mask;
	ALBEDO = scattering;
	EMISSION = glow;
}
