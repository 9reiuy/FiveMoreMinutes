extends Node2D
class_name HumanoidSpineDisplay
## A reusable pixel skin on the same skeleton as the live combat joints. The
## level's existing viewport captures a passive copy with the exact same time.
const RIG := preload("res://scripts/story/humanoid_spine.gd")
const DIRECTION := preload("res://scripts/story/humanoid_spine_facing.gd")
const SKINS := {
	"dream_chr_32x32": &"player", "dream_chr2_32x32": &"player2",
	"Employee_men_32x32": &"employee", "Engineer": &"engineer",
	"Scientist": &"scientist", "Scientist2": &"scientist2",
	"waitress": &"waitress", "Tourist": &"tourist", "Tourist2": &"tourist2",
	"Manager": &"manager", "npc1": &"reception", "boss1": &"metro_boss",
	"Human body model": &"mannequin",
}

# These skins reuse one drawing in both directions. Register the complete
# limb chains once per outfit so the palms, props and shoes follow together.
const SPLIT_BIND := {
	&"reception": {"thigh_x": Vector2(-3, 2), "shoulders": Vector2(0, -1)},
	&"metro_boss": {"thigh_x": Vector2(-3, 1), "shoulders": Vector2(-1, -1)},
	&"mannequin": {"thigh_x": Vector2(-2, 3), "shoulders": Vector2(1, 0)},
}

var skin: StringName
var clip: StringName
var time := 0.0
var facing: StringName = &"front"
var eyes: StringName = &"front"
var align_to_floor := false
var _sprite: SpineSprite
var _animation: SpineAnimation
var _version := 0
var _bones: Dictionary[StringName, SpineBone] = {}
var _masked_slots := PackedStringArray()
var _pose_dirty := false
# In unmirrored sprite space, +Y faces the camera. Zero keeps the authored
# side view for actors that are not bound to furniture.
var seat_heading := Vector2.ZERO:
	set(value):
		if not seat_heading.is_equal_approx(value):
			seat_heading = value
			_pose_dirty = true
# Per-ankle (lateral reach, lift) in unmirrored art pixels. The upper
# body and hand sockets continue to sample the director's current clip.
var side_step := Vector4.ZERO:
	set(value):
		if side_step != value:
			side_step = value
			_pose_dirty = true
# Optional sole offsets for distance-driven walking. The authored side-step
# and all other clips retain their own registration.
var stride_soles := Vector4.INF:
	set(value):
		if stride_soles != value:
			stride_soles = value
			_pose_dirty = true
var _grip := Vector4.INF
var _upper_offset := Vector3.ZERO
var _finished := false
var _direction := DIRECTION.new()
var _directed := false
var _leg_shift := Vector2.ZERO
var _shoulder_shift := Vector2.ZERO
var _drawn_hair := PackedVector3Array()
signal animation_finished(action: StringName)
@export var default_skin: StringName = &"employee"
@export var default_animation: StringName = &"stand"
@export var autoplay := false
@export_enum("右", "右前", "正面", "左前", "左", "左后", "背面", "右后") var default_facing := 2
var looping := false


func _ready() -> void:
	set_process(autoplay)
	if autoplay:
		play(default_animation, true, default_skin)


func play(action: StringName, loop := false, outfit: StringName = &"") -> bool:
	if not RIG.has_animation(action):
		return false
	looping = loop
	_finished = false
	var selected := outfit if not outfit.is_empty() else (skin if not skin.is_empty() else default_skin)
	var view := facing
	if DIRECTION.uses_views(selected) and not DIRECTION.VIEWS.has(view):
		view = DIRECTION.VIEWS[default_facing]
	elif not DIRECTION.uses_views(selected) and DIRECTION.VIEWS.has(view):
		view = &"front"
	pose(selected, action, 0.0, view, eyes, align_to_floor, Vector4.INF, Vector3.ZERO, 0.0, Vector2.ZERO, hair_snapshot(selected))
	set_process(true)
	return true


func _process(delta: float) -> void:
	if clip.is_empty():
		return
	var next := time + delta
	var sample_time := time if _finished else RIG.local_time(clip, next, looping)
	pose(skin, clip, sample_time, facing, eyes, align_to_floor, _grip, _upper_offset, delta)
	if not looping and not _finished and next >= RIG.duration(clip):
		_finished = true
		animation_finished.emit(clip)
	if _finished and not hair_moving():
		set_process(false)


