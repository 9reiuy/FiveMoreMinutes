extends SceneTree
## Exercise the live player controller and inspect its eight painted views.
const PROLOGUE := preload("res://scenes/levels/prologue/PrologueWorld.tscn")
const ATLAS := preload("res://scripts/data/player_character_atlas.gd")
const GAIT := preload("res://scripts/story/pixel_actor_gait.gd")
const DT := 1.0 / 60.0
var checks := 0
var failures := 0
var world: Node3D
var rei: CharacterBody2D
var bridge: Node3D
var camera: Camera3D
var images := {}

func _initialize() -> void:
	call_deferred("run")

func quiet() -> bool:
	if AudioServer.is_bus_mute(0) and AudioServer.get_driver_name() == "Dummy":
		return true
	AudioServer.set_bus_mute(0, true)
	push_error("Private test profile was not muted")
	quit(8)
	return false

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)

func frames(count: int) -> void:
	for i in count:
		await process_frame

func physical_key(key: Key, pressed: bool, ctrl_held := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	event.ctrl_pressed = ctrl_held
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func opaque(sprite: Sprite2D) -> Image:
	if not images.has(sprite.texture):
		images[sprite.texture] = sprite.texture.get_image()
	return images[sprite.texture]

func sole(boot: Sprite2D, to_upright: Transform3D) -> float:
	var rect := boot.get_rect()
	var low := -INF
	for corner: Vector2 in [rect.end, Vector2(rect.position.x, rect.end.y)]:
		var point := boot.to_global(corner) - Vector2(bridge.render_viewport.size) * 0.5
		var upright := to_upright * (Vector3(point.x, -point.y, 0.0) / 32.0)
		low = maxf(low, -upright.y * 32.0)
	return low

func shoe_x(boot: Sprite2D) -> float:
	var rect := boot.get_rect()
	var local := boot.to_global(Vector2(rect.get_center().x, rect.end.y)) - Vector2(bridge.render_viewport.size) * .5
	var point: Vector3 = bridge.actor_sprite.global_transform * (Vector3(local.x, -local.y, 0.0) / 32.0)
	return camera.unproject_position(point).x

func foot_follows_hem(boot: Sprite2D, upper: Sprite2D) -> bool:
	var foot := opaque(boot)
	var jacket := opaque(upper)
	var to_upper := upper.global_transform.affine_inverse() * boot.global_transform
	for y in 4:
		for x in foot.get_width():
			if foot.get_pixel(x,y).a < .5:
				continue
			var mapped := to_upper * (Vector2(x+.5,y+.5) + boot.get_rect().position) - upper.get_rect().position
			var texel := Vector2i(mapped.floor())
			for dy in range(-1,2):
				for dx in range(-1,2):
					var p := texel + Vector2i(dx,dy)
					if Rect2i(Vector2i.ZERO,jacket.get_size()).has_point(p) and jacket.get_pixelv(p).a >= .5:
						return true
	return false

func check_support(count: int, running: bool) -> float:
	var stride: RefCounted = rei.walk_run_pose
	var boots := [bridge.render_root.get_node(^"CharacterVisual/LeftFoot"), bridge.render_root.get_node(^"CharacterVisual/RightFoot")]
	var plants := [0, 0]
	var planted := -1
	var pin := 0.0
	var max_slip := 0.0
	var previous: float = stride.cycles
	var peak_step := 0.0
	# A normal walk must hold from touchdown right up to the next step.
	var half_window := .08 if running else .25
	for i in count:
		await process_frame
		# The bridge draws in _process. Read the shoe after that pose is
		# applied and before the next physics tick advances the stride.
		await physics_frame
		peak_step = maxf(peak_step, absf(stride.cycles - previous))
		previous = stride.cycles
		var phase := fposmod(stride.cycles, 1.0)
		var side := 0 if phase < .5 else 1
		if i < (16 if running else 8) or absf(phase - .25 - side * .5) > half_window:
			planted = -1
			continue
		var x := shoe_x(boots[side])
		if planted != side:
			planted = side
			pin = x
		else:
			plants[side] += 1
			max_slip = maxf(max_slip, absf(x - pin))
	var minimum := 2 if running else 20
	check(plants[0] >= minimum and plants[1] >= minimum and max_slip < .25,
		"Supporting shoes stay put during %s (samples %s, drift %.3f)" % [stride.action, plants, max_slip])
	print("SUPPORT ",stride.action," samples=",plants," slip_px=",max_slip)
	return peak_step

func check_walk_transfer() -> void:
	# Span alone cannot catch a hop. Check both shoes' movement during the
	# handover and the arm that leads when each foot is out front.
	const SAMPLES := 512
	var previous := GAIT.stride_reach(0.0, GAIT.PLANTED_WALK_DISTANCE, 0.0)
	var together := 0.0
	var lifted_together := false
	var wrong_arm := false
	var high := Vector2.ZERO
	var max_reach := 0.0
	var max_slide := 0.0
	var one_sided := false
	for i in range(1, SAMPLES + 1):
		var t := float(i) / SAMPLES
		var reach := GAIT.stride_reach(t, GAIT.PLANTED_WALK_DISTANCE, 0.0)
		max_reach = maxf(max_reach, maxf(absf(reach.x), absf(reach.y)))
		# Neither leg should be left under the torso at full extension.
		if absf(reach.x - reach.y) > 6.0:
			one_sided = one_sided or reach.x * reach.y >= 0.0 or minf(absf(reach.x), absf(reach.y)) < 2.0
		var velocity := (reach - previous) * SAMPLES / GAIT.PLANTED_WALK_DISTANCE
		var support := velocity.x if t <= .5 else velocity.y
		max_slide = maxf(max_slide, absf(1.0 + support))
		together = maxf(together, minf(velocity.x, velocity.y))
		previous = reach
		var soles := GAIT.route_soles(t, false, 1.0)
		high = high.max(Vector2(-soles.y, -soles.w))
		lifted_together = lifted_together or maxf(soles.y, soles.w) < -.001
		var hands := GAIT.stride_hands(t, false, GAIT.RIG.hands(), 1.0)
		if absf(reach.x - reach.y) > 1.0:
			wrong_arm = wrong_arm or (hands.x - hands.z) * (reach.x - reach.y) >= 0.0
	check(together < .4, "Walk hands off without propelling both shoes forward together (%.3f)" % together)
	check(not lifted_together and minf(high.x, high.y) > 1.6 and maxf(high.x, high.y) < 2.1,
			"Each shoe lifts a little while the other stays down (%s)" % high)
	check(max_slide < .0001, "Planted foot counters the entire ground displacement (%.6f)" % max_slide)
	check(is_equal_approx(max_reach, 3.8) and not one_sided, "Both ankles share a short side step (peak %.2f)" % max_reach)
	var front := GAIT.route_soles(.25, false, 0.0)
	check(is_zero_approx(front.y) and is_equal_approx(front.w, -1.08), "Profile tuck leaves the forward walk unchanged")
	check(not wrong_arm, "Opposite hand leads each walking step")

func run() -> void:
	if not quiet(): return
	root.get_node("SettingsManager").settings_loaded.connect(quiet)
	check_walk_transfer()
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	# The long aisle in 0-3 has space for a full walk, sprint and wall stop.
	world = PROLOGUE.instantiate()
	world.generate_on_ready = false
	world.spawn_content = false
	world.persist_profile = false
	world.story_mode = true
	var aisle := (Vector2(world.STORAGE_OFFSET) + Vector2(6.42, 2.62)) * 32.0
	world.story_checkpoint = {"level": 3, "position": [aisle.x, aisle.y]}
	root.add_child(world)
	await frames(2)
	check(world.regenerate(31113) and world.current_room_id == world.STORAGE_ROOM_ID, "Restored the 0-3 aisle")
	world._finish_opening_time()
	await frames(2)
	world._get_dream_time_controller().set_slow_time_enabled(false)
	Engine.time_scale = 1.0
	rei = world.player
	bridge = world.player_depth_bridge
	camera = world.camera_3d
	rei.set_meta(&"aim_direction_override",Vector2.RIGHT)
	rei.invulnerability_left = 0.0
	rei.equip_weapon("",world.config)
	var start := rei.global_position
	rei.reset_physics_interpolation()
	world._update_camera_and_actor_projection(0.0)
	world.set_process(false)
	world.set_physics_process(false)

	var move_heading: Vector2 = rei._camera_relative_movement_input(Vector2.RIGHT)
	var wall := StaticBody2D.new()
	wall.collision_layer = 4
	wall.collision_mask = 0
	wall.position = world.collision_root.to_local(start + move_heading * 275.0)
	wall.rotation = move_heading.angle()
	var guard := CollisionShape2D.new()
	var panel := RectangleShape2D.new()
	panel.size = Vector2(6,110)
	guard.shape = panel
	wall.add_child(guard)
	world.collision_root.add_child(wall)
	await frames(12)
	physical_key(KEY_CTRL, true)
	check(Input.is_action_pressed(&"walk_modifier"),"Physical Ctrl reaches the walk action")
	physical_key(KEY_D, true, true)
	var stride: RefCounted = rei.walk_run_pose
	# Cover two locks per shoe and leave both running contacts after the blend.
	await check_support(62, false)
	var walk_speed: float = rei._time_locomotion_speed
	var walk_cycles: float = stride.cycles
	check(stride.action==&"walk" and absf(walk_speed - rei.movement_speed * rei.WALK_RUN.WALK_SPEED_RATIO) < .02,
		"Ctrl walk speed follows the compact foot travel")
	var walked := (rei.global_position - start).dot(move_heading)
	var walk_steps: float = walk_cycles * 2.0 * walk_speed / maxf(walked, .001)
	check(absf(walk_steps - 3.7333) < .02, "Walk cadence at full Ctrl speed (%.2f steps/s)" % walk_steps)
	check(walked > 25.0 and absf(walked - walk_cycles * 15.2) < .02 and stride.flight_pixels == 0.0,
		"Walk advances across the floor with no flight (%.2f px)" % walked)
	physical_key(KEY_CTRL, false)
	check(not Input.is_action_pressed(&"walk_modifier"),"Releasing Ctrl clears the modifier")
	const RUN_TICKS := 48
	var largest_jump := await check_support(RUN_TICKS, true)
	var run_speed: float = rei._time_locomotion_speed
	check(stride.action==&"run" and run_speed>rei.movement_speed*.99,"Release Ctrl to run at the original maximum speed")
	var run_cycles: float = stride.cycles - walk_cycles
	var cycle_start: float = stride.cycles
	await frames(4)
	var run_steps: float = (stride.cycles - cycle_start) * 2.0 / (4.0 * DT)
	check(run_steps > walk_steps and run_steps <= 4.8, "Steady run cadence (%.2f steps/s)" % run_steps)
	var steady_run: float = run_speed * DT * RUN_TICKS / GAIT.RUN_DISTANCE
	check(absf(run_cycles - steady_run) < .2 and largest_jump <= run_speed * DT / GAIT.RUN_DISTANCE + .001,
		"Walk/run keeps step phase continuous as stride length changes (%.3f cycles, peak %.3f)" % [run_cycles, largest_jump])
	await frames(105)
	var blocked_at := rei.global_position
	var reached := (blocked_at - start).dot(move_heading)
	await frames(20)
	check(stride.action.is_empty() and rei._time_locomotion_speed < .01
		and rei.global_position.distance_to(blocked_at) < .01 and reached > 237.0 and reached < 275.0,
		"Holding move at a real wall stops both steps and displacement (reached %.2f, speed %.2f)" % [
			reached, rei._time_locomotion_speed])
	physical_key(KEY_D, false)
	rei.set_physics_process(false)
	rei.global_position = start + Vector2(110,0)
	world._update_camera_and_actor_projection(0.0)

	var worst_floor_error := 0.0
	var foot_orphans := 0
	var wrong_facing := 0
	var right_tilt := 0.0
	var left_tilt := 0.0
	var max_walk_tilt := 0.0
	var peak_flight := 0.0
	var worst_vertical_step := 0.0
	var walk_span := 0.0
	var longest_leg := 0.0
	var passing_poses := 0
	var least_clearance := INF
	var run_span := 0.0
	var pose_times: Array[float] = []
	var body_copy: Node2D = bridge.render_root.get_node(^"CharacterVisual")
	var left := body_copy.get_node(^"LeftFoot") as Sprite2D
	var right := body_copy.get_node(^"RightFoot") as Sprite2D
	var upper := body_copy.get_node(^"BodyPivot/Head") as Sprite2D
	for facing in 8:
		var screen_dir := Vector2.from_angle(facing * TAU / 8.0)
		var heading: Vector2 = rei._camera_relative_movement_input(screen_dir)
		rei.set_meta(&"aim_direction_override",heading)
		stride.reset()
		var previous_y := 0.0
		for frame_no in 100:
			var travelled: Vector2 = heading * rei.movement_speed * (rei.WALK_RUN.WALK_SPEED_RATIO if frame_no<45 else 1.0)
			rei._update_direction_animation(travelled,DT,travelled,frame_no<45)
			var started := Time.get_ticks_usec()
			bridge._process(0.0)
			pose_times.append(float(Time.get_ticks_usec()-started)/1000.0)
			var plane: Transform3D = bridge.attachment_sprite.global_transform.affine_inverse() * bridge.actor_sprite.global_transform
			var head := upper.to_global(upper.get_rect().get_center()) - Vector2(bridge.render_viewport.size) * .5
			var head_y := (plane * (Vector3(head.x, -head.y, 0.0) / 32.0)).y * 32.0
			if frame_no > 0:
				worst_vertical_step = maxf(worst_vertical_step, absf(head_y - previous_y))
			previous_y = head_y
			if facing == 0 or facing == 4:
				var span := absf(shoe_x(left) - shoe_x(right))
				if frame_no >= 10 and frame_no < 45:
					walk_span = maxf(walk_span, span)
					for boot: Sprite2D in [left, right]:
						var leg := boot.transform.y * boot.get_rect().size.y
						longest_leg = maxf(longest_leg, leg.length() / boot.get_rect().size.y)
					if span <= 1.5:
						var heights := sole(left, plane) - sole(right, plane)
						least_clearance = minf(least_clearance, absf(heights))
						# Check each passing shoe for both screen directions.
						passing_poses |= 1 << ((2 if facing == 4 else 0) + int(heights > 0.0))
				elif frame_no > 60:
					run_span = maxf(run_span, span)
			# Both foot contacts are on the ground, at different depths on the projected floor.
			var bottom := maxf(sole(left,plane) - stride.sole_depth.x, sole(right,plane) - stride.sole_depth.y)
			var expected_bottom: float = bridge.viewport_offset.y - float(bridge.render_viewport.size.y) * .5 \
				+ bridge.body_contact_local.y - stride.flight_pixels * rei.character_visual_scale
			worst_floor_error=maxf(worst_floor_error,absf(bottom-expected_bottom))
			if not foot_follows_hem(left,upper) or not foot_follows_hem(right,upper):
				foot_orphans += 1
			if (upper.texture as AtlasTexture).region != ATLAS.upper_region(facing,rei.player_head_frame_index):
				wrong_facing += 1
			var angle := rad_to_deg(stride.card_pose.get_rotation())
			if frame_no<45: max_walk_tilt=maxf(max_walk_tilt,absf(angle))
			if frame_no>60:
				right_tilt=maxf(right_tilt,angle)
				left_tilt=minf(left_tilt,angle)
				peak_flight=maxf(peak_flight,stride.flight_pixels)
	check(longest_leg < 1.3, "Side walk limits stretch from each hip (leg ratio %.2f)" % longest_leg)
	check(passing_poses == 15 and least_clearance > 1.4,
			"Both shoes pass at different heights in each profile (%.2f px)" % least_clearance)
	print("PROFILE leg ratio=", longest_leg, " clearance=", least_clearance, " passes=", passing_poses)
	check(walk_span > run_span * .32 and walk_span < run_span * .46,
		"Walking reads as a smaller step than running in side views (%.2f / %.2f px)" % [walk_span, run_span])
	print("SIDE VIEW peak shoe separation walk=",walk_span," run=",run_span)
	check(worst_floor_error < 0.01,"Shoes are pinned to the floor or the exact flight height (%.4f px)" % worst_floor_error)
	check(foot_orphans == 0,"Both trouser strips stay under the original coat across all eight painted views (%s failures)" % foot_orphans)
	check(wrong_facing == 0,"Running preserves all eight authored faces and blinks")
	check(left_tilt < -6.5 and right_tilt > 6.5 and max_walk_tilt < 2.2 and peak_flight > 1.0 and peak_flight < 1.6,
		"Running keeps directional lean and a low, visible flight phase")
	check(worst_vertical_step < .8, "Head travels less than a texel per frame at 60 Hz (%.3f)" % worst_vertical_step)
	rei.equip_weapon("basic",world.config)
	rei.set_meta(&"aim_direction_override",Vector2.RIGHT)
	var backwards: Vector2 = Vector2.LEFT * rei.movement_speed
	var muzzle_error := 0.0
	var direction_error := 0.0
	for frame_no in 60:
		rei._update_held_weapon_aim()
		rei._update_direction_animation(backwards, DT, backwards)
		bridge._process(0.0)
		var gun := bridge.weapon_capture_root.get_node(^"WeaponRoot") as Node2D
		var marker := gun.get_node(rei.weapon_root.get_path_to(rei.projectile_origin)) as Node2D
		var point := marker.global_position - Vector2(bridge.layer_viewports[0].size)*.5
		var drawn: Vector3 = bridge.weapon_sprite.global_transform * (Vector3(point.x,-point.y,0)/32.0)
		var shot: Dictionary = bridge.get_weapon_visual_snapshot(rei.projectile_origin.global_position)
		var onscreen := camera.unproject_position(drawn)
		muzzle_error=maxf(muzzle_error,onscreen.distance_to(camera.unproject_position(shot.world_origin)))
		var handle := gun.get_node(^"HandAnchor") as Node2D
		var heading := handle.global_transform.x.normalized()
		var projected: Vector3 = bridge.weapon_sprite.global_basis * Vector3(heading.x,-heading.y,0)
		var barrel := camera.unproject_position(drawn+projected)-onscreen
		var weapon_end: Vector3 = shot.world_origin + world.global_basis.x
		var expected := camera.unproject_position(weapon_end)-onscreen
		direction_error = maxf(direction_error,absf(barrel.angle_to(expected)))
	check(muzzle_error < .08 and direction_error < .025,"Backpedal keeps visible barrel and real shot aligned")
	rei.dashing = true
	bridge._process(0.0)
	check(bridge._player_stride == null and not rei.supports_walk_run_pose(),"Dive/roll takes priority immediately")
	rei.dashing = false
	pose_times.sort()
	print("PLAYER WALK/RUN checks=",checks," failures=",failures," walk=",walk_speed," run=",run_speed,
		" poses=",pose_times.size()," capture_cpu_p95_ms=",pose_times[int(pose_times.size()*.95)],
		" floor_error_px=",worst_floor_error," muzzle_error_px=",muzzle_error," direction_error_deg=",rad_to_deg(direction_error))
	print("STRIDE steps_per_sec=",walk_steps," / ",run_steps," head_step=",worst_vertical_step)
	world.free()
	await process_frame
	await create_timer(.25).timeout
	quit(0 if failures==0 else 2)
