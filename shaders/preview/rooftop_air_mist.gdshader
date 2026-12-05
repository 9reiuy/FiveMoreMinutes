shader_type fog;

uniform float concentration = 0.08;
uniform vec3 scattering : source_color = vec3(0.58, 0.68, 0.74);

void fog() {
	vec3 e = min(UVW, 1.0 - UVW);
	float edge = smoothstep(0.0, 0.25, e.x) * smoothstep(0.0, 0.26, e.y) * smoothstep(0.0, 0.15, e.z);
	vec3 p = WORLD_POSITION;
	float eddies = 0.80 + 0.12 * sin(p.y * 0.91 + p.z * 0.40 + TIME * 0.16)
		+ 0.08 * sin(p.x * 0.79 - p.z * 0.32 - TIME * 0.13);
	DENSITY = concentration * edge * eddies;
	ALBEDO = scattering;
}
