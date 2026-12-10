extends RefCounted

const PAINTED_METAL := preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_NormalGL.png")
const BRUSHED_STEEL := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Normal.png")
const PLASTER := preload("res://art/Dream/CC0/PolyHavenResearch/plastered_wall_05_nor_gl.res")
const WOOD := preload("res://art/Dream/ReceptionLobby/walnut_veneer/normal.jpg")
const FABRIC := preload("res://art/Dream/ReceptionLobby/caban/nor_gl.jpg")
const STONE := preload("res://art/Dream/CC0/PolyHavenResearch/concrete_floor_worn_001_nor_gl.res")

const PAINTED_METAL_ROUGH := preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_Roughness.png")
const BRUSHED_STEEL_ROUGH := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Roughness.png")
const PLASTER_ROUGH := preload("res://art/Dream/CC0/PolyHavenResearch/plastered_wall_05_Rough.res")
const WOOD_ROUGH := preload("res://art/Dream/ReceptionLobby/walnut_veneer/roughness.jpg")
const FABRIC_ROUGH := preload("res://art/Dream/ReceptionLobby/caban/rough.jpg")
const STONE_ROUGH := preload("res://art/Dream/CC0/PolyHavenResearch/concrete_floor_worn_001_Rough.res")

static var _pixels: Dictionary = {}
static var _roughness_cache: Dictionary = {}


# Build a crisp 256px mipmapped, unit-renormalized normal map so micro-grain
# survives pixel filtering without flattening into Lanczos mush.
static func pixels(source: Texture2D) -> Texture2D:
	if not _pixels.has(source):
		var image := source.get_image()
		if image.is_compressed() and image.decompress() != OK:
			push_warning("Unable to read normal texture: " + source.resource_path)
			return source
		image.clear_mipmaps()
		if image.get_width() > 256 or image.get_height() > 256:
			image.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		if image.get_format() != Image.FORMAT_RGBA8 and image.get_format() != Image.FORMAT_RGB8:
			image.convert(Image.FORMAT_RGB8)
		var w := image.get_width()
		var h := image.get_height()
		for y in h:
			for x in w:
				var c := image.get_pixel(x, y)
				var nx := (c.r * 2.0 - 1.0) * 1.18
				var ny := (c.g * 2.0 - 1.0) * 1.18
				var nz := maxf(c.b * 2.0 - 1.0, 0.18)
				var inv := 1.0 / sqrt(nx * nx + ny * ny + nz * nz)
				image.set_pixel(x, y, Color(nx * inv * 0.5 + 0.5, ny * inv * 0.5 + 0.5, nz * inv * 0.5 + 0.5, 1.0))
		image.generate_mipmaps(true)
		var texture := ImageTexture.create_from_image(image)
		texture.resource_name = source.resource_path.get_file().get_basename() + "_256"
		_pixels[source] = texture
	return _pixels[source]


static func roughness_for(source: Texture2D) -> Texture2D:
	if source == PAINTED_METAL:
		return PAINTED_METAL_ROUGH
	if source == BRUSHED_STEEL:
		return BRUSHED_STEEL_ROUGH
	if source == PLASTER:
		return PLASTER_ROUGH
	if source == WOOD:
		return WOOD_ROUGH
	if source == FABRIC:
		return FABRIC_ROUGH
	if source == STONE:
		return STONE_ROUGH
	return null


static func roughness_pixels(source: Texture2D) -> Texture2D:
	var rough_src := roughness_for(source)
	if rough_src == null:
		return null
	if not _roughness_cache.has(rough_src):
		var image := rough_src.get_image()
		if image.is_compressed() and image.decompress() != OK:
			return rough_src
		image.clear_mipmaps()
		if image.get_width() > 256 or image.get_height() > 256:
			image.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		image.generate_mipmaps(false)
		var texture := ImageTexture.create_from_image(image)
		texture.resource_name = rough_src.resource_path.get_file().get_basename() + "_256"
		_roughness_cache[rough_src] = texture
	return _roughness_cache[rough_src]


static func apply_plain(material: BaseMaterial3D, source: Texture2D, strength: float, bind_roughness := true) -> void:
	if material.normal_enabled or material.albedo_texture != null or source == null:
		return
	material.normal_texture = pixels(source)
	material.normal_scale = maxf(strength, 0.42)
	material.normal_enabled = true
	if bind_roughness and material.roughness_texture == null:
		var rtex := roughness_pixels(source)
		if rtex != null:
			material.roughness_texture = rtex
			material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.72
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
