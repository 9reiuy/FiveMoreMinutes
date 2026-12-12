extends RefCounted
## Retarget the existing counterattack clock onto the employee's original sprite parts.
const PUNCH := preload("res://scripts/entities/player_punch_motion.gd")
const HANDS := preload("res://scripts/entities/humanoid_hand_pose.gd")
const RIG := preload("res://scripts/story/humanoid_spine.gd")
const CONTACT := 0.10
const DURATION := 0.24
var _pose := PUNCH.key(0)


func apply(actor: Node2D, copy: Node2D, mirror: float, heading: Vector2) -> void:
	var elapsed: float = actor.unarmed_attack_elapsed
	var side := PUNCH.LEAD if actor.unarmed_attack_left else PUNCH.REAR
	var kick: bool = actor.unarmed_attack_kind == &"employee_kick"
	var upper := copy.get_node(^"BodyPivot") as Node2D
	var left := copy.get_node(^"LeftFoot") as Sprite2D
	var right := copy.get_node(^"RightFoot") as Sprite2D
	left.position = actor.left_leg_base_position
	right.position = actor.right_leg_base_position
	var working_shoe := left if side == PUNCH.LEAD else right
	var facing := Vector2(heading.x * mirror, heading.y * 0.54)
	var lead := Vector3.ZERO
	var guard := Vector3.ZERO
	if kick:
		RIG.sample(&"counter_kick", elapsed)
		var foot := RIG.joint(&"foot_l")
		var chest := RIG.joint(&"chest")
		working_shoe.position += facing * foot.x + Vector2.DOWN * foot.y
		upper.position = actor.body_pivot_base_position + facing * chest.x
		upper.rotation = facing.x * chest.z
		var strike := RIG.joint(&"hand_l")
		var cover := RIG.joint(&"hand_r")
		lead = Vector3(strike.x, rad_to_deg(strike.z), -strike.y)
		guard = Vector3(cover.x, rad_to_deg(cover.z), -cover.y)
	else:
		var move := PUNCH.Strike.JAB if side == PUNCH.LEAD else PUNCH.Strike.CROSS
		var frame := remap(elapsed, 0.0, CONTACT, 0.0, PUNCH.CONTACT[move])
		if elapsed > CONTACT:
			frame = remap(elapsed, CONTACT, DURATION, PUNCH.CONTACT[move], PUNCH.END[move])
		PUNCH.sample(move, frame, _pose, true)
		upper.position = actor.body_pivot_base_position + facing * _pose.body.x + Vector2(0, _pose.body.y)
		upper.rotation = facing.x * _pose.lean
		working_shoe.position += facing * _pose.feet.x
		lead = _pose.fist
		guard.z = clampf(lead.x / 8.0, 0.0, 1.0) * 3.0
	var phase := HANDS.guard_phase(heading)
	for glove_side: int in [PUNCH.LEAD, PUNCH.REAR]:
		var glove := upper.get_node(^"LeftHand" if glove_side == PUNCH.LEAD else ^"RightHand") as Sprite2D
		var offset := lead if side == glove_side else guard
		var orbit := phase + glove_side * HANDS.GUARD_HALF_GAP
		var centre := HANDS.orbit_center(orbit) + PUNCH.hand_travel(glove_side, heading, offset)
		glove.position = (centre * Vector2(mirror, 1.0) - glove.get_rect().get_center()).round()
		glove.z_index = HANDS.orbit_depth(orbit + glove_side * deg_to_rad(offset.y), glove.z_index)
