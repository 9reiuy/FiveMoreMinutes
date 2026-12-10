class_name SheetActor3D
extends Node3D
## 32px/m 3D pixel-art character presenter for authored 160x96 multi-part sheets
## (Tourist.png and Employee_men_32x32.png), supporting both seated taxi cabin
## rendering (with cabin-clip shader) and standing/walking/waving floor poses.

enum SheetKind { TOURIST, EMPLOYEE_MEN }
enum Eyes { AUTO = -1, OPEN, HALF, CLOSED }

const TOURIST_TEX: Texture2D = preload("res://art/Dream/enemy/Tourist.png")
const EMPLOYEE_TEX: Texture2D = preload("res://art/Dream/enemy/Employee_men_32x32.png")
const CABIN_SHADER: Shader = preload("res://shaders/dream3d/taxi_seated_driver.gdshader")
const PIXEL_SHADOW := preload("res://scripts/dream/staged_sprite_shadow.gd")
const BREATH := preload("res://scripts/story/humanoid_breath.gd")

const PIXEL_SIZE := 1.0 / 32.0
# Match taxi_driver.gd HIP_PIXEL so seated passengers align eye-to-eye with P2.
const SEATED_HIP_Y := 28.0
const SEATED_TORSO_Y := (SEATED_HIP_Y - 16.0) * PIXEL_SIZE
const STAND_TORSO_Y := 19.5 * PIXEL_SIZE
const STAND_FOOT_Y := 4.5 * PIXEL_SIZE
const STAND_HIP_Y := 7.5 * PIXEL_SIZE
const MIN_FOOT_HALF_SPAN := 2.25 * PIXEL_SIZE
const STAND_HAND_Y := 11.5 * PIXEL_SIZE

const SHEET_DEFS := {
	SheetKind.TOURIST: {
		"tex": TOURIST_TEX,
		"front": [Rect2(32, 0, 32, 32), Rect2(32, 32, 32, 32), Rect2(32, 64, 32, 32)],
		"back": Rect2(64, 0, 32, 32),
		"foot_l": Rect2(108, 44, 4, 9),
		"foot_r": Rect2(113, 44, 4, 9),
		"hand_l": Rect2(102, 79, 5, 4),
		"hand_r": Rect2(117, 79, 5, 4),
		"hand_x": 8.5,
		"foot_x": 2.5,
		"torso_y_stand": 19.5,
	},
	SheetKind.EMPLOYEE_MEN: {
		"tex": EMPLOYEE_TEX,
		"front": [Rect2(32, 0, 32, 32), Rect2(32, 32, 32, 32), Rect2(32, 64, 32, 32)],
		"back": Rect2(64, 32, 32, 32),
		"foot_l": Rect2(108, 12, 4, 9),
		"foot_r": Rect2(113, 12, 4, 9),
		"hand_l": Rect2(134, 15, 5, 4),
		"hand_r": Rect2(149, 15, 5, 4),
		"hand_x": 9.0,
		"foot_x": 2.5,
		# Waist centres across the front and rear torso cells, measured from the sprite centre.
		"stand_hip_x_px": Vector2(-0.5, 1.5),
		"torso_y_stand": 19.5,
	},
}

@export var sheet_kind: int = SheetKind.EMPLOYEE_MEN
@export var face_right := false
@export var face_away := false
@export var eyes: int = Eyes.AUTO
@export var externally_driven := false
@export var pixel_shadow_enabled := true

var card: Node3D
var torso: Sprite3D
var left_foot: Sprite3D
var right_foot: Sprite3D
var left_hand: Sprite3D
var right_hand: Sprite3D
var action: StringName = &"stand"
var seated := false
var walk_speed_scale := 1.0

var _built_kind := -1
var _sheet_tex: Texture2D
var _front_frames: Array[AtlasTexture] = []
var _back_frame: AtlasTexture
var _floor_mat: StandardMaterial3D
var _cabin_mat: ShaderMaterial
var _cabin_clip_enabled := false
var _shadow_casters: Array[Sprite3D] = []
var _clock := 0.0
var _action_time := 0.0
var _walk_phase := 0.0
var _walk_blend := 0.0
var _hand_x := 9.0
var _foot_x := 2.5
var _stand_hip_x_px := Vector2.ZERO
var _stand_torso_y := STAND_TORSO_Y
var _resting_roll := 0.0


