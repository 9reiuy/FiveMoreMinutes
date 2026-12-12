extends RefCounted
## A living hit in screen pixels. The feet, hands and weapon settle after the chest.
## Capture copies sample the pose. Damage and movement remain on the actor.

enum Reaction { FOLD, REEL, RELEASE }

const RIG := preload("res://scripts/story/humanoid_spine.gd")
const CLIPS := [&"hit_fold", &"hit_reel", &"disarm"]
const FIRST_CONTACT := [0.037, 0.038, 0.035]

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
	_age += maxf(delta, 0.0)
	var clip: StringName = CLIPS[kind]
	RIG.sample(clip, _age)
	var body := RIG.joint(&"chest")
	var palm := RIG.joint(&"hand_l")
	var shoe := RIG.joint(&"foot_r")
	var weight := 1.0 - smoothstep(0.0, FIRST_CONTACT[kind], _age)
	chest = Vector4(body.x * _side, body.y, body.z * _side, RIG.joint(&"weapon").z * _side) + _from_chest * weight
	limbs = Vector4(palm.x * _side, palm.y, shoe.x * _side, shoe.y) + _from_limbs * weight
	return _age >= RIG.duration(clip)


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
