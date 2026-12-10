extends SceneTree
## Launch in a private muted profile. Exercise the real pistol through attack input in 0-0.

const WORLD := preload("res://scenes/levels/prologue/PrologueWorld.tscn")
const BACKGROUND_GPU := preload("res://tests/support/background_gpu.gd")
var world: Node3D
var stage: Node
var player: CharacterBody2D
var monitor: StaticBody3D
var aim: Callable
var failed := 0
var signals_seen := 0
var output_dir := ""


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, title: String) -> void:
	print("PASS " if ok else "FAIL ", title)
	if not ok:
		failed += 1


func frames(count: int) -> void:
	for _i in count:
		await process_frame


func hold_aim(at: Callable) -> void:
	aim = at
	player.set_meta(&"presentation_pointer_position", func(): return world.camera_3d.unproject_position(aim.call()))
	player.set_meta(&"presentation_pointer_gate", func(): return true)
	await frames(5)


func fire() -> void:
	var before: int = player.get_ammo_status().current
	player.get_active_weapon().cooldown_left = 0.0
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = player.get_presentation_pointer_position()
	mouse.global_position = mouse.position
	mouse.pressed = true
	Input.parse_input_event(mouse)
	Input.flush_buffered_events()
	await physics_frame
	await frames(2)
	mouse = mouse.duplicate()
	mouse.pressed = false
	Input.parse_input_event(mouse)
	Input.flush_buffered_events()
	if not stage._hard_cut_done:
		check(player.get_ammo_status().current == before - 1, "Real pistol consumed one round")
	await frames(2)


func capture(label: String) -> void:
	if output_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	var path := output_dir.path_join(label + ".png")
	check(root.get_texture().get_image().save_png(path) == OK, "Camera capture " + label)


