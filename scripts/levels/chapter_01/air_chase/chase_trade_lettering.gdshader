shader_type spatial;
render_mode cull_back, shadows_disabled, specular_disabled;

uniform sampler2D trade_signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec4 paint = texture(trade_signs, UV);
	float light = smoothstep(.055, .93, paint.a);
	ALBEDO = paint.rgb * .84;
	EMISSION = paint.rgb * light * 1.26;
	ROUGHNESS = mix(.72, .38, light);
}
