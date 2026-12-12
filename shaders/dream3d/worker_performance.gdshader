shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque, diffuse_lambert, specular_disabled;

#include "res://shaders/dream3d/character_reference_depth.gdshaderinc"
#include "res://shaders/dream3d/taxi_cabin_clip.gdshaderinc"
uniform sampler2D capture_texture : source_color, filter_nearest, repeat_disable;
uniform sampler2D spine_capture : source_color, filter_nearest, repeat_disable;
#include "res://shaders/dream3d/humanoid_breath.gdshaderinc"
uniform bool use_spine_pose = false;
uniform sampler2D step_texture : source_color, filter_nearest, repeat_disable;
// Each trouser leg and its shoe pivot together in the baked lower-body frame.
uniform sampler2D emotion_texture : source_color, filter_nearest, repeat_disable;
uniform sampler2D seat_texture : source_color, filter_nearest, repeat_disable;
uniform vec2 seat_origin = vec2(-1.0,0.0);
uniform vec2 emotion_origin = vec2(-1.0,0.0);
uniform vec2 step_origin = vec2(-1.0, 0.0);
uniform vec4 glove_centres;
uniform sampler2D stage_prop : source_color, filter_nearest, repeat_disable;
uniform vec3 stage_posture = vec3(0.0);
uniform float prop_reveal = 0.0;
uniform sampler2D wave_palm : filter_nearest, repeat_disable;
uniform vec2 wave_glove = vec2(-1.0,0.0);
uniform vec2 prop_pivot = vec2(0.0);
uniform vec4 prop_axes = vec4(-1.0,0.0,0.0,1.0);
// Atlas origin and handedness change together. The quad's UVs are immutable.
uniform vec3 pose_cell = vec3(0.0,0.0,1.0);
uniform float character_emission_strength = 0.0;
uniform float character_light_scale = 1.0;
instance uniform bool office_power_cut = false;
instance uniform bool staged_pose_shadow_pass = false;

// These civilians use the shared, light-dependent inner rim.
const bool smoke_silhouette = false;
const float hurt_flash_amount = 0.0;
const bool enemy_rim_enabled = false;
#include "res://shaders/dream3d/character_pixel_rim.gdshaderinc"

