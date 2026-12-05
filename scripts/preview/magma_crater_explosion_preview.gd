extends Control
## Standalone 3D preview scene showcasing 4 same-source stylized explosion variants
## across 4 real game floor surfaces on LabWorld lighting, plus an impact-heated dummy.

const LAB := preload("res://scenes/testing/LabWorld.tscn")
const DISPLAY := preload("res://scenes/dream/preview/SelectivePixelPreview.tscn")
const EXPLOSION := preload("res://scripts/preview/magma_crater_explosion_3d.gd")
const AIRWAVE := preload("res://scripts/dream/explosion_airwave.gd")

const SEED := 41021
const BLAST_CELL := Vector2(11.0, 6.95)
const CAMERA_FOCUS := Vector3(10.95, 0.55, 6.95)
const PLAYER_CELL := Vector2(8.8, 7.38)
const DUMMY_OFFSET := Vector3(0.78, 0.0, -0.35)

const FLOOR_SURFACES := [
	{
		"name": "暗灰办公地板",
		"native": true,
	},
	{
		"name": "浅灰室内方砖",
		"native": false,
		"albedo_path": "res://art/Dream/LoafbrrAssets/Interiors_A/texture/Surface_Floor_B/Surface_Floor_B_Diffuse_1K.png",
		"normal_path": "res://art/Dream/LoafbrrAssets/Interiors_A/texture/Surface_Floor_B/Surface_Floor_B_Normal_1K.png",
		"roughness_path": "",
		"albedo_color": Color(0.86, 0.87, 0.88),
		"roughness": 0.62,
		"uv_scale": Vector3(0.45, 0.45, 1.0),
		"pixel_filter": false,
	},
	{
		"name": "暖棕木质地板",
		"native": false,
		"albedo_path": "res://art/Dream/EditableFloorTextures/manager_0_color.png",
		"normal_path": "res://art/Dream/EditableFloorTextures/manager_0_normal.png",
		"roughness_path": "",
		"albedo_color": Color(0.95, 0.88, 0.80),
		"roughness": 0.72,
		"uv_scale": Vector3(0.75, 0.75, 1.0),
		"pixel_filter": true,
	},
	{
		"name": "粗糙石板地面",
		"native": false,
		"albedo_path": "res://art/Dream/CC0/AtriumLoop11/polyhaven/large_grey_tiles_diff_1k.jpg",
		"normal_path": "res://art/Dream/CC0/AtriumLoop11/polyhaven/large_grey_tiles_nor_gl_1k.jpg",
		"roughness_path": "res://art/Dream/CC0/AtriumLoop11/polyhaven/large_grey_tiles_rough_1k.jpg",
		"albedo_color": Color(0.82, 0.82, 0.80),
		"roughness": 0.88,
		"uv_scale": Vector3(0.42, 0.42, 1.0),
		"pixel_filter": false,
	},
]

const DUMMY_SHADER_CODE := """shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform float heat_flash : hint_range(0.0, 1.0) = 0.0;
uniform float starburst : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.4);
	ALBEDO = vec3(0.42, 0.44, 0.48);
	ROUGHNESS = 0.72;
	vec3 rim_color = mix(vec3(2.8, 0.85, 0.14), vec3(2.9, 1.25, 0.72), starburst * 0.45);
	EMISSION = rim_color * fresnel * heat_flash * 1.45;
}
"""

var world
var display
var effect: Node3D
var title_label: Label
var controls_label: Label
var _flash: ColorRect
var _camera_rest := Vector3.ZERO
var _dummy_root: Node3D
var _dummy_mat: ShaderMaterial
var _floor_overlay: MeshInstance3D
var _floor_materials: Array[Material] = []
var active_floor_index := 0
var ready_to_burst := false
var _side_view := true
var auto_replay := false
var _heat_flash := 0.0
var _floor_height := 0.0
var _ui_overlay: CanvasLayer


func _ready() -> void:
	var settings := get_node_or_null("/root/SettingsManager")
	if settings != null:
		settings.suppress_music(self)
	preload("res://scripts/audio/sfx_manager.gd").stop_music(0.0)
	var clock := get_node_or_null("/root/DreamTimeController")
	if clock != null:
		clock.end_tactical_planning()
		clock.clear_reaction_time()
		clock.set_slow_time_enabled(false)
	Engine.time_scale = 1.0
	_build_overlay()
	_prepare.call_deferred()


