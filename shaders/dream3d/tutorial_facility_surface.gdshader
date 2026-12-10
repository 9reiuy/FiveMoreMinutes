shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/dream3d/reception_wear.gdshaderinc"
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform vec4 finish_colour : source_color = vec4(.2,.3,.34,1.0);
uniform int finish_kind = 0;
uniform float wear_strength : hint_range(0.0,2.0) = 1.0;
uniform vec4 floor_bounds = vec4(0.0);
uniform bool use_surface_maps = false;
uniform sampler2D surface_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_roughness : hint_roughness_r, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float map_normal_strength = 0.52;

varying vec3 surface_world;
varying vec3 normal_world;

void vertex() {
	surface_world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	LIGHT_VERTEX = VERTEX + normalize(NORMAL)*.025;
#endif
	vec3 axis = abs(normal_world);
	bool horiz = (axis.y > .65 || finish_kind >= 2);
	vec2 uv = axis.x > axis.z ? surface_world.zy : surface_world.xy;
	if (horiz) { uv = surface_world.xz; }
	vec2 p = (floor(uv*32.0)+.5)/32.0;
	float broad = reception_noise(p*1.1+vec2(7.0,19.0));
	float grain = reception_noise(p*13.0);
	float low = 1.0-smoothstep(.08,1.15,surface_world.y);
	vec3 wear = reception_wear(p,low,1.0);
	float dirt = smoothstep(.43,.77,reception_noise(p*.56+vec2(13.0,3.0)));
	float abrasion = reception_scuff(p*vec2(.75,1.15)+vec2(6.1,8.2));
	vec3 base = finish_colour.rgb;
	float relief = (grain-.5)*.010;
	vec2 bevel_xy = vec2(0.0);
	float bevel_mask = 0.0;
	float map_r = 0.5;
	if (use_surface_maps) {
		float map_scale = finish_kind == 1 ? 0.85 : (finish_kind == 5 ? 0.72 : 0.35);
		vec2 muv = uv * map_scale;
		map_r = texture(surface_roughness, muv).r;
		NORMAL = sbw_cotangent_normal(NORMAL, VERTEX, muv, texture(surface_normal, muv).rgb, map_normal_strength);
	}

	ROUGHNESS = mix(0.76, 0.90, map_r);
	SPECULAR = 0.24;
	METALLIC = 0.0;
	CLEARCOAT = 0.0;
	CLEARCOAT_ROUGHNESS = 0.30;

	if (finish_kind == 0) {
		// Blue-grey cast concrete, horizontal formwork seams, bevels and deposits.
		vec2 span = vec2(2.4, .75);
		vec2 seam = abs(fract(uv / span) - .5);
		float joint = max(smoothstep(.488, .5, seam.x), smoothstep(.480, .5, seam.y));
		vec3 bv = sbw_grid_bevel(uv, span, 0.011, 0.026, 0.32);
		bevel_xy = bv.xy;
		bevel_mask = bv.z;
		float drip = smoothstep(.50,.80,reception_noise(p*vec2(4.1,.45)));
		base *= .82+broad*.25+(grain-.5)*.09;
		float boot_rub = reception_noise(p*vec2(.75,5.5)+8.0)*(1.0-smoothstep(.30,1.35,surface_world.y));
		base *= 1.0-joint*.26-wear_strength*(drip*(.12+low*.13)+low*wear.r*.40+boot_rub*.17);
		base += finish_colour.rgb*(abrasion*.16*low + bevel_mask*.07)*wear_strength;
		ROUGHNESS = clamp(mix(0.72, 0.92, map_r) + low * wear.r * 0.12 - bevel_mask * 0.08, 0.52, 0.96);
		SPECULAR = 0.24;
		relief -= joint*.012;
	} else if (finish_kind == 1 || finish_kind == 2) {
		// Glazed ochre ceramic wall tiles (kind 1) / worn pale stone floor tiles (kind 2).
		float spacing = finish_kind == 1 ? .25 : .5;
		vec2 tile = abs(fract(uv/spacing)-.5);
		float joint = max(smoothstep(.445,.485,tile.x),smoothstep(.445,.485,tile.y));
		vec3 bv = sbw_grid_bevel(uv, vec2(spacing), spacing * 0.032, spacing * 0.085, finish_kind == 1 ? 0.38 : 0.24);
		bevel_xy = bv.xy;
		bevel_mask = bv.z;
		float stain = (smoothstep(.43,.78,broad)*.15+wear.r*.23+joint*dirt*.20)*wear_strength;
		base *= .94+broad*.12+(grain-.5)*.035;
		base = mix(base,base*vec3(.32,.40,.42),joint*.80);
		base *= 1.0-stain;
		float chipped = smoothstep(.38,.49,max(tile.x,tile.y))*smoothstep(.60,.84,reception_noise(floor(uv/spacing)*3.7+4.0));
		base = mix(base,vec3(.12,.16,.16),chipped*.32*wear_strength);
		if (finish_kind == 1) {
			// Ceramic tile glaze: smooth bevel shoulders catch specular highlights cleanly.
			ROUGHNESS = clamp(mix(0.26, 0.46, map_r) + joint * 0.48 + stain * 0.35 + wear.g * 0.14, 0.22, 0.95);
			SPECULAR = mix(0.50, 0.10, joint);
			CLEARCOAT = (1.0 - joint) * clamp(0.56 - stain * 0.42, 0.10, 0.58);
			CLEARCOAT_ROUGHNESS = 0.18;
		} else {
			// Worn pale stone training floor: honed matte-satin stone contrasting against glossy wall tiles.
			ROUGHNESS = clamp(mix(0.56, 0.78, map_r) + joint * 0.26 + stain * 0.22 + wear.g * 0.12 - bevel_mask * 0.04, 0.44, 0.96);
			SPECULAR = mix(0.28, 0.10, joint);
			CLEARCOAT = (1.0 - joint) * 0.06;
			CLEARCOAT_ROUGHNESS = 0.44;
		}
		relief -= joint*.016;
	} else if (finish_kind == 3) {
		// Blue epoxy circulation lane: glossy coat with matte traffic scuffs & panel joints.
		vec3 bv = sbw_grid_bevel(uv, vec2(2.0, 2.0), 0.008, 0.022, 0.22);
		bevel_xy = bv.xy;
		bevel_mask = bv.z;
		base *= .88+broad*.21-wear.r*.19+wear.g*.06;
		ROUGHNESS = clamp(mix(0.22, 0.48, map_r) + broad * 0.14 + wear.r * 0.28 + abrasion * 0.18, 0.20, 0.88);
		SPECULAR = 0.48;
		CLEARCOAT = clamp(0.52 - wear.r * 0.32 - abrasion * 0.22, 0.08, 0.56);
		CLEARCOAT_ROUGHNESS = clamp(0.18 + wear.r * 0.22, 0.14, 0.52);
	} else if (finish_kind == 4) {
		// Directional anti-slip steel/rubber chevrons with crisp raised tread relief.
		vec2 cell = floor(uv/.5);
		vec2 tile = fract(p/.5);
		float lane = mod(cell.x+cell.y,2.0) < 1.0 ? tile.x+tile.y : tile.x-tile.y;
		float tread = smoothstep(.37,.48,abs(fract(lane*4.0)-.5));
		base *= .88+broad*.17-tread*.16-wear.r*.21;
		ROUGHNESS = clamp(mix(0.68, 0.88, map_r) + wear.r * 0.12 - tread * 0.14, 0.42, 0.96);
		SPECULAR = mix(0.20, 0.38, tread);
		METALLIC = tread * 0.18;
		relief += tread*.014;
	} else {
		// Industrial painted/weathered steel (used in 1-1 Plant Room, 1-4 Loading Bay & Tutorial trim).
		vec3 bv = sbw_grid_bevel(uv, vec2(1.2, 1.2), 0.009, 0.024, 0.30);
		bevel_xy = bv.xy;
		bevel_mask = bv.z;
		float chip = bevel_mask * smoothstep(0.42, 0.80, reception_noise(p * 7.5 + vec2(3.1, 11.4))) * wear_strength;
		float scuffed = clamp(abrasion * 0.75 + chip, 0.0, 1.0);
		base *= .90 + broad * .16 - wear.r * .28 * wear_strength;
		base = mix(base, max(base * 1.42, vec3(0.28, 0.31, 0.34)), chip * 0.72);
		ROUGHNESS = clamp(mix(0.36, 0.68, map_r) + wear.r * 0.22 - scuffed * 0.18, 0.22, 0.92);
		METALLIC = clamp(mix(0.38, 0.82, chip) - wear.r * 0.16, 0.14, 0.86);
		SPECULAR = mix(0.42, 0.66, chip);
		CLEARCOAT = clamp(0.18 * (1.0 - wear.r) * (1.0 - chip), 0.0, 0.20);
		CLEARCOAT_ROUGHNESS = 0.36;
	}

	if (finish_kind >= 2 && finish_kind <= 4) {
		vec2 distances = min(p-floor_bounds.xy,floor_bounds.zw-p);
		float edge = floor_bounds.z > floor_bounds.x ? 1.0-smoothstep(.03,.70,min(distances.x,distances.y)) : 0.0;
		float traffic = finish_kind == 3 ? .85 : exp(-abs(p.y-(floor_bounds.y+floor_bounds.w)*.5)*.80);
		float deposit = dirt*(.13+edge*.37)+wear.r*.18+abrasion*traffic*.13;
		base *= 1.0-deposit*wear_strength;
		base += finish_colour.rgb*abrasion*traffic*.27*wear_strength;
		ROUGHNESS = clamp(ROUGHNESS+deposit*.24+abrasion*.10,.20,.98);
	}
	ALBEDO = base;

	// Apply analytical panel/tile bevel normal cleanly in world space.
	if (bevel_mask > 0.001) {
		vec3 world_bevel = horiz
			? vec3(bevel_xy.x, 0.0, bevel_xy.y)
			: (axis.x > axis.z ? vec3(0.0, bevel_xy.y, bevel_xy.x) : vec3(bevel_xy.x, bevel_xy.y, 0.0));
		NORMAL = sbw_apply_world_slope(NORMAL, world_bevel, mat3(VIEW_MATRIX));
	}

	if (!use_surface_maps) {
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
		vec3 a = cross(dy,NORMAL), b = cross(NORMAL,dx);
		float determinant = dot(dx,a);
		vec3 gradient = (a*dFdx(relief)+b*dFdy(relief))*sign(determinant)/max(abs(determinant),.00001);
		NORMAL = normalize(NORMAL-gradient*.32);
	}
	ROUGHNESS = sbw_aa_roughness(NORMAL, ROUGHNESS);
}
