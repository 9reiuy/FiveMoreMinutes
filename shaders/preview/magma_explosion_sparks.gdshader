shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// Razor-sharp geometric needle sparks & radial lance rays (Reference Frames 3 & 4).
// Straight biconical spike silhouette: blazing white core + vivid fiery orange rim.

uniform float age = 0.0;
uniform float starburst_tint = 0.0;

varying vec4 particle;

void vertex() {
	particle = INSTANCE_CUSTOM;
}

void fragment() {
	float birth = particle.y;
	float life = max(particle.z, 0.04);
	float t = age - birth;
	if (t < 0.0 || t >= life) {
		discard;
	}
	float fade = smoothstep(0.0, 0.015, t) * (1.0 - smoothstep(life * 0.55, life, t));

	vec2 p = UV - vec2(0.5);
	float py = clamp(abs(p.y * 2.0), 0.0, 1.0);
	float half_width = mix(0.46, 0.01, pow(py, 0.72));
	float norm_x = abs(p.x * 2.0) / max(half_width, 0.005);
	float shape = max(norm_x, py);

	float alpha = (1.0 - smoothstep(0.84, 1.0, shape)) * fade;
	if (alpha < 0.02) {
		discard;
	}

	float core = 1.0 - smoothstep(0.45, 0.65, norm_x + py * 0.25);
	vec3 edge_col = mix(vec3(3.2, 0.85, 0.08), vec3(2.6, 0.48, 2.3), starburst_tint * 0.45);
	vec3 white_col = vec3(6.0, 5.6, 4.8);

	ALBEDO = mix(edge_col, white_col, core);
	ALPHA = alpha;
}
