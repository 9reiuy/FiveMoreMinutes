shader_type spatial;
render_mode cull_disabled, diffuse_burley;

#include "res://scripts/levels/chapter_01/air_chase/chase_street_bounce.gdshaderinc"

uniform sampler2D weave : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 paint : source_color;
uniform vec4 stripe : source_color;
uniform float stripe_strength = 0.25;
uniform float service_wear : hint_range(0.0, 1.0) = 0.0;
uniform float world_repeat_z = 0.0;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (world_repeat_z > 0.0) {
		world_position.z -= floor((MODEL_MATRIX[3].z + .002) / world_repeat_z) * world_repeat_z;
	}
}

void fragment() {
	float age = texture(weave, world_position.xz * .29).r;
	float grain = texture(weave, world_position.xz * 1.24 + world_position.y * vec2(.19, .14)).r;
	float band = min(abs(UV.x - .19), abs(UV.x - .81));
	float width = max(fwidth(UV.x), .002);
	float printed = 1.0 - smoothstep(.049 - width, .051 + width, band);
	float seam = 1.0 - smoothstep(.004, .012 + width, abs(UV.x - .50));
	vec3 dye = mix(paint.rgb, stripe.rgb, printed * stripe_strength);
	if (service_wear > 0.0) {
		float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
		float streaks = texture(weave, world_position.xz * vec2(.96, .21) + vec2(.56, 1.36)).r;
		float grime = smoothstep(.37, .71, streaks * .62 + age * .38 + .17 * (1.0 - smoothstep(.02, .18, edge)));
		float faded = smoothstep(.32, .71, age) * service_wear;
		float gray = dot(dye, vec3(.25, .55, .20));
		dye = mix(dye, mix(dye, vec3(gray * 1.68), .60), faded * .75);
		dye *= mix(1.0, .45, grime * service_wear);
	}
	ALBEDO = dye * (.75 + .25 * age + .19 * grain) * (1.0 - seam * .13);
	EMISSION = ALBEDO * street_bounce(world_position, normalize(mat3(INV_VIEW_MATRIX) * NORMAL));
	ROUGHNESS = .96;
	SPECULAR = .074;
}
