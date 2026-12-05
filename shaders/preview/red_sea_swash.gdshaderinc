// Metres east of the surveyed still-water line. The same pulse reaches the
// water surface and the bed, including where the moving skin crosses y = 0.
float swash_phase(float z, float at) {
	return at * .132 + .009 * z + .095 * sin(.161 * z) + .049 * sin(.39 * z + .46);
}

float swash_peak(float z, float wave) {
	return 3.05 + .82 * sin(wave * 2.29 + z * .048)
			+ .46 * sin(wave * .89 - .16 * z) + .25 * cos(z * .52);
}

float swash_reach(float z, float wave, float phase) {
	float rise = smoothstep(.025, .42, phase);
	float drain = smoothstep(.42, .985, phase);
	return mix(-2.25, swash_peak(z,wave), rise * (1.0 - drain));
}

// A bright leading edge is tied to the incoming pulse. Retiring water
// leaves broken, thinning bubbles at the same places on the shore.
float swash_incoming(float phase) {
	return smoothstep(.02,.135,phase) * (1.0-smoothstep(.33,.42,phase));
}

float swash_residue(float phase) {
	return smoothstep(.34,.49,phase) * (1.0-smoothstep(.49,.94,phase));
}

// Path-dependent water content: the previous two high washes still leave
// a damp lip when a smaller wave has already retreated.
float swash_damp(float cross_shore, float z, float cycle, float front) {
	float wave = floor(cycle);
	float phase = fract(cycle);
	float damp = 1.0 - smoothstep(front-.20,front+.20,cross_shore);
	if (phase > .42) {
		float last_high = swash_peak(z,wave);
		damp = max(damp,(1.0-smoothstep(last_high-.30,last_high+.20,cross_shore)) * exp(-1.22*(phase-.42)));
	}
	for (int n = 1; n <= 2; n++) {
		float previous = swash_peak(z,wave-float(n));
		float retained = exp(-1.22*(phase+float(n)-.42));
		damp = max(damp,retained*(1.0-smoothstep(previous-.38,previous+.24,cross_shore)));
	}
	return damp;
}
