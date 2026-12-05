shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/surface_relief.gdshaderinc"

uniform sampler2D painted_finish : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 paint_tint : source_color = vec4(1.0);
uniform vec3 paint_repeat = vec3(0.45);
uniform float finish_roughness = 0.72;
uniform float finish_metallic = 0.06;
uniform float finish_specular = 0.26;
uniform float relief_scale = 1.0;

varying vec3 box_position;
varying vec3 box_half_size;
varying vec3 box_normal;
varying vec3 paint_position;
varying vec3 paint_weights;

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	box_position = VERTEX * size;
	box_half_size = size * 0.5;
	box_normal = NORMAL;
	paint_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * paint_repeat * vec3(1.0, -1.0, 1.0);
	vec3 weights = abs(MODEL_NORMAL_MATRIX * NORMAL);
	paint_weights = weights / dot(weights, vec3(1.0));
}

void fragment() {
	ALBEDO = paint_tint.rgb * (texture(painted_finish, paint_position.xy).rgb * paint_weights.z
		+ texture(painted_finish, paint_position.xz).rgb * paint_weights.y
		+ texture(painted_finish, paint_position.zy * vec2(-1.0, 1.0)).rgb * paint_weights.x);
	ROUGHNESS = finish_roughness;
	METALLIC = finish_metallic;
	SPECULAR = finish_specular;

	float aa = clamp(length(fwidth(box_position)) * 0.6, 0.002, 0.025);
	bool lid = box_normal.y > 0.5;
	bool end_face = abs(box_normal.z) > 0.5;
	vec2 p = lid ? box_position.xz : (end_face ? box_position.xy : box_position.zy);
	vec2 limits = lid ? box_half_size.xz : (end_face ? box_half_size.xy : box_half_size.zy);
	vec2 rim = abs(p) - (limits - vec2(0.04));
	float rim_distance = abs(max(rim.x, rim.y));
	float seam = 1.0 - smoothstep(0.003, 0.009 + aa, rim_distance);
	float screw_distance = length(abs(p) - (limits - vec2(0.023)));
	float screw = 1.0 - smoothstep(0.006, 0.012 + aa, screw_distance);
	float cover_join = 1.0 - smoothstep(0.003, 0.008 + aa, abs(box_position.y - (box_half_size.y - 0.064)));
	float relief = lid ? -0.0045 * seam - 0.003 * screw : -0.0024 * seam - 0.0032 * cover_join;
	relief *= float(box_normal.y > -0.5);
	NORMAL = surface_relief_normal(NORMAL, VERTEX, relief * relief_scale);
}
