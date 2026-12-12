#include "res://scripts/levels/chapter_01/air_chase/chase_street_bounce.gdshaderinc"

// 48px poses baked from the same rig by tools/bake_humanoid_spine_crowd.gd.
uniform sampler2D crowd : source_color, filter_nearest, repeat_disable;
const vec2 seat_contact = vec2(25.0,39.0);
uniform float street_time;
uniform float walk_pixels; // map distance per full cycle, in source pixels

varying flat vec4 pose;
varying flat float appearance;
varying flat float sitting;
varying flat float idle_lift;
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
		float walked = min(time * pace, distance);
		vec3 heading = travel / distance * (1.0 - 2.0 * reverse);
		feet += travel * mix(walked, distance - walked, reverse) / distance;
		away = step(.44, -dot(heading, normal));
		flip = step(0.0, dot(heading, right)) * (1.0 - away);
		if (time < walk_time) {
			gait = floor(fract(walked / (walk_pixels * INSTANCE_CUSTOM.a)) * 32.0);
		}
	} else if (pace < -.5) {
		vec3 heading = normalize(travel);
		away = step(.36, -dot(heading, normal));
		flip = step(0.0, dot(heading, right)) * (1.0 - away);
		if (pace <= -4.0) {
			gait = -pace - 4.0;
		}
	}

	// Match the Spine cycle on distant baked actors without ticking one rig per pedestrian.
	float phase = fract(street_time / (2.7 + INSTANCE_CUSTOM.r * .23) + INSTANCE_CUSTOM.r * 7.0);
	float inhale = 1.12 / 2.7;
	float u = min(phase / inhale, (1.0 - phase) / (1.0 - inhale));
	idle_lift = gait < 0.0 ? smoothstep(0.0, 1.0, u) * mix(.85, .66, sitting) : 0.0;
	float expression = mod(street_time + INSTANCE_CUSTOM.r * 13.0, 4.7);
	float eye = step(4.54,expression)+step(4.60,expression)*(1.0-step(4.66,expression));
	float column = mix(eye, 3.0, away);
	pose = vec4(column, INSTANCE_CUSTOM.g, gait, flip);
	appearance = INSTANCE_CUSTOM.r;
	float scale = INSTANCE_CUSTOM.a;
	vec2 registration = sitting > .5 ? seat_contact : vec2(24.0, 45.0);
	registration.x = mix(registration.x, 48.0 - registration.x, flip);
	vec3 world = feet + right * (UV.x * 48.0 - registration.x) * scale;
	float height = (registration.y - UV.y * 48.0) * scale;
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
	vec2 point = UV * 48.0;
	float height = mix(38.0, seat_contact.y, sitting) - point.y;
	point.y += idle_lift * smoothstep(0.0, 4.0, height) * (1.0 - .34 * smoothstep(7.5, 11.5, height));
	ivec2 cell = ivec2(clamp(floor(point), vec2(0.0), vec2(47.0)));
	if (pose.w > .5) {
		cell.x = 47 - cell.x;
	}
	int outfit = int(round(pose.y));
	int column = sitting > .5 ? 1 : (pose.z >= 0.0 ? 2 + int(pose.z) : 0);
	ivec2 origin = ivec2(column, outfit*4+int(pose.x))*48;
	vec4 patron = texelFetch(crowd,origin+cell,0);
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
