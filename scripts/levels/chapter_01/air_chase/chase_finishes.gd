extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const SHEET := preload("res://scripts/levels/chapter_01/air_chase/chase_metal.gdshader")
const GLAZING := preload("res://scripts/levels/chapter_01/air_chase/chase_plant_glazing.gdshader")
const TENANT_FACES := preload("res://art/chapter18_air_chase/night_window_rooms.png")
const CANVAS := preload("res://scripts/levels/chapter_01/air_chase/chase_canvas.gdshader")
const PAVING := preload("res://scripts/levels/chapter_01/air_chase/chase_market_paving.gdshader")
const PRECAST := preload("res://art/Dream/CC0/Chapter18Surfaces/precast_color.res")
const PRECAST_NORMAL := preload("res://art/Dream/CC0/Chapter18Surfaces/precast_normal.res")
const PRECAST_ROUGH := preload("res://art/Dream/CC0/Chapter18Surfaces/precast_roughness.res")
const CONCRETE := preload("res://art/Dream/CC0/Chapter18Surfaces/worn_concrete_color.res")
const CONCRETE_NORMAL := preload("res://art/Dream/CC0/Chapter18Surfaces/worn_concrete_normal.res")
const CONCRETE_ROUGH := preload("res://art/Dream/CC0/Chapter18Surfaces/worn_concrete_roughness.res")
const BITUMEN := preload("res://art/Dream/CC0/Chapter18Surfaces/bitumen_color.res")
const BITUMEN_NORMAL := preload("res://art/Dream/CC0/Chapter18Surfaces/bitumen_normal.res")
const BITUMEN_ROUGH := preload("res://art/Dream/CC0/Chapter18Surfaces/bitumen_roughness.res")
const PLASTER := preload("res://art/Dream/CC0/Chapter18Surfaces/plaster_color.res")
const PLASTER_NORMAL := preload("res://art/Dream/CC0/Chapter18Surfaces/plaster_normal.res")
const PLASTER_ROUGH := preload("res://art/Dream/CC0/Chapter18Surfaces/plaster_roughness.res")
const BRUSH_NORMAL := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Normal.png")
const WALLS := ["old_rainwall","old_sootwall","old_mineralwall"]
const PLANT_WALLS := ["plant_cast","plant_enamel","plant_oxide"]
const ROOFS := ["roof_roll","roof_cast","roof_zinc"]
const SHEETS := ["tin_teal","tin_red","tin_gray","tin_ochre"]
const TUBES := ["neon_jade","neon_rose","neon_amber","neon_blue"]
const GLOWS := [Color("69dfcd"),Color("fa78a2"),Color("efaf79"),Color("92b1e6")]

