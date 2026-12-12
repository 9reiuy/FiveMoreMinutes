extends SceneTree
## Exercise the passive copy drawn by the 3D levels. A correct source skeleton
## alone cannot detect a lost roll subtree or a mesh frozen on its first pose.
const BRIDGE := preload("res://scripts/dream/dream_3d_actor_depth_bridge.gd")
const DISPLAY := preload("res://scripts/story/humanoid_spine_display.gd")
const ROLL := preload("res://scripts/entities/player_dive_roll_art.gd")
const SECOND := preload("res://art/Dream/dream_chr2_32x32.png")
var bridge := BRIDGE.new()
var capture := SubViewport.new()
var failures := 0
var rendered := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		if failures <= 8:
			push_error(label)

func sample(source: Node2D, copy: Node2D) -> int:
	bridge._sync_node(source, copy, false, true)
	if DisplayServer.get_name() == "headless":
		return 0
	await RenderingServer.frame_post_draw
	var image := capture.get_texture().get_image()
	check(image.get_used_rect().has_area(), "Actor missing from depth capture")
	rendered += 1
	return hash(image.get_data())

func check_crawl(rig: HumanoidSpineDisplay, replica: HumanoidSpineDisplay) -> void:
	const CRAWL := preload("res://scripts/entities/employee_wounded_crawl.gd")
	# Match the two phases of the actual movement controller. The hand must
	# stay planted in world space while the knee folds and the hips advance.
	for view in [&"front", &"back"]:
		var span := CRAWL.STRIDE_SECONDS
		var lowest := INF
		var highest := -INF
		var farthest := -INF
		var nearest := INF
		for stroke in [Vector2(0.42, 0.73), Vector2(1.54, 1.79)]:
			var planted := INF
			for i in 7:
				var t := lerpf(stroke.x, stroke.y, i / 6.0) * span * 0.5
				rig.pose(&"employee", &"crawl_pull", t, view, &"front", true)
				await sample(rig, replica)
				var hand := replica.socket(&"hand_l").origin
				var head := replica.socket(&"head")
				var knee := replica.socket(&"shin_l").origin
				var hip := replica.socket(&"hips").origin
				var contact := hand.x - CRAWL._distance(t)
				if i == 0:
					planted = contact
				check(absf(contact - planted) < 0.2 and absf(hand.y + 2.0) < 0.6, "Support hand skates or leaves the floor")
				check(hand.x < head.origin.x - 5.0 and head.origin.y < hip.y - 8.0 and absf(head.get_rotation()) < 0.6,
						"Crawl turned into a side-lying pose")
				lowest = minf(lowest, head.origin.y)
				highest = maxf(highest, head.origin.y)
				nearest = minf(nearest, knee.x - hip.x)
				farthest = maxf(farthest, knee.x - hip.x)
		check(highest - lowest > 1.0 and farthest - nearest > 2.0, "Missing head lift or knee tuck")
		rig.pose(&"employee", &"crawl_settle", 0.4 * CRAWL.REST_SECONDS, view, &"front", true)
		var talking := rig.socket(&"head").origin.y
		rig.pose(&"employee", &"crawl_settle", CRAWL.REST_SECONDS, view, &"closed", true)
		check(rig.socket(&"head").origin.y > talking + 1.0, "Dialogue has already collapsed to the last pose")


func run() -> void:
	capture.size = Vector2i(96, 96)
	capture.disable_3d = true
	capture.transparent_bg = true
	capture.world_2d = World2D.new()
	capture.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(capture)
	var hidden := Node2D.new()
	hidden.hide()
	root.add_child(hidden)
	for atlas: Texture2D in [ROLL.ATLAS.ART, SECOND]:
		var roll := ROLL.new()
		roll.name = "RollSkeleton"
		roll.bind(atlas)
		roll.position = Vector2(48, 70)
		hidden.add_child(roll)
		var copy := bridge._make_visual_copy(roll)
		capture.add_child(copy)
		for facing in 8:
			roll.sample(facing, ROLL.Cel.PUSH, 0.04)
			var push := await sample(roll, copy)
			roll.sample(facing, ROLL.Cel.BACK, 0.22)
			var back := await sample(roll, copy)
			check(copy.find_children("*", "Sprite2D", true, false).size() == 6,
					"Roll lost body, fringe or legs on view %d" % facing)
			check(rendered == 0 or push != back, "Roll capture did not turn on view %d" % facing)
		copy.free()
		roll.free()
	var rig := DISPLAY.new()
	rig.name = "Actor"
	rig.position = Vector2(48, 70)
	hidden.add_child(rig)
	var replica := bridge._make_visual_copy(rig) as HumanoidSpineDisplay
	capture.add_child(replica)
	for seated in [false, true]:
		var skin := &"scientist2" if seated else &"employee"
		rig.pose(skin, &"bench_doze" if seated else &"crawl_lower", 0.0, &"back", &"front", true)
		var before := await sample(rig, replica)
		rig.pose(skin, &"bench_doze" if seated else &"crawl_pull", 0.4, &"front", &"front", true)
		var after := await sample(rig, replica)
		check(not replica.can_process() and replica._sprite.can_process(), "Only the manual renderer may run")
		check(rendered == 0 or before != after, "Frozen chair or crawl mesh on %s" % skin)
	await check_crawl(rig, replica)
	for heading in [Vector2.UP, Vector2.LEFT, Vector2.DOWN]:
		rig.seat_heading = heading
		rig.pose(&"scientist2", &"bench_doze", 0.0)
		await sample(rig, replica)
		var thigh := replica.socket(&"thigh_l").origin
		var knee := replica.socket(&"shin_l").origin
		check(replica.seat_heading == heading and absf(knee.x - thigh.x - 3.0 * heading.x) < 0.2,
				"Chair turn lost the projected knee on the rendered copy")
	print("HUMANOID_CAPTURE two outfits x eight directions, crawl, chair, rendered=", rendered, " failures=", failures)
	bridge.free()
	hidden.free()
	capture.free()
	quit(0 if failures == 0 else 1)