func hide_slots(names: PackedStringArray) -> void:
	if _masked_slots == names:
		return
	_masked_slots = names
	_pose_dirty = true
	if _sprite:
		pose(skin, clip, time, facing, eyes, align_to_floor, _grip, _upper_offset, 0.0, Vector2.ZERO, _drawn_hair)


func socket(bone: StringName) -> Transform2D:
	return _sprite.transform * RIG.model_joint(_bones[bone])


func _update_bones() -> void:
	if _sprite.is_visible_in_tree():
		_sprite.update_skeleton(0.0)
	else:
		# Source actors hidden by the 3D bridge still drive furniture and gun sockets.
		_sprite.get_skeleton().update_world_transform(SpineConstant.Physics_Pose)


func ink_bounds() -> Rect2:
	return _sprite.transform * _sprite.get_skeleton().get_bounds()


func ink_bounds_rotated(angle: float) -> Rect2:
	if is_zero_approx(angle):
		return ink_bounds()
	# Ask Spine for the deformed mesh bounds in this direction. Rotating an
	# axis-aligned bounding box would include empty corners near the ground.
	var root: SpineBone = _bones[&"root"]
	var previous := root.get_rotation()
	var origin := Vector2(root.get_x(), -root.get_y())
	root.set_rotation(previous-rad_to_deg(angle))
	var moved := origin.rotated(angle)
	root.set_x(moved.x)
	root.set_y(-moved.y)
	_update_bones()
	var bounds := _sprite.get_skeleton().get_bounds()
	root.set_rotation(previous)
	root.set_x(origin.x)
	root.set_y(-origin.y)
	_update_bones()
	bounds.position += _sprite.position.rotated(angle)
	return bounds

static func atlas_skin(atlas: Texture2D) -> StringName:
	if atlas is AtlasTexture:
		atlas = atlas.atlas
	if atlas == null:
		return &"employee"
	return SKINS.get(atlas.resource_path.get_file().get_basename(), &"employee")


