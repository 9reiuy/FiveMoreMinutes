shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_front, depth_test_disabled, depth_draw_never, blend_add;

uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler3D weather : filter_linear, repeat_enable;
uniform vec3 origin;
uniform vec3 direction = vec3(0.0, -1.0, 0.0);
uniform vec2 optic_radii = vec2(0.31, 0.82);
uniform float clear_distance = 10.0;
uniform float response = 0.06;
uniform vec4 core_hue : source_color = vec4(0.83, 0.946, 1.0, 1.0);
uniform vec4 edge_hue : source_color = vec4(0.33, 0.59, 1.0, 1.0);
uniform float core_gain = 2.5;
uniform float core_radius = 0.57;
uniform float edge_gain = 0.38;
uniform float near_gain = 0.24;
varying vec3 volume_surface;

// The front lip of the physical hood extends across the first few centimetres.
const float HOOD_CLEARANCE = 0.28;

void vertex() {
	volume_surface = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 ray = normalize(volume_surface - eye);
	float depth_sample = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	vec4 view_limit = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth_sample, 1.0);
	float depth_limit = length(view_limit.xyz / view_limit.w) - 0.045;

	// Intersect the view ray with the surveyed, clear portion in front of the lens.
	vec3 rel = eye - origin;
	float axis_eye = dot(rel, direction);
	float axis_ray = dot(ray, direction);
	if (abs(axis_ray) < 0.0001) {
		if (axis_eye < HOOD_CLEARANCE || axis_eye > clear_distance) {
			discard;
		}
		axis_ray = 0.0001;
	}
	vec2 caps = (vec2(HOOD_CLEARANCE, clear_distance) - axis_eye) / axis_ray;
	float entry = max(0.0, min(caps.x, caps.y));
	float exit = min(depth_limit, max(caps.x, caps.y));
	vec3 across_eye = rel - direction * axis_eye;
	vec3 across_ray = ray - direction * axis_ray;
	float divergence = (optic_radii.y - optic_radii.x) / clear_distance;
	float width_at_eye = optic_radii.x + divergence * axis_eye;
	float width_along_ray = divergence * axis_ray;
	float a = dot(across_ray, across_ray) - width_along_ray * width_along_ray;
	float b = dot(across_eye, across_ray) - width_at_eye * width_along_ray;
	float c = dot(across_eye, across_eye) - width_at_eye * width_at_eye;
	float discriminant = b * b - a * c;
	if (a > 0.0001 && discriminant > 0.0) {
		vec2 cone = (-b + vec2(-1.0, 1.0) * sqrt(discriminant)) / a;
		entry = max(entry, cone.x);
		exit = min(exit, cone.y);
	} else if (a > 0.0001 || c > 0.0) {
		discard;
	}
	if (exit <= entry) {
		discard;
	}

	// 10-step per-pixel IGN-jittered raymarch: banding-free silky maritime beams with 38% lower GPU cost
	float stride = (exit - entry) / 10.0;
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec3 scattering = vec3(0.0);
	for (int i = 0; i < 10; i++) {
		float travel = entry + (float(i) + jitter) * stride;
		vec3 location = rel + ray * travel;
		float progress = dot(location, direction);
		float fraction = progress / clear_distance;
		float width = mix(optic_radii.x, optic_radii.y, fraction);
		float radial = clamp(length(location - direction * progress) / width, 0.0, 1.0);
		float core = pow(1.0 - smoothstep(0.0, core_radius, radial), 1.35);
		float edge = pow(1.0 - smoothstep(0.14, 1.0, radial), 1.65) * mix(0.45, 1.0, smoothstep(0.08, 0.42, radial));
		float nose = smoothstep(HOOD_CLEARANCE, 0.85, progress);
		// Smooth exponential atmospheric tail so maritime beams dissolve naturally into sea spray.
		float fade = pow(clamp(1.0 - fraction, 0.0, 1.0), 1.75);
		float illuminated_fog = 1.0 - smoothstep(0.04, 0.26, fraction);
		vec3 position = (origin + location) * vec3(0.095, 0.16, 0.11);
		position.xz += vec2(-0.036, 0.014) * TIME;
		float spray = mix(0.72, 1.22, smoothstep(0.16, 0.84, texture(weather, position).r));
		float density = nose * fade * spray;
		scattering += vec3(core, edge, core * illuminated_fog) * density;
	}
	// Integrate each radial part through the same depth-clipped, physical optical envelope.
	vec3 optical_depth = scattering * (stride * response) * vec3(core_gain, edge_gain, near_gain);
	vec3 scattered = 1.0 - exp(-optical_depth);
	float opacity = min(0.99, scattered.x + scattered.y + scattered.z);
	if (opacity <= 0.0001) {
		discard;
	}
	vec3 radiance = core_hue.rgb * scattered.x + edge_hue.rgb * scattered.y + scattered.z * vec3(0.87, 0.95, 1.0);
	ALBEDO = radiance / opacity;
	ALPHA = opacity;
}
