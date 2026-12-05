shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// Post-explosion rising glowing embers lingering above the scorched crater.

uniform float age = 0.0;
uniform float starburst_tint = 0.0;

varying vec4 ember_data;

void vertex() {
	ember_data = INSTANCE_CUSTOM;
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	mat4 facing = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
	VERTEX.xy *= size;
}

void fragment() {
	float seed = ember_data.x;
	float birth = ember_data.y;
	float life = max(ember_data.z, 0.05);
	float t = age - birth;
	if (t <= 0.0 || t >= life) {
		discard;
	}
	float dist = length((UV - 0.5) * 2.0);
	float dot_shape = pow(max(0.0, 1.0 - dist), 2.2);
	float flicker = 0.55 + 0.45 * sin(t * (14.0 + seed * 12.0) + seed * 43.0);
	float fade = smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(life * 0.45, life, t));

	vec3 hot_color = mix(vec3(1.0, 0.54, 0.08), vec3(1.0, 0.48, 0.92), starburst_tint * 0.4);
	vec3 core_color = vec3(1.0, 0.92, 0.58);
	ALBEDO = mix(hot_color, core_color, smoothstep(0.4, 0.95, dot_shape)) * 6.5;
	ALPHA = dot_shape * flicker * fade;
	if (ALPHA < 0.01) {
		discard;
	}
}
