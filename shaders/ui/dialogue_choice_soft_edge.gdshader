shader_type canvas_item;
render_mode unshaded;

uniform vec2 row_size = vec2(153.0, 24.0);
uniform float selected = 0.0;
uniform float disabled = 0.0;
uniform vec3 accent = vec3(0.96, 0.97, 0.96);

vec4 over(vec4 underneath, vec3 tint, float opacity) {
	return vec4(tint * opacity, opacity) + underneath * (1.0 - opacity);
}

void fragment() {
	vec2 p = UV * row_size;
	float aa = max(0.24, fwidth(p.x) * 0.55);
	float edge_x = 10.0;
	float radius = 4.0;
	vec2 half_extent = vec2((row_size.x - edge_x) * 0.5, row_size.y * 0.5 - 1.0);
	vec2 center = vec2(edge_x + half_extent.x, row_size.y * 0.5);
	vec2 q = abs(p - center) - (half_extent - radius);
	float sdf = min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - radius;
	float body = 1.0 - smoothstep(-aa, aa, sdf);
	float along = clamp((p.x - edge_x) / max(1.0, row_size.x - edge_x), 0.0, 1.0);
	float fill_alpha = body * (1.0 - smoothstep(0.04, 0.99, along)) * mix(0.55, 0.73, selected);
	vec4 pixel = vec4(vec3(0.032, 0.035, 0.038) * fill_alpha, fill_alpha);
	float rim_width = mix(0.95, 1.45, selected);
	float rim = body * smoothstep(-rim_width - aa, -rim_width + aa, sdf);
	float rim_alpha = rim * (1.0 - smoothstep(0.08, 0.67, along)) * mix(0.33, 0.99, selected);
	pixel = over(pixel, mix(vec3(0.58, 0.60, 0.60), accent, selected), rim_alpha);

	float arrow_t = clamp((p.x - 0.9) / 6.7, 0.0, 1.0);
	float arrow_sdf = max(max(0.9 - p.x, p.x - 7.6), abs(p.y - center.y) - 3.8 * (1.0 - arrow_t));
	pixel = over(pixel, accent, selected * (1.0 - smoothstep(-aa, aa, arrow_sdf)));
	COLOR = vec4(pixel.rgb / max(pixel.a, 0.001), pixel.a * mix(1.0, 0.46, disabled) * COLOR.a);
}
