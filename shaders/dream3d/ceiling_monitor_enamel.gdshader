shader_type spatial;

uniform sampler2D enamel : source_color, filter_nearest_mipmap, repeat_disable;

void fragment() {
	ALBEDO = texture(enamel, UV).rgb;
	ROUGHNESS = 0.88;
	METALLIC = 0.03;
	SPECULAR = 0.12;
}