func _exit_tree() -> void:
	var settings := get_node_or_null("/root/SettingsManager")
	if settings != null and settings.has_method("release_music"):
		settings.release_music(self)


func _prepare() -> void:
	world = LAB.instantiate()
	world.lab_enemy_count = 0
	world.lab_ai = false
	world.lab_whitebox = false
	world.persist_profile = false
	world.lab_special_units = false
	var pause_bridge: Node = world.get_node_or_null("Dream3DPauseBridge")
	if pause_bridge != null:
		pause_bridge.free()

	display = DISPLAY.instantiate()
	display.world = world
	display.preview_mode = false
	add_child(display)
	move_child(display, 0)

	var bootstrap := get_node_or_null("/root/DreamDisplayBootstrap")
	if bootstrap != null and bootstrap.has_method("_ensure_dither"):
		bootstrap._ensure_dither(world)

	if not world.regenerate(SEED):
		title_label.text = "测试场加载失败"
		push_error("MagmaCraterExplosionPreview could not regenerate LabWorld.")
		return

	world.populate_lab()
	world.activate_room(1)
	world.set_current_room_id(1)
	world.player.global_position = PLAYER_CELL * world.CELL_PIXELS
	world.player.velocity = Vector2.ZERO
	world.player.set_attacking_enabled(false)
	world.player.set_dash_enabled(false)
	world.player.movement_enabled = false
	world.player.set_meta(&"aim_direction_override", Vector2.RIGHT)
	world.player._update_held_weapon_aim()
	if is_instance_valid(world.ui_layer):
		world.ui_layer.hide()
	if is_instance_valid(world.night_lighting):
		world.night_lighting.set_flashlight_enabled(false)

	var blast_world: Vector3 = world.get_gameplay_world_position(BLAST_CELL * world.CELL_PIXELS, 0.0)
	_floor_height = float(world._floor_height_at(Vector2(blast_world.x, blast_world.z))) if world.has_method("_floor_height_at") else 0.0

	_build_floor_overlay()
	_build_dummy(blast_world + DUMMY_OFFSET)

	effect = EXPLOSION.new()
	effect.name = "MagmaCraterExplosion"
	world.floor_root.add_child(effect)
	effect.global_position = Vector3(blast_world.x, _floor_height + 0.02, blast_world.z)
	effect.set_surface_context(_floor_height, true)
	effect.presentation_advanced.connect(_present_camera_impact)
	effect.blast_impacted.connect(_on_blast_impacted)

	set_floor_surface(0)
	set_side_view(true)
	ready_to_burst = true
	trigger_variant(0)


