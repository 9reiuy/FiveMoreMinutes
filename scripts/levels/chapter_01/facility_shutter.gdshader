shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying float height;
uniform vec2 blade_half_extents = vec2(1.0);
uniform float buckle = 0.0;
uniform float slat_count = 0.0;
uniform float crease_x = 0.0;
void vertex() {
	if (slat_count > 0.0) {
		float slat = floor(UV.y * slat_count);
		float row = (slat + 0.5) / slat_count * 2.0 - 1.0;
		float jag = mod(slat * 7.0, 11.0) / 10.0 - 0.5;
		float reach = 0.24 + 0.48 * smoothstep(0.18, 1.45, buckle);
		float struck = clamp(1.0 - abs(row + 0.27) / reach, 0.0, 1.0);
		float x = VERTEX.x / blade_half_extents.x;
		// Each steel strip hinges along its own sharp fold. The slats stay
		// straight outside that fold, and their damaged edges stop lining up.
		float across = clamp(1.0 - abs(x - crease_x - jag * 0.25) / 0.52, 0.0, 1.0);
		float knee = clamp((across - 0.29) / 0.71, 0.0, 1.0);
		float strip = struck * (0.62 + 0.60 * mod(slat * 3.0, 7.0) / 6.0);
		float loosened = smoothstep(0.19, 1.5, buckle);
		VERTEX.z += buckle * strip * (knee * 0.88 + across * 0.12);
		VERTEX.y += strip * across * jag * loosened * 0.66;
		VERTEX.x += strip * across * jag * loosened * 0.27;
	}
	height = (MODEL_MATRIX * vec4(VERTEX, 1.)).y;
}
void fragment() {
	if (slat_count > 0.0) {
		vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		NORMAL = dot(facet, NORMAL) < 0.0 ? -facet : facet;
	}
	float pitch = fract(height / .17);
	float lip = smoothstep(.04, .23, pitch) * (1. - smoothstep(.26, .40, pitch));
	float blade = smoothstep(.23, .9, pitch);
	ALBEDO = vec3(.048, .054, .052) * (.68 + blade * .47) + vec3(.035) * lip;
	ROUGHNESS = .72;
	METALLIC = .18;
	SPECULAR = .26;
}
