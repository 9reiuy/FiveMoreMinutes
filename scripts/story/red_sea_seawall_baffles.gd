extends Node3D
## Blade Runner 2049 Sepulveda-style mega-seawall upgrades & coastal tetrapod wave-breakers:
## - Calm, monumental horizontal cantilevered dark basalt-steel armor baffle plates mathematically
##   welded strictly onto rib-free `_quay_upper_bay` concrete faces (on RETAINING_WALL_LAYER so
##   their shadow/light baseline matches the seawall seamlessly, ZERO chopped rib intersections!)
## - High-parapet floodlight projector hoods anchored into real parapet crest lips casting broad
##   diagonal misty ice-blue rain curtains across the mid/far megawall
## - Backlit sea-spray / runoff vapor plumes hugging the foot of the colossal seawall
## - Interlocking wet precast concrete 4-legged Tetrapods (wave-breaker armor blocks) piled
##   organically along the exact seawall waterline toe (single MultiMeshInstance3D draw call)

const CONCRETE_COLOR := preload("res://art/story/chapter1/red_sea/sea_concrete/hacked_concrete_color.res")
const CONCRETE_NORMAL := preload("res://art/story/chapter1/red_sea/sea_concrete/hacked_concrete_normal.res")
const CONCRETE_ROUGH := preload("res://art/story/chapter1/red_sea/sea_concrete/hacked_concrete_rough.res")
const TETRAPOD_SHADER := preload("res://shaders/preview/red_sea_tetrapod.gdshader")
const SEARCHLIGHT_SCATTER_LAYER := 1 << 5
const RETAINING_WALL_LAYER := 1 << 6

# Exact `_quay_upper_bay` definitions mirrored from `red_sea_harbor_geometry.gd:659-670`:
# [a_foot, b_foot, crest_heights_vec2, rake]
const UPPER_BAYS := [
	[Vector3(-190.0, 49.0, -924.0), Vector3(-115.0, 35.0, -790.0), Vector2(111.0, 94.0),  5.0], # 0
	[Vector3(-115.0, 35.0, -792.0), Vector3(-85.0,  34.0, -690.0), Vector2(94.0,  104.0), 6.0], # 1
	[Vector3(-85.0,  34.0, -691.0), Vector3(-47.0,  34.0, -554.0), Vector2(104.0, 114.0), 8.0], # 2
	[Vector3(-46.0,  34.0, -555.0), Vector3(-35.0,  49.0, -463.0), Vector2(114.0, 101.0), 7.0], # 3
	[Vector3(-34.0,  47.0, -465.0), Vector3(-14.5,  44.0, -407.0), Vector2(98.0,  92.0),  5.0], # 4
	[Vector3(-13.0,  44.0, -409.0), Vector3(1.6,    31.0, -334.0), Vector2(108.0, 119.0), 5.6], # 5
	[Vector3(7.4,    20.0, -336.0), Vector3(29.8,   19.0, -298.0), Vector2(81.0,  111.0), 8.3], # 6
	[Vector3(28.8,   22.0, -253.0), Vector3(41.1,   17.0, -176.0), Vector2(104.0, 96.0), 22.0], # 7
	[Vector3(37.8,   14.0, -181.0), Vector3(42.8,   10.0, -104.0), Vector2(89.0,  72.0), 11.0], # 8
]

var beam_mats: Array[ShaderMaterial] = []
var vapor_mats: Array[ShaderMaterial] = []
var hazard_beacons: Array[Dictionary] = []
var tetrapod_mat: ShaderMaterial
var rain_mat: ShaderMaterial

static var _wall_beam_shader: Shader
static var _base_vapor_shader: Shader
static var _beacon_halo_shader: Shader
static var _rain_streak_shader: Shader

static func _get_wall_beam_shader() -> Shader:
	if _wall_beam_shader == null:
		_wall_beam_shader = Shader.new()
		_wall_beam_shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform vec3 beam_color : source_color = vec3(0.56, 0.84, 1.0);
uniform float beam_opacity : hint_range(0.0, 1.0) = 0.095;
uniform float beam_length = 95.0;
uniform float phase = 0.0;
uniform float clear_sky = 1.0;

varying float beam_t;

void vertex() {
	beam_t = clamp((beam_length * 0.5 - VERTEX.y) / max(beam_length, 0.001), 0.0, 1.0);
}

