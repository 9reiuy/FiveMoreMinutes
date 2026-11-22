shader_type canvas_item;
render_mode unshaded;

// Filter only the terminal's own 640 x 360 feed. The scene warming up behind it
// never enters the phosphor, even on a fully black part of the tube.
varying vec4 canvas_tint;

void vertex() {
	canvas_tint = COLOR;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius2 = dot(p, p);
	vec2 tube = 0.5 + 0.5 * p * (1.0 + 0.034 * radius2);
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 ink = texture(TEXTURE, tube).rgb;
	float scan = 0.93 + 0.07 * cos(tube.y / px.y * TAU);
	float roll = 1.0 - smoothstep(0.0, 0.095, abs(tube.y - fract(TIME * 0.16)));
	float grain = fract(dot(fract(FRAGCOORD.xy * vec2(0.06711, 0.00584)), vec2(52.9829)) + floor(TIME * 12.0) * 0.37);
	vec3 glass = vec3(0.007, 0.031, 0.018) * (0.7 + grain * 0.3 + roll * 0.25);
	vec3 light = ink * scan;
	float edge = max(abs(tube.x - 0.5), abs(tube.y - 0.5));
	float mask = 1.0 - smoothstep(0.493, 0.501, edge);
	COLOR = vec4((glass + light) * (1.0 - 0.25 * radius2) * mask * canvas_tint.rgb, canvas_tint.a);
}
