class_name OfficePixelMaterials
extends RefCounted

## Shared authored pixel swatches. 32 texels represent one world unit.
## No screen-space mosaic, random noise, or per-object texture allocation.
const SHADER = preload("res://shaders/dream3d/office_pixel_surface.gdshader")
const FLOOR_SHADER = preload("res://shaders/dream3d/office_floor_swatch_opaque.gdshader")
const NORMALS := preload("res://scripts/dream/surface_normals.gd")
static var textures: Dictionary = {}
static var materials: Dictionary = {}
static var sample_furniture_materials: Dictionary = {}
static var tile_normals: Dictionary = {}
static var _metal_panel_normal: Texture2D

static func swatch(kind: String) -> Texture2D:
	if textures.has(kind):
		return textures[kind]
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var shade := 1.0
			match kind:
				"wood":
					if x == 0 or x == 31: shade = .65
					elif (x == 6 and y >= 5 and y < 22) or (x == 18 and y >= 13 and y < 29): shade = .84
					elif x == 1: shade = 1.08
				"fabric":
					shade = .96 if (x % 4 == 0 and y % 4 < 2) or (y % 4 == 2 and x % 4 > 1) else 1.0
				"floor_carpet":
					# Broad, quiet seams: the floor must not compete with furniture details.
					shade = .975 if x % 16 == 0 or y % 16 == 0 else 1.0
				"tile":
					if x % 16 == 0 or y % 16 == 0: shade = .83
					elif x % 16 == 1 or y % 16 == 1: shade = 1.05
				"floor_tile":
					if x % 16 == 0 or y % 16 == 0: shade = .975
				"office_tiles":
					if x == 0 or y == 0: shade=.78
					elif x==1 or y==1: shade=1.025
				"wet_tiles":
					if x%16==0 or y%16==0: shade=.72
					elif x%16==1 or y%16==1: shade=1.035
				"rug":
					shade=.94 if (x/4+y/4)%2==0 else 1.0
				"metal":
					if x == 0 or y == 0: shade = .76
					elif x == 1 or y == 1: shade = 1.05
					elif (x == 3 or x == 28) and (y == 3 or y == 28): shade = .6
				"paint":
					if y == 0: shade = .78
					elif y == 1: shade = 1.05
			image.set_pixel(x, y, Color(shade * .9, shade * .9, shade * .9, 1))
	# The 32-texel pattern can project to less than one screen pixel on the
	# rotated wall/floor. Pre-filter only its minified levels; level zero stays
	# exactly the authored nearest-neighbour swatch at gameplay distance.
	image.generate_mipmaps()
	textures[kind] = ImageTexture.create_from_image(image)
	return textures[kind]

static func tile_normal(pitch: int) -> Texture2D:
	if not tile_normals.has(pitch):
		var image := Image.create(32, 32, false, Image.FORMAT_RGB8)
		for y in 32:
			for x in 32:
				var dx := _tile_height(x - 1, y, pitch) - _tile_height(x + 1, y, pitch)
				var dy := _tile_height(x, y + 1, pitch) - _tile_height(x, y - 1, pitch)
				var normal := Vector3(dx, dy, 1.0).normalized()
				image.set_pixel(x, y, Color(normal.x * .5 + .5, normal.y * .5 + .5, normal.z * .5 + .5))
		image.generate_mipmaps(true)
		var texture := ImageTexture.create_from_image(image)
		texture.resource_name = "Tile relief %d texels" % pitch
		tile_normals[pitch] = texture
	return tile_normals[pitch]

static func _tile_height(x: int, y: int, pitch: int) -> float:
	return 0.0 if x % pitch == 0 or y % pitch == 0 else 0.32

static func _metal_panel_height(x: int, y: int) -> float:
	var u := posmod(x, 32)
	var v := posmod(y, 32)
	var inset := mini(mini(u, 32 - u), mini(v, 32 - v))
	return .58 * smoothstep(0.0, 2.0, float(inset))