void fragment() {
	float fresnel = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
	float near_fade = smoothstep(0.0, 0.12, beam_t);
	float far_fade = pow(clamp(1.0 - beam_t, 0.0, 1.0), 1.80);
	float rain = 0.84 + 0.16 * sin(beam_t * 24.0 - TIME * 3.8 + phase)
		* cos(beam_t * 12.0 + TIME * 1.1 + phase * 2.1);
	ALBEDO = beam_color * mix(0.74, 1.0, clear_sky);
	ALPHA = clamp(fresnel * near_fade * far_fade * rain * beam_opacity, 0.0, 1.0);
}
"""
	return _wall_beam_shader

static func _get_base_vapor_shader() -> Shader:
	if _base_vapor_shader == null:
		_base_vapor_shader = Shader.new()
		_base_vapor_shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform vec3 mist_color : source_color = vec3(0.36, 0.56, 0.74);
uniform float opacity : hint_range(0.0, 0.5) = 0.095;
uniform float flow_time = 0.0;
uniform float seed = 1.0;
uniform float clear_sky = 1.0;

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

void fragment() {
	vec2 uv = UV;
	// QuadMesh uv.y = 0 at TOP, 1 at BOTTOM -> h = 0 at waterline, 1 at top edge!
	float h = 1.0 - uv.y;
	vec2 drift = vec2(flow_time * 0.026 * seed, -flow_time * 0.015);
	float puff = 0.56 * n2(vec2(uv.x * 3.8, h * 2.1) + drift + seed)
		+ 0.44 * n2(vec2(uv.x * 8.2, h * 4.5) - drift * 1.4 + seed * 1.9);
	float edge_x = smoothstep(0.0, 0.36, uv.x) * (1.0 - smoothstep(0.64, 1.0, uv.x));
	// Billows organically upward from the waterline/tetrapods with a soft cloud-warped upper edge
	float h_warped = clamp(h + (puff - 0.5) * 0.34, 0.0, 1.0);
	float edge_y = smoothstep(0.0, 0.22, h) * pow(1.0 - h_warped, 2.15);
	float wisp = smoothstep(0.24, 0.86, puff);
	ALBEDO = mist_color * mix(0.70, 1.0, clear_sky);
	ALPHA = clamp(edge_x * edge_y * (0.34 + 0.66 * wisp) * opacity, 0.0, 1.0);
}
"""
	return _base_vapor_shader

static func _get_beacon_halo_shader() -> Shader:
	if _beacon_halo_shader == null:
		_beacon_halo_shader = Shader.new()
		_beacon_halo_shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform vec3 halo_color : source_color = vec3(1.0, 0.26, 0.14);
uniform float intensity : hint_range(0.0, 3.0) = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0],
		INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]
	);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	if (r > 1.0) {
		discard;
	}
	float core = exp(-r * r * 14.0);
	float glow = pow(1.0 - r, 2.8) * 0.48;
	ALBEDO = halo_color * (core * 1.4 + glow) * intensity;
	ALPHA = clamp((core + glow) * intensity, 0.0, 1.0);
}
"""
	return _beacon_halo_shader

static func _get_rain_streak_shader() -> Shader:
	if _rain_streak_shader == null:
		_rain_streak_shader = Shader.new()
		_rain_streak_shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform float clear_sky : hint_range(0.0, 1.0) = 1.0;
varying vec3 world_pos;
varying float view_dist;
varying float aa_energy;

void vertex() {
	// Zero-compute pure vertex-shader falling night rain (no GPUParticles compute barrier!)
	vec3 rain_axis = normalize(vec3(0.16, -0.986, 0.04));
	float fall_h = 30.0;
	float speed = mix(19.0, 26.5, INSTANCE_CUSTOM.y);
	float cyc = fract(INSTANCE_CUSTOM.x + (TIME * speed) / fall_h);
	vec3 base_pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 center = base_pos + rain_axis * (cyc * fall_h);
	vec3 to_cam = CAMERA_POSITION_WORLD - center;
	view_dist = length(to_cam);
	vec3 right = normalize(cross(to_cam / max(view_dist, 0.001), rain_axis));
	// Distance-compensated minimum pixel width eliminates sub-pixel dashed stippling!
	float width_scale = max(1.0, view_dist * 0.055);
	aa_energy = 1.0 / pow(width_scale, 0.85);
	vec3 pos = center + right * (VERTEX.x * width_scale) + rain_axis * VERTEX.y;
	world_pos = pos;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(pos, 1.0);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = sin(UV.y * 3.14159265);
	float streak = smoothstep(0.0, 0.92, across) * pow(max(along, 0.0), 1.45);
	// Fade out streaks right in front of the camera lens and beyond mid-distance
	float dist_mask = smoothstep(10.0, 20.0, view_dist) * (1.0 - smoothstep(58.0, 96.0, view_dist));
	// Catch warm sodium glow around the OHI outfall & cool ice glow near the near searchlight
	float ohi_dist = length(world_pos - vec3(28.0, 6.2, -80.0));
	float ohi_warm = exp(-ohi_dist * ohi_dist / 260.0);
	float flood_dist = length(world_pos - vec3(21.5, 14.5, -56.0));
	float flood_cool = exp(-flood_dist * flood_dist / 360.0);
	vec3 col = mix(vec3(0.46, 0.62, 0.78), vec3(1.0, 0.74, 0.44), ohi_warm * 0.85);
	col = mix(col, vec3(0.72, 0.88, 1.0), flood_cool * 0.65);
	float energy = (0.092 + 0.16 * ohi_warm + 0.12 * flood_cool) * aa_energy * mix(0.75, 1.0, clear_sky);
	ALBEDO = col;
	ALPHA = clamp(streak * dist_mask * energy, 0.0, 0.30);
}
"""
	return _rain_streak_shader

static func _bay_frame(bay_idx: int) -> Dictionary:
	var bay: Array = UPPER_BAYS[bay_idx]
	var a: Vector3 = bay[0]
	var b: Vector3 = bay[1]
	var crest: Vector2 = bay[2]
	var rake: float = float(bay[3])
	var shore_axis := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
	var inland := Vector3.UP.cross(shore_axis).normalized()
	return {"a": a, "b": b, "crest": crest, "rake": rake, "along": shore_axis, "inland": inland, "sea": -inland}

