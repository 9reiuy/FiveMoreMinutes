shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/levels/chapter_01/air_chase/chase_street_bounce.gdshaderinc"

uniform sampler2D masonry_color : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D masonry_roughness : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D masonry_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(.52, .53, .48, 1.0);
uniform vec2 texture_scale = vec2(.20, .245);
uniform float porosity : hint_range(0.0, 1.0) = .57;
uniform vec2 formwork_bay = vec2(6.0, 4.65);
uniform float formwork_weight : hint_range(0.0, 1.0) = .0;
uniform float circuit_length = 1008.0;
varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_position.z -= floor((MODEL_MATRIX[3].z + .003) / circuit_length) * circuit_length;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 surface_normal = normalize(world_normal);
	vec3 normal_weight = abs(surface_normal);
	bool roof = normal_weight.y > .75;
	bool side = normal_weight.x > normal_weight.z;
	vec2 p = roof ? world_position.xz : vec2(side ? world_position.z : world_position.x, world_position.y);
	vec3 color = texture(masonry_color, p * texture_scale).rgb;
	vec2 patch_uv = mat2(vec2(.7986, .6018), vec2(-.6018, .7986)) * p * texture_scale * .39;
	vec3 patch = texture(masonry_color, patch_uv + vec2(.31, .67)).rgb;
	float deposits = texture(masonry_roughness, p * vec2(.131, .045) + vec2(.39, .12)).r;
	float streak = texture(masonry_roughness, p * vec2(.139, .018) + vec2(.51, .74)).r;
	float runoff = smoothstep(.49, .76, streak) * smoothstep(.42, .77, deposits);
	float mineral_bloom = smoothstep(.40, .84, deposits) * .45;
	vec2 cell_size = max(fwidth(p), vec2(.002));
	float course = (p.y + .45) / formwork_bay.y;
	float in_course = fract(course);
	float down_from_joint = (1.0 - in_course) * formwork_bay.y;
	float horizontal_gap = min(in_course, 1.0-in_course) * formwork_bay.y;
	float stagger = mod(floor(course), 2.0) * formwork_bay.x * .32;
	float in_bay = fract((p.x + stagger + .77) / formwork_bay.x);
	float vertical_gap = min(in_bay, 1.0-in_bay) * formwork_bay.x;
	float joint_detail = (1.0 - smoothstep(.10, .43, max(cell_size.x, cell_size.y)));
	float facade_age = roof ? 0.0 : formwork_weight;
	vec2 gap = vec2(vertical_gap, horizontal_gap);
	vec2 joint_core = 1.0 - smoothstep(vec2(.012, .013), vec2(.066, .071) + cell_size * .34, gap);
	float staggered_joint = smoothstep(.39, .67, deposits) * .47;
	float horizontal_joint = joint_core.y * joint_detail;
	float vertical_joint = joint_core.x * joint_detail * staggered_joint;
	float construction_joint = facade_age * max(horizontal_joint, vertical_joint);
	// Water follows the courses. Texture breaks up each streak before it reaches the next joint.
	float wash_length = mix(1.30, 3.65, deposits);
	float seep = exp2(-down_from_joint / wash_length);
	float runnels = smoothstep(.51, .78, streak) * smoothstep(.40, .68, deposits) * seep;
	float salt = smoothstep(.54, .80, deposits) * smoothstep(.22, .61, 1.0-streak) * seep * facade_age;
	float damp = roof ? runoff : clamp(runoff * (.65 + facade_age * .37) + runnels * facade_age * .79, 0.0, 1.0);
	color = mix(color, patch, mineral_bloom);
	float stone_value = dot(color, vec3(.2126, .7152, .0722));
	color = mix(color, vec3(stone_value), .83);
	vec3 mineral = mix(tint.rgb, sqrt(max(tint.rgb, vec3(0.0))), .58);
	vec3 damp_color = roof ? vec3(.53, .59, .64) : vec3(.45, .47, .48);
	vec3 drip_tone = mix(vec3(1.0), damp_color, damp * (1.0 - porosity * (roof ? .31 : .24)));
	color = mix(color, max(color, patch * 1.19), salt * .55);
	float shelter = 1.0 - construction_joint * .28;
	ALBEDO = color * mineral * drip_tone * mix(roof ? .76 : .74, 1.26, deposits) * COLOR.r * shelter;
	EMISSION = ALBEDO * street_bounce(world_position, surface_normal) * shelter;
	ROUGHNESS = mix(.77 + deposits * .165, roof ? .48 : .50, damp * (1.0 - porosity * (roof ? .55 : .48)));
	ROUGHNESS = mix(ROUGHNESS, .89, construction_joint);
	vec2 surface_detail = texture(masonry_normal, p * texture_scale).rg * 2.0 - 1.0;
	vec3 horizontal = side && !roof ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 vertical = roof ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	vec3 bump = horizontal * surface_detail.x + vertical * surface_detail.y;
	float relief = mix(.27, .51, porosity) * (1.0 - (roof ? .35 : .29) * damp);
	relief += facade_age * .15 * (1.0-smoothstep(.10,.64,max(cell_size.x,cell_size.y)));
	// Add a short bevel on both sides of each cast joint. Keep the face grain independent.
	vec2 bevel = max(vec2(0.0), 1.0 - joint_core
		- smoothstep(vec2(.075, .080), vec2(.112, .119) + cell_size * .34, gap));
	bevel *= vec2(staggered_joint, 1.0) * (1.0 - joint_core.yx * vec2(1.0, staggered_joint));
	bevel *= (1.0 - smoothstep(vec2(.045), vec2(.19), cell_size)) * facade_age;
	vec2 seam_slope = sign(vec2(in_bay, in_course) - .5) * bevel * .38;
	bump = bump * relief + horizontal * seam_slope.x + vertical * seam_slope.y;
	bump -= surface_normal * dot(bump, surface_normal);
	NORMAL = normalize(mat3(VIEW_MATRIX) * (surface_normal + bump));
	SPECULAR = mix(.15, roof ? .30 : .29, damp) * (1.0-construction_joint*.26);
}
