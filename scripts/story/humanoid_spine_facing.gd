extends RefCounted
## Register the original player drawings to the shared animated joints. The
## direction is a camera-space octant, in the same order as the gameplay atlas.
const ATLAS := preload("res://scripts/data/player_character_atlas.gd")
const VIEWS: Array[StringName] = [&"view_0", &"view_1", &"view_2", &"view_3", &"view_4", &"view_5", &"view_6", &"view_7"]
const DYNAMICS := preload("res://scripts/entities/player_hair_dynamics.gd")
const SIDES := ["l", "r"]
const LEG_PARTS := ["thigh_", "shin_", "foot_"]
# Collar centres inside the artist's coat at the upper/chest cut, in source pixels.
const COLLAR_X := [2.0, 1.0, -.5, -1.0, -2.0, 1.5, .5, -1.5]
const TWIN_COLLAR_X := [1.5, 1.5, 0.0, -1.5, -1.5, -1.5, 0.0, 1.5]

var _outfit: StringName
var _index := -1
var _feet := Vector2.ZERO
var _collar := Vector2.ZERO
var _resting_hand_shift := Vector4.ZERO
var _leftward := false
var _back := false
var _reach := 1.0
var _depth := 0.0
var _hair: Array[Dictionary] = []
var _springs: Array[DYNAMICS] = []
var _last_roots := PackedVector2Array()
var _physics_view := -1
var hair_moving := false

static func uses_views(outfit: StringName) -> bool:
	return outfit == &"player" or outfit == &"player2"


static func faces_right(index: int) -> bool:
	return index in [ATLAS.Facing.RIGHT, ATLAS.Facing.DOWN_RIGHT, ATLAS.Facing.UP_RIGHT]


func _configure(outfit: StringName, index: int) -> void:
	_outfit = outfit
	_index = index
	var twins := outfit == &"player2"
	var painted := ATLAS.art_facing(index, twins)
	_leftward = painted in [ATLAS.Facing.DOWN_LEFT, ATLAS.Facing.LEFT, ATLAS.Facing.UP_LEFT]
	_back = ATLAS.is_back(painted)
	var end_on := painted in [ATLAS.Facing.DOWN, ATLAS.Facing.UP]
	var profile := painted in [ATLAS.Facing.LEFT, ATLAS.Facing.RIGHT]
	_reach = 1.0 if profile else (.18 if end_on else .76)
	_depth = 0.0 if profile else (.58 if end_on else .29) * (-1.0 if _back else 1.0)
	_collar = Vector2(TWIN_COLLAR_X[painted] if twins else COLLAR_X[painted], -9.0 if twins else -11.0)
	var foot_x := ATLAS.foot_offset(painted, twins).x - 1.0
	_feet.x = foot_x + ATLAS.standing_foot_adjustment(painted, true, twins).x
	_feet.y = foot_x + ATLAS.standing_foot_adjustment(painted, false, twins).x + int(twins)
	# Register the two arms to this particular coat before the motion is drawn.
	var hand_top := 25.0 if twins else 23.0
	_resting_hand_shift = ATLAS.resting_hands(painted, twins) - Vector4(5, hand_top, 20, hand_top)
	_hair.clear()
	if twins:
		for strand in ATLAS.twintail_parts(painted):
			var rect: Rect2 = strand.region
			var offset: Vector2 = strand.offset
			_hair.append({"label": "strand_%d_%d%s" % [rect.position.x, rect.position.y, "_flip" if strand.mirrored else ""],
				"root": Vector2(offset.x + rect.size.x * .5 - 16.0, 37.0 - offset.y - 23.0),
				"size": rect.size, "front": strand.layer > 0})
	else:
		var root := ATLAS.bangs_root(painted)
		var flip := ATLAS.bangs_mirrored(painted)
		_hair.append({"label": "strand_46_43_flip" if flip else "strand_46_43",
			"root": Vector2(root.x - 16.0 + (-1.0 if flip else 1.0), 35.0 - root.y - 23.0),
			"size": ATLAS.BANGS_REGION.size, "front": ATLAS.bangs_layer(painted) > 0})


func reset_dynamics() -> void:
	_springs.clear()
	_last_roots.clear()
	_physics_view = -1
	hair_moving = false

func has_settled_pose() -> bool:
	return _physics_view == _index and not hair_moving