static func _wall_pt(bf: Dictionary, u: float, f: float) -> Vector3:
	var a: Vector3 = bf["a"]
	var b: Vector3 = bf["b"]
	var crest: Vector2 = bf["crest"]
	var rake: float = float(bf["rake"])
	var inland: Vector3 = bf["inland"]
	var foot := a.lerp(b, u)
	var top := lerpf(crest.x, crest.y, u)
	var h := top - foot.y
	return foot + Vector3.UP * (h * f) + inland * (rake * (f / 0.74) * 0.70)

static func _crest_lip(bf: Dictionary, u: float) -> Vector3:
	var a: Vector3 = bf["a"]
	var b: Vector3 = bf["b"]
	var crest: Vector2 = bf["crest"]
	var rake: float = float(bf["rake"])
	var inland: Vector3 = bf["inland"]
	var foot := a.lerp(b, u)
	var top := lerpf(crest.x, crest.y, u)
	var h := top - foot.y
	return foot + Vector3.UP * h + inland * (rake - 0.38)

func build() -> void:
	name = "SeawallBaffles"
	beam_mats.clear()
	vapor_mats.clear()

	# Smooth rain-drenched dark obsidian-slate armor plate finish matching the wet concrete megawall
	var armor_mat := StandardMaterial3D.new()
	armor_mat.albedo_color = Color(0.11, 0.145, 0.19)
	armor_mat.albedo_texture = CONCRETE_COLOR
	armor_mat.normal_enabled = true
	armor_mat.normal_texture = CONCRETE_NORMAL
	armor_mat.normal_scale = 0.40
	armor_mat.roughness_texture = CONCRETE_ROUGH
	armor_mat.roughness = 0.56
	armor_mat.metallic = 0.20
	armor_mat.metallic_specular = 0.38
	armor_mat.uv1_triplanar = true
	armor_mat.uv1_scale = Vector3.ONE * 0.065
	armor_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC

	var normals := preload("res://scripts/dream/surface_normals.gd")
	var dark_iron := StandardMaterial3D.new()
	dark_iron.albedo_color = Color(0.055, 0.075, 0.10)
	dark_iron.metallic = 0.72
	dark_iron.metallic_specular = 0.54
	dark_iron.roughness = 0.42
	normals.apply_plain(dark_iron, normals.BRUSHED_STEEL, 0.54, true)

	# Subtle razor-thin metallic bevel catch-light along the underside of cantilevered armor slabs
	var soffit_rim := StandardMaterial3D.new()
	soffit_rim.albedo_color = Color(0.24, 0.34, 0.46)
	soffit_rim.emission_enabled = true
	soffit_rim.emission = Color(0.38, 0.56, 0.74)
	soffit_rim.emission_energy_multiplier = 0.18
	soffit_rim.metallic = 0.68
	soffit_rim.metallic_specular = 0.58
	soffit_rim.roughness = 0.36
	normals.apply_plain(soffit_rim, normals.BRUSHED_STEEL, 0.46, true)

	var armor_st := SurfaceTool.new()
	armor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var iron_st := SurfaceTool.new()
	iron_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var soffit_st := SurfaceTool.new()
	soffit_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Clean, calm, monumental horizontal cantilevered armor shield plates placed STRICTLY on
	#    rib-free bay spans so ZERO ribs slice through plates (uncluttered BR2049 architectural clarity!):
	#    Format: [bay_idx, u0, u1, f0, f1, seaward_proj, bottom_overhang]
	var shield_specs := [
		# Near hero bay (Bay 8 above OHI): ONE unbroken sweeping horizontal slab below the ribs/gallery (f <= 0.39)
		[8, 0.06, 0.88, 0.16, 0.39, 1.9, 0.42],
		# Center hero bay (Bay 7): ONE clean sweeping plate strictly north of rib 0.51 (u <= 0.41)
		[7, 0.04, 0.41, 0.34, 0.64, 2.2, 0.48],
		# Mid bay (Bay 5): two calm plates cleanly tucked between/outside ribs 0.39 & 0.79
		[5, 0.04, 0.30, 0.36, 0.65, 2.3, 0.50],
		[5, 0.47, 0.71, 0.36, 0.65, 2.3, 0.50],
		# Mid-far bay (Bay 3): broad calm armor plate strictly north of rib 0.50
		[3, 0.04, 0.41, 0.34, 0.63, 2.4, 0.52],
		# Far monumental bay (Bay 2): sweeping armor tier cleanly between ribs 0.22 & 0.77
		[2, 0.30, 0.69, 0.38, 0.66, 2.5, 0.56],
	]
	for spec: Array in shield_specs:
		var bf := _bay_frame(int(spec[0]))
		_add_flush_armor_plate(
			armor_st, iron_st, soffit_st, bf,
			float(spec[1]), float(spec[2]), float(spec[3]), float(spec[4]),
			float(spec[5]), float(spec[6])
		)

	# 2. 3 clean high-parapet floodlight projector hoods anchored directly into the real parapet
	#    crests of Bay 7, Bay 5 & Bay 3 (kept clear of the busy zone right above OHI where NearFlood sits!)
	#    Format: [bay_idx, u, beam_len, r_top, r_bot, opacity, phase]
	var hood_specs := [
		[7, 0.22, 108.0, 2.0, 17.5, 0.090, 1.4],
		[5, 0.38, 116.0, 2.1, 18.5, 0.095, 3.2],
		[3, 0.28, 114.0, 2.2, 19.5, 0.086, 5.0],
	]
	for idx in hood_specs.size():
		var hs: Array = hood_specs[idx]
		var bf := _bay_frame(int(hs[0]))
		var u: float = float(hs[1])
		var blen: float = float(hs[2])
		var r_top: float = float(hs[3])
		var r_bot: float = float(hs[4])
		var op: float = float(hs[5])
		var ph: float = float(hs[6])

		var lip := _crest_lip(bf, u)
		var sea: Vector3 = bf["sea"]
		var inland: Vector3 = bf["inland"]
		var along: Vector3 = bf["along"]
		var mount := lip + sea * 2.2 + Vector3.DOWN * 0.6
		var bdir := (sea * 0.42 + Vector3.DOWN * 0.89 + along * 0.17).normalized()

		var arm_basis := Basis(inland, Vector3.UP, along)
		_add_box(iron_st, lip + inland * 3.2 + Vector3.UP * 0.35, Vector3(11.0, 1.9, 2.8), arm_basis)
		var hbasis := Basis.looking_at(bdir, Vector3.UP)
		_add_box(iron_st, mount - bdir * 1.1, Vector3(3.4, 2.0, 3.4), hbasis)
		_add_box(soffit_st, mount + bdir * 0.15, Vector3(2.0, 0.85, 0.26), hbasis)

		var cyl := CylinderMesh.new()
		cyl.top_radius = r_top
		cyl.bottom_radius = r_bot
		cyl.height = blen
		cyl.radial_segments = 20
		cyl.rings = 6
		cyl.cap_top = false
		cyl.cap_bottom = false

		var bmat := ShaderMaterial.new()
		bmat.shader = _get_wall_beam_shader()
		bmat.set_shader_parameter(&"beam_color", Color(0.58, 0.84, 1.0))
		bmat.set_shader_parameter(&"beam_opacity", op)
		bmat.set_shader_parameter(&"beam_length", blen)
		bmat.set_shader_parameter(&"phase", ph)
		beam_mats.append(bmat)

		var pivot := Node3D.new()
		pivot.name = "ParapetFloodBeam%d" % idx
		pivot.position = mount
		var up_axis := -bdir
		var right_axis := Vector3.UP.cross(up_axis)
		if right_axis.length_squared() < 0.001:
			right_axis = Vector3.RIGHT
		right_axis = right_axis.normalized()
		var fwd_axis := right_axis.cross(up_axis).normalized()
		pivot.basis = Basis(right_axis, up_axis, fwd_axis)

		var cone := MeshInstance3D.new()
		cone.mesh = cyl
		cone.material_override = bmat
		cone.position = Vector3(0.0, -blen * 0.5, 0.0)
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(cone)
		add_child(pivot)

	# Place armor plates & trim on RETAINING_WALL_LAYER so they share the exact shadow/lighting
	# baseline of `QuayUpperConcrete` (avoiding mismatched Cloudlight brightening!)
	var armor_mi := MeshInstance3D.new()
	armor_mi.name = "SeawallArmorBaffles"
	armor_mi.layers = RETAINING_WALL_LAYER
	armor_mi.mesh = armor_st.commit()
	armor_mi.material_override = armor_mat
	armor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(armor_mi)

	var iron_mi := MeshInstance3D.new()
	iron_mi.name = "SeawallArmorTrim"
	iron_mi.layers = RETAINING_WALL_LAYER
	iron_mi.mesh = iron_st.commit()
	iron_mi.material_override = dark_iron
	iron_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(iron_mi)

	var soffit_mi := MeshInstance3D.new()
	soffit_mi.name = "SeawallSoffitLips"
	soffit_mi.layers = RETAINING_WALL_LAYER
	soffit_mi.mesh = soffit_st.commit()
	soffit_mi.material_override = soffit_rim
	soffit_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(soffit_mi)

	# 3. Backlit ground-hugging sea-spray vapor plumes billowing softly up from the waterline/tetrapods
	#    (tucked strictly inside the seawall footprint so zero flat mid-air mist ribbon sticks out left!)
	var vapor_specs := [
		[Vector3(14.0,   4.8, -146.0), Vector2(56.0,  15.0), -18.0, 0.072,  1.2],
		[Vector3(-6.0,   6.0, -238.0), Vector2(84.0,  19.0), -20.0, 0.082, -1.6],
		[Vector3(-32.0,  7.2, -356.0), Vector2(106.0, 24.0), -22.0, 0.086,  2.1],
		[Vector3(-56.0,  8.0, -478.0), Vector2(104.0, 26.0), -24.0, 0.074, -2.5],
	]
	for idx in vapor_specs.size():
		var v: Array = vapor_specs[idx]
		var qm := QuadMesh.new()
		qm.size = v[1]
		var vmat := ShaderMaterial.new()
		vmat.shader = _get_base_vapor_shader()
		vmat.set_shader_parameter(&"mist_color", Color(0.40, 0.60, 0.78))
		vmat.set_shader_parameter(&"opacity", float(v[3]))
		vmat.set_shader_parameter(&"seed", float(v[4]))
		vapor_mats.append(vmat)

		var vmi := MeshInstance3D.new()
		vmi.name = "SeawallBaseVapor%d" % idx
		vmi.mesh = qm
		vmi.material_override = vmat
		vmi.position = v[0]
		vmi.rotation.y = deg_to_rad(float(v[2]))
		vmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(vmi)

	# 4. Precast wet concrete 4-legged Tetrapod wave-breaker armor blocks piled organically
	#    along the exact seawall waterline toe (single MultiMeshInstance3D draw call!)
	_build_tetrapods()

	# 5. Subtle left-side coastal narrative anchors on the sunken pump-station wreck & offshore pile
	_build_left_coastal_anchors()

	# 6. Subtle slanted coastal night rain streaks catching OHI warm light & maritime searchlights
	_build_night_rain()