func _build_floor_overlay() -> void:
	_floor_materials.clear()
	for cfg: Dictionary in FLOOR_SURFACES:
		if bool(cfg.get("native", false)):
			_floor_materials.append(null)
			continue
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
		mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		mat.albedo_color = Color(cfg.get("albedo_color", Color.WHITE))
		mat.roughness = float(cfg.get("roughness", 0.75))
		mat.uv1_scale = Vector3(cfg.get("uv_scale", Vector3.ONE))
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS if bool(cfg.get("pixel_filter", false)) else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var albedo_path := String(cfg.get("albedo_path", ""))
		if not albedo_path.is_empty():
			mat.albedo_texture = load(albedo_path)
		var normal_path := String(cfg.get("normal_path", ""))
		if not normal_path.is_empty():
			mat.normal_enabled = true
			mat.normal_texture = load(normal_path)
			mat.normal_scale = 0.85
		var rough_path := String(cfg.get("roughness_path", ""))
		if not rough_path.is_empty():
			mat.roughness_texture = load(rough_path)
		_floor_materials.append(mat)

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	var overlay_y := _floor_height + 0.006
	var room_cells_var: Variant = world.get("room_cells")
	var room_cells: Dictionary = room_cells_var if room_cells_var is Dictionary else {}
	var matched := 0
	for cell_var in room_cells.keys():
		if int(room_cells[cell_var]) != 1:
			continue
		var cell: Vector2i = cell_var
		var cx := float(cell.x)
		var cz := float(cell.y)
		var base := vertices.size()
		vertices.append(Vector3(cx - 0.5, overlay_y, cz - 0.5))
		vertices.append(Vector3(cx + 0.5, overlay_y, cz - 0.5))
		vertices.append(Vector3(cx + 0.5, overlay_y, cz + 0.5))
		vertices.append(Vector3(cx - 0.5, overlay_y, cz + 0.5))
		for _c in 4:
			normals.append(Vector3.UP)
		uvs.append(Vector2(cx - 0.5, cz - 0.5))
		uvs.append(Vector2(cx + 0.5, cz - 0.5))
		uvs.append(Vector2(cx + 0.5, cz + 0.5))
		uvs.append(Vector2(cx - 0.5, cz + 0.5))
		indices.append(base)
		indices.append(base + 1)
		indices.append(base + 2)
		indices.append(base)
		indices.append(base + 2)
		indices.append(base + 3)
		matched += 1

	if matched == 0:
		var half := 8.0
		vertices.append_array([
			Vector3(BLAST_CELL.x - half, overlay_y, BLAST_CELL.y - half),
			Vector3(BLAST_CELL.x + half, overlay_y, BLAST_CELL.y - half),
			Vector3(BLAST_CELL.x + half, overlay_y, BLAST_CELL.y + half),
			Vector3(BLAST_CELL.x - half, overlay_y, BLAST_CELL.y + half),
		])
		for _c in 4:
			normals.append(Vector3.UP)
		uvs.append_array([
			Vector2(-half, -half),
			Vector2(half, -half),
			Vector2(half, half),
			Vector2(-half, half),
		])
		indices.append_array([0, 1, 2, 0, 2, 3])

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	_floor_overlay = MeshInstance3D.new()
	_floor_overlay.name = "PreviewFloorSurfaceOverlay"
	_floor_overlay.mesh = mesh
	_floor_overlay.layers = 1
	_floor_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor_overlay.set_meta(&"surface_blood_excluded", true)
	_floor_overlay.visible = false
	world.floor_root.add_child(_floor_overlay)


func get_floor_surface_count() -> int:
	return FLOOR_SURFACES.size()


func get_active_floor_name() -> String:
	var cfg: Dictionary = FLOOR_SURFACES[clampi(active_floor_index, 0, FLOOR_SURFACES.size() - 1)]
	return String(cfg.name)


func set_floor_surface(index: int) -> void:
	active_floor_index = posmod(index, FLOOR_SURFACES.size())
	var cfg: Dictionary = FLOOR_SURFACES[active_floor_index]
	var is_native := bool(cfg.get("native", false))
	if is_instance_valid(_floor_overlay):
		_floor_overlay.visible = not is_native
		if not is_native:
			_floor_overlay.material_override = _floor_materials[active_floor_index]
	var surface_h := _floor_height + (0.0 if is_native else 0.006)
	if is_instance_valid(effect):
		effect.set_surface_context(surface_h, true)
	if is_instance_valid(_dummy_root):
		_dummy_root.global_position.y = surface_h
	_update_title()


func cycle_floor_surface() -> void:
	set_floor_surface(active_floor_index + 1)
	if ready_to_burst and is_instance_valid(effect):
		trigger_variant(effect.active_variant)


func _build_dummy(at: Vector3) -> void:
	_dummy_root = Node3D.new()
	_dummy_root.name = "TargetDummy"
	world.floor_root.add_child(_dummy_root)
	_dummy_root.global_position = Vector3(at.x, _floor_height + 0.006, at.z)

	var shader := Shader.new()
	shader.code = DUMMY_SHADER_CODE
	_dummy_mat = ShaderMaterial.new()
	_dummy_mat.shader = shader

	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.24
	cap.height = 0.78
	body.mesh = cap
	body.position = Vector3(0.0, 0.39, 0.0)
	body.material_override = _dummy_mat
	_dummy_root.add_child(body)

	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.16
	sph.height = 0.32
	head.mesh = sph
	head.position = Vector3(0.0, 0.90, 0.0)
	head.material_override = _dummy_mat
	_dummy_root.add_child(head)


