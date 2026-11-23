shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/occlusion_cutout.gdshaderinc"

uniform sampler2D albedo_map : source_color, repeat_enable, filter_nearest_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_nearest_mipmap_anisotropic;
uniform sampler2D roughness_map : repeat_enable, filter_nearest_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 repeat_metres = vec2(4.8);
uniform vec3 station_origin;
uniform vec2 south_fade;
uniform bool wall_surface = false;
uniform bool occlusion_cutout_enabled = false;

varying vec3 world_point;
varying vec3 world_normal;
varying flat float cutout_camera_pass;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
	cutout_camera_pass = float(all(equal(INV_VIEW_MATRIX[3], MAIN_CAM_INV_VIEW_MATRIX[3])));
}

void fragment() {
	if (occlusion_cutout_enabled && main_camera_cutout(SCREEN_UV, cutout_camera_pass)) {
		discard;
	}
	// World-space projection keeps tile joints aligned across the separate floor and wall meshes.
	vec3 facing = abs(world_normal);
	bool vertical = max(facing.x, facing.z) > facing.y;
	vec3 along_u = vertical && facing.x > facing.z ? vec3(0, 0, 1) : vec3(1, 0, 0);
	vec3 along_v = vertical ? vec3(0, 1, 0) : vec3(0, 0, 1);
	vec3 relative = world_point - station_origin;
	vec2 uv = vec2(dot(relative, along_u), dot(relative, along_v)) / repeat_metres;
	TANGENT = mat3(VIEW_MATRIX) * along_u;
	BINORMAL = mat3(VIEW_MATRIX) * -along_v;
	NORMAL_MAP = texture(normal_map, uv).rgb;
	NORMAL_MAP_DEPTH = 0.32;

	float fade = 1.0 - smoothstep(south_fade.x, south_fade.y, world_point.z);
	float skirting = wall_surface ? smoothstep(.16, .19, world_point.y) : 1.0;
	ALBEDO = texture(albedo_map, uv).rgb * tint.rgb * mix(.36, 1.0, skirting) * fade;
	ROUGHNESS = mix(1.0, texture(roughness_map, uv).r, fade);
	SPECULAR = .38 * fade;
}