static func build() -> Dictionary:
	var palette := SET.exterior_finishes(SET.finishes())
	palette.old_rainwall = _concrete(PRECAST,PRECAST_NORMAL,PRECAST_ROUGH,Color("9ca79f"),.30,.49)
	palette.old_sootwall = _concrete(PLASTER,PLASTER_NORMAL,PLASTER_ROUGH,Color("919b9a"),.32,.35)
	palette.old_mineralwall = _concrete(CONCRETE,CONCRETE_NORMAL,CONCRETE_ROUGH,Color("a69b8b"),.25,.40)
	palette.podium = palette.old_sootwall
	palette.storefront_wall = _concrete(PLASTER,PLASTER_NORMAL,PLASTER_ROUGH,Color("9d8a71"),.71,.43)
	palette.canyon_deck = _concrete(CONCRETE,CONCRETE_NORMAL,CONCRETE_ROUGH,Color("807d74"),.47,.49)
	palette.market_base = _concrete(CONCRETE,CONCRETE_NORMAL,CONCRETE_ROUGH,Color("4a5356"),.27,.31)
	palette.market_plinth = _concrete(PLASTER,PLASTER_NORMAL,PLASTER_ROUGH,Color("a29883"),.66,.32)
	var paving := ShaderMaterial.new()
	paving.shader = PAVING
	paving.set_shader_parameter(&"concrete_color",CONCRETE)
	paving.set_shader_parameter(&"concrete_normal",CONCRETE_NORMAL)
	paving.set_shader_parameter(&"concrete_roughness",CONCRETE_ROUGH)
	palette.market_paving = paving
	palette.roof_roll = _concrete(BITUMEN,BITUMEN_NORMAL,BITUMEN_ROUGH,Color("bcc0be"),.061,.31)
	palette.roof_patch = _concrete(BITUMEN,BITUMEN_NORMAL,BITUMEN_ROUGH,Color("d1c9b9"),.086,.25)
	palette.roof_cast = _concrete(PRECAST,PRECAST_NORMAL,PRECAST_ROUGH,Color("a39b86"),.23,.36)
	palette.roof_zinc = _metal(Color("737b79"),Color("82705c"),Vector2(29.0,30.0),0.0,.36)
	palette.roof_flashing = _metal(Color("646963"),Color("7e6653"),Vector2(24.0,26.0),0.0,.47)
	palette.roof_service = _concrete(PRECAST,PRECAST_NORMAL,PRECAST_ROUGH,Color("a29d89"),.34,.54)
	palette.chase_steel = _metal(Color("46535a"),Color("63594c"),Vector2(1.15,3.15),0.0,.34)
	palette.signal_steel = _metal(Color("333b41"),Color("624f45"),Vector2(4.6,2.36),0.0,.45)
	palette.gallery_tread = _metal(Color("545d5a"),Color("806c53"),Vector2(24.0,27.0),0.0,.43)
	palette.plant_cast = _concrete(PRECAST,PRECAST_NORMAL,PRECAST_ROUGH,Color("b3a996"),.28,.44)
	palette.plant_enamel = _metal(Color("818679"),Color("8f7359"),Vector2(2.75,2.98),0.0,.42)
	palette.plant_oxide = _metal(Color("606d68"),Color("866345"),Vector2(3.31,2.71),0.0,.56)
	palette.plant_sill = _metal(Color("777974"),Color("857665"),Vector2(4.6,2.42),0.0,.32)
	var glass := ShaderMaterial.new()
	glass.shader = GLAZING
	glass.set_shader_parameter(&"glass_dust",CONCRETE_ROUGH)
	palette.plant_glass = glass
	palette.tin_teal = _metal(Color("537c78"),Color("894f3f"),Vector2(1.26,2.33),.245,.71)
	palette.tin_red = _metal(Color("885b53"),Color("ab7b4d"),Vector2(1.04,2.42),.238,.65)
	palette.tin_gray = _metal(Color("7d8584"),Color("8b6851"),Vector2(1.13,1.91),.276,.69)
	palette.tin_ochre = _metal(Color("948455"),Color("935746"),Vector2(1.35,2.13),.23,.68)
	for finish: String in SHEETS:
		var siding := palette[finish] as ShaderMaterial
		siding.set_shader_parameter(&"rib_strength",.52)
		var roofing := siding.duplicate() as ShaderMaterial
		roofing.set_shader_parameter(&"rib_spacing",0.0)
		palette[finish+"_roof"] = roofing
	palette.canvas_russet = _canvas(Color("a66a52"),Color("bd8667"),.25)
	palette.canvas_wheat = _canvas(Color("b8a06c"),Color("88644e"),.65)
	palette.canvas_blue = _canvas(Color("506f7b"),Color("c1b08a"),.13)
	palette.canvas_olive = _canvas(Color("737953"),Color("abc2a0"),.43)
	var crate := (palette.darkwood as StandardMaterial3D).duplicate() as StandardMaterial3D
	crate.albedo_color = Color("a38561")
	crate.uv1_scale = Vector3.ONE*.83
	palette.market_crate = crate
	for crop: String in ["market_squash","market_greens","market_apples"]:
		var produce := StandardMaterial3D.new()
		produce.albedo_color = Color({"market_squash":"b38c49","market_greens":"647e55","market_apples":"a77955"}[crop])
		produce.roughness = .87
		produce.metallic_specular = .12
		palette[crop] = produce
	for hue in TUBES.size():
		palette[TUBES[hue]] = _emitter(GLOWS[hue],[1.22,1.47,1.03,1.22][hue])
	palette.ad_aqua = _emitter(Color("63ead5"),3.0)
	palette.ad_coral = _emitter(Color("ff6968"),3.25)
	palette.ad_honey = _emitter(Color("ffba61"),2.88)
	palette.ad_orchid = _emitter(Color("b498ff"),3.10)
	palette.waymark = _emitter(Color("83b4b5"),.70)
	palette.warm_window = _emitter(Color("dba981"),.38)
	palette.cold_window = _emitter(Color("90aeb5"),.34)
	palette.service_lens = _emitter(Color("f4d3a5"),1.58)
	return palette

static func _concrete(albedo: Texture2D, normal: Texture2D, rough: Texture2D,
		tint: Color, repeat_rate: float, strength: float) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.albedo_texture = albedo
	surface.roughness = .92
	surface.roughness_texture = rough
	surface.normal_enabled = true
	surface.normal_texture = normal
	surface.normal_scale = strength
	surface.metallic_specular = .12
	surface.uv1_triplanar = true
	surface.uv1_world_triplanar = true
	surface.uv1_scale = Vector3.ONE*repeat_rate
	surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	return surface

static func _metal(paint: Color, exposed: Color, panel: Vector2, ribs: float, oxidation: float) -> ShaderMaterial:
	var surface := ShaderMaterial.new()
	surface.shader = SHEET
	surface.set_shader_parameter(&"grain_map",SET.IRON)
	surface.set_shader_parameter(&"grain_normal",BRUSH_NORMAL)
	surface.set_shader_parameter(&"oxidation_map",CONCRETE_ROUGH)
	surface.set_shader_parameter(&"paint",paint)
	surface.set_shader_parameter(&"exposed",exposed)
	surface.set_shader_parameter(&"panel_size",panel)
	surface.set_shader_parameter(&"rib_spacing",ribs)
	surface.set_shader_parameter(&"oxidation",oxidation)
	return surface

static func _emitter(tint: Color, gain: float) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint.darkened(.24)
	surface.emission_enabled = true
	surface.emission = tint
	surface.emission_energy_multiplier = gain
	surface.roughness = .86
	return surface

static func _canvas(paint: Color, stripe: Color, stripe_strength: float) -> ShaderMaterial:
	var surface := ShaderMaterial.new()
	surface.shader = CANVAS
	surface.set_shader_parameter(&"weave",CONCRETE_ROUGH)
	surface.set_shader_parameter(&"paint",paint)
	surface.set_shader_parameter(&"stripe",stripe)
	surface.set_shader_parameter(&"stripe_strength",stripe_strength)
	return surface
