shader_type sky;

// The inversion is lit from within the city. Above it the cloud deck turns steel blue.
float hash_point(vec2 p) {
	vec3 h = fract(p.xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float sky_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 t = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash_point(cell), hash_point(cell + vec2(1,0)), t.x),
			mix(hash_point(cell + vec2(0,1)), hash_point(cell + 1.), t.x), t.y);
}

void sky() {
	vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z), EYEDIR.y);
	float folds = .55 * sky_noise(uv * vec2(4., 13.) + vec2(1.7, 2.))
			+ .31 * sky_noise(uv * vec2(9., 27.) - 2.) + .14 * sky_noise(uv * vec2(21., 49.));
	float horizon = 1. - smoothstep(-.13, .27, uv.y + (folds - .5) * .13);
	float channel = exp(-6. * pow(uv.x - .14, 2.) - 85. * pow(uv.y - .012, 2.));
	vec3 vault = mix(vec3(.031, .052, .081), vec3(.100, .166, .206), horizon);
	COLOR = vault * (.75 + .44 * folds) + channel * vec3(.013, .029, .032);
}