func _ready() -> void:
	card = Node3D.new()
	card.name = "Body"
	add_child(card)
	torso = _make_sprite("Torso", 0)
	left_foot = _make_sprite("LeftFoot", -1)
	right_foot = _make_sprite("RightFoot", -1)
	left_hand = _make_sprite("LeftHand", 1)
	right_hand = _make_sprite("RightHand", 1)
	if pixel_shadow_enabled:
		for s: Sprite3D in [torso, left_foot, right_foot, left_hand, right_hand]:
			var caster := PIXEL_SHADOW.attach(s)
			_shadow_casters.append(caster)
	set_sheet(sheet_kind)
	set_process(not externally_driven)
	_apply_pose(0.0)


func _process(delta: float) -> void:
	advance(delta)
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		align_to_camera(cam)


func _make_sprite(label: String, z_layer: int) -> Sprite3D:
	var s := Sprite3D.new()
	s.name = label
	s.pixel_size = PIXEL_SIZE
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = true
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.position.z = float(z_layer) * 0.004
	card.add_child(s)
	return s


func _atlas(tex: Texture2D, rect: Rect2) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = rect
	return at


func set_sheet(kind: int) -> void:
	sheet_kind = kind
	if not is_instance_valid(torso):
		return
	if _built_kind == kind:
		return
	_built_kind = kind
	var def: Dictionary = SHEET_DEFS.get(kind, SHEET_DEFS[SheetKind.EMPLOYEE_MEN])
	_sheet_tex = def["tex"] as Texture2D
	_hand_x = float(def.get("hand_x", 9.0))
	_foot_x = float(def.get("foot_x", 2.5))
	_stand_hip_x_px = def.get("stand_hip_x_px", Vector2.ZERO)
	_stand_torso_y = float(def.get("torso_y_stand", STAND_TORSO_Y / PIXEL_SIZE)) * PIXEL_SIZE
	_front_frames.clear()
	for r: Rect2 in def["front"]:
		_front_frames.append(_atlas(_sheet_tex, r))
	_back_frame = _atlas(_sheet_tex, def["back"])
	left_foot.texture = _atlas(_sheet_tex, def["foot_l"])
	right_foot.texture = _atlas(_sheet_tex, def["foot_r"])
	left_hand.texture = _atlas(_sheet_tex, def["hand_l"])
	right_hand.texture = _atlas(_sheet_tex, def["hand_r"])
	torso.texture = _front_frames[0]
	for idx in range(_shadow_casters.size()):
		var src: Sprite3D = [torso, left_foot, right_foot, left_hand, right_hand][idx]
		_shadow_casters[idx].texture = src.texture
	if _cabin_mat != null:
		_cabin_mat.set_shader_parameter(&"player_atlas", _sheet_tex)
	_ensure_floor_material()
	if not _cabin_clip_enabled:
		for s: Sprite3D in [torso, left_foot, right_foot, left_hand, right_hand]:
			s.material_override = _floor_mat
	_apply_pose(0.0)


func _ensure_floor_material() -> void:
	if _floor_mat == null:
		_floor_mat = StandardMaterial3D.new()
		_floor_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_floor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_floor_mat.alpha_scissor_threshold = 0.5
		_floor_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_floor_mat.roughness = 0.94
		_floor_mat.metallic = 0.0
		_floor_mat.emission_enabled = true
		_floor_mat.emission_energy_multiplier = 0.24
	_floor_mat.albedo_texture = _sheet_tex
	_floor_mat.emission_texture = _sheet_tex


func set_cabin_clip_enabled(enabled: bool) -> void:
	_cabin_clip_enabled = enabled
	if not is_instance_valid(torso):
		return
	if enabled:
		if _cabin_mat == null:
			_cabin_mat = ShaderMaterial.new()
			_cabin_mat.shader = CABIN_SHADER
		_cabin_mat.set_shader_parameter(&"player_atlas", _sheet_tex)
		_cabin_mat.set_shader_parameter(&"taxi_cabin_clip_enabled", true)
		for s: Sprite3D in [torso, left_foot, right_foot, left_hand, right_hand]:
			s.material_override = _cabin_mat
	else:
		_ensure_floor_material()
		for s: Sprite3D in [torso, left_foot, right_foot, left_hand, right_hand]:
			s.material_override = _floor_mat


func constrain_to_cabin(cabin_from_world: Transform3D) -> void:
	if not _cabin_clip_enabled:
		set_cabin_clip_enabled(true)
	if _cabin_mat != null:
		_cabin_mat.set_shader_parameter(&"taxi_cabin_from_world", cabin_from_world)


