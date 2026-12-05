shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Rain-drenched precast coastal concrete tetrapods (wave-breaker armor blocks)
// along the Red Sea seawall toe: real concrete aggregate + normal + roughness,
// wave-soaked lower legs, subtle crimson surf bounce, and crisp cool overcast
// shoulder catch-lights so their sculptural 4-legged silhouettes read cleanly.

uniform sampler2D concrete_albedo : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_roughness : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float clear_sky : hint_range(0.0, 1.0) = 1.0;

varying vec3 world_pos;
varying vec3 world_normal;

float h21(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float n2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x),
		mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= max(dot(w, vec3(1.0)), 0.0001);

	float scale = 0.28;
	vec2 uv_x = world_pos.zy * scale;
	vec2 uv_y = world_pos.xz * scale;
	vec2 uv_z = world_pos.xy * scale;

	vec3 alb = texture(concrete_albedo, uv_x).rgb * w.x
		+ texture(concrete_albedo, uv_y).rgb * w.y
		+ texture(concrete_albedo, uv_z).rgb * w.z;
	float rgh = texture(concrete_roughness, uv_x).r * w.x
		+ texture(concrete_roughness, uv_y).r * w.y
		+ texture(concrete_roughness, uv_z).r * w.z;

	vec2 nx = texture(concrete_normal, uv_x).rg * 2.0 - 1.0;
	vec2 ny = texture(concrete_normal, uv_y).rg * 2.0 - 1.0;
	vec2 nz = texture(concrete_normal, uv_z).rg * 2.0 - 1.0;
	vec3 bump = vec3(0.0, nx.y, nx.x) * w.x + vec3(ny.x, 0.0, ny.y) * w.y + vec3(nz.x, nz.y, 0.0) * w.z;
	vec3 wn = normalize(n + bump * 0.42);
	NORMAL = normalize(mat3(VIEW_MATRIX) * wn);

	float patch_var = n2(world_pos.xz * 0.14) * 0.6 + n2(world_pos.xy * 0.48 + 3.7) * 0.4;
	float y = world_pos.y;
	// Wave-soaked dark splash skirt up to ~2.4m above sea level
	float splash_h = 1.65 + 1.15 * patch_var;
	float wet_zone = 1.0 - smoothstep(splash_h - 0.85, splash_h + 0.75, y);
	// Wet blood-crimson tide stain right along the churning surf contact band
	float crimson_stain = (1.0 - smoothstep(-0.2, 1.05 + 0.45 * patch_var, y));
	// Thin dried salt/foam crust just above the surge line
	float foam_collar = smoothstep(0.55, 0.82, patch_var)
		* (1.0 - smoothstep(0.18, 0.72, abs(y - (0.72 + 0.35 * patch_var))));

	// Rain-drenched dark coastal cast-concrete matching the brooding wet basalt seawall
	vec3 dry_stone = alb * vec3(0.31, 0.38, 0.45) * (0.74 + 0.42 * patch_var);
	vec3 wet_stone = dry_stone * vec3(0.40, 0.44, 0.48);
	vec3 col = mix(dry_stone, wet_stone, wet_zone * 0.90);
	col = mix(col, col * vec3(1.16, 0.48, 0.52) + vec3(0.026, 0.003, 0.005), crimson_stain * 0.72);
	col = mix(col, vec3(0.28, 0.27, 0.29), foam_collar * 0.30);

	ALBEDO = col;
	ROUGHNESS = mix(0.76 + 0.16 * rgh, 0.26 + 0.18 * rgh, clamp(wet_zone * 0.85 + 0.25, 0.0, 1.0));
	SPECULAR = mix(0.22, 0.46, clamp(wet_zone * 0.8 + 0.25, 0.0, 1.0));
	AO = smoothstep(-0.6, 1.6, y) * 0.40 + 0.60;
	AO_LIGHT_AFFECT = 0.48;

	// Subtle crimson Red Sea bounce on lower sea-facing undersides + restrained misty cool rim on wet crowns
	float sea_side = smoothstep(-0.15, 0.70, -wn.x + 0.35 * wn.z);
	float up_shoulder = smoothstep(0.18, 0.88, wn.y);
	float fres = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.4);
	vec3 sea_bounce = vec3(0.018, 0.0022, 0.0034) * crimson_stain * (0.4 + 0.6 * sea_side);
	vec3 sky_rim = vec3(0.0075, 0.0125, 0.0190) * (up_shoulder * 0.58 + fres * 0.52) * smoothstep(-0.1, 1.3, y) * mix(0.62, 1.0, clear_sky);
	EMISSION = sea_bounce + sky_rim;
}
