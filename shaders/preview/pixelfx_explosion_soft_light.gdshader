shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform bool draw_embers = false;
varying flat vec4 flight;

void vertex() {
	flight = INSTANCE_CUSTOM;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 point = MODEL_MATRIX[3].xyz;
	float width = length(MODEL_MATRIX[0].xyz);
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y);
	if (draw_embers) {
		vec3 trail = -MODEL_MATRIX[2].xyz;
		float span = length(trail);
		vec3 across = cross(trail, INV_VIEW_MATRIX[2].xyz);
		if (flight.z < 0.75 && length(across) > 0.0001) {
			float overlap = flight.z > 0.25 ? min(0.20 * span, 0.32 * width) : 0.0;
			point += normalize(across) * width * 1.35 * p.x + normalize(trail) * (span + overlap) * p.y;
		} else {
			point += (right * p.x + up * p.y) * width * 1.50;
		}
	} else {
		point += (right * p.x + up * p.y) * width * 3.0;
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(point, 1.0);
}

void fragment() {
	vec2 p = 2.0 * UV - 1.0;
	if (draw_embers) {
		float edge = max(0.0, 1.0 - dot(p, p));
		float heat = (1.0 - flight.x) * (1.0 - 0.32 * UV.y);
		ALBEDO = mix(vec3(1.7, 0.12, 0.013), vec3(8.4, 3.5, 0.81), heat * heat);
		if (flight.z > 0.25 && flight.z < 0.75) {
			float profile = exp(-3.4 * p.x * p.x) * (1.0 - smoothstep(0.72, 1.0, abs(p.x)));
			ALPHA = profile * (1.0 - smoothstep(0.93, 1.0, abs(p.y))) * 0.72;
		} else {
			ALPHA = edge * edge;
		}
	} else {
		float r = length(p);
		float core = exp(-13.0 * r * r);
		float rays = exp(-34.0 * min(abs(p.x), abs(p.y))) * exp(-3.5 * r);
		ALBEDO = mix(vec3(8.0, 2.3, 0.38), vec3(20.0, 13.5, 6.0), core);
		ALPHA = (core + 0.35 * rays) * (1.0 - smoothstep(0.68, 1.0, r))
			* (1.0 - 0.70 * smoothstep(0.10, 0.28, flight.x));
	}
}
