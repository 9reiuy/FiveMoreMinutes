extends Node3D
## Seated Protagonist 2, assembled from the same parts as the walking actor.
const ATLAS := preload("res://scripts/data/player_character_atlas.gd")
const ART := preload("res://art/Dream/dream_chr2_32x32.png")
const PIXEL_SIZE := 1.0 / 32.0
const HIP_PIXEL := Vector2(16.0, 28.0)
# The full-size upper sprite sits lower and inboard of the seat marker so the
# rear chase view keeps its head and outer ponytail inside the sloping cabin.
const HIP := Vector3(0.2004, -0.218, -0.028)
# Hands and feet remain registered to the centered rescue cab's controls.
const WHEEL_CENTER := Vector3(0.3204, 0.1044, 0.39816)
const WHEEL_NORMAL := Vector3(0.0, 0.493013, -0.870022)
const WHEEL_UP := Vector3(0.0, 0.870022, 0.493013)
const PEDAL_HEELS: Array[Vector3] = [Vector3(0.2405, -0.397, 0.264), Vector3(0.4003, -0.397, 0.264)]

var torso: Sprite3D
var hands: Array[Sprite3D] = []
var feet: Array[Sprite3D] = []
var twintails: Array[Node3D] = []
var wheel_turn := 0.0
var _body_sway := Vector2.ZERO
var _pedal_press := Vector2.ZERO
var _hair_sway := 0.0
var _blink_clock := 0.0
var _facing := -1
var _body: Node3D
var _faces: Array[Array] = []
var _tail_parts: Array[Array] = []
var _tail_textures := {}
var _strands: Array[Sprite3D] = []
var _boots_front: Array[Texture2D] = []
var _boots_back: Array[Texture2D] = []


func _ready() -> void:
	for facing in 8:
		_faces.append(ATLAS.frames(facing, ART))
		var parts := ATLAS.twintail_parts(facing)
		_tail_parts.append(parts)
		for part in parts:
			if not _tail_textures.has(part.region):
				_tail_textures[part.region] = ATLAS.texture(part.region, ART)
	_body = Node3D.new()
	_body.name = "SeatedBody"
	add_child(_body)
	torso = _make_part(_body, "Torso")
	torso.position = Vector3.UP * (HIP_PIXEL.y - 16.0) * PIXEL_SIZE
	for index in 2:
		var pivot := Node3D.new()
		pivot.name = "Twintail%d" % index
		_body.add_child(pivot)
		twintails.append(pivot)
		_strands.append(_make_part(pivot, "Strand"))
		var hand := _make_part(self, "WheelHand%d" % index)
		hand.texture = ATLAS.texture(ATLAS.LEFT_HAND_REGION if index == 0 else ATLAS.RIGHT_HAND_REGION, ART)
		hands.append(hand)
		feet.append(_make_part(self, "PedalFoot%d" % index))
		_boots_front.append(ATLAS.texture(ATLAS.foot_region(false, index == 0, true), ART))
		_boots_back.append(ATLAS.texture(ATLAS.foot_region(true, index == 0, true), ART))
	var cabin_light := OmniLight3D.new()
	cabin_light.name = "CabinCeilingLight"
	cabin_light.position = Vector3(0.10, 0.48, 0.16)
	cabin_light.light_color = Color("ffd9b9")
	cabin_light.light_energy = 0.59
	cabin_light.omni_range = 0.92
	cabin_light.light_volumetric_fog_energy = 0.0
	add_child(cabin_light)


func _make_part(parent: Node3D, label: String) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.name = label
	sprite.pixel_size = PIXEL_SIZE
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.shaded = true
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sprite)
	return sprite


func reset_pose(camera: Camera3D) -> void:
	wheel_turn = 0.0
	_body_sway = Vector2.ZERO
	_pedal_press = Vector2.ZERO
	_hair_sway = 0.0
	_blink_clock = 0.0
	present(camera, 0.0, 0.0, Vector2.ZERO, Vector2.ZERO)
	reset_physics_interpolation()


func present(camera: Camera3D, delta: float, steering: float, vehicle_motion: Vector2, pedals: Vector2) -> void:
	# X is lateral travel, Y is signed acceleration. Pedal input only poses the boots.
	wheel_turn = lerpf(wheel_turn, steering * 0.76, 1.0 - exp(-13.0 * delta))
	_body_sway = _body_sway.lerp(vehicle_motion, 1.0 - exp(-8.0 * delta))
	_pedal_press = _pedal_press.lerp(pedals, 1.0 - exp(-15.0 * delta))
	_blink_clock = fposmod(_blink_clock + delta, 3.8)
	var view := camera.global_basis.orthonormalized()
	var gaze := global_basis * Vector3(sin(wheel_turn * 0.32), 0.0, cos(wheel_turn * 0.32))
	var toward_camera := camera.global_position - global_position
	toward_camera.y = 0.0
	var direction := Vector2(gaze.dot(view.x), gaze.dot(toward_camera.normalized()))
	if direction.length_squared() > 0.001:
		_set_facing(ATLAS.art_facing(ATLAS.facing(direction), true))
	elif _facing < 0:
		_set_facing(ATLAS.Facing.DOWN)
	var cels := _faces[_facing]
	var blink := 2 if _blink_clock > 3.69 else 0
	var face: Texture2D = cels[mini(blink, cels.size() - 1)]
	if torso.texture != face:
		torso.texture = face

	_body.position = HIP + Vector3(-0.052 * _body_sway.x, 0.0, -0.058 * _body_sway.y)
	var lean := -0.09 * _body_sway.x - 0.027 * wheel_turn + 0.09 * _body_sway.y * signf(direction.x)
	_body.global_basis = view * Basis(Vector3.BACK, lean)
	_hair_sway = lerpf(_hair_sway, -lean * 1.18, 1.0 - exp(-4.4 * delta))
	var wheel := Basis(WHEEL_NORMAL, wheel_turn)
	for index in 2:
		var side := -1.0 if index == 0 else 1.0
		var grip := Vector3.RIGHT * (0.138 * side) + WHEEL_UP * 0.056
		hands[index].position = WHEEL_CENTER + wheel * grip + WHEEL_NORMAL * 0.029
		hands[index].global_basis = view * Basis(Vector3.BACK, wheel_turn * 0.44 + side * 0.18)
		feet[index].position = PEDAL_HEELS[index] + Vector3(0.0, 0.045, 0.108) * _pedal_press[index]
		feet[index].global_basis = view * Basis(Vector3.BACK, side * 0.24 - 0.19 * _pedal_press[index])
		twintails[index].rotation.z = _hair_sway * (1.0 + 0.15 * side)


func _set_facing(facing: int) -> void:
	if _facing == facing:
		return
	_facing = facing
	var boots := _boots_back if ATLAS.is_back(facing) else _boots_front
	for index in 2:
		feet[index].texture = boots[index]
		var part: Dictionary = _tail_parts[facing][index]
		var tail := _strands[index]
		var size: Vector2 = part.region.size
		var top_left: Vector2 = part.offset - HIP_PIXEL
		tail.texture = _tail_textures[part.region]
		tail.position = Vector3.DOWN * size.y * 0.5 * PIXEL_SIZE
		tail.flip_h = part.mirrored
		twintails[index].position = Vector3(top_left.x + size.x * 0.5, -top_left.y, 0.34 * part.layer) * PIXEL_SIZE
