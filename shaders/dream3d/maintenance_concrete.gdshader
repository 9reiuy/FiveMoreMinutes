shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/dream3d/passage_end_fade.gdshaderinc"
#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform vec4 concrete_colour : source_color = vec4(0.32, 0.35, 0.36, 1.0);
uniform bool floor_surface = false;
uniform float wetness : hint_range(0.0, 1.0) = 0.45;
uniform float wear_amount : hint_range(0.0, 1.0) = 0.42;
uniform vec4 wear_floor_bounds = vec4(0.0);
uniform bool use_concrete_maps = false;
uniform sampler2D concrete_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_roughness : hint_roughness_r, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float map_normal_strength = 0.58;
uniform float drip_strength : hint_range(0.0, 1.0) = 0.44;

varying vec3 surface_world;
varying vec3 normal_world;

float hash21(vec2 p) {
	uvec2 cell = uvec2(ivec2(p));
	uint h = cell.x * 374761393u + cell.y * 668265263u + 2246822519u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = h ^ (h >> 16u);
	return float(h & 16777215u) / 16777216.0;
}

float noise21(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

// Short abrasions on a fixed surface grid, with no animated or screen noise.
float concrete_scuff(vec2 point) {
	vec2 cell = floor(point / 0.95);
	float seed = hash21(cell + vec2(17.0, 31.0));
	vec2 shift = vec2(hash21(cell + 7.0), hash21(cell + 23.0)) * 0.28 - 0.14;
	vec2 offset = mod(point, 0.95) - 0.475 - shift;
	float angle = (hash21(cell + 5.0) - 0.5) * 2.6;
	vec2 direction = vec2(cos(angle), sin(angle));
	float half_length = mix(0.07, 0.23, seed);
	vec2 closest = direction * clamp(dot(offset, direction), -half_length, half_length);
	return (1.0 - smoothstep(0.012, 0.034, distance(offset, closest))) * smoothstep(0.67, 0.86, seed);
}

void vertex() {
	surface_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 wn = normalize(normal_world);
	vec3 n = abs(wn);
	bool is_top = n.y >= 0.65;
	vec2 uv = surface_world.xz;
	if (!is_top) {
		uv = (n.x > n.z) ? surface_world.zy : surface_world.xy;
	}
	vec2 pixel = floor(uv * 32.0) / 32.0;
	float aggregate = hash21(floor(uv * 32.0));
	float mottling = noise21(pixel * 1.35);
	float fine = noise21(pixel * 7.0);

	// Slab/formwork panel joints + anti-aliased bevel shoulders.
	vec2 span = vec2(2.0);
	vec2 panel = abs(fract(uv / span) - 0.5);
	vec2 aa = clamp(fwidth(uv) * 0.5, vec2(0.004), vec2(0.04));
	float joint = max(smoothstep(0.491 - aa.x * 0.5, 0.498, panel.x), smoothstep(0.491 - aa.y * 0.5, 0.498, panel.y));
	vec3 bevel_info = sbw_grid_bevel(uv, span, 0.012, 0.030, 0.34);

	float pits = step(0.968, aggregate);
	float damp_field = noise21(pixel * 0.73 + vec2(9.2, 4.1)) * 0.65 + noise21(pixel * 1.9 + vec2(3.1, 12.7)) * 0.35;
	float damp = smoothstep(0.44, 0.74, damp_field) * wetness;
	float puddle = floor_surface ? smoothstep(0.66, 0.86, damp_field) * wetness : 0.0;

	// Subtle chipped aggregate edge wear along panel bevels.
	float edge_chip = bevel_info.z * smoothstep(0.42, 0.80, noise21(pixel * 5.8 + vec2(14.0, 2.0)));
	float variation = 0.78 + mottling * 0.28 + (fine - 0.5) * 0.09 + (aggregate - 0.5) * 0.07;
	vec3 dry = concrete_colour.rgb * variation;
	dry = mix(dry, dry * 1.16 + vec3(0.02), edge_chip * 0.42);
	ALBEDO = mix(dry, dry * vec3(0.50, 0.58, 0.62), damp) * mix(1.0, 0.56, joint) * mix(1.0, 0.56, pits);
	METALLIC = 0.0;

	float map_r = 0.5;
	if (use_concrete_maps) {
		vec2 map_uv = uv * 0.28;
		map_r = texture(concrete_roughness, map_uv).r;
		float n_atten = mix(1.0, 0.22, puddle);
		NORMAL = sbw_cotangent_normal(NORMAL, VERTEX, map_uv, texture(concrete_normal, map_uv).rgb, map_normal_strength * n_atten);
	}
	float base_rough = mix(0.74, 0.93, mix(mottling, map_r, use_concrete_maps ? 0.72 : 0.0));
	ROUGHNESS = mix(base_rough, 0.24, damp);
	ROUGHNESS = mix(ROUGHNESS, 0.11, puddle);
	SPECULAR = mix(0.20, 0.48, damp);
	SPECULAR = mix(SPECULAR, 0.65, puddle);
	CLEARCOAT = clamp(puddle * 0.72 + damp * (floor_surface ? 0.16 : 0.06), 0.0, 0.78);
	CLEARCOAT_ROUGHNESS = mix(0.32, 0.08, puddle);

	if (wear_amount > 0.0) {
		float patch = smoothstep(0.37, 0.79, noise21(pixel * 1.58 + vec2(9.0, 14.0)));
		float abrasion = concrete_scuff(pixel);
		float edge = 0.0;
		if (floor_surface && (wear_floor_bounds.z > wear_floor_bounds.x)) {
			vec2 edge_distance = min(pixel - wear_floor_bounds.xy, wear_floor_bounds.zw - pixel);
			edge = 1.0 - smoothstep(0.04, 0.68, min(edge_distance.x, edge_distance.y));
		} else if (!is_top) {
			edge = 1.0 - smoothstep(0.04, 0.65, max(0.0, surface_world.y));
		}
		float streak = !is_top ? smoothstep(0.56, 0.86, noise21(vec2(pixel.x * 3.8, pixel.y * 0.35) + vec2(4.1, 11.2))) * (1.0 - smoothstep(0.3, 2.2, max(0.0, surface_world.y))) : 0.0;
		float deposit = patch * mix(0.24, 1.0, edge) + joint * max(edge, 0.35) * 0.28 + streak * 0.45;
		float drag_mark = floor_surface ? concrete_scuff(pixel * 0.74 + vec2(8.6, 4.1)) : 0.0;
		ALBEDO *= 1.0 - wear_amount * (deposit * 0.38 + drag_mark * 0.30);
		ALBEDO *= 1.0 + abrasion * wear_amount * 0.16;
		ROUGHNESS = clamp(ROUGHNESS + wear_amount * (deposit * 0.16 + abrasion * 0.06) - edge_chip * 0.08, 0.10, 0.98);
		SPECULAR *= 1.0 - deposit * wear_amount * 0.20;
	}

	// Apply analytical panel-joint bevel slope cleanly in world space.
	vec3 world_bevel = is_top
		? vec3(bevel_info.x, 0.0, bevel_info.y)
		: (n.x > n.z ? vec3(0.0, bevel_info.y, bevel_info.x) : vec3(bevel_info.x, bevel_info.y, 0.0));
	NORMAL = sbw_apply_world_slope(NORMAL, world_bevel * mix(1.0, 0.35, puddle), mat3(VIEW_MATRIX));

	if (!use_concrete_maps) {
		float height_value = (fine * 0.012 + pits * -0.018 - joint * 0.016);
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 gradient = (r1 * dFdx(height_value) + r2 * dFdy(height_value)) * sign(det) / max(abs(det), 0.00001);
		NORMAL = normalize(NORMAL - gradient * 0.42 * mix(1.0, 0.25, puddle));
	}

	float wet_drip = max(puddle, smoothstep(0.32, 0.72, damp) * 0.65);
	if (floor_surface && is_top && wet_drip > 0.08 && drip_strength > 0.001) {
		// Sparse slow ceiling pipe drips ringing inside damp & wet concrete pools.
		vec2 drip = sbw_rain_ripples(surface_world.xz, TIME, 0.68, 0.88, 0.68, drip_strength * 0.55 * wet_drip);
		NORMAL = sbw_apply_world_slope(NORMAL, vec3(drip.x, 0.0, drip.y), mat3(VIEW_MATRIX));
	}

	ROUGHNESS = sbw_aa_roughness(NORMAL, ROUGHNESS);
	apply_passage_end_fade(surface_world.x, ALBEDO, ROUGHNESS, SPECULAR);
}