vec4 glove_at(vec2 point, vec2 centre, int column) {
	if (int(wave_glove.x)==column) {
		vec2 d = point-centre;
		if (column==4) { d.x = -d.x; }
		ivec2 palm = ivec2(floor(d+vec2(3.5)));
		if (any(lessThan(palm,ivec2(0))) || any(greaterThanEqual(palm,ivec2(7)))) { return vec4(0.0); }
		float index = texelFetch(wave_palm,palm+ivec2(7*int(wave_glove.y),0),0).r;
		if (index<0.15) { return vec4(0.0); }
		ivec2 shade = index<0.5 ? ivec2(1,3) : (index<0.83 ? ivec2(1,2) : ivec2(2,1));
		return texelFetch(capture_texture,ivec2(column*48,int(pose_cell.y))+shade,0);
	}
	vec2 local = point - centre + vec2(2.5, 2.0);
	if (any(lessThan(local, vec2(0.0))) || any(greaterThanEqual(local, vec2(5.0, 4.0)))) {
		return vec4(0.0);
	}
	return texelFetch(capture_texture, ivec2(column * 48, int(pose_cell.y)) + ivec2(floor(local)), 0);
}
vec4 over(vec4 front, vec4 back) {
	float remainder = (1.0 - front.a) * back.a;
	float alpha = front.a + remainder;
	return vec4((front.rgb * front.a + back.rgb * remainder) / max(alpha, 0.00001), alpha);
}
// Translate the head and coat rigidly. Only the straight trouser tops close the
// distance between the moving hem and the feet. The shoes keep their original shape.
float posture_row(vec2 p) {
	float hip = 38.0 + stage_posture.x;
	float boot_lift = p.x < 23.0 ? stage_posture.y : stage_posture.z;
	float boot = 42.0 - boot_lift;
	if (p.y < hip) { return p.y - stage_posture.x; }
	if (p.y >= boot) { return p.y + boot_lift; }
	return mix(38.0,42.0,(p.y-hip)/max(boot-hip,0.25));
}
vec4 prop_at(vec2 p) {
	vec2 offset = floor(p - prop_pivot + vec2(0.5));
	vec2 src = vec2(dot(offset,prop_axes.xy),dot(offset,prop_axes.zw)) / 0.84 + vec2(3.5,9.5);
	if (any(lessThan(src,vec2(0.0))) || src.x >= 16.0*prop_reveal || src.y >= 16.0) {
		return vec4(0.0);
	}
	return texelFetch(stage_prop,ivec2(floor(src)),0);
}
vec4 actor_at(vec2 point) {
	point = breath_source(point);
	if (use_spine_pose) {
		ivec2 cell = ivec2(floor(point + vec2(24.0)));
		if (any(lessThan(cell, ivec2(0))) || any(greaterThanEqual(cell, ivec2(96)))) {
			return vec4(0.0);
		}
		vec4 body = texelFetch(spine_capture, cell, 0);
		// wave_0..2 are already keyed on the Spine hand attachment.
		if (prop_reveal > 0.0) { body = over(prop_at(point), body); }
		return body;
	}
	if (any(lessThan(point, vec2(0.0))) || any(greaterThanEqual(point, vec2(48.0)))) {
		return vec4(0.0);
	}
	if (seat_origin.x >= 0.0) {
		vec4 seated = texelFetch(seat_texture,ivec2(seat_origin + floor(point)),0);
		return over(glove_at(point,glove_centres.zw,5),over(glove_at(point,glove_centres.xy,4),seated));
	}
	vec2 source = point;
	if (any(notEqual(stage_posture,vec3(0.0)))) { source.y = posture_row(source); }
	vec4 body = vec4(0.0);
	if (source.y >= 0.0 && source.y < 48.0) {
		body = texelFetch(capture_texture, ivec2(pose_cell.xy + floor(source)), 0);
	}
	if (emotion_origin.x >= 0.0) {
		body = texelFetch(emotion_texture, ivec2(emotion_origin + floor(point)), 0);
	} else if (step_origin.x >= 0.0 && point.y >= 31.0) {
		body = texelFetch(step_texture, ivec2(step_origin + floor(point) - vec2(0.0,31.0)), 0);
	}
	if (prop_reveal > 0.0) { body = over(prop_at(point),body); }
	return over(glove_at(point, glove_centres.zw, 5), over(glove_at(point, glove_centres.xy, 4), body));
}
void fragment() {
	if (taxi_cabin_hides(VERTEX, INV_VIEW_MATRIX)) {
		discard;
	}
	vec2 point = use_spine_pose ? UV * 96.0 - 24.0 : UV * vec2(textureSize(capture_texture, 0));
	if (pose_cell.z < 0.0) { point.x = 48.0-point.x; }
	vec4 pixel = actor_at(point);
	if (staged_pose_shadow_pass) {
		// Use the grounded caster geometry instead of reprojection from a light's view.
		DEPTH = FRAGCOORD.z;
	} else {
		vec3 position = reference_view_position(VERTEX, INV_VIEW_MATRIX, VIEW_MATRIX);
		DEPTH = reference_fragment_depth(position, FRAGCOORD.z, PROJECTION_MATRIX);
		if (reference_depth_enabled) { LIGHT_VERTEX = position; }
	}
	ALBEDO = pixel.rgb;
	ALPHA = pixel.a;
	ALPHA_SCISSOR_THRESHOLD = 0.05;
	EMISSION = ALBEDO * (office_power_cut ? 0.0 : character_emission_strength);
	ROUGHNESS = 1.0;
	actor_pixel_rim_sides = vec4(0.0);
	if (!staged_pose_shadow_pass && actor_pixel_rim_enabled && pixel.a >= 0.05) {
		float w = actor_pixel_rim_width;
		vec4 neighbours = vec4(actor_at(point-vec2(w,0.0)).a,actor_at(point+vec2(w,0.0)).a,
			actor_at(point-vec2(0.0,w)).a,actor_at(point+vec2(0.0,w)).a);
		actor_pixel_rim_sides = vec4(1.0)-step(vec4(0.05),neighbours);
		if (pose_cell.z < 0.0) { actor_pixel_rim_sides.xy = actor_pixel_rim_sides.yx; }
	}
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(abs(dot(NORMAL,LIGHT)),0.45) * character_light_scale / PI;
	SPECULAR_LIGHT += actor_pixel_rim_light(actor_pixel_rim_sides,LIGHT,NORMAL,LIGHT_COLOR,ATTENUATION);
}
