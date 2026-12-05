shader_type spatial;
render_mode diffuse_burley;

varying vec2 garden;

void vertex() {
	garden = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float groove(float phase) {
	float aa = clamp(fwidth(phase), 0.015, 0.34);
	return 1.0 - smoothstep(0.105 - aa * 0.4, 0.105 + aa, abs(fract(phase + 0.5) - 0.5));
}

void fragment() {
	vec2 p = garden;
	float rake = p.y * 6.2 + 0.118 * sin(p.x * 1.83) + 0.098 * sin(p.x * 0.65 + p.y * 1.07);
	float lines = groove(rake) * 0.66;
	vec2 west = (p - vec2(-2.56, -0.79)) * vec2(0.89, 1.31);
	vec2 east = (p - vec2(1.97, 1.07)) * vec2(0.96, 1.25);
	float r1 = length(west);
	float r2 = length(east);
	lines = mix(lines, groove(r1 * 6.9), 1.0 - smoothstep(1.10, 1.88, r1));
	lines = mix(lines, groove(r2 * 7.3), 1.0 - smoothstep(0.85, 1.49, r2));
	float grit = sin(p.x * 106.0 + cos(p.y * 41.0)) * sin(p.y * 89.0 + sin(p.x * 29.0));
	float contact = max(1.0 - smoothstep(0.18, 0.79, r1), 1.0 - smoothstep(0.17, 0.64, r2));
	float shade = 0.91 + 0.10 * sin(p.x * 0.54 - p.y * 0.67) - lines * 0.235 + grit * 0.026;
	shade *= 1.0 - 0.16 * contact;
	vec3 sand = mix(vec3(0.35, 0.40, 0.33), vec3(0.54, 0.54, 0.43),
		0.5 + 0.5 * sin(p.x * 0.34 + p.y * 0.54));
	ALBEDO = sand * shade;
	ROUGHNESS = 0.96;
	SPECULAR = 0.08;
	EMISSION = ALBEDO * 0.060;
}
