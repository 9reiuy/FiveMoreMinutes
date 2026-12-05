shader_type spatial;
render_mode cull_back, shadows_disabled, specular_disabled;

uniform sampler2D billboard_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 base_rect = vec4(0.0, 0.0, 0.25, 0.125);
uniform vec2 frame_step = vec2(0.0, 0.0);
uniform int frame_count = 1;
uniform float fps = 3.5;
uniform vec4 alternate_rect = vec4(0.0, 0.0, 0.25, 0.125);
uniform float broadcast_mix : hint_range(0.0, 1.0) = 0.0;
uniform float backlight = 1.85;
uniform vec2 led_grid = vec2(128.0, 64.0);
uniform float phase_offset = 0.0;
uniform float cutout_alpha : hint_range(0.0, 1.0) = 0.35;
uniform float scroll_speed = 0.0;
uniform bool is_led_matrix = false;
uniform bool is_lightbox = false;
uniform bool has_ppt_transition = false;
uniform int ppt_style = 0;
uniform float cycle_duration = 7.0;
uniform float uv_flip_y = 0.0;

vec4 sample_billboard(vec2 uv, vec4 region, vec2 base_fwidth) {
	vec2 texel = 1.0 / vec2(textureSize(billboard_atlas, 0));
	vec2 pad = clamp(base_fwidth * region.zw * 0.5, texel * 1.5, region.zw * 0.02);
	vec2 cuv = clamp(uv, vec2(0.0), vec2(1.0));
	return texture(billboard_atlas, region.xy + mix(pad, region.zw - pad, cuv));
}

