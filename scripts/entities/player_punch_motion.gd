extends RefCounted

enum Strike { JAB, CROSS, WRIST, UPPERCUT }
const ORDER := [Strike.JAB, Strike.WRIST, Strike.CROSS, Strike.UPPERCUT]
const SOURCES: Array[StringName] = [&"player_punch_jab", &"player_punch_cross", &"player_punch_wrist", &"player_punch_uppercut"]
const CONTACT: Array[int] = [4, 6, 8, 9]
const END: Array[int] = [12, 16, 17, 18]
const FPS := 60.0
const BASE_CONTACT_TIME := 0.04 + 0.05 * 0.5
const BASE_RECOVERY_TIME := 0.12 + 0.05 * 0.5
const ASSIST_RANGE := 48.0
const STANDOFF := 25.0
const STAGGER := 32.0 / FPS
const LAUNCH_FORCE := 536.0
const LAUNCH_RISE := 148.0
# The cross slides a standing opponent about eight pixels under normal ground drag.
const HIT_FORCE: Array[float] = [24.0, 112.0, 24.0, LAUNCH_FORCE]
const HAND_POSE := preload("res://scripts/entities/humanoid_hand_pose.gd")
const LEAD := -1
const REAR := 1
const HAND: Array[int] = [LEAD, REAR, REAR, LEAD]

class Pose:
	var tick: int
	# Offsets from the game's unarmed grip: forward pixels, outward arc in degrees, lift in pixels.
	var fist: Vector3
	# The entire original upper-body cell moves forward and down together.
	var body: Vector2
	# Leading shoe travel and trailing shoe lift, both in source pixels.
	var feet: Vector2
	var lean: float

	func _init(at: int, hand_delta: Vector3, body_delta: Vector2, foot_delta: Vector2, tilt := 0.0) -> void:
		tick = at
		fist = hand_delta
		body = body_delta
		feet = foot_delta
		lean = deg_to_rad(tilt)


static func key(t: int, fist := Vector3.ZERO, body := Vector2.ZERO, feet := Vector2.ZERO, tilt := 0.0) -> Pose:
	return Pose.new(t, fist, body, feet, tilt)


const RIG := preload("res://scripts/story/humanoid_spine.gd")
const CLIPS := [&"jab", &"cross", &"wrist", &"uppercut"]
const STAGED_CLIPS := [&"jab_staged", &"cross_staged", &"wrist_staged", &"uppercut_staged"]


static func sample(move: int, frame: float, pose: Pose, staged := false) -> void:
	var clip: StringName = STAGED_CLIPS[move] if staged else CLIPS[move]
	RIG.sample(clip, clampf(frame, 0.0, END[move]) / FPS)
	var hand := RIG.joint(&"hand_l" if HAND[move] == LEAD else &"hand_r")
	var chest := RIG.joint(&"chest")
	pose.fist = Vector3(hand.x, rad_to_deg(hand.z), -hand.y)
	pose.body = Vector2(chest.x, chest.y)
	pose.lean = chest.z
	pose.feet = Vector2(RIG.joint(&"foot_l").x, -RIG.joint(&"foot_r").y)


static func hand_travel(side: int, facing: Vector2, delta: Vector3) -> Vector2:
	var rest_phase := HAND_POSE.guard_phase(facing) + side * HAND_POSE.GUARD_HALF_GAP
	var center := HAND_POSE.orbit_center(rest_phase + side * deg_to_rad(delta.y))
	center += facing * delta.x - Vector2(0, delta.z)
	if absf(facing.x) > 0.9 and delta.z > 5.0:
		center.x = lerpf(center.x, signf(facing.x) * 16.0, clampf((delta.z - 5.0) / 4.0, 0.0, 1.0))
	var back := clampf((-facing.y - 0.4) / 0.6, 0.0, 1.0)
	var extension := clampf(maxf(delta.x / 6.0, delta.z / 9.0), 0.0, 1.0)
	var flank := signf(facing.x) if absf(facing.x) > 0.4 else float(side)
	center.x = lerpf(center.x, flank * 14.0, back * extension)
	return center - HAND_POSE.orbit_center(rest_phase)
