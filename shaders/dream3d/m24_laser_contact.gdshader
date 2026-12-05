shader_type spatial;
// The hit is already clipped to the first blocker. The marker reads over the
// contact surface and the character's separate outline planes.
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

void fragment() {
	float radius = length(UV - vec2(0.5)) * 2.0;
	float core = 1.0 - smoothstep(0.23, 0.48, radius);
	float halo = exp(-radius * radius * 4.5) * (1.0 - smoothstep(0.75, 1.0, radius));
	ALBEDO = mix(vec3(1.50, 0.036, 0.018), vec3(2.42, 0.081, 0.031), core);
	ALPHA = max(core * 0.97, halo * 0.29);
}