func pose(outfit: StringName, action: StringName, seconds: float,
		view: StringName = &"front", expression: StringName = &"front", ground := false,
		grip: Vector4 = Vector4.INF, upper_offset := Vector3.ZERO, delta := 0.0,
		motion := Vector2.ZERO, hair_copy := PackedVector3Array()) -> void:
	var index := DIRECTION.VIEWS.find(view) if DIRECTION.uses_views(outfit) else -1
	var live_hair := index >= 0 and delta > 0.0
	if _sprite == null:
		_sprite = SpineSprite.new()
		_sprite.set_update_mode(SpineConstant.UpdateMode_Manual)
		# The depth bridge disables processing on passive copies. Spine checks
		# can_process() even for manual mesh uploads. Keep only the renderer
		# eligible so pose() remains the sole animation clock.
		if process_mode == Node.PROCESS_MODE_DISABLED:
			_sprite.process_mode = Node.PROCESS_MODE_ALWAYS
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.set_skeleton_data_res(RIG.DATA)
		add_child(_sprite, false, Node.INTERNAL_MODE_BACK)
		for bone: SpineBone in _sprite.get_skeleton().get_bones():
			_bones[StringName(bone.get_data().get_bone_name())] = bone
	elif not _pose_dirty and outfit == skin and action == clip and seconds == time and view == facing and expression == eyes and ground == align_to_floor and grip == _grip and upper_offset == _upper_offset:
		if live_hair:
			if _direction.has_settled_pose() and motion.is_zero_approx():
				return
		elif hair_copy == _drawn_hair:
			return
	var skel := _sprite.get_skeleton()
	var changed := outfit != skin
	if changed or (_directed and index < 0):
		_direction.reset_dynamics()
	var reset_registration := index >= 0 or _directed or _pose_dirty
	_pose_dirty = false
	_directed = index >= 0
	if changed:
		skel.set_skin_by_name(String(outfit))
	var reset_pose := reset_registration or changed or action != clip
	if reset_pose:
		skel.set_slots_to_setup_pose()
	var releasing_grip := _grip != Vector4.INF and grip == Vector4.INF
	if reset_pose or releasing_grip or _upper_offset != Vector3.ZERO or _shoulder_shift != Vector2.ZERO:
		skel.set_bones_to_setup_pose()
	elif _leg_shift != Vector2.ZERO:
		# Unkeyed thigh translations persist between Spine samples.
		for thigh: SpineBone in [_bones[&"thigh_l"], _bones[&"thigh_r"]]:
			thigh.set_x(thigh.get_data().get_x())
	if changed or view != facing:
		_leg_shift = Vector2.ZERO
		_shoulder_shift = Vector2.ZERO
		if not DIRECTION.uses_views(outfit):
			var bind := Vector2(_bones[&"thigh_l"].get_data().get_x(), _bones[&"thigh_r"].get_data().get_x())
			if SPLIT_BIND.has(outfit):
				var fit: Dictionary = SPLIT_BIND[outfit]
				_leg_shift = Vector2(fit.thigh_x) - bind
				_shoulder_shift = fit.shoulders
			elif view == &"back" and skel.get_attachment_by_slot_name("chest", "back") != null:
				_leg_shift = Vector2.ONE * (RIG.NPC_REAR_WAIST_X - (bind.x + bind.y) * 0.5)
	if action != clip or changed:
		_animation = RIG.DATA.find_animation(String(action))
	if not _directed and (reset_pose or view != facing or expression != eyes):
		var face := String(view)
		if view.begins_with("view_") and expression != &"front":
			face += "_" + String(expression)
		elif view == &"front":
			face = String(expression)
		for slot in ["chest", "head"]:
			var attachment := face if slot == "head" else String(view)
			if skel.get_attachment_by_slot_name(slot, attachment) == null:
				attachment = String(view) if skel.get_attachment_by_slot_name(slot, String(view)) != null else "front"
			skel.set_attachment(slot, attachment)
		if outfit == &"engineer":
			skel.set_attachment("accessory", "helmet")
	skin = outfit
	clip = action
	time = seconds
	facing = view
	eyes = expression
	align_to_floor = ground
	_grip = grip
	_upper_offset = upper_offset
	_animation.apply(skel, seconds, seconds, false, [], 1.0, SpineConstant.MixBlend_Setup, SpineConstant.MixDirection_In)
	if _leg_shift != Vector2.ZERO:
		# Register both whole chains in pelvis space before the billboard mirrors them.
		var left := _bones[&"thigh_l"]
		var right := _bones[&"thigh_r"]
		left.set_x(left.get_x() + _leg_shift.x)
		right.set_x(right.get_x() + _leg_shift.y)
	if _shoulder_shift != Vector2.ZERO:
		for shoulder: SpineBone in [_bones[&"shoulder_l"], _bones[&"shoulder_r"]]:
			shoulder.set_x(shoulder.get_x() + _shoulder_shift.x)
			shoulder.set_y(shoulder.get_y() + _shoulder_shift.y)
	if side_step != Vector4.ZERO:
		_place_ankle(&"thigh_l", &"shin_l", &"foot_l", side_step.x, side_step.y)
		_place_ankle(&"thigh_r", &"shin_r", &"foot_r", side_step.z, side_step.w)
	if seat_heading != Vector2.ZERO and action in [&"sit", &"bench_doze"]:
		_project_seated_pose()
	if grip != Vector4.INF:
		for i in 2:
			var hand := _bones[&"hand_l" if i == 0 else &"hand_r"]
			hand.set_x(hand.get_data().get_x() + grip[i * 2])
			hand.set_y(hand.get_data().get_y() - grip[i * 2 + 1])
	if _directed:
		_direction.apply(skel, _bones, outfit, index, action, expression)
	if stride_soles.is_finite() and action in [&"walk", &"run"]:
		skel.update_world_transform(SpineConstant.Physics_Pose)
		_fit_stride(&"thigh_l", &"shin_l", &"foot_l", Vector2(stride_soles.x, stride_soles.y))
		_fit_stride(&"thigh_r", &"shin_r", &"foot_r", Vector2(stride_soles.z, stride_soles.w))
	if upper_offset != Vector3.ZERO:
		var chest := _bones[&"chest"]
		chest.set_x(chest.get_x() + upper_offset.x)
		chest.set_y(chest.get_y() - upper_offset.y)
		chest.set_rotation(chest.get_rotation() - rad_to_deg(upper_offset.z))
	_drawn_hair = hair_copy
	if _directed:
		if live_hair:
			skel.update_world_transform(SpineConstant.Physics_Pose)
			_drawn_hair = _direction.sample_hair(delta, motion, _bones)
		_direction.deform_hair(skel, _drawn_hair)
	for slot in _masked_slots:
		skel.find_slot(slot).set_attachment(null)
		if _directed:
			for suffix in ["_fore", "_far"]:
				var alternate := skel.find_slot(slot + suffix)
				if alternate:
					alternate.set_attachment(null)
	_update_bones()
	if ground:
		# Bounds are in the native skeleton's Y-down world coordinates in Godot.
		_sprite.position.y = -skel.get_bounds().end.y
	else:
		_sprite.position.y = 0.0
	_version += 1


