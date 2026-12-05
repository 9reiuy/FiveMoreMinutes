shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D finish : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D finish_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D finish_roughness : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color;
uniform bool timber = true;
varying vec3 floor_world;

void vertex() {
	floor_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float variation(vec2 cell) {
	uvec2 index = uvec2(ivec2(cell));
	uint value = index.x * 374761393u + index.y * 668265263u + 2246822519u;
	value = (value ^ (value >> 13u)) * 1274126177u;
	return float((value ^ (value >> 16u)) & 16777215u) / 16777216.0;
}

float patch(vec2 p, vec2 center, vec2 scale) {
	return 1.0 - smoothstep(0.22, 1.04, length((p - center) * scale));
}

vec2 stone_face(float sample_id) {
	if (sample_id < 0.25) {
		return vec2(0.119, 0.069);
	}
	if (sample_id < 0.50) {
		return vec2(0.475, 0.068);
	}
	if (sample_id < 0.75) {
		return vec2(0.455, 0.398);
	}
	return vec2(0.370, 0.721);
}

void fragment() {
	vec2 p = floor_world.xz;
	vec2 span = timber ? vec2(0.31, 2.83) : vec2(1.25, 1.54);
	vec2 field = (p + vec2(floor_world.y * 0.39, floor_world.y * 0.55)) / span;
	float row = floor(field.x);
	field.y += timber ? variation(vec2(row, 43.0)) * 2.38 : mod(row, 2.0) * 0.5;
	vec2 id = floor(field);
	vec2 cell = fract(field);
	vec2 distance_to_joint = min(cell, 1.0 - cell) * span;
	// Screen-space joint filtering follows the two 0-7 ground materials.
	vec2 aa = max(fwidth(p) * 0.5, vec2(0.0012));
	vec2 seam = timber ? vec2(0.010, 0.012) : vec2(0.016, 0.020);
	vec2 cover = smoothstep(seam - aa, seam + aa, distance_to_joint);
	vec2 bevel = smoothstep(seam * 2.5 - aa, seam * 2.5 + aa, distance_to_joint);
	float panel = cover.x * cover.y;
	float face = bevel.x * bevel.y;
	float batch = variation(id);

	// The walnut follows the length of each board. Stone samples one photographed tile face.
	vec2 texture_span = timber ? vec2(0.105, 0.69) : vec2(0.208, 0.214);
	vec2 scan = timber ? vec2(batch * 0.73, fract(batch * 17.17) * 0.76) : stone_face(batch);
	vec2 sx = dFdx(p) / span * texture_span;
	vec2 sy = dFdy(p) / span * texture_span;
	vec2 uv = scan + cell * texture_span;
	vec3 photo = textureGrad(finish, uv, sx, sy).rgb;
	float micro = textureGrad(finish_roughness, uv, sx, sy).r;
	float luma = dot(photo, vec3(0.25, 0.57, 0.18));
	float weather = dot(texture(wear, p * 0.32 + vec2(0.31, 0.19)).rgb, vec3(0.30, 0.48, 0.22));
	float worn_grain = texture(wear, p * vec2(1.04, 0.38) + vec2(0.16, 0.83)).r;
	float grain = smoothstep(0.06, 0.51, weather * 0.65 + worn_grain * 0.35);

	float entry = patch(p, vec2(-0.54, 6.87), vec2(0.45, 0.83));
	float stairs = patch(p, vec2(8.56, 1.11), vec2(0.76, 0.57));
	float service = patch(p, vec2(-7.44, -2.9), vec2(1.02, 0.25));
	float near_wall = smoothstep(10.27, 11.94, abs(p.x)) * (1.0 - grain) * 0.71;
	float chair_lane = patch(p, vec2(-8.96, 3.49), vec2(0.46, 0.88));
	float wood_wear = max(max(entry, stairs), max(service * 0.87, chair_lane * 0.74));
	float stone_wear = max(patch(p, vec2(5.71, 2.1), vec2(0.81, 0.24)),
		patch(p, vec2(-4.86, -4.71), vec2(0.29, 0.86)) * 0.84);
	float traffic = (timber ? wood_wear : stone_wear) * (floor_world.y > 1.0 ? 0.32 : 1.0);
	float rubbed = traffic * grain;
	float deposits = max(0.34 * (1.0 - grain), near_wall) * (0.54 + 0.46 * worn_grain);

	vec3 color = tint.rgb * (timber ? mix(0.47, 1.51, smoothstep(0.024, 0.45, luma)) : 0.41 + 1.63 * luma);
	color *= (0.85 + 0.26 * batch) * (0.88 + 0.21 * grain);
	float rubbing_mask = smoothstep(0.067, 0.238, worn_grain) * rubbed;
	color = mix(color, color * vec3(1.36, 1.28, 1.17), rubbing_mask * 0.82);
	color *= 1.0 - deposits * 0.51;
	float damage = variation(id + vec2(39.0, 67.0));
	float scar_center = 0.43 + (batch - 0.5) * 0.26;
	float scar_axis = cell.x - scar_center + (cell.y - 0.5) * (batch - 0.44) * 0.42
		+ sin(cell.y * 17.0 + damage * 8.0) * 0.014;
	float scar_pixel = max(fwidth(p.x) / span.x * 0.52, 0.005);
	float width = mix(0.015, 0.035, batch);
	float scar = (1.0 - smoothstep(width - scar_pixel, width + scar_pixel, abs(scar_axis))) *
		smoothstep(0.13, 0.26, cell.y) * (1.0 - smoothstep(0.56 + batch * 0.13, 0.82, cell.y));
	color *= 1.0 - scar * step(mix(0.97, 0.70, traffic), damage) * (0.21 + grain * 0.39);

	vec3 joint = tint.rgb * mix(0.23, 0.39, grain);
	ALBEDO = mix(joint, color * mix(0.91, 1.0, face), panel);
	ROUGHNESS = mix(0.95, 0.55 + micro * 0.23 + deposits * 0.15 - rubbed * 0.16, panel);
	SPECULAR = mix(0.11, 0.31 + 0.13 * rubbed, panel);
	CLEARCOAT = panel * rubbed * 0.14;
	CLEARCOAT_ROUGHNESS = 0.42;

	vec2 seam_slope = -sign(0.5 - cell) * (cover - bevel) * cover.yx * (timber ? 0.24 : 0.36);
	vec2 grain_normal = (textureGrad(finish_normal, uv, sx, sy).rg * 2.0 - 1.0) * vec2(0.24, -0.24);
	vec2 profile = seam_slope + grain_normal * panel;
	mat3 world_to_view = mat3(VIEW_MATRIX);
	float top_face = max(0.0, dot(NORMAL, world_to_view[1]));
	NORMAL = normalize(NORMAL + world_to_view * vec3(profile.x, 0.0, profile.y) * top_face);
}