func _build_tetrapods() -> void:
	tetrapod_mat = ShaderMaterial.new()
	tetrapod_mat.shader = TETRAPOD_SHADER
	tetrapod_mat.set_shader_parameter(&"concrete_albedo", CONCRETE_COLOR)
	tetrapod_mat.set_shader_parameter(&"concrete_normal", CONCRETE_NORMAL)
	tetrapod_mat.set_shader_parameter(&"concrete_roughness", CONCRETE_ROUGH)
	tetrapod_mat.set_shader_parameter(&"clear_sky", 1.0)

	var proto := _create_tetrapod_mesh()
	var transforms: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 20490418

	# Exact waterline toe segments computed from `_build_retaining_wall()` (`toe = Vector3(toe_x, 0, z + reach)`):
	# [p_start, p_end, rows, count_per_row, min_scale, max_scale, min_sea_off, max_sea_off, y_back, y_front]
	var toe_runs := [
		# Near coastal seawall elbow just seaward of OHI (tapered gently down toward shoreline!)
		[Vector3(23.0, 0.0, -98.0),  Vector3(19.2, 0.0, -126.0), 2,  9, 1.35, 2.05, 1.5,  5.0, 0.55, -0.35],
		# Hero central sloped pier toe (organic clustered breakwater mound in the crimson surf!)
		[Vector3(20.6, 0.0, -128.0), Vector3(-6.2, 0.0, -174.0), 3, 16, 1.85, 3.05, 1.5, 10.2, 1.25, -0.45],
		# Outer nose mound wrapping the central pier corner into the bay
		[Vector3(-6.2, 0.0, -174.0), Vector3(1.5,  0.0, -218.0), 2,  9, 2.15, 3.35, 2.0,  8.0, 1.15, -0.40],
		# Recessed southern shoulder approaching the far hero pier
		[Vector3(-12.5, 0.0, -248.0), Vector3(-22.2, 0.0, -266.0), 2, 7, 2.35, 3.55, 1.8, 7.6, 1.20, -0.40],
		# Hero far sloped pier toe (sweeping organically down the misty mid-left seawall foot!)
		[Vector3(-22.2, 0.0, -266.0), Vector3(-76.5, 0.0, -410.0), 3, 20, 2.55, 4.15, 2.0, 12.6, 1.70, -0.50],
		# Far breakwater headland toe anchoring the left flank into the Red Sea
		[Vector3(-76.5, 0.0, -410.0), Vector3(-78.0, 0.0, -560.0), 2, 15, 3.10, 4.85, 2.6, 14.0, 2.05, -0.55],
	]

	for run_idx in toe_runs.size():
		var run: Array = toe_runs[run_idx]
		var p0: Vector3 = run[0]
		var p1: Vector3 = run[1]
		var rows: int = int(run[2])
		var n_row: int = int(run[3])
		var s_min: float = float(run[4])
		var s_max: float = float(run[5])
		var off_min: float = float(run[6])
		var off_max: float = float(run[7])
		var y_back: float = float(run[8])
		var y_front: float = float(run[9])

		var along := (p1 - p0).normalized()
		var sea := along.cross(Vector3.UP).normalized()
		if sea.x > 0.0:
			sea = -sea

		for r in rows:
			var row_t := float(r) / maxf(float(rows - 1), 1.0)
			var row_count := n_row if r < rows - 1 else int(round(float(n_row) * 0.68))
			for i in row_count:
				var u := clampf((float(i) + rng.randf_range(0.10, 0.90)) / float(row_count), 0.02, 0.98)
				# Organic wave-scoured gaps & headland mound undulation (avoids uniform flat picket-fence top!)
				var mound := 0.5 + 0.5 * sin(u * PI * 3.0 + float(run_idx) * 1.7)
				if r == rows - 1 and rng.randf() < (0.36 - 0.18 * mound):
					continue
				if r == 0 and run_idx == 0 and u < 0.22 and rng.randf() < 0.45:
					continue
				var base_p := p0.lerp(p1, u)
				var off := lerpf(off_min, off_max, row_t) + rng.randf_range(-1.1, 1.65)
				var sc := rng.randf_range(s_min, s_max) * lerpf(1.08, 0.85, row_t) * lerpf(0.86, 1.12, mound)
				# Gently taper height near the OHI beach end (run_idx == 0, low u)
				var shore_taper := smoothstep(0.0, 0.45, u) if run_idx == 0 else 1.0
				var py := lerpf(y_back, y_front, row_t) * lerpf(0.55, 1.15, mound) * shore_taper + rng.randf_range(-0.45, 0.55)
				if r == 0 and mound > 0.68 and rng.randf() < 0.42:
					py += sc * 0.34
				var pos := base_p + sea * off + Vector3.UP * py
				var rot := Basis.from_euler(Vector3(
					rng.randf_range(-0.78, 0.78),
					rng.randf_range(0.0, TAU),
					rng.randf_range(-0.78, 0.78)
				))
				transforms.append(Transform3D(rot.scaled(Vector3.ONE * sc), pos))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = proto
	mm.instance_count = transforms.size()
	for idx in transforms.size():
		mm.set_instance_transform(idx, transforms[idx])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "SeawallTetrapods"
	mmi.multimesh = mm
	mmi.material_override = tetrapod_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mmi)

