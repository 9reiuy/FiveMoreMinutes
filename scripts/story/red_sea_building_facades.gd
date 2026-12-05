extends RefCounted
## Finishes used on occupied buildings in the Red Sea harbor.

const FACADE := preload("res://shaders/preview/red_sea_building_facade.gdshader")
const PLASTER := preload("res://resources/preview/coast_city_cliff/cc0_kitbash/textures/worn_cracked_plaster_Diffuse.res")
const PLASTER_NORMAL := preload("res://resources/preview/coast_city_cliff/cc0_kitbash/textures/worn_cracked_plaster_nor_gl.res")
const GLASS_NORMAL := preload("res://resources/preview/coast_city_cliff/cc0_kitbash/textures/modular_urban_apartments_facade_modular_urban_apartments_facade_glass_normal_texture.res")
const BRICK := preload("res://art/story/chapter1/red_sea/factory_brick/Diffuse.res")
const BRICK_NORMAL := preload("res://art/story/chapter1/red_sea/factory_brick/nor_gl.res")
const BITUMEN := preload("res://art/Dream/CC0/Chapter18Surfaces/bitumen_color.res")
const BITUMEN_NORMAL := preload("res://art/Dream/CC0/Chapter18Surfaces/bitumen_normal.res")
const METAL_GRAIN := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_BaseColor.png")
const METAL_NORMAL := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Normal.png")
const METAL_ROUGHNESS := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Roughness.png")

static func create() -> Dictionary[String, Material]:
	var result: Dictionary[String, Material] = {}
	result["facade_glazing"] = _surface(0, "Smoke-blue curtain glazing", Color("#607d8a"), PLASTER, GLASS_NORMAL)
	result["facade_enamel"] = coated_sheet("Blue-grey enamel cassettes", Color("#78888b"))
	result["facade_cladding"] = coated_sheet("Factory ribbed zinc and primer", Color("#9a8b71"), 2)
	result["facade_brick"] = _surface(3, "Factory facebrick and steel-sash windows", Color("#eee9de"), BRICK, BRICK_NORMAL)
	result["facade_stack_brick"] = _surface(5, "Fired brick stack", Color("#c1aba0"), BRICK, BRICK_NORMAL)
	result["facade_roof"] = _surface(4, "Bituminous harbor roof", Color("#625e57"), BITUMEN, BITUMEN_NORMAL)
	return result

static func coated_sheet(label: String, tint: Color, finish := 1) -> ShaderMaterial:
	var material := _surface(finish, label, tint, METAL_GRAIN, METAL_NORMAL)
	material.set_shader_parameter("metal_roughness", METAL_ROUGHNESS)
	return material

static func _surface(finish: int, label: String, tint: Color, grain: Texture2D, normal: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.resource_name = label
	m.shader = FACADE
	m.set_shader_parameter("finish",finish)
	m.set_shader_parameter("tint",tint)
	m.set_shader_parameter("grain",grain)
	m.set_shader_parameter("micro_normal",normal)
	return m
