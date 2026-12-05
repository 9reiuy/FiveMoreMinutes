shader_type spatial;
render_mode unshaded, fog_disabled;

#include "res://art/h06_lift_exterior/window_coverage.gdshaderinc"

uniform float seconds = 0.0;
uniform float clear_sky : hint_range(0.0, 1.0) = 1.0;
uniform float tier_haze : hint_range(0.0, 1.0) = 0.35;
uniform float window_brightness = 1.0;
uniform vec3 haze_cool : source_color = vec3(0.055, 0.095, 0.145);
uniform vec3 haze_warm : source_color = vec3(0.145, 0.092, 0.058);

varying vec3 world_pos;
varying vec3 world_normal;
varying float tower_seed;

float hash21(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// Per-tower seed encoded in vertex COLOR.r (0..1)
	tower_seed = COLOR.r * 97.3 + COLOR.g * 31.7;
}

void fragment() {
	vec3 n = normalize(world_normal);
	bool is_roof = abs(n.y) > 0.72;
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - world_pos);
	float dist_m = length(CAMERA_POSITION_WORLD - world_pos);

	// Planar facade coordinates aligned to each skyscraper face
	float along = abs(n.x) > abs(n.z) ? world_pos.z : world_pos.x;
	float h_m = world_pos.y;

	// Skyscraper architectural dark gunmetal cladding with faint sky-pollution rim
	float side_shade = 0.62 + 0.38 * smoothstep(-0.3, 0.85, n.z);
	float fresnel = pow(1.0 - max(dot(n, view_dir), 0.0), 3.4);
	float up_sky = smoothstep(0.15, 0.95, n.y);
	vec3 wall_base = vec3(0.011, 0.017, 0.025) * side_shade
		+ vec3(0.010, 0.017, 0.026) * fresnel * (0.25 + 0.75 * up_sky)
		+ vec3(0.008, 0.014, 0.022) * up_sky;

	// True-scale high-density distant skyscraper micro-window grid (fine jewel-like city lights!)
	vec3 lit_windows = vec3(0.0);
	if (!is_roof) {
		float style = fract(tower_seed * 0.37);
		float bay_w = style < 0.35 ? 1.65 : (style < 0.70 ? 1.35 : 2.10);
		float floor_h = style < 0.45 ? 3.10 : 3.55;
		vec2 grid = vec2(along / bay_w + tower_seed * 0.71, h_m / floor_h);
		vec2 cell = floor(grid);
		float row = cell.y;

		// Structural columns & irregular dark mechanical louver plant floors
		float mech_band = step(0.84, hash21(vec2(floor(row / 4.0), tower_seed * 1.13)))
			* step(0.42, fract(row / 4.0));
		float major_column = city_window_coverage(grid.x / 6.0, 0.08, 0.14);
		float executive_floor = step(0.93, hash21(vec2(row, tower_seed * 2.37)));

		// Anti-aliased fine window opening
		float win_w = style < 0.5 ? 0.36 : 0.42;
		float win_h = mix(style < 0.5 ? 0.22 : 0.18, 0.30, executive_floor);
		float pane = city_window_coverage(grid.x, 0.5, win_w)
			* city_window_coverage(grid.y, 0.54, win_h)
			* (1.0 - major_column * 0.86)
			* (1.0 - mech_band * 0.92);

		// Organic suite/floor occupancy clusters (bustling city density without white-noise static)
		float wing = floor((cell.x + tower_seed) / 8.0);
		float suite_h = hash21(vec2(floor(cell.x / 4.0), row) + tower_seed);
		float floor_act = hash21(vec2(row, tower_seed * 1.79));
		float wing_act = hash21(vec2(wing, floor(row / 4.0)) + tower_seed * 0.53);
		float pane_var = hash21(cell + vec2(tower_seed, 19.3));

		// Higher bustle in middle/lower tower zones and executive sky-lobbies
		float bustle = mix(0.46, 0.62, hash21(vec2(tower_seed, 7.1)));
		float lit_score = suite_h * 0.52 + floor_act * 0.28 + wing_act * 0.20;
		float is_lit = max(smoothstep(1.0 - bustle, 1.0 - bustle + 0.14, lit_score), executive_floor * 0.86);
		is_lit *= (0.38 + 0.62 * pane_var) * (0.28 + 0.72 * smoothstep(0.10, 0.68, floor_act));

		// Subtle micro-flicker on ~1.5% of distant office units
		float flick_id = step(0.985, pane_var);
		float flick = mix(1.0, 0.55 + 0.45 * sin(seconds * (5.0 + suite_h * 7.0) + cell.x), flick_id);
		is_lit *= flick;

		// Anti-aliased subpixel blend for very distant towers
		float footprint = max(fwidth(grid.x), fwidth(grid.y));
		float avg_floor = bustle * (0.28 + 0.42 * floor_act) * (1.0 - mech_band * 0.82);
		float resolved_lit = mix(is_lit, avg_floor, smoothstep(0.42, 1.28, footprint));

		// Disciplined 65/25/10 bustling metropolis light temperature:
		float hue_roll = hash21(vec2(wing * 1.3, floor(row / 2.0)) + tower_seed * 0.91);
		vec3 cool_office = mix(vec3(0.44, 0.74, 0.88), vec3(0.80, 0.89, 0.96), pane_var);
		vec3 warm_suite = mix(vec3(0.96, 0.68, 0.36), vec3(1.00, 0.82, 0.52), pane_var);
		vec3 rose_accent = vec3(0.90, 0.42, 0.62);
		vec3 win_col = mix(cool_office, warm_suite, smoothstep(0.50, 0.72, hue_roll));
		win_col = mix(win_col, rose_accent, smoothstep(0.91, 0.97, hue_roll) * 0.72);
		win_col = mix(win_col, vec3(0.96, 0.84, 0.64), executive_floor * 0.55);

		float dark_phase_scale = mix(0.76, 1.0, clear_sky);
		float power = (0.76 + 1.00 * executive_floor) * window_brightness * dark_phase_scale;
		lit_windows = win_col * pane * resolved_lit * power * (0.55 + 0.45 * side_shade);

		wall_base += vec3(0.004, 0.008, 0.013) * pane * (1.0 - mech_band) * side_shade;
	}

	// Bottom-up bustling street-canyon light-pollution mist + high-altitude storm-cloud ceiling veil
	// so upper skyscraper crowns dissolve naturally into the glowing storm clouds instead of hard cutout edges
	float dist_t = clamp((dist_m - 520.0) / 1100.0, 0.0, 1.0);
	float low_city_glow = exp(-max(h_m - 12.0, 0.0) / 115.0);
	float high_cloud_veil = smoothstep(138.0, 310.0, h_m) * (0.34 + 0.28 * tier_haze);
	float downtown_center = exp(-pow((world_pos.x - 190.0) / 380.0, 2.0));
	vec3 ambient_mist = mix(haze_cool, haze_warm, low_city_glow * (0.30 + 0.45 * downtown_center));
	vec3 cloud_veil_col = mix(haze_cool * 1.18, haze_warm * 0.92, 0.34 * downtown_center);
	ambient_mist *= mix(0.76, 1.0, clear_sky);
	cloud_veil_col *= mix(0.72, 1.0, clear_sky);

	float mist_factor = clamp(tier_haze * (0.38 + 0.62 * dist_t) + low_city_glow * 0.42, 0.0, 0.86);
	vec3 col = wall_base + lit_windows * (1.0 - mist_factor * 0.40) * (1.0 - high_cloud_veil * 0.58);
	col = mix(col, ambient_mist, mist_factor);
	col = mix(col, cloud_veil_col, high_cloud_veil);

	// Warm-cool light pollution wash kissing lower tower flanks right behind the seawall
	col += ambient_mist * low_city_glow * (0.38 + 0.32 * downtown_center);

	ALBEDO = col;
}
