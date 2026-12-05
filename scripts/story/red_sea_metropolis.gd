extends Node3D
## Towering cyberpunk coastal megalopolis skyline & bustling urban light pollution
## rising directly behind the brutalist seawall (physically positioned via the harbor
## survey camera so real seawall occlusion and crimson Red Sea planar reflections match).

const TOWER_SHADER := preload("res://shaders/preview/red_sea_metropolis_tower.gdshader")
const EYE := Vector3(0.0, 3.0, 0.0)
const FOCAL := 730.0

var tower_materials: Array[ShaderMaterial] = []
var accent_materials: Array[StandardMaterial3D] = []
var sky_beams: Array[Dictionary] = []
var mist_mats: Array[ShaderMaterial] = []

static var _beam_shader: Shader
static var _mist_ribbon_shader: Shader

static func _get_beam_shader() -> Shader:
	if _beam_shader == null:
		_beam_shader = Shader.new()
		_beam_shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform vec3 beam_color : source_color = vec3(0.56, 0.78, 0.94);
uniform float beam_opacity : hint_range(0.0, 1.0) = 0.095;
uniform float beam_length = 680.0;
uniform float phase = 0.0;
uniform float clear_sky = 1.0;

varying float beam_t;

void vertex() {
	beam_t = clamp((VERTEX.y + beam_length * 0.5) / max(beam_length, 0.001), 0.0, 1.0);
}

void fragment() {
	float fresnel = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.8);
	float near_fade = smoothstep(0.0, 0.14, beam_t);
	float far_fade = pow(1.0 - beam_t, 1.75);
	float mist = 0.85 + 0.15 * sin(beam_t * 9.0 - TIME * 0.45 + phase);
	ALBEDO = beam_color * mix(0.75, 1.0, clear_sky);
	ALPHA = clamp(fresnel * near_fade * far_fade * mist * beam_opacity, 0.0, 1.0);
}
"""
	return _beam_shader

static func _get_mist_ribbon_shader() -> Shader:
	if _mist_ribbon_shader == null:
		_mist_ribbon_shader = Shader.new()
		_mist_ribbon_shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform vec3 color_left : source_color = vec3(0.24, 0.44, 0.62);
uniform vec3 color_right : source_color = vec3(0.76, 0.46, 0.24);
uniform float opacity : hint_range(0.0, 0.5) = 0.09;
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
	float edge_x = smoothstep(0.0, 0.26, uv.x) * (1.0 - smoothstep(0.76, 1.0, uv.x));
	// Concentrate luminous urban light pollution near the lower canyon behind the wall crest, feathering upward
	float edge_y = smoothstep(0.0, 0.20, uv.y) * pow(1.0 - uv.y, 1.45);
	vec2 drift = vec2(flow_time * 0.008 * seed, -flow_time * 0.002);
	float cloud = 0.55 * n2(uv * vec2(4.2, 2.6) + drift + seed)
		+ 0.30 * n2(uv * vec2(8.8, 5.1) - drift * 1.4 + seed * 2.1)
		+ 0.15 * n2(uv * vec2(16.0, 9.0) + drift * 0.6);
	float billow = smoothstep(0.24, 0.84, cloud);
	vec3 tint = mix(color_left, color_right, smoothstep(0.18, 0.82, uv.x) * (1.0 - uv.y * 0.55));
	ALBEDO = tint * mix(0.74, 1.0, clear_sky);
	ALPHA = clamp(edge_x * edge_y * (0.42 + 0.58 * billow) * opacity, 0.0, 1.0);
}
"""
	return _mist_ribbon_shader

static func _survey_point(pixel: Vector2, depth: float) -> Vector3:
	var tilt := Basis(Vector3.RIGHT, atan(87.0 / FOCAL))
	return EYE + tilt * Vector3((pixel.x - 600.0) / FOCAL, (205.0 - pixel.y) / FOCAL, -1.0) * depth

