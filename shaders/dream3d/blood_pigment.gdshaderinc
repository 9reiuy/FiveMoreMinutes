// One lit pigment (#DF741E) for airborne drops, attached stains, pools and trails.
uniform float dark_glow_strength : hint_range(0.0, 0.6) = 0.42;
uniform float lit_glow_strength : hint_range(0.0, 1.5) = 0.0;
// Calibrated against the approved floor's native decal.
uniform float blood_direct_light_strength : hint_range(0.0, 1.0) = 0.33;
uniform vec4 blood_albedo : source_color = vec4(0.8745098, 0.4549020, 0.1176471, 1.0);

void light() {
	float incidence = max(dot(NORMAL, LIGHT), 0.0);
	vec3 received = LIGHT_COLOR * (ATTENUATION * incidence / PI);
	float amount = max(received.r, max(received.g, received.b));
	float lit_gate = smoothstep(0.015, 0.20, amount);
	vec3 local_glow = min(received, vec3(1.0)) * (lit_glow_strength * lit_gate);
	DIFFUSE_LIGHT += received * blood_direct_light_strength + local_glow;
}
