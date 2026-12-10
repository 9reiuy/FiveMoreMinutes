shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_prepass_alpha;
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform sampler2D finish_detail : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 base_tint : source_color = vec4(0.47, 0.72, 0.66, 1.0);
uniform float finish_roughness = 0.27;
uniform float finish_alpha = 0.38;
uniform bool flexible_vinyl = false;

varying vec3 object_pos;
varying vec3 object_normal;

void vertex() {
	object_pos = VERTEX;
	object_normal = NORMAL;
}

void fragment() {
	vec3 n = abs(object_normal);
	vec2 metres = object_pos.xy;
	if (n.y >= max(n.x, n.z)) {
		metres = object_pos.xz;
	} else if (n.x > n.z) {
		metres = object_pos.zy;
	}
	vec2 texel = (floor(metres * 32.0) + 0.5) / 64.0;
	vec4 detail = textureGrad(finish_detail, texel, dFdx(metres) * 0.5, dFdy(metres) * 0.5);
	float grazing = pow(clamp(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.2);
	float fluid = flexible_vinyl ? 1.0 - smoothstep(-0.015, 0.016, object_pos.y) : 0.0;
	NORMAL = sbw_cotangent_normal(NORMAL, VERTEX, metres, vec3(detail.gb, 1.0), flexible_vinyl ? 0.28 : 0.06);
	ALBEDO = base_tint.rgb * (0.89 + detail.r * 0.18) * mix(1.0, 0.81, fluid);
	ROUGHNESS = clamp(finish_roughness + (detail.a - 0.5) * 0.18, 0.16, 0.54);
	SPECULAR = flexible_vinyl ? 0.42 : 0.53;
	ALPHA = clamp(finish_alpha + grazing * 0.28 + fluid * 0.13, 0.0, 0.94);
}
