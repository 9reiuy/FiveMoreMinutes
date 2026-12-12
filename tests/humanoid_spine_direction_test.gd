extends SceneTree
## A skin change, blink or action timeline must never substitute a frontal cel
## for a painted side view. Exercise the same display and actor used by directors.
const DISPLAY := preload("res://scripts/story/humanoid_spine_display.gd")
const CATALOG := preload("res://scripts/story/humanoid_spine_facing.gd")
const RIG := preload("res://scripts/story/humanoid_spine.gd")
const ACTOR := preload("res://scenes/story/pixel_actor.tscn")
var errors := 0
var samples := 0

func _initialize() -> void:
	verify.call_deferred()

func check(condition: bool, label: String) -> void:
	if not condition:
		errors += 1
		if errors <= 8: push_error(label)

func label(skel: SpineSkeleton, name: String) -> String:
	var attachment := skel.find_slot(name).get_attachment()
	return attachment.get_attachment_name() if attachment != null else ""

func verify() -> void:
	var rig := DISPLAY.new()
	root.add_child(rig)
	var animations := RIG.DATA.get_animations()
	for skin: StringName in [&"player", &"player2"]:
		for view in [4, 0, 5, 1, 7, 3, 6, 2]:
			for clip: SpineAnimation in animations:
				var name := StringName(clip.get_name())
				rig.pose(skin, name, clip.get_duration() * .39, CATALOG.VIEWS[view])
				var s := rig._sprite.get_skeleton()
				var drawn := CATALOG.ATLAS.art_facing(view, true) if name == &"talk" else int(view)
				var prefix: String = CATALOG.VIEWS[drawn]
				var head_name := label(s, "head")
				check(head_name == prefix or head_name.begins_with(prefix + "_"), "%s %s %s: unexpected head %s" % [skin, name, view, head_name])
				check(label(s, "chest") == prefix, "%s %s lost painted coat" % [skin, name])
				var fore := CATALOG.ATLAS.bangs_layer(drawn)>0
				if skin == &"player2":
					fore = CATALOG.ATLAS.twintail_parts(drawn)[0].layer>0
					check(label(s,"hair_r").is_empty() != label(s,"hair_r_fore").is_empty(), "Lost or double-drawn second pigtail")
				check(label(s,"hair_l_fore" if fore else "hair_l").begins_with("strand_"), "%s %s wrong side of the face for hair" % [skin,view])
				var leftward := drawn in [3,4,5]
				for part in ["thigh_", "shin_", "foot_"]:
					check(label(s,part+"r_far" if leftward else part+"r") == ("back" if CATALOG.ATLAS.is_back(drawn) else "front"), "Wrong boot or draw order")
				samples += 1
		var skel := rig._sprite.get_skeleton()
		rig.pose(skin, &"walk", .02, CATALOG.VIEWS[0])
		var side_step := absf(rig.socket(&"shin_l").origin.x-rig.socket(&"thigh_l").origin.x)
		rig.pose(skin, &"walk", .02, CATALOG.VIEWS[2])
		var front_step := absf(rig.socket(&"shin_l").origin.x-rig.socket(&"thigh_l").origin.x)
		check(side_step > front_step * 2, "Front and side walk use the same leg projection")
		for view in [0, 4]:
			rig.pose(skin, &"blink", .14, CATALOG.VIEWS[view])
			check(label(skel,"head") == "view_%d_closed"%view, "Blink switched to front")
			rig.pose(skin, &"talk", .12, CATALOG.VIEWS[view])
			check(label(skel,"head") == "view_%d_talk"%CATALOG.ATLAS.art_facing(view,true), "Mouth switched to front")
			var collar_x := float(CATALOG.TWIN_COLLAR_X[view] if skin == &"player2" else CATALOG.COLLAR_X[view])
			var collar_y := 9.0 if skin == &"player2" else 11.0
			rig.pose(skin, &"crawl_pull", .14, CATALOG.VIEWS[view])
			var from_head := rig.socket(&"head") * Vector2(collar_x, collar_y)
			var from_chest := rig.socket(&"chest") * Vector2(collar_x, collar_y - 8.)
			check(from_head.distance_to(from_chest) < .02, "Head slides off the collar on %s/%s" % [skin, view])
			rig.pose(skin, &"stand", 0.0, CATALOG.VIEWS[view])
			var neutral := rig.socket(&"hand_l").origin.x
			rig.pose(skin, &"jab_staged", .076, CATALOG.VIEWS[view])
			var reach := rig.socket(&"hand_l").origin.x - neutral
			check(reach * (-1.0 if view==4 else 1.0)>5.0, "Punch crosses backwards on %s/%s" % [skin, view])
			var contact := rig.socket(&"hand_l")
			rig.pose(skin,&"jab_staged",.16,CATALOG.VIEWS[view])
			rig.pose(skin,&"jab_staged",.076,CATALOG.VIEWS[view])
			check(contact.is_equal_approx(rig.socket(&"hand_l")), "Repeated sampling changed the wrist")
		rig.pose(skin,&"sit",.1,CATALOG.VIEWS[4])
		var left_knee := rig.socket(&"shin_l").origin.x - rig.socket(&"thigh_l").origin.x
		rig.pose(skin,&"sit",.1,CATALOG.VIEWS[0])
		var right_knee := rig.socket(&"shin_l").origin.x - rig.socket(&"thigh_l").origin.x
		check(left_knee < -1 and right_knee > 1, "Seated knees do not face the requested side")
	rig.pose(&"employee",&"stand",0.0)
	var normal := rig._sprite.get_skeleton()
	check(label(normal,"head")=="front" and label(normal,"foot_r_far").is_empty() and label(normal,"hair_l_fore").is_empty(), "Skin change retained previous directional layer")
	var actor: PixelActorPerformance = ACTOR.instantiate()
	actor.externally_driven = true
	root.add_child(actor)
	for outfit: StringName in [&"player", &"player2"]:
		actor.spine_skin = outfit
		for right in [false,true]:
			actor.face_right = right
			actor.play(&"walk")
			actor.advance(.07)
			check(actor.spine_view.rig.facing == CATALOG.VIEWS[0 if right else 4], "Director selected front on a side walk")
			var cell: Vector3 = actor.material.get_shader_parameter("pose_cell")
			check(cell.z == 1.0, "An independently painted side was mirrored")
	actor.free()
	rig.free()
	print("Directional poses: %d, errors: %d" % [samples,errors])
	quit(0 if errors==0 else 1)
