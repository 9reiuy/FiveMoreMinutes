extends RefCounted
## Authored, world-scaled surfaces shared by native harbor meshes.
const MINERAL := preload("res://shaders/preview/red_sea_masonry.gdshader")
const CONCRETE := preload("res://art/Dream/CC0/Chapter18Surfaces/precast_color.res")
const WORN := preload("res://art/Dream/CC0/Chapter18Surfaces/worn_concrete_color.res")
const STONE := preload("res://resources/preview/coast_city_cliff/cc0_kitbash/textures/coast_rocks_03_coast_rocks_03_albedo_texture.res")
const CONCRETE_NORMAL := preload("res://art/Dream/CC0/Chapter18Surfaces/precast_normal.res")
const WORN_NORMAL := preload("res://art/Dream/CC0/Chapter18Surfaces/worn_concrete_normal.res")
const STONE_NORMAL := preload("res://resources/preview/coast_city_cliff/cc0_kitbash/textures/coast_rocks_03_coast_rocks_03_normal_texture.res")
const PAINT := {
	"iron": Color("#526064"), "dark_iron": Color("#303a40"), "brass": Color("#806648"),
	"glass": Color("#384c53"), "window_cyan": Color("#80c7d3"),
	"window_amber": Color("#dca36b"), "sign_pink": Color("#e35f9c"), "sign_yellow": Color("#dfa64b")
}
static var cache: Dictionary[String, Material] = {}

static func get_mat(kind: String) -> Material:
	if cache.has(kind):
		return cache[kind]
	if kind in ["rock", "concrete", "wet_concrete", "sea_wall", "wet_sea_wall"]:
		var material := ShaderMaterial.new()
		material.shader = MINERAL
		var rock := kind == "rock"
		var wet := kind.begins_with("wet_")
		var pier := kind.ends_with("sea_wall")
		material.set_shader_parameter("grain", STONE if rock else (WORN if wet else CONCRETE))
		material.set_shader_parameter("grooves", STONE_NORMAL if rock else (WORN_NORMAL if wet else CONCRETE_NORMAL))
		material.set_shader_parameter("meters_per_tile", 5.5 if rock else (6.5 if wet else 11.0))
		material.set_shader_parameter("tint", Color("#758287") if rock else (Color("#65797d") if wet else Color("#889496")))
		if pier:
			material.set_shader_parameter("tint", Color("#4e6268") if wet else Color("#5a6a72"))
			material.set_shader_parameter("meters_per_tile", 18.0)
		material.set_shader_parameter("formed_panels", 0.0 if rock else 1.0)
		cache[kind] = material
	else:
		assert(PAINT.has(kind), "Unknown waterfront finish: " + kind)
		var material := StandardMaterial3D.new()
		var color: Color = PAINT.get(kind, Color("#4b555c"))
		material.albedo_color = color
		if kind.begins_with("sign_") or kind.begins_with("window_"):
			material.emission_enabled = true
			material.emission = color
			material.emission_energy_multiplier = 1.4 if kind.begins_with("sign_") else 0.72
		else:
			var normals := preload("res://scripts/dream/surface_normals.gd")
			if kind == "glass":
				material.metallic = 0.16
				material.metallic_specular = 0.72
				material.roughness = 0.12
				material.clearcoat_enabled = true
				material.clearcoat = 0.80
				material.clearcoat_roughness = 0.08
			else:
				material.metallic = 0.72 if kind in ["iron", "dark_iron", "brass"] else 0.36
				material.metallic_specular = 0.54
				material.roughness = 0.44 if kind in ["iron", "dark_iron", "brass"] else 0.62
				normals.apply_plain(material, normals.BRUSHED_STEEL, 0.52, true)
		cache[kind] = material
	return cache[kind]
