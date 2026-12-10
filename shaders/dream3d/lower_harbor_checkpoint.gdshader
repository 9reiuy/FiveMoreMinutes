shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/occlusion_cutout.gdshaderinc"
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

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
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	cutout_camera_pass = float(all(equal(INV_VIEW_MATRIX[3], MAIN_CAM_INV_VIEW_MATRIX[3])));
}

void fragment() {
	if (occlusion_cutout_enabled && main_camera_cutout(SCREEN_UV, cutout_camera_pass)) {
		discard;
	}
	vec3 facing = abs(world_normal);
	bool vertical = max(facing.x, facing.z) > facing.y;
	vec3 along_u = vertical && facing.x > facing.z ? vec3(0, 0, 1) : vec3(1, 0, 0);
	vec3 along_v = vertical ? vec3(0, 1, 0) : vec3(0, 0, 1);
	vec3 relative = world_point - station_origin;
	vec2 metres = vec2(dot(relative, along_u), dot(relative, along_v));
	vec2 uv = metres / repeat_metres;
	TANGENT = mat3(VIEW_MATRIX) * along_u;
	BINORMAL = mat3(VIEW_MATRIX) * -along_v;
	NORMAL_MAP = texture(normal_map, uv).rgb;
	NORMAL_MAP_DEPTH = 0.62;

	// Tile seam bevel + foot-traffic & lower-wall grime variation.
	vec2 tile_grid = wall_surface ? vec2(0.80, 0.60) : vec2(0.60, 0.60);
	vec3 bv = sbw_grid_bevel(metres, tile_grid, 0.008, 0.022, 0.30);
	vec3 world_bv = along_u * bv.x + along_v * bv.y;
	NORMAL = sbw_apply_world_slope(NORMAL, world_bv, mat3(VIEW_MATRIX));

	float grime = sbw_fbm(metres * 0.65 + vec2(4.3, 11.1));
	float low_band = wall_surface ? (1.0 - smoothstep(0.16, 0.72, max(0.0, world_point.y))) : 0.32;
	float wear_mask = smoothstep(0.42, 0.80, grime) * (0.35 + 0.65 * low_band);

	float fade = 1.0 - smoothstep(south_fade.x, south_fade.y, world_point.z);
	float skirting = wall_surface ? smoothstep(.16, .19, world_point.y) : 1.0;
	vec3 base = texture(albedo_map, uv).rgb * tint.rgb * mix(.36, 1.0, skirting);
	base *= 1.0 - wear_mask * 0.24;
	ALBEDO = base * fade;

	float r_tex = texture(roughness_map, uv).r;
	ROUGHNESS = sbw_aa_roughness(NORMAL, mix(1.0, clamp(r_tex * 0.85 + wear_mask * 0.16, 0.18, 0.94), fade));
	SPECULAR = mix(0.46, 0.26, wear_mask) * fade;
	CLEARCOAT = (1.0 - wear_mask * 0.75) * 0.28 * fade;
	CLEARCOAT_ROUGHNESS = 0.22;
}
