extends RefCounted

## Shared 24-Design Stylized Street & Facade Signboard System (V0..V7, H0..H7, S0..S7).
## Registered directly on SET.surfaces so all instances GPU-batch automatically per tile.

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const PANEL_SHADER := preload("res://scripts/levels/chapter_01/air_chase/chase_signboard_panel.gdshader")
const STREET_ATLAS := preload("res://art/chapter18_air_chase/street_signboards_atlas.png")

const ATLAS_SIZE := 4096.0
const V_BACKLIGHTS := [1.14, 1.38, 1.24, 1.42, 1.26, 1.20, 1.14, 1.36]
const H_BACKLIGHTS := [1.40, 1.32, 1.20, 1.28, 1.38, 1.32, 1.26, 1.18]
const S_BACKLIGHTS := [1.28, 1.30, 1.22, 1.24, 1.34, 1.26, 1.18, 1.36]


static func _norm_rect(px: Rect2) -> Vector4:
	return Vector4(px.position.x / ATLAS_SIZE, px.position.y / ATLAS_SIZE, px.size.x / ATLAS_SIZE, px.size.y / ATLAS_SIZE)


static func add_finishes(g: SET) -> void:
	if g.surfaces.has("street_sign_v0"):
		return
	for i in 8:
		var v_mat := ShaderMaterial.new()
		v_mat.shader = PANEL_SHADER
		v_mat.set_shader_parameter(&"sign_atlas", STREET_ATLAS)
		v_mat.set_shader_parameter(&"region_rect", _norm_rect(Rect2(32.0 + float(i) * 448.0, 32.0, 384.0, 1024.0)))
		v_mat.set_shader_parameter(&"backlight", V_BACKLIGHTS[i])
		v_mat.set_shader_parameter(&"phase_offset", float(i) * 0.67)
		v_mat.set_shader_parameter(&"tube_bands", 2.0)
		v_mat.set_shader_parameter(&"vertical_tubes", true)
		g.surfaces["street_sign_v%d" % i] = v_mat

		var h_mat := ShaderMaterial.new()
		h_mat.shader = PANEL_SHADER
		h_mat.set_shader_parameter(&"sign_atlas", STREET_ATLAS)
		h_mat.set_shader_parameter(&"region_rect", _norm_rect(Rect2(32.0 + float(i % 2) * 1088.0, 1120.0 + float(i / 2) * 384.0, 1024.0, 320.0)))
		h_mat.set_shader_parameter(&"backlight", H_BACKLIGHTS[i])
		h_mat.set_shader_parameter(&"phase_offset", float(i) * 0.83 + 1.9)
		h_mat.set_shader_parameter(&"tube_bands", 2.0)
		h_mat.set_shader_parameter(&"vertical_tubes", false)
		g.surfaces["street_sign_h%d" % i] = h_mat

		var s_mat := ShaderMaterial.new()
		s_mat.shader = PANEL_SHADER
		s_mat.set_shader_parameter(&"sign_atlas", STREET_ATLAS)
		s_mat.set_shader_parameter(&"region_rect", _norm_rect(Rect2(32.0 + float(i % 2) * 832.0, 2688.0 + float(i / 2) * 320.0, 768.0, 256.0)))
		s_mat.set_shader_parameter(&"backlight", S_BACKLIGHTS[i])
		s_mat.set_shader_parameter(&"phase_offset", float(i) * 0.59 + 3.7)
		s_mat.set_shader_parameter(&"tube_bands", 2.0)
		s_mat.set_shader_parameter(&"vertical_tubes", false)
		g.surfaces["street_sign_s%d" % i] = s_mat


static func finish_for(kind: String, seed: int) -> String:
	var idx := posmod(seed, 8)
	return "street_sign_%s%d" % [kind, idx]


static func place_face(g: SET, frame: Transform3D, local_pos: Vector3, size: Vector2, kind: String, seed: int) -> void:
	add_finishes(g)
	g.piece(g.pane_mesh, finish_for(kind, seed), frame * local_pos, Vector3(size.x, size.y, 1.0), frame.basis)
