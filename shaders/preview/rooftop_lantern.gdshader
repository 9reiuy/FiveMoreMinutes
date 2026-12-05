shader_type spatial;

uniform sampler2D paper_fibre : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D shop_print : source_color, filter_linear_mipmap_anisotropic;
varying vec3 globe_point;

void vertex() {
	globe_point = VERTEX;
}

void fragment() {
	float body = pow(max(0.0, sin(UV.y * PI)), 0.7);
	float fold = UV.y * 16.0;
	float ribs = 1.0 - smoothstep(0.018, 0.105 + fwidth(fold) * 0.45, abs(fract(fold + 0.5) - 0.5));
	float seam = 1.0 - smoothstep(0.018, 0.075, abs(fract(UV.x * 8.0 + 0.5) - 0.5));
	float grain = texture(paper_fibre, UV * vec2(3.0, 1.75)).r;
	float translucence = body * (0.80 + grain * 0.25) * (1.0 - ribs * 0.48 - seam * 0.12);
	// Ink follows the curved upper face of the paper. The mesh also supplies the cap and fringe in 3D.
	vec3 direction = normalize(globe_point);
	float angle = atan(direction.x, direction.z) + 0.34;
	float latitude = asin(clamp(direction.y, -1.0, 1.0));
	vec2 print_uv = vec2(angle/1.82, (0.54-latitude)/1.17) + 0.5;
	float ink = 0.0;
	if (all(greaterThan(print_uv,vec2(0.0))) && all(lessThan(print_uv,vec2(1.0)))) {
		vec2 atlas_uv = (vec2(77.0,600.0) + print_uv*vec2(102.0,97.0))/vec2(768.0);
		ink = smoothstep(0.08,0.54,texture(shop_print,atlas_uv).r);
	}
	ALBEDO = mix(mix(vec3(0.12, 0.011, 0.008), vec3(0.58, 0.050, 0.017), translucence),vec3(0.043,0.010,0.007),ink);
	EMISSION = vec3(1.20, 0.105, 0.022) * translucence * (0.32 + 0.62 * body) * (1.0-ink*0.94);
	ROUGHNESS = 0.88;
	SPECULAR = 0.12;
}
