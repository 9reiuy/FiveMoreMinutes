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
const GAIT := preload("res://scripts/story/pixel_actor_gait.gd")
const RIG := preload("res://scripts/story/humanoid_spine.gd")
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
var _stride_origin := Vector3.ZERO
var _stride_lateral := 0.0
var _seat_rate := 1.0
var _seat_weight := 0.0
var _hand_x := 9.0
var _foot_x := 2.5
var _stand_hip_x_px := Vector2.ZERO
var _stand_torso_y := STAND_TORSO_Y
var _support_offset := Vector2.ZERO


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
	_seat_rate = 1.0
	_seat_weight = 0.0
	walk_speed_scale = 1.0
	action = &"stand"
	seated = false
	_apply_pose(0.0)


func play(clip: StringName, seat_seconds := 0.0) -> bool:
	var normalized := clip
	if normalized == &"RESET":
		reset_pose()
		return true
	if not RIG.has_animation(normalized):
		return false
	if action != normalized:
		var previous := action
		action = normalized
		if action in [&"walk", &"run"]:
			_stride_origin = global_position
		_action_time = 0.0
		if normalized == &"stand_up" and previous == &"sit_down":
			_action_time = (1.0-_seat_weight) * RIG.duration(normalized)
		if normalized == &"sit_down" and previous == &"stand_up":
			_action_time = _seat_weight * RIG.duration(normalized)
	seated = action in [&"sit", &"sit_down", &"stand_up", &"bench_doze"]
	_seat_rate = RIG.duration(action) / seat_seconds if seat_seconds > 0 and action in [&"sit_down", &"stand_up"] else 1.0
	set_shadow_visible(pixel_shadow_enabled and not seated and action != &"rest")
	_apply_pose(0.0)
	return true


func advance(delta: float) -> void:
	_clock += delta
	_action_time += delta * _seat_rate
	if action in [&"walk", &"run"]:
		# The path tween already includes acceleration and settling at the door.
		var travel := global_position - _stride_origin
		_stride_origin = global_position
		var stride := GAIT.route_distance(action == &"run")
		var changing_height := not is_zero_approx(travel.y)
		travel.y = 0.0
		if not travel.is_zero_approx():
			_stride_lateral = GAIT.horizontal_travel(self, travel)
		var walked := travel.length() / PIXEL_SIZE
		# The arc from the cab sill to the floor is one weight transfer.
		# Its horizontal displacement is not a series of steps in midair.
		if changing_height and action == &"walk":
			walked = minf(walked, GAIT.PLANTED_WALK_SPEED * delta)
		_walk_phase = fposmod(_walk_phase + walked / stride, 1.0)
	if action == &"sit_down" and _action_time >= RIG.duration(action):
		play(&"sit")
		return
	elif action == &"stand_up" and _action_time >= RIG.duration(action):
		play(&"stand")
		return
	_apply_pose(delta)


