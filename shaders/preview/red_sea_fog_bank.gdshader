shader_type fog;

uniform sampler3D curl : filter_linear, repeat_enable;
uniform float density = 0.01;
uniform vec4 window_scatter : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void fog() {
	vec3 local = UVW * 2.0 - 1.0;
	float margin = dot(local, local * vec3(1.0, 1.12, 1.0));
	float envelope = 1.0 - smoothstep(0.30, 1.0, margin);
	vec3 drift = WORLD_POSITION * vec3(0.009, 0.027, 0.013);
	drift.xz += vec2(-0.0008, 0.00034) * TIME;
	float dense = texture(curl, drift).r;
	float wisp = texture(curl, drift * 2.34 + vec3(0.37,0.5,0.11)).r;
	float mist = envelope * smoothstep(0.22, 0.70, dense * 0.73 + wisp * 0.27);
	DENSITY = density * mist;
	ALBEDO = vec3(0.36, 0.44, 0.54);
	// A trace of nightlight follows the actual wisps and disappears at the volume's edge.
	EMISSION = (vec3(0.005, 0.009, 0.015) + window_scatter.rgb) * mist;
}
