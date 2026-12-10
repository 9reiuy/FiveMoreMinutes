#include "res://scripts/levels/chapter_01/air_chase/chase_street_bounce.gdshaderinc"
#include "res://scripts/levels/chapter_01/air_chase/chase_tourist_sprites.gdshaderinc"

uniform sampler2D bodies : source_color, filter_nearest, repeat_disable;
uniform sampler2D steps : source_color, filter_nearest, repeat_disable;
uniform sampler2D seated : source_color, filter_nearest, repeat_disable;
uniform vec2 seat_contact;
uniform vec2 seat_cells[12];
uniform float street_time;

varying flat vec4 pose;
varying flat float appearance;
varying flat float sitting;
varying vec3 bounce_position;

#ifdef ROOFTOP_VIEW
varying flat vec3 feet_position;
#endif

void vertex() {
	vec3 feet = MODEL_MATRIX[3].xyz;
	vec3 travel = MODEL_MATRIX[2].xyz;
	// In the shadow pass the current view belongs to the lamp. Use the
	// gameplay camera for the same atlas facing and card in both passes.
	mat4 pose_view = IN_SHADOW_PASS ? MAIN_CAM_INV_VIEW_MATRIX : INV_VIEW_MATRIX;
	vec3 right = normalize(vec3(pose_view[0].x, 0.0, pose_view[0].z));
	vec3 normal = cross(right, vec3(0.0, 1.0, 0.0));
	float pace = INSTANCE_CUSTOM.b;
	sitting = step(-2.5, pace) * (1.0 - step(-1.5, pace));
	float gait = -1.0;
	float rest = 1.0;
	float away = step(.86, INSTANCE_CUSTOM.r);
	float flip = step(.5, INSTANCE_CUSTOM.r);

	if (pace > .01) {
		float distance = length(travel);
		float idle = mix(1.24, 2.98, INSTANCE_CUSTOM.r);
		float walk_time = distance / pace;
		float leg = walk_time + idle;
		float cycle = mod(street_time + INSTANCE_CUSTOM.r * leg * 2.0, leg * 2.0);
		float reverse = step(leg, cycle);
		float time = cycle - reverse * leg;
		rest = smoothstep(0.0, 0.18, min(time - walk_time, leg - time));
		float walked = min(time * pace, distance);
		vec3 heading = travel / distance * (1.0 - 2.0 * reverse);
		feet += travel * mix(walked, distance - walked, reverse) / distance;
		away = step(.44, -dot(heading, normal));
		flip = step(0.0, dot(heading, right)) * (1.0 - away);
		if (time < walk_time) {
			gait = floor(fract(walked / .91) * 32.0);
		}
	} else if (pace < -.5) {
		vec3 heading = normalize(travel);
		away = step(.36, -dot(heading, normal));
		flip = step(0.0, dot(heading, right)) * (1.0 - away);
		if (pace <= -4.0) {
			gait = -pace - 4.0;
			rest = 0.0;
		}
	}

	float expression = mod(street_time + INSTANCE_CUSTOM.r * 13.0, 4.7);
	float eye = INSTANCE_CUSTOM.g > 2.5 ? tourist_lids(expression) : step(4.59, expression);
	float column = mix(eye, 3.0, away);
	pose = vec4(column, INSTANCE_CUSTOM.g, gait, flip);
	appearance = INSTANCE_CUSTOM.r;
	float scale = INSTANCE_CUSTOM.a;
	vec2 registration = sitting > .5 ? seat_contact : vec2(24.0, 45.0);
	registration.x = mix(registration.x, 48.0 - registration.x, flip);
	vec3 world = feet + right * (UV.x * 48.0 - registration.x) * scale;
	float height = (registration.y - UV.y * 48.0) * scale;
	// Same eased inhale/exhale as the individual human rigs, pivoted at their contact.
	float phase = fract(street_time / 2.7 + INSTANCE_CUSTOM.r);
	float breath = smoothstep(0.0, 1.0, min(phase / 0.4, (1.0 - phase) / 0.6));
	height *= 1.0 + mix(1.05, 0.8, sitting) * breath * rest / 24.0;
#ifdef ROOFTOP_VIEW
	world += pose_view[1].xyz * height;
	feet_position = feet;
#else
	world.y += height;
#endif
	bounce_position = world;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	if (IN_SHADOW_PASS) {
		// Keep the silhouette on the same light rays while placing the
		// caster just behind its own visible surface in the depth map.
		vec3 away_from_light = PROJECTION_MATRIX[3].w > 0.5 ? vec3(0.0, 0.0, -1.0) : normalize(VERTEX);
		VERTEX += away_from_light * 0.025;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
}

void fragment() {
	ivec2 cell = ivec2(clamp(floor(UV * 48.0), vec2(0.0), vec2(47.0)));
	if (pose.w > .5) {
		cell.x = 47 - cell.x;
	}
	vec4 patron;
	int outfit = int(round(pose.y));
	if (outfit >= 3) {
		patron = tourist_sprite(cell, pose);
	} else if (sitting > .5) {
		ivec2 start = ivec2(seat_cells[outfit * 4 + int(pose.x)]);
		patron = texelFetch(seated, start + cell, 0);
	} else if (pose.z >= 0.0 && cell.y >= 31) {
		int stride = int(pose.z) * 48;
		int view_row = outfit * 2 + int(pose.x > 2.5);
		patron = texelFetch(steps, ivec2(stride + cell.x, view_row * 17 + cell.y - 31), 0);
	} else {
		patron = texelFetch(bodies, ivec2(int(pose.x) * 48, outfit * 48) + cell, 0);
	}
	if (patron.a < .53) {
		discard;
	}
#ifdef ROOFTOP_VIEW
	float depth = FRAGCOORD.z;
#endif
	if (!IN_SHADOW_PASS) {
		vec3 tint = mix(vec3(.86, .75, .67), vec3(.69, .80, .86), appearance);
		ALBEDO = outfit >= 3 ? patron.rgb : patron.rgb * tint;
		EMISSION = ALBEDO * .046;
		vec3 lit_position = bounce_position;
#ifdef ROOFTOP_VIEW
		// Project the visible sprite onto an upright plane through its feet.
		// Shadow maps retain the depth of the actual alpha-tested card.
		vec3 eye = INV_VIEW_MATRIX[3].xyz;
		vec3 ray = bounce_position - eye;
		vec3 facing = vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z);
		float divisor = dot(facing, ray);
		if (abs(divisor) > 0.00001) {
			lit_position = eye + ray * dot(facing, feet_position - eye) / divisor;
		}
		vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(lit_position, 1.0);
		depth = clip.z / clip.w;
		#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
			depth = depth * 0.5 + 0.5;
		#endif
#endif
		EMISSION += ALBEDO * street_bounce(lit_position, normalize(mat3(INV_VIEW_MATRIX) * NORMAL));
		ROUGHNESS = .94;
	}
#ifdef ROOFTOP_VIEW
	DEPTH = depth;
#endif
}
