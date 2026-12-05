shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec4 paper : source_color = vec4(0.92, 0.69, 0.41, 1.0);
uniform vec4 ink : source_color = vec4(0.29, 0.18, 0.15, 1.0);
uniform float lamp = 0.58;
uniform float print_strength = 0.0;
uniform float print_shift = 0.0;

float hill(float x, float center, float width) {
	float distance_to_peak = (x - center) / width;
	return exp(-distance_to_peak * distance_to_peak);
}

void fragment() {
	vec2 uv = UV;
	float weave = sin(uv.x * 204.0 + sin(uv.y * 29.0) * 2.0) *
		sin(uv.y * 176.0 + sin(uv.x * 16.0));
	float backlight = 1.0 - 0.21 * pow(abs(uv.x * 2.0 - 1.0), 1.5);
	backlight *= 0.86 + 0.14 * sin(uv.y * 3.14159);
	vec3 color = paper.rgb * (0.93 + 0.075 * backlight + weave * 0.022);
	float x = uv.x + print_shift;
	float far_ridge = 0.63 - 0.17 * hill(x, 0.28, 0.19) - 0.25 * hill(x, 0.71, 0.22)
		+ 0.019 * sin(x * 48.0) + 0.012 * sin(x * 93.0);
	float near_ridge = 0.81 - 0.22 * hill(x, 0.02, 0.29) - 0.12 * hill(x, 0.89, 0.12)
		- 0.064 * hill(x, 0.58, 0.32) + 0.016 * sin(x * 67.0);
	float distant_ink = smoothstep(far_ridge - 0.008, far_ridge + 0.014, uv.y) *
		(1.0 - smoothstep(0.69, 0.91, uv.y));
	float nearer_ink = smoothstep(near_ridge - 0.005, near_ridge + 0.009, uv.y);
	float pigment = clamp(distant_ink * 0.42 + nearer_ink * 0.79, 0.0, 1.0);
	float river = exp(-pow((uv.y - 0.91 + 0.018 * sin(x * 15.0)) * 68.0, 2.0));
	color = mix(color, ink.rgb, print_strength * pigment * (1.0 - river * 0.36));
	ALBEDO = color;
	ROUGHNESS = 0.90;
	SPECULAR = 0.15;
	EMISSION = color * (backlight * lamp);
}
