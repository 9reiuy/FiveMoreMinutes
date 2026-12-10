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

# Time, root, body, head, hands (L/R), feet (L/R).
const STANDING := [
	0.0, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO,
	Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO,
]

const CLUTCH_KEYS := [
	STANDING,
	# Hand reaches the waist before the torso folds.
	[CLUTCH_CONTACT_SECONDS, Vector3(0, 0, 0.08), Vector3(-1, 1, 0.10), Vector3(0, 0.5, 0.08),
		Vector3(-0.8, 0.8, -0.12), Vector3(-5.8, 2.2, -0.34),
		Vector3(-0.5, 0, -0.06), Vector3(0.7, -0.8, 0.14)],
	[0.24, Vector3(0, 0, 0.19), Vector3(-1.4, 3.4, 0.15), Vector3(0.2, 1.2, 0.18),
		Vector3(-1.0, 1.4, -0.23), Vector3(-6.7, 3.0, -0.38),
		Vector3(-1.2, 0, -0.14), Vector3(1.0, -1.8, 0.33)],
	# The legs lose support asymmetrically while the hand is still planted.
	[0.40, Vector3(0, 0, 0.40), Vector3(1.6, 6.8, 0.18), Vector3(0.5, 2.0, 0.25),
		Vector3(-2.4, 3.3, -0.38), Vector3(-6.0, 3.0, -0.20),
		Vector3(-1.0, 0.4, -0.18), Vector3(1.2, -2.3, 0.50)],
	[0.52, Vector3(0, 0, 0.87), Vector3(2.8, 6.6, 0.20), Vector3(0.5, 1.7, 0.34),
		Vector3(-2.5, 4.0, -0.54), Vector3(-5.0, 2.5, -0.15),
		Vector3(-1.8, 0.7, -0.30), Vector3(1.6, -1.6, 0.53)],
	[0.64, Vector3(0, 0, 1.50), Vector3(1.7, 2.4, 0.12), Vector3(1.0, 1.0, 0.26),
		Vector3(-1.4, 2.5, -0.42), Vector3(-2.6, 2.2, -0.30),
		Vector3(-1.8, 1.0, -0.24), Vector3(1.2, -1.6, 0.42)],
]

const STAGGER_KEYS := [
	STANDING,
	# Recoil, then a failed attempt to catch the weight on the trailing foot.
	[0.10, Vector3(0, 0, 0.27), Vector3(3.3, 0.6, 0.11), Vector3(1.6, -0.5, 0.22),
		Vector3(-2.2, -1.8, -0.45), Vector3(3.0, -1.8, 0.56),
		Vector3(-0.9, 0.2, -0.16), Vector3(3.4, -2.0, 0.27)],
	[0.22, Vector3(0, 0, 0.12), Vector3(3.8, 1.4, 0.10), Vector3(-1.2, 0.2, -0.22),
		Vector3(-3.8, -2.2, -0.61), Vector3(4.6, -2.0, 0.70),
		Vector3(-0.9, -2.2, -0.26), Vector3(5.3, 0.6, 0.32)],
	[0.34, Vector3(0, 0, 0.71), Vector3(3.4, 3.6, 0.23), Vector3(0.6, -1.1, 0.29),
		Vector3(-3.4, 0.6, -0.74), Vector3(4.2, 0.9, 0.86),
		Vector3(-2.4, 0, -0.37), Vector3(3.0, 1.3, 0.48)],
	[0.48, Vector3(0, 0, 1.54), Vector3(1.0, 1.5, 0.14), Vector3(0.6, 1.0, 0.28),
		Vector3(-2.9, 1.8, -0.77), Vector3(3.0, 1.2, 0.86),
		Vector3(-1.5, 1.0, -0.32), Vector3(2.0, 0.7, 0.44)],
]

const BUCKLE_KEYS := [
	STANDING,
	# The torso drops while one foot tucks underneath.
	[0.11, Vector3(0, 0, 0.07), Vector3(0.6, 4.4, 0.07), Vector3(0.2, 1.5, 0.16),
		Vector3(-0.3, 1.5, -0.11), Vector3(0.8, 3.0, 0.27),
		Vector3(-1.4, -2.1, -0.56), Vector3(0.8, 0, 0.22)],
	[0.25, Vector3(0, 0, 0.19), Vector3(1.2, 8.7, 0.12), Vector3(0.2, 2.4, 0.30),
		Vector3(-1.5, 2.8, -0.37), Vector3(2.2, 4.2, 0.55),
		Vector3(-1.9, -3.5, -0.80), Vector3(2.0, 0.4, 0.32)],
	# The forward hand reaches for the floor before the upper body follows.
	[0.38, Vector3(0, 0, 0.55), Vector3(2.3, 7.0, 0.22), Vector3(0.8, 1.9, 0.32),
		Vector3(-2.4, 2.9, -0.39), Vector3(3.1, 5.4, 0.67),
		Vector3(-2.5, -2.0, -0.52), Vector3(2.2, 0.4, 0.42)],
	[0.54, Vector3(0, 0, 1.50), Vector3(2.2, 2.2, 0.18), Vector3(0.7, 1.4, 0.28),
		Vector3(-1.5, 2.0, -0.41), Vector3(2.2, 2.7, 0.65),
		Vector3(-1.7, -1.6, -0.45), Vector3(1.6, 0.4, 0.38)],
]

