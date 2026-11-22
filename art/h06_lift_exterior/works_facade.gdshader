shader_type spatial;
render_mode unshaded;
#include "res://art/h06_lift_exterior/window_coverage.gdshaderinc"

uniform vec4 plate_color : source_color = vec4(0.14, 0.165, 0.17, 1.0);
uniform vec4 lamp_color : source_color = vec4(0.42, 0.48, 0.44, 1.0);
uniform float panel_width = 12.0;
uniform float floor_height = 4.0;
uniform float lit_fraction : hint_range(0.0, 1.0) = 0.17;
uniform float joints : hint_range(0.0, 1.0) = 0.55;
varying vec3 metres;
varying vec3 face;

float noise_cell(vec2 p) {
	vec3 h = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

void vertex() {
	// Physical metres keep the joints and access decks in scale on fitted modules.
	metres = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(face);
	vec2 local = vec2(abs(n.x) > abs(n.z) ? metres.z : metres.x, metres.y);
	vec2 plate = local / vec2(panel_width, floor_height);
	vec2 id = floor(plate);
	float upright = 1.0 - smoothstep(0.32, 0.81, abs(n.y));
	float bay = noise_cell(vec2(id.x, floor(id.y * 0.25)));
	float deck_joint = city_window_coverage(plate.y, 0.15, 0.055) * upright;
	float upright_joint = city_window_coverage(plate.x, 0.08, 0.018) * upright;
	float grazing = 0.58 + 0.47 * max(dot(n, normalize(vec3(-0.49, 0.58, 0.70))), 0.0);
	float panel_value = mix(0.8, 1.11, bay) * (1.0 - joints * max(deck_joint, upright_joint));
	float lit_suite = smoothstep(1.0 - lit_fraction, 1.0, noise_cell(id + vec2(5.0, 71.0)));
	float slots = city_window_coverage(plate.y, 0.65, 0.082) * city_window_coverage(plate.x, 0.49, 0.35);
	float separation = 1.0 - city_window_coverage(plate.x * 5.0, 0.05, 0.075);
	ALBEDO = plate_color.rgb * grazing * panel_value + lamp_color.rgb * lit_suite * slots * separation * upright;
}
