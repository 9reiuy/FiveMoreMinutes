shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D body_texture : source_color, filter_nearest, repeat_disable;
// RG holds the short pile slopes, B its brushed lay and A its material mask.
uniform sampler2D nap_texture : filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec3 dye = texture(body_texture, UV).rgb;
	vec4 nap = texture(nap_texture, UV);
	float pile = nap.a;

	// Build the cloth frame from the actual unwrap, including the mirrored fins.
	vec3 across_x = cross(dFdy(VERTEX), NORMAL);
	vec3 across_y = cross(NORMAL, dFdx(VERTEX));
	vec3 along = across_x * dFdx(UV).x + across_y * dFdy(UV).x;
	vec3 around = across_x * dFdx(UV).y + across_y * dFdy(UV).y;
	along *= inversesqrt(max(dot(along, along), 1e-18));
	around *= inversesqrt(max(dot(around, around), 1e-18));
	vec2 slope = (nap.rg * 2.0 - 1.0) * (0.26 * pile);
	NORMAL = normalize(NORMAL + along * slope.x + around * slope.y);

	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.65);
	float lay = nap.b * 2.0 - 1.0;
	float against_pile = 0.5 + 0.5 * dot(along, VIEW);
	float pale = smoothstep(0.30, 0.75, dot(dye, vec3(0.2126, 0.7152, 0.0722)));
	float sheen = grazing * (0.12 + 0.24 * against_pile) * (1.0 - 0.72 * pale);
	ALBEDO = dye * (1.0 + pile * (lay * 0.22 + sheen - 0.035));
	ROUGHNESS = mix(0.71, 0.97, pile);
	SPECULAR = mix(0.22, 0.055, pile);
	RIM = pile * (0.065 + 0.035 * nap.b) * (1.0 - 0.74 * pale);
	RIM_TINT = 0.88;
}
