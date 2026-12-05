extends RefCounted

const FINISH := preload("res://scripts/levels/chapter_01/upper_dock/upper_dock_surface.gdshader")
const HALL_WEAR := preload("res://art/h06_upper_dock/hall_wear.res")
const CARRIAGE_WEAR := preload("res://art/h06_upper_dock/carriage_wear.res")
const SURFACE_PATINA := preload("res://art/h06_upper_dock/surface_patina.res")
const STEEL := [
	preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_Color.png"),
	preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_NormalGL.png"),
	preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_Roughness.png"),
]
const CONCRETE := [
	preload("res://art/Dream/CC0/PolyHavenResearch/concrete_floor_worn_001_Diffuse.res"),
	preload("res://art/Dream/CC0/PolyHavenResearch/concrete_floor_worn_001_nor_gl.res"),
	preload("res://art/Dream/CC0/PolyHavenResearch/concrete_floor_worn_001_Rough.res"),
]
const WALL := [
	preload("res://art/Dream/CC0/PolyHavenResearch/plastered_wall_05_Diffuse.res"),
	preload("res://art/Dream/CC0/PolyHavenResearch/plastered_wall_05_nor_gl.res"),
	preload("res://art/Dream/CC0/PolyHavenResearch/plastered_wall_05_Rough.res"),
]

static func steel(tint: Color, polish := .84, chips := .0) -> ShaderMaterial:
	var material := _make(STEEL, tint, .725, polish, .20)
	material.set_shader_parameter(&"roughness_range", Vector2(.047, .15))
	material.set_shader_parameter(&"chip_strength", chips)
	return material

static func wall(grade := .0) -> ShaderMaterial:
	var material := _make(WALL, Color("67706d"), .067, .90, .24)
	material.set_shader_parameter(&"surface_layout", 1)
	material.set_shader_parameter(&"wall_grade", grade)
	return material

static func hall_floor() -> ShaderMaterial:
	var material := _make(CONCRETE, Color("747c79"), .092, .84, .33)
	material.set_shader_parameter(&"surface_layout", 2)
	material.set_shader_parameter(&"panel_span", Vector2(4.0, 3.1))
	# Mask channels are oil/rubber, bare scuffs, dry soil and fine cracks.
	_set_wear_sheet(material, HALL_WEAR, Vector2(-20, -30))
	return material

static func carriage(size: Vector2) -> ShaderMaterial:
	var material := steel(Color("656d6e"), .79)
	material.set_shader_parameter(&"surface_layout", 3)
	material.set_shader_parameter(&"deck_half", size*.5)
	material.set_shader_parameter(&"panel_span", Vector2(3.5, 3.53))
	_set_wear_sheet(material, CARRIAGE_WEAR, Vector2(-14, -11))
	return material

static func guide_bed() -> ShaderMaterial:
	var material := steel(Color("626b68"), .88)
	material.set_shader_parameter(&"surface_layout", 4)
	material.set_shader_parameter(&"panel_span", Vector2(2.72, 7.4))
	return material

static func _set_wear_sheet(material: ShaderMaterial, sheet: Texture2D, origin: Vector2) -> void:
	material.set_shader_parameter(&"wear_map", sheet)
	material.set_shader_parameter(&"wear_origin", origin)
	material.set_shader_parameter(&"wear_span", sheet.get_size() / 32.0)

static func _make(maps: Array, tint: Color, tone: float, roughness: float, relief: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FINISH
	material.set_shader_parameter(&"surface_colour", maps[0])
	material.set_shader_parameter(&"surface_normal", maps[1])
	material.set_shader_parameter(&"surface_roughness", maps[2])
	material.set_shader_parameter(&"surface_patina", SURFACE_PATINA)
	material.set_shader_parameter(&"paint", tint)
	material.set_shader_parameter(&"reference_tone", tone)
	material.set_shader_parameter(&"roughness", roughness)
	material.set_shader_parameter(&"relief", relief)
	return material
