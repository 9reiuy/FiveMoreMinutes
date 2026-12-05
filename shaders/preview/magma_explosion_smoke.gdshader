shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// Airy, soft-particle billboard smoke puffs + ragged ground-hugging flame splashes.
// Uses scene_depth soft feathering so billboards never slice hard lines across floors/walls.

uniform sampler2D smoke_sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D perlin_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform bool is_flame_pass = false;
uniform float age = 0.0;
uniform float heat_decay_time = 0.45;
uniform float smoke_fade_end = 0.78;
uniform float starburst_tint = 0.0;
uniform vec3 blast_origin = vec3(0.0, 0.20, 0.0);

varying vec4 particle;
varying vec3 puff_world_pos;

void vertex() {
	particle = INSTANCE_CUSTOM;
	float t = max(0.0, age - particle.z);

	if (!is_flame_pass) {
		vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
		float seed = particle.x;
		float spin_dir = (fract(seed * 19.7) < 0.5) ? -1.0 : 1.0;
		float ang = seed * TAU + spin_dir * t * 0.35;
		float c = cos(ang);
		float s = sin(ang);
		vec3 cam_r = INV_VIEW_MATRIX[0].xyz;
		vec3 cam_u = INV_VIEW_MATRIX[1].xyz;
		vec3 rot_r = cam_r * c + cam_u * s;
		vec3 rot_u = -cam_r * s + cam_u * c;
		mat4 facing = mat4(
			vec4(rot_r, 0.0),
			vec4(rot_u, 0.0),
			vec4(INV_VIEW_MATRIX[2].xyz, 0.0),
			MODEL_MATRIX[3]
		);
		MODELVIEW_MATRIX = VIEW_MATRIX * facing;
		VERTEX.xy *= size;
		puff_world_pos = (facing * vec4(VERTEX, 1.0)).xyz;
	} else {
		puff_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
}

float soft_particle_fade(vec2 screen_uv, float view_z, float range_m, mat4 inv_proj) {
	float raw_depth = textureLod(scene_depth, screen_uv, 0.0).r;
	vec4 ndc = vec4(screen_uv * 2.0 - 1.0, raw_depth, 1.0);
	vec4 view_scene = inv_proj * ndc;
	float scene_z = view_scene.z / view_scene.w;
	// In Godot view space (-Z forward), fragments in front of opaque geometry have view_z > scene_z.
	float gap = view_z - scene_z;
	return smoothstep(0.0, max(range_m, 0.05), gap);
}

void fragment() {
	float seed = particle.x;
	float role = particle.y;
	float delay = particle.z;
	float local_life = max(particle.w, 0.12);
	float t = age - delay;
	if (t < 0.0 || t >= local_life) {
		discard;
	}
	float life_p = clamp(t / local_life, 0.0, 1.0);
	float depth_soft = soft_particle_fade(SCREEN_UV, VERTEX.z, is_flame_pass ? 0.16 : 0.36, INV_PROJECTION_MATRIX);

	if (is_flame_pass) {
		float from_base = clamp(1.0 - UV.y, 0.0, 1.0);
		float fn1 = texture(cloud_noise, vec2(UV.x * 1.6, from_base * 1.2) + vec2(seed * 4.3, -t * 2.6)).r;
		float fn2 = texture(perlin_noise, vec2(UV.x * 2.4, from_base * 1.8) + vec2(seed * 7.1, -t * 3.4)).r;
		float fn = fn1 * 0.58 + fn2 * 0.42;

		// Asymmetric billowing fire splash instead of uniform vertical candle teardrop.
		float wobble = sin(from_base * 5.2 + seed * TAU) * 0.08 + (fn - 0.5) * 0.24;
		float env_w = 0.44 * sin(clamp(from_base * 0.85 + 0.15, 0.0, 1.0) * PI) * (1.0 - 0.55 * pow(from_base, 1.5));
		float dx = abs(UV.x - 0.5 + wobble);
		float flame_sd = dx / max(env_w, 0.025);

		float erode = smoothstep(0.22 + 0.42 * life_p, 0.82, fn + (1.0 - from_base) * 0.48);
		float radial_pad = 1.0 - smoothstep(0.55, 1.0, length((UV - vec2(0.5)) * 2.0));
		float base_soft = smoothstep(0.02, 0.18, from_base) * (1.0 - smoothstep(0.70, 1.0, from_base));
		float flame_mask = (1.0 - smoothstep(0.45, 1.02, flame_sd)) * erode * base_soft * mix(0.65, 1.0, radial_pad);
		float flame_fade = smoothstep(0.0, 0.07, life_p) * (1.0 - smoothstep(0.40, 1.0, life_p));
		float flame_alpha = clamp(flame_mask * flame_fade * depth_soft * 0.86, 0.0, 0.86);
		if (flame_alpha < 0.012) {
			discard;
		}

		float inner_core = (1.0 - smoothstep(0.14, 0.58, flame_sd)) * (1.0 - smoothstep(0.08, 0.68, from_base)) * erode;
		vec3 flame_edge = vec3(2.35, 0.46, 0.05);
		vec3 flame_core = vec3(4.8, 3.25, 0.95);
		ALBEDO = mix(flame_edge, flame_core, clamp(inner_core * 1.4, 0.0, 1.0));
		ALPHA = flame_alpha;
	} else {
		vec2 q = UV - vec2(0.5);
		float r2 = dot(q, q) * 4.0;
		if (r2 >= 1.0) {
			discard;
		}

		float tile_id = floor(fract(seed * 17.3) * 4.0);
		vec2 tile = vec2(mod(tile_id, 2.0), floor(tile_id * 0.5));
		vec2 warp_scroll = vec2(seed * 3.7, -t * 0.55 + seed * 5.9);
		float n_cloud = texture(cloud_noise, UV * 1.25 + warp_scroll).r;
		float n_perlin = texture(perlin_noise, UV * 1.75 - warp_scroll * 0.7).r;
		float billow = n_cloud * 0.60 + n_perlin * 0.40;

		vec2 warped_local = clamp(UV + vec2(n_cloud - 0.5, n_perlin - 0.5) * (0.14 + 0.14 * life_p), vec2(0.015), vec2(0.985));
		vec4 puff = texture(smoke_sheet, (tile + warped_local) * 0.5);

		float radial_soft = pow(clamp(1.0 - r2, 0.0, 1.0), 1.25);
		float dissolve_thresh = life_p * 0.46;
		float erosion = smoothstep(dissolve_thresh, dissolve_thresh + 0.52, billow * 0.68 + radial_soft * 0.55);
		float wispy_density = clamp(mix(puff.a, puff.a * (0.50 + 0.65 * billow), 0.72) * radial_soft * erosion, 0.0, 1.0);

		bool is_skirt = role > 0.85;
		float fireball_phase = (1.0 - smoothstep(0.045, 0.165, age)) * (is_skirt ? 0.35 : 1.0);
		float smoke_cap = is_skirt ? 0.40 : 0.56;
		float peak_cap = mix(smoke_cap, 0.82, fireball_phase);
		float fade_in = smoothstep(0.0, 0.032, t);
		float fade_out = 1.0 - smoothstep(0.30, 1.0, life_p);

		float alpha = wispy_density * peak_cap * fade_in * fade_out * depth_soft;
		if (alpha < 0.008 || age >= smoke_fade_end + 0.25) {
			discard;
		}

		vec3 rel = puff_world_pos - blast_origin;

		// Early fireball burst palette (bright cream-gold cluster + subtle upper lavender highlight).
		vec3 burst_core = vec3(4.4, 3.6, 1.6);
		vec3 burst_edge = vec3(2.4, 0.92, 0.18);
		vec3 burst_lavender = vec3(3.6, 2.3, 3.4);
		float up_mask = clamp((rel.y - 0.15) * 0.85 + 0.22, 0.0, 1.0) * (0.28 + 0.55 * starburst_tint);
		vec3 burst_col = mix(burst_edge, burst_core, smoothstep(0.16, 0.74, radial_soft * (0.5 + 0.5 * puff.r)));
		burst_col = mix(burst_col, burst_lavender, up_mask * 0.48 * billow);

		// Deep dark charcoal soot + saturated fire-lit upper/inner billows (crisp stylized contrast).
		float heat_env = 1.0 - smoothstep(0.12, max(heat_decay_time, 0.22), age);
		vec3 soot_col = mix(vec3(0.024, 0.018, 0.020), vec3(0.065, 0.048, 0.046), clamp(billow * 0.72 + puff.r * 0.28, 0.0, 1.0));
		float lit_pocket = clamp(billow * 0.75 + (-q.x * 0.20 + q.y * 0.28) + 0.16 * (1.0 - role * 0.35), 0.0, 1.0);
		float col_fire_gate = mix(0.35, 1.0, step(0.38, fract(seed * 7.3)));
		float fire_lit = is_skirt ? 0.0 : smoothstep(0.40, 0.74, lit_pocket) * heat_env * col_fire_gate;
		vec3 fire_smoke_col = mix(vec3(1.40, 0.30, 0.05), vec3(3.05, 0.98, 0.20), smoothstep(0.28, 0.82, billow * radial_soft + 0.25));
		vec3 smoke_col = mix(soot_col, fire_smoke_col, fire_lit);

		float underglow = (1.0 - smoothstep(0.10, 0.62, age)) * exp(-max(rel.y, 0.0) * 1.45) * exp(-length(rel.xz) * 0.85);
		smoke_col += vec3(0.42, 0.10, 0.02) * underglow;

		ALBEDO = mix(smoke_col, burst_col, clamp(fireball_phase * 1.15, 0.0, 1.0));
		ALPHA = alpha;
	}
}