func run() -> void:
	var settings := root.get_node_or_null("SettingsManager")
	var saved := ConfigFile.new()
	if saved.load("user://game_settings.cfg") != OK or saved.get_value("audio", "master_volume", -1) != 0 or not is_instance_valid(settings) or settings.get_volume(&"master_volume") != 0 or not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0, true)
		printerr("ABORT: launch requires a private muted audio profile")
		quit(3)
		return
	print("RANGE_PID ", OS.get_process_id(), " master=0 ", ProjectSettings.globalize_path("user://game_settings.cfg"))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output_dir = arg.trim_prefix("--out=")
	if not output_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(output_dir)
	BACKGROUND_GPU.start(self)
	create_timer(85.0, true, false, true).timeout.connect(func(): printerr("RANGE_TIMEOUT"); quit(4))
	var args := OS.get_cmdline_user_args()
	var repeat := args.has("--debug-repeat") or args.has("--saved-repeat")
	world = WORLD.instantiate()
	world.debug_force_ng_plus = args.has("--debug-repeat")
	world.game_cleared_once = args.has("--saved-repeat")
	root.add_child(world)
	current_scene = world
	stage = world._tutorial_stage
	player = world.player
	monitor = stage.range_monitor
	world.tutorial_monitor_destroyed.connect(func(): signals_seen += 1)
	await frames(3)
	check(not monitor._armed and not monitor.aim_active and not monitor.broken, "No hint or target before receiving the test pistol")
	stage.force_skip_to_range_beat(1)
	for _i in 460:
		if monitor._station.screen_active and monitor._station.display_arm.is_at_stop(true):
			break
		await process_frame
	await hold_aim(func(): return monitor.to_global(Vector3(0, 0, 0.128)))
	for _i in 35:
		await physics_frame
	check(monitor._armed and monitor._station.screen_active, "Original third-room CRT stays deployed after pickup")
	var glass: Vector3 = monitor._camera_contact()
	print("AIM ray=", glass, " crt=", monitor.global_position, " actor=", player.global_position, " origin=", player.get_projectile_origin(), " actual heading=", player.get_aim_direction())
	check(glass.is_finite() and monitor._clear_shot(player.get_projectile_origin(), glass), "Sight line meets physical glass from the actual muzzle")
	check(monitor.aim_active == repeat and monitor._whine.playing == repeat, "Aim edge and electrical sound use the correct playthrough")
	capture("range-ng-aim" if repeat else "range-first")
	if not repeat:
		world.debug_force_ng_plus = true
		await frames(3)
		check(monitor.aim_active and stage._board_hits_taken == 0, "Remote Inspector can enable the hook after pickup")
		world.debug_force_ng_plus = false
		await frames(3)
		check(not monitor.aim_active and not monitor._whine.playing and stage._board_hits_taken == 0, "Turning off the hook restores the ordinary exercise")
	# Physical cover between the muzzle and the screen must win even when the cursor is dead centre on glass.
	var cover := StaticBody2D.new()
	cover.collision_layer = 4
	cover.collision_mask = 0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(32.0, 18.0)
	shape.shape = box
	cover.add_child(shape)
	world.gameplay_world.add_child(cover)
	var local := world.to_local(monitor.to_global(Vector3(0, 0, 0.128)))
	cover.global_position = player.get_projectile_origin().lerp(Vector2(local.x, local.z) * 32.0, 0.49)
	await physics_frame
	await frames(4)
	check(not monitor.aim_active and not monitor._clear_shot(player.get_projectile_origin(), monitor._camera_contact()), "Closer solid prevents an aim hint")
	await fire()
	check(not monitor.broken and monitor._jitter_frames == 0 and stage._board_hits_taken == 0, "Shot intercepted by cover advances neither target")
	cover.queue_free()
	await physics_frame
	await frames(4)
	if repeat:
		var memory_frames := 0
		var started := Time.get_ticks_usec()
		for _i in 800:
			await process_frame
			if monitor._memory_frames > 0:
				memory_frames += 1
				if memory_frames == 1 and DisplayServer.get_name() != "headless":
					RenderingServer.frame_post_draw.connect(func(): capture("range-memory"), CONNECT_ONE_SHOT)
			elif memory_frames > 0:
				break
			if Time.get_ticks_usec() - started > 4300000:
				break
		check(memory_frames == 2 and monitor.MEMORY_FRAME.get_size() == Vector2(320, 180), "Operating-room memory is visible for exactly two frames")
		await hold_aim(func(): return world.get_gameplay_world_position(stage.FACILITY.TARGET_POSITION, 0.65))
		check(not monitor.aim_active and not monitor._whine.playing, "Looking away clears the red edge and oscillator")
		await hold_aim(func(): return monitor.to_global(Vector3(0, 0, 0.128)))
		monitor.shattered.connect(func():
			check(not world.player.attacking_enabled and not stage.facility.zone_states[2], "Impact immediately disables further shooting and range lights")
			if DisplayServer.get_name() != "headless":
				RenderingServer.frame_post_draw.connect(func(): capture("range-shatter"), CONNECT_ONE_SHOT))
		await fire()
		await frames(7)
		check(monitor.broken and signals_seen == 1 and world.is_tutorial_active() and stage._board_hits_taken == 0, "One destroyed signal after fracture; no mannequin hard cut")
	else:
		var shakes: Array[float] = []
		var measure := func():
			var value: Variant = monitor._station.screen_material.get_shader_parameter(&"impact_jitter")
			shakes.append(0.0 if value == null else float(value))
		var drawn := process_frame if DisplayServer.get_name() == "headless" else RenderingServer.frame_post_draw
		drawn.connect(measure)
		await fire()
		await frames(5)
		drawn.disconnect(measure)
		var shifted := shakes.filter(func(value: float): return not is_zero_approx(value))
		check(shifted.size() == 2 and shifted[0] > 0.0 and shifted[1] < 0.0, "Glass image jitters for two frames then settles")
		check(not monitor.broken and signals_seen == 0 and stage._board_hits_taken == 0 and stage._shot_push_step == 1, "First-play glass shot leaves the exercise intact")
		await hold_aim(func(): return world.get_gameplay_world_position(stage.FACILITY.TARGET_POSITION, 0.65))
		for i in 3:
			await fire()
			for _tick in 100:
				if not world.is_tutorial_active() or stage._active_beat > i + 1:
					break
				await physics_frame
			if i < 2:
				check(stage._board_hits_taken == i + 1, "Actual dummy impact %s" % (i + 1))
		check(not world.is_tutorial_active() and signals_seen == 0, "Third real board shot matches to 0-1")
	print("RANGE_MONITOR_RESULT failures=", failed)
	quit(0 if failed == 0 else 1)
