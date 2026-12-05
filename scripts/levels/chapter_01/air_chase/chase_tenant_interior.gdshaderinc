// Each tenant has a painted back wall, two returns and a separate furnishing plane.
// Layers have independent mip chains. An oblique view sees the nearest wall through the sash.
uniform sampler2DArray night_rooms : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;

vec3 tenant_room(vec2 aperture, vec2 ray_per_metre, vec2 footprint, float design, float seed) {
	vec2 opening = vec2(.84, .82);
	vec2 start = vec2(.08, .11) + aperture * opening;
	vec2 slope = ray_per_metre * opening;
	if (seed > .53) {
		start.x = 1.0 - start.x;
		slope.x = -slope.x;
	}
	vec2 edge = step(vec2(0.0), slope);
	vec2 to_edge = abs(edge - start) / max(abs(slope), vec2(.0001));
	float depth = mix(1.15, 1.86, seed);
	float travel = min(depth, min(to_edge.x, to_edge.y));
	vec2 hit = clamp(start + slope * travel, vec2(0.0), vec2(1.0));
	float lod = max(0.0, log2(max(.001, max(footprint.x * 128.0, footprint.y * 96.0))) + .22);
	vec3 room;
	if (travel < depth && to_edge.y < to_edge.x) {
		// A downward-looking camera sees the floor. High windows expose the ceiling and its inset light.
		float strip = 1.0 - smoothstep(.045, .12 + footprint.x, abs(hit.x - .49));
		strip *= smoothstep(.14, .36, travel / depth);
		room = slope.y > 0.0 ? vec3(.15, .145, .137) + vec3(.51, .47, .37) * strip : vec3(.091, .080, .072);
	} else {
		float face = 0.0;
		vec2 uv = vec2(hit.x, 1.0 - hit.y);
		if (travel < depth) {
			face = slope.x > 0.0 ? 2.0 : 1.0;
			uv.x = slope.x > 0.0 ? 1.0 - travel / depth : travel / depth;
		}
		room = textureLod(night_rooms, vec3(uv, design + face * 8.0), lod).rgb;
	}
	room *= mix(.67, 1.0, smoothstep(0.0, .45, travel));
	float props_depth = mix(.28, .45, seed);
	vec2 props_uv = start + slope * props_depth;
	float show = smoothstep(props_depth - .025, props_depth + .025, travel);
	vec4 props = textureLod(night_rooms, vec3(props_uv.x, 1.0 - props_uv.y, design + 24.0), lod);
	return mix(room, props.rgb, props.a * show);
}

