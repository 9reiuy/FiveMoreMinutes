shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
instance uniform float phase = 0.0;
void vertex() {
	vec3 scale_v = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= scale_v;
}
void fragment() {
	float r = length(UV - vec2(0.5))*2.0;
	float core = 1.0-smoothstep(0.08,0.25,r);
	float halo = pow(max(1.0-r,0.0),2.8);
	float pulse = mix(0.51,1.0,smoothstep(-0.55,0.24,sin(TIME*1.23+phase)));
	ALBEDO = vec3(1.32,0.29,0.071) * pulse;
	ALPHA = clamp(core+0.29*halo,0.0,1.0);
}
