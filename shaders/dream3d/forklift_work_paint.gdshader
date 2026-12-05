shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/surface_relief.gdshaderinc"
#include "res://shaders/dream3d/reception_wear.gdshaderinc"

uniform vec4 paint_colour : source_color = vec4(1.0);
uniform sampler2D wear_texture : hint_roughness_r, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D paint_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform bool canopy_plate = false;
uniform sampler2D canopy_steel_colour : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
varying vec3 model_position;
varying vec3 model_normal;

void vertex() {
	model_position = VERTEX;
	model_normal = NORMAL;
}

void fragment() {
	vec3 p = model_position;
	vec3 n = abs(model_normal);
	if (canopy_plate) {
		// This is the raised centre sheet, inside the dark canopy frame.
		vec2 panel = (p.xz + vec2(.2394, 0.0)) / vec2(.3876, .5016);
		vec2 rolled_uv = panel * vec2(.41, .21) + vec2(.14, .63);
		float brushed = texture(canopy_steel_colour, rolled_uv).r;
		float patina = reception_noise(panel * vec2(2.4, 1.15) + vec2(3.3, 6.7));
		float grain = clamp((brushed - .46) * 2.7, -.30, .27);
		float perimeter = max(abs(panel.x), abs(panel.y));
		float edge_oxide = smoothstep(.78, 1.0, perimeter) * smoothstep(.20, .82, patina);
		float top = smoothstep(.36, .88, n.y);
		vec2 near_bolt = abs(panel) - vec2(.76, .77);
		float recess = 1.0 - smoothstep(.075, .119, length(near_bolt));
		float bolt = 1.0 - smoothstep(.035, .062, length(near_bolt));
		vec3 steel = vec3(.45, .48, .49) * (.83 + grain + patina * .32);
		steel = mix(steel, vec3(.080, .074, .063), edge_oxide * .63);
		steel *= 1.0 - recess * .49;
		steel = mix(steel, vec3(.24, .25, .24), bolt * .68);
		ALBEDO = mix(steel * .56, steel, top);
		ROUGHNESS = clamp(.145 + patina * .13 + edge_oxide * .36 - bolt * .10, .14, .68);
		METALLIC = mix(.89, .32, edge_oxide);
		SPECULAR = .49;
		ANISOTROPY = top * (1.0 - edge_oxide) * .42;
		ANISOTROPY_FLOW = vec2(0.0, 1.0);
		vec2 slope = (texture(paint_normal, rolled_uv).rg * 2.0 - 1.0) * top * .29;
		NORMAL = surface_detail_normal(NORMAL, VERTEX, rolled_uv, slope);
	} else {
		vec2 uv = n.y > max(n.x, n.z) ? p.xz : (n.x > n.z ? p.zy : p.xy);
		// Offset the two wheel arches so the same scratch never appears mirrored.
		uv = uv * .54 + vec2(p.z < 0.0 ? .37 : 0.0, .16);
		float grain = texture(wear_texture, uv).r;
		float scuff = smoothstep(.27, .48, grain);

		// The step, wheel-arch lip and mast collars see different contact.
		float step_wear = smoothstep(.43, .61, abs(p.z))
			* (1.0 - smoothstep(.24, .37, abs(p.x + .15)))
			* (1.0 - smoothstep(.042, .103, abs(p.y - .315)));
		float wheel_lip = (1.0 - smoothstep(.023, .086, abs(length(p.xy - vec2(.388, .296)) - .356)))
			* smoothstep(.553, .625, abs(p.z)) * smoothstep(.29, .44, p.y);
		float graze_center = p.z < 0.0 ? .51 : .27;
		float graze = wheel_lip * (1.0 - smoothstep(.08, .24, abs(p.x - graze_center)));
		float collar_distance = min(abs(p.y - .89), abs(p.y - 1.60));
		float mast_wear = smoothstep(.82, .99, p.x) * (1.0 - smoothstep(.062, .17, collar_distance));
		float contact = max(step_wear, max(wheel_lip * .52 + graze * .48, mast_wear * .85));
		float abraded = contact * (.51 + .49 * scuff);
		float bare = smoothstep(.14, .63, abraded);
		float grime = (1.0 - smoothstep(.19, .76, p.y)) * (.07 + grain * .35);
		vec3 paint = paint_colour.rgb * (.94 + grain * .16 - grime);
		vec3 worn_steel = vec3(.125, .151, .155) * (.80 + grain * .54);
		ALBEDO = mix(paint, worn_steel, bare * .91);
		ROUGHNESS = clamp(.38 + (grain - .37) * .38 + grime - bare * .12, .25, .71);
		METALLIC = mix(.15, .78, bare);
		SPECULAR = mix(.44, .51, bare);
		CLEARCOAT = .36 * (1.0 - bare) * (1.0 - clamp(grime * 2.4, 0.0, .8));
		CLEARCOAT_ROUGHNESS = .18 + grime * .48;
		vec2 slope = (texture(paint_normal, uv).rg * 2.0 - 1.0) * .19;
		NORMAL = surface_detail_normal(NORMAL, VERTEX, uv, slope);
	}
}
