shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

varying vec3 local_point;
varying vec3 local_normal;

void vertex() {
	local_point = VERTEX;
	local_normal = normalize(NORMAL);
}

void fragment() {
	vec3 pixel = floor(local_point * 32.0);
	float seam = mod(pixel.y, 8.0) == 0.0 ? 0.88 : 1.0;
	float luma = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	// Bright valve/nozzle/bracket pieces read as brushed metal; dark hose reads as matte rubber.
	float metal_part = smoothstep(0.22, 0.48, luma);
	float mottle = sbw_fbm(local_point.xy * 18.0 + local_point.zy * 14.0);
	ALBEDO = COLOR.rgb * seam * mix(0.92, 1.08, mottle);
	METALLIC = metal_part * 0.78;
	ROUGHNESS = sbw_aa_roughness(NORMAL, mix(0.84, 0.34, metal_part) + (1.0 - seam) * 0.14);
	SPECULAR = mix(0.16, 0.62, metal_part);
	EMISSION = ALBEDO * 0.04;
}
