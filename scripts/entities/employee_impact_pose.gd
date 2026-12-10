extends RefCounted
## A living hit in screen pixels. The feet, hands and weapon settle after the chest.
## Capture copies sample the pose. Damage and movement remain on the actor.

enum Reaction { FOLD, REEL, RELEASE }

# Seconds, chest (x, y, roll, weapon pitch), loose palm (x, y) and catching shoe (x, y).
# Positive X is away from the impact. The last row returns control to locomotion.
const REST := [0.0, Vector4.ZERO, Vector4.ZERO]
const FOLD := [
	REST,
	[0.037, Vector4(1.5, 4.5, -0.34, 0.12), Vector4(-3, -3, 0, 0)],
	[0.085, Vector4(1, 5.8, -0.38, 0.18), Vector4(-6, -4, 1, -2)],
	[0.16, Vector4(0.5, 2.8, -0.19, 0.08), Vector4(-4, -2, 2, 0)],
	[0.28, Vector4.ZERO, Vector4.ZERO],
]
const REEL := [
	REST,
	[0.038, Vector4(3.5, -1.4, 0.43, -0.13), Vector4(1, -3, 0, 0)],
	[0.09, Vector4(4.5, -0.5, 0.50, -0.18), Vector4(4, -4, 1, -3)],
	[0.16, Vector4(2.6, 2.4, 0.18, -0.06), Vector4(3, 1, 5, -1)],
	[0.225, Vector4(0.5, 1, -0.07, 0.04), Vector4(0, 1, 5, 0)],
	[0.33, Vector4.ZERO, Vector4.ZERO],
]
const RELEASE := [
	REST,
	[0.035, Vector4(0.8, 1, 0.12, 0), Vector4(6, -6, 0, 0)],
	[0.082, Vector4(2, 2, 0.33, 0), Vector4(10, -8, -1, -1)],
	[0.15, Vector4(1.5, 2.8, 0.22, 0), Vector4(8, -3, 3, -2)],
	[0.255, Vector4.ZERO, Vector4.ZERO],
]
const TRACKS := [FOLD, REEL, RELEASE]

var kind: Reaction
var chest := Vector4.ZERO
var limbs := Vector4.ZERO
var _from_chest := Vector4.ZERO
var _from_limbs := Vector4.ZERO
var _age := 0.0
var _side := 1.0


func begin(next: Reaction, projected_impact: Vector2, screen_facing: Vector2) -> void:
	kind = next
	_age = 0.0
	# A second hit starts from what's currently on screen, including when it reverses direction.
	_from_chest = chest
	_from_limbs = limbs
	_side = signf(projected_impact.x) if absf(projected_impact.x) > 0.16 else (-1.0 if screen_facing.x >= 0 else 1.0)


func advance(delta: float) -> bool:
	var keys: Array = TRACKS[kind]
	_age += maxf(delta, 0.0)
	var end := 1
	while end < keys.size() - 1 and _age > float(keys[end][0]):
		end += 1
	var a: Array = keys[end - 1]
	var b: Array = keys[end]
	var weight := smoothstep(float(a[0]), float(b[0]), _age)
	var body_sign := Vector4(_side, 1, _side, _side)
	var limb_sign := Vector4(_side, 1, _side, 1)
	var previous: Vector4 = _from_chest if end == 1 else a[1] * body_sign
	chest = previous.lerp(b[1] * body_sign, weight)
	previous = _from_limbs if end == 1 else a[2] * limb_sign
	limbs = previous.lerp(b[2] * limb_sign, weight)
	return _age >= float(keys.back()[0])


func apply_body(copy: Node2D, mirror: float, clasped: bool) -> void:
	var pivot := copy.get_node(^"BodyPivot") as Node2D
	pivot.position += Vector2(chest.x * mirror, chest.y)
	pivot.rotation += chest.z * mirror
	var catch_right := _side * mirror > 0.0
	var shoe := copy.get_node(^"RightFoot" if catch_right else ^"LeftFoot") as Sprite2D
	shoe.position += Vector2(limbs.z * mirror, limbs.w)
	# When disarmed the former weapon hand opens outward. Both palms on a held gun
	# already travel with the gun capture. Respect the support hand bracing a wound.
	var loose := pivot.get_node(^"RightHand" if kind == Reaction.RELEASE or clasped else ^"LeftHand") as Sprite2D
	if loose.visible:
		loose.position += Vector2(limbs.x * mirror, limbs.y)
		loose.z_index = 1