func build() -> void:
	name = "InlandMetropolis"
	tower_materials.clear()
	accent_materials.clear()
	sky_beams.clear()
	mist_mats.clear()

	# 3 aerial-perspective tier materials so receding skyscraper ranks layer naturally into city smog
	var tier_specs := [
		[0.28, 1.15, Color(0.064, 0.106, 0.156), Color(0.205, 0.126, 0.070)], # Tier 0: Near corporate belt behind wall
		[0.52, 0.88, Color(0.072, 0.116, 0.168), Color(0.185, 0.118, 0.072)], # Tier 1: Mid soaring megalopolis core
		[0.74, 0.60, Color(0.064, 0.104, 0.152), Color(0.140, 0.092, 0.062)], # Tier 2: Far mist-veiled ghost megatowers
	]
	var tier_tools: Array[SurfaceTool] = []
	for spec: Array in tier_specs:
		var mat := ShaderMaterial.new()
		mat.shader = TOWER_SHADER
		mat.set_shader_parameter(&"tier_haze", float(spec[0]))
		mat.set_shader_parameter(&"window_brightness", float(spec[1]))
		mat.set_shader_parameter(&"haze_cool", spec[2])
		mat.set_shader_parameter(&"haze_warm", spec[3])
		tower_materials.append(mat)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tier_tools.append(st)

	var steel_mat := StandardMaterial3D.new()
	steel_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steel_mat.disable_fog = true
	steel_mat.albedo_color = Color(0.024, 0.036, 0.052)
	var steel_tool := SurfaceTool.new()
	steel_tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Restrained 65/25/10 neon architectural crown accents (reserved only for ~30% hero landmarks) + pinpoint beacons
	var cyan_trim := _make_accent_mat(Color(0.56, 0.86, 0.96) * 1.12)
	var amber_trim := _make_accent_mat(Color(1.00, 0.72, 0.40) * 1.12)
	var rose_trim := _make_accent_mat(Color(0.92, 0.44, 0.62) * 1.08)
	var aviation_red := _make_accent_mat(Color(1.00, 0.24, 0.16) * 1.55)
	accent_materials = [cyan_trim, amber_trim, rose_trim, aviation_red]
	var accent_tools: Array[SurfaceTool] = []
	for _i in 4:
		var at := SurfaceTool.new()
		at.begin(Mesh.PRIMITIVE_TRIANGLES)
		accent_tools.append(at)

	# Goldilocks true-scale coastal metropolis skyline tucked strictly inside/right of the main
	# tall seawall shoulder (x_px >= 542 — far-left breakwater headland stays 100% empty & moody,
	# while lush fine-windowed high-rises & urban light pollution rise unmistakably behind the
	# central/right seawall battlements without overshooting the dike!).
	# Format: [pixel_x, crown_pixel_y, depth_m, width_px, tier_idx, style_id, accent_idx]
	var towers := [
		# --- TIER 0: Near-Mid Corporate Belt tucked strictly behind main seawall (x_px >= 544) ---
		[546.0, 128.0, 960.0,  16.0, 0, 0, -1], # Stepped coastal block emerging cleanly behind tall seawall
		[564.0, 96.0,  935.0,  18.0, 0, 1, 0],  # Slender corporate tower tucked inside mid-left wall
		[584.0, 82.0,  905.0,  20.0, 0, 2, 1],  # Stepped tower with thin warm amber crown
		[606.0, 68.0,  875.0,  21.0, 0, 0, -1],
		[628.0, 52.0,  845.0,  20.0, 0, 1, -1], # Cleanly clear of Beacon 1 (630,31)
		[652.0, 34.0,  815.0,  22.0, 0, 2, 1],  # Stepped downtown spire behind central tower
		[678.0, 42.0,  785.0,  22.0, 0, 0, -1],
		[704.0, 18.0,  755.0,  24.0, 0, 1, 0],  # Peeking cleanly above upper-center seawall notch
		[732.0, 10.0,  725.0,  25.0, 0, 2, 1],
		[764.0, 22.0,  695.0,  26.0, 0, 0, -1],
		[798.0, 12.0,  665.0,  28.0, 0, 1, 0],

		# --- TIER 1: Mid-Far Bustling Downtown Core (strictly tucked x_px >= 548!) ---
		[552.0, 106.0, 1150.0, 16.0, 1, 0, -1],
		[572.0, 74.0,  1125.0, 19.0, 1, 2, 1],  # Stepped downtown ziggurat
		[594.0, 60.0,  1100.0, 20.0, 1, 0, -1],
		[616.0, 44.0,  1080.0, 20.0, 1, 1, -1],
		[640.0, 22.0,  1060.0, 22.0, 1, 3, 1],  # Twin downtown spires peaking cleanly into glowing clouds
		[668.0, 32.0,  1040.0, 22.0, 1, 0, -1],
		[696.0, 10.0,  1020.0, 23.0, 1, 2, 0],  # High crown filling upper battlement notch
		[726.0, 4.0,   1000.0, 24.0, 1, 1, -1],
		[758.0, 16.0,  980.0,  24.0, 1, 0, -1],
		[792.0, 8.0,   960.0,  26.0, 1, 2, 1],

		# --- TIER 2: Far Mist-Veiled Metropolis Depth Backdrop (strictly tucked x_px >= 550!) ---
		[554.0, 118.0, 1340.0, 17.0, 2, 0, -1],
		[576.0, 88.0,  1315.0, 19.0, 2, 0, -1],
		[598.0, 56.0,  1290.0, 21.0, 2, 1, -1],
		[620.0, 58.0,  1270.0, 21.0, 2, 0, -1],
		[644.0, 34.0,  1250.0, 23.0, 2, 2, -1],
		[668.0, 22.0,  1230.0, 24.0, 2, 1, -1],
		[696.0, 30.0,  1210.0, 22.0, 2, 0, -1],
		[726.0, 12.0,  1190.0, 25.0, 2, 2, -1],
		[758.0, 10.0,  1170.0, 26.0, 2, 1, -1],
		# Deep smog ghost megatowers extending horizon depth behind the central notch
		[586.0, 70.0,  1520.0, 22.0, 2, 0, -1],
		[630.0, 40.0,  1560.0, 24.0, 2, 1, -1],
		[682.0, 18.0,  1590.0, 26.0, 2, 2, -1],
		[714.0, 6.0,   1620.0, 28.0, 2, 0, -1],
		[748.0, 14.0,  1550.0, 25.0, 2, 1, -1],
	]

	for idx in towers.size():
		var t: Array = towers[idx]
		var px: float = float(t[0])
		var py: float = float(t[1])
		var depth_m: float = float(t[2])
		var w_px: float = float(t[3])
		var tier: int = int(t[4])
		var style: int = int(t[5])
		var accent: int = int(t[6])

		var crown: Vector3 = _survey_point(Vector2(px, py), depth_m)
		var base_y := -18.0
		var height := maxf(48.0, crown.y - base_y)
		var w := w_px * depth_m / FOCAL
		var d := w * (0.68 + 0.16 * float(idx % 3))
		var yaw := deg_to_rad(lerpf(-15.0, 15.0, fposmod(float(idx) * 0.618, 1.0)))
		var basis_t := Basis(Vector3.UP, yaw)
		var seed_col := Color(fposmod(float(idx + 3) * 0.371, 1.0), fposmod(float(idx + 7) * 0.529, 1.0), 0.0, 1.0)
		var st := tier_tools[tier]

		if style == 3:
			# Twin-spire linked arcology towers with illuminated skybridges
			var gap := w * 0.28
			var sub_w := w * 0.44
			for s: float in [-1.0, 1.0]:
				var h_sub := height * (1.0 if s < 0.0 else 0.88)
				var pos := Vector3(crown.x, base_y + h_sub * 0.5, crown.z) + basis_t * Vector3(s * gap, 0.0, 0.0)
				_add_box(st, pos, Vector3(sub_w, h_sub, d * 0.85), basis_t, seed_col)
				var cap_h := h_sub * 0.11
				var cap_pos := Vector3(crown.x, base_y + h_sub + cap_h * 0.5, crown.z) + basis_t * Vector3(s * gap, 0.0, 0.0)
				_add_box(st, cap_pos, Vector3(sub_w * 0.70, cap_h, d * 0.64), basis_t, seed_col)
				var spire_h := 14.0 + float(idx % 4) * 4.5
				var spire_base := Vector3(crown.x, base_y + h_sub + cap_h, crown.z) + basis_t * Vector3(s * gap, 0.0, 0.0)
				_add_box(steel_tool, spire_base + Vector3.UP * (spire_h * 0.5), Vector3(0.65, spire_h, 0.65), basis_t, Color.WHITE)
				_add_box(accent_tools[3], spire_base + Vector3.UP * (spire_h + 0.45), Vector3(0.85, 0.80, 0.85), basis_t, Color.WHITE)
			for frac: float in [0.58, 0.78]:
				var by := base_y + height * frac
				_add_box(steel_tool, Vector3(crown.x, by, crown.z), Vector3(gap * 2.0, 3.0, d * 0.34), basis_t, Color.WHITE)
				if accent >= 0:
					_add_box(accent_tools[accent], Vector3(crown.x, by - 0.8, crown.z) + basis_t * Vector3(0.0, 0.0, d * 0.19),
						Vector3(gap * 1.85, 0.65, 0.75), basis_t, Color.WHITE)
		elif style == 2:
			# Stepped cyberpunk corporate ziggurat
			var h1 := height * 0.56
			var h2 := height * 0.30
			var h3 := height * 0.14
			_add_box(st, Vector3(crown.x, base_y + h1 * 0.5, crown.z), Vector3(w * 1.10, h1, d * 1.05), basis_t, seed_col)
			_add_box(st, Vector3(crown.x, base_y + h1 + h2 * 0.5, crown.z), Vector3(w * 0.82, h2, d * 0.82), basis_t, seed_col)
			_add_box(st, Vector3(crown.x, base_y + h1 + h2 + h3 * 0.5, crown.z), Vector3(w * 0.56, h3, d * 0.56), basis_t, seed_col)
			if accent >= 0:
				var ring_y := base_y + h1 + h2 + h3 - 1.0
				_add_box(accent_tools[accent], Vector3(crown.x, ring_y, crown.z) + basis_t * Vector3(0.0, 0.0, d * 0.29),
					Vector3(w * 0.58, 0.65, 0.80), basis_t, Color.WHITE)
				_add_box(accent_tools[accent], Vector3(crown.x, base_y + h1 + h2 - 0.9, crown.z) + basis_t * Vector3(0.0, 0.0, d * 0.42),
					Vector3(w * 0.82, 0.60, 0.80), basis_t, Color.WHITE)
			var mast_h := 13.0 + float(idx % 5) * 3.5
			var roof_p := Vector3(crown.x, base_y + height, crown.z)
			_add_box(steel_tool, roof_p + Vector3.UP * (mast_h * 0.5), Vector3(0.65, mast_h, 0.65), basis_t, Color.WHITE)
			if tier < 2:
				_add_box(accent_tools[3], roof_p + Vector3.UP * (mast_h + 0.4), Vector3(0.85, 0.80, 0.85), basis_t, Color.WHITE)
		elif style == 1:
			# Monolithic high-rise slab with setback penthouse & crisp thin vertical edge spine
			var h_main := height * 0.90
			var h_top := height * 0.10
			_add_box(st, Vector3(crown.x, base_y + h_main * 0.5, crown.z), Vector3(w, h_main, d), basis_t, seed_col)
			var off := basis_t * Vector3(w * 0.12 * (1.0 if idx % 2 == 0 else -1.0), 0.0, -d * 0.08)
			_add_box(st, Vector3(crown.x, base_y + h_main + h_top * 0.5, crown.z) + off, Vector3(w * 0.66, h_top, d * 0.70), basis_t, seed_col)
			if accent >= 0:
				var edge_x := (w * 0.48) * (1.0 if idx % 2 == 0 else -1.0)
				_add_box(accent_tools[accent], Vector3(crown.x, base_y + h_main * 0.66, crown.z) + basis_t * Vector3(edge_x, 0.0, d * 0.51),
					Vector3(0.60, h_main * 0.58, 0.70), basis_t, Color.WHITE)
				_add_box(accent_tools[accent], Vector3(crown.x, base_y + h_main - 0.8, crown.z) + basis_t * Vector3(0.0, 0.0, d * 0.51),
					Vector3(w * 0.96, 0.60, 0.70), basis_t, Color.WHITE)
			if tier < 2 and idx % 2 == 0:
				var ant_p := Vector3(crown.x, base_y + height, crown.z) + off
				_add_box(steel_tool, ant_p + Vector3.UP * 6.5, Vector3(0.60, 13.0, 0.60), basis_t, Color.WHITE)
				_add_box(accent_tools[3], ant_p + Vector3.UP * 13.4, Vector3(0.80, 0.75, 0.80), basis_t, Color.WHITE)
		else:
			# Clean architectural tower with stepped roof parapet (zero neon strip so skyline stays natural & restrained!)
			_add_box(st, Vector3(crown.x, base_y + height * 0.5, crown.z), Vector3(w, height, d), basis_t, seed_col)
			_add_box(steel_tool, Vector3(crown.x, base_y + height + 3.0, crown.z), Vector3(w * 0.82, 6.0, d * 0.76), basis_t, Color.WHITE)

	for tier in tier_tools.size():
		var mi := MeshInstance3D.new()
		mi.name = "MetropolisTier%d" % tier
		mi.mesh = tier_tools[tier].commit()
		mi.material_override = tower_materials[tier]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

	var steel_mi := MeshInstance3D.new()
	steel_mi.name = "MetropolisSpires"
	steel_mi.mesh = steel_tool.commit()
	steel_mi.material_override = steel_mat
	steel_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(steel_mi)

	var accent_names := ["CrownCyan", "CrownAmber", "CrownRose", "AviationBeacons"]
	for i in accent_tools.size():
		var ami := MeshInstance3D.new()
		ami.name = accent_names[i]
		ami.mesh = accent_tools[i].commit()
		ami.material_override = accent_materials[i]
		ami.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ami)

	_build_skyline_beams()
	_build_light_pollution_ribbons()