func align_to_camera(camera: Camera3D) -> void:
	if not is_instance_valid(card) or not is_instance_valid(camera):
		return
	var view := camera.global_basis.orthonormalized()
	card.global_transform = Transform3D(view, global_position + view * Vector3(_support_offset.x, _support_offset.y, 0.0) * PIXEL_SIZE)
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
	var elapsed := fposmod(_clock, 4.1) - (4.1 - RIG.duration(&"blink"))
	return RIG.face_cell(&"blink", elapsed) if elapsed >= 0 else Eyes.OPEN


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

	var looped := action in [&"walk",&"run",&"wait",&"idle",&"bench_doze",&"shiver",&"ride"]
	var time := RIG.local_time(action, _action_time, looped)
	if action in [&"walk", &"run"]:
		time = GAIT.stride_phase(_walk_phase, action == &"run") * RIG.duration(action)
	RIG.sample(action,time)
	var pelvis := RIG.socket(&"hips")
	var chest := RIG.socket(&"chest")
	var left := RIG.socket(&"hand_l")
	var right := RIG.socket(&"hand_r")
	var shoe_l := RIG.socket(&"foot_l")
	var shoe_r := RIG.socket(&"foot_r")
	_seat_weight = float(seated)
	if action == &"sit_down": _seat_weight = time/RIG.duration(action)
	elif action == &"stand_up": _seat_weight = 1.0-time/RIG.duration(action)
	var sign_x := -1.0 if flip else 1.0
	var hem_x := _stand_hip_x_px.y if face_away else _stand_hip_x_px.x
	var chest_centre := chest * Vector2(-hem_x, 15.0-_stand_torso_y/PIXEL_SIZE)
	var base := -pelvis.origin * _seat_weight
	if action in [&"walk", &"run"]:
		var hands := RIG.hands()
		var reduce := hands - GAIT.stride_hands(_walk_phase, action == &"run", hands, _stride_lateral * sign_x)
		left.origin -= Vector2(reduce.x, reduce.y)
		right.origin -= Vector2(reduce.z, reduce.w)
	var returned_to_rest := action in [&"wave", &"flinch"] and time >= RIG.duration(action)
	if returned_to_rest or action in [&"stand", &"idle", &"wait", &"sit", &"bench_doze", &"ride"]:
		var lift := BREATH.pose(_clock + .61 * sheet_kind) * (.85 if seated else 1.05)
		chest_centre.y -= lift.y
		left.origin.y -= lift.z
		right.origin.y -= lift.z
	torso.position = Vector3((chest_centre.x+base.x)*sign_x,-chest_centre.y-base.y,0)*PIXEL_SIZE
	torso.rotation.z = -chest.get_rotation()*sign_x
	_place_limb(left_hand,left,base,sign_x,Vector2(8-_hand_x,-1.5),-0.005 if face_away else 0.006)
	_place_limb(right_hand,right,base,sign_x,Vector2(_hand_x-7,-1.5),-0.005 if face_away else 0.006)
	var leg_base := base
	if face_away:
		leg_base += pelvis.basis_xform(Vector2(RIG.NPC_REAR_WAIST_X - hem_x, 0))
	if action in [&"walk", &"run"]:
		var soles := GAIT.route_soles(_walk_phase, action == &"run", _stride_lateral, sign_x)
		var weight := clampf(walk_speed_scale, 0.0, 1.0)
		_place_stride_foot(left_foot, &"thigh_l", leg_base, sign_x, Vector2(soles.x, soles.y) * weight)
		_place_stride_foot(right_foot, &"thigh_r", leg_base, sign_x, Vector2(soles.z, soles.w) * weight)
	else:
		_place_limb(left_foot,shoe_l,leg_base,sign_x,Vector2(3-_foot_x,-2.5),-.004)
		_place_limb(right_foot,shoe_r,leg_base,sign_x,Vector2(_foot_x-2,-2.5),-.004)
	_support_offset = Vector2.ZERO
	if action == &"rest":
		# The shared fall rotates about the feet. Anchor the completed silhouette
		# instead of placing its old standing origin on the garage floor.
		var bounds := _sprite_bounds(torso)
		for part in [left_foot, right_foot, left_hand, right_hand]:
			bounds = bounds.merge(_sprite_bounds(part))
		_support_offset = Vector2(-bounds.get_center().x, -bounds.position.y)
	elif action in [&"walk", &"run"]:
		var sole := minf(_sprite_bounds(left_foot).position.y, _sprite_bounds(right_foot).position.y)
		_support_offset.y = -sole + GAIT.stride_lift(_walk_phase, action == &"run") * clampf(walk_speed_scale, 0.0, 1.0)

# Anchor the top row inside the coat. The ankle moves on the projected
# floor even while the torso leans and the actor faces the other way.
func _place_stride_foot(sprite: Sprite3D, thigh: StringName, base: Vector2, sign_x: float, offset: Vector2) -> void:
	var hip := RIG.socket(thigh).origin + base
	var top := Vector2(hip.x * sign_x, -hip.y + 1.0)
	var bind := RIG.socket(&"hips").affine_inverse() * hip
	var bottom := Vector2(bind.x * sign_x, -RIG.socket(&"root").origin.y)
	bottom += Vector2(offset.x, -offset.y)
	var up := (top - bottom) / sprite.texture.get_height()
	var centre := (top + bottom) * (.5 * PIXEL_SIZE)
	sprite.transform = Transform3D(Basis(Vector3.RIGHT, Vector3(up.x, up.y, 0.0), Vector3.BACK),
			Vector3(centre.x, centre.y, -.004))

func _sprite_bounds(part: Sprite3D) -> Rect2:
	var size := part.texture.get_size()
	var axes := part.basis
	var extent := (Vector2(axes.x.x, axes.x.y).abs() * size.x + Vector2(axes.y.x, axes.y.y).abs() * size.y) * .5
	return Rect2(Vector2(part.position.x, part.position.y) / PIXEL_SIZE - extent, 2.0 * extent)

func _place_limb(sprite: Sprite3D, bone: Transform2D, base: Vector2, sign_x: float, pivot: Vector2, depth: float) -> void:
	var centre := bone * pivot + base
	sprite.position = Vector3(centre.x*sign_x*PIXEL_SIZE,-centre.y*PIXEL_SIZE,depth)
	sprite.basis = Basis(Vector3.BACK, -bone.get_rotation() * sign_x)
