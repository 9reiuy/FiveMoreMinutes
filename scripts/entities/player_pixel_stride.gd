extends RefCounted
## The approved walk/run clips on Rei's eight authored views. Only the capture
## layer consumes these transforms. The player and weapon keep their 2D authority.
const ACTIONS := preload("res://resources/animation/pixel_actor_actions.tres")
const GAIT := preload("res://scripts/story/pixel_actor_gait.gd")
const ATLAS := preload("res://scripts/data/player_character_atlas.gd")
const HANDS := preload("res://scripts/story/pixel_actor_hands.gd")
const HAND_POSE := preload("res://scripts/entities/humanoid_hand_pose.gd")
const WALK_SPEED_RATIO := 0.5
const REST_AXES := Vector4(1, 0, 0, 1)
const SETTLE_SECONDS := 0.14

var action: StringName = &""
var cycles := 0.0
var travel_lean := Vector2.ZERO
var flight_pixels := 0.0
var card_pose := Transform2D.IDENTITY
var weapon_shift := Vector2.ZERO
var _walk: Animation = ACTIONS.get_animation(&"walk")
var _run: Animation = ACTIONS.get_animation(&"run")
var _travel := Vector2.LEFT
var _blend_time := 0.0
var _left := REST_AXES
var _right := REST_AXES
var _from_left := REST_AXES
var _from_right := REST_AXES
var _from_flight := 0.0
var _hands := Vector4.ZERO
var _from_hands := Vector4.ZERO
var _planted_left := Transform2D.IDENTITY
var _planted_right := Transform2D.IDENTITY
var body_depth := 0.0
var _screen_side := 1.0

func reset() -> void:
	action = &""
	cycles = 0.0
	_left = REST_AXES
	_right = REST_AXES
	_hands = Vector4.ZERO
	travel_lean = Vector2.ZERO
	flight_pixels = 0.0
	card_pose = Transform2D.IDENTITY
	weapon_shift = Vector2.ZERO
	body_depth = 0.0

func advance(motion: Vector2, full_speed: float, delta: float) -> void:
	var speed := motion.length()
	var moving := speed > 2.0
	var running := speed >= full_speed * (0.63 if action == &"run" else 0.72)
	var next := (&"run" if running else &"walk") if moving else &"stand"
	if not moving and action.is_empty():
		return
	if action != next:
		action = next
		_from_left = _left
		_from_right = _right
		_from_flight = flight_pixels
		_from_hands = _hands
		_blend_time = 0.0
	_blend_time = minf(_blend_time + delta, SETTLE_SECONDS)
	var blend := smoothstep(0.0, SETTLE_SECONDS, _blend_time)
	var left := REST_AXES
	var right := REST_AXES
	var up := 0.0
	var lead := Vector2.ZERO
	var gloves := Vector4.ZERO
	if moving:
		var clip := _run if running else _walk
		var nominal := full_speed if running else full_speed * WALK_SPEED_RATIO
		var rate := clampf(speed / maxf(nominal, 1.0), 0.12, 1.4)
		# Keep the same half-step when the pace changes.
		cycles += delta * rate / clip.length
		var phase := fposmod(cycles, 1.0)
		_travel = motion / speed
		left = GAIT.step_axes(phase, running)
		right = GAIT.step_axes(phase + 0.5, running)
		up = GAIT.flight(phase) if running else 0.0
		lead = _travel * GAIT.lean(phase, running)
		# An equipped weapon owns both grips.
		gloves = HANDS.gait(phase, running, 0) * 0.48
	elif _blend_time >= SETTLE_SECONDS:
		reset()
		return
	_left = _from_left.lerp(left, blend)
	_right = _from_right.lerp(right, blend)
	flight_pixels = lerpf(_from_flight, up, blend)
	travel_lean = travel_lean.lerp(lead, 1.0 - exp(-delta * GAIT.FOLLOW_RATE))
	_hands = _from_hands.lerp(gloves, blend)

