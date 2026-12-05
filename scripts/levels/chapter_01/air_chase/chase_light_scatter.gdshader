shader_type fog;

uniform float concentration = .034;
uniform vec2 source_radius = vec2(.12, .10);
uniform vec3 scattering : source_color = vec3(.77, .83, .89);

void fog() {
	float distance_along = UVW.z;
	vec2 radius = mix(source_radius, vec2(.48), distance_along);
	float edge = length((UVW.xy - vec2(.5)) / radius);
	float inside = 1.0 - smoothstep(.36, 1.0, edge);
	float ends = smoothstep(.015, .23, distance_along) * (1.0 - smoothstep(.64, .99, distance_along));
	DENSITY = concentration * inside * ends;
	ALBEDO = scattering;
	EMISSION = vec3(0.0);
}
