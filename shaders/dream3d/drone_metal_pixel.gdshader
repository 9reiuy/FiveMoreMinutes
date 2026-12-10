shader_type spatial;
// Pixel metal for robotic units & drones: preserves 32-texel swatch language
// with analytical panel bevels, brushed grain relief, and chipped edge reflection.
render_mode blend_mix, depth_draw_always, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/surface_relief.gdshaderinc"
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform sampler2D pixel_texture : source_color, filter_nearest, repeat_enable;
uniform vec4 base_color : source_color = vec4(0.6, 0.6, 0.6, 1.0);
uniform bool object_space = true;
uniform bool glow = false;
uniform bool face_hierarchy = true;
uniform float metallic_amount : hint_range(0.0, 1.0) = 0.85;
uniform float roughness_amount : hint_range(0.0, 1.0) = 0.32;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.55;
uniform float paint_amount : hint_range(0.0, 1.0) = 0.0;

varying vec3 pattern_position;
varying vec3 pattern_normal;
varying vec3 world_normal;

void vertex() {
	vec3 scale = vec3(
		length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz)
	);
	pattern_position = object_space ? VERTEX * scale : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	pattern_normal = normalize(object_space ? NORMAL : (MODEL_NORMAL_MATRIX * NORMAL));
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = abs(pattern_normal);
	bool is_top = n.y > max(n.x, n.z);
	vec2 uv = is_top ? pattern_position.xz : (n.x > n.z ? pattern_position.zy : pattern_position.xy);
	vec3 texel = texture(pixel_texture, uv).rgb;
	vec3 albedo = base_color.rgb * texel;
	float texel_luma = dot(texel, vec3(0.299, 0.587, 0.114));

	// Brushed metal micro-grain, weathering mottle & panel-edge bevels.
	float brush = sbw_noise(vec2(uv.x * 48.0, uv.y * 9.0));
	float mottle = sbw_fbm(uv * 5.2 + vec2(3.1, 7.9));
	vec3 bv = sbw_grid_bevel(uv, vec2(0.32, 0.32), 0.005, 0.016, 0.34);
	// Also chamfer along geometric UV face borders so box silhouettes catch specular!
	vec2 uv_edge = min(UV, vec2(1.0) - UV);
	float box_edge = 1.0 - smoothstep(0.015, 0.085, min(uv_edge.x, uv_edge.y));
	float chip = max(bv.z, box_edge) * smoothstep(0.36, 0.78, sbw_noise(uv * 16.0 + vec2(4.2, 11.7)));

	if (face_hierarchy) {
		albedo *= pattern_normal.y > 0.55 ? 1.16 : (pattern_normal.y < -0.55 ? 0.68 : 0.84);
	}
	// Subtle wear & bright bare-steel edge rub along bevels.
	albedo *= mix(0.90, 1.08, mottle) * mix(0.94, 1.06, brush);
	albedo = mix(albedo, max(albedo * 1.48, vec3(0.42, 0.46, 0.50)), chip * 0.55);

	// Derive crisp surface relief from swatch seams/rivets + panel bevel + box border chamfer.
	float seam_height = (texel_luma - 0.5) * 0.010 + (brush - 0.5) * 0.003;
	NORMAL = surface_relief_normal(NORMAL, VERTEX, seam_height);
	vec2 border_slope = sign(UV - vec2(0.5)) * smoothstep(0.84, 0.99, abs(UV * 2.0 - vec2(1.0))) * 0.30;
	vec3 world_bv = is_top
		? vec3(bv.x + border_slope.x, 0.0, bv.y + border_slope.y)
		: (n.x > n.z ? vec3(0.0, bv.y + border_slope.y, bv.x + border_slope.x) : vec3(bv.x + border_slope.x, bv.y + border_slope.y, 0.0));
	NORMAL = sbw_apply_world_slope(NORMAL, world_bv, mat3(VIEW_MATRIX));

	float roughness_varied = clamp(roughness_amount + (1.0 - texel_luma) * 0.24 + (mottle - 0.5) * 0.14 - chip * 0.18, 0.12, 0.96);
	ALBEDO = albedo;
	METALLIC = clamp(mix(metallic_amount * (1.0 - paint_amount), 0.90, chip * 0.65), 0.0, 0.95);
	ROUGHNESS = sbw_aa_roughness(NORMAL, mix(roughness_varied, clamp(0.54 - chip * 0.24, 0.20, 0.86), paint_amount));
	SPECULAR = clamp(mix(specular_amount, 0.72, chip * 0.60), 0.12, 0.78);
	CLEARCOAT = paint_amount * (1.0 - chip) * 0.26;
	CLEARCOAT_ROUGHNESS = 0.28;
	if (glow) {
		EMISSION = albedo * 1.4;
	}
}
