shader_type canvas_item;
render_mode unshaded;

uniform vec2 screen_size = vec2(640.0, 360.0);
uniform vec2 aim_center = vec2(320.0, 180.0);
uniform float aim_weight : hint_range(0.0, 1.0) = 0.0;
uniform vec4 mark_color : source_color = vec4(0.83, 0.91, 0.94, 1.0);
uniform vec4 shooter_eyes = vec4(0.0);

void fragment() {
	vec2 point = UV * screen_size - aim_center;
	float radius = min(screen_size.x, screen_size.y) * 0.265;
	float distance_from_center = length(point);
	float outside = smoothstep(radius - 2.5, radius + 4.0, distance_from_center);
	float rim = 1.0 - smoothstep(1.0, 4.5, abs(distance_from_center - radius));
	float lens_shade = smoothstep(radius * 0.5, radius, distance_from_center) * (1.0 - outside);
	vec2 eye_delta = (UV * screen_size - shooter_eyes.xy) / max(shooter_eyes.zw, vec2(1.0));
	float eye_readability = step(0.5, shooter_eyes.z) * (1.0 - smoothstep(0.52, 1.0, length(eye_delta)));
	float shade = max(outside * mix(0.78, 0.22, eye_readability), max(rim * 0.66, lens_shade * 0.10));
	vec3 shade_color = mix(vec3(0.025, 0.036, 0.061), vec3(0.11, 0.19, 0.25), rim * 0.33);
	vec2 axis = abs(point);
	float start = 1.0 + fwidth(distance_from_center);
	float horizontal = (1.0 - smoothstep(0.38, start, axis.y)) * smoothstep(12.0, 14.0, axis.x) * (1.0 - smoothstep(27.0, 29.0, axis.x));
	float vertical = (1.0 - smoothstep(0.38, start, axis.x)) * smoothstep(12.0, 14.0, axis.y) * (1.0 - smoothstep(27.0, 29.0, axis.y));
	float mark = max(horizontal, vertical);
	COLOR = vec4(mix(shade_color, mark_color.rgb, mark), max(shade, mark * 0.95) * aim_weight);
}
