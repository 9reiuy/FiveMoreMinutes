shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform sampler2D camera_feed : source_color, filter_nearest, repeat_disable;
uniform sampler2D terminal_feed : source_color, filter_nearest, repeat_disable;
uniform bool screen_power = false;
uniform bool speech_static = false;
uniform bool use_terminal_feed = false;
uniform float noise_time = 0.0;
uniform vec2 glass_size = vec2(1.4, .95);
uniform bool ceiling_terminal = false;
uniform sampler2D face_strip : filter_nearest, repeat_disable;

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

void fragment() {
	if (ceiling_terminal) {
		// The octagonal bezel covers the corners of the curved glass.
		vec2 edge = abs(UV - 0.5) * glass_size;
		if (edge.x + edge.y > (glass_size.x + glass_size.y) * 0.5 - 0.06) { discard; }
	}
	float refl_norm = clamp(glass_reflection / 0.55, 0.0, 1.0);
	if (screen_power && use_terminal_feed) {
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
			// 1. Radial edge-only micro chromatic aberration (zero triple-ghosting in center text zone)
			vec2 d = cuv - 0.5;
			float r2 = dot(d, d);
			vec2 ca_shift = vec2(d.x * r2 * aberration * 2.5, 0.0);
			float r = texture(terminal_feed, cuv + ca_shift).r;
			float g = texture(terminal_feed, cuv).g;
			float b = texture(terminal_feed, cuv - ca_shift).b;
			vec3 col = vec3(r, g, b);

			// 2. Clean crisp horizontal raster scanlines
			float scan = sin(cuv.y * scanline_count * PI) * 0.5 + 0.5;
			col *= mix(1.0, 0.62 + 0.38 * scan, scanline_opacity);

			// 3. Whisper-subtle downward rolling refresh wave
			float roll_pos = fract(TIME * roll_speed);
			float roll_band = smoothstep(0.12, 0.0, abs(cuv.y - roll_pos));
			col += vec3(0.06, 0.45, 0.20) * roll_band * roll_intensity;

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
		// Three glyph frames share the check-in's green phosphor. Only the mouth
		// changes while the instructor speaks; the dark glass stays clear.
		float blink = step(3.42, mod(TIME, 3.60));
		float talking = speech_static ? mod(floor(TIME * 4.5), 2.0) : 0.0;
		float frame = blink > 0.0 ? 1.0 : 2.0 * talking;
		vec2 face_uv = clamp(curve_uv(UV, curvature), vec2(0.001), vec2(0.999));
		float ink = texture(face_strip, vec2((face_uv.x + frame) / 3.0, face_uv.y)).r;
		float raster = 1.0 - 0.075 * (0.5 + 0.5 * cos(UV.y * 170.0 * PI))
			* (1.0 - smoothstep(0.0015, 0.007, fwidth(UV.y)));
		ALBEDO = vec3(0.003);
		ROUGHNESS = 0.54;
		SPECULAR = glass_reflection * 0.10;
		EMISSION = screen_power ? vec3(0.15, 1.0, 0.35) * (0.0012 + ink * 1.35 * raster) : vec3(0.0);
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
