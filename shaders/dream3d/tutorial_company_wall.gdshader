shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/dream3d/reception_wear.gdshaderinc"
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform vec4 upper_paint : source_color;
uniform vec4 lower_paint : source_color;
uniform vec4 skirting_paint : source_color;
uniform float wear_amount : hint_range(0.0, 1.0) = .86;
uniform bool use_plaster_maps = false;
uniform sampler2D plaster_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D plaster_roughness : hint_roughness_r, filter_nearest_mipmap_anisotropic, repeat_enable;

varying vec3 surface_world;
varying vec3 normal_world;
varying float wall_y;

void vertex() {
	surface_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	wall_y = VERTEX.y;
}

void fragment() {
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	// Give the painted receiver a small clearance from the coincident
	// shadow caster at grazing angles. The wall geometry still blocks light.
	LIGHT_VERTEX = VERTEX + normalize(NORMAL) * .04;
#endif
	vec3 axis = abs(normal_world);
	float horizontal = axis.x > axis.z ? surface_world.z : surface_world.x;
	vec2 raw_xy = vec2(horizontal, wall_y);
	vec2 point = (floor(raw_xy * 32.0) + .5) / 32.0;
	// Company corridor proportions on the 83-texel-high tutorial walls.
	float skirting = 1.0 - step(8.0 / 32.0, point.y);
	float lower_band = 1.0 - step(28.0 / 32.0, point.y);
	vec3 paint = mix(upper_paint.rgb, lower_paint.rgb, lower_band);
	paint = mix(paint, skirting_paint.rgb, skirting);

	// Vertical wall panel joints & dado/skirting trim shoulders.
	float panel_pitch = 2.4;
	vec3 panel_bevel = sbw_grid_bevel(vec2(horizontal, wall_y), vec2(panel_pitch, 4.0), 0.008, 0.024, 0.26);
	float joint_edge = abs(fract(horizontal / panel_pitch + 0.5) - 0.5) * panel_pitch;
	float panel_joint = 1.0 - smoothstep(0.008, 0.018, joint_edge);
	float dado_dist = raw_xy.y - 28.0 / 32.0;
	float skirt_dist = raw_xy.y - 8.0 / 32.0;
	float dado_lip = 1.0 - smoothstep(0.006, 0.024, abs(dado_dist));
	float skirt_lip = 1.0 - smoothstep(0.006, 0.022, abs(skirt_dist));
	paint *= 1.0 + dado_lip * 0.09 - panel_joint * 0.24 - skirt_lip * 0.14;

	float low_wall = 1.0 - smoothstep(.22, 1.42, point.y);
	float drip = smoothstep(.60, .86, reception_noise(point * vec2(4.8, .72) + vec2(21.0, 5.0)));
	vec3 wear = reception_wear(point, low_wall, lower_band) * wear_amount;
	float deposit = wear.r * .32 + drip * low_wall * wear_amount * .22;
	float scrape = wear.g * mix(.025, .19, lower_band);
	ALBEDO = paint * (1.0 - deposit - scrape + wear.b * .055);

	float map_r = 0.55;
	if (use_plaster_maps) {
		vec2 map_uv = raw_xy * 0.35;
		map_r = texture(plaster_roughness, map_uv).r;
		NORMAL = sbw_cotangent_normal(NORMAL, VERTEX, map_uv, texture(plaster_normal, map_uv).rgb, 0.56);
	}
	// Chamfered trim bevel slopes along dado rail, skirting cap, and vertical joints.
	float trim_slope_y = sign(dado_dist) * dado_lip * 0.34 + sign(skirt_dist) * skirt_lip * 0.32;
	vec3 world_slope = (axis.x > axis.z ? vec3(0.0, trim_slope_y, panel_bevel.x) : vec3(panel_bevel.x, trim_slope_y, 0.0));
	NORMAL = sbw_apply_world_slope(NORMAL, world_slope, mat3(VIEW_MATRIX));

	float satin_trim = clamp(skirting * 0.65 + dado_lip * 0.5, 0.0, 1.0);
	float base_r = mix(mix(0.76, 0.92, map_r), 0.52, satin_trim);
	ROUGHNESS = sbw_aa_roughness(NORMAL, clamp(base_r + deposit * 0.24 - dado_lip * 0.14, 0.36, 0.96));
	SPECULAR = mix(0.20, 0.38, satin_trim) * (1.0 - deposit * 0.25);
	METALLIC = 0.0;
}
