shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// Stylized hierarchical Voronoi shattered-slab fracture + beveled charred rock trench
// + warm magma core + smooth scorch that vanishes cleanly with the extinguishing flames.

uniform float age = 0.0;
uniform float heat_duration = 0.46;
uniform float crack_duration = 0.78;
uniform float cell_scale = 6.4;
uniform float crack_width = 0.0085;
uniform float crater_radius = 0.34;
uniform vec2 radial_bias = vec2(0.0);
uniform float seed_angle = 0.0;
uniform float slab_seed = 0.0;
uniform float starburst_tint = 0.0;

vec2 hash22_int(ivec2 p) {
	uvec2 q = uvec2(p + ivec2(32768, 32768));
	q = q * uvec2(1597334677U, 3812015801U);
	uvec2 n = uvec2(q.x ^ q.y) * uvec2(1597334677U, 3812015801U);
	n ^= (n >> uvec2(15U));
	n *= uvec2(2246822519U, 3266489917U);
	n ^= (n >> uvec2(13U));
	return vec2(n) * (1.0 / 4294967295.0);
}

float hash21_int(ivec2 p) {
	return hash22_int(p).x;
}

float value_noise(vec2 p) {
	vec2 pf = floor(p);
	vec2 f = p - pf;
	ivec2 i = ivec2(pf);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21_int(i);
	float b = hash21_int(i + ivec2(1, 0));
	float c = hash21_int(i + ivec2(0, 1));
	float d = hash21_int(i + ivec2(1, 1));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

vec2 rotate2d(vec2 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(v.x * c - v.y * s, v.x * s + v.y * c);
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	vec2 p = centered - radial_bias * 0.05;
	float bias_len = length(radial_bias);
	if (bias_len > 0.001) {
		vec2 bdir = radial_bias / bias_len;
		float along = dot(p, bdir);
		p -= bdir * (along * clamp(bias_len, 0.0, 1.0) * 0.16);
	}
	float dist = length(p);
	vec2 p_rot = rotate2d(p, seed_angle);

	// 1. Hierarchical shatter gradient (strictly monotonic Jacobian -> zero folding loops).
	vec2 p_scaled = p_rot * mix(1.38, 0.84, smoothstep(0.0, 0.36, dist));
	vec2 warp_seed = vec2(slab_seed * 3.17, slab_seed * 7.41);
	vec2 w_mid = vec2(
		value_noise(p_rot * 4.4 + warp_seed) - 0.5,
		value_noise(p_rot * 4.4 + warp_seed + vec2(17.3, 9.2)) - 0.5
	);
	float ridge_x = abs(value_noise(p_rot * 13.5 + warp_seed * 1.9) * 2.0 - 1.0) - 0.5;
	float ridge_y = abs(value_noise(p_rot * 13.5 + warp_seed * 1.9 + vec2(5.1, 23.7)) * 2.0 - 1.0) - 0.5;
	float micro_x = abs(value_noise(p_rot * 26.0 + warp_seed * 2.7) * 2.0 - 1.0) - 0.5;
	float micro_y = abs(value_noise(p_rot * 26.0 + warp_seed * 2.7 + vec2(11.3, 3.7)) * 2.0 - 1.0) - 0.5;
	vec2 pw = p_scaled + w_mid * 0.036 + vec2(ridge_x, ridge_y) * 0.009 + vec2(micro_x, micro_y) * 0.0035;

	float sc = max(cell_scale, 3.2);
	vec2 x = pw * sc;
	vec2 nf = floor(x);
	vec2 f = x - nf;
	ivec2 n_cell = ivec2(nf);
	ivec2 iseed = ivec2(int(round(slab_seed * 97.0)), int(round(slab_seed * 53.0)) + 41);

	ivec2 best_mg = ivec2(0);
	ivec2 best_id = ivec2(0);
	vec2 mr = vec2(0.0);
	float md = 8.0;

	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 g_i = ivec2(i, j);
			ivec2 id1 = n_cell + g_i;
			vec2 o = vec2(0.12) + 0.76 * hash22_int(id1 + iseed);
			vec2 r = vec2(g_i) + o - f;
			float d2 = dot(r, r);
			if (d2 < md) {
				md = d2;
				best_mg = g_i;
				best_id = id1;
				mr = r;
			}
		}
	}

	float ang = atan(p_rot.y, p_rot.x);
	float reach = crater_radius * (0.76 + 0.34 * value_noise(vec2(cos(ang) * 2.3 + slab_seed * 1.7, sin(ang) * 2.3 + slab_seed * 2.9)));

	// 2. Smooth per-wall evaluation across 5x5 neighborhood: eliminates all sector/junction wedges.
	float d_edge1 = 8.0;
	float d_edge2 = 8.0;
	float crack_core = 0.0;
	float crack_line = 0.0;
	float groove_mask = 0.0;
	float bevel_lit = 0.0;
	float seam_halo_raw = 0.0;
	vec2 light_dir = normalize(vec2(-0.6, -0.8));

	for (int j = -2; j <= 2; j++) {
		for (int i = -2; i <= 2; i++) {
			ivec2 g2_i = best_mg + ivec2(i, j);
			ivec2 id2 = n_cell + g2_i;
			vec2 o2 = vec2(0.12) + 0.76 * hash22_int(id2 + iseed);
			vec2 r2 = vec2(g2_i) + o2 - f;
			vec2 diff = r2 - mr;
			float diff_len2 = dot(diff, diff);
			if (diff_len2 > 0.00001) {
				vec2 nrm = diff * inversesqrt(diff_len2);
				float d_wall = dot(0.5 * (mr + r2), nrm);
				if (d_wall < d_edge1) {
					d_edge2 = d_edge1;
					d_edge1 = d_wall;
				} else if (d_wall < d_edge2) {
					d_edge2 = d_wall;
				}

				ivec2 lo_id = min(best_id, id2);
				ivec2 hi_id = max(best_id, id2);
				float edge_hash = hash21_int(lo_id * 31 + hi_id * 17 + iseed);
				bool is_primary = edge_hash > 0.30;
				float edge_reach = reach * (is_primary ? 1.12 : 0.76);
				float radial_taper_i = pow(clamp(1.0 - dist / max(edge_reach, 0.12), 0.0, 1.0), 0.72);
				float imp_w = is_primary ? 1.0 : 0.52;
				float d_uv_i = max(d_wall, 0.0) / sc;
				float wi = crack_width * imp_w
					* mix(1.42, 0.40, smoothstep(0.02, max(edge_reach, 0.14), dist))
					* clamp(radial_taper_i * 1.35, 0.0, 1.0);
				float tip_gate_i = smoothstep(0.02, 0.18, radial_taper_i);

				float c_core = (1.0 - smoothstep(0.0, max(wi * 0.55, 0.0003), d_uv_i)) * tip_gate_i;
				float c_line = (1.0 - smoothstep(wi * 0.25, max(wi * 1.15, 0.0007), d_uv_i)) * tip_gate_i;
				float c_groove = (1.0 - smoothstep(wi * 1.25, max(wi * 2.25, 0.0014), d_uv_i)) * tip_gate_i;
				float lip_i = smoothstep(wi * 1.25, wi * 1.80, d_uv_i)
					* (1.0 - smoothstep(wi * 1.80, max(wi * 2.65, 0.0018), d_uv_i)) * tip_gate_i;
				float dir_i = smoothstep(0.15, 0.75, dot(nrm, light_dir));
				float halo_i = exp(-d_uv_i / max(wi * 3.6, 0.003)) * tip_gate_i;

				crack_core = max(crack_core, c_core);
				crack_line = max(crack_line, c_line);
				groove_mask = max(groove_mask, c_groove);
				bevel_lit = max(bevel_lit, lip_i * dir_i);
				seam_halo_raw = max(seam_halo_raw, halo_i);
			}
		}
	}

	float junction = exp(-max(d_edge2 - d_edge1, 0.0) * 8.5) * exp(-max(d_edge1, 0.0) * 4.5);
	crack_core = clamp(crack_core + junction * 0.45 * crack_core, 0.0, 1.0);

	// 3. Synchronized lifecycle: cracks retract & scorch fades out cleanly as flames extinguish.
	float magma_noise = value_noise(p_rot * 16.0 + vec2(slab_seed * 4.1, -age * 1.4));
	float burn_noise = value_noise(p_rot * 7.5 + vec2(slab_seed * 2.3, slab_seed * 6.7));

	float crack_open = smoothstep(0.055, 0.140, age - dist * 0.10);
	float overall_fade = smoothstep(0.01, 0.04, age) * (1.0 - smoothstep(crack_duration * 0.62, crack_duration, age));
	float crack_dissolve = 1.0 - smoothstep(crack_duration * 0.48, crack_duration * 0.96, age + dist * 0.55 - magma_noise * 0.09);
	float crack_life = crack_open * crack_dissolve * overall_fade;

	float cool_wave = smoothstep(heat_duration * 0.32, crack_duration * 0.88, age + dist * 0.48 - magma_noise * 0.10);
	float glow_env = (1.0 - cool_wave) * smoothstep(0.055, 0.125, age);

	// 4. 4-layer physical cross-section: soft scorch -> beveled slab rim -> charred trench -> magma core.
	float scorch_shape = pow(1.0 - smoothstep(0.01, reach * 1.04, dist), 1.45) * mix(0.68, 1.0, burn_noise);
	float pit_scorch = pow(1.0 - smoothstep(0.0, 0.18, dist), 1.8) * 0.55;
	float scorch_alpha = clamp(scorch_shape * 0.48 + pit_scorch * mix(0.65, 1.0, burn_noise), 0.0, 0.72) * crack_open * overall_fade;

	float temp = clamp(crack_core * (0.65 + 0.40 * magma_noise + 0.35 * junction), 0.0, 1.35);
	vec3 magma_red = vec3(2.8, 0.40, 0.03);
	vec3 magma_gold = vec3(4.6, 1.85, 0.22);
	vec3 magma_white = vec3(6.8, 4.9, 1.85);
	vec3 hot_col = mix(magma_red, magma_gold, smoothstep(0.18, 0.62, temp));
	hot_col = mix(hot_col, magma_white, smoothstep(0.68, 1.08, temp));

	vec3 charred_trench_col = vec3(0.010, 0.008, 0.009);
	vec3 bevel_col = mix(vec3(0.18, 0.14, 0.13), vec3(1.15, 0.42, 0.10), glow_env);
	vec3 scorch_col = mix(vec3(0.024, 0.019, 0.020), vec3(0.18, 0.055, 0.015), glow_env * scorch_shape);

	float seam_halo = seam_halo_raw * glow_env * crack_life;
	float ground_glow = exp(-pow((age - 0.095) / 0.068, 2.0)) * pow(1.0 - smoothstep(0.02, 0.44, dist), 1.45) * overall_fade;
	vec3 ring_rgb = mix(vec3(1.95, 0.82, 0.18), vec3(1.85, 0.76, 1.20), starburst_tint * 0.25);

	float groove_a = groove_mask * crack_life * 0.94;
	float core_a = crack_line * crack_life;
	float bevel_a = bevel_lit * (0.28 + 0.72 * glow_env) * crack_life * 0.45;

	vec3 col = scorch_col;
	col = mix(col, bevel_col, clamp(bevel_lit * (0.28 + 0.72 * glow_env) * crack_life * 0.68, 0.0, 1.0));
	col = mix(col, charred_trench_col, clamp(groove_mask * 0.95, 0.0, 1.0));
	col = mix(col, mix(charred_trench_col, hot_col, clamp(glow_env * (0.45 + 0.65 * magma_noise), 0.0, 1.0)), smoothstep(0.05, 0.65, crack_line));
	col += vec3(1.85, 0.48, 0.06) * seam_halo * 0.36;
	col += ring_rgb * ground_glow * 1.45;

	float base_a = clamp(max(scorch_alpha, max(groove_a, max(core_a, max(bevel_a, seam_halo * 0.42)))), 0.0, 1.0);
	ALPHA = clamp(max(base_a, ground_glow * 0.72), 0.0, 1.0);
	if (ALPHA < 0.010) {
		discard;
	}
	ALBEDO = col;
}
