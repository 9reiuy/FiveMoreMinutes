shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled, shadows_disabled;

void fragment() {
	float cross_section = abs(UV.y - 0.5) * 2.0;
	float core = exp(-cross_section * cross_section * 77.0);
	float halo = exp(-cross_section * cross_section * 5.2) * (1.0 - smoothstep(0.77, 1.0, cross_section));
	float shoulder = pow(max(0.0, sin(clamp(UV.x, 0.0, 1.0) * 3.14159265)), 1.35);
	float bright_patch = exp(-pow(abs(UV.x - 0.50) * 7.5, 2.0));
	float warm_center = clamp(shoulder * 0.54 + bright_patch * 0.47, 0.0, 1.0);
	vec3 outer_red = mix(vec3(0.90, 0.037, 0.022), vec3(1.18, 0.22, 0.10), warm_center);
	vec3 inner_light = mix(vec3(1.37, 0.16, 0.095), vec3(2.43, 1.47, 0.98), warm_center);
	ALBEDO = mix(outer_red, inner_light, core);
	ALPHA = (core * 0.67 + halo * 0.18) * mix(0.98, 0.64, UV.x);
}
