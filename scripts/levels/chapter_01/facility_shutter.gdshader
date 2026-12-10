shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

varying vec3 world_pos;
varying vec3 world_normal;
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
		float across = clamp(1.0 - abs(x - crease_x - jag * 0.25) / 0.52, 0.0, 1.0);
		float knee = clamp((across - 0.29) / 0.71, 0.0, 1.0);
		float strip = struck * (0.62 + 0.60 * mod(slat * 3.0, 7.0) / 6.0);
		float loosened = smoothstep(0.19, 1.5, buckle);
		VERTEX.z += buckle * strip * (knee * 0.88 + across * 0.12);
		VERTEX.y += strip * across * jag * loosened * 0.66;
		VERTEX.x += strip * across * jag * loosened * 0.27;
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	height = world_pos.y;
}

void fragment() {
	if (slat_count > 0.0) {
		vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		NORMAL = dot(facet, NORMAL) < 0.0 ? -facet : facet;
	}
	vec3 an = abs(world_normal);
	float horiz = an.x > an.z ? world_pos.z : world_pos.x;
	float slat_pitch = 0.17;
	float pitch = fract(height / slat_pitch);
	float slat_id = floor(height / slat_pitch);
	float slat_var = sbw_hash(vec2(slat_id, 7.0));

	// Slat profile: recessed interlocking hinge groove + rolled steel rib bevel.
	float groove = 1.0 - smoothstep(0.05, 0.16, pitch);
	float lip = smoothstep(0.12, 0.28, pitch) * (1.0 - smoothstep(0.32, 0.48, pitch));
	float blade = smoothstep(0.22, 0.90, pitch);

	// Vertical rolling-track abrasion, brushed steel grain & floor-edge grime.
	float brush = sbw_noise(vec2(horiz * 42.0, height * 8.0));
	float v_scrape = smoothstep(0.62, 0.90, sbw_noise(vec2(horiz * 7.5 + slat_var * 0.4, height * 0.85)));
	float mottle = sbw_fbm(vec2(horiz * 1.4, height * 1.6) + vec2(3.1, 8.7));
	float low_grime = (1.0 - smoothstep(0.04, 0.52, max(0.0, height))) * (0.45 + 0.55 * mottle);
	float rub_edge = clamp(lip * (0.45 + 0.55 * sbw_noise(vec2(horiz * 6.0, slat_id))) + v_scrape * 0.55, 0.0, 1.0);

	vec3 steel_base = vec3(0.054, 0.062, 0.060) * (0.68 + blade * 0.44 + (slat_var - 0.5) * 0.12);
	steel_base *= mix(0.86, 1.14, brush);
	steel_base = mix(steel_base, vec3(0.145, 0.158, 0.162), rub_edge * 0.58);
	steel_base = mix(steel_base, vec3(0.024, 0.025, 0.023), clamp(low_grime * 0.65 + groove * 0.72, 0.0, 0.88));
	ALBEDO = steel_base;

	// Slat bevel & corrugation normal tilt so ceiling/floor lights gleam along every steel rib!
	float slat_slope_y = sin((pitch - 0.15) * TAU) * 0.46 * (1.0 - smoothstep(0.04, 0.14, fwidth(height)));
	float micro_x = (brush - 0.5) * 0.14;
	vec3 world_slope = vec3(an.x > an.z ? 0.0 : micro_x, slat_slope_y, an.x > an.z ? micro_x : 0.0);
	NORMAL = sbw_apply_world_slope(NORMAL, world_slope, mat3(VIEW_MATRIX));

	ROUGHNESS = sbw_aa_roughness(NORMAL, clamp(mix(0.58, 0.28, rub_edge) + low_grime * 0.28 + groove * 0.25 + (mottle - 0.5) * 0.12, 0.22, 0.94));
	METALLIC = clamp(mix(0.46, 0.84, rub_edge) * (1.0 - low_grime * 0.55) * (1.0 - groove * 0.50), 0.12, 0.88);
	SPECULAR = clamp(mix(0.44, 0.68, rub_edge) * (1.0 - low_grime * 0.40), 0.14, 0.74);
}
