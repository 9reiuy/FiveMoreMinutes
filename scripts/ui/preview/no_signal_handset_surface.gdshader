shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/ui/phone_environment_sampling.gdshaderinc"

uniform vec4 body_colour : source_color = vec4(1.0);
uniform float body_roughness = 0.48;
uniform float body_metallic = 0.1;
uniform float body_specular = 0.54;
uniform sampler2D finish_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D satin_room : source_color, filter_linear, repeat_disable;
uniform float finish_strength = 0.65;
instance uniform bool circular_finish = false;

varying vec2 part_uv;
varying vec3 along_u;
varying vec3 along_v;

void vertex() {
	// Original stamped panels have no UVs. Build a local projection and tangent frame per face.
	vec3 u = abs(NORMAL.x) > 0.8 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	u = normalize(u - NORMAL * dot(u, NORMAL));
	vec3 v = normalize(cross(NORMAL, u));
	part_uv = vec2(dot(VERTEX, u), dot(VERTEX, v));
	along_u = MODELVIEW_NORMAL_MATRIX * u;
	along_v = MODELVIEW_NORMAL_MATRIX * v;
}

void fragment() {
	float metal = smoothstep(0.32, 0.55, body_metallic);
	vec2 projection = part_uv * mix(vec2(2.6), vec2(0.70, 0.65), metal);
	vec2 radial = vec2(1.0, 0.0);
	if (circular_finish) {
		float radius = max(length(part_uv), 0.0001);
		radial = part_uv / radius;
		// Follow the concentric machining on the face of the thin metal rocker.
		projection = vec2(radius * 2.2, 0.4 + dot(part_uv, vec2(0.11, 0.39)));
	}
	vec4 finish = texture(finish_texture, projection);
	vec2 slope = (finish.rg * 2.0 - 1.0) * finish_strength;
	if (circular_finish) {
		slope = radial * slope.x + vec2(-radial.y, radial.x) * slope.y;
	}
	vec3 n = normalize(NORMAL + normalize(along_u) * slope.x + normalize(along_v) * slope.y);
	NORMAL = n;
	float rough_center = mix(0.28, 0.37, metal);
	float rough = clamp(body_roughness + (finish.b - rough_center) * mix(0.09, 0.55, metal), 0.17, 0.84);
	// The fourth packed channel is the measured base value of the brushed iron.
	float variation = mix(1.0 + (finish.b - rough_center) * 0.04, mix(0.40, 1.30, finish.a), metal);
	vec3 base = body_colour.rgb * variation * COLOR.rgb;
	ALBEDO = base;
	ROUGHNESS = rough;
	METALLIC = body_metallic;
	SPECULAR = body_specular;
	CLEARCOAT = (1.0 - metal) * 0.19;
	CLEARCOAT_ROUGHNESS = 0.36;
	vec3 v = normalize(VIEW);
	vec3 reflected = (INV_VIEW_MATRIX * vec4(reflect(-v, n), 0.0)).xyz;
	vec3 f0 = mix(vec3(0.08 * body_specular), base, body_metallic);
	float grazing = pow(1.0 - max(dot(n, v), 0.0), 5.0);
	vec3 room;
	if (environment_ready && !environment_is_3d) {
		vec3 dir = normalize(environment_direction_basis * reflected);
		room = texture(satin_room, vec2(-dir.x, -dir.y) * 0.42 + 0.5).rgb;
	} else {
		room = phone_environment(reflected, rough);
	}
	EMISSION = room * mix(f0, vec3(1.0), grazing) * (1.0 - 0.55 * rough);
}
