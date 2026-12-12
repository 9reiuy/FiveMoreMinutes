shader_type canvas_item;
render_mode unshaded, blend_disabled;
#include "res://shaders/ui/crt_fault_lines.gdshaderinc"

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float elapsed_seconds = 0.0;
uniform float fault_burst : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV;
	float t = clamp(progress, 0.0, 1.0);
	float tick = floor(elapsed_seconds * 25.0);
	if (fault_burst > 0.0) {
		p.x = fract(p.x + crt_tracking_shift(p.y, tick, fault_burst));
	}
	float strike = 1.0 - smoothstep(0.0, 0.115, t);
	vec2 cell = floor(p * vec2(640.0, 360.0));
	vec2 fault = crt_line_dropout(cell, tick, 0.92 - 0.14 * strike);

	// The deep blue fault field covers the scene from the first frame.
	float scan = mix(0.79, 1.0, mod(cell.y, 2.0));
	float grain = (crt_fault_hash(cell + vec2(tick * 4.0, tick * 7.0)) - 0.5) * 0.054;
	float roll = 1.0 - smoothstep(0.0, 0.062, crt_roll_distance(p.y, elapsed_seconds));
	float edge = clamp(dot(p - 0.5, p - 0.5) * 1.8, 0.0, 1.0);
	vec3 blue = vec3(0.022, 0.064, 0.28);
	blue += vec3(0.033, 0.106, 0.31) * (0.15 + 0.64 * strike + 0.42 * roll);
	blue += vec3(0.22, 0.58, 1.0) * (grain + fault.y * (0.18 + 0.24 * strike));
	if (fault_burst > 0.0) {
		float snow = crt_fault_hash(vec2(floor(cell.x * 0.58) + tick * 13.0, cell.y + tick * 5.0));
		float streak = step(0.83, crt_fault_hash(vec2(floor(cell.y * 0.5), tick + 31.0)));
		blue += vec3(0.10, 0.29, 0.88) * fault_burst * (0.21 + 0.35 * snow * snow + 0.25 * streak);
	}
	blue *= scan * (1.0 - 0.32 * edge) * (1.0 - 0.18 * fault.x);
	COLOR = vec4(clamp(blue, vec3(0.0), vec3(1.0)), 1.0);
}
