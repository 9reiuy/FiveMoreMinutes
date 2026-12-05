shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, ambient_light_disabled;

#include "res://shaders/ui/phone_environment_sampling.gdshaderinc"
uniform sampler2D lcd_texture : source_color, filter_linear, repeat_disable;

void fragment() {
	vec2 centre = UV * 2.0 - 1.0;
	// Keep the polished rim equally wide on both axes of the handset glass.
	vec2 edge_distance = min(UV, 1.0 - UV) * vec2(1.0, 2.49 / 1.40);
	vec2 lip = 1.0 - smoothstep(vec2(0.002), vec2(0.035), edge_distance);
	vec2 slope = centre * vec2(0.035, 0.025) + sign(centre) * lip * 0.46;
	vec3 n = normalize(NORMAL + TANGENT * slope.x - BINORMAL * slope.y);
	NORMAL = n;

	vec3 v = normalize(VIEW);
	vec3 reflected_direction = mat3(INV_VIEW_MATRIX) * reflect(-v, n);
	float edge = max(lip.x, lip.y);
	float fresnel = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	float reflectance = mix(0.026 + 0.10 * edge, 0.60, fresnel);
	float roughness = mix(0.31, 0.22, edge);

	ALBEDO = vec3(0.003, 0.004, 0.006);
	ROUGHNESS = roughness;
	SPECULAR = 0.48;
	vec3 lcd = texture(lcd_texture, UV).rgb;
	EMISSION = lcd * (1.0 - 0.07 * edge) + phone_environment(reflected_direction, roughness) * reflectance;
}
