shader_type fog;

uniform sampler3D weather : filter_linear, repeat_enable;
uniform vec3 origin;
uniform vec3 direction = vec3(0.0, -1.0, 0.0);
uniform float beam_length = 30.0;
uniform float opening = 0.107;
uniform float density = 0.032;
uniform float edge_response = 0.26;
uniform vec4 mist : source_color = vec4(0.77, 0.86, 0.94, 1.0);

void fog() {
	vec3 from_lens = WORLD_POSITION - origin;
	float depth = dot(from_lens, direction);
	float progress = clamp(depth / beam_length, 0.0, 1.0);
	float radial = sqrt(max(dot(from_lens, from_lens) - depth * depth, 0.0));
	float radius = radial / max(0.30, depth * opening);
	float start = smoothstep(0.03, 0.95, depth);
	float finish = 1.0 - smoothstep(0.78, 1.0, progress);
	float penumbra = (1.0 - smoothstep(0.24, 0.98, radius)) * edge_response;
	float core = (1.0 - smoothstep(0.14, 0.64, radius)) * 0.78;

	// Wind shears the suspended spray. Only the real fixtures light this volume.
	vec3 field = WORLD_POSITION * vec3(0.18, 0.35, 0.18);
	field.xz += vec2(0.021, -0.014) * TIME;
	float fine_spray = texture(weather, field).r;
	float sheared_spray = texture(weather, field * vec3(0.42, 0.74, 0.47) + vec3(0.0, 0.19, 0.27)).r;
	float spray = mix(0.66, 1.26, smoothstep(0.28, 0.78, fine_spray * 0.35 + sheared_spray * 0.65));
	float near_lens = mix(2.20, 0.74, smoothstep(0.10, 0.72, progress));
	DENSITY = density * start * finish * (penumbra + core) * spray * near_lens;
	ALBEDO = mist.rgb;
}
