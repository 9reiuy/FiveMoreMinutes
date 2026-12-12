extends RefCounted
## Short, authored reactions on the existing employee parts. The caller owns
## death, collision and landing. Each joint is (offset x, offset y, angle).

const CLUTCH: StringName = &"clutch"
const STAGGER: StringName = &"stagger"
const BUCKLE: StringName = &"buckle"
const TURN_FALL: StringName = &"turn_fall"
const HEEL_FALL: StringName = &"heel_fall"
const CLUTCH_CONTACT_SECONDS := 0.09

enum Joint { ROOT, BODY, HEAD, LEFT_HAND, RIGHT_HAND, LEFT_FOOT, RIGHT_FOOT, COUNT }

const MIRRORED_JOINTS := [
	Joint.ROOT, Joint.BODY, Joint.HEAD, Joint.RIGHT_HAND, Joint.LEFT_HAND,
	Joint.RIGHT_FOOT, Joint.LEFT_FOOT,
]

const RIG := preload("res://scripts/story/humanoid_spine.gd")
const JOINT_NAMES := [&"root", &"chest", &"head", &"hand_l", &"hand_r", &"foot_l", &"foot_r"]

var pose := PackedVector3Array()
var entry_body_offset := Vector3.ZERO
var age := 0.0
var duration: float
var launch_scale: float
var style: StringName:
	get: return _style
var _style: StringName
var _clip: StringName
var _fall_side: float
var _local_side: float
var _wound_side: float


func _init(motion_style: StringName, screen_hit: Vector2, facing_sign: float,
		wound_hand_side: float = -1.0, wound_side: float = 0.0) -> void:
	var facing := -1.0 if facing_sign < 0.0 else 1.0
	_style = motion_style
	_fall_side = signf(screen_hit.x) if absf(screen_hit.x) > 0.12 else -facing
	_local_side = _fall_side * facing
	match _style:
		CLUTCH:
			_local_side = -1.0 if wound_hand_side < 0.0 else 1.0
			_wound_side = signf(wound_side)
			launch_scale = 0.20
		STAGGER:
			launch_scale = 0.35
		TURN_FALL:
			launch_scale = 0.26
		HEEL_FALL:
			launch_scale = 0.40
		_:
			_style = BUCKLE
			_fall_side = -facing
			_local_side = -1.0
			launch_scale = 0.16
	_clip = StringName("death_" + String(_style))
	duration = RIG.duration(_clip)
	pose.resize(Joint.COUNT)


## Returns true on the landing cels. The final joint offsets are kept so
## the original damped joints can continue from the actual fall pose.
func advance(delta: float) -> bool:
	age = minf(age + maxf(delta, 0.0), duration)
	RIG.sample(_clip, age)
	for joint in Joint.COUNT:
		var index: int = joint if _local_side > 0.0 else MIRRORED_JOINTS[joint]
		var value := RIG.joint(JOINT_NAMES[index])
		if joint == Joint.ROOT:
			value.z *= _fall_side
		else:
			value.x *= _local_side
			value.z *= _local_side
		pose[joint] = value
	if age < 0.085:
		pose[Joint.BODY] = pose[Joint.BODY] + entry_body_offset * (1.0 - smoothstep(0.0, 0.085, age))
	if _style == CLUTCH and _wound_side != 0.0:
		var hand := Joint.LEFT_HAND if _local_side < 0.0 else Joint.RIGHT_HAND
		var reach := smoothstep(0.0, CLUTCH_CONTACT_SECONDS, age) * (1.0 - smoothstep(0.38, duration, age))
		var grip := pose[hand]
		grip.x += _wound_side * 3.0 * reach
		pose[hand] = grip
	return age >= duration