func set_shadow_visible(vis: bool) -> void:
	for caster in _shadow_casters:
		if is_instance_valid(caster):
			caster.visible = vis


func reset_pose() -> void:
	_clock = 0.0
	_action_time = 0.0
	_walk_phase = 0.0
	_walk_blend = 0.0
	walk_speed_scale = 1.0
	_resting_roll = 0.0
	action = &"stand"
	seated = false
	_apply_pose(0.0)


func play(clip: StringName) -> bool:
	var normalized := clip
	if normalized == &"RESET":
		reset_pose()
		return true
	if action != normalized:
		action = normalized
		_action_time = 0.0
	seated = (action == &"sit" or action == &"sit_down")
	_resting_roll = (-1.48 if not face_right else 1.48) if action == &"rest" else 0.0
	set_shadow_visible(pixel_shadow_enabled and not seated and action != &"rest")
	_apply_pose(0.0)
	return true


func advance(delta: float) -> void:
	_clock += delta
	_action_time += delta
	var moving := (action == &"walk" or action == &"run")
	if moving:
		var spd := clampf(walk_speed_scale, 0.0, 1.5)
		var rate := (11.5 if action == &"run" else 8.8) * maxf(0.25, spd)
		_walk_phase += delta * rate
		_walk_blend = move_toward(_walk_blend, clampf(spd, 0.0, 1.0), delta * 10.0)
	else:
		_walk_blend = move_toward(_walk_blend, 0.0, delta * 11.0)
		if _walk_blend <= 0.001:
			_walk_phase = 0.0
	_apply_pose(delta)


func align_to_camera(camera: Camera3D) -> void:
	if not is_instance_valid(card) or not is_instance_valid(camera):
		return
	var view := camera.global_basis.orthonormalized()
	if absf(_resting_roll) > 0.001:
		card.global_basis = view * Basis(Vector3.BACK, _resting_roll)
		card.position = Vector3(0.0, 0.16, 0.0)
	else:
		card.global_basis = view
		card.position = Vector3.ZERO
	if not seated and action != &"rest" and pixel_shadow_enabled:
		var up_basis := PIXEL_SHADOW.upright_basis(camera)
		for caster in _shadow_casters:
			if is_instance_valid(caster) and caster.visible:
				caster.global_basis = up_basis


func _resolve_eye_frame() -> int:
	if action == &"rest":
		return Eyes.CLOSED
	if eyes >= Eyes.OPEN and eyes <= Eyes.CLOSED:
		return eyes
	var cycle := fposmod(_clock, 4.1)
	if cycle > 4.02:
		return Eyes.HALF
	if cycle > 3.94:
		return Eyes.CLOSED
	if cycle > 3.88:
		return Eyes.HALF
	return Eyes.OPEN


