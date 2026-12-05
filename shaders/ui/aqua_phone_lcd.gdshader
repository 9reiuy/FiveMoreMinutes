shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, ambient_light_disabled;

#include "res://shaders/ui/phone_environment_sampling.gdshaderinc"

uniform sampler2D lcd_texture : source_color, filter_linear, repeat_disable;
instance uniform float lcd_power : hint_range(0.0, 1.0) = 1.0;
instance uniform float lcd_page_gain : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec3 lcd = texture(lcd_texture, UV).rgb;
	vec2 centre = UV * 2.0 - 1.0;
	// A shallow crown spreads real lamp reflections across the cover glass.
	vec3 n = normalize(NORMAL + TANGENT * centre.x * 0.036 - BINORMAL * centre.y * 0.022);
	NORMAL = n;
	vec3 v = normalize(VIEW);
	vec3 direction = (INV_VIEW_MATRIX * vec4(reflect(-v, n), 0.0)).xyz;
	float incidence = clamp(dot(n, v), 0.0, 1.0);
	float edge = smoothstep(0.64, 1.34, length(centre));
	float polarizer = (1.0 - edge * 0.045) * mix(0.83, 1.0, incidence);
	// Light from the room and light from the LCD contribute independently, even on dark pages.
	ALBEDO = vec3(0.018, 0.022, 0.027) + lcd * lcd_power * 0.43;
	ROUGHNESS = 0.38;
	METALLIC = 0.0;
	SPECULAR = 0.38;
	CLEARCOAT = 0.18;
	CLEARCOAT_ROUGHNESS = 0.29;
	float reflectance = mix(0.072, 0.23, pow(1.0 - incidence, 3.0));
	EMISSION = lcd * lcd_power * lcd_page_gain * 0.64 * polarizer + phone_environment(direction, 0.24) * reflectance;
}
