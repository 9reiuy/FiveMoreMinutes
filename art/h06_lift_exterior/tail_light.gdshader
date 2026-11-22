shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, skip_vertex_transform;

// The two ribbons start at the car's actual running lights. Their spines pass
// through the positions those lights occupied earlier on the same curved lane.
instance uniform vec3 tail_lamp;
instance uniform vec3 half_offset;
instance uniform vec3 end_offset;
instance uniform vec3 half_axle;
instance uniform vec3 end_axle;

void vertex() {
	float age = UV.x;
	float side = VERTEX.x;
	vec3 start = vec3(side * tail_lamp.x, tail_lamp.yz);
	vec3 middle = half_offset + side * half_axle;
	vec3 end = end_offset + side * end_axle;
	vec3 control = 2.0 * middle - 0.5 * (start + end);
	vec3 spine = mix(mix(start, control, age), mix(control, end, age), age);
	vec3 tangent = mix(control - start, end - control, age);
	vec3 eye_point = (MODELVIEW_MATRIX * vec4(spine, 1.0)).xyz;
	vec3 view_side = cross(mat3(MODELVIEW_MATRIX) * tangent, -eye_point);
	view_side /= max(length(view_side), 0.0001);
	float width = max(0.12 + tail_lamp.x * 0.09, -eye_point.z * 0.00096);
	VERTEX = eye_point + view_side * (UV.y * 2.0 - 1.0) * width * mix(1.0, 0.55, age);
}

void fragment() {
	float radius = abs(UV.y * 2.0 - 1.0);
	float core = exp(-radius * radius * 9.0);
	float glow = (1.0 - smoothstep(0.18, 1.0, radius)) * pow(1.0 - UV.x, 1.45);
	ALBEDO = mix(vec3(0.82, 0.135, 0.038), vec3(1.65, 0.55, 0.19), core * (1.0-UV.x));
	ALPHA = glow * (0.48 + 0.48 * core);
}

