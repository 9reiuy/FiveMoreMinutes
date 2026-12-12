// Inverse skinning of the captured pixel art, in its local art space.
// x = rib cage, y = head, z = wrists, w = seated or standing hip row.
uniform vec4 breath_pose = vec4(0.0);
uniform vec2 breath_axis = vec2(0.0, 1.0); // centre column and art scale

vec2 breath_source(vec2 point) {
	if (breath_pose.x > 0.00001) {
		vec2 local = vec2(point.x - breath_axis.x, breath_pose.w - point.y) / breath_axis.y;
		float arms = smoothstep(4.5, 7.0, abs(local.x)) * (1.0 - smoothstep(7.0, 10.0, local.y));
		float upper = mix(breath_pose.x, breath_pose.y, smoothstep(7.5, 11.5, local.y));
		// The face translates rigidly. Blend only at the collar and waistband.
		point.y += mix(upper, breath_pose.z, arms) * smoothstep(0.0, 4.0, local.y) * breath_axis.y;
	}
	return point;
}
