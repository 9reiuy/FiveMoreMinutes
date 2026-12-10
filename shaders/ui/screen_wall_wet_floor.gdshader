shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform sampler2D concrete_roughness : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D concrete_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 concrete_color : source_color = vec4(0.23, 0.25, 0.27, 1.0);
varying vec2 ground_position;

void vertex() {
	ground_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 uv = ground_position * 0.56;
	float grain = texture(concrete_roughness, uv).r;
	float wear = texture(concrete_roughness, ground_position * 0.18 + vec2(0.27, 0.68)).r;
	// The worn-concrete scan is low contrast. Its grain breaks the water film
	// into glossy patches and the exposed aggregate scatters their edges.
	float damp = 1.0 - smoothstep(0.527, 0.552, mix(wear, grain, 0.55));
	ALBEDO = concrete_color.rgb * mix(1.0, 0.42, damp);
	ROUGHNESS = mix(0.43, 0.038, damp);
	SPECULAR = mix(0.24, 0.82, damp);
	vec2 slope = texture(concrete_normal, uv).rg * 2.0 - 1.0;
	vec3 normal = normalize(vec3(slope * mix(10.0, 4.0, damp), 1.0));
	NORMAL_MAP = normal * 0.5 + 0.5;
	if (damp > 0.12) {
		// Rare, ultra-delicate ceiling-drip rings shimmering gently inside wet CRT reflections.
		vec2 drip = sbw_rain_ripples(ground_position, TIME, 0.48, 0.75, 0.78, 0.24 * damp);
		NORMAL = sbw_apply_world_slope(NORMAL, vec3(drip.x, 0.0, drip.y), mat3(VIEW_MATRIX));
	}
	ROUGHNESS = sbw_aa_roughness(NORMAL, ROUGHNESS);
}
