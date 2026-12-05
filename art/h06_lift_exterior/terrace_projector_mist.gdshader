shader_type fog;

void fog() {
	float distance = 1.0 - UVW.y;
	vec2 offset = UVW.xz * 2.0 - 1.0;
	vec2 spread = mix(vec2(0.24, 0.21), vec2(0.93, 0.76), distance);
	float penumbra = 1.0 - smoothstep(0.08, 1.0, length(offset / spread));
	float throw = smoothstep(0.015, 0.12, distance) * (1.0 - smoothstep(0.45, 1.0, distance));
	float illuminated_air = penumbra * throw;
	DENSITY = 0.030 * illuminated_air;
	ALBEDO = vec3(0.74, 0.88, 0.96);
	// The visible lens is the source. Keep its optical spill inside its
	// narrow volume so it does not overexpose adjacent street fog banks.
	EMISSION = vec3(0.024, 0.055, 0.075) * illuminated_air;
}
