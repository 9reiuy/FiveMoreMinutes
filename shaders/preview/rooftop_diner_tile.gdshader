shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/floor_reflection_surface.gdshaderinc"
uniform sampler2D wear : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D ceramic : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D ceramic_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D ceramic_rough : filter_nearest_mipmap_anisotropic, repeat_enable;

const float TILE_SIZE = 0.64;
const float GROUT_HALF_WIDTH = 0.013;
const float BEVEL_END = 0.035;
varying vec3 floor_world;

void vertex() {
	floor_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 floor_metres = floor_world.xz;
	vec2 cell = floor_metres / TILE_SIZE;
	vec2 tile = floor(cell);
	vec2 tile_uv = fract(cell);
	vec2 from_joint = min(tile_uv, 1.0 - tile_uv) * TILE_SIZE;
	// Filter the joints in screen space so the bevels stay stable during camera motion.
	vec2 half_pixel = max(fwidth(floor_metres) * .5, vec2(.001));
	vec2 tile_cover = smoothstep(GROUT_HALF_WIDTH - half_pixel, GROUT_HALF_WIDTH + half_pixel, from_joint);
	vec2 face_cover = smoothstep(BEVEL_END - half_pixel, BEVEL_END + half_pixel, from_joint);
	float face = tile_cover.x * tile_cover.y;
	float center = face_cover.x * face_cover.y;

	// Sample the face of one photographed tile. The diner has its own square joints.
	float batch = fract(dot(mod(tile, vec2(29.0, 31.0)), vec2(.3871, .6189)));
	vec2 step_uv = vec2(.228, .086);
	vec2 scan = vec2(floor(batch * 4.0) * .25, floor(fract(batch * 7.3) * 5.0) * .2)
		+ vec2(.011, .007) + tile_uv * step_uv;
	vec2 dx = dFdx(cell) * step_uv;
	vec2 dy = dFdy(cell) * step_uv;
	float grain = textureGrad(ceramic, scan, dx, dy).g;
	float micro = textureGrad(ceramic_rough, scan, dx, dy).r;
	float traffic = dot(texture(wear, floor_metres * .29).rgb, vec3(.30, .48, .22));
	float grime = 1.0 - smoothstep(.10, .34, traffic);
	float finish = clamp(.96 + (grain - .145) * 1.25 + (batch - .5) * .17 - grime * .15, .72, 1.18);
	float light_tile = mod(tile.x + tile.y, 2.0);
	vec3 porcelain = mix(vec3(.043, .049, .052), vec3(.54, .49, .405), light_tile);
	vec3 mortar = vec3(.032, .028, .023) * mix(1.12, .72, grime);
	ALBEDO = mix(mortar, porcelain * finish * mix(.88, 1.0, center), face);
	float edge_matting = (face - center) * .09;
	ROUGHNESS = mix(.96, .17 + micro * .17 + grime * .09 + batch * .065, face) + edge_matting;
	SPECULAR = mix(.10, .63 - grime * .15, face);
	CLEARCOAT = face * (.46 - grime * .21);
	CLEARCOAT_ROUGHNESS = .18 + grime * .25 + edge_matting;

	vec2 bevel_normal = -sign(.5 - tile_uv) * (tile_cover - face_cover) * tile_cover.yx * .43;
	vec2 grain_normal = (textureGrad(ceramic_normal, scan, dx, dy).rg * 2.0 - 1.0) * vec2(.37, -.37);
	vec2 relief = bevel_normal + grain_normal * face;
	// The pattern is in world XZ. Tilt the top surface toward the recessed joint.
	mat3 world_to_view = mat3(VIEW_MATRIX);
	float top_face = max(0.0, dot(NORMAL, world_to_view[1]));
	NORMAL = normalize(NORMAL + world_to_view * vec3(relief.x, 0.0, relief.y) * top_face);
	// The gloss breaks at each grout joint and softens on the worn tile faces.
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float polish = center * top_face * (0.82 + grazing * 0.32 - grime * 0.32 - micro * 0.14);
	vec4 reflected = sample_mirror_reflection(floor_world + vec3(grain_normal.x, 0.0, grain_normal.y) * .028, ALBEDO);
	ALBEDO *= 1.0 - polish * reflected.a;
	EMISSION += polish * reflected.rgb;
}