static func _create_tetrapod_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 4 exact regular tetrahedral leg axes (109.47 deg separation: 1 vertical crown + 3 tripod legs)
	var leg_dirs := [
		Vector3(0.0, 1.0, 0.0),
		Vector3(0.942809, -0.333333, 0.0).normalized(),
		Vector3(-0.471405, -0.333333, 0.816497).normalized(),
		Vector3(-0.471405, -0.333333, -0.816497).normalized(),
	]
	const SIDES := 8
	const T_ROOT := 0.10
	const T_SHAFT := 0.92
	const T_TIP := 1.00
	const R_ROOT := 0.44
	const R_SHAFT := 0.255
	const R_TIP := 0.195

	for dir: Vector3 in leg_dirs:
		var ref := Vector3.RIGHT if absf(dir.x) < 0.85 else Vector3.BACK
		var tx := dir.cross(ref).normalized()
		var ty := dir.cross(tx).normalized()

		var r0 := PackedVector3Array()
		var r1 := PackedVector3Array()
		var r2 := PackedVector3Array()
		for i in SIDES:
			var ang := TAU * float(i) / float(SIDES)
			var rad := tx * cos(ang) + ty * sin(ang)
			r0.append(dir * T_ROOT + rad * R_ROOT)
			r1.append(dir * T_SHAFT + rad * R_SHAFT)
			r2.append(dir * T_TIP + rad * R_TIP)

		var tip_center := dir * T_TIP
		for i in SIDES:
			var k := (i + 1) % SIDES
			var ang_mid := TAU * (float(i) + 0.5) / float(SIDES)
			var out_rad := (tx * cos(ang_mid) + ty * sin(ang_mid)).normalized()
			# Main tapered concrete leg barrel
			_add_quad(st, r0[i], r0[k], r1[k], r1[i], out_rad)
			# Crisp chamfered mold bevel near foot end
			_add_quad(st, r1[i], r1[k], r2[k], r2[i], (out_rad + dir * 0.65).normalized())
			# Flat precast end face
			_add_tri(st, tip_center, r2[i], r2[k], dir)

	# Solid central concrete hub octahedron closing the 4-leg junction seamlessly
	var hub_r := 0.44
	var vx := [
		Vector3(hub_r, 0, 0), Vector3(-hub_r, 0, 0),
		Vector3(0, hub_r, 0), Vector3(0, -hub_r, 0),
		Vector3(0, 0, hub_r), Vector3(0, 0, -hub_r),
	]
	var oct_faces := [
		[2, 0, 4], [2, 4, 1], [2, 1, 5], [2, 5, 0],
		[3, 4, 0], [3, 1, 4], [3, 5, 1], [3, 0, 5],
	]
	for f: Array in oct_faces:
		var a: Vector3 = vx[int(f[0])]
		var b: Vector3 = vx[int(f[1])]
		var c: Vector3 = vx[int(f[2])]
		_add_tri(st, a, b, c, (a + b + c).normalized())

	st.index()
	return st.commit()

