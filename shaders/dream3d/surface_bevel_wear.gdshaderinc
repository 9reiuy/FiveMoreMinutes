// Shared anti-aliased bevel normals, edge wear, grime breakup, and triplanar
// normal helpers. All highlights are driven strictly by real lights & IBL.

float sbw_hash(vec2 p) {
	uvec2 cell = uvec2(ivec2(floor(p)));
	uint h = cell.x * 374761393u + cell.y * 668265263u + 2246822519u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = h ^ (h >> 16u);
	return float(h & 16777215u) / 16777216.0;
}

float sbw_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(sbw_hash(i), sbw_hash(i + vec2(1.0, 0.0)), f.x),
		mix(sbw_hash(i + vec2(0.0, 1.0)), sbw_hash(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float sbw_fbm(vec2 p) {
	return sbw_noise(p) * 0.55
		+ sbw_noise(p * 2.13 + vec2(7.3, 1.9)) * 0.30
		+ sbw_noise(p * 4.41 + vec2(2.1, 9.7)) * 0.15;
}

// Toksvig-style normal derivative roughness widening prevents distant edge/normal shimmer.
float sbw_aa_roughness(vec3 view_normal, float roughness) {
	vec3 dnx = dFdx(view_normal);
	vec3 dny = dFdy(view_normal);
	float variance = min(0.5 * (dot(dnx, dnx) + dot(dny, dny)), 0.14);
	return clamp(sqrt(min(1.0, roughness * roughness + variance)), 0.06, 0.99);
}

// Apply a world-space slope perturbation cleanly onto the view-space NORMAL.
vec3 sbw_apply_world_slope(vec3 view_normal, vec3 world_slope, mat3 view_mat) {
	vec3 vs = view_mat * world_slope;
	vs -= view_normal * dot(vs, view_normal);
	return normalize(view_normal + vs);
}

// Tangent-free cotangent-frame normal mapping (works on BoxMesh, batched & triplanar meshes).
vec3 sbw_cotangent_normal(vec3 view_normal, vec3 view_pos, vec2 uv, vec3 map_rgb, float strength) {
	vec3 map_n = map_rgb * 2.0 - 1.0;
	vec3 dp1 = dFdx(view_pos);
	vec3 dp2 = dFdy(view_pos);
	vec2 duv1 = dFdx(uv);
	vec2 duv2 = dFdy(uv);
	vec3 dp2perp = cross(dp2, view_normal);
	vec3 dp1perp = cross(view_normal, dp1);
	vec3 t = dp2perp * duv1.x + dp1perp * duv2.x;
	vec3 b = dp2perp * duv1.y + dp1perp * duv2.y;
	float inv_max = inversesqrt(max(max(dot(t, t), dot(b, b)), 1e-8));
	return normalize(view_normal * max(map_n.z, 0.35) + (t * map_n.x + b * map_n.y) * (inv_max * strength));
}

// True triplanar normal mapping in world space (avoids tangent-space channel distortion).
vec3 sbw_triplanar_normal(
	vec3 view_normal,
	vec3 world_normal,
	vec3 sample_pos,
	sampler2D nmap,
	vec2 uv_scale,
	vec2 uv_offset,
	float strength,
	mat3 view_mat
) {
	vec3 wn = normalize(world_normal);
	vec3 w = pow(max(abs(wn), vec3(0.0001)), vec3(8.0));
	w /= (w.x + w.y + w.z);
	vec2 uv_x = sample_pos.zy * uv_scale + uv_offset;
	vec2 uv_y = sample_pos.xz * uv_scale + uv_offset;
	vec2 uv_z = sample_pos.xy * uv_scale + uv_offset;
	vec2 nx = (texture(nmap, uv_x).rg * 2.0 - 1.0) * strength;
	vec2 ny = (texture(nmap, uv_y).rg * 2.0 - 1.0) * strength;
	vec2 nz = (texture(nmap, uv_z).rg * 2.0 - 1.0) * strength;
	// Map each planar XY tangent slope onto its orthogonal world axes.
	vec3 slope_x = vec3(0.0, -nx.y, nx.x * sign(wn.x));
	vec3 slope_y = vec3(ny.x, 0.0, ny.y * sign(wn.y));
	vec3 slope_z = vec3(nz.x * sign(wn.z), -nz.y, 0.0);
	vec3 world_slope = slope_x * w.x + slope_y * w.y + slope_z * w.z;
	return sbw_apply_world_slope(view_normal, world_slope, view_mat);
}

// Anti-aliased analytical bevel slope for repeating tile/slab/panel grids.
// Returns xy = bevel slope in surface plane, z = chamfer edge mask (0..1).
vec3 sbw_grid_bevel(vec2 metres, vec2 span, float joint_half, float bevel_width, float strength) {
	vec2 dx = dFdx(metres);
	vec2 dy = dFdy(metres);
	vec2 footprint = max(abs(dx) + abs(dy), vec2(0.002));
	vec2 half_px = footprint * 0.5;
	vec2 within = fract(metres / span) * span;
	vec2 rim = min(within, span - within);
	vec2 near_edge = rim - vec2(joint_half);
	vec2 shoulder = vec2(bevel_width);
	vec2 cov = (
		clamp(near_edge + half_px, vec2(0.0), shoulder)
		- clamp(near_edge - half_px, vec2(0.0), shoulder)
		- clamp(half_px - rim - vec2(joint_half), vec2(0.0), shoulder)
	) / footprint;
	vec2 slab_cov = smoothstep(-half_px, half_px, near_edge);
	vec2 fade = 1.0 - smoothstep(shoulder, shoulder * 3.0, footprint);
	vec2 slope = sign(within - span * 0.5) * cov * slab_cov.yx * fade * strength;
	float mask = clamp(max(cov.x * slab_cov.y, cov.y * slab_cov.x) * max(fade.x, fade.y), 0.0, 1.0);
	return vec3(slope, mask);
}

// Analytical anti-aliased bevel normal & edge mask for axis-aligned box/panel geometry.
// Returns xyz = world-space bevel slope to add via sbw_apply_world_slope, w = edge proximity mask (0..1).
vec4 sbw_box_bevel(
	vec3 local_pos,
	vec3 local_normal,
	vec3 bounds_center,
	vec3 bounds_half,
	mat3 model_normal_mat,
	float bevel_width,
	float strength
) {
	vec3 ln = normalize(local_normal);
	vec3 an = abs(ln);
	float max_axis = max(an.x, max(an.y, an.z));
	// Only chamfer crisp box/panel faces, leaving smooth curved cylinders/spheres untouched.
	float planar_face = smoothstep(0.90, 0.985, max_axis);
	vec3 safe_half = max(bounds_half, vec3(0.001));
	vec3 rel = local_pos - bounds_center;
	vec3 dist_to_edge = max(safe_half - abs(rel), vec3(0.0));

	// Filter bevel width cleanly against local pixel footprint to avoid shimmering.
	vec3 local_fp = max(abs(dFdx(local_pos)) + abs(dFdy(local_pos)), vec3(0.0015));
	vec3 face_mask = vec3(1.0) - step(vec3(0.75), an);
	// Shrink bevel on very thin trim pieces so narrow faces stay clean.
	vec3 bw = min(vec3(bevel_width), safe_half * 0.38);
	vec3 valid_span = smoothstep(vec3(0.006), vec3(0.024), safe_half);
	vec3 aa_fade = 1.0 - smoothstep(bw * 0.9, bw * 3.0, local_fp);

	vec3 ramp = (1.0 - smoothstep(vec3(0.0), max(bw, vec3(0.002)), dist_to_edge)) * face_mask * valid_span * aa_fade * planar_face;
	vec3 dir = sign(rel);
	vec3 local_slope = dir * ramp * strength;
	// Transform slope from local space to world space via model basis.
	vec3 world_slope = normalize(model_normal_mat[0]) * local_slope.x
		+ normalize(model_normal_mat[1]) * local_slope.y
		+ normalize(model_normal_mat[2]) * local_slope.z;
	float edge_mask = clamp(max(ramp.x, max(ramp.y, ramp.z)), 0.0, 1.0);
	return vec4(world_slope, edge_mask);
}

// Single jittered-grid layer of expanding concentric rain/drip ripples.
vec2 sbw_ripple_layer(vec2 p, float t, float sparse_thresh) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	float h0 = sbw_hash(cell + vec2(11.3, 27.9));
	if (h0 < sparse_thresh) {
		return vec2(0.0);
	}
	float phase = fract(t + h0);
	float cycle = floor(t + h0);
	vec2 center = vec2(
		0.22 + 0.56 * sbw_hash(cell + vec2(cycle * 3.7, 5.1)),
		0.22 + 0.56 * sbw_hash(cell + vec2(9.2, cycle * 4.3))
	);
	vec2 delta = local - center;
	float dist = length(delta);
	float radius = phase * 0.44;
	float ring_band = exp(-pow((dist - radius) * 18.0, 2.0));
	float wave = sin((dist - radius) * 44.0) * ring_band;
	float env = smoothstep(0.0, 0.08, phase) * pow(1.0 - phase, 1.85);
	vec2 dir = delta / max(dist, 0.002);
	return dir * wave * env;
}

// Procedural anti-aliased rain / pipe-drip water ripple normal slope in world XZ.
// Automatically fades out at distant pixel footprints to prevent aliasing/shimmer.
vec2 sbw_rain_ripples(vec2 world_xz, float time, float rate, float cell_scale, float sparse_thresh, float strength) {
	vec2 fp = abs(dFdx(world_xz)) + abs(dFdy(world_xz));
	float max_fp = max(fp.x, fp.y);
	float aa_fade = 1.0 - smoothstep(0.030, 0.125, max_fp);
	if (aa_fade <= 0.001 || strength <= 0.001) {
		return vec2(0.0);
	}
	vec2 p = world_xz * cell_scale;
	float t = time * rate;
	vec2 r1 = sbw_ripple_layer(p, t, sparse_thresh);
	vec2 r2 = sbw_ripple_layer(p * 1.37 + vec2(4.7, 9.3), t * 1.13 + 0.41, sparse_thresh);
	return (r1 + r2 * 0.8) * strength * aa_fade;
}
