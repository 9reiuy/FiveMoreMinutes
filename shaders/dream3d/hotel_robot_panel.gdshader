shader_type spatial;
// Painted front panel for the hotel robot with recessed door-seam bevel relief,
// brushed enamel micro-variation, and chipped metallic edge catchlights.
render_mode blend_mix, depth_draw_always, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/surface_relief.gdshaderinc"
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform sampler2D panel_texture : source_color, filter_nearest, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float metallic_amount : hint_range(0.0, 1.0) = 0.28;
uniform float roughness_amount : hint_range(0.0, 1.0) = 0.44;
uniform vec2 panel_size = vec2(0.300, 0.900);

varying vec2 panel_uv;

void vertex() {
	panel_uv = vec2(
		VERTEX.x / panel_size.x + 0.5,
		0.5 - VERTEX.y / panel_size.y
	);
}

void fragment() {
	vec3 tex = texture(panel_texture, panel_uv).rgb;
	float luma = dot(tex, vec3(0.299, 0.587, 0.114));
	vec2 edge_d = min(panel_uv, vec2(1.0) - panel_uv);
	float border = 1.0 - smoothstep(0.015, 0.085, min(edge_d.x, edge_d.y));
	float mottle = sbw_fbm(panel_uv * vec2(8.0, 22.0) + vec2(3.1, 7.2));
	float chip = border * smoothstep(0.38, 0.78, sbw_noise(panel_uv * vec2(18.0, 48.0)));

	// Dark painted seams/recesses drive micro-relief, while edges chamfer cleanly.
	float height_v = (luma - 0.5) * 0.012 + (mottle - 0.5) * 0.002;
	NORMAL = surface_relief_normal(NORMAL, VERTEX, height_v);
	vec2 b_slope = sign(panel_uv - vec2(0.5)) * smoothstep(0.84, 0.99, abs(panel_uv * 2.0 - vec2(1.0))) * 0.30;
	NORMAL = sbw_apply_world_slope(NORMAL, vec3(b_slope.x, -b_slope.y, 0.0), mat3(VIEW_MATRIX));

	vec3 col = tex * tint.rgb * mix(0.92, 1.07, mottle);
	col = mix(col, max(col * 1.45, vec3(0.45, 0.48, 0.52)), chip * 0.55);
	ALBEDO = col;
	METALLIC = clamp(mix(max(metallic_amount, 0.24), 0.85, chip), 0.08, 0.90);
	ROUGHNESS = sbw_aa_roughness(NORMAL, clamp(roughness_amount + (1.0 - luma) * 0.22 + (mottle - 0.5) * 0.12 - chip * 0.20, 0.18, 0.90));
	SPECULAR = mix(0.44, 0.70, chip);
	CLEARCOAT = (1.0 - chip) * 0.34;
	CLEARCOAT_ROUGHNESS = 0.24;
}
