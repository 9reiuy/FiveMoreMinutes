shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 half_bounds = vec3(0.35, 0.29, 0.88);
uniform float power : hint_range(0.0, 2.0) = 0.0;
uniform float flow_time = 0.0;
uniform vec3 core_tint : source_color = vec3(0.78, 0.95, 1.0);
uniform vec3 plume_tint : source_color = vec3(0.23, 0.66, 1.0);
instance uniform float flow_phase = 0.0;

varying vec3 local_surface;

void vertex() {
	local_surface = VERTEX;
}

float hash_cell(vec3 cell) {
	vec3 p = fract(cell * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float flow_noise(vec3 point) {
	vec3 cell = floor(point);
	vec3 part = fract(point);
	vec3 weight = part * part * (3.0 - 2.0 * part);
	float low_a = mix(hash_cell(cell), hash_cell(cell + vec3(1.0, 0.0, 0.0)), weight.x);
	float low_b = mix(hash_cell(cell + vec3(0.0, 1.0, 0.0)), hash_cell(cell + vec3(1.0, 1.0, 0.0)), weight.x);
	float high_a = mix(hash_cell(cell + vec3(0.0, 0.0, 1.0)), hash_cell(cell + vec3(1.0, 0.0, 1.0)), weight.x);
	float high_b = mix(hash_cell(cell + vec3(0.0, 1.0, 1.0)), hash_cell(cell + vec3(1.0, 1.0, 1.0)), weight.x);
	return mix(mix(low_a, low_b, weight.y), mix(high_a, high_b, weight.y), weight.z);
}

// Return the densities of the hot core and the expanding outer exhaust.
vec2 sample_plume(vec3 point, float jet_length, float throttle) {
	float along = (half_bounds.z - point.z) / jet_length;
	if (along <= 0.0 || along >= 1.0) {
		return vec2(0.0);
	}
	float flow = flow_time * 18.0 + flow_phase;
	vec2 bend = vec2(sin(along * 8.5 - flow), cos(along * 10.1 - flow * 0.81));
	bend *= 0.065 * along * along;
	vec2 cross_section = point.xy - bend;
	float noise = flow_noise(vec3(cross_section * 18.0 + vec2(flow_phase, 0.0), along * 8.0 - flow * 0.7));
	float radius = (0.093 + 0.162 * along) * mix(0.76, 1.0, throttle);
	radius *= mix(1.0, 0.72 + 0.53 * noise, smoothstep(0.06, 0.52, along));
	vec2 radial = cross_section / (radius * vec2(1.0, 0.83));
	float r = dot(radial, radial);
	float attachment = smoothstep(0.0, 0.061, along);
	float core = exp(-r * 7.4) * (1.0 - smoothstep(0.12, 0.44, along));
	core *= attachment * (0.78 + 0.41 * noise);
	float tail = 1.0 - smoothstep(0.40 + 0.14 * noise, 0.98, along);
	float outer = exp(-r * 2.45) * (1.0 - smoothstep(0.75, 1.32, r));
	outer *= attachment * tail * mix(0.30, 1.32, smoothstep(0.14, 0.86, noise));
	return vec2(core, outer);
}

void fragment() {
	mat4 to_local = inverse(MODEL_MATRIX);
	vec3 origin = (to_local * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 ray = normalize(local_surface - origin);
	vec3 safe_ray = mix(vec3(0.00001), ray, greaterThan(abs(ray), vec3(0.00001)));
	vec3 t0 = (-half_bounds - origin) / safe_ray;
	vec3 t1 = (half_bounds - origin) / safe_ray;
	vec3 lower = min(t0, t1);
	vec3 upper = max(t0, t1);
	float enter = max(0.0, max(max(lower.x, lower.y), lower.z));
	float leave = min(min(upper.x, upper.y), upper.z);

	// Clip the integral against the opaque car, floor and garage walls.
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
	#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
	#endif
	vec4 world_depth = INV_VIEW_MATRIX * INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 opaque = (to_local * vec4(world_depth.xyz / world_depth.w, 1.0)).xyz;
	leave = min(leave, dot(opaque - origin, ray));
	if (leave <= enter) {
		discard;
	}

	float throttle = clamp(power * 0.5, 0.0, 1.0);
	float plume_length = mix(0.26, half_bounds.z * 1.92, pow(throttle, 0.76));
	plume_length *= 0.96 + 0.035 * sin(flow_time * 24.0 + flow_phase);
	const int ray_steps = 14;
	float step_length = (leave - enter) / float(ray_steps);
	vec2 density = vec2(0.0);
	for (int i = 0; i < ray_steps; i++) {
		vec3 point = origin + ray * (enter + (float(i) + 0.5) * step_length);
		density += sample_plume(point, plume_length, throttle);
	}
	density *= step_length;

	vec3 radiance = density.x * core_tint * 25.0 + density.y * plume_tint * 7.1;
	ALPHA = smoothstep(0.0, 0.29, power) * mix(0.52, 1.0, throttle);
	if (dot(radiance, radiance) * ALPHA < 0.000045) {
		discard;
	}
	ALBEDO = radiance;
}
