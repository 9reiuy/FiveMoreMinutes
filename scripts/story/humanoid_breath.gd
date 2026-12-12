extends RefCounted
## Spine's chest lift, counter-motion at the neck and delayed wrists, in art
## pixels. Keep fractional offsets until the final camera pass. Never scale the
## actor card, or move the root, pelvis or either foot to produce an inhale.
const RIG := preload("res://scripts/story/humanoid_spine.gd")
const PERIOD := 2.7
const CHEST_HEIGHT := 24.0
const CLIP := &"breath_preview"
const STEPS := 162
static var _curve := PackedVector3Array()

static func _read_curve() -> void:
	# Sample once on a private skeleton. Querying a breath between two action
	# sockets must not overwrite the shared live pose reader.
	var reader := SpineSprite.new()
	reader.set_update_mode(SpineConstant.UpdateMode_Manual)
	reader.set_skeleton_data_res(RIG.DATA)
	var skeleton := reader.get_skeleton()
	var animation := RIG.DATA.find_animation(CLIP)
	var chest := skeleton.find_bone("chest")
	var neck := skeleton.find_bone("neck")
	var left := skeleton.find_bone("hand_l")
	var right := skeleton.find_bone("hand_r")
	var rest := Vector3(chest.get_y(), neck.get_y(), (left.get_y() + right.get_y()) * .5)
	for i in STEPS + 1:
		var t := animation.get_duration() * i / STEPS
		animation.apply(skeleton, t, t, false, [], 1.0, SpineConstant.MixBlend_Setup, SpineConstant.MixDirection_In)
		var lift := chest.get_y() - rest.x
		_curve.append(Vector3(lift, lift + neck.get_y() - rest.y,
				lift + (left.get_y() + right.get_y()) * .5 - rest.z))
	reader.free()

static func pose(seconds: float, period: float = PERIOD) -> Vector3:
	if _curve.is_empty():
		_read_curve()
	var frame := fposmod(seconds, period) * STEPS / period
	var i := mini(floori(frame), STEPS - 1)
	return _curve[i].lerp(_curve[i+1], frame - i)

static func sample(seconds: float, period: float = PERIOD) -> float:
	return pose(seconds, period).x
