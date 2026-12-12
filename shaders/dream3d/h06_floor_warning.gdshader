shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

uniform vec2 half_size = vec2(1.0);
uniform bool corridor = false;
uniform bool stencilled = false;
uniform float charge : hint_range(0.0, 1.0) = 0.0;
uniform float cleared_lane : hint_range(0.0, 1.0) = 0.0;
const float MARGIN = 0.28;
const vec3 SIGNAL_RED = vec3(0.96, 0.012, 0.029);
varying vec2 ground_point;
varying float raised_edge;
varying float edge_height;

float projection_height() {
	float half_width = min(half_size.x, half_size.y);
	return clamp(half_width * (corridor ? 0.55 : 0.66), 0.16, corridor ? 0.56 : 0.72);
}

void vertex() {
	vec2 footprint = half_size * 2.0;
	vec2 padded = footprint + vec2(MARGIN * 2.0);
	// Use local +Z for travel. The edge sits on the same footprint as the ground outline.
	raised_edge = 1.0 - step(0.5, abs(NORMAL.y));
	edge_height = VERTEX.y;
	ground_point = VERTEX.xz * padded;
	if (raised_edge > 0.5) {
		ground_point = VERTEX.xz * footprint;
		VERTEX.xz = VERTEX.xz * (footprint + vec2(0.16 * edge_height)) / padded;
		VERTEX.y *= projection_height();
	}
}

float stripe(float phase, float radius) {
	float footprint = fwidth(phase);
	float d = abs(fract(phase) - 0.5);
	float width = clamp(footprint * 0.5, 0.014, 0.19);
	float band = 1.0 - smoothstep(radius - width, radius + width, d);
	return mix(band, radius * 2.0, smoothstep(0.45, 0.88, footprint));
}

float caution_triangle(vec2 at, float aa) {
	float triangle = max(abs(at.x) * 1.65 + at.y - 0.24, -at.y - 0.19);
	float silhouette = 1.0 - smoothstep(-aa, aa, triangle);
	float stroke = (1.0 - smoothstep(0.024, 0.024 + aa, abs(at.x)))
		* smoothstep(-0.047 - aa, -0.047, at.y) * (1.0 - smoothstep(0.085, 0.085 + aa, at.y));
	float point = 1.0 - smoothstep(0.027, 0.027 + aa, length(at + vec2(0.0, 0.108)));
	return silhouette * (1.0 - max(stroke, point));
}

void fragment() {
	vec2 p = ground_point;
	float travel = (p.y / half_size.y + 1.0) * 0.5;
	float ahead = cleared_lane > 0.0 ? smoothstep(cleared_lane - 0.018, cleared_lane + 0.008, travel) : 1.0;
	if (raised_edge > 0.5) {
		float h = clamp(edge_height, 0.0, 1.0);
		float source = exp(-h * 5.4);
		float veil = 1.0 - smoothstep(0.22, 1.0, h);
		float slats = stripe((p.x + p.y - h * projection_height() * 1.25) / 0.96, 0.29);
		float crest = 1.0 - smoothstep(0.014, 0.050 + fwidth(h) * 0.26, abs(h - 0.78));
		float opacity = (0.065 + slats * 0.23) * veil + source * 0.26 + crest * 0.09;
		ALBEDO = mix(SIGNAL_RED * 0.15, SIGNAL_RED, max(max(slats * 0.94, source * 0.62), crest * 0.69));
		EMISSION = SIGNAL_RED * (source * 0.48 + slats * veil * 0.18 + crest * 0.22);
		ALPHA = opacity * ahead;
	} else {
		vec2 box = abs(p) - half_size;
		float d = length(max(box, vec2(0.0))) + min(max(box.x, box.y), 0.0);
		float aa = clamp(fwidth(d) * 0.72, 0.007, 0.15);
		float inside = 1.0 - smoothstep(-aa, aa, d);
		float armed = 1.0 - smoothstep(charge - 0.075, charge + 0.075, travel);
		float across_zone = half_size.y > half_size.x * 1.35
			? p.x - 0.62 * p.y : p.y + 0.62 * p.x;
		float band_pitch = clamp(min(half_size.x, half_size.y) * 0.70, 0.59, 1.06);
		if (!corridor) {
			float rim = 1.0 - smoothstep(0.019, 0.053 + aa, abs(d));
			float halo = exp(-abs(d) * 12.0) * (1.0 - smoothstep(0.16, MARGIN, abs(d)));
			float bands = stripe(across_zone / band_pitch, 0.29);
			ALBEDO = mix(vec3(0.12, 0.005, 0.012), SIGNAL_RED, max(bands * 0.69, rim));
			EMISSION = SIGNAL_RED * (0.42 * rim + 0.075 * halo + bands * inside * 0.048);
			ALPHA = min(0.92, inside * (0.12 + bands * 0.155 + armed * 0.045) + rim * 0.76 + halo * 0.10);
		} else {
			float bands = stripe(across_zone / band_pitch, 0.29);
			float width = half_size.x;
			float across = width - abs(p.x);
			float pitch = clamp(width * 0.19, 0.095, 0.142);
			float row = (across - 0.024) / pitch;
			vec2 grid = vec2(row, p.y / 0.23 + mod(floor(row), 2.0) * 0.5);
			float dot_edge = clamp(max(fwidth(row), fwidth(p.y / 0.23)) * 0.26, 0.060, 0.28);
			float dot_shape = 1.0 - smoothstep(0.17, 0.33 + dot_edge, length(fract(grid) - vec2(0.5)));
			float rails = smoothstep(0.0, 0.046, across) * (1.0 - smoothstep(2.34, 2.80, row));
			float running = 0.68 + 0.32 * smoothstep(0.1, 1.0, sin(p.y * 2.5 - TIME * 2.7));
			float lights = dot_shape * rails * running;
			float perimeter = 1.0 - smoothstep(0.012, 0.038 + aa, abs(d));
			float arrow = abs(fract((p.y + 0.66 * abs(p.x)) / 2.9) - 0.5) * 2.9;
			float chevrons = (1.0 - smoothstep(0.049, 0.089 + aa, arrow)) * (1.0 - smoothstep(0.33, 0.48, abs(p.x))) * inside;
			float end_bands = bands * smoothstep(half_size.y - 0.85, half_size.y - 0.36, abs(p.y))
				* smoothstep(0.28, 0.40, across) * inside;
			float symbols = 0.0;
			if (stencilled) {
				chevrons *= smoothstep(1.40, 1.78, abs(p.y));
				symbols = max(caution_triangle(p + vec2(0.0, 1.10), aa), caution_triangle(p - vec2(0.0, 1.10), aa)) * inside;
				bands *= mix(0.22, 1.0, smoothstep(0.52, 1.15, abs(p.y)));
			}
			float marks = max(symbols * 0.82, max(chevrons * 0.38, end_bands * 0.46));
			float signal = clamp(lights * 0.88 + marks + perimeter * 0.10, 0.0, 1.0);
			vec3 plate = mix(vec3(0.025, 0.015, 0.021), SIGNAL_RED * 0.38, bands * 0.68);
			ALBEDO = mix(plate, SIGNAL_RED, max(signal, perimeter * 0.42));
			EMISSION = SIGNAL_RED * (lights * (0.39 + armed * 0.22) + perimeter * 0.07 + marks * 0.24);
			ALPHA = min(0.90, (0.23 + bands * 0.082) * inside + signal * 0.67 + perimeter * 0.31) * ahead;
		}
	}
}
