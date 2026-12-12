extends "res://scripts/story/pixel_actor_stride.gd"
## Apply the shared gait to Rei's eight views, keeping the guard and held
## equipment registered to the leaning torso.
const ATLAS := preload("res://scripts/data/player_character_atlas.gd")
const HAND_POSE := preload("res://scripts/entities/humanoid_hand_pose.gd")
const PLAYER_HANDS := preload("res://scripts/entities/player_hand_presentation.gd")
# Shorten the travel per pair of steps and the input speed in the same ratio.
const WALK_SPEED_RATIO := GAIT.WALK_SPEED_RATIO * GAIT.PLANTED_WALK_DISTANCE / GAIT.WALK_DISTANCE
const BLOCK_SPEED_RATIO := .5
var weapon_shift := Vector2.ZERO
var _guard_center := Vector2.ZERO

func reset() -> void:
	super.reset()
	weapon_shift = Vector2.ZERO

func advance(motion: Vector2, full_speed: float, delta: float, manual_walk := false) -> void:
	var speed := motion.length()
	var running := speed >= full_speed * (0.63 if action == &"run" else 0.72)
	advance_stride(motion, running, speed / maxf(full_speed, 1.0), delta, manual_walk)

func project(actor: Node2D, camera: Camera3D, map_basis: Basis, floor_world: Vector3) -> void:
	_guard_center = actor.hand_presentation.guard_center()
	var left_hip: Vector2 = actor.left_leg_base_position + actor.standing_foot_adjustment(true)
	var right_hip: Vector2 = actor.right_leg_base_position + actor.standing_foot_adjustment(false)
	var left_rect: Rect2 = actor.left_leg.get_rect()
	var right_rect: Rect2 = actor.right_leg.get_rect()
	var upper: Transform2D = actor.visual.transform
	var ref_y: float = actor.visual_home_position.y
	var scale: float = actor.character_visual_scale
	var floor_y := ref_y + maxf(left_hip.y + left_rect.end.y, right_hip.y + right_rect.end.y) * scale
	project_stride(camera, map_basis, floor_world, upper, floor_y, left_hip, right_hip, left_rect, right_rect)
	var chest_base: Vector2 = actor.body_pivot.position + actor.head_base_position + ATLAS.TORSO_CENTER
	var chest := upper * chest_base
	weapon_shift = (card_pose * (upper * (chest_base + Vector2(0.0, body_depth)))) - chest

func apply_to(copy: Node2D, fist_heading := Vector2.ZERO) -> void:
	var left_foot := copy.get_node(^"LeftFoot") as Sprite2D
	var right_foot := copy.get_node(^"RightFoot") as Sprite2D
	apply_feet(left_foot, right_foot, 1.0)
	var upper := copy.get_node(^"BodyPivot") as Node2D
	upper.position.y += body_depth
	var left := upper.get_node(^"LeftHand") as Sprite2D
	var right := upper.get_node(^"RightHand") as Sprite2D
	var sway := hand_sway(1.0)
	var left_sway := Vector2(sway.x, sway.y)
	var right_sway := Vector2(sway.z, sway.w)
	if fist_heading != Vector2.ZERO and left.visible and right.visible:
		var local_heading := upper.global_transform.affine_inverse().basis_xform(fist_heading.rotated(-card_pose.get_rotation()))
		var phase := HAND_POSE.guard_phase(local_heading)
		var left_phase := phase - HAND_POSE.GUARD_HALF_GAP
		var right_phase := phase + HAND_POSE.GUARD_HALF_GAP
		# Keep each arm's gait sway without pulling the centre of the guard off aim.
		var sway_center := (left_sway + right_sway) * 0.5
		left.position = PLAYER_HANDS.guard_palm(_guard_center, left_phase) - left.get_rect().get_center() + left_sway - sway_center
		right.position = PLAYER_HANDS.guard_palm(_guard_center, right_phase) - right.get_rect().get_center() + right_sway - sway_center
		left.z_index = HAND_POSE.orbit_depth(left_phase, left.z_index)
		right.z_index = HAND_POSE.orbit_depth(right_phase, right.z_index)
		return
	if left.visible:
		left.position += left_sway
	if right.visible:
		right.position += right_sway
