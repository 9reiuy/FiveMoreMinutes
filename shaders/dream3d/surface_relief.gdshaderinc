// View-space height gradients also work on meshes whose UVs describe an
// atlas, and on terrain that uses world metres instead of mesh UVs.
vec3 surface_relief_normal(vec3 normal, vec3 point, float height) {
	vec3 dx = dFdx(point);
	vec3 dy = dFdy(point);
	vec3 across_x = cross(dy, normal);
	vec3 across_y = cross(normal, dx);
	float determinant = dot(dx, across_x);
	vec3 gradient = (across_x * dFdx(height) + across_y * dFdy(height))
		* sign(determinant) / max(abs(determinant), 1e-8);
	return normalize(normal - gradient);
}

vec3 surface_detail_normal(vec3 normal, vec3 point, vec2 uv, vec2 slope) {
	vec3 dx = dFdx(point);
	vec3 dy = dFdy(point);
	vec2 du = dFdx(uv);
	vec2 dv = dFdy(uv);
	float orientation = sign(du.x * dv.y - du.y * dv.x);
	vec3 tangent = (dx * dv.y - dy * du.y) * orientation;
	vec3 bitangent = (dy * du.x - dx * dv.x) * orientation;
	tangent *= inversesqrt(max(dot(tangent, tangent), 1e-16));
	bitangent *= inversesqrt(max(dot(bitangent, bitangent), 1e-16));
	return normalize(normal + tangent * slope.x - bitangent * slope.y);
}
