shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D incoming_picture : hint_default_black, repeat_disable, filter_nearest;
uniform float signal_time = 0.0;
uniform float signal_level : hint_range(0.0, 1.0) = 0.0;
uniform float band_y = 0.31;
uniform int burst = 0;

float noise_at(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

// One faulty scanline holds its sampled voltage for several pixels.
float dropout(vec2 pixel, float field, float pitch, float seed) {
	float row = pixel.y + seed;
	float shifted = pixel.x / pitch + noise_at(vec2(row, field)) * 9.0;
	float block = noise_at(vec2(floor(shifted), row) + vec2(field * 7.0, field * 2.0));
	float occupied = 1.0 - smoothstep(0.0, 0.071, fract(shifted) - (0.13 + 0.67 * block));
	return occupied * smoothstep(0.65, 0.92, block);
}

void fragment() {
	vec2 pixel = floor(FRAGCOORD.xy);
	float field = floor(signal_time * 36.0);
	float cut = float(burst);
	float row = noise_at(vec2(pixel.y, field));
	float center = band_y + 0.011 * sin(field + cut * 2.0);
	float belt = exp(-abs(UV.y - center) * 29.0);
	float echo_y = fract(center + 0.38);
	float echo = exp(-abs(UV.y - echo_y) * 92.0);
	float fine = dropout(pixel, field, 4.0, 14.0);
	float long_dash = dropout(pixel, field, 32.0, 38.0);
	float white = noise_at(pixel + vec2(field * 31.0, field * 9.0));
	float gaps = smoothstep(0.24, 0.84, row);
	float lines = (0.18 + belt + 0.43 * echo) * gaps * (0.43 * fine + 0.42 * long_dash);
	float grit = (0.004 + 0.048 * signal_level) * pow(white, 6.0);
	float beam = signal_level * lines + grit + 0.32 * long_dash * belt * signal_level * row;

	// As sync catches, a few displaced lines pick up the actual incoming number.
	// The intact number enters only on the subsequent locked field.
	if (burst >= 8) {
		float strip = 1.0 - smoothstep(0.003, 0.012, abs(UV.y - center));
		strip += 0.50 * (1.0 - smoothstep(0.002, 0.007, abs(UV.y - echo_y)));
		float slip = (noise_at(vec2(floor(pixel.y * 0.12), cut)) - 0.5) * 0.28;
		vec2 sample_uv = clamp(UV + vec2(slip, 0.025 * sin(cut)), vec2(0.0), vec2(1.0));
		vec3 picture = texture(incoming_picture, sample_uv).rgb;
		beam += max(picture.r, max(picture.g, picture.b)) * signal_level * strip * (0.32 + 0.55 * row);
	}

	COLOR = vec4(vec3(0.12, 0.94, 0.28) * beam, 1.0);
}
