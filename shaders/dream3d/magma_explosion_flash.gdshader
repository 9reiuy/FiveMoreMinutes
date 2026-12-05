shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// Pure geometric asymmetric manga/stylized starburst flash (Reference Frame 2).
// Tight angular core with razor-sharp asymmetric triangular spikes and warm outer fringe bloom.

uniform float age = 0.0;
uniform float flash_duration = 0.095;
uniform float ray_count = 6.0;
uniform float seed_angle = 0.0;
uniform float seed_val = 0.0;
uniform float starburst_amount = 0.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	vec2 p = UV - vec2(0.5);
	float dist = length(p);
	float life = smoothstep(0.0, 0.006, age) * (1.0 - smoothstep(flash_duration * 0.42, flash_duration, age));
	if (life <= 0.01) {
		discard;
	}

	float rays = clamp(ray_count, 5.0, 9.0);
	float ang = atan(p.y, p.x) - seed_angle;
	float sector_f = mod(ang / TAU + 1.0, 1.0) * rays;
	float sid = floor(sector_f);
	float sf = fract(sector_f) - 0.5;

	float h0 = hash11(sid * 3.7 + seed_val * 17.3);
	float h1 = hash11(sid * 9.1 + seed_val * 29.7);
	float dominant = step(0.42, h0);
	float spike_reach = mix(0.24, 0.48, dominant) * (0.86 + 0.14 * h1);
	float spike_angle_offset = (h1 - 0.5) * 0.20;
	float angular_dist = abs(sf - spike_angle_offset) * 2.0;

	// Concave anime star profile: sharp concave valleys between spikes.
	float valley_r = 0.056 + 0.024 * h1;
	float t_ang = clamp(angular_dist / 0.85, 0.0, 1.0);
	float max_r = mix(spike_reach, valley_r, pow(t_ang, 0.42));
	float shape_field = dist / max(max_r, 0.02);

	float core_alpha = 1.0 - smoothstep(0.90, 1.02, shape_field);
	float halo = exp(-max(shape_field - 0.82, 0.0) * 5.5) * 0.48 * smoothstep(0.25, 0.04, dist * 0.42);
	float alpha = clamp(max(core_alpha, halo) * life, 0.0, 1.0);
	if (alpha < 0.015) {
		discard;
	}

	float inner_white = 1.0 - smoothstep(0.70, 0.84, shape_field);
	vec3 rim_col = mix(vec3(3.8, 1.15, 0.14), vec3(2.9, 0.52, 2.7), starburst_amount * 0.55);
	vec3 core_col = vec3(6.4, 6.0, 5.4);

	ALBEDO = mix(rim_col, core_col, inner_white);
	ALPHA = alpha;
}