# One planted shoe catches while the free arm swings across the jacket.
const TURN_KEYS := [
	STANDING,
	[0.045, Vector3(0, 0, 0.09), Vector3(2, 1, 0.30), Vector3(-1, 0, -0.17),
		Vector3(-4, -3, -0.65), Vector3(6, -3, 0.70), Vector3(0, 0, 0), Vector3(0, -1, 0.12)],
	[0.14, Vector3(0, 0, 0.27), Vector3(3, 3, 0.34), Vector3(-1, 0.5, -0.08),
		Vector3(2, -3, 0.42), Vector3(7, -1, 0.92), Vector3(0, 0, -0.1), Vector3(4, -4, 0.62)],
	[0.26, Vector3(0, 0, 0.72), Vector3(3, 4, 0.22), Vector3(1, 1, 0.17),
		Vector3(4, 1, 0.60), Vector3(5, 3, 0.48), Vector3(-1, 0, -0.26), Vector3(3, -3, 0.48)],
	[0.37, Vector3(0, 0, 1.53), Vector3(2, 2, 0.12), Vector3(1, 1, 0.08),
		Vector3(3, 2, 0.50), Vector3(2, 3, 0.35), Vector3(-1, 1, -0.34), Vector3(2, -2, 0.46)],
]

# Hit recoil travels above the planted heels first. Shoes lift late as the
# torso opens backwards. Contact is handed over only once, at the last cel.
const HEEL_KEYS := [
	STANDING,
	[0.045, Vector3(0, 0, 0.15), Vector3(2, -1, 0.18), Vector3(1.8, -1, 0.30),
		Vector3(-2, -2, -0.20), Vector3(2, -2, 0.32), Vector3.ZERO, Vector3.ZERO],
	[0.12, Vector3(0, 0, 0.38), Vector3(3, -1, 0.18), Vector3(1, -0.6, 0.23),
		Vector3(-4, -4, -0.61), Vector3(3, -5, 0.64), Vector3(-1, 0, -0.20), Vector3(2, -1, 0.24)],
	[0.23, Vector3(0, 0, 0.93), Vector3(2, 1, 0.10), Vector3(0, 0, 0.08),
		Vector3(-4, -2, -0.68), Vector3(3, -3, 0.56), Vector3(-3, -3, -0.64), Vector3(1, -5, -0.41)],
	[0.32, Vector3(0, 0, 1.56), Vector3(1, 1, 0.05), Vector3(-0.6, 0.5, -0.14),
		Vector3(-2, 1, -0.52), Vector3(2, 0, 0.48), Vector3(-2, -2, -0.45), Vector3(1, -3, -0.27)],
]

var pose := PackedVector3Array()
var entry_body_offset := Vector3.ZERO
var age := 0.0
var duration: float
var launch_scale: float
var style: StringName:
	get: return _style
var _style: StringName
var _keys: Array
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
			_keys = CLUTCH_KEYS
			_local_side = -1.0 if wound_hand_side < 0.0 else 1.0
			_wound_side = signf(wound_side)
			launch_scale = 0.20
		STAGGER:
			_keys = STAGGER_KEYS
			launch_scale = 0.35
		TURN_FALL:
			_keys = TURN_KEYS
			launch_scale = 0.26
		HEEL_FALL:
			_keys = HEEL_KEYS
			launch_scale = 0.40
		_:
			_style = BUCKLE
			_keys = BUCKLE_KEYS
			_fall_side = -facing
			_local_side = -1.0
			launch_scale = 0.16
	duration = float(_keys.back()[0])
	pose.resize(Joint.COUNT)


## Returns true on the landing cels. The final joint offsets are kept so
## the original damped joints can continue from the actual fall pose.
func advance(delta: float) -> bool:
	age = minf(age + maxf(delta, 0.0), duration)
	var end_index := 1
	while end_index < _keys.size() - 1 and age > float(_keys[end_index][0]):
		end_index += 1
	var from: Array = _keys[end_index - 1]
	var to: Array = _keys[end_index]
	var weight := smoothstep(float(from[0]), float(to[0]), age)
	for joint in Joint.COUNT:
		var index: int = joint if _local_side > 0.0 else MIRRORED_JOINTS[joint]
		var start: Vector3 = from[index + 1]
		var target: Vector3 = to[index + 1]
		var value := start.lerp(target, weight)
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
