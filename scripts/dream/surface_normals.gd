extends RefCounted

const PAINTED_METAL := preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_NormalGL.png")
const BRUSHED_STEEL := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Normal.png")
const PLASTER := preload("res://art/Dream/CC0/PolyHavenResearch/plastered_wall_05_nor_gl.res")
const WOOD := preload("res://art/Dream/ReceptionLobby/walnut_veneer/normal.jpg")
const FABRIC := preload("res://art/Dream/ReceptionLobby/caban/nor_gl.jpg")
const STONE := preload("res://art/Dream/CC0/PolyHavenResearch/concrete_floor_worn_001_nor_gl.res")

static var _pixels: Dictionary = {}


# Store one mipmapped version of each finish for 32 texels per metre.
static func pixels(source: Texture2D) -> Texture2D:
	if not _pixels.has(source):
		var image := source.get_image()
		if image.is_compressed() and image.decompress() != OK:
			push_warning("Unable to read normal texture: " + source.resource_path)
			return source
		image.clear_mipmaps()
		image.resize(64, 64, Image.INTERPOLATE_LANCZOS)
		image.generate_mipmaps(true)
		var texture := ImageTexture.create_from_image(image)
		texture.resource_name = source.resource_path.get_file().get_basename() + "_64"
		_pixels[source] = texture
	return _pixels[source]


static func apply_plain(material: BaseMaterial3D, source: Texture2D, strength: float) -> void:
	if material.normal_enabled or material.albedo_texture != null or source == null:
		return
	material.normal_texture = pixels(source)
	material.normal_scale = strength
	material.normal_enabled = true
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.5
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