void fragment() {
	vec2 work_uv = UV;
	if (uv_flip_y > 0.5) {
		work_uv.y = 1.0 - work_uv.y;
	}
	vec2 base_fw = fwidth(work_uv);
	if (abs(scroll_speed) > 0.0001) {
		work_uv.x = fract(work_uv.x + TIME * scroll_speed + phase_offset * 0.17);
	}

	vec4 active_rect = base_rect;
	float slide_vis = 1.0;
	float edge_glow = 0.0;
	vec2 sample_uv = work_uv;

	if (has_ppt_transition && !is_lightbox) {
		float full = fract(TIME / max(cycle_duration, 1.0) + phase_offset * 0.19);
		bool use_alt = full >= 0.5;
		active_rect = use_alt ? alternate_rect : base_rect;
		float half_t = fract(full * 2.0);
		float d_scale = 0.04;

		if (half_t < 0.24) {
			// PPT ENTRANCE animation
			float p = smoothstep(0.0, 1.0, half_t / 0.24);
			if (ppt_style == 0) {
				// 0: 10 Horizontal Venetian Blinds wipe down
				float band = fract(work_uv.y * 10.0);
				float thresh = p * 1.15 - floor(work_uv.y * 10.0) * 0.015;
				float d = thresh - band;
				slide_vis = step(0.0, d);
				edge_glow = 1.0 - smoothstep(0.0, 0.10, abs(d));
			} else if (ppt_style == 1) {
				// 1: Diagonal Push & Wipe In
				float diag = (work_uv.x * 0.65 + work_uv.y * 0.35);
				float edge = p * 1.18 - diag;
				slide_vis = step(0.0, edge);
				sample_uv = clamp(work_uv + vec2(-(1.0 - p) * 0.14, 0.0), vec2(0.0), vec2(1.0));
				edge_glow = 1.0 - smoothstep(0.0, 0.03, abs(edge));
			} else if (ppt_style == 2) {
				// 2: Checkerboard Mosaic Grid Pop-In
				vec2 cell = floor(work_uv * vec2(6.0, 10.0));
				float order = (cell.x / 6.0) * 0.45 + (cell.y / 10.0) * 0.45 + 0.10 * mod(cell.x + cell.y, 2.0);
				float cell_p = clamp((p * 1.35 - order * 0.45), 0.0, 1.0);
				vec2 loc = abs(fract(work_uv * vec2(6.0, 10.0)) - 0.5);
				float m = max(loc.x, loc.y) - cell_p * 0.52;
				slide_vis = step(m, 0.0);
				edge_glow = (1.0 - smoothstep(0.0, 0.06, abs(m))) * step(0.02, cell_p) * step(cell_p, 0.98);
			} else if (ppt_style == 3) {
				// 3: Diamond / Iris Zoom Expand In
				vec2 c = work_uv - 0.5;
				float dist = abs(c.x) + abs(c.y);
				float edge = p * 1.08 - dist;
				slide_vis = step(0.0, edge);
				sample_uv = clamp(0.5 + c / mix(1.16, 1.0, p), vec2(0.0), vec2(1.0));
				edge_glow = 1.0 - smoothstep(0.0, 0.035, abs(edge));
			} else {
				// 4: Accordion Alternating Strip Push In
				float row_i = floor(work_uv.y * 5.0);
				float dir = (mod(row_i, 2.0) < 0.5) ? -1.0 : 1.0;
				float shift = (1.0 - p) * dir * 1.05;
				float u_shifted = work_uv.x - shift;
				slide_vis = step(0.0, u_shifted) * step(u_shifted, 1.0);
				sample_uv = vec2(clamp(u_shifted, 0.0, 1.0), work_uv.y);
				float b_dist = min(abs(u_shifted), abs(1.0 - u_shifted));
				edge_glow = (1.0 - smoothstep(0.0, 0.04, b_dist)) * step(0.01, slide_vis);
			}
		} else if (half_t < 0.74) {
			// HOLD phase: gentle Ken Burns settle + commercial sheen sweep
			float hp = (half_t - 0.24) / 0.50;
			float zoom = mix(1.032, 1.0, hp);
			sample_uv = 0.5 + (work_uv - 0.5) / zoom;
			float sheen_pos = hp * 1.6 - 0.3;
			float d_sheen = abs((work_uv.x * 0.7 + work_uv.y * 0.3) - sheen_pos);
			edge_glow = (1.0 - smoothstep(0.0, 0.06, d_sheen)) * 0.45;
		} else if (half_t < 0.94) {
			// PPT EXIT animation
			float p = smoothstep(0.0, 1.0, (half_t - 0.74) / 0.20);
			if (ppt_style == 0) {
				// 0 Exit: 12 Vertical Blinds fold shut
				float band = fract(work_uv.x * 12.0);
				float thresh = (1.0 - p) * 1.10;
				float d = thresh - band;
				slide_vis = step(0.0, d);
				edge_glow = 1.0 - smoothstep(0.0, 0.10, abs(d));
			} else if (ppt_style == 1) {
				// 1 Exit: Center Split Curtain Pulls Outward
				float mid_dist = abs(work_uv.x - 0.5);
				float edge = mid_dist - p * 0.52;
				slide_vis = step(0.0, edge);
				float sign_x = (work_uv.x >= 0.5) ? 1.0 : -1.0;
				sample_uv = vec2(clamp(work_uv.x - sign_x * p * 0.48, 0.0, 1.0), work_uv.y);
				edge_glow = 1.0 - smoothstep(0.0, 0.028, abs(edge));
			} else if (ppt_style == 2) {
				// 2 Exit: Reverse Mosaic Grid Collapse
				vec2 cell = floor(work_uv * vec2(6.0, 10.0));
				float order = (cell.x / 6.0) * 0.4 + (cell.y / 10.0) * 0.4 + 0.2 * mod(cell.x * 3.0 + cell.y, 2.0);
				float remain = clamp(1.0 - (p * 1.35 - order * 0.40), 0.0, 1.0);
				vec2 loc = abs(fract(work_uv * vec2(6.0, 10.0)) - 0.5);
				float m = max(loc.x, loc.y) - remain * 0.52;
				slide_vis = step(m, 0.0);
				edge_glow = (1.0 - smoothstep(0.0, 0.06, abs(m))) * step(0.02, remain) * step(remain, 0.98);
			} else if (ppt_style == 3) {
				// 3 Exit: Circular Iris Shrink to Center
				float dist = length(work_uv - 0.5);
				float edge = (1.0 - p) * 0.74 - dist;
				slide_vis = step(0.0, edge);
				edge_glow = 1.0 - smoothstep(0.0, 0.03, abs(edge));
			} else {
				// 4 Exit: Whole Slide Horizontal Push-Out with Glow Trail
				float u_shifted = work_uv.x + p * 1.05;
				slide_vis = step(u_shifted, 1.0);
				sample_uv = vec2(clamp(u_shifted, 0.0, 1.0), work_uv.y);
				edge_glow = (1.0 - smoothstep(0.0, 0.04, abs(1.0 - u_shifted))) * step(0.01, slide_vis);
			}
		} else {
			// Standby dark-cyber grid frame between slides
			slide_vis = 0.0;
		}
	} else {
		float fi = (frame_count > 1) ? floor(mod(TIME * fps + phase_offset, float(frame_count))) : 0.0;
		active_rect = vec4(base_rect.xy + frame_step * fi, base_rect.zw);
	}

	vec4 samp = sample_billboard(sample_uv, active_rect, base_fw);
	if (samp.a < cutout_alpha && slide_vis > 0.5) {
		discard;
	}
	vec3 pic = samp.rgb;
	if (!has_ppt_transition && broadcast_mix > 0.001) {
		vec4 alt = sample_billboard(work_uv, alternate_rect, base_fw);
		if (alt.a >= cutout_alpha) {
			pic = mix(pic, alt.rgb, broadcast_mix);
		}
	}
	if (has_ppt_transition && !is_lightbox) {
		// Sleek dark-cyber standby reticle behind PPT entrance/exit wipes
		vec2 g = abs(fract(work_uv * vec2(12.0, 12.0)) - 0.5);
		float grid_line = 1.0 - smoothstep(0.0, 0.05, min(g.x, g.y));
		float scan = 0.5 + 0.5 * sin(work_uv.y * 90.0 - TIME * 4.0);
		vec3 standby = vec3(0.025, 0.04, 0.075) + vec3(0.04, 0.22, 0.30) * grid_line * 0.45 + vec3(0.01, 0.04, 0.06) * scan;
		vec3 accent = (ppt_style % 2 == 0) ? vec3(0.28, 0.95, 1.0) : vec3(1.0, 0.32, 0.68);
		pic = mix(standby, pic, slide_vis) + accent * edge_glow * 0.85;
	}

	if (is_lightbox) {
		float ballast_hum = 0.985 + 0.015 * sin(TIME * 23.0 + phase_offset * 3.7);
		ALBEDO = pic * 0.42;
		EMISSION = pic * backlight * ballast_hum;
		ROUGHNESS = 0.28;
	} else {
		vec2 tube = work_uv * led_grid;
		vec2 fp = fwidth(tube);
		vec2 ph = fract(tube);
		float scan_strength = 1.0 - smoothstep(0.32, 0.72, max(fp.x, fp.y));
		float mask_y = smoothstep(0.08, 0.28, min(ph.y, 1.0 - ph.y));
		float mask_x = is_led_matrix ? smoothstep(0.10, 0.30, min(ph.x, 1.0 - ph.x)) : 1.0;
		float diode = mix(1.0, (is_led_matrix ? 0.38 : 0.65) + 0.56 * mask_y * mask_x, scan_strength);
		float sweep = abs(fract(work_uv.y - TIME * 0.18 + phase_offset * 0.1 + 0.5) - 0.5);
		diode *= 1.0 + (1.0 - smoothstep(0.015, 0.06, sweep)) * scan_strength * 0.12;

		float highlight_pulse = 1.0 + 0.10 * sin(TIME * 2.8 + phase_offset * 2.3);
		ALBEDO = pic * 0.18;
		EMISSION = pic * backlight * diode * highlight_pulse;
		ROUGHNESS = 0.42;
	}
}
