extends Node3D

const ATLAS := preload("res://art/Dream/enemy/Manager.png")
const PIXEL_SHADOW := preload("res://scripts/dream/staged_sprite_shadow.gd")
const PIXEL_SIZE := 1.0 / 32.0
const WIPE_PERIOD := 2.72
const BLINK_PERIOD := 5.8

var _view := Node3D.new()
var _cup_pivot := Node3D.new()
var _body: Sprite3D
var _body_shadow: Sprite3D
var _wipe_hand: Sprite3D
var _faces: Array[AtlasTexture] = []
var _shadow_parts: Dictionary[Sprite3D, Sprite3D] = {}
var _elapsed := 0.0


func _ready() -> void:
	# Use the final camera angles after the dining room updates its framing.
	process_priority = 1
	_view.name = "View"
	add_child(_view)
	for row in 3:
		_faces.append(_atlas_region(Rect2(32, 32 * row, 32, 32)))
	_part(_view, "Boots", _atlas_region(Rect2(108, 44, 9, 9)), Vector3(1.5, 4.5, -0.24), true)
	_body = _part(_view, "Body", _faces[0], Vector3(0, 20, 0), true)
	_body_shadow = _shadow_parts[_body]

	_cup_pivot.name = "HeldCup"
	_view.add_child(_cup_pivot)
	_part(_cup_pivot, "Cup", _atlas_region(Rect2(107, 15, 7, 5)), Vector3(0, 0, 0.17))
	_part(_cup_pivot, "SupportHand", _atlas_region(Rect2(102, 79, 5, 4)), Vector3(-2.60, -2.02, 0))
	_wipe_hand = _part(_cup_pivot, "WipeHand", _atlas_region(Rect2(117, 79, 5, 4)), Vector3.ZERO)
	_process(0.0)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		var view_basis := camera.global_basis.orthonormalized()
		# The bar's local +Z faces the guests. Keep the gaze and the cup on that side.
		if view_basis.x.dot(global_basis.z) < 0.0:
			view_basis.x = -view_basis.x
		_view.global_basis = view_basis

	_elapsed += delta
	var phase := fposmod(_elapsed, WIPE_PERIOD)
	var raised := smoothstep(0.0, 0.29, phase) * (1.0 - smoothstep(2.25, WIPE_PERIOD, phase))
	var passes := clampf((phase - 0.23) / 1.49, 0.0, 1.0)
	var stroke := (1.0 - cos(passes * TAU * 2.0)) * 0.5
	var check_cup := smoothstep(1.72, 1.94, phase) * (1.0 - smoothstep(2.20, 2.51, phase))

	# Both hands share the cup pivot. The lower hand stays under the cup as the
	# other makes two passes across its rim, then the manager tips it to inspect.
	var cup_height := 9.85 + raised * 0.95 + check_cup * 0.65
	_cup_pivot.position = Vector3(4.35 + raised * 0.85, cup_height, 0.55) * PIXEL_SIZE
	_cup_pivot.rotation.z = sin(passes * TAU * 2.0) * 0.09 - check_cup * 0.17
	var wipe_x := -3.30 + stroke * 5.10 - check_cup * 0.40
	var wipe_y := 2.68 + stroke * 0.62 - (1.0 - raised) * 0.40
	_wipe_hand.position = Vector3(wipe_x, wipe_y, 0.36) * PIXEL_SIZE
	_body.position.x = (-0.28 * raised + 0.35 * check_cup) * PIXEL_SIZE

	var blink := fposmod(_elapsed + 2.2, BLINK_PERIOD)
	var face := _faces[0]
	if blink < 0.085:
		face = _faces[2]
	elif blink < 0.155 or blink > BLINK_PERIOD - 0.055 or check_cup > 0.8:
		face = _faces[1]
	if _body.texture != face:
		_body.texture = face
		_body_shadow.texture = face
	if camera != null:
		var upright := PIXEL_SHADOW.upright_basis(camera)
		if upright.x.dot(_view.global_basis.x) < 0.0:
			upright.x = -upright.x
		# Apply the current cup and limb poses in an upright plane planted at the feet.
		var to_shadow := Transform3D(upright, _view.global_position) * _view.global_transform.affine_inverse()
		for part: Sprite3D in _shadow_parts:
			var caster: Sprite3D = _shadow_parts[part]
			caster.global_transform = to_shadow * part.global_transform


func _atlas_region(region: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = ATLAS
	texture.region = region
	texture.filter_clip = true
	return texture


func _part(parent: Node3D, part_name: String, texture: AtlasTexture, pixels: Vector3, flipped := false) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.name = part_name
	sprite.texture = texture
	sprite.pixel_size = PIXEL_SIZE
	sprite.position = pixels * PIXEL_SIZE
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = true
	sprite.flip_h = flipped
	parent.add_child(sprite)
	_shadow_parts[sprite] = PIXEL_SHADOW.attach(sprite)
	return sprite
