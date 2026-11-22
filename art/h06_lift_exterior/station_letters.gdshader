shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform sampler2D tubing : filter_nearest_mipmap_anisotropic, repeat_disable;
uniform vec4 enamel : source_color = vec4(.105, .143, .16, 1.);
uniform vec4 cool_lamp : source_color = vec4(.70, .92, .98, 1.);
uniform vec4 warm_lamp : source_color = vec4(.91, .39, .25, 1.);
uniform float cool_drive = 3.8;
uniform float warm_drive = 2.4;

void fragment() {
	vec3 mask = texture(tubing, UV).rgb;
	ALBEDO = enamel.rgb * (.59 + .37 * mask.b);
	ROUGHNESS = .81;
	SPECULAR = .13;
	EMISSION = mask.r * cool_lamp.rgb * cool_drive + mask.g * warm_lamp.rgb * warm_drive;
}
