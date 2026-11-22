shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float age = 1.0;
uniform float radius = 0.75;
uniform bool continuous = false;
uniform vec4 outer_color : source_color = vec4(1.0, 0.886, 0.420, 1.0);
uniform vec4 inner_color : source_color = vec4(1.0, 0.541, 0.165, 1.0);
varying vec2 floor_point;

void vertex() {
	floor_point = VERTEX.xz;
}

float ring_band(float distance, float elapsed, float lifetime, vec2 extent, float thickness) {
	float life = max(1.0 - elapsed / lifetime, 0.0);
	float rim = mix(extent.x, extent.y, 1.0 - life * life * life) * radius;
	if (continuous) {
		float width = thickness * life + 0.015;
		return life * exp(-1.65 * pow(abs(distance - rim) / width, 2.0));
	}
	return step(abs(distance - rim), thickness * life + 0.015) * life;
}

void fragment() {
	vec2 cell = floor(floor_point / 0.055);
	vec2 point = (cell + 0.5) * 0.055;
	float grain = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
	float distance = length(point) + (grain - 0.5) * 0.046;
	if (continuous) {
		float angle = atan(floor_point.y, floor_point.x + 0.00001);
		distance = length(floor_point) + 0.012 * sin(7.0 * angle + age * 3.0);
	}
	float outer = ring_band(distance, age, 0.34, vec2(0.45, 2.7), 0.069);
	float inner = ring_band(distance, age, 0.22, vec2(0.30, 1.6), 0.046);
	ALPHA = max(outer, inner) * (continuous ? 1.0 : step(0.20, grain));
	if (ALPHA < 0.006) {
		discard;
	}
	ALBEDO = mix(inner_color.rgb, outer_color.rgb, step(inner, outer)) * 2.2;
}
