shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/ui/phone_environment_sampling.gdshaderinc"

uniform vec4 body_colour : source_color = vec4(1.0);
uniform float body_roughness = 0.45;
uniform float body_metallic = 0.0;
uniform float body_specular = 0.4;
uniform sampler2D body_texture : source_color, filter_nearest, repeat_disable;
uniform bool body_has_texture = false;
uniform sampler2D finish_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float finish_strength = 0.18;
uniform sampler2D wear_texture : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform float wear_strength = 0.0;

varying vec2 finish_uv;
varying vec3 finish_tangent;
varying vec3 finish_bitangent;
varying vec3 wear_position;

void vertex() {
	// Project the finish onto the faces of the stamped parts, which do not use mesh UVs.
	vec3 tangent = abs(NORMAL.x) > 0.8 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	tangent = normalize(tangent - NORMAL * dot(tangent, NORMAL));
	vec3 bitangent = normalize(cross(NORMAL, tangent));
	finish_uv = vec2(dot(VERTEX, tangent), dot(VERTEX, bitangent));
	finish_tangent = MODELVIEW_NORMAL_MATRIX * tangent;
	finish_bitangent = MODELVIEW_NORMAL_MATRIX * bitangent;
	wear_position = vec3(vec2(VERTEX.x / 1.57, -VERTEX.y / 3.20) + 0.5, NORMAL.z);
}

void fragment() {
	vec3 base = body_colour.rgb;
	if (body_has_texture) {
		base *= texture(body_texture, UV).rgb;
	}
	float machined = smoothstep(0.38, 0.76, body_metallic);
	vec2 projection = finish_uv * mix(vec2(2.25), vec2(0.92, 0.78), machined);
	// Red and green carry the tangent normal, blue roughness, and alpha iron luminance.
	vec4 finish = texture(finish_texture, projection);
	vec2 slope = (finish.rg * 2.0 - 1.0) * finish_strength;
	float roughness_offset = finish.b - mix(0.28, 0.37, machined);
	float roughness = body_roughness + roughness_offset * mix(0.18, 0.45, machined);
	base *= 1.0 + mix(roughness_offset * 0.045, (finish.a - 0.5) * 0.30, machined);
	if (wear_strength > 0.0) {
		vec2 wear_uv = wear_position.xy;
		float front = smoothstep(-0.23, 0.23, wear_position.z);
		vec2 side = vec2(front, 1.0 - front);
		vec3 wear_map = texture(wear_texture, wear_uv).rgb;
		float scratch = dot(wear_map.rg, side);
		float contact = wear_map.b * wear_strength;
		vec2 texel = 1.0 / vec2(textureSize(wear_texture, 0));
		vec2 scratched_gradient = vec2(
			dot(texture(wear_texture, wear_uv + vec2(texel.x, 0.0)).rg, side),
			dot(texture(wear_texture, wear_uv + vec2(0.0, texel.y)).rg, side)
		) - scratch;
		slope += scratched_gradient * vec2(0.28, -0.28 * wear_position.z) * wear_strength;
		base = mix(base, base * 1.37 + vec3(0.064, 0.049, 0.071), scratch * wear_strength);
		roughness += scratch * wear_strength * 0.23 - contact * 0.15;
	}
	vec3 n = normalize(NORMAL + normalize(finish_tangent) * slope.x + normalize(finish_bitangent) * slope.y);
	NORMAL = n;
	roughness = clamp(roughness, 0.14, 0.95);
	ALBEDO = base;
	ROUGHNESS = roughness;
	METALLIC = body_metallic;
	SPECULAR = body_specular;
	CLEARCOAT = 0.26 * (1.0 - machined) * (1.0 - smoothstep(0.35, 0.64, body_roughness));
	CLEARCOAT_ROUGHNESS = 0.38;

	vec3 v = normalize(VIEW);
	vec3 direction = (INV_VIEW_MATRIX * vec4(reflect(-v, n), 0.0)).xyz;
	float grazing = pow(1.0 - max(dot(n, v), 0.0), 5.0);
	vec3 f0 = mix(vec3(0.08 * body_specular), base, body_metallic);
	EMISSION = phone_environment(direction, roughness) * mix(f0, vec3(1.0), grazing) * (1.0 - 0.55 * roughness);
}