func _ensure_springs() -> void:
	while _springs.size() < _hair.size():
		_springs.append(DYNAMICS.new())
		_last_roots.append(Vector2.ZERO)

func sample_hair(delta: float, motion: Vector2, bones: Dictionary[StringName, SpineBone]) -> PackedVector3Array:
	_ensure_springs()
	var angles := PackedVector3Array()
	hair_moving = false
	for i in _hair.size():
		var spring := _springs[i]
		var root := bones[StringName("hair_" + SIDES[i])]
		var anchor := Vector2(root.get_world_x(), root.get_world_y())
		# Changing drawings re-registers the anchor. Only the turn itself feeds
		# inertia; the distance between two painted attachment points does not.
		var local_velocity := Vector2.ZERO
		if _physics_view == _index and delta > 0.0:
			local_velocity = ((anchor - _last_roots[i]) / delta).limit_length(360.0)
		_last_roots[i] = anchor
		spring.advance(delta, motion + local_velocity, _index * PI / 4.0, 1.0, false, true, true)
		angles.append(spring.segment_angles)
		hair_moving = hair_moving or not spring.previous_velocity.is_zero_approx() or spring.bend != 0.0 \
				or spring.bend_velocity != 0.0 or not spring.segment_angles.is_zero_approx() \
				or not spring.segment_velocities.is_zero_approx()
	_physics_view = _index
	return angles

func deform_hair(skel: SpineSkeleton, angles: PackedVector3Array) -> void:
	if not angles.is_empty():
		_ensure_springs()
	for i in _hair.size():
		var strand := _hair[i]
		var slot := skel.find_slot("hair_" + SIDES[i] + ("_fore" if strand.front else ""))
		if i >= angles.size() or angles[i].is_zero_approx():
			slot.set_deform(PackedFloat32Array())
			continue
		var strip := _springs[i].ribbon(angles[i], strand.size)
		# Spine's unweighted deform stores complete local X/Y-up vertices.
		# Its contour runs down the left edge and back up the right edge.
		var rows := DYNAMICS.RENDER_STEPS + 1
		var vertices := PackedFloat32Array()
		vertices.resize(rows * 4)
		for row in rows:
			var left := strip[2 * row]
			var right := strip[2 * row + 1]
			var right_index := 2 * (rows * 2 - 1 - row)
			vertices[2 * row] = left.x
			vertices[2 * row + 1] = -left.y
			vertices[right_index] = right.x
			vertices[right_index + 1] = -right.y
		slot.set_deform(vertices)

func _project_limbs(bones: Dictionary[StringName, SpineBone]) -> void:
	# A forward step or punch travels partly into depth in a three-quarter
	# drawing. Retain the hip/shoulder pivots and shorten only the reach.
	for side: String in SIDES:
		var thigh := bones[StringName("thigh_" + side)]
		var knee := bones[StringName("shin_" + side)]
		var ankle := bones[StringName("foot_" + side)]
		var hip_angle := thigh.get_rotation() - thigh.get_data().get_rotation()
		var step := sin(deg_to_rad(hip_angle)) * absf(knee.get_data().get_y())
		knee.set_y(knee.get_y() - step * _depth)
		for bone: SpineBone in [thigh, knee, ankle]:
			var bind := bone.get_data()
			bone.set_x(lerpf(bind.get_x(), bone.get_x(), _reach))
			bone.set_rotation(lerpf(bind.get_rotation(), bone.get_rotation(), _reach))
			bone.set_shear_y(lerpf(bind.get_shear_y(), bone.get_shear_y(), _reach))
		var hand := bones[StringName("hand_" + side)]
		var dx := hand.get_x() - hand.get_data().get_x()
		hand.set_x(hand.get_data().get_x() + dx * _reach)
		hand.set_y(hand.get_y() - dx * _depth)


func _relayer(skel: SpineSkeleton, from: String, to: String) -> void:
	var slot := skel.find_slot(from)
	skel.find_slot(to).set_attachment(slot.get_attachment())
	slot.set_attachment(null)


