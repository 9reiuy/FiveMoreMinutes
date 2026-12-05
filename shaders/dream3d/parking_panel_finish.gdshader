shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/dream3d/reception_wear.gdshaderinc"
#include "res://shaders/dream3d/surface_relief.gdshaderinc"

uniform vec4 paint_colour : source_color;
uniform sampler2D steel_colour : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D steel_roughness : hint_roughness_r, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D steel_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec2 wear_offset;
// Longitudinal extent followed by the half-widths at each end.
uniform vec4 bonnet;
uniform vec4 trunk;
// Longitudinal extent and the lower and upper edges of the door.
uniform vec4 door;

varying vec3 sheet_position;
varying vec3 sheet_normal;

float lid_distance(vec2 point, vec4 lid) {
	float span = lid.y - lid.x;
	float at = clamp((point.y - lid.x) / max(span, .12), 0.0, 1.0);
	float across = abs(point.x) - mix(lid.z, lid.w, at);
	float along = max(lid.x - point.y, point.y - lid.y);
	float radius = .066;
	vec2 corner = vec2(across, along) + radius;
	float cut = length(max(corner, vec2(0.0))) + min(max(corner.x, corner.y), 0.0) - radius;
	return max(cut, (.24 - span) * .8);
}

void vertex() {
	sheet_position = VERTEX;
	sheet_normal = NORMAL;
}

void fragment() {
	vec3 p = sheet_position;
	vec3 face = abs(normalize(sheet_normal));
	float upper = smoothstep(.58, .90, face.y);
	float side = smoothstep(.56, .91, face.x);
	float low_sheet = 1.0 - smoothstep(door.w + .02, door.w + .18, p.y);
	float hood_distance = lid_distance(p.xz, bonnet);
	float trunk_distance = lid_distance(p.xz, trunk);
	float lid_edge = min(abs(hood_distance), abs(trunk_distance));
	float door_distance = max(max(door.x - p.z, p.z - door.y), max(door.z - p.y, p.y - door.w));
	float aa = clamp(max(fwidth(p.x), fwidth(p.z)) * .66, .007, .045);
	float lid_seam = (1.0 - smoothstep(.012, .012 + aa * .79, lid_edge)) * upper * low_sheet;
	float door_seam = (1.0 - smoothstep(.012, .012 + aa * .79, abs(door_distance))) * side;
	float recess = max(lid_seam, door_seam);

	vec2 panel = face.y > .59 ? p.xz : (face.x > face.z ? p.zy : p.xy);
	vec2 steel_uv = panel * vec2(.57, .33) + wear_offset * .043;
	float brushed = texture(steel_colour, steel_uv).r;
	float grit = texture(steel_roughness, steel_uv).r;
	float patch = reception_noise(panel * vec2(2.2, 1.55) + wear_offset);
	float fine = reception_noise(panel * vec2(12.6, 6.7) + wear_offset * 1.7);
	float brushed_tone = clamp((brushed - .48) * 2.6, -.30, .26);
	float oxidation = smoothstep(.35, .68, patch * .61 + (1.0 - brushed) * .39);
	float road_dust = (1.0 - smoothstep(door.z - .07, door.z + .15, p.y))
		* (.36 + .64 * patch) * (1.0 - upper * .85);
	float lid_lip = (1.0 - smoothstep(.023, .097, lid_edge)) * upper * low_sheet;
	float door_lip = (1.0 - smoothstep(.024, .078, abs(door_distance))) * side;
	float roof_edge = upper * (1.0 - low_sheet) * smoothstep(.41, .69, abs(p.x));
	float worn_lip = max(max(lid_lip, door_lip), roof_edge * .70);
	float exposed = worn_lip * smoothstep(.29, .72, fine * .53 + oxidation * .47);

	// The worn paint fades in place. Aged areas are dusty and less saturated.
	vec3 paint = paint_colour.rgb * (.92 + brushed_tone * .66 + (fine - .50) * .14);
	vec3 faded_paint = mix(paint_colour.rgb * .63, vec3(.18, .171, .16), .37);
	paint = mix(paint, faded_paint, oxidation * (.31 + upper * .48));
	paint = mix(paint, vec3(.105, .091, .076), road_dust * .30);
	float inside_lid = step(min(hood_distance, trunk_distance), -.043) * upper * low_sheet;
	paint *= 1.0 - inside_lid * .11;
	vec3 metal = vec3(.132, .145, .149) * (.67 + brushed * .75);
	paint = mix(paint, metal, exposed * .78);
	ALBEDO = mix(paint, paint_colour.rgb * .16 + vec3(.006), recess * .87);

	float dull = clamp(oxidation * .61 + road_dust * .65, 0.0, 1.0);
	ROUGHNESS = clamp(.24 + dull * .23 + (grit - .37) * .24
		- exposed * .09 + recess * .20, .18, .72);
	METALLIC = mix(.34, .83, exposed) * (1.0 - recess);
	SPECULAR = mix(.46, .53, exposed);
	CLEARCOAT = .96 * (1.0 - dull * .53) * (1.0 - recess) * (1.0 - exposed);
	CLEARCOAT_ROUGHNESS = .07 + dull * .19;
	float height = -.0039 * recess + .0014 * (lid_lip + door_lip) + patch * .0015;
	vec3 shaped_normal = surface_relief_normal(NORMAL, VERTEX, height);
	vec2 slope = (texture(steel_normal, steel_uv).rg * 2.0 - 1.0) * (.28 + exposed * .23);
	NORMAL = surface_detail_normal(shaped_normal, VERTEX, steel_uv, slope);
}
