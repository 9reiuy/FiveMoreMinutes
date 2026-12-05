shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform sampler2DArray coachwork : source_color, filter_nearest_mipmap_anisotropic;
uniform sampler2D paint_relief : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
instance uniform float livery : hint_range(0.0,1.0) = .4;
instance uniform vec4 navigation_sockets;
varying flat vec2 fixture;
varying vec3 hull_point;
varying vec3 hull_normal;

void vertex() {
	fixture = UV2;
	hull_point = VERTEX;
	hull_normal = NORMAL;
}

// Filter the lens by its pixel footprint so a moving broadside lamp survives
// distance without flickering or growing into a halo.
float lens_coverage(vec2 offset, vec2 half_size) {
	vec2 footprint = max(fwidth(offset), vec2(.016));
	vec2 low = max(offset - footprint * .5, -half_size);
	vec2 high = min(offset + footprint * .5, half_size);
	vec2 coverage = max(high - low, vec2(0.0)) / footprint;
	return coverage.x * coverage.y;
}

void fragment() {
	vec3 paint = texture(coachwork,vec3(UV,round(fixture.y))).rgb;
	float panel = dot(paint,vec3(.26,.58,.16));
	float kind = round(fixture.x);
	vec3 enamel = mix(vec3(.031,.042,.049),vec3(.085,.088,.078),livery);
	ALBEDO = enamel * (.48 + .77 * panel);
	NORMAL_MAP = texture(paint_relief,UV).rgb;
	NORMAL_MAP_DEPTH = .15;
	ROUGHNESS = .76;
	SPECULAR = .11;
	if (kind == 1.) {
		ALBEDO = vec3(.012,.031,.038) * (.69+.52*panel);
		NORMAL_MAP_DEPTH = .015;
		ROUGHNESS = .43;
		SPECULAR = .23;
	}
	float belt_height = hull_point.y - navigation_sockets.x;
	float forward = lens_coverage(vec2(hull_point.z - navigation_sockets.y, belt_height), vec2(.37,.14));
	float aft = lens_coverage(vec2(hull_point.z - navigation_sockets.z, belt_height), vec2(.29,.13));
	float sidewall = smoothstep(.63,.88,abs(normalize(hull_normal).x))
		* smoothstep(.63,.75,abs(hull_point.x) / max(navigation_sockets.w,.01));
	vec3 forward_lens = vec3(.64,.91,1.0);
	vec3 rear_lens = vec3(1.0,.26,.099);
	if (kind == 3.) {
		EMISSION = mix(vec3(1.0,.92,.74),forward_lens,.45) * (.88+.59*panel);
	} else if (kind == 5. || kind == 6.) {
		EMISSION = rear_lens * (.94+.59*panel);
	} else if (kind == 0. || kind >= 8.) {
		// Each flank carries a cold forward lens and a warm aft lens at the
		// beltline. As opaque body details they share the hull's fog and depth.
		vec3 side_lens = forward_lens * (forward * 1.55) + rear_lens * (aft * 1.48);
		EMISSION = side_lens * sidewall * (.78+.22*panel);
	}
}
