extends SceneTree
## End-to-end GPU test for Horizontal Tutorial -> 3-Beat Range -> Zero-Black-Screen Hard Cut -> 0-1.

const FACILITY := preload("res://scripts/levels/tutorial/tutorial_horizontal_facility.gd")

var display: Control
var world: Node3D
var player: CharacterBody2D
var stage_node: Node
var output := "res://.runtime/tutorial_hardcut_test"
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures.append(title)
	print(("PASS " if ok else "FAIL "), title)


func ticks(count: int) -> void:
	for _i in count:
		await physics_frame


func capture(label: String) -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_viewport().get_texture().get_image()
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(output)):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var path := ProjectSettings.globalize_path(output.path_join(label + ".png"))
	check(image != null and not image.is_empty() and image.save_png(path) == OK, "Capture " + label)
	return image


func mean_luminance(image: Image) -> float:
	if image == null or image.is_empty():
		return 0.0
	var total := 0.0
	var count := 0
	var w := image.get_width()
	var h := image.get_height()
	for y in range(0, h, 8):
		for x in range(0, w, 8):
			total += image.get_pixel(x, y).get_luminance()
			count += 1
	return total / maxf(float(count), 1.0)


func walk_to(target_cells: Vector2, max_ticks := 400) -> void:
	var target := target_cells * FACILITY.CELL_PIXELS
	var used := 0
	var blocker := ""
	var stuck := 0
	var last_pos := player.global_position
	for i in max_ticks:
		used = i + 1
		var delta := target - player.global_position
		if delta.length() <= 12.0:
			break
		_press_move(delta.normalized())
		await physics_frame
		if player.get_slide_collision_count() > 0:
			var c := player.get_slide_collision(0).get_collider()
			blocker = c.name if c != null else "null"
		if player.global_position.distance_to(last_pos) < 0.05:
			stuck += 1
			if stuck >= 35:
				break
		else:
			stuck = 0
		last_pos = player.global_position
	_release_move()
	await ticks(4)


func _press_move(dir: Vector2) -> void:
	for item in [["move_right", dir.x], ["move_left", -dir.x], ["move_down", dir.y], ["move_up", -dir.y]]:
		if item[1] > 0.15:
			Input.action_press(item[0], minf(item[1], 1.0))
		else:
			Input.action_release(item[0])


func _release_move() -> void:
	for action in ["move_right", "move_left", "move_down", "move_up"]:
		Input.action_release(action)


