shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform vec4 roof_tint : source_color;
varying vec2 roof_metres;

void vertex() {
	roof_metres = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float basin = length(UV * 2.0 - 1.0) + 0.22 * (sbw_noise(roof_metres * 1.9) - 0.5);
	float water = 1.0 - smoothstep(0.72, 1.0, basin);
	// Expand the sampling footprint for the long city lens; unresolved rings fade into the sheen.
	vec2 slope = sbw_rain_ripples(roof_metres * 0.25, TIME, 1.0, 4.2, 0.36, 0.26);
	NORMAL = sbw_apply_world_slope(NORMAL, vec3(slope.x, 0.0, slope.y), mat3(VIEW_MATRIX));
	ALBEDO = vec3(0.008, 0.011, 0.013) + roof_tint.rgb * 0.017;
	ROUGHNESS = mix(0.31, 0.11, water);
	SPECULAR = 0.84;
	ALPHA = water * 0.86;
}
