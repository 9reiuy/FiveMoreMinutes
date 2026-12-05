shader_type canvas_item;
render_mode unshaded;

// Style 5A — Brutalist Chamfered Hazard Twin-Blade (SDF Anti-Aliased)
// Asymmetric dog-eared pitch-black industrial armor chassis leaning sharply toward the player:
// - Left crimson blade = Health (always unobstructed + damage white trail + low-HP pulse)
// - Right 8 skewed blade cells = Time-Stop & Dodge-Roll reserve (electric cyan + kill-gain white flash)
// - Above HP ceiling = scrolling diagonal red-black industrial hazard stripes (FREEZES on Time-Stop!)
// - Razor white ceiling slash + crisp Arknights-style corner tactical brackets

uniform vec2 canvas_size = vec2(26.0, 44.0);
uniform float bar_half_height = 16.0;
uniform float bar_slant = 2.2;

uniform float capacity = 1.0;
uniform float hp_trail = 1.0;
uniform float reserve_filled = 1.0;
uniform float reserve_target = 1.0;
uniform float blue_alpha = 0.0;
uniform float meter_alpha = 1.0;
uniform float draining = 0.0;
uniform float pulse_time = 0.0;
uniform float hazard_phase = 0.0;

uniform vec4 frame_color : source_color = vec4(0.024, 0.031, 0.051, 0.96);
uniform vec4 cavity_color : source_color = vec4(0.078, 0.063, 0.090, 0.92);
uniform vec4 health_color : source_color = vec4(0.922, 0.188, 0.282, 1.0);
uniform vec4 health_hi_color : source_color = vec4(1.0, 0.392, 0.471, 1.0);
uniform vec4 trail_color : source_color = vec4(1.0, 0.945, 0.955, 0.88);
uniform vec4 reserve_color : source_color = vec4(0.361, 0.847, 1.0, 1.0);
uniform vec4 reserve_active_color : source_color = vec4(0.729, 0.961, 1.0, 1.0);
uniform vec4 reserve_dim_color : source_color = vec4(0.212, 0.337, 0.447, 0.54);
uniform vec4 hazard_color : source_color = vec4(0.922, 0.188, 0.282, 0.50);
uniform vec4 bracket_color : source_color = vec4(0.922, 0.949, 1.0, 0.76);
uniform vec4 ceiling_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

float sd_box(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
}

// Skewed axis-aligned box spanning sx in [x0, x1] and frac in [f0, f1] (0 = bottom, 1 = top).
float sd_skew_rect(vec2 s, float x0, float x1, float f0, float f1) {
	if (f1 <= f0 + 0.0005 || x1 <= x0 + 0.0005) {
		return 1e5;
	}
	float y_bot = bar_half_height - f0 * (bar_half_height * 2.0);
	float y_top = bar_half_height - f1 * (bar_half_height * 2.0);
	vec2 center = vec2(0.5 * (x0 + x1), 0.5 * (y_top + y_bot));
	vec2 half_ext = vec2(0.5 * (x1 - x0), 0.5 * (y_bot - y_top));
	return sd_box(s - center, half_ext);
}

// Asymmetric chamfered brutalist outer housing: clipped 45-deg dog-ears on top-right & bottom-left.
float sd_chamfer_frame(vec2 s, float x0, float x1, float hh, float cut) {
	vec2 center = vec2(0.5 * (x0 + x1), 0.0);
	vec2 half_ext = vec2(0.5 * (x1 - x0), hh);
	float d_rect = sd_box(s - center, half_ext);
	// Top-right 45 deg chamfer: outward normal (+0.707, -0.707)
	float d_tr = ((s.x - x1) + (-s.y - hh) + cut) * 0.70710678;
	// Bottom-left 45 deg chamfer: outward normal (-0.707, +0.707)
	float d_bl = ((x0 - s.x) + (s.y - hh) + cut) * 0.70710678;
	return max(d_rect, max(d_tr, d_bl));
}