func _build_left_coastal_anchors() -> void:
	hazard_beacons.clear()
	# Exact transforms mirrored from `red_sea_harbor_foreshore.gd:18,66,140,153,161`
	var wreck_xf := Transform3D(
		Basis(Vector3.UP, 0.30) * Basis(Vector3.FORWARD, 0.086) * Basis(Vector3.RIGHT, -0.063),
		Vector3(-59.3, -0.82, -86.0)
	)
	var pile_xf := Transform3D(Basis(Vector3.UP, -0.34), Vector3(-106.3, -0.23, -211.0))

	# 1) Lonely slow-blinking warm-red marine obstruction lamp on top of the sunken wreck mast
	var mast_tip := wreck_xf * Vector3(-3.37, 12.50, -0.90)
	_add_maritime_beacon("WreckMastBeacon", mast_tip, Color(1.0, 0.24, 0.13), 1.45, 0.16, 0.0, 0.34)

	# 2) Subtle dying amber waterproof emergency glow inside 2 broken cabin windows of the sunken wreck
	var cabin_mat := StandardMaterial3D.new()
	cabin_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cabin_mat.albedo_color = Color(0.95, 0.48, 0.18) * 0.72
	var pane_mesh := BoxMesh.new()
	pane_mesh.size = Vector3(0.68, 0.48, 0.08)
	for idx_win: int in [1, 2]:
		var wmi := MeshInstance3D.new()
		wmi.name = "WreckCabinGlow%d" % idx_win
		wmi.mesh = pane_mesh
		wmi.material_override = cabin_mat
		wmi.transform = Transform3D(wreck_xf.basis, wreck_xf * Vector3(-3.9 + float(idx_win) * 1.02, 2.45, 1.67))
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wmi)

	# Whisper-soft cool lunar/overcast rim grazing the wet listing hull & crane silhouette (zero fog froxel cost)
	var wreck_rim := OmniLight3D.new()
	wreck_rim.name = "WreckLunarRim"
	wreck_rim.position = wreck_xf * Vector3(2.8, 7.6, 5.2)
	wreck_rim.light_color = Color(0.46, 0.66, 0.86)
	wreck_rim.light_energy = 1.15
	wreck_rim.light_specular = 0.45
	wreck_rim.light_volumetric_fog_energy = 0.0
	wreck_rim.omni_range = 18.0
	wreck_rim.omni_attenuation = 1.15
	wreck_rim.shadow_enabled = false
	add_child(wreck_rim)

	# 3) Distant dim channel-marker red beacon on the listing offshore concrete monolith + subtle cool edge rim
	var pile_top := pile_xf * Vector3(3.0, 14.84, 0.54)
	_add_maritime_beacon("OffshorePileBeacon", pile_top, Color(1.0, 0.22, 0.14), 2.35, 0.26, 2.4, 0.27)
	var pile_rim := OmniLight3D.new()
	pile_rim.name = "OffshorePileLunarRim"
	pile_rim.position = pile_xf * Vector3(8.5, 12.0, 9.0)
	pile_rim.light_color = Color(0.44, 0.64, 0.84)
	pile_rim.light_energy = 1.85
	pile_rim.light_specular = 0.40
	pile_rim.light_volumetric_fog_energy = 0.0
	pile_rim.omni_range = 26.0
	pile_rim.omni_attenuation = 1.1
	pile_rim.shadow_enabled = false
	add_child(pile_rim)

