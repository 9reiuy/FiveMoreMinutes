extends Node3D
## Seated Protagonist 2, assembled from the same parts as the walking actor.
const ATLAS := preload("res://scripts/data/player_character_atlas.gd")
const ART := preload("res://art/Dream/dream_chr2_32x32.png")
const CABIN_SHADER := preload("res://shaders/dream3d/taxi_seated_driver.gdshader")
const EXPRESSIONS := preload("res://scripts/entities/player_expression_effect.gd")
const FX_3D := preload("res://scripts/story/world_expression_fx_3d.gd")
const PIXEL_SIZE := 1.0 / 32.0
const BREATH := preload("res://scripts/story/humanoid_breath.gd")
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
var seat_hip := HIP
var _body_sway := Vector2.ZERO
var _pedal_press := Vector2.ZERO
var _hair_sway := 0.0
var _blink_clock := 0.0
var _breath_clock := 0.0
var _facing := -1
var _body: Node3D
var _faces: Array[Array] = []
var _speech_faces := {}
var _expr_faces: Array[Texture2D] = []
var _fx: FX_3D
var _expr_row := -1
var _expr_bounce := 0.0
var _speech_elapsed := -1.0
var _tail_parts: Array[Array] = []
var _tail_textures := {}
var _strands: Array[Sprite3D] = []
var _boots_front: Array[Texture2D] = []
var _boots_back: Array[Texture2D] = []
var _cabin_material: ShaderMaterial


func _ready() -> void:
	for facing in 8:
		_faces.append(ATLAS.frames(facing, ART))
		_speech_faces[facing] = ATLAS.texture(ATLAS.speech_region(facing), ART)
		var parts := ATLAS.twintail_parts(facing)
		_tail_parts.append(parts)
		for part in parts:
			if not _tail_textures.has(part.region):
				_tail_textures[part.region] = ATLAS.texture(part.region, ART)
	for expr_row in EXPRESSIONS.TWINTAIL_EFFECT_ROWS.size():
		_expr_faces.append(EXPRESSIONS.face_texture_for(expr_row, true, ART))
	_body = Node3D.new()
	_body.name = "SeatedBody"
	add_child(_body)
	torso = _make_part(_body, "Torso")
	torso.position = Vector3.UP * (HIP_PIXEL.y - 16.0) * PIXEL_SIZE
	_fx = FX_3D.new()
	_fx.name = "DriverExpressionFX"
	_body.add_child(_fx)
	_fx.configure(Vector3(0.0, (HIP_PIXEL.y - 16.5) * PIXEL_SIZE, 0.095), 0.78, 8, 1)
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
	_breath_clock = 0.0
	_expr_row = -1
	_expr_bounce = 0.0
	_speech_elapsed = -1.0
	if _fx != null:
		_fx.stop_effect()
	present(camera, 0.0, 0.0, Vector2.ZERO, Vector2.ZERO)
	reset_physics_interpolation()


func apply_story_expression(expr_key: Variant, fx_key: Variant = null, loop: bool = true) -> void:
	var next_row := EXPRESSIONS.resolve_row(expr_key if expr_key != null else &"neutral", true)
	if next_row != _expr_row and next_row >= 0:
		_expr_bounce = 1.0
	_expr_row = next_row
	if _fx != null:
		var fx_to_play: Variant = fx_key
		if fx_to_play == null:
			fx_to_play = EXPRESSIONS.TWINTAIL_EFFECT_ROWS[_expr_row] if _expr_row >= 0 else -1
		_fx.play_effect(fx_to_play, loop)


func set_dialogue_speech_time(elapsed: float) -> void:
	_speech_elapsed = elapsed


func get_expression_state() -> Dictionary:
	return {
		"expr_row": _expr_row,
		"fx_row": _fx.fx_row if _fx != null else -1,
		"fx_visible": _fx != null and _fx.visible,
		"speaking": _speech_elapsed >= 0.0,
	}


func configure_story_seat(hips: Vector3) -> void:
	seat_hip = hips
	# Register the comic effect to the torso so it sits by the outer temple in the front shot.
	_fx.set_anchor_base(torso.position + Vector3(-0.075, 0.065, 0.240))