float coverage(float d) {
	float aa = max(fwidth(d) * 0.58, 0.002);
	return 1.0 - smoothstep(-aa, aa, d);
}

vec4 blend_over(vec4 dst, vec4 src) {
	float out_a = src.a + dst.a * (1.0 - src.a);
	vec3 out_rgb = (src.rgb * src.a + dst.rgb * dst.a * (1.0 - src.a)) / max(out_a, 0.0001);
	return vec4(out_rgb, out_a);
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * canvas_size;
	// Forward-leaning brutalist shear: top leans +bar_slant toward the character, bottom -bar_slant.
	vec2 s = vec2(p.x + (p.y / bar_half_height) * bar_slant, p.y);

	float cap = clamp(capacity, 0.0, 1.0);
	float trail = clamp(max(hp_trail, cap), 0.0, 1.0);
	float res_end = min(clamp(reserve_target, 0.0, 1.0), cap);
	float fill_end = min(clamp(reserve_filled, 0.0, 1.0), res_end);
	float b_alpha = clamp(blue_alpha, 0.0, 1.0);

	vec4 out_col = vec4(0.0);

	// 0. Electric angled aura when Time-Stop is actively draining.
	if (draining > 0.5 && b_alpha > 0.01 && cap > 0.005) {
		float d_aura = sd_skew_rect(s, -4.6, 4.2, 0.0, cap);
		float aura = exp(-max(d_aura, 0.0) * 0.65) * (0.26 + 0.09 * sin(pulse_time * 9.5));
		out_col = blend_over(out_col, vec4(reserve_color.rgb, aura * b_alpha));
	}

	// 1. Pitch-black asymmetric chamfered industrial armor chassis + ceiling slash backing.
	float d_frame = sd_chamfer_frame(s, -4.75, 4.35, bar_half_height + 1.55, 2.25);
	float d_slash_back = (cap > 0.005 && cap < 0.995)
		? sd_box(s - vec2(-0.2, bar_half_height - cap * bar_half_height * 2.0), vec2(4.75, 1.05))
		: 1e5;
	float frame_cov = coverage(min(d_frame, d_slash_back));
	out_col = blend_over(out_col, vec4(frame_color.rgb, frame_color.a * frame_cov));

	// 2. Inner recessed cavity (clipped inside a slightly smaller chamfered bed).
	float d_cav = sd_chamfer_frame(s, -3.65, 3.25, bar_half_height, 1.45);
	float cav_cov = coverage(d_cav);
	out_col = blend_over(out_col, vec4(cavity_color.rgb, cavity_color.a * cav_cov));

	// 3. Scrolling diagonal industrial hazard warning stripes above HP ceiling (freezes on Time-Stop!).
	if (cap < 0.994 && cav_cov > 0.001) {
		float d_lost = max(d_cav, sd_skew_rect(s, -3.65, 3.25, cap, 1.0));
		float lost_cov = coverage(d_lost);
		if (lost_cov > 0.001) {
			float stripe_u = (p.x * 0.78 + p.y * 0.62) / 2.55 - hazard_phase;
			float saw = abs(fract(stripe_u) - 0.5);
			float stripe_aa = max(fwidth(stripe_u) * 0.85, 0.02);
			float stripe = 1.0 - smoothstep(0.21 - stripe_aa, 0.21 + stripe_aa, saw);
			out_col = blend_over(out_col, vec4(hazard_color.rgb, hazard_color.a * stripe * lost_cov));
		}
	}

	// 4. Crisp angled damage white trail (cap .. hp_trail).
	if (trail > cap + 0.003) {
		float d_tr = max(d_cav, sd_skew_rect(s, -3.65, 3.25, cap, trail));
		out_col = blend_over(out_col, vec4(trail_color.rgb, trail_color.a * coverage(d_tr)));
	}

	// 5. Left solid signal-crimson HP blade (sx in [-3.65, -0.70], 0..cap) — NEVER covered!
	if (cap > 0.002) {
		float d_hp = max(d_cav, sd_skew_rect(s, -3.65, -0.70, 0.0, cap));
		float low_flash = (cap <= 0.25) ? (0.5 + 0.5 * sin(pulse_time * 13.0)) : 0.0;
		vec3 hp_rgb = mix(health_color.rgb, health_hi_color.rgb, low_flash);
		out_col = blend_over(out_col, vec4(hp_rgb, health_color.a * coverage(d_hp)));
	}

	// 6. Right 8 skewed blade segments for Time-Stop & Dodge-Roll reserve (sx in [0.15, 3.25]).
	if (cap > 0.005) {
		// Smoothly brighten from readable standby cyan (0.48) to full electric brightness (1.0) when reserve changes.
		float cell_vis = mix(0.48, 1.0, b_alpha);
		float seg_n = 8.0;
		for (int i = 0; i < 8; i++) {
			float f0 = float(i) / seg_n + 0.015;
			float f1 = float(i + 1) / seg_n - 0.018;
			if (f0 >= cap) {
				continue;
			}
			float ef1 = min(f1, cap);
			float d_cell = max(d_cav, sd_skew_rect(s, 0.15, 3.25, f0, ef1));
			float cell_cov = coverage(d_cell);
			if (cell_cov <= 0.001) {
				continue;
			}
			// Recessed dim slot background
			out_col = blend_over(out_col, vec4(reserve_dim_color.rgb, reserve_dim_color.a * cell_cov));

			// Active cyan fill (supports smooth sub-cell drain for Time-Stop + crisp step for Roll!)
			if (fill_end > f0 + 0.001) {
				float lit_top = min(ef1, fill_end);
				float d_lit = max(d_cell, sd_skew_rect(s, 0.15, 3.25, f0, lit_top));
				vec3 lit_rgb = (draining > 0.5) ? reserve_active_color.rgb : reserve_color.rgb;
				out_col = blend_over(out_col, vec4(lit_rgb, cell_vis * coverage(d_lit)));
			}

			// Pure white kill-restore gain highlight (fill_end .. res_end)
			if (res_end > fill_end + 0.002 && res_end > f0 + 0.001 && fill_end < ef1) {
				float g0 = max(f0, fill_end);
				float g1 = min(ef1, res_end);
				float d_gain = max(d_cell, sd_skew_rect(s, 0.15, 3.25, g0, g1));
				out_col = blend_over(out_col, vec4(1.0, 1.0, 1.0, b_alpha * coverage(d_gain)));
			}
		}
	}

	// 7. Crisp industrial corner tactical brackets (top-left `┌` & bottom-right `┘`).
	float hh_out = bar_half_height + 1.55;
	float bt = 0.36;
	float d_tl_h = sd_box(s - vec2(-3.05, -hh_out + bt), vec2(1.75, bt));
	float d_tl_v = sd_box(s - vec2(-4.75 + bt, -hh_out + 2.15), vec2(bt, 2.15));
	float d_br_h = sd_box(s - vec2(2.65, hh_out - bt), vec2(1.75, bt));
	float d_br_v = sd_box(s - vec2(4.35 - bt, hh_out - 2.15), vec2(bt, 2.15));
	float d_br = min(min(d_tl_h, d_tl_v), min(d_br_h, d_br_v));
	out_col = blend_over(out_col, vec4(bracket_color.rgb, bracket_color.a * coverage(d_br)));

	// 8. Razor-sharp white horizontal ceiling slash locking HP & Reserve ceiling!
	if (cap > 0.005 && cap < 0.995) {
		float y_cap = bar_half_height - cap * (bar_half_height * 2.0);
		float d_slash = sd_box(s - vec2(-0.2, y_cap), vec2(4.35, 0.58));
		out_col = blend_over(out_col, vec4(ceiling_color.rgb, ceiling_color.a * coverage(d_slash)));
	}

	out_col.a *= clamp(meter_alpha, 0.0, 1.0) * COLOR.a;
	COLOR = out_col;
}