func _add_maritime_beacon(
	node_name: String, pos: Vector3, col: Color, halo_size: float, bulb_r: float,
	phase: float, speed_hz: float
) -> void:
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bulb_mat.disable_fog = true
	bulb_mat.albedo_color = col * 1.45

	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = bulb_r
	bulb_mesh.height = bulb_r * 2.0
	bulb_mesh.radial_segments = 10
	bulb_mesh.rings = 4
	var bulb := MeshInstance3D.new()
	bulb.name = node_name
	bulb.mesh = bulb_mesh
	bulb.material_override = bulb_mat
	bulb.position = pos
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bulb)

	var halo_mat := ShaderMaterial.new()
	halo_mat.shader = _get_beacon_halo_shader()
	halo_mat.set_shader_parameter(&"halo_color", col)
	halo_mat.set_shader_parameter(&"intensity", 0.85)
	var halo_mesh := QuadMesh.new()
	halo_mesh.size = Vector2(halo_size, halo_size)
	var halo := MeshInstance3D.new()
	halo.name = node_name + "Halo"
	halo.mesh = halo_mesh
	halo.material_override = halo_mat
	halo.position = pos
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)

	hazard_beacons.append({
		"bulb_mat": bulb_mat,
		"halo_mat": halo_mat,
		"base_color": col,
		"phase": phase,
		"speed": speed_hz,
	})

func _build_night_rain() -> void:
	# Pure vertex-shader MultiMeshInstance3D slanted night rain on SEARCHLIGHT_SCATTER_LAYER:
	# ZERO compute dispatch, ZERO planar reflection cost, silky continuous anti-aliased rain streaks!
	rain_mat = ShaderMaterial.new()
	rain_mat.shader = _get_rain_streak_shader()
	rain_mat.set_shader_parameter(&"clear_sky", 1.0)

	var streak_mesh := QuadMesh.new()
	streak_mesh.size = Vector2(0.032, 0.92)

	const COUNT := 320
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = streak_mesh
	mm.instance_count = COUNT

	var rng := RandomNumberGenerator.new()
	rng.seed = 20490913
	for i in COUNT:
		var start_p := Vector3(
			rng.randf_range(-16.0, 42.0),
			rng.randf_range(24.0, 31.0),
			rng.randf_range(-100.0, -12.0)
		)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, start_p))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0.0, 1.0))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "CoastalNightRain"
	mmi.layers = SEARCHLIGHT_SCATTER_LAYER
	mmi.multimesh = mm
	mmi.material_override = rain_mat
	mmi.custom_aabb = AABB(Vector3(-30.0, -6.0, -110.0), Vector3(88.0, 44.0, 108.0))
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func update_atmosphere(seconds: float, clear_sky: float) -> void:
	for bmat in beam_mats:
		bmat.set_shader_parameter(&"clear_sky", clear_sky)
	for vmat in vapor_mats:
		vmat.set_shader_parameter(&"flow_time", seconds)
		vmat.set_shader_parameter(&"clear_sky", clear_sky)
	if is_instance_valid(tetrapod_mat):
		tetrapod_mat.set_shader_parameter(&"clear_sky", clear_sky)
	if is_instance_valid(rain_mat):
		rain_mat.set_shader_parameter(&"clear_sky", clear_sky)
	for entry: Dictionary in hazard_beacons:
		# Authentic maritime warning blinker: gentle pulsing dark trough -> warm ruby peak
		var cyc := 0.5 + 0.5 * sin(seconds * TAU * float(entry.speed) + float(entry.phase))
		var pulse := 0.24 + 0.76 * pow(cyc, 2.2)
		var col: Color = entry.base_color
		(entry.bulb_mat as StandardMaterial3D).albedo_color = col * (0.45 + 1.15 * pulse)
		(entry.halo_mat as ShaderMaterial).set_shader_parameter(&"intensity", 0.30 + 0.85 * pulse)

