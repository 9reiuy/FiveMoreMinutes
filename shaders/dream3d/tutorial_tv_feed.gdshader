shader_type spatial;
render_mode cull_back, depth_draw_opaque;
#include "res://shaders/ui/crt_fault_lines.gdshaderinc"

uniform sampler2D camera_feed : source_color, filter_nearest, repeat_disable;
uniform sampler2D terminal_feed : source_color, filter_nearest, repeat_disable;
uniform bool screen_power = false;
uniform bool speech_static = false;
uniform bool use_terminal_feed = false;
uniform bool checkin_terminal = false;
uniform float noise_time = 0.0;
uniform vec2 glass_size = vec2(1.4, .95);
uniform bool ceiling_terminal = false;
uniform int display_content = 0; // 0 smile, 1 listening, 2 speech spectrum.
uniform float spectrum_bands[12];
uniform float signal_snow = 0.0;
uniform float signal_frame = 0.0;
uniform float impact_jitter = 0.0;
uniform bool shattered = false;
uniform vec2 fracture_origin = vec2(0.5);

// Physical CRT tube parameters (OHI terminal monitor, tuned for pitch-black tube & zero center RGB split)
uniform float curvature : hint_range(0.0, 0.25) = 0.055;
uniform float aberration : hint_range(0.0, 0.01) = 0.00045;
uniform float scanline_count : hint_range(100.0, 1080.0) = 360.0;
uniform float scanline_opacity : hint_range(0.0, 0.6) = 0.30;
uniform float roll_speed : hint_range(0.0, 2.0) = 0.16;
uniform float roll_intensity : hint_range(0.0, 0.25) = 0.006;
uniform float emission_strength : hint_range(0.5, 4.0) = 1.45;
uniform float noise_amount : hint_range(0.0, 0.15) = 0.0025;
uniform float vignette_strength : hint_range(0.0, 1.5) = 0.45;
uniform float glass_reflection : hint_range(0.0, 1.0) = 0.0;