func project(actor: Node2D, camera: Camera3D, map_basis: Basis, floor_world: Vector3) -> void:
	var screen_floor := camera.unproject_position(floor_world)
	var travel := map_basis * Vector3(_travel.x, 0.0, _travel.y)
	var screen_move := (camera.unproject_position(floor_world + travel) - screen_floor).normalized()
	_screen_side = clampf(-screen_move.x * 1.6, -1.0, 1.0)
	var lean_world := map_basis * Vector3(travel_lean.x, 0.0, travel_lean.y)
	var screen_lean := (camera.unproject_position(floor_world + lean_world) - screen_floor).normalized() * travel_lean.length()
	var left_hip: Vector2 = actor.left_leg_base_position + actor.standing_foot_adjustment(true)
	var right_hip: Vector2 = actor.right_leg_base_position + actor.standing_foot_adjustment(false)
	var left_rect: Rect2 = actor.left_leg.get_rect()
	var right_rect: Rect2 = actor.right_leg.get_rect()
	_planted_left = GAIT.foot_transform(left_rect, left_hip, GAIT.screen_axes(_left, screen_move))
	_planted_right = GAIT.foot_transform(right_rect, right_hip, GAIT.screen_axes(_right, screen_move))

	var upper: Transform2D = actor.visual.transform
	var ref_y: float = actor.visual_home_position.y
	var scale: float = actor.character_visual_scale
	var floor_y := ref_y + maxf(left_hip.y + left_rect.end.y, right_hip.y + right_rect.end.y) * scale
	var contact := Vector2(0.0, floor_y)
	var roll := screen_lean.x
	card_pose = Transform2D(roll, contact - contact.rotated(roll))
	var left_sole := _floor_edge(card_pose * upper * _planted_left, left_rect)
	var right_sole := _floor_edge(card_pose * upper * _planted_right, right_rect)
	card_pose.origin.y += floor_y - maxf(left_sole, right_sole) - flight_pixels * scale

	# Toward/away motion is foreshortened on the eight-view card.
	body_depth = screen_lean.y * 7.0
	var chest_base: Vector2 = actor.body_pivot.position + actor.head_base_position + ATLAS.TORSO_CENTER
	var chest := upper * chest_base
	weapon_shift = (card_pose * (upper * (chest_base + Vector2(0.0, body_depth)))) - chest

func apply_to(copy: Node2D, fist_heading := Vector2.ZERO) -> void:
	copy.get_node(^"LeftFoot").transform = _planted_left
	copy.get_node(^"RightFoot").transform = _planted_right
	var upper := copy.get_node(^"BodyPivot") as Node2D
	upper.position.y += body_depth
	var left := upper.get_node(^"LeftHand") as Sprite2D
	var right := upper.get_node(^"RightHand") as Sprite2D
	var left_sway := Vector2(_hands.x * _screen_side, _hands.y)
	var right_sway := Vector2(_hands.z * _screen_side, _hands.w)
	if fist_heading != Vector2.ZERO and left.visible and right.visible:
		var local_heading := upper.global_transform.affine_inverse().basis_xform(fist_heading.rotated(-card_pose.get_rotation()))
		var phase := HAND_POSE.guard_phase(local_heading)
		var left_phase := phase - HAND_POSE.GUARD_HALF_GAP
		var right_phase := phase + HAND_POSE.GUARD_HALF_GAP
		# Keep each arm's gait sway without pulling the centre of the guard off aim.
		var sway_center := (left_sway + right_sway) * 0.5
		left.position = HAND_POSE.orbit_center(left_phase) - left.get_rect().get_center() + left_sway - sway_center
		right.position = HAND_POSE.orbit_center(right_phase) - right.get_rect().get_center() + right_sway - sway_center
		left.z_index = HAND_POSE.orbit_depth(left_phase, left.z_index)
		right.z_index = HAND_POSE.orbit_depth(right_phase, right.z_index)
		return
	if left.visible:
		left.position += left_sway
	if right.visible:
		right.position += right_sway

static func _floor_edge(transform: Transform2D, rect: Rect2) -> float:
	return maxf((transform * Vector2(rect.position.x, rect.end.y)).y, (transform * rect.end).y)
