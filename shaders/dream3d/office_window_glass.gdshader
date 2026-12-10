shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/architecture_cutaway.gdshaderinc"
void vertex() { architecture_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (architecture_cutaway && architecture_visibility(architecture_world) < 0.5) { discard; }
	float fresnel = pow(1.0 - max(dot(normalize(NORMAL), VIEW), 0.0), 4.0);
	ALBEDO = mix(vec3(.32, .44, .46), vec3(.68, .78, .80), fresnel * 0.55);
	ROUGHNESS = 0.09;
	METALLIC = 0.14;
	SPECULAR = 0.72;
	CLEARCOAT = 0.82;
	CLEARCOAT_ROUGHNESS = 0.07;
	ALPHA = clamp(0.18 + fresnel * 0.34, 0.16, 0.54);
}
