shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/levels/chapter_01/air_chase/chase_street_bounce.gdshaderinc"

uniform sampler2D grain_map : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D oxidation_map : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 paint : source_color = vec4(0.29, 0.32, 0.33, 1.0);
uniform vec4 exposed : source_color = vec4(0.38, 0.22, 0.15, 1.0);
uniform vec2 panel_size = vec2(1.33, 2.32);
uniform float rib_spacing = 0.0;
uniform float rib_strength = 1.0;
uniform float oxidation = 0.35;
uniform float dampness : hint_range(0.0, 1.0) = 0.0;
uniform float world_repeat_z = 0.0;
varying vec3 surface_position;
varying vec3 surface_normal;

void vertex() {
	surface_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (world_repeat_z > 0.0) {
		surface_position.z -= floor((MODEL_MATRIX[3].z + .002) / world_repeat_z) * world_repeat_z;
	}
	surface_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(surface_normal);
	bool roof = abs(n.y) > .6;
	vec3 across = (roof || abs(n.x) > abs(n.z)) ? vec3(0., 0., 1.) : vec3(1., 0., 0.);
	vec3 down = roof ? vec3(1., 0., 0.) : vec3(0., 1., 0.);
	vec2 metres = vec2(dot(surface_position, across), dot(surface_position, down));
	vec2 tile = (metres + vec2(.31, .19)) / panel_size;
	vec2 local = fract(tile);
	vec2 edge = min(local, 1.0 - local) * panel_size;
	vec2 aa = max(fwidth(metres) * .5, vec2(.001));
	vec2 joint = 1.0 - smoothstep(.024 - aa, .037 + aa, edge);
	float panel_seam = max(joint.x, joint.y);
	// Let fine paint and seam variations merge at a distance.
	vec2 texel = metres * vec2(.67, .39);
	vec3 base = texture(grain_map, texel).rgb;
	float grain = dot(base, vec3(.262, .580, .158));
	float dirt = texture(oxidation_map, metres * vec2(.27, .38) + vec2(.43, .67)).r;
	float streak = texture(oxidation_map, metres * vec2(1.63, .132)).r;
	float wear = smoothstep(.39, .77, dirt * .57 + streak * .30 + panel_seam * .17);
	vec3 finish = paint.rgb * (.59 + 1.42 * grain);
	finish = mix(finish, exposed.rgb * (.72 + .34 * grain), wear * oxidation);
	float relief = 0.0;
	if (rib_spacing > 0.0) {
		float cycle = metres.x / rib_spacing;
		float readable = rib_strength * (1.0 - smoothstep(.22, .59, fwidth(cycle)));
		float ridge = sin(cycle * TAU);
		finish *= 1.0 + readable * (.25 * ridge + .08 * cos(cycle * TAU * 2.0));
		relief = cos(cycle * TAU) * readable * .36;
	}
	float film = 0.0;
	if (dampness > 0.0) {
		float pooling = smoothstep(.41, .76, dirt * .61 + streak * .30 + grain * .09);
		float shedding = mix(.53, 1.0, abs(n.y));
		film = pooling * dampness * shedding * (1.0 - panel_seam * .62);
		finish *= mix(vec3(1.0), vec3(.68, .77, .83), film * .91);
	}
	// Roll the sheet down toward the joint without flattening the brushed face.
	vec2 bevel = max(vec2(0.0), 1.0 - joint - smoothstep(.056 - aa, .070 + aa, edge));
	bevel *= (1.0 - joint.yx) * (1.0 - smoothstep(vec2(.025), vec2(.078), aa));
	float bevel_mask = clamp(max(bevel.x, bevel.y), 0.0, 1.0);
	float bare_edge = bevel_mask * smoothstep(0.28, 0.72, dirt * 0.55 + grain * 0.45);
	finish = mix(finish, max(finish * 1.42, vec3(0.32, 0.36, 0.40)), bare_edge * 0.52);

	ALBEDO = finish * mix(1.0, .49, panel_seam);
	EMISSION = ALBEDO * street_bounce(surface_position, n) * mix(1.0, .56, film);
	SPECULAR = mix(mix(.44, .18, wear * oxidation) + bare_edge * .22, .62, film);
	ROUGHNESS = mix(clamp(.42 + wear * .30 + panel_seam * .10 - bare_edge * .18, .20, .92), .18, film);
	METALLIC = clamp(mix(mix(.38, .12, wear * oxidation), .84, bare_edge) + film * .16, .08, .90);
	CLEARCOAT = clamp(film * .48 + (1.0 - wear * oxidation) * .12, 0.0, .55);
	CLEARCOAT_ROUGHNESS = mix(.34, .16, film);
	vec2 normal_map = (texture(grain_normal, texel).rg - .5) * .62;
	vec3 slope = across * (normal_map.x + relief) + down * normal_map.y;
	vec2 seam_slope = sign(local - .5) * bevel * .44;
	vec3 seam_normal = across * seam_slope.x + down * seam_slope.y;
	slope += seam_normal - n * dot(seam_normal, n);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * slope);
}
