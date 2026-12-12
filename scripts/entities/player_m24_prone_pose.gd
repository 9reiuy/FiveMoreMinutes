extends RefCounted
## Animate the camera-facing copies of the existing body and hair art.
const RIG := preload("res://scripts/story/humanoid_spine.gd")
const LOWER_SECONDS := 0.26
const RISE_SECONDS := 0.22
const COLLAR_Y := 22.0
const HIP := Vector2(16.0, 8.0)
const HEAD_CENTER := Vector2(16.0, 12.0)
const EYE_CENTER := Vector2(16.0, 17.0)
const EYE_SHADE_RADIUS := Vector2(12.0, 8.0)
const BOOT_TOP := Vector2(2.5, 1.0)

var progress := 0.0
var _upper_crops: Dictionary[AtlasTexture, Array] = {}


func advance(held: bool, delta: float) -> void:
	var duration := LOWER_SECONDS if held else RISE_SECONDS
	progress = move_toward(progress, 1.0 if held else 0.0, delta / duration)


func extension() -> float:
	RIG.sample(&"prone", progress)
	return RIG.joint(&"gesture").x


func forward_extension(heading: Vector2) -> float:
	return extension() * smoothstep(0.72, 0.99, heading.y)


func weapon_drop() -> float:
	return 13.0 * smoothstep(0.0, 1.0, progress)


func apply_to(layer: Node2D, heading: Vector2) -> void:
	var upper := layer.get_node(^"BodyPivot") as Node2D
	var head := upper.get_node(^"Head") as Sprite2D
	var torso := upper.get_node(^"Body") as Sprite2D
	var source := head.texture as AtlasTexture
	if not head.visible or source == null:
		return

	var crops := _crops_for(source)
	var reach := extension()
	var bend := RIG.joint(&"gesture").y
	var turn := Vector2.UP.angle_to(heading) * reach
	var spine := Vector2.UP.rotated(turn)
	var side := Vector2.RIGHT.rotated(turn)
	var hip := head.position + Vector2(HIP.x, COLLAR_Y + HIP.y)
	hip = hip.lerp(Vector2(0.0, 14.0) - heading * 13.0, reach)
	hip.y += 4.0 * bend

	torso.texture = crops[1]
	torso.position = hip
	torso.rotation = turn
	torso.scale = Vector2(1.0, 1.0 + reach * (0.55 - 0.30 * absf(heading.y)))
	torso.position -= torso.transform.basis_xform(HIP)
	torso.z_index = -1
	torso.show()

	var collar := torso.transform * Vector2(HIP.x, 0.0)
	var head_offset := Vector2(0.0, HEAD_CENTER.y - COLLAR_Y)
	# Raise the head clear of the stock without deforming the original face.
	var sight_pose := heading * 8.5 + Vector2.UP * 6.0
	head_offset = head_offset.lerp(sight_pose, reach)
	head_offset.x += 7.5 * forward_extension(heading)
	head.texture = crops[0]
	head.position = collar + head_offset
	head.position -= head.transform.basis_xform(HEAD_CENTER)

	var hair_contact := smoothstep(0.30, 0.90, progress)
	if hair_contact > 0.0:
		for part in [^"Twintail0", ^"Twintail1"]:
			var strand := head.get_node_or_null(part) as Node2D
			if strand != null:
				_lay_twintail(strand, heading, hair_contact)

	var hip_in_layer := upper.transform * hip
	_place_boot(layer.get_node(^"LeftFoot"), hip_in_layer, spine, side, turn, reach, bend, -1.0)
	_place_boot(layer.get_node(^"RightFoot"), hip_in_layer, spine, side, turn, reach, bend, 1.0)


func _place_boot(boot: Sprite2D, hip: Vector2, spine: Vector2, side: Vector2,
		turn: float, reach: float, bend: float, heel_side: float) -> void:
	var top := boot.transform * BOOT_TOP
	var attachment := hip + side * (2.4 * heel_side) + spine * (0.9 + heel_side * 0.6)
	boot.rotation = turn + heel_side * (0.18 * reach + 0.45 * bend)
	boot.position = top.lerp(attachment, maxf(reach, bend * 0.68)) - boot.transform.basis_xform(BOOT_TOP)


func _lay_twintail(strand: Node2D, heading: Vector2, contact: float) -> void:
	var ribbon := strand.get_node_or_null(^"CurvedStrand") as Polygon2D
	if ribbon == null or ribbon.texture == null or not ribbon.visible:
		return
	var vertices := ribbon.polygon
	var last_row := floori(vertices.size() * 0.5) - 1
	if last_row < 1:
		return
	var length := float(ribbon.texture.get_height())
	var outside := -1.0 if strand.position.x < HEAD_CENTER.x else 1.0
	var flow := Vector2(outside * 0.72 - heading.x * 0.36, 0.08 - heading.y * 0.63).normalized()
	# The mirrored ribbon still uses source texture coordinates. Bend its
	# copied vertices in its own space so both anchors and draw order stay put.
	var trail := strand.transform.basis_xform_inv(flow)
	var root := (vertices[0] + vertices[1]) * 0.5
	var near_root := root + Vector2.DOWN * (length * 0.30)
	var tip := root + length * (Vector2.DOWN * 0.26 + trail * 0.82)
	tip.y = maxf(tip.y, root.y + length * 0.22)
	var near_tip := tip - trail * (length * 0.27)
	for row in range(1, last_row + 1):
		var index := row * 2
		var t := float(row) / float(last_row)
		var center := root.bezier_interpolate(near_root, near_tip, tip, t)
		var tangent := root.bezier_derivative(near_root, near_tip, tip, t).normalized()
		var edge := Vector2(tangent.y, -tangent.x) * (vertices[index].distance_to(vertices[index + 1]) * 0.5)
		vertices[index] = vertices[index].lerp(center - edge, contact)
		vertices[index + 1] = vertices[index + 1].lerp(center + edge, contact)
	ribbon.polygon = vertices


func _crops_for(source: AtlasTexture) -> Array:
	if not _upper_crops.has(source):
		# Overlap the collar by two source rows to keep the pixel pieces joined.
		var head := AtlasTexture.new()
		head.atlas = source.atlas
		head.region = Rect2(source.region.position, Vector2(source.region.size.x, COLLAR_Y + 2.0))
		var torso := AtlasTexture.new()
		torso.atlas = source.atlas
		torso.region = Rect2(source.region.position + Vector2(0.0, COLLAR_Y),
			Vector2(source.region.size.x, source.region.size.y - COLLAR_Y))
		_upper_crops[source] = [head, torso]
	return _upper_crops[source]
