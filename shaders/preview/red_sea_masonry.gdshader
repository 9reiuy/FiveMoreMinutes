shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grooves : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(0.5, 0.55, 0.56, 1.0);
uniform float meters_per_tile = 8.0;
uniform float formed_panels = 1.0;
varying vec3 position_world;
varying vec3 normal_world;
void vertex() {
	position_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
float shutter_joint(vec2 v) {
	vec2 bay = vec2(v.x / 5.8 + 0.5 * mod(floor(v.y / 2.8), 2.0), v.y / 2.8);
	vec2 line = abs(fract(bay + 0.5) - 0.5);
	vec2 aa = max(fwidth(v) / vec2(5.8, 2.8), vec2(0.0005));
	vec2 joint = vec2(1.0) - smoothstep(vec2(0.0), aa + 0.009, line);
	joint *= min(vec2(1.0), vec2(0.019) / aa);
	return max(joint.x, joint.y);
}
float salt_hash(vec2 p) {
	vec3 r=fract(vec3(p.xyx)*vec3(0.1031,0.0973,0.1136));
	r+=dot(r,r.yzx+19.19);
	return fract((r.x+r.y)*r.z);
}
float stain(vec2 p) {
	vec2 a=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(salt_hash(a),salt_hash(a+vec2(1,0)),f.x),
		mix(salt_hash(a+vec2(0,1)),salt_hash(a+vec2(1,1)),f.x),f.y);
}
void fragment() {
	vec3 n = normalize(normal_world);
	vec3 w = pow(abs(n), vec3(3.8));
	w /= max(0.0001, w.x+w.y+w.z);
	vec3 p = position_world / meters_per_tile;
	vec3 c = texture(grain, p.zy).rgb * w.x + texture(grain, p.xz).rgb * w.y + texture(grain, p.xy).rgb * w.z;
	vec3 edge_x = texture(grooves,p.zy).rgb * 2.0 - 1.0;
	vec3 edge_y = texture(grooves,p.xz).rgb * 2.0 - 1.0;
	vec3 edge_z = texture(grooves,p.xy).rgb * 2.0 - 1.0;
	vec3 detail = vec3(edge_x.z*sign(n.x),edge_x.y,edge_x.x)*w.x + vec3(edge_y.x,edge_y.z*sign(n.y),edge_y.y)*w.y + vec3(edge_z.x,edge_z.y,edge_z.z*sign(n.z))*w.z;
	NORMAL = normalize(mat3(VIEW_MATRIX) * normalize(mix(n,detail,0.38)));
	float seams = shutter_joint(position_world.zy)*w.x + shutter_joint(position_world.xy)*w.z;
	float spray = 1.0 - smoothstep(0.1,2.2,position_world.y);
	ALBEDO = c * tint.rgb * (1.0 - seams * 0.32 * formed_panels) * mix(1.2,0.79,spray);
		// Mineral deposits follow gravity on retaining walls; salt breaks up
	// the repeated formwork sections just above the high-water mark.
	vec2 wall = vec2(position_world.x * 0.72 + position_world.z * 0.56, position_world.y);
	float strata = stain(wall * vec2(0.35, 0.075)) * 0.62 + 0.38 * stain(wall * vec2(1.8, 0.12));
	float tide_mark = 1.0 - smoothstep(0.12, 0.95, abs(position_world.y - 1.9 - strata * 0.9));
	float runoff = smoothstep(0.38, 0.83, strata) * (1.0 - abs(n.y));
	ALBEDO *= mix(vec3(1.03,1.05,1.08), vec3(0.52,0.62,0.63), runoff);
	ALBEDO += vec3(.016,.021,.022) * tide_mark * (0.18+0.72*strata);
	ROUGHNESS = mix(0.84, 0.28, spray);
	SPECULAR = mix(0.22, 0.48, spray);
	float water_front = (1.0 - smoothstep(10.0, 17.5, position_world.x)) * (1.0 - smoothstep(-88.0, -72.0, position_world.z));
	float sea_bounce = smoothstep(-0.1, 0.7, -n.x) * (1.0 - smoothstep(0.5, 4.2, position_world.y)) * water_front;
	EMISSION = vec3(0.0075, 0.0010, 0.0015) * sea_bounce * (0.30 + 0.70 * spray);
}
