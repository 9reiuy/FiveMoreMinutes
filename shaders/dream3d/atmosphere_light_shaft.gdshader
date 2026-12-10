shader_type fog;

// Real-light-driven local volumetric mist & light-shaft medium.
// Strictly zero emission: invisible when scene lights are off, scatters real
// SpotLight3D/OmniLight3D beams & shadows cleanly without washing black backgrounds.

uniform float density : hint_range(0.0, 0.5) = 0.045;
uniform vec3 albedo : source_color = vec3(0.92, 0.96, 1.0);
uniform vec3 edge_feather = vec3(0.28, 0.22, 0.28);
uniform float drift_speed = 0.10;
uniform float vertical_bias : hint_range(-1.0, 1.0) = 0.0;
uniform int shape_mode = 0; // 0 = soft spotlight beam/cone, 1 = soft corridor/floor mist box

float hash3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash3(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash3(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash3(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash3(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash3(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash3(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash3(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash3(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

void fog() {
	vec3 uvw = clamp(UVW, vec3(0.0), vec3(1.0));
	float mask = 1.0;
	if (shape_mode == 0) {
		// Soft tapered vertical/angled shaft cone
		vec2 offset = uvw.xz * 2.0 - 1.0;
		float taper = mix(1.0, 0.48, uvw.y);
		float radial = 1.0 - smoothstep(0.20, 1.0, length(offset / max(taper, 0.15)));
		float y_fade = smoothstep(0.0, max(edge_feather.y, 0.05), uvw.y)
			* (1.0 - smoothstep(1.0 - max(edge_feather.y, 0.05), 1.0, uvw.y));
		mask = radial * y_fade;
	} else {
		// Soft feathered mist volume for rooms, alcoves, and low-lying floor haze
		vec3 edge = min(uvw, vec3(1.0) - uvw);
		vec3 fade = smoothstep(vec3(0.0), max(edge_feather, vec3(0.04)), edge);
		mask = fade.x * fade.y * fade.z;
	}

	// Vertical density distribution (negative = denser near floor, positive = denser near ceiling)
	float v_grad = 1.0;
	if (vertical_bias < -0.01) {
		v_grad = mix(1.0, pow(1.0 - uvw.y, 1.5), -vertical_bias);
	} else if (vertical_bias > 0.01) {
		v_grad = mix(1.0, pow(uvw.y, 1.4), vertical_bias);
	}

	// Subtle slow drifting air-density wisps so shafts feel organic rather than geometric
	vec3 p = WORLD_POSITION * 0.42 + vec3(TIME * drift_speed, -TIME * drift_speed * 0.35, TIME * drift_speed * 0.55);
	float wisp = 0.72 + 0.48 * noise3(p);

	DENSITY = density * mask * v_grad * wisp;
	ALBEDO = albedo;
	EMISSION = vec3(0.0);
}
