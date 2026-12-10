extends Node3D
## Shared 3D ice-blue flip phone + Polish cow charm prop used by both 0-2 and 0-9.
## Coordinates match 0-9 garage_story_director.gd exactly (LOCAL_POS = Vector3(8.95, 0.016, 9.25)).

const IRON := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_BaseColor.png")
const IRON_NORMAL := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Normal.png")
const IRON_ROUGH := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Roughness.png")
const REI_WALLPAPER := preload("res://assets/ui/wallpapers/no_signal_halftone_computer.png")
const COW_CHARM_MESH := preload("res://art/ui/polish_cow_charm.res")

const LOCAL_POS := Vector3(8.65, 0.016, 11.05)
const BASE_YAW := 0.62

var _body_root: Node3D
var _lcd_mat: StandardMaterial3D
var _outer_mat: StandardMaterial3D
var _glint_light: OmniLight3D
var _base_local_pos := LOCAL_POS
var _base_yaw := BASE_YAW
var _is_lit := false


static func create_at(parent: Node3D, lit: bool = false, visual_scale: float = 1.0, local_pos: Vector3 = LOCAL_POS) -> Node3D:
	var phone: Node3D = load("res://scripts/story/rei_dropped_phone.gd").new()
	phone.name = "ReiDroppedPhone"
	parent.add_child(phone)
	phone.build(lit, visual_scale, local_pos)
	return phone


func build(lit: bool = false, visual_scale: float = 1.0, local_pos: Vector3 = LOCAL_POS) -> void:
	_base_local_pos = local_pos
	_base_yaw = BASE_YAW
	position = _base_local_pos
	rotation = Vector3(0.0, _base_yaw, 0.0)

	_body_root = Node3D.new()
	_body_root.name = "PhoneBodyRoot"
	_body_root.scale = Vector3.ONE * visual_scale
	add_child(_body_root)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_texture = IRON
	body_mat.albedo_color = Color("8fc0de")
	body_mat.metallic = 0.58
	body_mat.roughness_texture = IRON_ROUGH
	body_mat.roughness = 0.34
	body_mat.normal_enabled = true
	body_mat.normal_texture = IRON_NORMAL
	body_mat.normal_scale = 0.42
	body_mat.uv1_triplanar = true
	body_mat.uv1_world_triplanar = true

	var key_half := MeshInstance3D.new()
	key_half.name = "KeypadHalf"
	var km := BoxMesh.new()
	km.size = Vector3(0.11, 0.018, 0.17)
	key_half.mesh = km
	key_half.material_override = body_mat
	_body_root.add_child(key_half)

	var lid_pivot := Node3D.new()
	lid_pivot.name = "FlipLidPivot"
	lid_pivot.position = Vector3(0.0, 0.010, -0.084)
	lid_pivot.rotation.x = -0.72
	_body_root.add_child(lid_pivot)

	var top_half := MeshInstance3D.new()
	top_half.name = "LidHalf"
	var tm := BoxMesh.new()
	tm.size = Vector3(0.106, 0.014, 0.165)
	top_half.mesh = tm
	top_half.position = Vector3(0.0, 0.0, -0.082)
	top_half.material_override = body_mat
	lid_pivot.add_child(top_half)

	_lcd_mat = StandardMaterial3D.new()
	_lcd_mat.albedo_texture = REI_WALLPAPER
	_lcd_mat.albedo_color = Color("283440")
	_lcd_mat.emission_enabled = true
	_lcd_mat.emission_texture = REI_WALLPAPER
	_lcd_mat.emission = Color("8fd8ff")
	_lcd_mat.emission_energy_multiplier = 0.0
	_lcd_mat.roughness = 0.14
	_lcd_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var lcd := MeshInstance3D.new()
	lcd.name = "InnerLCD"
	var qm := QuadMesh.new()
	qm.size = Vector2(0.084, 0.132)
	lcd.mesh = qm
	lcd.position = Vector3(0.0, 0.008, -0.080)
	lcd.rotation.x = -PI * 0.5
	lcd.material_override = _lcd_mat
	lid_pivot.add_child(lcd)

	# Outer flip-lid mini status display so the cold-blue glow reads clearly from overhead
	_outer_mat = StandardMaterial3D.new()
	_outer_mat.albedo_color = Color("182430")
	_outer_mat.emission_enabled = true
	_outer_mat.emission = Color("7ad7ff")
	_outer_mat.emission_energy_multiplier = 0.0
	_outer_mat.roughness = 0.12
	var outer_screen := MeshInstance3D.new()
	outer_screen.name = "OuterScreen"
	var om := QuadMesh.new()
	om.size = Vector2(0.072, 0.092)
	outer_screen.mesh = om
	outer_screen.position = Vector3(0.0, -0.008, -0.082)
	outer_screen.rotation.x = PI * 0.5
	outer_screen.material_override = _outer_mat
	lid_pivot.add_child(outer_screen)

	var cow_node := MeshInstance3D.new()
	cow_node.name = "PolishCowCharmMesh"
	cow_node.mesh = COW_CHARM_MESH
	cow_node.position = Vector3(0.078, 0.014, -0.056)
	cow_node.scale = Vector3.ONE * 0.056
	cow_node.rotation = Vector3(PI * 0.5, 0.4, 0.25)
	_body_root.add_child(cow_node)

	_glint_light = OmniLight3D.new()
	_glint_light.name = "PhoneScreenGlow"
	_glint_light.position = Vector3(0.0, 0.24, 0.0)
	_glint_light.light_color = Color("7ad7ff")
	_glint_light.light_energy = 0.0
	_glint_light.omni_range = 2.35
	_glint_light.omni_attenuation = 1.35
	_glint_light.shadow_enabled = false
	add_child(_glint_light)

	set_screen_lit(lit, 1.0 if lit else 0.0)


func set_screen_lit(lit: bool, intensity: float = 1.0) -> void:
	_is_lit = lit
	var k := clampf(intensity, 0.0, 2.0) if lit else 0.0
	if _lcd_mat != null:
		_lcd_mat.albedo_color = Color("c8ebff") if lit else Color("1d2630")
		_lcd_mat.emission_energy_multiplier = 1.45 * k
	if _outer_mat != null:
		_outer_mat.albedo_color = Color("86dcff") if lit else Color("151d26")
		_outer_mat.emission_energy_multiplier = 2.10 * k
	if is_instance_valid(_glint_light):
		_glint_light.light_energy = 1.15 * k


func is_screen_lit() -> bool:
	return _is_lit


func set_vibration_offset(active: bool, phase: float = 0.0) -> void:
	if not active:
		position = _base_local_pos
		rotation.y = _base_yaw
		return
	var jx := sin(phase * 84.0) * 0.014 + cos(phase * 131.0) * 0.005
	var jz := cos(phase * 97.0) * 0.011
	var jyaw := sin(phase * 73.0) * 0.036
	position = _base_local_pos + Vector3(jx, 0.0, jz)
	rotation.y = _base_yaw + jyaw
