shader_type fog;

uniform float concentration = .05;
uniform float height_falloff = 2.0;
uniform vec3 scattering : source_color = vec3(.70, .78, .83);

void fog() {
	vec3 edge = min(UVW, 1.0 - UVW);
	float boundary = smoothstep(0., .105, edge.x) * smoothstep(0., .155, edge.z);
	float floor_fade = smoothstep(0., .055, UVW.y);
	float upper_fade = 1.0 - smoothstep(.72, 1.0, UVW.y);
	float profile = floor_fade * upper_fade * exp2(-height_falloff * UVW.y);
	// Slow air across an irregular depth field. Light sources supply all glow.
	vec2 p = WORLD_POSITION.xz;
	float drift = TIME * .13;
	float eddies = .84 + .10 * sin(dot(p, vec2(.22, .34)) - drift);
	eddies += .10 * sin(dot(p, vec2(-.46, .19)) + drift * .68 + UVW.y * 2.2);
	DENSITY = concentration * boundary * profile * eddies;
	ALBEDO = scattering;
}