func apply(skel: SpineSkeleton, bones: Dictionary[StringName, SpineBone], outfit: StringName,
		view: int, action: StringName, expression: StringName) -> void:
	# Talking uses the nearest hand-painted speech angle for both mouth frames.
	# This is also the rule used by the live player.
	var index := ATLAS.art_facing(view, true) if action == &"talk" else view
	if index != _index or outfit != _outfit:
		_configure(outfit, index)
	var side_stride := action in [&"walk", &"run"] and view in [ATLAS.Facing.LEFT, ATLAS.Facing.RIGHT]
	# The second outfit borrows a 3/4 drawing to look sideways. The feet
	# still take a full lateral step in that direction, just as in gameplay.
	if not side_stride and _depth != 0.0 and action in [&"walk", &"run", &"sit", &"sit_down", &"stand_up", &"bench_doze", &"jump", &"vault", &"jab_staged", &"cross_staged", &"uppercut_staged", &"kick", &"throw"]:
		_project_limbs(bones)
	var crawl := action in [&"crawl_lower", &"crawl_pull", &"crawl_settle"]
	var reverse_pose := faces_right(index) if crawl or action in [&"gun_breathe", &"gun_ready_up"] else _leftward
	if reverse_pose:
		# Reflect motion about each bone's own bind position. Skin vertices and
		# the original left/right pixels always retain their handedness.
		for name in bones:
			if name in [&"gesture", &"view_depth"]:
				continue
			var bone := bones[name]
			var bind := bone.get_data()
			bone.set_x(2.0 * bind.get_x() - bone.get_x())
			bone.set_rotation(2.0 * bind.get_rotation() - bone.get_rotation())
			bone.set_shear_y(2.0 * bind.get_shear_y() - bone.get_shear_y())
	# Turn the original head at its collar, keeping the painted join attached.
	# The head's parent is five pixels closer to the collar in setup pose.
	for name: StringName in [&"neck", &"head"]:
		var joint := bones[name]
		if crawl and name == &"head":
			# NPC crawl keys position the chin explicitly. These two painted
			# outfits instead pivot the same tilt at their own collar pixels.
			joint.set_x(joint.get_data().get_x())
			joint.set_y(joint.get_data().get_y())
		var pivot := _collar + (Vector2(0, 5) if name == &"neck" else Vector2.ZERO)
		var angle := deg_to_rad(joint.get_rotation() - joint.get_data().get_rotation())
		var shift := pivot - pivot.rotated(angle)
		joint.set_x(joint.get_x() + shift.x)
		joint.set_y(joint.get_y() + shift.y)
	var face := String(VIEWS[index])
	var eye: String = expression
	if action == &"blink":
		eye = ["front","blink","closed"][clampi(roundi(bones[&"gesture"].get_x()),0,2)]
	elif action == &"talk":
		eye = "talk" if roundi(bones[&"gesture"].get_x()) != 0 else "front"
	var head := face + "_" + eye if eye != "front" and not _back else face
	if skel.get_attachment_by_slot_name("head", head) == null:
		head = face
	skel.set_attachment("head", head)
	skel.set_attachment("chest", face)
	for i in 2:
		var side: String = SIDES[i]
		var thigh := bones[StringName("thigh_" + side)]
		thigh.set_x(thigh.get_x() + _feet[i])
		var shoulder := bones[StringName("shoulder_" + side)]
		shoulder.set_x(shoulder.get_x() + _resting_hand_shift[2*i])
		shoulder.set_y(shoulder.get_y() - _resting_hand_shift[2*i+1])
		if _back:
			for part: String in LEG_PARTS:
				skel.set_attachment(part + side, "back")
		var slot := "hair_" + side
		if i >= _hair.size():
			skel.find_slot(slot).set_attachment(null)
			continue
		var strand := _hair[i]
		var hair_bone := bones[StringName(slot)]
		var target: Vector2 = strand.root
		var bind := hair_bone.get_data()
		hair_bone.set_x(hair_bone.get_x() + target.x - bind.get_x())
		hair_bone.set_y(hair_bone.get_y() + target.y - bind.get_y())
		skel.set_attachment(slot, strand.label)
		if strand.front:
			_relayer(skel, slot, slot + "_fore")
	if _leftward:
		for part: String in LEG_PARTS:
			_relayer(skel, part + "r", part + "r_far")
	for i in 2:
		if ATLAS.palm_behind_coat(ATLAS.art_facing(index, outfit == &"player2"), i == 0):
			var slot := "hand_" + String(SIDES[i])
			_relayer(skel, slot, slot + "_far")