func _build_light_pollution_ribbons() -> void:
	# 3 lightweight luminous urban smog ribbons sandwiched between the seawall and skyscraper tiers
	# so the dark brutalist seawall silhouettes dramatically against bustling glowing city haze!
	var ribbon_specs := [
		# [center_px, depth_m, width_m, height_m, col_left, col_right, opacity, seed]
		[Vector2(735.0, 146.0), 860.0,  520.0, 235.0, Color(0.24, 0.46, 0.64), Color(0.86, 0.50, 0.24), 0.125, 1.3],
		[Vector2(715.0, 134.0), 1090.0, 680.0, 300.0, Color(0.22, 0.44, 0.62), Color(0.80, 0.48, 0.26), 0.130, -1.7],
		[Vector2(705.0, 126.0), 1290.0, 780.0, 345.0, Color(0.20, 0.40, 0.58), Color(0.66, 0.42, 0.28), 0.110, 2.4],
	]
	for idx in ribbon_specs.size():
		var s: Array = ribbon_specs[idx]
		var pos: Vector3 = _survey_point(s[0], float(s[1]))
		var qm := QuadMesh.new()
		qm.size = Vector2(float(s[2]), float(s[3]))
		var mat := ShaderMaterial.new()
		mat.shader = _get_mist_ribbon_shader()
		mat.set_shader_parameter(&"color_left", s[4])
		mat.set_shader_parameter(&"color_right", s[5])
		mat.set_shader_parameter(&"opacity", float(s[6]))
		mat.set_shader_parameter(&"seed", float(s[7]))
		mist_mats.append(mat)

		var mi := MeshInstance3D.new()
		mi.name = "CityLightPollutionRibbon%d" % idx
		mi.mesh = qm
		mi.material_override = mat
		mi.position = Vector3(pos.x, maxf(pos.y, float(s[3]) * 0.42), pos.z)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _build_skyline_beams() -> void:
	# 4 slow-sweeping oblique skyline searchlights rising strictly from behind the seawall dike
	var beam_specs := [
		[Vector2(584.0, 152.0), 1060.0, Color(0.58, 0.82, 0.96), 0.086, 540.0, -20.0, 32.0, 0.14, 0.5, 11.0],
		[Vector2(640.0, 138.0), 1010.0, Color(0.94, 0.78, 0.54), 0.080, 540.0, 16.0,  36.0, -0.11, 2.1, 10.0],
		[Vector2(710.0, 112.0), 960.0,  Color(0.62, 0.84, 0.98), 0.085, 560.0, -15.0, 34.0, 0.13, 3.8, 11.0],
		[Vector2(792.0, 92.0),  880.0,  Color(0.90, 0.76, 0.58), 0.072, 520.0, 20.0,  38.0, -0.12, 5.2, 9.0],
	]
	for idx in beam_specs.size():
		var s: Array = beam_specs[idx]
		var origin: Vector3 = _survey_point(s[0], float(s[1]))
		var length_m: float = float(s[4])
		var cyl := CylinderMesh.new()
		cyl.bottom_radius = 4.5
		cyl.top_radius = 46.0
		cyl.height = length_m
		cyl.radial_segments = 18
		cyl.rings = 4
		cyl.cap_top = false
		cyl.cap_bottom = false
		var mat := ShaderMaterial.new()
		mat.shader = _get_beam_shader()
		mat.set_shader_parameter(&"beam_color", s[2])
		mat.set_shader_parameter(&"beam_opacity", float(s[3]))
		mat.set_shader_parameter(&"beam_length", length_m)
		mat.set_shader_parameter(&"phase", float(s[8]))

		var pivot := Node3D.new()
		pivot.name = "MetropolisSkyBeam%d" % idx
		pivot.position = origin
		var cone := MeshInstance3D.new()
		cone.mesh = cyl
		cone.material_override = mat
		cone.position = Vector3(0.0, length_m * 0.5, 0.0)
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(cone)
		add_child(pivot)

		sky_beams.append({
			"pivot": pivot,
			"mat": mat,
			"base_z": deg_to_rad(float(s[5])),
			"base_x": deg_to_rad(float(s[6]) - 28.0),
			"speed": float(s[7]),
			"phase": float(s[8]),
			"amp": deg_to_rad(float(s[9])),
		})