func set_side_view(side: bool) -> void:
	_side_view = side
	if not is_instance_valid(world) or not is_instance_valid(world.camera_3d):
		return
	var camera: Camera3D = world.camera_3d
	camera.top_level = true
	var focus: Vector3 = world.to_global(Vector3(CAMERA_FOCUS.x, _floor_height + 0.45, CAMERA_FOCUS.z))
	var offset := Vector3(-4.5, 4.15, 5.65) if side else Vector3(-1.35, 9.25, 8.0)
	camera.global_position = focus + world.global_basis * offset
	camera.look_at(focus, Vector3.UP)
	_camera_rest = camera.global_position
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var view_size := 4.4 if side else 5.9
	world.authoritative_camera_size = view_size / world.GAMEPLAY_CAMERA_SIZE_MULTIPLIER
	world._update_camera_and_actor_projection(0.0)


func trigger_variant(variant_index: int = -1, custom_seed: int = 0) -> Dictionary:
	if not ready_to_burst:
		return {}
	var summary: Dictionary = effect.trigger_variant(variant_index, custom_seed)
	_update_title()
	return summary


func _on_blast_impacted(_world_pos: Vector3, _variant: int, is_starburst: bool) -> void:
	_heat_flash = 1.0
	if _dummy_mat != null:
		_dummy_mat.set_shader_parameter(&"heat_flash", 1.0)
		_dummy_mat.set_shader_parameter(&"starburst", 1.0 if is_starburst else 0.0)


func _process(delta: float) -> void:
	if not ready_to_burst:
		return
	if auto_replay and not effect.playing:
		trigger_variant(-1)


func _present_camera_impact(seconds: float) -> void:
	if _dummy_mat != null:
		_heat_flash = clampf(1.0 - smoothstep(0.05, 0.52, seconds), 0.0, 1.0)
		_dummy_mat.set_shader_parameter(&"heat_flash", _heat_flash)

	var camera: Camera3D = world.camera_3d
	if not is_instance_valid(camera):
		return
	if seconds >= 0.30 and not _flash.visible and camera.global_position == _camera_rest:
		return
	var kick := Vector2.ZERO
	var sample := AIRWAVE.impact_at(seconds)
	if world._screen_shake_enabled():
		kick = Vector2(sample.x, sample.y) * 0.72
	var cam_pos := _camera_rest + camera.global_basis.x * kick.x + camera.global_basis.y * kick.y
	if camera.global_position != cam_pos:
		camera.global_position = cam_pos
		world._update_camera_and_actor_projection(0.0)
	var exposure := sample.z * 0.65
	_flash.color.a = exposure
	_flash.visible = exposure > 0.001


func _update_title() -> void:
	if effect == null:
		return
	var auto_str := " | 自动连播: 开" if auto_replay else ""
	var view_str := "特写斜视角" if _side_view else "游戏俯视角"
	title_label.text = "%s | 地面: %s (%s%s)" % [effect.get_active_variant_name(), get_active_floor_name(), view_str, auto_str]


func _build_overlay() -> void:
	_ui_overlay = CanvasLayer.new()
	_ui_overlay.layer = 128
	add_child(_ui_overlay)

	_flash = ColorRect.new()
	_flash.name = "BlastExposure"
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1.0, 0.96, 0.90, 0.0)
	_flash.hide()
	_ui_overlay.add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	title_label = Label.new()
	title_label.position = Vector2(14.0, 12.0)
	title_label.text = "正在加载爆炸与多地面演示预览..."
	_style_text(title_label, 14)
	_ui_overlay.add_child(title_label)

	controls_label = Label.new()
	controls_label.text = "空格 / 左键 随机同源变体    1~4 切换四类变体    G 切换地面材质    R 自动连播    V 切换视角    Esc 退出"
	controls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_text(controls_label, 10)
	_ui_overlay.add_child(controls_label)
	controls_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	controls_label.offset_top = -25.0
	controls_label.offset_bottom = -7.0


func _style_text(label: Label, size: int) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", Color("#edf1f7"))
	label.add_theme_color_override(&"font_outline_color", Color("#10141d"))
	label.add_theme_constant_override(&"outline_size", 4)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				get_tree().quit()
			KEY_SPACE:
				trigger_variant(-1)
			KEY_1:
				trigger_variant(0)
			KEY_2:
				trigger_variant(1)
			KEY_3:
				trigger_variant(2)
			KEY_4:
				trigger_variant(3)
			KEY_G:
				cycle_floor_surface()
			KEY_R:
				auto_replay = not auto_replay
				_update_title()
			KEY_V:
				if ready_to_burst:
					set_side_view(not _side_view)
					_update_title()
					trigger_variant(effect.active_variant)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		trigger_variant(-1)