# Fit each painted strip between its joints. Keep horizontal texels at
# their original width and preserve the knee bend from the sampled clip.
func _fit_stride(thigh: StringName, shin: StringName, foot: StringName, offset: Vector2) -> void:
	var hips := RIG.model_joint(_bones[&"hips"])
	var top := RIG.model_joint(_bones[thigh]).origin
	var knee := RIG.model_joint(_bones[shin]).origin
	var ankle := RIG.model_joint(_bones[foot]).origin
	var bend := knee - top.lerp(ankle, .5)
	var sole := Vector2(_bones[thigh].get_x(), _bones[&"root"].get_world_y()) + offset
	var shoe := sole - Vector2(offset.x * .20, 2.0)
	var joint := top.lerp(shoe, .5) + bend.limit_length(1.2)
	joint.y = clampf(joint.y, top.y + .25, shoe.y - .25)
	var upper := _fit_link(_bones[thigh], hips, (joint - top) / 3.0)
	var lower := _fit_link(_bones[shin], upper, (shoe - joint) / 3.0)
	_fit_link(_bones[foot], lower, (sole - shoe) / 2.0)

func _fit_link(bone: SpineBone, parent_axes: Transform2D, axis: Vector2) -> Transform2D:
	var down := parent_axes.affine_inverse().basis_xform(axis)
	bone.set_rotation(0.0)
	bone.set_shear_y(rad_to_deg(atan2(down.x, down.y)))
	bone.set_scale_y(down.length())
	return Transform2D(parent_axes.x, axis, Vector2.ZERO)

func _place_ankle(thigh: StringName, shin: StringName, foot: StringName, reach: float, lift: float) -> void:
	# Equal length links on the shared humanoid. Let the hips sink as the
	# stance widens. The viewport grounds the lower sole after the solve.
	var length := -_bones[shin].get_data().get_y() * 2.0
	var down := maxf(.1, length - lift)
	var angle := rad_to_deg(atan2(reach, down))
	var bend := rad_to_deg(acos(minf(1.0, Vector2(reach, down).length() / length)))
	_bones[thigh].set_rotation(angle + bend)
	_bones[shin].set_rotation(-2.0 * bend)
	_bones[foot].set_rotation(bend - angle)


func _project_seated_pose() -> void:
	# Project the horizontal thigh reach onto the chair's heading. Keep the
	# shins hanging under the knees, even when the seat turns away from us.
	for side in [&"l", &"r"]:
		var thigh := _bones["thigh_" + side]
		var shin := _bones["shin_" + side]
		var bend := deg_to_rad(thigh.get_rotation())
		var down := thigh.get_rotation() + shin.get_rotation()
		var reach := Vector2(sin(bend) * seat_heading.x,
				cos(bend) + 0.70 * sin(bend) * seat_heading.y)
		var angle := rad_to_deg(atan2(reach.x, maxf(0.12, reach.y)))
		thigh.set_rotation(angle)
		shin.set_rotation(down - angle)
		shin.set_y(shin.get_data().get_y() * reach.length())
	# Pull the far hand in from the armrest as the lap comes into view.
	var lap := maxf(0.0, seat_heading.y)
	var hand := _bones[&"hand_r"]
	hand.set_x(hand.get_x() + 1.8 * seat_heading.x - 2.25 * lap)
	hand.set_y(hand.get_y() - 2.1 * lap)


func reset_hair() -> void:
	_direction.reset_dynamics()
	_drawn_hair = PackedVector3Array()
	_pose_dirty = true

func hair_snapshot(outfit: StringName) -> PackedVector3Array:
	return _drawn_hair if outfit == skin else PackedVector3Array()

func hair_moving() -> bool:
	return _directed and _direction.hair_moving

func get_capture_content_version() -> int:
	return _version


func copy_depth_visual_state_to(copy: Node2D) -> void:
	if not clip.is_empty() and visible:
		copy.seat_heading = seat_heading
		copy.stride_soles = stride_soles
		if copy._masked_slots != _masked_slots:
			copy.hide_slots(_masked_slots)
		copy.pose(skin, clip, time, facing, eyes, align_to_floor, _grip, _upper_offset, 0.0, Vector2.ZERO, _drawn_hair)