vec2 curve_uv(vec2 uv, float k) {
	vec2 c = uv * 2.0 - 1.0;
	c *= (1.0 + k * dot(c, c));
	return c * 0.5 + 0.5;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float snow_value(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 dot_face(vec2 uv) {
	vec2 cell = floor(clamp(uv, vec2(0.0), vec2(0.999)) * vec2(20.0, 15.0));
	float x = min(cell.x, 19.0 - cell.x);
	float y = cell.y;
	bool arch = (y == 5.0 && x >= 4.0 && x <= 6.0)
		|| (y >= 6.0 && y <= 8.0 && (x == 3.0 || x == 7.0));
	bool listening_eye = y == 7.0 && x >= 4.0 && x <= 6.0;
	bool smile = (y == 12.0 && x >= 4.0) || (y == 11.0 && x == 3.0);
	bool listening_mouth = y == 11.0 && x >= 7.0;
	bool cheek = y == 9.0 && x >= 1.0 && x <= 2.0;
	bool face = display_content == 0 ? arch || smile : listening_eye || listening_mouth;

	vec3 lime = vec3(0.39, 1.0, 0.012);
	vec3 tint = mix(lime, vec3(0.68, 1.0, 0.038), step(cell.x, 6.0) * 0.58);
	float brightness = face ? 1.0 : (display_content == 0 && cheek ? 0.39 : 0.0);
	return mix(tint, vec3(0.15, 0.66, 0.026), cheek ? 0.70 : 0.0) * brightness;
}

vec3 speech_spectrum(vec2 uv) {
	vec2 cell = floor(uv * vec2(60.0, 44.0));
	float column = cell.x - 6.0;
	if (column < 0.0 || column >= 48.0) {
		return vec3(0.0);
	}
	int band = int(floor(column / 4.0));
	float height = floor(spectrum_bands[band] * 12.0 + 0.5);
	float midline = abs(cell.y - 21.5);
	float behind = midline < 1.0 ? 0.14 : 0.0;
	float bar = mod(column, 4.0) < 3.0 && midline <= height && height > 0.0 ? 1.0 : 0.0;
	float tip = bar * smoothstep(0.0, 10.0, midline);
	return mix(vec3(0.34, 0.88, 0.017), vec3(0.68, 1.0, 0.035), tip) * max(behind, bar);
}

vec3 switch_snow(vec2 uv) {
	vec2 pixel = floor(uv * vec2(82.0, 60.0));
	float grain = hash12(pixel + vec2(signal_frame * 2.0, signal_frame * 23.0));
	float streak = step(0.86, hash12(vec2(floor(pixel.y / 2.0), signal_frame)));
	float level = 0.024 + grain * grain * 0.36 + streak * 0.13;
	return vec3(0.72, 0.83, 0.67) * level;
}

void fragment() {
	if (ceiling_terminal) {
		// The octagonal bezel covers the corners of the curved glass.
		vec2 edge = abs(UV - 0.5) * glass_size;
		if (edge.x + edge.y > (glass_size.x + glass_size.y) * 0.5 - 0.06) { discard; }
	}
	float refl_norm = clamp(glass_reflection / 0.55, 0.0, 1.0);
	if (shattered) {
		vec2 p = (UV - fracture_origin) * glass_size;
		float a = atan(p.y, p.x) + 3.141593;
		float r = length(p);
		float wedge = a * (11.0 / 6.283185);
		float seed = hash12(vec2(floor(wedge), 9.0));
		float spoke = abs(fract(wedge + 0.042 * sin(r * 26.0 + 4.0 * sin(a * 3.0))) - 0.5);
		float radial = 1.0 - smoothstep(0.005, 0.016, spoke * r);
		float arc = abs(r - (0.115 + seed * 0.17 + 0.035 * fract(wedge)));
		float fissure = max(radial, 1.0 - smoothstep(0.002, 0.009, arc));
		ALBEDO = vec3(0.005, 0.009, 0.012);
		ROUGHNESS = 0.18 + seed * 0.42;
		SPECULAR = 0.56;
		EMISSION = vec3(0.32, 0.56, 0.59) * fissure * (0.32 + 0.6 * seed)
			+ vec3(0.20, 0.38, 0.43) * (1.0 - smoothstep(0.01, 0.075, r));
	} else if (screen_power && use_terminal_feed) {
		vec2 content_uv = UV;
		if (ceiling_terminal) {
			content_uv.y = (UV.y - 0.5) * (16.0 / 9.0) / (glass_size.x / glass_size.y) + 0.5;
		}
		vec2 cuv = curve_uv(content_uv, curvature);
		if (cuv.x < 0.0 || cuv.x > 1.0 || cuv.y < 0.0 || cuv.y > 1.0) {
			ALBEDO = mix(vec3(0.0), vec3(0.015), refl_norm);
			ROUGHNESS = mix(1.0, 0.25, refl_norm);
			SPECULAR = glass_reflection;
			EMISSION = vec3(0.0);
		} else {
			vec2 d = cuv - 0.5;
			float r2 = dot(d, d);
			vec3 col;
			if (checkin_terminal) {
				// Typed text already carries its own RGB separation.
				col = texture(terminal_feed, cuv).rgb;
			} else {
				vec2 ca_shift = vec2(d.x * r2 * aberration * 2.5, 0.0);
				col = vec3(texture(terminal_feed, cuv + ca_shift).r,
					texture(terminal_feed, cuv).g, texture(terminal_feed, cuv - ca_shift).b);
			}

			// 2. Clean crisp horizontal raster scanlines
			float scan = sin(cuv.y * scanline_count * PI) * 0.5 + 0.5;
			col *= mix(1.0, 0.62 + 0.38 * scan, scanline_opacity);

			if (checkin_terminal) {
				vec2 fault = crt_line_dropout(floor(cuv * vec2(640.0, 360.0)), floor(TIME * 7.0), 0.965);
				float break_in_signal = fault.x * (1.0 - smoothstep(-0.16, 0.20, fault.y));
				float distance_to_beam = crt_roll_distance(cuv.y, TIME);
				float sweep_glow = 1.0 - smoothstep(0.0, 0.052, distance_to_beam);
				col = (col + vec3(0.00005, 0.0015, 0.00036)) * (1.0 - 0.49 * break_in_signal);
				col += vec3(0.0032, 0.0115, 0.0055) * sweep_glow * sweep_glow * (1.0 - 0.33 * break_in_signal);
			} else {
				float roll_pos = fract(TIME * roll_speed);
				float roll_band = 1.0 - smoothstep(0.0, 0.12, abs(cuv.y - roll_pos));
				col += vec3(0.06, 0.45, 0.20) * roll_band * roll_intensity;
			}

			// 4. Clean grain (weighted so unlit glass stays velvet-black) + 55 Hz flicker
			float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
			float n = (hash12(cuv * 500.0 + vec2(TIME * 17.0, TIME * 31.0)) - 0.5) * noise_amount * (0.25 + luma);
			float flicker = 0.99 + 0.01 * sin(TIME * 55.0);
			col = max(col + n, vec3(0.0)) * flicker;

			// 5. Soft CRT corner vignette
			float vig = 1.0 - r2 * vignette_strength * 2.0;
			col *= clamp(vig, 0.0, 1.0);

			// 6. Deep pitch-black CRT tube floor with minimal powered phosphor whisper
			col += vec3(0.00004, 0.00032, 0.00014);

			ALBEDO = mix(vec3(0.0), vec3(0.02), refl_norm);
			ROUGHNESS = mix(1.0, 0.14, refl_norm);
			SPECULAR = glass_reflection;
			EMISSION = col * emission_strength;
		}
	} else if (ceiling_terminal) {
		ALBEDO = vec3(0.004, 0.006, 0.007);
		ROUGHNESS = 0.14;
		SPECULAR = clamp(glass_reflection * 0.72, 0.42, 0.78);
		CLEARCOAT = 0.76;
		CLEARCOAT_ROUGHNESS = 0.10;
		EMISSION = vec3(0.0);
		if (screen_power) {
			vec2 uv = curve_uv(UV + vec2(impact_jitter * (0.6 + 0.4 * sin(floor(UV.y * 8.0))), 0.0), curvature);
			vec3 content = display_content == 2 ? speech_spectrum(uv) : dot_face(uv);
			if (signal_snow > 0.0) {
				content = mix(content, switch_snow(uv), signal_snow);
			}
			float raster = 1.0 - 0.056 * (0.5 + 0.5 * cos(UV.y * 170.0 * PI))
				* (1.0 - smoothstep(0.0015, 0.007, fwidth(UV.y)));
			EMISSION = vec3(0.0004, 0.0012, 0.00010) + content * 1.02 * raster;
		}
	} else {
		vec2 at = UV;
		vec3 colour = vec3(0.0);
		if (screen_power) {
			if (speech_static) {
				// Speech replaces the whole glass; the live camera keeps updating below.
				float frame = floor(noise_time * 24.0);
				vec2 pixel = floor(UV * glass_size * 96.0);
				float snow = snow_value(pixel + vec2(frame, frame * 7.0));
				float band = step(0.80, snow_value(vec2(floor(UV.y * 18.0), frame)));
				float raster = 0.94 + 0.06 * sin(UV.y * glass_size.y * 100.0 * 6.28318);
				colour = vec3((0.05 + snow * 0.70 + band * 0.12) * raster);
			} else {
				vec2 image_size = vec2(textureSize(camera_feed, 0));
				float image_aspect = image_size.x / max(image_size.y, 1.0);
				float glass_aspect = glass_size.x / glass_size.y;
				// Fit the entire gameplay camera view; do not crop it to the CRT's aspect.
				at.y = (at.y - .5) * image_aspect / glass_aspect + .5;
				if (all(greaterThanEqual(at, vec2(0.0))) && all(lessThanEqual(at, vec2(1.0)))) {
					colour = texture(camera_feed, at).rgb;
				}
			}
		}
		ALBEDO = mix(vec3(0.0), vec3(0.035, 0.055, 0.045), refl_norm);
		ROUGHNESS = mix(1.0, 0.24, refl_norm);
		SPECULAR = glass_reflection;
		EMISSION = colour * mix(1.0, 1.15, refl_norm);
	}
}
