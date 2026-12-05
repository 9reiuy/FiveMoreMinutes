shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(1.0,0.82,0.62);
void vertex() {
	vec3 eye_position = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	VERTEX = eye_position + VERTEX * length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX,1.0);
}
void fragment() {
	vec2 r = UV - vec2(0.5);
	float radius = length(r);
	vec2 q = mat2(vec2(0.91,-0.42),vec2(0.42,0.91)) * r;
	float lens = exp(-radius * 13.0);
	float rays = exp(-abs(q.x)*11.0 - abs(q.y)*142.0) + exp(-abs(q.y)*14.0 - abs(q.x)*140.0);
	ALBEDO = mix(tint, vec3(1.0), exp(-radius*37.0)) * 3.2;
	ALPHA = (0.51*lens + 0.54*rays + 0.23*exp(-radius*34.0)) * (1.0-smoothstep(0.32,0.50,radius));
}
