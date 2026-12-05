shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/dream3d/surface_relief.gdshaderinc"

// Local material scale follows the test room's 32 source texels per metre.
uniform vec4 base_colour : source_color;
uniform vec4 wear_colour : source_color;
uniform int surface_kind = 0;
uniform vec2 surface_offset;
uniform float seam_spacing = 1.18;
varying vec3 surface_position;
varying vec3 surface_axis;

float cell_hash(vec2 cell) {
	uvec2 c = uvec2(ivec2(cell));
	uint h = c.x * 374761393u + c.y * 668265263u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	return float((h ^ (h >> 16u)) & 16777215u) / 16777216.0;
}

float field_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(cell_hash(cell), cell_hash(cell + vec2(1.0, 0.0)), f.x),
		mix(cell_hash(cell + vec2(0.0, 1.0)), cell_hash(cell + vec2(1.0)), f.x), f.y);
}

void vertex() {
	surface_position = VERTEX;
	surface_axis = abs(NORMAL);
}

void fragment() {
	vec3 axis = surface_axis;
	vec3 p = surface_position;
	vec2 face = axis.y > 0.5 ? p.xz : (axis.x > 0.5 ? p.zy : p.xy);
	vec2 texel = floor(face * 32.0 + surface_offset);
	vec2 swatch = (texel + 0.5) / 32.0;
	float grain = cell_hash(texel);
	float mottling = field_noise(swatch * 2.30 + vec2(15.0, 8.0));
	float wear = field_noise(swatch * vec2(2.5, 8.0) + vec2(5.0, 28.0));
	vec2 slope = vec2(cell_hash(texel + vec2(23.0, 9.0)), cell_hash(texel + vec2(11.0, 17.0))) - 0.5;
	float relief = 0.0;
	float roughness = 0.9;
	vec3 pigment = base_colour.rgb;

	if (surface_kind == 0) {
		vec2 block = (face + surface_offset / 32.0) / seam_spacing;
		vec2 gap = (0.5 - abs(fract(block) - 0.5)) * seam_spacing;
		float edge = min(gap.x, gap.y);
		float joint = 1.0 - smoothstep(0.012, 0.031, edge);
		float patches = field_noise(swatch * vec2(0.47, 0.58) + vec2(8.0, 19.0));
		float grit = smoothstep(0.68, 0.97, grain) * smoothstep(0.29, 0.83, wear);
		float fleck = smoothstep(0.91, 1.0, grain);
		float tile = mix(0.84, 1.15, cell_hash(floor(block)));
		pigment *= tile * (0.84 + 0.18 * mottling + 0.19 * patches - 0.12 * grit + 0.10 * fleck);
		pigment = mix(pigment, wear_colour.rgb, joint * 0.78);
		relief = -0.0085 * joint + 0.003 * field_noise(face * 8.0 + 4.7);
		slope *= 0.28;
		roughness = mix(0.86, 0.98, joint * 0.85 + grit * 0.15);
	} else if (surface_kind == 3) {
		float tape = step(0.48, fract((swatch.x + swatch.y * 1.1) * 4.2));
		float peel = smoothstep(0.68, 0.89, mottling * 0.75 + grain * 0.25);
		pigment = mix(base_colour.rgb, wear_colour.rgb, tape * (1.0 - peel * 0.85));
		pigment *= 0.88 + wear * 0.19;
		slope *= 0.15;
	} else {
		float pits = smoothstep(0.64, 0.93, mottling * 0.54 + grain * 0.46);
		float directional_scuff = field_noise(swatch * vec2(14.0, 0.92) + vec2(34.0, 6.0));
		float streak = smoothstep(0.59, 0.90, directional_scuff) * wear;
		float exposed = smoothstep(0.72, 0.92, pits + streak * 0.42);
		pigment *= 0.82 + mottling * 0.22 + wear * 0.10 + (grain - 0.5) * 0.10;
		pigment = mix(pigment, wear_colour.rgb, exposed * 0.62 + streak * 0.11);
		relief = (field_noise(face * vec2(8.0, 3.9) + 3.2) - 0.5) * 0.0019;
		slope *= surface_kind == 1 ? vec2(0.13, 0.17) : vec2(0.16, 0.10);
		roughness = mix(0.78, 0.94, mottling);
	}

	ALBEDO = pigment;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = surface_kind == 1 ? 0.21 : 0.11;
	vec3 shaped = surface_relief_normal(NORMAL, VERTEX, relief);
	NORMAL = surface_detail_normal(shaped, VERTEX, face, slope);
}