func _apply_pose(_delta: float) -> void:
	if not is_instance_valid(torso) or _front_frames.is_empty():
		return
	var flip := face_right and not face_away
	var tex: Texture2D = _back_frame if face_away else _front_frames[_resolve_eye_frame()]
	if torso.texture != tex:
		torso.texture = tex
		if not _shadow_casters.is_empty() and is_instance_valid(_shadow_casters[0]):
			_shadow_casters[0].texture = tex
	torso.flip_h = flip
	left_foot.flip_h = flip
	right_foot.flip_h = flip
	left_hand.flip_h = flip
	right_hand.flip_h = flip
	for idx in range(_shadow_casters.size()):
		if is_instance_valid(_shadow_casters[idx]):
			_shadow_casters[idx].flip_h = flip

	var breath := (BREATH.sample(_clock + 0.61 * sheet_kind) - 0.5) * 1.05 * PIXEL_SIZE
	var hand_z := -0.005 if face_away else 0.006
	var foot_z := -0.004
	left_foot.rotation.z = 0.0
	right_foot.rotation.z = 0.0

	if seated:
		# Seated inside cab: torso anchored on hip, legs tucked down, hands resting in lap.
		torso.position = Vector3(0.0, SEATED_TORSO_Y + breath, 0.0)
		torso.rotation.z = 0.0
		left_foot.position = Vector3(-_foot_x * PIXEL_SIZE, -2.5 * PIXEL_SIZE, foot_z)
		right_foot.position = Vector3(_foot_x * PIXEL_SIZE, -2.5 * PIXEL_SIZE, foot_z)
		left_hand.position = Vector3(-(_hand_x - 2.0) * PIXEL_SIZE, 3.8 * PIXEL_SIZE + breath, hand_z)
		right_hand.position = Vector3((_hand_x - 2.0) * PIXEL_SIZE, 3.8 * PIXEL_SIZE + breath, hand_z)
		return

	if action == &"rest":
		# Fallen Employee_men_32x32 resting pose (eyes closed, still, sprawled hands & legs).
		torso.position = Vector3(0.0, 4.5 * PIXEL_SIZE, 0.0)
		torso.rotation.z = 0.06
		left_foot.position = Vector3(-(_foot_x + 1.8) * PIXEL_SIZE, -10.0 * PIXEL_SIZE, foot_z)
		right_foot.position = Vector3((_foot_x + 2.2) * PIXEL_SIZE, -9.2 * PIXEL_SIZE, foot_z)
		left_foot.rotation.z = -0.32
		right_foot.rotation.z = 0.44
		left_hand.position = Vector3(-(_hand_x + 2.5) * PIXEL_SIZE, -1.5 * PIXEL_SIZE, hand_z)
		right_hand.position = Vector3((_hand_x + 1.8) * PIXEL_SIZE, 2.2 * PIXEL_SIZE, hand_z)
		return

	# Standing / walking / waving / flinching on floor (feet soles at y = 0).
	var stride := sin(_walk_phase) * _walk_blend
	var bob := lerpf(breath, absf(stride) * 1.15 * PIXEL_SIZE, _walk_blend)
	var l_lift := maxf(0.0, stride) * 2.4 * PIXEL_SIZE
	var r_lift := maxf(0.0, -stride) * 2.4 * PIXEL_SIZE
	var swing_x := stride * 1.4 * PIXEL_SIZE

	var torso_tilt := 0.0
	var lh_pos := Vector3(-_hand_x * PIXEL_SIZE + swing_x, STAND_HAND_Y + bob * 0.7 - stride * 0.9 * PIXEL_SIZE, hand_z)
	var rh_pos := Vector3(_hand_x * PIXEL_SIZE - swing_x, STAND_HAND_Y + bob * 0.7 + stride * 0.9 * PIXEL_SIZE, hand_z)

	if action == &"wave":
		var wave_osc := sin(_action_time * 9.5)
		torso_tilt = -0.04 * wave_osc
		var side := 1.0 if not flip else -1.0
		if side > 0.0:
			rh_pos = Vector3((_hand_x + 1.2 + wave_osc * 1.2) * PIXEL_SIZE, (19.5 + wave_osc * 2.2) * PIXEL_SIZE, hand_z)
		else:
			lh_pos = Vector3((-_hand_x - 1.2 - wave_osc * 1.2) * PIXEL_SIZE, (19.5 + wave_osc * 2.2) * PIXEL_SIZE, hand_z)
	elif action == &"flinch":
		var recoil := exp(-_action_time * 3.0)
		torso_tilt = (0.14 if not flip else -0.14) * recoil
		lh_pos = Vector3(-(_hand_x + 1.8) * PIXEL_SIZE, (16.5 + recoil * 3.0) * PIXEL_SIZE, hand_z)
		rh_pos = Vector3((_hand_x + 1.8) * PIXEL_SIZE, (16.5 + recoil * 3.0) * PIXEL_SIZE, hand_z)

	# Each facing aligns its waist over the same planted feet. Rotate about that
	# joint so the jacket stays attached during the wave and recoil.
	var mirror := -1.0 if flip else 1.0
	var hip_x_px := _stand_hip_x_px.y if face_away else _stand_hip_x_px.x
	var torso_hip := Vector2(hip_x_px * PIXEL_SIZE * mirror, STAND_HIP_Y - _stand_torso_y)
	var torso_origin := Vector2(0.0, STAND_HIP_Y + bob) - torso_hip.rotated(torso_tilt)
	torso.position = Vector3(torso_origin.x, torso_origin.y, 0.0)
	torso.rotation.z = torso_tilt
	var half_span := maxf(MIN_FOOT_HALF_SPAN, _foot_x * PIXEL_SIZE + swing_x * 0.6)
	left_foot.position = Vector3(-half_span * mirror, STAND_FOOT_Y + l_lift, foot_z)
	right_foot.position = Vector3(half_span * mirror, STAND_FOOT_Y + r_lift, foot_z)
	left_hand.position = lh_pos
	right_hand.position = rh_pos
