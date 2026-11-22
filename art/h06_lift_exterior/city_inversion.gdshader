shader_type fog;

// Denser wisps sit in the lee of the terraces. Their boundary is in world
// metres, so roofs and moving traffic cross it at their actual depth.
uniform float extinction = 0.004;
uniform vec3 radiance = vec3(0.045, 0.13, 0.21);
uniform float district_light = 280.0;
uniform float wind_offset = 0.0;

float lattice(vec2 p) {
	vec3 h = fract(p.xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float drift(vec2 p) {
	vec2 i = floor(p);
	vec2 t = smoothstep(vec2(0.), vec2(1.), fract(p));
	return mix(mix(lattice(i), lattice(i + vec2(1,0)), t.x),
			mix(lattice(i + vec2(0,1)), lattice(i + 1.), t.x), t.y);
}

void fog() {
	vec3 p = UVW * 2.0 - 1.0;
	vec2 wind = WORLD_POSITION.xz / vec2(116., 83.) + vec2(TIME * .003 + wind_offset, wind_offset);
	float cloud = .68 * drift(wind) + .32 * drift(wind * 2.55 + 5.4);
	p.y += (cloud - .5) * .65;
	float edge = 1. - smoothstep(.12, 1., dot(p*p, vec3(.92, 1., .93)));
	float mass = edge * smoothstep(.16, .83, cloud);
	DENSITY = extinction * mass;
	ALBEDO = vec3(.54, .69, .82);
	EMISSION = radiance * district_light * DENSITY;
}
