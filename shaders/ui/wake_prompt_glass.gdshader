shader_type canvas_item;
render_mode unshaded;

// Origin and scale of the source drawing, in its own 640x360 pixel coordinates.
uniform vec3 print_geometry = vec3(247.68, 171.72, 0.962);
// New glyph x, fraction settled, held-line echo and cursor echo.
uniform vec4 print_state = vec4(-100.0, 1.0, 0.0, 0.0);
uniform vec3 block_memory = vec3(0.0);
uniform float text_width = 72.0;
uniform float glyph_width = 24.0;

// Light remaining at the last excited glass positions after the block moves on.
float block_trace(vec2 p) {
	vec2 first = max(abs(p - vec2(-3.0, 6.5)) - vec2(2.8, 6.0), vec2(0.0));
	vec2 last = max(abs(p - vec2(text_width + 30.0, -1.5)) - vec2(2.5, 4.0), vec2(0.0));
	float slope = text_width + mix(11.0, 29.0, clamp((p.y + 1.0) / 16.0, 0.0, 1.0));
	vec2 shear = max(abs(p - vec2(slope, 8.0)) - vec2(3.5, 4.5), vec2(0.0));
	vec3 edges = vec3(length(first), length(last), length(shear));
	return dot(vec3(1.0) - smoothstep(vec3(0.0), vec3(6.0), edges), block_memory);
}

void fragment() {
	// Reproduce the framing of the original terminal close-up on this independent layer.
	vec2 uv = (UV - 0.5) / vec2(1.120, 1.143) + 0.5;
	vec2 texel = TEXTURE_PIXEL_SIZE;
	vec2 unit = texel * print_geometry.z;
	vec2 p = (uv / texel - print_geometry.xy) / print_geometry.z;
	vec3 light = vec3(0.0);
	if (p.x > -28.0 && p.x < text_width + 56.0 && p.y > -23.0 && p.y < 26.0) {
		float progress = print_state.y;
		float newest = step(print_state.x - 2.0, p.x) * (1.0 - step(print_state.x + glyph_width, p.x));
		float attack = newest * (1.0 - progress);
		float scan = smoothstep(-11.0, 10.0, p.y);
		float unsettled = smoothstep(progress - 0.18, progress + 0.18, scan) * attack;
		vec2 source = uv + unit * vec2(2.7, -1.8) * unsettled;
		vec3 core = textureLod(TEXTURE, source, 0.0).rgb;

		// The three gun images land at different offsets on an incoming stroke.
		float feet = smoothstep(1.5, 7.5, p.y) * (1.0 - smoothstep(12.0, 21.0, p.y));
		float cursor_zone = max(1.0 - step(0.0, p.x), step(print_state.x + glyph_width - 2.0, p.x));
		float key_flash = (1.0 - smoothstep(0.12, 1.0, progress)) * max(newest, cursor_zone);
		float pulse = max(key_flash, max(print_state.z, print_state.w * cursor_zone));
		float strength = max(feet * (0.07 + 0.79 * pulse), cursor_zone * print_state.w * 0.48);
		float spread = 0.75 + 1.15 * pulse;
		float drop = 0.85 + 2.65 * pulse;
		vec3 separated = vec3(
			textureLod(TEXTURE, source - unit * vec2(spread, drop), 0.0).r,
			textureLod(TEXTURE, source - unit * vec2(0.0, drop * 0.60), 0.0).r,
			textureLod(TEXTURE, source - unit * vec2(-spread, drop * 0.58), 0.0).r);
		// The warm phosphor persists below the narrower green and blue leading edges.
		vec3 afterglow = vec3(separated.r, 0.30 * separated.r + 0.31 * separated.g,
			0.22 * separated.r + 0.40 * separated.b);
		vec3 ink = max(core, afterglow * strength);
		if (dot(block_memory, vec3(1.0)) > 0.0) {
			vec3 memory = vec3(block_trace(p - vec2(1.3, 1.5)), block_trace(p),
				block_trace(p + vec2(1.2, 0.6)));
			ink = max(ink, memory * vec3(0.84, 0.23, 0.25));
		}

		vec2 halo = texel * 1.75;
		vec3 nearby = textureLod(TEXTURE, source + halo, 0.0).rgb
			+ textureLod(TEXTURE, source - halo, 0.0).rgb
			+ textureLod(TEXTURE, source + vec2(halo.x, -halo.y), 0.0).rgb
			+ textureLod(TEXTURE, source + vec2(-halo.x, halo.y), 0.0).rgb;
		light = 1.11 * pow(ink, vec3(0.80)) + 0.021 * nearby;
	}
	COLOR = vec4(light, 1.0);
}
