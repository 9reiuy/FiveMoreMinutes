shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform sampler2D enamel : source_color, filter_nearest_mipmap, repeat_disable;

varying vec3 local_pos;
varying vec3 local_normal;
varying vec3 world_pos;

void vertex() {
	local_pos = VERTEX;
	local_normal = normalize(NORMAL);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = texture(enamel, UV).rgb;
	vec3 an = abs(local_normal);
	vec2 muv = an.y > 0.65 ? local_pos.xz : (an.x > an.z ? local_pos.zy : local_pos.xy);
	float mottle = sbw_fbm(muv * 6.5 + vec2(4.2, 9.1));
	float grain = sbw_noise(muv * 32.0);
	float edge_uv = 1.0 - smoothstep(0.015, 0.085, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)));
	float chip = edge_uv * smoothstep(0.38, 0.78, sbw_noise(muv * 18.0 + vec2(3.7, 11.4)));
	float seam = 1.0 - smoothstep(0.008, 0.022, abs(fract(muv.x * 2.4 + 0.5) - 0.5));
	vec3 col = base * mix(0.88, 1.10, mottle) * (1.0 - seam * 0.24);
	col = mix(col, max(col * 1.45, vec3(0.32, 0.35, 0.38)), chip * 0.65);

	// Analytical bevel slope around panel/UV seams & brushed micro-grain relief.
	vec2 b_uv = clamp((UV - vec2(0.5)) * 2.0, vec2(-1.0), vec2(1.0));
	vec2 b_slope = sign(b_uv) * smoothstep(0.82, 0.99, abs(b_uv)) * 0.26;
	vec3 grad_n = vec3(b_slope.x + (grain - 0.5) * 0.14, b_slope.y + (mottle - 0.5) * 0.10, 0.0);
	NORMAL = sbw_apply_world_slope(NORMAL, grad_n, mat3(VIEW_MATRIX));

	ALBEDO = col;
	ROUGHNESS = sbw_aa_roughness(NORMAL, clamp(mix(0.46, 0.74, mottle) - chip * 0.24 + seam * 0.16, 0.22, 0.92));
	METALLIC = mix(0.28, 0.78, chip);
	SPECULAR = mix(0.42, 0.65, chip);
	CLEARCOAT = mix(0.28, 0.04, chip);
	CLEARCOAT_ROUGHNESS = 0.28;
}
