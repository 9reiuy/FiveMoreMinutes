shader_type fog;

uniform sampler3D weather : filter_linear, repeat_enable;
uniform float extinction = 0.018;
uniform vec4 scatter : source_color = vec4(0.54, 0.66, 0.72, 1.0);
uniform vec4 night_bounce : source_color = vec4(0.21, 0.27, 0.30, 1.0);

void fog() {
	vec3 p = WORLD_POSITION * vec3(0.008, 0.021, 0.009);
	p.xz += vec2(-0.0014, 0.0006) * TIME;
	float swell = texture(weather, p).r;
	float eddy = texture(weather, 2.17 * p + vec3(0.34, 0.08, 0.72)).r;

	// The far end rises over the street. Offset the centreline with the wind.
	vec3 local = UVW * 2.0 - 1.0;
	float cross_street = abs(local.x - 0.32 * (swell - 0.5));
	float across = 1.0 - smoothstep(0.16, 0.98, cross_street);
	float along = 1.0 - smoothstep(0.44, 1.0, abs(local.z));
	float height = local.y - 0.26 * local.z - 0.9 * (swell - 0.5);
	float base = smoothstep(-0.97, -0.51, height);
	float lid = 1.0 - smoothstep(-0.04, 0.73, height - 0.64 * (eddy - 0.5));
	float mist = across * along * base * lid * mix(0.42, 1.0, smoothstep(0.24, 0.72, swell));
	// Street light pools below the inversion and fades towards the roofline.
	float lit = 1.0 - smoothstep(-0.35, 0.54, height);
	DENSITY = extinction * mist;
	ALBEDO = scatter.rgb;
	EMISSION = night_bounce.rgb * mist * mix(0.23, 1.0, lit);
}
