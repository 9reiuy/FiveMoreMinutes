extends RefCounted
## Samples the shared Spine skeleton at the gameplay clock. Calls are synchronous
## on the scene thread. The 2D capture, camera projection and physics keep their
## own coordinate systems; joint() returns offsets in source pixels and radians.

const DATA: SpineSkeletonDataResource = preload("res://art/characters/humanoid_spine/humanoid.tres")
# The authored rear waist of the 32 px NPC upper cells is at x=17.5.
const NPC_REAR_WAIST_X := 17.5 - 16.0
static var _reader: SpineSprite
static var _skeleton: SpineSkeleton
static var _bones: Dictionary[StringName, SpineBone] = {}
static var _bind: Dictionary[StringName, Vector3] = {}
static var _animations: Dictionary[StringName, SpineAnimation] = {}
static var _active: StringName
static var _sample_time := -INF
static var _world_ready := false


static func _open() -> void:
	_reader = SpineSprite.new()
	_reader.set_update_mode(SpineConstant.UpdateMode_Manual)
	_reader.set_skeleton_data_res(DATA)
	_skeleton = _reader.get_skeleton()
	for bone: SpineBone in _skeleton.get_bones():
		var name := StringName(bone.get_data().get_bone_name())
		_bones[name] = bone
		_bind[name] = Vector3(bone.get_x(), -bone.get_y(), -deg_to_rad(bone.get_rotation()))
	for animation: SpineAnimation in DATA.get_animations():
		_animations[StringName(animation.get_name())] = animation
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.root.tree_exiting.connect(_close, Object.CONNECT_ONE_SHOT)


static func _close() -> void:
	_active = &""
	_sample_time = -INF
	_bones.clear()
	_bind.clear()
	_animations.clear()
	_skeleton = null
	if is_instance_valid(_reader):
		_reader.free()
	_reader = null


static func duration(clip: StringName) -> float:
	if not is_instance_valid(_reader):
		_open()
	return _animations[clip].get_duration()


static func has_animation(clip: StringName) -> bool:
	return DATA.find_animation(String(clip)) != null


static func local_time(clip: StringName, seconds: float, loop: bool) -> float:
	var end := duration(clip)
	if end <= 0.0:
		return 0.0
	return fposmod(seconds, end) if loop else clampf(seconds, 0.0, end)


static func sample(clip: StringName, seconds: float) -> void:
	if not is_instance_valid(_reader):
		_open()
	if clip != _active:
		_skeleton.set_bones_to_setup_pose()
		_active = clip
	elif seconds == _sample_time:
		return
	_sample_time = seconds
	_world_ready = false
	_animations[clip].apply(_skeleton, seconds, seconds, false, [], 1.0,
			SpineConstant.MixBlend_Setup, SpineConstant.MixDirection_In)


static func joint(name: StringName) -> Vector3:
	var bone := _bones[name]
	return Vector3(bone.get_x(), -bone.get_y(), -deg_to_rad(bone.get_rotation())) - _bind[name]

## Model-space transform after parents have moved. Taxi/furniture contacts
## and layered 3D sprites use the same bone evaluation as a native SpineSprite.
static func socket(name: StringName) -> Transform2D:
	if not _world_ready:
		_skeleton.update_world_transform(SpineConstant.Physics_Pose)
		_world_ready = true
	return model_joint(_bones[name])

## Native world values are relative to the skeleton, even for hidden or mirrored
## gameplay sources. The second column points along Spine's upward local Y.
static func model_joint(bone: SpineBone) -> Transform2D:
	return Transform2D(Vector2(bone.get_a(), bone.get_c()), Vector2(-bone.get_b(), -bone.get_d()),
			Vector2(bone.get_world_x(), bone.get_world_y()))

static func face_cell(clip: StringName, seconds: float) -> int:
	sample(clip, local_time(clip, seconds, false))
	return roundi(joint(&"gesture").x)


static func hands() -> Vector4:
	var left := joint(&"hand_l")
	var right := joint(&"hand_r")
	return Vector4(left.x, left.y, right.x, right.y)


static func foot_axes(name: StringName) -> Vector4:
	var bone := _bones[name]
	var angle := -deg_to_rad(bone.get_rotation())
	var down := angle - deg_to_rad(bone.get_shear_y())
	return Vector4(cos(angle) * bone.get_scale_x(), sin(angle) * bone.get_scale_x(),
			-sin(down) * bone.get_scale_y(), cos(down) * bone.get_scale_y())
