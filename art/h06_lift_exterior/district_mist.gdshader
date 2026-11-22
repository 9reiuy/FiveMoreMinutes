shader_type fog;

// Low, uneven layers of vapour sit between buildings. Coordinates are world
// metres so the lift passes individual banks and their silhouettes occlude them.
uniform float density = 0.014;
uniform vec3 scatter = vec3(0.52, 0.55, 0.52);
uniform vec3 city_glow = vec3(0.045, 0.118, 0.088);
uniform float district_bounce = 3.2;

void fog() {
	vec3 edge = smoothstep(vec3(0.0), vec3(0.18, 0.20, 0.24), UVW)
			* (1.0 - smoothstep(vec3(0.82, 0.15, 0.76), vec3(1.0), UVW));
	vec2 position = WORLD_POSITION.xz;
	float phase = TIME * 0.046;
	float bank = 0.52 + 0.23 * sin(dot(position, vec2(.049, .033)) + phase)
			+ 0.15 * sin(dot(position, vec2(-.021, .067)) - phase * .67)
			+ 0.10 * sin(position.y * .104 + sin(position.x * .057 + phase));
	float local_density = density * edge.x * edge.y * edge.z * (0.46 + bank);
	DENSITY = local_density;
	ALBEDO = scatter;
	EMISSION = city_glow * local_density * district_bounce;
}

