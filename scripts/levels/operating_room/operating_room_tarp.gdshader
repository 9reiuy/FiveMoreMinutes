shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform vec4 base_tint : source_color = vec4(0.241, 0.243, 0.248, 1.0);
uniform vec2 metre_span = vec2(2.70, 2.96);

const float TEXEL = 1.0 / 32.0;

float coating_grain(vec2 metres) {
	float warp = sbw_noise(metres * vec2(9.5, 37.0) + vec2(17.1, 5.9));
	float weft = sbw_noise(metres * vec2(34.0, 11.0) + vec2(3.8, 14.2));
	return warp * 0.65 + weft * 0.35;
}

void fragment() {
	vec2 metres = UV * metre_span;
	vec2 snapped = (floor(metres / TEXEL) + 0.5) * TEXEL;
	float footprint = max(length(dFdx(metres)), length(dFdy(metres)));
	float fibre_visibility = 1.0 - smoothstep(0.026, 0.073, footprint);
	float fibre = coating_grain(snapped) - 0.5;
	float pressed = clamp(COLOR.g, 0.0, 1.0);
	float folded = smoothstep(0.05, 0.64, COLOR.r);
	float coating_wear = sbw_fbm(snapped * vec2(3.10, 4.45) + vec2(8.1, 6.2));

	// The woven reinforcement shows through a little where the coating is strained.
	float evenness = mix(0.88, 1.13, coating_wear);
	float mottling = fibre * fibre_visibility * mix(0.20, 0.08, pressed);
	float binding = 1.0 + pressed * 0.060;
	float crease_wear = folded * mix(0.16, 0.34, coating_wear);
	ALBEDO = base_tint.rgb * (evenness + mottling) * binding * (1.0 + crease_wear);

	vec2 slopes = vec2(
		coating_grain(snapped - vec2(TEXEL, 0.0)) - coating_grain(snapped + vec2(TEXEL, 0.0)),
		coating_grain(snapped - vec2(0.0, TEXEL)) - coating_grain(snapped + vec2(0.0, TEXEL))
	);
	NORMAL = sbw_cotangent_normal(normalize(NORMAL), VERTEX, metres, vec3(0.5 + slopes * 0.5, 1.0),
		fibre_visibility * mix(0.20, 0.085, pressed));

	// A broad, weak reflection keeps the coated folds legible under the lamp.
	float roughness = 0.65 + (coating_wear - 0.5) * 0.09 + fibre * fibre_visibility * 0.08;
	roughness += pressed * 0.070 - folded * 0.048;
	ROUGHNESS = sbw_aa_roughness(NORMAL, clamp(roughness, 0.56, 0.82));
	SPECULAR = mix(mix(0.24, 0.34, folded), 0.18, pressed);
	METALLIC = 0.0;
}
