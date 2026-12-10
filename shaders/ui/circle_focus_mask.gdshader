shader_type canvas_item;
render_mode unshaded;

uniform float radius : hint_range(0.0, 1.6) = 0.0;
uniform float softness : hint_range(0.001, 0.08) = 0.023;

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 from_center = (UV - vec2(0.5)) * size / min(size.x, size.y);
	float feather = min(softness, max(radius * 0.7, 0.0001));
	float cover = smoothstep(radius - feather, radius + feather, length(from_center));
	COLOR = vec4(0.0, 0.0, 0.0, radius <= 0.0 ? 1.0 : cover);
}