func update_atmosphere(seconds: float, clear_sky: float) -> void:
	for mat in tower_materials:
		mat.set_shader_parameter(&"seconds", seconds)
		mat.set_shader_parameter(&"clear_sky", clear_sky)
	for mmat in mist_mats:
		mmat.set_shader_parameter(&"flow_time", seconds)
		mmat.set_shader_parameter(&"clear_sky", clear_sky)
	for entry: Dictionary in sky_beams:
		var pivot := entry.pivot as Node3D
		var mat := entry.mat as ShaderMaterial
		if is_instance_valid(pivot):
			var sweep := sin(seconds * float(entry.speed) + float(entry.phase)) * float(entry.amp)
			pivot.rotation = Vector3(float(entry.base_x), 0.0, float(entry.base_z) + sweep)
		if is_instance_valid(mat):
			mat.set_shader_parameter(&"clear_sky", clear_sky)

static func _make_accent_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	m.albedo_color = col
	return m

static func _add_box(st: SurfaceTool, center: Vector3, size: Vector3, b: Basis, col: Color) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(0, 0, 1)],
		[Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(0, 0, -1)],
		[Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z), Vector3(-1, 0, 0)],
		[Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(1, 0, 0)],
		[Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(0, 1, 0)],
	]
	for f: Array in faces:
		var n: Vector3 = (b * (f[4] as Vector3)).normalized()
		var p0: Vector3 = center + b * (f[0] as Vector3)
		var p1: Vector3 = center + b * (f[1] as Vector3)
		var p2: Vector3 = center + b * (f[2] as Vector3)
		var p3: Vector3 = center + b * (f[3] as Vector3)
		for v: Vector3 in [p0, p2, p1, p0, p3, p2]:
			st.set_color(col)
			st.set_normal(n)
			st.add_vertex(v)
