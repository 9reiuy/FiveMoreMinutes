shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform sampler2D frames : filter_nearest, repeat_disable;
uniform vec4 large_colour : source_color = vec4(.8745,.4549,.1176,1.0);
uniform vec4 wound_colour : source_color;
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
	vec3 original = mix(vec3(.8745, .4549, .1176), large_colour.rgb, large_drop);
	ALBEDO = mix(original, wound_colour.rgb * mix(.64, 1.0, drop.r), wound_drop);
	ROUGHNESS = .9;
	EMISSION = original * .42 * (1.0 - wound_drop);
}