static func _add_flush_armor_plate(
	armor_st: SurfaceTool, iron_st: SurfaceTool, soffit_st: SurfaceTool,
	bf: Dictionary, u0: float, u1: float, f0: float, f1: float,
	proj: float, overhang: float
) -> void:
	var sea: Vector3 = bf["sea"]
	var inland: Vector3 = bf["inland"]
	var along: Vector3 = bf["along"]
	var embed := 3.6

	var w00 := _wall_pt(bf, u0, f0)
	var w10 := _wall_pt(bf, u1, f0)
	var w11 := _wall_pt(bf, u1, f1)
	var w01 := _wall_pt(bf, u0, f1)

	var b00 := w00 + inland * embed
	var b10 := w10 + inland * embed
	var b11 := w11 + inland * embed
	var b01 := w01 + inland * embed

	var s00 := w00 + sea * (proj + overhang)
	var s10 := w10 + sea * (proj + overhang)
	var s11 := w11 + sea * proj
	var s01 := w01 + sea * proj

	_add_quad(armor_st, s00, s10, s11, s01, sea)
	_add_quad(armor_st, b00, b10, b11, b01, inland)
	_add_quad(armor_st, s01, s11, b11, b01, Vector3.UP)
	_add_quad(armor_st, b00, b10, s10, s00, Vector3.DOWN)
	_add_quad(armor_st, b00, s00, s01, b01, -along)
	_add_quad(armor_st, s10, b10, b11, s11, along)

	var cap_h := Vector3.UP * 0.50
	var c01 := s01 + sea * 0.12
	var c11 := s11 + sea * 0.12
	_add_quad(iron_st, c01, c11, c11 + cap_h, c01 + cap_h, sea)
	_add_quad(iron_st, c01 + cap_h, c11 + cap_h, b11 + cap_h, b01 + cap_h, Vector3.UP)
	_add_quad(iron_st, b01, c01, c01 + cap_h, b01 + cap_h, -along)
	_add_quad(iron_st, c11, b11, b11 + cap_h, c11 + cap_h, along)

	var lip_h := Vector3.UP * 0.18
	var l00 := s00 + Vector3.DOWN * 0.03 + sea * 0.02
	var l10 := s10 + Vector3.DOWN * 0.03 + sea * 0.02
	var l00_in := l00 + inland * 0.36
	var l10_in := l10 + inland * 0.36
	_add_quad(soffit_st, l00, l10, l10 + lip_h, l00 + lip_h, sea)
	_add_quad(soffit_st, l00_in, l10_in, l10, l00, Vector3.DOWN)

static func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out_hint: Vector3) -> void:
	var n := (c - a).cross(b - a)
	var flip := n.dot(out_hint) < 0.0
	n = (-n if flip else n).normalized()
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(c if flip else b)
	st.set_normal(n)
	st.add_vertex(b if flip else c)

static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out_hint: Vector3) -> void:
	_add_tri(st, a, b, c, out_hint)
	_add_tri(st, a, c, d, out_hint)

static func _add_box(st: SurfaceTool, center: Vector3, size: Vector3, b: Basis) -> void:
	var hx := b.x * (size.x * 0.5)
	var hy := b.y * (size.y * 0.5)
	var hz := b.z * (size.z * 0.5)
	_add_quad(st, center - hx - hy - hz, center + hx - hy - hz, center + hx + hy - hz, center - hx + hy - hz, -b.z)
	_add_quad(st, center - hx - hy + hz, center + hx - hy + hz, center + hx + hy + hz, center - hx + hy + hz, b.z)
	_add_quad(st, center - hx - hy - hz, center - hx - hy + hz, center - hx + hy + hz, center - hx + hy - hz, -b.x)
	_add_quad(st, center + hx - hy - hz, center + hx - hy + hz, center + hx + hy + hz, center + hx + hy - hz, b.x)
	_add_quad(st, center - hx + hy - hz, center + hx + hy - hz, center + hx + hy + hz, center - hx + hy + hz, b.y)
	_add_quad(st, center - hx - hy - hz, center + hx - hy - hz, center + hx - hy + hz, center - hx - hy + hz, -b.y)