static func _metal_swatch_normal() -> Texture2D:
	if _metal_panel_normal != null:
		return _metal_panel_normal
	var source := NORMALS.pixels(NORMALS.BRUSHED_STEEL)
	var image := source.get_image()
	if image == null or image.is_compressed() or image.get_size() != Vector2i(64, 64):
		return source
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGB8)
	# The two-metre steel finish contains the same one-metre joints as the colour swatch.
	for y in 64:
		for x in 64:
			var dx := .5 * (_metal_panel_height(x - 1, y) - _metal_panel_height(x + 1, y))
			var dy := .5 * (_metal_panel_height(x, y + 1) - _metal_panel_height(x, y - 1))
			if is_zero_approx(dx) and is_zero_approx(dy):
				continue
			var pixel := image.get_pixel(x, y)
			var grain := Vector2(pixel.r, pixel.g) * 2.0 - Vector2.ONE
			var z := sqrt(maxf(1.0 - grain.length_squared(), .01))
			var normal := Vector3(grain.x + dx * z, grain.y + dy * z, z).normalized()
			image.set_pixel(x, y, Color(normal.x * .5 + .5, normal.y * .5 + .5, normal.z * .5 + .5))
	image.generate_mipmaps(true)
	_metal_panel_normal = ImageTexture.create_from_image(image)
	_metal_panel_normal.resource_name = "Brushed steel with panel shoulders"
	return _metal_panel_normal

static func _bind_swatch_normal(mat: ShaderMaterial, kind: String) -> void:
	var source: Texture2D
	var strength := 0.0
	var repeat := 0.5
	match kind:
		"tile", "floor_tile", "office_tiles", "wet_tiles":
			source = tile_normal(32 if kind == "office_tiles" else 16)
			repeat = 1.0
			strength = 0.85 if kind == "wet_tiles" else 0.55
		"wood":
			source = NORMALS.pixels(NORMALS.WOOD)
			strength = 0.34
		"fabric", "floor_carpet", "rug":
			source = NORMALS.pixels(NORMALS.FABRIC)
			strength = 0.28
		"metal":
			source = _metal_swatch_normal()
			strength = 0.26
		"paint":
			source = NORMALS.pixels(NORMALS.PLASTER)
			strength = 0.28
	if source != null:
		mat.set_shader_parameter("swatch_normal", source)
		mat.set_shader_parameter("swatch_normal_repeat", repeat)
		mat.set_shader_parameter("swatch_normal_scale", strength)

static func make(color: Color, kind: String, object_space := false, glow := false) -> ShaderMaterial:
	var key := str(color) + kind + str(object_space) + str(glow)
	if not materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = FLOOR_SHADER if kind in ["floor_carpet", "floor_tile", "office_tiles", "wet_tiles", "rug"] else SHADER
		mat.set_shader_parameter("base_color", color)
		mat.set_shader_parameter("pixel_texture", swatch(kind))
		mat.set_shader_parameter("object_space", object_space)
		mat.set_shader_parameter("glow", glow)
		if not glow:
			_bind_swatch_normal(mat, kind)
		materials[key] = mat
	return materials[key]

## Explicit ground use of a swatch also shared by furniture (e.g. fabric).
static func make_floor(color: Color, kind: String) -> ShaderMaterial:
	var key := "opaque_floor:" + str(color) + kind
	if not materials.has(key):
		var mat := make(color, kind).duplicate() as ShaderMaterial
		mat.shader = FLOOR_SHADER
		mat.set_shader_parameter("base_color",Color(color.r*.92,color.g*.92,color.b*.92,color.a))
		_bind_swatch_normal(mat, kind)
		materials[key] = mat
	return materials[key]

static func sample_furniture_variant(source: ShaderMaterial) -> ShaderMaterial:
	if source == null or source.shader != SHADER:
		return source
	var key := source.get_instance_id()
	if not sample_furniture_materials.has(key):
		var variant := source.duplicate() as ShaderMaterial
		variant.set_shader_parameter("sample_furniture_surface", true)
		sample_furniture_materials[key] = variant
	return sample_furniture_materials[key]

