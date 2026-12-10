// Split the lower end of a printed stroke as on the employee check-in tube.
float bios_stroke_end(sampler2D feed, vec2 uv, vec2 texel, vec3 response) {
	float ink = dot(textureLod(feed, uv, 0.0).rgb, response);
	float below = dot(textureLod(feed, uv + vec2(0.0, texel.y), 0.0).rgb, response);
	return ink * (1.0 - 0.85 * below);
}

vec3 bios_rgb_feet(sampler2D feed, vec2 uv, vec2 texel, float spread, float drop, vec3 response) {
	vec2 source = uv - vec2(0.0, drop * texel.y);
	vec2 shift = vec2(spread * texel.x, 0.0);
	float red = bios_stroke_end(feed, source - shift, texel, response);
	float green = bios_stroke_end(feed, source, texel, response);
	float blue = bios_stroke_end(feed, source + shift, texel, response);
	return vec3(max(red - 0.67 * blue, 0.0), 0.62 * green, max(blue - 0.67 * red, 0.0));
}