func constrain_to_cabin(cabin_from_world: Transform3D) -> void:
	if _cabin_material == null:
		_cabin_material = ShaderMaterial.new()
		_cabin_material.shader = CABIN_SHADER
		_cabin_material.set_shader_parameter(&"player_atlas", ART)
		_cabin_material.set_shader_parameter(&"taxi_cabin_clip_enabled", true)
		torso.material_override = _cabin_material
		for strand in _strands:
			strand.material_override = _cabin_material
	_cabin_material.set_shader_parameter(&"taxi_cabin_from_world", cabin_from_world)


func present(camera: Camera3D, delta: float, steering: float, vehicle_motion: Vector2, pedals: Vector2) -> void:
	# X is lateral travel, Y is signed acceleration. Pedal input only poses the boots.
	wheel_turn = lerpf(wheel_turn, steering * 0.76, 1.0 - exp(-13.0 * delta))
	_body_sway = _body_sway.lerp(vehicle_motion, 1.0 - exp(-8.0 * delta))
	_pedal_press = _pedal_press.lerp(pedals, 1.0 - exp(-15.0 * delta))
	_blink_clock = fposmod(_blink_clock + delta, 3.8)
	_breath_clock = fmod(_breath_clock + delta, BREATH.PERIOD)
	var view := camera.global_basis.orthonormalized()
	var gaze := global_basis * Vector3(sin(wheel_turn * 0.32), 0.0, cos(wheel_turn * 0.32))
	var toward_camera := camera.global_position - global_position
	toward_camera.y = 0.0
	var direction := Vector2(gaze.dot(view.x), gaze.dot(toward_camera.normalized()))
	if _expr_row >= 0:
		_set_facing(ATLAS.Facing.DOWN)
	elif direction.length_squared() > 0.001:
		_set_facing(ATLAS.art_facing(ATLAS.facing(direction), true))
	elif _facing < 0:
		_set_facing(ATLAS.Facing.DOWN)
	var face: Texture2D
	if _expr_row >= 0 and _expr_row < _expr_faces.size():
		face = _expr_faces[_expr_row]
	elif _speech_elapsed >= 0.0:
		var mouth_open := floori(_speech_elapsed / 0.12) % 2 == 0
		face = _speech_faces.get(_facing, _faces[_facing][0]) if mouth_open else _faces[_facing][0]
	else:
		var cels := _faces[_facing]
		var blink := 2 if _blink_clock > 3.69 else 0
		face = cels[mini(blink, cels.size() - 1)]
	if torso.texture != face:
		torso.texture = face

	_expr_bounce = maxf(0.0, _expr_bounce - delta * 4.5)
	var pop_y := sin(_expr_bounce * PI) * 0.026
	var talk_y := absf(sin(_speech_elapsed * 16.0)) * 0.009 if _speech_elapsed >= 0.0 else 0.0
	var expr_tilt := 0.0
	match _expr_row:
		EXPRESSIONS.TwintailExpression.HAPPY, EXPRESSIONS.TwintailExpression.SPARKLE:
			expr_tilt = 0.05 * sin(_blink_clock * 5.0)
		EXPRESSIONS.TwintailExpression.SHOCKED:
			expr_tilt = -0.07 * _expr_bounce
		EXPRESSIONS.TwintailExpression.ANGRY, EXPRESSIONS.TwintailExpression.FIERCE:
			expr_tilt = 0.045
		EXPRESSIONS.TwintailExpression.TEARY, EXPRESSIONS.TwintailExpression.SPEECHLESS:
			expr_tilt = -0.04
	_body.position = seat_hip + Vector3(-0.052 * _body_sway.x, pop_y + talk_y, -0.058 * _body_sway.y)
	var lean := -0.09 * _body_sway.x - 0.027 * wheel_turn + 0.09 * _body_sway.y * signf(direction.x) + expr_tilt
	var torso_axes := view * Basis(Vector3.BACK, lean)
	torso_axes.y *= 1.0 + 0.8 * BREATH.sample(_breath_clock) / BREATH.CHEST_HEIGHT
	_body.global_basis = torso_axes
	_hair_sway = lerpf(_hair_sway, -lean * 1.18, 1.0 - exp(-4.4 * delta))
	var wheel := Basis(WHEEL_NORMAL, wheel_turn)
	for index in 2:
		var side := -1.0 if index == 0 else 1.0
		var grip := Vector3.RIGHT * 0.138 * side + WHEEL_UP * 0.056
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
