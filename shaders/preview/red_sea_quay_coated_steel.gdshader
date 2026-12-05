shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D steel_colour : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D steel_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D steel_roughness : hint_default_white, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 dry_paint : source_color = vec4(0.36, 0.43, 0.49, 1.0);
uniform vec4 oxide_primer : source_color = vec4(0.40, 0.31, 0.27, 1.0);
uniform vec4 cleaned_steel : source_color = vec4(0.52, 0.56, 0.55, 1.0);
uniform vec2 dry_roughness = vec2(0.75, 0.90);
uniform float chipped_paint : hint_range(0.0, 1.0) = 0.40;
uniform float grain_normal_strength : hint_range(0.0, 1.0) = 0.47;

float pitting_hash(vec2 cell) {
	vec3 seed = fract(cell.xyx * vec3(0.1031, 0.11369, 0.13787));
	seed += dot(seed, seed.yzx + 19.19);
	return fract((seed.x + seed.y) * seed.z);
}

float pitting_noise(vec2 position) {
	vec2 cell = floor(position);
	vec2 blend = fract(position);
	blend = blend * blend * (3.0 - 2.0 * blend);
	return mix(mix(pitting_hash(cell), pitting_hash(cell + vec2(1, 0)), blend.x),
		mix(pitting_hash(cell + vec2(0, 1)), pitting_hash(cell + vec2(1, 1)), blend.x), blend.y);
}

void fragment() {
	// U follows the short cross section and V the actual length of the rolled member.
	vec2 grain_uv = UV * vec2(2.1, 0.48);
	vec3 scan = texture(steel_colour, grain_uv).rgb;
	float metal_marks = texture(steel_roughness, grain_uv).r;
	float blotch = pitting_noise(UV * vec2(1.4, 0.80));
	float score = pitting_noise(UV * vec2(9.0, 3.1));
	float end_wear = 1.0 - smoothstep(0.035, 0.22, min(UV2.y, 1.0 - UV2.y));
	float abrasion = (blotch * 0.68 + score * 0.32) + (COLOR.r * 0.09 + end_wear * 0.11) * chipped_paint;
	float threshold = mix(0.64, 0.51, chipped_paint);
	float oxide = smoothstep(threshold, threshold + 0.24, abrasion) * chipped_paint;
	// The chamfer is modeled. Its occasional clean flecks still use the scene lights.
	float bright_chip = smoothstep(0.71, 0.91, abrasion) * COLOR.r * chipped_paint;
	vec3 paint = dry_paint.rgb * mix(0.80, 1.12, blotch);
	vec3 worn = mix(oxide_primer.rgb, cleaned_steel.rgb, bright_chip * 0.46);
	float rolled_grain = clamp((metal_marks - 0.37) * 0.9, -0.14, 0.14);
	// Deep dark rain-soaked industrial steel so tall lattice towers cut dramatic silhouettes against the lit seawall
	ALBEDO = mix(paint, worn, oxide) * (vec3(0.87 + rolled_grain) + scan * 0.22) * vec3(0.42, 0.48, 0.56);
	ROUGHNESS = mix(max(0.30, dry_roughness.x - 0.24), dry_roughness.y - 0.14, 0.28 + metal_marks * 0.46 + oxide * 0.16);
	METALLIC = mix(0.16, 0.44, bright_chip);
	SPECULAR = mix(0.42, 0.68, bright_chip);
	NORMAL_MAP = texture(steel_normal, grain_uv).rgb;
	NORMAL_MAP_DEPTH = grain_normal_strength;
}
