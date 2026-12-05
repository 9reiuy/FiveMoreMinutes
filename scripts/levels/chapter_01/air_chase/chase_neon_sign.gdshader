shader_type spatial;
render_mode cull_back, shadows_disabled;

// Used by Procedural Signs 3D neon tubes, marquee bulbs, and 3D channel-letter acrylic fronts.
uniform float glow_power : hint_range(0.1, 8.0) = 3.1;
uniform float anim_speed : hint_range(0.1, 8.0) = 2.6;
uniform float phase_offset = 0.0;
uniform bool is_channel_front = false;
uniform vec4 tint_override = vec4(1.0, 1.0, 1.0, 0.0);

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

vec3 hue_shift(vec3 col, float angle) {
	const vec3 k = vec3(0.57735);
	float c = cos(angle);
	float s = sin(angle);
	return col * c + cross(k, col) * s + k * dot(k, col) * (1.0 - c);
}

void fragment() {
	vec3 base_col = (tint_override.a > 0.5) ? tint_override.rgb : COLOR.rgb;
	float tag = COLOR.a;
	float t = TIME * anim_speed + phase_offset;
	float hum = 0.965 + 0.035 * sin(TIME * 37.0 + phase_offset * 5.1);

	float gain = 1.0;
	if (tag < 0.04 || max(base_col.r, max(base_col.g, base_col.b)) < 0.08) {
		// Burned-out dark smoky glass neon segment (e.g. missing letters in PRO[C]EDURAL)
		gain = 0.0;
	} else if (tag > 0.16 && tag <= 0.56) {
		// 5-step sequential waterfall / radial / horizontal marquee chase
		float step_idx = clamp(floor((tag - 0.16) * 14.2), 0.0, 4.0);
		float cycle = mod(t * 1.15 - step_idx * 0.20, 1.0);
		float active = smoothstep(0.0, 0.06, cycle) * (1.0 - smoothstep(0.45, 0.72, cycle));
		gain = mix(0.16, 1.38, active);
	} else if (tag > 0.56 && tag <= 0.76) {
		// Realistic faulty glass neon sputter
		float tick = floor(TIME * 14.0 + phase_offset * 7.3);
		float r0 = hash11(tick * 1.7 + phase_offset);
		float r1 = hash11(tick * 3.1 + 11.7);
		float brownout = step(0.28, fract(TIME * 0.23 + phase_offset * 0.37));
		gain = mix(0.08, 1.25, step(0.32, r0) * (0.45 + 0.55 * r1)) * mix(0.25, 1.0, brownout);
	} else if (tag > 0.76) {
		// Color-temperature harmonic wave
		float wave = sin(t * 1.4 + UV.x * 2.0);
		base_col = hue_shift(base_col, wave * 0.42);
		gain = 0.88 + 0.24 * (0.5 + 0.5 * wave);
	}

	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	vec3 sat_col = clamp(pow(max(base_col, vec3(0.001)), vec3(1.55)) * 1.15, 0.0, 1.0);
	if (is_channel_front) {
		// Translucent illuminated acrylic front plate inside metal channel wall
		float center_glow = mix(0.88, 1.12, pow(ndotv, 0.75));
		vec3 acrylic = mix(sat_col, vec3(1.0, 0.98, 0.95), 0.08 * center_glow);
		ALBEDO = sat_col * 0.24;
		EMISSION = acrylic * (glow_power * 0.65) * gain * hum * center_glow;
		ROUGHNESS = 0.36;
		SPECULAR = 0.06;
	} else {
		// Realistic cylindrical glass neon plasma core + saturated wall halo
		float core = pow(ndotv, 1.85);
		float active_strength = clamp(gain, 0.0, 1.35);
		vec3 plasma_col = mix(sat_col, vec3(1.0, 0.97, 0.95), core * 0.14 * min(active_strength, 1.0));
		vec3 off_glass = vec3(0.045, 0.048, 0.06) + ((tag < 0.04 || gain < 0.01) ? vec3(0.0) : sat_col * 0.04);
		ALBEDO = mix(off_glass, sat_col * 0.22, clamp(active_strength, 0.0, 1.0));
		EMISSION = plasma_col * glow_power * gain * hum;
		ROUGHNESS = 0.16;
		SPECULAR = 0.65;
	}
}
