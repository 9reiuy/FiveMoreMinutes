extends SceneTree
## All outfits use the same motion, including skins with a fixed sewing offset
## at the shoulders and hips. Compare all joint poses in the common bind.
const DISPLAY := preload("res://scripts/story/humanoid_spine_display.gd")
const RIG := preload("res://scripts/story/humanoid_spine.gd")
const BREATH := preload("res://scripts/story/humanoid_breath.gd")
const CORE := [&"walk", &"run", &"hit_reel", &"hit_fold", &"sit_down", &"sit",
	&"stand_up", &"jump", &"vault", &"reload", &"death_stagger", &"phone_hold"]
const JOINTS := [&"root", &"hips", &"chest", &"head", &"hand_l", &"hand_r",
	&"thigh_l", &"shin_l", &"foot_l", &"thigh_r", &"shin_r", &"foot_r", &"weapon"]

# Measured from the assembled sheets, in Godot's Y-down model space.
const SHOULDER_SHIFT := {
	&"reception": Vector2(0, 1), &"metro_boss": Vector2(-1, 1), &"mannequin": Vector2(1, 0),
}
const HIP_SHIFT := {&"metro_boss": Vector2(0, -1), &"mannequin": Vector2.ONE}

func common_joint(actor: HumanoidSpineDisplay, key: StringName) -> Transform2D:
	var joint := actor.socket(key)
	match key:
		&"hand_l", &"hand_r", &"weapon":
			var shift: Vector2 = SHOULDER_SHIFT.get(actor.skin, Vector2.ZERO)
			joint.origin -= actor.socket(&"chest").basis_xform(shift)
		&"thigh_l", &"shin_l", &"foot_l", &"thigh_r", &"shin_r", &"foot_r":
			var shift: Vector2 = HIP_SHIFT.get(actor.skin, Vector2.ZERO)
			var dx := shift.x if key.ends_with("_l") else shift.y
			joint.origin -= actor.socket(&"hips").basis_xform(Vector2(dx, 0))
	return joint

func _initialize() -> void:
	verify.call_deferred()

func sheet_contacts_ok() -> bool:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.rotation.x = deg_to_rad(-53.0)
	var good := true
	for outfit in [SheetActor3D.SheetKind.TOURIST, SheetActor3D.SheetKind.EMPLOYEE_MEN]:
		var actor := SheetActor3D.new()
		actor.externally_driven = true
		actor.sheet_kind = outfit
		root.add_child(actor)
		actor.play(&"sit_down", .64)
		actor.advance(.65)
		var foot := actor.left_foot.transform
		var chest := actor.torso.position.y
		actor.advance(.55)
		good = good and actor.action == &"sit" and foot.is_equal_approx(actor.left_foot.transform)
		good = good and absf(actor.torso.position.y - chest) > .02 * actor.PIXEL_SIZE
		actor.play(&"stand_up", .34)
		actor.advance(.17)
		good = good and absf(actor._seat_weight - .50) < .01
		actor.advance(.18)
		good = good and not actor.seated and actor.action == &"stand"
		for flip in [false, true]:
			actor.face_right = flip
			actor.play(&"rest")
			actor.advance(1.0)
			actor.align_to_camera(camera)
			var bottom := INF
			var up := camera.global_basis.y
			for part: Sprite3D in [actor.torso, actor.left_hand, actor.right_hand, actor.left_foot, actor.right_foot]:
				for corner in [Vector2(-1,-1), Vector2(-1,1), Vector2(1,-1), Vector2(1,1)]:
					var p: Vector2 = corner * part.texture.get_size() * part.pixel_size * .5
					var point := part.to_global(Vector3(p.x,p.y,0))
					bottom = minf(bottom, (point - actor.global_position).dot(up))
			good = good and absf(bottom) < .001
		actor.queue_free()
	camera.queue_free()
	return good

func verify() -> void:
	var actor := DISPLAY.new()
	root.add_child(actor)
	var clips := RIG.DATA.get_animations()
	var first_skin := true
	var reference := PackedFloat32Array()
	var skins: Array = RIG.DATA.get_skins()
	var poses := 0
	for action: StringName in CORE:
		if not RIG.has_animation(action):
			push_error("Missing humanoid animation " + action)
			quit(1)
			return
	for skin: SpineSkin in skins:
		var sample_index := 0
		var outfit := StringName(skin.get_name())
		for animation: SpineAnimation in clips:
			var action := StringName(animation.get_name())
			for ratio in [0.0, 0.29, 0.64, 1.0]:
				actor.pose(outfit, action, animation.get_duration() * ratio)
				var bounds := actor.ink_bounds()
				if not (bounds.has_area() and bounds.is_finite()):
					push_error("Missing drawable skin at %s / %s" % [outfit, action])
					quit(1)
					return
				for key: StringName in JOINTS:
					var joint := common_joint(actor, key)
					for value: float in [joint.origin.x, joint.origin.y, joint.get_rotation()]:
						if first_skin:
							reference.append(value)
						elif absf(reference[sample_index] - value) > .001:
							push_error("Joint diverged across skins at %s / %s / %s" % [outfit, action, key])
							quit(1)
							return
						sample_index += 1
				poses += 1
		first_skin = false
	# Formal 3D levels hide the source Actor2D and draw a capture copy elsewhere.
	# Its local joints must keep evaluating without the level's world transform.
	actor.hide()
	actor.position = Vector2(732, -864)
	actor.scale = Vector2(-1.3, 1.3)
	actor.pose(&"scientist2", &"bench_doze", .2)
	var seat := actor.socket(&"hips")
	var chest := actor.socket(&"chest")
	actor.pose(&"scientist2", &"bench_doze", .2, &"front", &"front", false, Vector4.INF, Vector3(0, 1, .22))
	if seat.origin.length() > 10 or not seat.is_equal_approx(actor.socket(&"hips")) or absf(actor.socket(&"chest").get_rotation() - chest.get_rotation()) < .15:
		push_error("Hidden seated actor lost its anchor or upper-body response")
		quit(1)
		return
	RIG.sample(&"sit", 0.2)
	var seated_joint := RIG.socket(&"chest")
	var peak := BREATH.pose(1.12)
	if not (peak.x > .80 and peak.x > peak.y and peak.y > peak.z and peak.z > .20
			and BREATH.pose(0.0).is_zero_approx() and BREATH.pose(BREATH.PERIOD).is_zero_approx()
			and RIG.socket(&"chest").is_equal_approx(seated_joint)):
		push_error("Breath channels lost their relative motion or replaced the seated pose")
		quit(1)
		return
	if not sheet_contacts_ok():
		push_error("Passenger seating, rise timing or fallen actor floor contact drifted")
		quit(1)
		return
	print("Retarget OK: %d skins / %d actions / %d sampled poses, Spine breath %s" % [skins.size(), clips.size(), poses, peak])
	actor.queue_free()
	await process_frame
	quit(0)
