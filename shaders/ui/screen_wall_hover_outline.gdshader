shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

uniform bool show_line = false;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float angle = float(INSTANCE_ID) * (TAU / 8.0);
	float pixels = max(1.0, VIEWPORT_SIZE.y / 360.0);
	clip.xy += vec2(cos(angle), sin(angle)) * pixels * (2.0 / VIEWPORT_SIZE) * clip.w;
	POSITION = clip;
}

void fragment() {
	if (!show_line) discard;
	ALBEDO = vec3(1.65);
	ALPHA = 1.0;
}
