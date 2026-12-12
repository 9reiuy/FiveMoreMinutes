extends SceneTree
## Compare joint origins in the pelvis' coordinate system, independently of the
## sampled action and whole-actor mirroring. A repeated turn must never drift.
const DISPLAY := preload("res://scripts/story/humanoid_spine_display.gd")
const RIG := preload("res://scripts/story/humanoid_spine.gd")
const ATLAS := preload("res://scripts/data/player_character_atlas.gd")
const FACING := preload("res://scripts/story/humanoid_spine_facing.gd")
const LEGS := [&"thigh_l", &"shin_l", &"foot_l", &"thigh_r", &"shin_r", &"foot_r"]
const SPLIT_HEIGHTS := {
	&"reception": Vector2i(8, 39), &"metro_boss": Vector2i(9, 37), &"mannequin": Vector2i(8, 34),
}
var failures := 0
var samples := 0

func _initialize() -> void:
	verify.call_deferred()

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		if failures <= 8:
			push_error(description)

func verify() -> void:
	var front := DISPLAY.new()
	var turning := DISPLAY.new()
	root.add_child(front)
	root.add_child(turning)
	for skin: SpineSkin in RIG.DATA.get_skins():
		var outfit := StringName(skin.get_name())
		if FACING.uses_views(outfit): continue
		# Source trousers span columns 13..21 on the standard rear upper.
		var split := SPLIT_HEIGHTS.has(outfit)
		var shift := 0.0 if split else 2.0
		for clip: StringName in [&"stand", &"walk", &"run", &"sit_down", &"jump", &"hit_reel"]:
			for view: StringName in [&"back", &"front", &"back", &"front"]:
				for portion in [0.0, 0.19, 0.47, 0.79]:
					var time := RIG.duration(clip) * float(portion)
					front.pose(outfit, clip, time)
					turning.pose(outfit, clip, time, view)
					var pivot := front.socket(&"hips").affine_inverse()
					for i in LEGS.size():
						var bone: StringName = LEGS[i]
						var neutral := pivot * front.socket(bone).origin
						var actual := pivot * turning.socket(bone).origin
						var expected := neutral + Vector2(shift if view == &"back" else 0.0, 0.0)
						check(actual.distance_to(expected) < .002, "%s %s %s %s hip registration" % [outfit, clip, view, bone])
					check(front.socket(&"chest").is_equal_approx(turning.socket(&"chest")), "Torso moved with feet")
					if split:
						check(front.ink_bounds().is_equal_approx(turning.ink_bounds()), "%s %s changed size on turn" % [outfit, clip])
					if split or view == &"front":
						for hand: StringName in [&"hand_l", &"hand_r"]:
							check(front.socket(hand).is_equal_approx(turning.socket(hand)), "Turning lost the original wrist position")
					samples += 1
	# In both assembled down-left references the top-left of each hand is at
	# x=4 and 19 relative to the upper drawing. The second outfit is one row higher.
	for outfit: StringName in [&"player", &"player2"]:
		var twins := outfit == &"player2"
		for i in 8:
			turning.pose(outfit, &"stand", 0.0, FACING.VIEWS[i])
			var expected := ATLAS.resting_hands(i, twins)
			var upper_origin := Vector2(-16, -37 if twins else -35)
			var skel := turning._sprite.get_skeleton()
			for side in 2:
				var slot := "hand_l" if side == 0 else "hand_r"
				var palm := turning.socket(StringName(slot)).origin - upper_origin
				# The original flat glove starts 3 px before, and 2 px above, its wrist.
				var corner := palm + Vector2(-3, -2)
				var texture_corner := Vector2(expected[side*2], expected[side*2+1])
				check(corner.is_equal_approx(texture_corner), "%s view %s %s misplaced" % [outfit,i,slot])
				var drawn := int(skel.find_slot(slot).get_attachment() != null) + int(skel.find_slot(slot + "_far").get_attachment() != null)
				check(drawn == 1, "Doubled or missing hand")
				if i == 3:
					check(corner.is_equal_approx(Vector2(4 if side == 0 else 19, 24 if twins else 25)), "Assembled hand mismatch")
	verify_split_heights(turning)
	front.free()
	turning.free()
	print("NPC turn samples ", samples, " / two protagonists x eight hand registrations; failures ", failures)
	quit(0 if failures == 0 else 1)

func verify_split_heights(actor: HumanoidSpineDisplay) -> void:
	var only_chest := PackedStringArray(LEGS)
	only_chest.append_array(PackedStringArray(["hand_l", "hand_r", "head"]))
	for outfit: StringName in SPLIT_HEIGHTS:
		var expected: Vector2i = SPLIT_HEIGHTS[outfit]
		for eyes: StringName in [&"front", &"blink", &"closed"]:
			for view: StringName in [&"front", &"back", &"front"]:
				actor.pose(outfit, &"stand", 0.0, view, eyes)
				actor.hide_slots(PackedStringArray(["chest", "head", "hand_l", "hand_r"]))
				var sole := actor.ink_bounds().end.y
				actor.hide_slots(only_chest)
				var jacket := actor.ink_bounds()
				var label := "%s %s %s" % [outfit, view, eyes]
				check(is_equal_approx(sole - jacket.end.y, 5.0), label + " needs five visible leg rows")
				check(is_equal_approx(jacket.size.y, expected.x), label + " jacket lost painted rows")
				actor.hide_slots(PackedStringArray())
				check(is_equal_approx(sole - actor.ink_bounds().position.y, expected.y), label + " head overlaps the collar")
