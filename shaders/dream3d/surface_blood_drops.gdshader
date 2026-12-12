shader_type spatial;
render_mode cull_disabled, fog_disabled, diffuse_lambert, specular_disabled;
#include "res://shaders/dream3d/blood_pigment.gdshaderinc"
uniform sampler2D frames : filter_nearest, repeat_disable;
varying float age;
varying float large_drop;
varying flat float wound_drop;
void vertex() {
	age = INSTANCE_CUSTOM.r;
	large_drop = INSTANCE_CUSTOM.g;
	wound_drop = INSTANCE_CUSTOM.b;
}
void fragment() {
	float row = mix(large_drop, 2.0, wound_drop);
	vec2 uv = vec2((UV.x + floor(min(age, .999) * 5.0)) / 5.0, (UV.y + row) / 3.0);
	vec4 drop = texture(frames, uv);
	ALPHA = drop.a;
	ALPHA_SCISSOR_THRESHOLD = .1;
	ALBEDO = blood_albedo.rgb;
	ROUGHNESS = .9;
	EMISSION = blood_albedo.rgb * dark_glow_strength;
}
