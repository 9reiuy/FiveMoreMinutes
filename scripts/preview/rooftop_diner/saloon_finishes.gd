extends RefCounted
## Surface scale is in metres so the same counter finish continues around rolled edges.
const FINISH := preload("res://shaders/dream3d/reception_furniture_pbr.gdshader")
const WALNUT := [
	preload("res://art/Dream/ReceptionLobby/walnut_veneer/albedo.jpg"),
	preload("res://art/Dream/ReceptionLobby/walnut_veneer/normal.jpg"),
	preload("res://art/Dream/ReceptionLobby/walnut_veneer/roughness.jpg")]
const STONE := [
	preload("res://art/Dream/ReceptionLobby/NaturalStone01/albedo.png"),
	preload("res://art/Dream/ReceptionLobby/NaturalStone01/normal.png"),
	preload("res://art/Dream/ReceptionLobby/NaturalStone01/roughness.png")]
const STEEL := [
	preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_BaseColor.png"),
	preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Normal.png"),
	preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Roughness.png"),
	preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Metallic.png")]
const COATING := [
	preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_Color.png"),
	preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_NormalGL.png"),
	preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_Roughness.png"),
	preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_Metalness.png")]

static func make(shared: Dictionary) -> Dictionary:
	var p := shared.duplicate()
	p.wood = surface(WALNUT,"e2c1a2",Vector2(1.52,2.10),Vector2(.40,.63),.37)
	p.darkwood = surface(WALNUT,"aa8774",Vector2(1.08,1.80),Vector2(.40,.62),.32)
	p.laminate = surface(WALNUT,"ecd0ad",Vector2(.94,1.80),Vector2(.44,.59),.25)
	p.laminate.set_shader_parameter(&"albedo_contrast",1.48)
	p.laminate.set_shader_parameter(&"albedo_midpoint",Vector3(.26,.15,.09))
	p.laminate.set_shader_parameter(&"specular_level",.26)
	p.fan_blade = surface(WALNUT,"e4c8aa",Vector2(.47,1.30),Vector2(.39,.55),.37)
	p.fan_blade.set_shader_parameter(&"albedo_contrast",2.0)
	p.fan_blade.set_shader_parameter(&"albedo_midpoint",Vector3(.26,.145,.087))
	p.fan_blade.set_shader_parameter(&"object_space_finish",true)
	p.prep_stone = surface(STONE,"d9d3c3",Vector2(1.73,1.34),Vector2(.24,.43),.38)
	p.prep_stone.set_shader_parameter(&"albedo_contrast",1.65)
	p.prep_stone.set_shader_parameter(&"albedo_midpoint",Vector3(.56,.55,.54))
	p.stone = surface(STONE,"bcad98",Vector2(1.05,.90),Vector2(.33,.57),.28)
	p.chrome = surface(STEEL,"dce3e6",Vector2(.43,.70),Vector2(.18,.38),.48,.86)
	p.brass = surface(STEEL,"c5a372",Vector2(.64,.82),Vector2(.24,.44),.44,.82)
	p.iron = surface(STEEL,"8b8c87",Vector2(.69,.91),Vector2(.34,.58),.54,.68)
	p.shade_enamel = surface(COATING,"457b69",Vector2(.47,.62),Vector2(.20,.38),.38,.24)
	p.enamel = surface(COATING,"b4c1ae",Vector2(.88,1.13),Vector2(.24,.42),.34,.20)
	var seat := (p.vinyl as StandardMaterial3D).duplicate() as StandardMaterial3D
	seat.albedo_color = Color("963e3a")
	seat.normal_enabled = true
	seat.normal_texture = preload("res://art/Dream/ReceptionLobby/caban/nor_gl.jpg")
	seat.normal_scale = .17
	seat.roughness_texture = preload("res://art/Dream/ReceptionLobby/caban/rough.jpg")
	seat.roughness = .63
	seat.clearcoat_enabled = true
	seat.clearcoat = .14
	seat.clearcoat_roughness = .46
	seat.uv1_triplanar = true
	seat.uv1_world_triplanar = true
	seat.uv1_scale = Vector3.ONE*2.4
	p.vinyl = seat
	return p

static func surface(maps: Array, tint: String, scale_m: Vector2, rough: Vector2,
		strength: float, metal := 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FINISH
	mat.set_shader_parameter(&"finish_albedo",maps[0])
	mat.set_shader_parameter(&"finish_normal",maps[1])
	mat.set_shader_parameter(&"finish_roughness",maps[2])
	if maps.size()==4:
		mat.set_shader_parameter(&"finish_metalness",maps[3])
	mat.set_shader_parameter(&"finish_colour",Color(tint))
	mat.set_shader_parameter(&"repeat_metres",scale_m)
	mat.set_shader_parameter(&"roughness_range",rough)
	mat.set_shader_parameter(&"normal_strength",strength)
	mat.set_shader_parameter(&"metallic_level",metal)
	mat.set_shader_parameter(&"wear_amount",.35)
	return mat