func press_key(physical_key: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = physical_key
	ev.keycode = physical_key
	ev.pressed = true
	Input.parse_input_event(ev)
	await ticks(3)
	var up := InputEventKey.new()
	up.physical_keycode = physical_key
	up.keycode = physical_key
	up.pressed = false
	Input.parse_input_event(up)
	await ticks(3)


func press_e() -> void:
	await press_key(KEY_E)


func advance_active_dialogue() -> void:
	for _step in 30:
		if not stage_node.dialogue_busy:
			break
		if is_instance_valid(stage_node.dialogue_controller) and stage_node.dialogue_controller.is_active():
			stage_node.dialogue_controller.advance_sequence()
		await ticks(4)
	await ticks(6)


func wait_for_auto_dialogue() -> bool:
	for _w in 30:
		if stage_node.dialogue_busy:
			return true
		await create_timer(0.03, false, false, true).timeout
	return false


func parked_inside_recess(arm: Node3D) -> bool:
	var recess := stage_node.facility.root.get_node("ExteriorTopBlack/MonitorRecess") as MeshInstance3D
	var storage := recess.get_aabb().grow(-.06)
	var parts: Array[Node] = arm.lift.find_children("*", "MeshInstance3D", true, false)
	parts.append(arm.lift)
	for part: MeshInstance3D in parts:
		if not part.is_visible_in_tree():
			return false
		var into_storage := recess.global_transform.affine_inverse() * part.global_transform
		for surface in part.mesh.get_surface_count():
			var vertices: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for point in vertices:
				if not storage.has_point(into_storage * point):
					return false
	return true


func check_guide_handoff(from: int, to: int) -> void:
	var departing = stage_node.facility.tv_stations[from].display_arm
	var arriving = stage_node.facility.tv_stations[to].display_arm
	var saw_retract := false
	var saw_lower := false
	var saw_settled_face := false
	var no_overlap := true
	var no_early_text := true
	var dark_in_transit := true
	var attempted_interaction := false
	for tick in 460:
		var docked: bool = departing.is_at_stop(false)
		var ready: bool = arriving.is_at_stop(true)
		saw_retract = saw_retract or (not departing.deployed and not docked)
		saw_lower = saw_lower or (arriving.deployed and not ready)
		no_overlap = no_overlap and (docked or arriving.is_at_stop(false))
		for room in [from, to]:
			var station: Node3D = stage_node.facility.tv_stations[room]
			if not station.display_arm.is_at_stop(true):
				dark_in_transit = dark_in_transit and not station.screen_active \
						and not bool(station.screen_material.get_shader_parameter(&"screen_power"))
		if not docked:
			no_overlap = no_overlap and bool(stage_node.facility.room_top_blacks[to]["covered"])
		if not ready:
			no_early_text = no_early_text and not stage_node.talk_prompt.visible and not stage_node.dialogue_busy \
					and not stage_node.facility.tv_stations[to].speaking and not stage_node.room_tv_spoke[to]
			if arriving.deployed and not attempted_interaction:
				stage_node.request_tv_interaction(to)
				attempted_interaction = true
				no_early_text = no_early_text and not stage_node.dialogue_busy
		elif not stage_node.room_tv_spoke[to]:
			saw_settled_face = stage_node.facility.tv_stations[to].screen_active
		if stage_node.room_tv_spoke[to] and stage_node.talk_prompt.visible:
			break
		await physics_frame
	var label := "Room %d to %d: " % [from + 1, to + 1]
	check(saw_retract and saw_lower and no_overlap, label + "former arm parks before the next room opens and lowers its CRT")
	check(departing.is_at_stop(false) and parked_inside_recess(departing), label + "complete assembly parks physically inside the ceiling with all parts still present")
	check(no_early_text and attempted_interaction, label + "incoming guide cannot speak or take interaction while moving")
	check(dark_in_transit, label + "both CRTs stay unpowered throughout travel and storage")
	check(saw_settled_face and arriving.is_at_stop(true) and stage_node.talk_prompt.visible \
			and not stage_node.room_entered[to], label + "parked player sees the latched guide, then its invitation")


func aim_at_world(target_cells: Vector2) -> void:
	var target_px := target_cells * FACILITY.CELL_PIXELS
	var world_pt: Vector3 = world.call("get_gameplay_world_position", target_px, 0.65)
	var screen_pt: Vector2 = world.camera_3d.unproject_position(world_pt)
	player.set_meta(&"presentation_pointer_position", func(): return screen_pt)
	player.set_meta(&"presentation_pointer_gate", func(): return true)
	var motion := InputEventMouseMotion.new()
	motion.position = screen_pt
	motion.global_position = screen_pt
	Input.parse_input_event(motion)
	var aim_dir := (target_px - player.global_position).normalized()
	player.last_aim_direction = aim_dir
	player.call("_update_held_weapon_aim")
	await ticks(3)


func shoot_at_target() -> void:
	await aim_at_world(Vector2(6.0, 5.5))
	var active_weapon: Node = player.call("get_active_weapon")
	if active_weapon != null and "cooldown_left" in active_weapon:
		active_weapon.cooldown_left = 0.0
	if not InputMap.has_action("attack"):
		InputMap.add_action("attack")
	Input.action_press("attack")
	await process_frame
	await ticks(3)
	Input.action_release("attack")


func click_empty_attack() -> void:
	await aim_at_world(Vector2(9.0, 5.5))
	if not InputMap.has_action("attack"):
		InputMap.add_action("attack")
	Input.action_press("attack")
	await process_frame
	await ticks(4)
	Input.action_release("attack")


func glide_terminal_cursor_to(intro: Node, target_pos: Vector2, steps := 6) -> void:
	var terminal: Node = intro.terminal
	var sensitivity: float = float(terminal.MOUSE_SENSITIVITY)
	for s in steps:
		var cur: Vector2 = terminal.call("get_cursor_pos")
		var rem: float = float(steps - s)
		var step_delta: Vector2 = (target_pos - cur) / rem
		var mm := InputEventMouseMotion.new()
		mm.relative = step_delta / sensitivity
		if DisplayServer.get_name() == "headless":
			intro._input(mm)
		else:
			Input.parse_input_event(mm)
		await process_frame
		await physics_frame


func click_terminal_left(intro: Node) -> void:
	var mb_down := InputEventMouseButton.new()
	mb_down.button_index = MOUSE_BUTTON_LEFT
	mb_down.pressed = true
	if DisplayServer.get_name() == "headless":
		intro._input(mb_down)
	else:
		Input.parse_input_event(mb_down)
	await ticks(3)
	var mb_up := InputEventMouseButton.new()
	mb_up.button_index = MOUSE_BUTTON_LEFT
	mb_up.pressed = false
	if DisplayServer.get_name() == "headless":
		intro._input(mb_up)
	else:
		Input.parse_input_event(mb_up)
	await ticks(2)


func run() -> void:
	if not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0, true)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--artifact-dir="):
			output = argument.trim_prefix("--artifact-dir=")
	create_timer(120.0, true, false, true).timeout.connect(func():
		check(false, "Test timed out")
		quit(2))

	display = load("res://scenes/levels/prologue/Prologue.tscn").instantiate()
	root.add_child(display)
	current_scene = display
	world = display.world
	player = world.player
	stage_node = world._tutorial_stage

	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
		process_frame.connect(func(): RenderingServer.force_draw(false))

	await ticks(4)
	check(world.is_tutorial_active(), "Starts in Horizontal Tutorial inside PrologueWorld")
	check(is_instance_valid(stage_node), "Tutorial stage controller exists")
	check(player.global_position.distance_to(FACILITY.PLAYER_SPAWN) < 4.0, "Player Rei spawns directly beneath ceiling TV")
	check(is_instance_valid(world.opening_enemy) and not world.opening_enemy.visible, "0-1 opening_enemy hidden during Tutorial")
	check(stage_node.facility.zone_states.get(0, false) and not stage_node.facility.zone_states.get(1, false), "Room 1 lit first, Room 2 unlit")
	check(not bool(stage_node.facility.room_top_blacks[0].get("covered", true))
		and bool(stage_node.facility.room_top_blacks[1].get("covered", false))
		and bool(stage_node.facility.room_top_blacks[2].get("covered", false)),
		"Room 1 open while Rooms 2 & 3 are sealed under top_black")
	check(not stage_node.facility.gates["PreparationDoor"].is_open,
		"PreparationDoor starts closed during S0-S3 CRT check-in")

	var tv0 := stage_node.facility.tv_stations[0] as Node3D
	var wash0_housing := stage_node.facility.ceiling_lights.get_node_or_null("WallWash_0/LampHousing") as Node3D
	var arm: Node3D = tv0.display_arm
	check(arm.terminal == tv0.get_television_node() and arm.glass.get_parent() == arm.terminal
		and arm.motion.has_animation(&"Deploy") and arm.motion.has_animation(&"Retract"),
		"Curved CRT and camera anchor ride the animated wrist")
	var glass_width: float = arm.GLASS_SIZE.x * arm.glass.global_basis.x.length()
	var footprint: RectangleShape2D = tv0.collision_body.get_child(0).shape
	check(absf(glass_width - 1.54 * .76) < .01 and absf(footprint.size.x / 32.0 - 1.76 * .76) < .01,
		"Physical CRT glass and its gameplay footprint are both 76% of the previous width")
	check(stage_node.monitor_feed.frame_cache == null,
		"Ceiling faces never capture the gameplay camera")
	check(stage_node.facility.root.has_node("ExteriorTopBlack/MonitorRecess"),
		"Tutorial uses an opaque architectural recess for the overhead carriage")
	for station in stage_node.facility.tv_stations:
		check(station.screen_material.get_shader_parameter(&"face_strip") != null
			and station.screen_mesh.gi_mode == GeometryInstance3D.GI_MODE_DISABLED and not station.custom_terminal_mode,
			"Face glyphs belong to the CRT glass: %s" % station.name)
		check(station.find_children("*", "Light3D", true, false).is_empty()
			and station.display_arm.lift.get_parent().get_node_or_null("Dock") == null,
			"No fixture, bracket or spill light on the ceiling monitor: %s" % station.name)
	check(wash0_housing != null and not wash0_housing.visible,
		"WallWash lamp mesh hidden so it never clips through ceiling TV")
	check(stage_node.ui_layer.get_node_or_null("CalibrationFeedbackBanner") == null,
		"Top CalibrationFeedbackBanner HUD completely removed")
	check(is_instance_valid(stage_node.pickup) and stage_node.pickup.visible,
		"Pistol is visible in Range cabinet by default before Room 3 dialogue")

	# --- S0: OHI BIOS Self-Check & Stuttering Disk Load (Anchor_TV locked, CAPTURED mouse, crosshair hidden, reflection=0.0) ---
	var intro: Node = stage_node.crt_intro
	var env: Environment = world._tutorial_environment
	check(intro.phase == intro.Phase.LOWER_TERMINAL and not player.movement_enabled
		and not arm.terminal.global_transform.is_equal_approx(arm.lift.global_transform),
		"Intro opens on the ceiling deployment before accepting check-in input")
	var saw_extension := false
	var first_screen_dark := true
	var clear_stroke := false
	var hinge_drift := 0.0
	var lift_drift := 0.0
	var pin_drift := 0.0
	var shoulder: Node3D = arm.lift.get_node("Shoulder")
	var axle: Node3D = arm.terminal.get_parent()
	var folded_shoulder := shoulder.basis
	var folded_pitch := axle.basis
	for frame in 300:
		if intro.phase == intro.Phase.S0_BOOT:
			break
		var travel: float = arm.extension()
		if not arm.is_at_stop(true):
			first_screen_dark = first_screen_dark and not tv0.screen_active and not bool(tv0.screen_material.get_shader_parameter(&"screen_power"))
		saw_extension = saw_extension or (travel > .25 and travel < .80)
		if travel > .05 and travel < .30:
			clear_stroke = true
			hinge_drift = maxf(hinge_drift, folded_shoulder.get_rotation_quaternion().angle_to(shoulder.quaternion))
			hinge_drift = maxf(hinge_drift, folded_pitch.get_rotation_quaternion().angle_to(axle.quaternion))
		if travel > .51:
			lift_drift = maxf(lift_drift, absf(arm.lift.position.y - 2.885))
		pin_drift = maxf(pin_drift, axle.global_position.distance_to(arm.terminal.to_global(Vector3(.945, .02, -.30))))
		await physics_frame
	check(saw_extension and is_equal_approx(arm.extension(), 1.0),
		"Arm visibly traverses intermediate poses and latches before BIOS boot")
	check(first_screen_dark and tv0.screen_active, "Initial deployment keeps the CRT dark until it locks")
	check(clear_stroke and hinge_drift < .005 and lift_drift < .01 and pin_drift < .005,
		"Carriage clears first and the tube stays bolted to its pivot (angle %.4f rad, carriage %.4f m, pin %.4f m)" % [hinge_drift, lift_drift, pin_drift])
	check(is_instance_valid(intro) and int(intro.phase) == intro.Phase.S0_BOOT,
		"Check-in starts in S0_BOOT after the terminal settles")
	check(intro.terminal.viewport.size == Vector2i(640, 360),
		"Terminal SubViewport renders at native retro 640x360 resolution")
	var is_headless := DisplayServer.get_name() == "headless"
	check(is_headless or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED,
		"OS cursor captured during S0 boot check so player only uses embedded CRT cursor")
	check(not world.run_interface.crosshair.visible and is_equal_approx(world.run_interface.crosshair.modulate.a, 0.0),
		"Combat crosshair forced hidden during S0 boot check")
	check(not player.movement_enabled and not stage_node.talk_prompt.visible,
		"Player movement locked & right-room prompt hidden during S0")
	check(world.camera_3d.global_position.distance_to(tv0.get_anchor_tv_global_transform().origin) < 0.03
		and world.camera_3d.near <= 0.06,
		"Camera locked flush onto Anchor_TV with near=0.05")
	check(is_equal_approx(float(intro._glass_reflection), 0.0),
		"TV glass reflection suppressed to 0.0 during S0")
	check(env != null and env.glow_enabled
		and env.glow_blend_mode == Environment.GLOW_BLEND_MODE_SCREEN
		and is_equal_approx(env.glow_hdr_threshold, 1.0)
		and is_equal_approx(env.glow_intensity, 0.75)
		and is_equal_approx(env.glow_bloom, 0.22),
		"Tutorial WorldEnvironment Glow matches HDR threshold=1.0, intensity=0.75, bloom=0.22")
	check(arm.is_at_stop(true) and tv0.screen_active and bool(tv0.screen_material.get_shader_parameter(&"screen_power"))
		and bool(tv0.screen_material.get_shader_parameter(&"use_terminal_feed")),
		"Locked check-in CRT lights its glass for the interactive OHI display")

	var saw_42 := false
	var saw_89 := false
	var s0_text := ""
	for _w in 280:
		s0_text = intro.terminal.get_rendered_text_snapshot()
		var pct: int = intro.terminal.call("get_boot_progress_pct")
		if pct == 42:
			saw_42 = true
		elif pct == 89:
			saw_89 = true
		if "SYNCING PROFILE" in s0_text and pct >= 42:
			break
		await create_timer(0.03, false, false, true).timeout
	check(saw_42, "S0 disk load visibly stalls at 42% milestone")
	check("OHI-BIOS v4.2" in s0_text and "OSHIMA HEAVY IND." in s0_text
		and "EMPLOYEE ID: OHI-4092 [REI]" in s0_text
		and "NETWORK MODE: RECEIVE ONLY" in s0_text
		and not ("VLNK" in s0_text) and not ("再睡五分钟" in s0_text),
		"S0 OHI BIOS boot text exact, foreshadows RECEIVE ONLY, zero VLNK or forbidden title (got=%s)" % s0_text.replace("\n", " | "))
	await capture("t00a_s0_boot_ohi")

	# Wait naturally through remaining S0 (89% stall -> 100%) + S1 logo + 4 greeting lines -> embedded green cursor activation
	for _w in 320:
		var pct2: int = intro.terminal.call("get_boot_progress_pct")
		if pct2 == 89:
			saw_89 = true
		if int(intro.phase) == intro.Phase.S1_CHECKIN and bool(intro.terminal.call("is_cursor_active")):
			break
		await create_timer(0.03, false, false, true).timeout
	check(saw_89, "S0 disk load visibly stalls at 89% milestone before finishing")
	check(int(intro.phase) == intro.Phase.S1_CHECKIN and bool(intro.terminal.call("is_cursor_active")),
		"S0 transitions cleanly to S1_CHECKIN and activates embedded SubViewport green cursor")

	# --- S1: OHI Check-In Screen + Embedded Green Pixel Cursor Hover + 5-Frame Phosphor Trails ---
	var s1_text: String = intro.terminal.get_rendered_text_snapshot()
	check("OSHIMA HEAVY INDUSTRIES" in s1_text and "大岛重工集团" in s1_text
		and "[RX-ONLY]" in s1_text and "SYS_STATUS : NORMAL" in s1_text
		and "MEM: 640K OK" in s1_text and "DAY-2792" in s1_text
		and "OHI-4092" in s1_text and "2792" in s1_text and "11,428" in s1_text
		and "大岛重工效力" in s1_text and "点击完成今日签到" in s1_text
		and not ("VLNK" in s1_text) and not ("再睡五分钟" in s1_text),
		"S1 displays retro OHI industrial BIOS chrome, bilingual header, stats, and left-aligned check-in button")
	check(not world.run_interface.crosshair.visible and not player.movement_enabled
		and (is_headless or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED),
		"Crosshair & player control remain locked while OS cursor stays CAPTURED during S1")
	check(not bool(intro.terminal.call("is_hovering_button")),
		"Embedded green cursor spawns clear of CheckInBtn in idle state")
	await capture("t00b_s1_ohi_idle")

	var btn_center: Vector2 = intro.terminal.call("get_button_center")
	await glide_terminal_cursor_to(intro, btn_center, 6)
	var trails: Array = intro.terminal.call("get_trail_positions")
	var cursor_now: Vector2 = intro.terminal.call("get_cursor_pos")
	var tail_pos: Vector2 = trails[trails.size() - 1] if not trails.is_empty() else cursor_now
	var trail_spread := tail_pos.distance_to(cursor_now)
	check(bool(intro.terminal.call("is_hovering_button")),
		"Embedded green pixel cursor hovers [点击完成今日签到] button cleanly")
	check(trails.size() == 5 and trail_spread > 4.0,
		"Embedded green cursor renders 5-frame phosphor afterglow trails behind pointer (spread=%.1fpx)" % trail_spread)
	await capture("t00c_s1_hover_green_cursor")

	# --- S2: Left-Click Check-In -> 0.9s Stationary Confirm Hold with Frozen Green Cursor ---
	await click_terminal_left(intro)
	check(int(intro.phase) == intro.Phase.S2_CONFIRM,
		"Left-click on hovered CheckInBtn transitions S1_CHECKIN -> S2_CONFIRM")
	check(not bool(intro.terminal.call("is_cursor_active")) and intro.terminal.green_cursor.visible,
		"Embedded green cursor freezes input and stays visible inside TV screen after click")
	await create_timer(0.35, false, false, true).timeout
	var s2_text: String = intro.terminal.get_rendered_text_snapshot()
	check("[ OK ] 签到完成 // OHI-4092" in s2_text and ">>> 请前往右侧核验区 >>>" in s2_text,
		"S2 displays bold confirmation '[ OK ] 签到完成 // OHI-4092' and direction prompt")
	check(int(intro.phase) == intro.Phase.S2_CONFIRM
		and world.camera_3d.global_position.distance_to(tv0.get_anchor_tv_global_transform().origin) < 0.03,
		"Camera holds Anchor_TV stationary during S2 0.9s confirmation hold")
	await capture("t00d_s2_confirm_frozen_cursor")

	# --- S3: Seamless 2.4s TRANS_QUART Pullback + Glass Reflection Ramp + 85% Unlock ---
	for _w in 40:
		if int(intro.phase) == intro.Phase.S3_PULLBACK:
			break
		await create_timer(0.03, false, false, true).timeout
	check(int(intro.phase) == intro.Phase.S3_PULLBACK,
		"S2 auto-advances after 0.9s hold into S3_PULLBACK")
	await create_timer(1.15, false, false, true).timeout
	check(float(intro._glass_reflection) > 0.25,
		"TV glass reflection ramps cleanly back up during S3 (actual=%.2f)" % float(intro._glass_reflection))
	await capture("t00e_s3_pullback_mid")

	var early_85_ok := [false]
	for _w in 100:
		if int(intro.phase) == intro.Phase.S3_PULLBACK and float(intro.get_pullback_progress()) >= 0.85:
			if player.movement_enabled and world.run_interface.crosshair.visible and (is_headless or Input.mouse_mode == Input.MOUSE_MODE_HIDDEN):
				early_85_ok[0] = true
				break
		if int(intro.phase) >= intro.Phase.S4_HANDOFF:
			break
		await create_timer(0.025, false, false, true).timeout
	check(early_85_ok[0],
		"WASD movement, crosshair fade-in, and MOUSE_MODE_HIDDEN unlock cleanly at >= 85% S3 pullback")

	# Land in Room 1, dock its CRT, then present the guide in the next room.
	for _w in 40:
		if int(intro.phase) >= intro.Phase.S4_HANDOFF:
			break
		await create_timer(0.03, false, false, true).timeout
	check(int(intro.phase) >= intro.Phase.S4_HANDOFF, "S3 camera pullback lands cleanly in S4_HANDOFF")
	check(is_equal_approx(float(intro._glass_reflection), 0.55),
		"TV glass reflection reaches target 0.55 on landing (actual=%.2f)" % float(intro._glass_reflection))
	check(stage_node.stage == stage_node.Stage.JUMP_CALL and stage_node.facility.gates["PreparationDoor"].is_open,
		"Room 1 landed: PreparationDoor opens seamlessly on handoff")
	await create_timer(0.58, false, false, true).timeout
	check(int(intro.phase) == intro.Phase.DONE and stage_node.intro_handoff_ready,
		"S4 releases the signed-in player and begins the monitor handoff")
	check(not tv0.custom_terminal_mode and not arm.deployed,
		"Signing in returns the first tube to its face for retraction")
	check(not intro._crt_hum_2d.playing and intro._crt_hum_3d.playing,
		"2D CRT hum faded out to 3D TV spatial hum cleanly without separate fullscreen post layer")
	await check_guide_handoff(0, 1)
	check(stage_node.room_tv_spoke[1] and not bool(stage_node.facility.room_top_blacks[1].get("covered", true)),
		"Room 2 guide is uncovered and calls from a fully deployed CRT")
	check(bool(stage_node.facility.room_top_blacks[2].get("covered", false)),
		"Room 3 remains under top_black before Room 3 TV speaks")
	await aim_at_world(Vector2(-12.2, 5.2))
	await capture("t01_s4_room1_handoff")

	# Navigate horizontal south gallery -> enter Room 2 Movement -> door closes behind player -> free move during TV talk
	await walk_to(Vector2(-13.5, 9.8))
	await walk_to(Vector2(-5.5, 9.8))
	await walk_to(Vector2(-5.5, 7.1))
	await ticks(4)
	check(not stage_node.facility.gates["EntryToDash"].is_open,
		"EntryToDash closes behind player upon entering Room 2")
	var room2_auto := await wait_for_auto_dialogue()
	check(room2_auto, "Room 2 suspended TV auto-triggers dialogue upon room entry without pressing E")
	var guide = stage_node.facility.tv_stations[1]
	check(guide.display_arm.deployed and not guide.custom_terminal_mode and guide.screen_active,
		"Movement briefing plays a face on the arriving guide CRT")
	var pos_before_r2 := player.global_position
	await walk_to(Vector2(-6.8, 6.4), 45)
	check(player.global_position.distance_to(pos_before_r2) > 8.0 and stage_node.dialogue_busy,
		"Player moves freely inside Room 2 while TV dialogue is active")
	check(stage_node.facility.root.get_node_or_null("JumpStartLabel") == null
		and stage_node.facility.root.get_node_or_null("DashArrow_0_A") == null
		and stage_node.facility.root.get_node_or_null("JumpStartZone") != null
		and stage_node.facility.root.get_node_or_null("JumpEndZone") != null,
		"Room 2 jump ruler simplified to pure white lines + start/end zones only")
	await advance_active_dialogue()
	await create_timer(0.35, false, false, true).timeout
	check(stage_node.stage == stage_node.Stage.JUMP_TEST, "Room 2 TV advances automatically to JUMP_TEST")
	check(stage_node.facility.zone_states.get(1, false), "Room 2 powers on cleanly")
	check(bool(stage_node.facility.room_top_blacks[0].get("covered", false)),
		"Room 1 top_black restores after entering Room 2")
	await capture("t02_room2_movement")

	# Horizontal left -> right dash across pure-white ruler track (z = 5.0)
	await walk_to(Vector2(-7.5, 5.0))
	await aim_at_world(Vector2(-1.0, 5.0))
	_press_move(Vector2.RIGHT)
	Input.action_press("roll")
	await ticks(4)
	Input.action_release("roll")
	for _w in 45:
		if not player.is_phase_dash_active() and not stage_node.dialogue_busy and stage_node.stage == stage_node.Stage.RANGE_CALL:
			break
		await ticks(2)
	_release_move()
	if stage_node.dialogue_busy:
		await advance_active_dialogue()
	check(stage_node.dashed and stage_node.stage == stage_node.Stage.RANGE_CALL, "Horizontal dash crosses 3.0m pass line and unlocks Room 3")
	check(stage_node.facility.gates["EntryToDash"].is_open, "EntryToDash re-opens once Room 2 task is complete")
	await check_guide_handoff(1, 2)
	check(stage_node.room_tv_spoke[2] and not bool(stage_node.facility.room_top_blacks[2].get("covered", true)),
		"Room 3 guide is uncovered and calls from a fully deployed CRT")

	# Walk south gallery -> enter Room 3 Range -> DashToRange closes -> free move during TV talk -> thick mannequin standee flat
	await walk_to(Vector2(-5.5, 7.2))
	await walk_to(Vector2(-5.5, 9.8))
	await walk_to(Vector2(2.0, 9.8))
	await walk_to(Vector2(2.0, 7.1))
	await ticks(4)
	check(not stage_node.facility.gates["DashToRange"].is_open,
		"DashToRange closes behind player upon entering Room 3")
	var room3_auto := await wait_for_auto_dialogue()
	check(room3_auto, "Room 3 suspended TV auto-triggers dialogue upon room entry without pressing E")
	var range_guide = stage_node.facility.tv_stations[2]
	check(range_guide.display_arm.deployed and not range_guide.custom_terminal_mode and range_guide.screen_active,
		"Range briefing plays a face on the arriving guide CRT")
	var pos_before_r3 := player.global_position
	await walk_to(Vector2(2.8, 5.6), 45)
	check(player.global_position.distance_to(pos_before_r3) > 8.0 and stage_node.dialogue_busy,
		"Player moves freely inside Room 3 while TV dialogue is active")
	await create_timer(0.20, false, false, true).timeout
	check(bool(stage_node.facility.room_top_blacks[1].get("covered", false)),
		"Room 2 top_black restores after entering Room 3")
	check(is_instance_valid(stage_node.pickup) and stage_node.pickup.visible,
		"Pistol sits visibly in cabinet prior to completing Room 3 dialogue")
	var standee_node := stage_node.facility.target_board_hinge.get_node_or_null("MannequinCutoutStandee") as MeshInstance3D
	check(standee_node != null and standee_node.mesh != null
		and stage_node.facility.target_board_hinge.get_node_or_null("BoardBacking") == null,
		"Target standee uses extruded 3D silhouette thickness without rectangular backing")
	check(not stage_node.facility.target_board_raised
		and absf(stage_node.facility.target_board_hinge.rotation.x + PI * 0.5) < 0.08,
		"TrainingMannequin standee starts lying flat on floor before gun pickup")
	await capture("t03a_room3_board_flat")

	await advance_active_dialogue()
	check(stage_node.stage == stage_node.Stage.RANGE_PICKUP, "Room 3 TV advances stage to RANGE_PICKUP")

	# Pick up pistol from WeaponCabinet -> thick TrainingMannequin standee flips upright from floor with 30 HP (3 shots)
	await walk_to(Vector2(3.55, 2.35))
	await press_e()
	await create_timer(0.50, false, false, true).timeout
	check(stage_node.picked and player.selected_weapon_id == "basic", "Picked up basic pistol from WeaponCabinet")
	check(stage_node.facility.target_board_raised and absf(stage_node.facility.target_board_hinge.rotation.x) < 0.08,
		"TrainingMannequin standee stands upright from floor after gun pickup")
	check(is_instance_valid(stage_node.training_target)
		and is_equal_approx(stage_node.training_target.current_health, 30.0)
		and stage_node.training_target.global_position.distance_to(Vector2(6.0, 5.5) * 32.0) < 2.0,
		"TrainingMannequin hitbox placed at (6.0, 5.5) with 30 HP (3 shots)")

	# Position near shooting line facing upright TrainingMannequin standee
	await walk_to(Vector2(2.9, 5.5))
	await aim_at_world(Vector2(6.0, 5.5))
	await ticks(6)
	var fov0: float = world.camera_3d.fov
	await capture("t03b_room3_board_upright")

	# BEAT 1 (Shot 1): Board HP 30 -> 20, camera pushes in
	var beat1_done := [false]
	stage_node.beat_completed.connect(func(b: int):
		if b == 1:
			beat1_done[0] = true)
	await shoot_at_target()
	for _w in 30:
		if beat1_done[0]:
			break
		await ticks(1)
	check(beat1_done[0], "Shot 1 triggered Beat 1 cleanly")
	check(is_instance_valid(stage_node.training_target) and not stage_node.training_target.dead
		and is_equal_approx(stage_node.training_target.current_health, 20.0),
		"Shot 1 reduces TrainingMannequin HP from 30 to 20")
	await create_timer(0.32, false, false, true).timeout
	var fov1: float = world.camera_3d.fov
	check(fov1 < fov0 - 2.5, "Shot 1 pushes camera toward player (fov0=%.2f -> fov1=%.2f)" % [fov0, fov1])
	await capture("t04_beat1_push1")

	await ticks(10)

	# BEAT 2 (Shot 2): Board HP 20 -> 10, capture exact 3-frame subliminal flash + tight camera push-in
	var flash_frames := [0, 0]
	var beat2_ended := [false]
	stage_node.beat2_subliminal_flash_started.connect(func():
		flash_frames[0] = Engine.get_process_frames()
		check(world.opening_enemy.visible and not stage_node.facility.root.visible,
			"Beat 2 flash hides Tutorial & shows 0-1 + opening_enemy")
	, CONNECT_ONE_SHOT)
	stage_node.beat2_subliminal_flash_ended.connect(func():
		flash_frames[1] = Engine.get_process_frames()
		beat2_ended[0] = true
		check(not world.opening_enemy.visible and stage_node.facility.root.visible,
			"Beat 2 snap-back restores dim Tutorial & hides opening_enemy")
	, CONNECT_ONE_SHOT)

	await shoot_at_target()
	for _w in 40:
		if flash_frames[0] > 0:
			break
		await physics_frame
	check(flash_frames[0] > 0, "Shot 2 triggers Beat 2 subliminal flash on impact")
	if DisplayServer.get_name() != "headless" and flash_frames[0] > 0 and not beat2_ended[0]:
		await RenderingServer.frame_post_draw
		var img := root.get_viewport().get_texture().get_image()
		if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(output)):
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
		img.save_png(ProjectSettings.globalize_path(output.path_join("t05_beat2_subliminal_flash.png")))
	for _w in 20:
		if beat2_ended[0]:
			break
		await process_frame
	var frame_delta: int = flash_frames[1] - flash_frames[0]
	check(frame_delta >= 2 and frame_delta <= 4, "Beat 2 flash lasted 2-3 rendered frames (actual=%d)" % frame_delta)
	check(is_instance_valid(stage_node.training_target) and not stage_node.training_target.dead
		and is_equal_approx(stage_node.training_target.current_health, 10.0),
		"Shot 2 reduces TrainingMannequin HP from 20 to 10 (1 shot remaining)")
	await create_timer(0.32, false, false, true).timeout
	var fov2: float = world.camera_3d.fov
	check(fov2 < fov1 - 2.5, "Shot 2 pushes camera closer (fov1=%.2f -> fov2=%.2f)" % [fov1, fov2])
	await capture("t06_beat2_push2")

	check(stage_node.stage == stage_node.Stage.RANGE_BEAT_3, "Board ready immediately for Shot 3")
	await ticks(8)

	# BEAT 3 (Shot 3): Muzzle-flash zero-black-screen hard cut + empty pistol lock + final push-in
	var hard_cut_fired := [false]
	stage_node.hard_cut_completed.connect(func(): hard_cut_fired[0] = true, CONNECT_ONE_SHOT)

	await shoot_at_target()
	check(hard_cut_fired[0], "Shot 3 hard-cut fires synchronously on trigger/muzzle frame")
	check(not world.is_tutorial_active(), "Tutorial mode deactivated instantaneously")
	check(is_instance_valid(world.opening_enemy) and world.opening_enemy.dead, "Uniformed guard at (6.0, 5.5) is dead immediately on hard cut")
	var ammo_after_cut: Dictionary = player.get_ammo_status()
	check(int(ammo_after_cut.get("current", -1)) == 0 and not player.request_reload(),
		"Player pistol is forced to 0 ammo after hard cut and cannot auto-reload")
	await create_timer(0.30, false, false, true).timeout
	var fov3: float = world.camera_3d.fov
	check(fov3 < fov2 - 2.0, "Shot 3 pushes camera closest (fov2=%.2f -> fov3=%.2f)" % [fov2, fov3])
	var cue_pre: CanvasLayer = world.run_interface.player_cue
	check(cue_pre == null or not cue_pre.active, "Fullscreen cue does NOT trigger before pressing Left Click on empty gun")
	check(is_equal_approx(Engine.time_scale, 1.0), "Normal speed (1.0x) maintained prior to dry-fire attempt")
	var hardcut_img := await capture("t07_beat3_hardcut_corpse")
	if hardcut_img != null:
		check(mean_luminance(hardcut_img) > 0.02, "Beat 3 hard cut has ZERO black screen")

	# Wait for clean post-cut handoff (no CalibrationFeedbackBanner at all)
	await create_timer(0.60, false, false, true).timeout
	check(not world._tutorial_post_cut_hold, "0-1 corridor enemies and ambience handed off live without CalibrationFeedbackBanner")
	check(world.camera_3d.fov > 33.0, "Camera eases back to standard 0-1 FOV (%.2f)" % world.camera_3d.fov)

	# Press Left Click with 0/12 empty pistol -> dry fire triggers "没子弹了" / "扔出去" with Engine.time_scale == 0.05 for >= 2.0s
	await click_empty_attack()
	var cue_shown := [false]
	for _w in 25:
		if is_instance_valid(world.run_interface) and is_instance_valid(world.run_interface.player_cue) \
				and world.run_interface.player_cue.active and world.run_interface.player_cue.presented:
			cue_shown[0] = true
			break
		await create_timer(0.02, false, false, true).timeout
	check(cue_shown[0], "Dry-fire Left Click on empty pistol triggers fullscreen throw cue")
	if cue_shown[0]:
		var cue: CanvasLayer = world.run_interface.player_cue
		check(cue.current_message == "扔出去"
			and is_instance_valid(cue._print_masks) and cue._print_masks._red_message == "没子弹了",
			"Fullscreen cue pairs red '没子弹了' with white '扔出去'")
	check(is_equal_approx(Engine.time_scale, 0.05),
		"Engine.time_scale slows to 0.05x during empty-gun fullscreen cue (actual=%.3f)" % Engine.time_scale)
	await capture("t08_empty_dryfire_cue")

	# Confirm cue stays active and time stays 0.05x for >= 2.0s real time
	await create_timer(1.50, false, false, true).timeout
	check(is_instance_valid(world.run_interface.player_cue) and world.run_interface.player_cue.active
		and is_equal_approx(Engine.time_scale, 0.05),
		"Fullscreen cue and 0.05x slow motion still active past 1.5s (>= 2.0s hold)")

	# Wait past 2.0s -> cue finishes and normal speed 1.0x restores
	await create_timer(0.75, false, false, true).timeout
	check(is_instance_valid(world.run_interface.player_cue) and not world.run_interface.player_cue.active,
		"Fullscreen cue finishes cleanly after >= 2.0s")
	check(is_equal_approx(Engine.time_scale, 1.0),
		"Normal speed (1.0x) restores cleanly after 2.0s cue ends (actual=%.3f)" % Engine.time_scale)

	# Verify dead guard leaves ZERO air wall
	var ray_q := PhysicsRayQueryParameters2D.create(Vector2(4.5, 5.5) * 32.0, Vector2(8.0, 5.5) * 32.0, 1 | 4 | 8 | 16)
	ray_q.hit_from_inside = true
	var ray_hit: Dictionary = world.gameplay_world.get_world_2d().direct_space_state.intersect_ray(ray_q)
	var hit_col: Variant = ray_hit.get("collider", null)
	check(world.opening_enemy.collision_layer == 0
		and world.opening_enemy.body_collision.disabled
		and world.opening_enemy.hurtbox_collision.disabled
		and not world.opening_enemy.hurtbox.monitorable
		and hit_col != world.opening_enemy and hit_col != world.opening_enemy.hurtbox,
		"Dead opening_enemy corpse leaves ZERO projectile collision / air wall")
	await walk_to(Vector2(7.5, 5.5), 65)
	check(not player.dead, "Player stays alive stepping across dead guard into live 0-1 corridor")
	await capture("t09_live_01_corridor")

	print("SUMMARY checks=%d failures=%d" % [checks, failures.size()])
	for f in failures:
		print("FAILED:", f)
	quit(0 if failures.is_empty() else 1)
