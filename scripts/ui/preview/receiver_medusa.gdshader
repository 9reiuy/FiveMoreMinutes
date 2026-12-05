shader_type canvas_item;
render_mode unshaded;

// RGB in the LCD canvas's own output space. Materials can override individual inks.
uniform vec3 backdrop = vec3(0.037, 0.072, 0.104);
uniform vec3 backdrop_halo = vec3(0.059, 0.143, 0.170);
uniform vec3 bell_shadow = vec3(0.11, 0.27, 0.33);
uniform vec3 arm_mid = vec3(0.23, 0.57, 0.65);
uniform vec3 bell_light = vec3(0.54, 0.91, 0.84);
uniform vec3 rim_glint = vec3(0.89, 0.96, 0.86);

// Shape distances use continuous LCD coordinates; the specks stay anchored to the glass.
float noise2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 pixel = UV * vec2(148.0, 179.0);
	vec2 speck = floor(pixel) + 0.5;
	float beat = sin(TIME * 0.95);
	vec2 offset = pixel - vec2(93.0 + 1.2 * beat, 71.0 + 1.8 * sin(TIME * 0.75));
	vec2 q = mat2(vec2(0.88, -0.475), vec2(0.475, 0.88)) * offset;
	q.x /= 1.0 + 0.022 * beat;
	float haze = exp(-dot(q / vec2(56.0, 55.0), q / vec2(56.0, 55.0)));
	vec3 rgb = mix(backdrop, backdrop_halo, haze);
	float snow = noise2(speck);
	float speck_coverage = 1.0 - smoothstep(0.27, 0.50, length(pixel - speck));
	rgb += step(0.992, snow) * speck_coverage * (0.06 + 0.10 * noise2(speck.yx)) * bell_light;

	// Long fine tentacles behind four folded, ribbon-like arms.
	for (int i = 0; i < 15; i++) {
		float k = float(i);
		float seed = sin(k * 17.4);
		float len = 63.0 + 19.0 * seed;
		float t = clamp((q.y - 4.0) / len, 0.0, 1.0);
		float root = -32.0 + 4.5 * k;
		float cx = root * (1.0 - 0.47 * t) + t * (6.0 * seed + 12.0 * sin(t * 5.8 + k * 0.6 + 0.4 * TIME));
		float offset_x = q.x - cx;
		float feather = max(0.33, 0.5 * fwidth(offset_x));
		float line = 1.0 - smoothstep(0.565 - feather, 0.565 + feather, abs(offset_x));
		float visible = smoothstep(0.0, 5.0, q.y) * (1.0 - smoothstep(0.72, 1.0, t));
		rgb = mix(rgb, mix(arm_mid, bell_light, 0.35 + seed * 0.23), 0.77 * line * visible);
	}
	for (int i = 0; i < 4; i++) {
		float k = float(i);
		float t = clamp(q.y / (57.0 + k * 4.0), 0.0, 1.0);
		float phase = t * 19.0 + 1.8 * k + TIME * 0.35;
		float cx = (k - 1.5) * 8.5 + 7.0 * sin(5.3 * t + k * 0.77) * t;
		float width = (1.0 - t) * (3.0 + 2.5 * sin(phase)) + 0.35;
		float d = abs(q.x - cx - 1.8 * sin(phase)) / width;
		float visible = smoothstep(-3.0, 4.0, q.y) * (1.0 - smoothstep(0.77, 1.0, t));
		float fold = 0.5 + 0.5 * cos(phase + d * 2.8);
		rgb = mix(rgb, mix(arm_mid, rim_glint, fold * fold), (1.0 - smoothstep(0.66, 1.25, d)) * visible * 0.79);
	}

	float u = q.x / 38.0;
	float arch = sqrt(max(0.0, 1.0 - u * u));
	float top = -30.0 * arch;
	float lip = 4.6 * arch + 1.7 * cos(u * 18.0);
	float h = clamp((q.y - top) / max(1.0, lip - top), 0.0, 1.0);
	vec2 inside = vec2(q.y - top + 0.25, lip - q.y + 0.45);
	vec2 feather = max(vec2(0.65), 0.5 * fwidth(inside));
	vec2 coverage = smoothstep(-feather, feather, inside);
	float mask = coverage.x * coverage.y * (1.0 - smoothstep(0.988, 1.012, abs(u)));
	float diameter = max(0.04, sqrt(max(0.0, 1.0 - pow(clamp(-q.y / 30.0, 0.0, 1.0), 2.0))));
	float angle = asin(clamp(u / diameter, -1.0, 1.0));
	float canal_phase = 19.0 * angle + 1.5 * h;
	float canal = pow(0.5 + 0.5 * cos(canal_phase), 9.0);
	// At the sides of the bell several canals converge within one sample.
	canal = mix(canal, 0.185, smoothstep(1.0, 2.8, fwidth(canal_phase)));
	float hatching = pow(0.5 + 0.5 * cos(23.0 * h - 3.7 * angle), 10.0);
	float top_rim = exp(-0.45 * abs(q.y - top));
	float bottom_rim = exp(-0.65 * abs(q.y - lip));
	float inner_rim = exp(-0.68 * abs(q.y + 4.5 * arch));
	float gleam = exp(-dot((q - vec2(-8.0, -22.0)) / vec2(19.0, 6.0), (q - vec2(-8.0, -22.0)) / vec2(19.0, 6.0)));
	float light = 0.10 + 0.25 * arch * (1.0 - h) + 0.3 * canal + 0.14 * hatching * canal + 0.4 * gleam + 0.65 * top_rim + 0.77 * bottom_rim + 0.28 * inner_rim;
	float grain = (noise2(speck + vec2(31.0)) - 0.5) * 0.065;
	vec3 shell = mix(bell_shadow, bell_light, clamp(light + grain, 0.0, 1.0));
	shell = mix(shell, rim_glint, smoothstep(0.80, 1.15, light));
	rgb = mix(rgb, shell, mask);
	COLOR = vec4(rgb, 1.0);
}
