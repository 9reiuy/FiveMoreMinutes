shader_type spatial;
render_mode cull_back, shadows_disabled;

uniform float glow_strength : hint_range(0.0, 2.0, 0.01) = 0.80;
uniform float aspect_ratio = 1.65;
uniform float scan_phase = 0.0;
uniform int diagnostic_layout = 0;

float panel(vec2 p, vec2 lo, vec2 hi) {
	vec2 within = step(lo, p) * step(p, hi);
	return within.x * within.y;
}

float cell_noise(vec2 p) {
	return fract(sin(dot(p, vec2(37.12, 87.71))) * 23314.72);
}

float bar_readout(vec2 p, vec2 origin, float key) {
	vec2 lane = (p - origin) * vec2(57.0, 45.0);
	vec2 digit = fract(lane);
	float run_length = 0.24 + cell_noise(vec2(floor(lane.x), key)) * 0.64;
	return panel(lane, vec2(0.0), vec2(11.0, 1.0))
		* panel(digit, vec2(0.12, 0.12), vec2(run_length, 0.66));
}

void fragment() {
	vec2 resolution = vec2(128.0, 80.0);
	vec2 cell = floor(UV * resolution);
	vec2 p = (cell + 0.5) / resolution;
	vec3 background = vec3(0.024, 0.082, 0.107);
	vec3 traces = vec3(0.23, 0.62, 0.76);
	vec3 high = vec3(0.49, 0.79, 0.87);
	vec3 warm = vec3(0.91, 0.29, 0.12);
	float safe_field = panel(p, vec2(0.026, 0.036), vec2(0.974, 0.964));
	vec2 curve = (UV - 0.5) * vec2(0.82, 1.03);
	float phosphor = safe_field * (1.0 - 0.49 * dot(curve, curve));

	float header = panel(p, vec2(0.036, 0.058), vec2(0.964, 0.175));
	float ruler = panel(p, vec2(0.046, 0.186), vec2(0.951, 0.205));
	float footer = panel(p, vec2(0.047, 0.895), vec2(0.951, 0.939));
	float label_marks = bar_readout(p, vec2(0.069, 0.110), 3.3)
		+ bar_readout(p, vec2(0.730, 0.110), 7.1)
		+ bar_readout(p, vec2(0.086, 0.908), 6.1);
	vec3 display_color = mix(background, vec3(0.049, 0.150, 0.189), max(header, footer));
	float lit_pixels = max(ruler * 0.65, label_marks);
	display_color = mix(display_color, high, max(ruler * 0.62, label_marks * 0.87));

	float image_frame = panel(p, vec2(0.061, 0.239), vec2(0.419, 0.869));
	vec2 scan_point = (p - vec2(0.241, 0.550)) * vec2(3.8, 2.22);
	float grain = cell_noise(cell);
	float scan_distance = min(length(scan_point + vec2(0.16, 0.08)),
		length(scan_point * vec2(1.27, 0.94) - vec2(0.17, 0.16)));
	float figure = (1.0 - smoothstep(0.40, 0.60, scan_distance + (grain - 0.5) * 0.13)) * image_frame;
	float contour = figure * step(0.55, fract(scan_distance * 5.6 + grain * 0.135));
	float highlight = figure * step(0.08, scan_point.x + sin(scan_point.y * 7.1) * 0.28)
		* step(0.16, grain);
	display_color = mix(display_color, vec3(0.009, 0.035, 0.052), image_frame);
	display_color = mix(display_color, vec3(0.13, 0.41, 0.52), figure * 0.76);
	display_color = mix(display_color, traces, contour * 0.66);
	display_color = mix(display_color, vec3(0.68, 0.45, 0.27), highlight * 0.72);
	lit_pixels = max(lit_pixels, max(contour * 0.70, highlight * 0.79));

	float chart = panel(p, vec2(0.455, 0.240), vec2(0.939, 0.872));
	vec2 grid = fract((p - vec2(0.462, 0.25)) * vec2(20.0, 16.0));
	float grid_marks = chart * max(step(grid.x, 0.16), step(grid.y, 0.14));
	display_color = mix(display_color, vec3(0.075, 0.235, 0.291), chart * 0.67);
	display_color = mix(display_color, traces, grid_marks * 0.20);
	float signal_x = p.x * (10.0 + float(diagnostic_layout) * 2.0) - TIME * 0.43;
	float cycle = fract(signal_x);
	float spike_t = (cycle - 0.44) * 29.0;
	float recovery_t = (cycle - 0.54) * 19.0;
	float spike = exp(-spike_t * spike_t) * 0.109;
	float recovery = exp(-recovery_t * recovery_t) * 0.042;
	float signal_y = 0.439 + 0.022 * sin(signal_x * 6.283) - spike + recovery;
	float wave = panel(p, vec2(0.481, 0.265), vec2(0.916, 0.540))
		* step(abs(p.y - signal_y), 0.011);
	float readout = bar_readout(p, vec2(0.477, 0.605), 12.2) + bar_readout(p, vec2(0.477, 0.731), 4.6);
	vec2 dial = (p - vec2(0.822, 0.705)) * vec2(aspect_ratio, 1.0);
	float border = length(dial);
	float risk_arc = step(0.069, border) * step(border, 0.109) * step(-0.057, dial.y + dial.x * 0.82);
	float old_needle = step(abs(dial.y + dial.x * 0.63), 0.015) * step(border, 0.078) * step(-0.009, dial.x);
	float warm_pixels = max(risk_arc, max(old_needle, 0.39 * step(border, 0.071))) * chart;
	display_color = mix(display_color, high, max(wave, readout) * 0.86);
	display_color = mix(display_color, warm, warm_pixels);
	lit_pixels = max(lit_pixels, max(wave, max(warm_pixels, readout * 0.78)));

	float slow_scan = 1.0 - smoothstep(0.0, 0.080, abs(p.y - fract(TIME * 0.063 + scan_phase)));
	float scanline = mod(cell.y, 2.0) * 0.075;
	float glow_mask = phosphor * (0.14 + 0.74 * lit_pixels + 0.062 * slow_scan) * (1.0 - scanline);
	ALBEDO = mix(vec3(0.014, 0.025, 0.031), display_color * 0.67, phosphor);
	ROUGHNESS = 0.34;
	SPECULAR = 0.30;
	EMISSION = display_color * glow_mask * glow_strength;
}
