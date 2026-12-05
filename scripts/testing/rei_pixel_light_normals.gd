extends RefCounted
## Authored surface planes for the existing Rei artwork. Alpha comes from
## the live atlas so the normals never introduce pixels into the color sprite.

const ATLAS := preload("res://scripts/data/player_character_atlas.gd")
const FACE_FRONT := [
	Vector2(8, 17), Vector2(10, 13), Vector2(12, 11.5), Vector2(15, 15),
	Vector2(17, 15), Vector2(19, 12), Vector2(22, 14), Vector2(24.5, 16),
	Vector2(25, 20), Vector2(21, 20.5), Vector2(19, 23),
	Vector2(13.5, 23), Vector2(12, 20), Vector2(8, 20),
]
const FACE_LEFT := [
	Vector2(3, 18), Vector2(5, 15), Vector2(6, 12.5), Vector2(8, 14),
	Vector2(10, 16.5), Vector2(17, 16.5), Vector2(16.5, 19),
	Vector2(13, 21), Vector2(8, 23), Vector2(5, 22.5),
]

var _maps: Dictionary = {}
var _art: Image


func map_for(name: StringName, texture: Texture2D) -> Texture2D:
	if name == &"CurvedStrand":
		return _map("fringe", Rect2i(ATLAS.BANGS_REGION))
	var sprite := texture as AtlasTexture
	if sprite == null or sprite.atlas != ATLAS.ART:
		return null
	var region := Rect2i(sprite.region)
	match name:
		&"Head":
			if region.size != Vector2i(32, 32) or region.position.y >= 96:
				return null
			match region.position.x:
				64: return _map("left", region)
				128: return _map("front", region)
				192: return _map("right", region)
		&"Strand":
			return _map("fringe", region)
		&"LeftFoot", &"RightFoot", &"LeftHand", &"RightHand":
			return _map("limb", region)
	return null


func _map(part: String, region: Rect2i) -> Texture2D:
	var id := "%s %s" % [part, region]
	if _maps.has(id):
		return _maps[id]
	if _art == null:
		_art = ATLAS.ART.get_image()
		if _art.is_compressed():
			_art.decompress()
	var image := Image.create_empty(region.size.x, region.size.y, false, Image.FORMAT_RGBA8)
	var head_view := part in ["front", "left", "right"]
	for y in region.size.y:
		for x in region.size.x:
			var art_pixel := _art.get_pixelv(region.position + Vector2i(x, y))
			if art_pixel.a == 0.0:
				continue
			var point := Vector2(x + 0.5, y + 0.5)
			# Skin hues in the face rows exclude the gold hair highlights and
			# neutral shirt. This also catches cheek pixels outside the guide.
			const SKIN_TINT := 4.0 / 255.0
			var skin := head_view and y >= 12 and y <= 22 \
				and art_pixel.r - maxf(art_pixel.g, art_pixel.b) > SKIN_TINT
			var normal := _surface(part, point, Vector2(region.size), skin).normalized()
			# All normals on this card point forward. Reserve the sign of Z
			# for skin while retaining its magnitude and the atlas coverage.
			if skin:
				normal.z = -normal.z
			var encoded := normal * 0.5 + Vector3.ONE * 0.5
			image.set_pixel(x, y, Color8(roundi(encoded.x * 255.0), roundi(encoded.y * 255.0),
				roundi(encoded.z * 255.0), roundi(art_pixel.a * 255.0)))
	var result := ImageTexture.create_from_image(image)
	_maps[id] = result
	return result


static func _surface(part: String, p: Vector2, size: Vector2, skin: bool) -> Vector3:
	match part:
		"fringe":
			# Thin convex lock with a bevel across its width. The capture
			# rotates this profile with the spring's actual hair triangles.
			return Vector3((p.x - size.x * 0.48) / size.x * 1.95, 0.22 - p.y / size.y * 0.53, 0.69)
		"limb":
			var local := p / size - Vector2(0.5, 0.5)
			return Vector3(local.x * 1.75, 0.18 - local.y * 1.05, 0.88)
		"front":
			return _front(p, skin)
		"right":
			# The right and left use their own color atlas cells and silhouettes.
			# Only the broad volume guide is mirrored, including normal X.
			var side := _left(Vector2(32.0 - p.x, p.y), skin)
			side.x = -side.x
			return side
	return _left(p, skin)


static func _front(p: Vector2, skin: bool) -> Vector3:
	if skin or Geometry2D.is_point_in_polygon(p, PackedVector2Array(FACE_FRONT)):
		# Rounded cheek planes and a higher nose bridge. Eyes stay on the
		# same face surface as the pale skin in all three blink cels.
		var x := (p.x - 16.3) / 8.5
		var y := (17.2 - p.y) / 7.0
		return Vector3(x * 1.02, y * 0.52 + 0.05, 0.64)
	if p.y >= 21.0 and p.x >= 9.0 and p.x <= 23.0:
		var x := (p.x - 16.1) / 5.2
		if p.y < 24.7 and absf(x) > 0.19:
			# The two white lapels are angled up and away from the jacket.
			return Vector3(x * 0.77, 0.64, 0.49)
		var fold := sin((p.x - 16.0) * 1.03) * 0.24
		return Vector3(x * 0.61 + fold, 0.17 - (p.y - 25.6) * 0.10, 0.72)
	return _hair(p, Vector2(15.7, 11.7), Vector2(12.8, 12.0), -0.13)


static func _left(p: Vector2, skin: bool) -> Vector3:
	if skin or Geometry2D.is_point_in_polygon(p, PackedVector2Array(FACE_LEFT)):
		var x := (p.x - 10.3) / 7.8
		var y := (17.8 - p.y) / 6.2
		return Vector3(x * 0.94 - 0.19, y * 0.63 + 0.09, 0.66)
	if p.y >= 21.0 and p.x >= 9.0 and p.x <= 20.0:
		var x := (p.x - 13.6) / 4.8
		if p.y < 24.7:
			return Vector3(x * 0.78, 0.61, 0.56)
		return Vector3(x * 0.82 - 0.12, 0.15 - (p.y - 26.0) * 0.16, 0.66)
	return _hair(p, Vector2(15.5, 11.0), Vector2(12.0, 12.0), -0.23)


static func _hair(p: Vector2, center: Vector2, radius: Vector2, sweep: float) -> Vector3:
	var dome := (p - center) / radius
	# Curved planes through the crown and the long fringe. They bend the terminator
	# without treating the artist's dark pixels as engravings.
	var across_lock := dome.x + dome.y * sweep
	var ridge := sin(across_lock * 15.0 + dome.y * 2.6)
	var fringe := smoothstep(6.0, 12.0, p.y) * (1.0 - smoothstep(17.0, 21.0, p.y))
	var x := dome.x * 1.02 + ridge * lerpf(0.11, 0.36, fringe)
	var y := -dome.y * 1.15 + ridge * 0.10 + 0.12
	return Vector3(x, y, sqrt(maxf(0.17, 1.0 - dome.length_squared())) * 0.77)
