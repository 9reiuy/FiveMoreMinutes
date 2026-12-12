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


func check_keyboard_hint(layout: StringName, expected_size: Vector2, title: String) -> void:
	var hint = stage_node.control_hint
	var icons: Control = hint.key_icons
	var bottom_center := icons.global_position + Vector2(icons.size.x * 0.5, icons.size.y)
	var head: Vector2 = world.player_depth_bridge.get_player_head_hud_position()
	check(icons.is_visible_in_tree() and hint.keyboard_layout == layout and icons.size == expected_size
		and bottom_center.distance_to(head - Vector2(0, 8)) < 1.0
		and hint.position == Vector2(10, 40) and not hint.content.is_visible_in_tree(), title)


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
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = root.get_visible_rect().get_center()
	press.global_position = press.position
	press.pressed = true
	if DisplayServer.get_name() == "headless":
		player._unhandled_input(press)
		await ticks(4)
		return
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	await ticks(4)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()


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


func check_maintenance_orders() -> void:
	var orders = world._entry_orders
	if orders == null:
		check(false, "The third shot starts the maintenance encounter")
		return
	var team: Array = orders.responders.duplicate()
	var expected := ["...?", "她有武器!", "控制住她"]
	var spoken: Array[String] = []
	var crossed: Dictionary = {}
	var safe_during_speech := true
	var right_camera := true
	var correct_text_shake := true
	var start_hp: float = player.current_health
	var guard: EmployeeEnemy = world.exit_guard
	var guard_post := guard.global_position
	var gunman_stays := true
	var gunman_faces_rei := true
	var max_muzzle_pitch := 0.0
	var max_leap := 0.0
	var waves_in_air := false
	var hands_back_on_weapon := false
	var gunman_eyes: Array[Array] = [[], []]
	var responder_blinks: Dictionary = {}
	var faces_door := false
	var pause_checked := false
	Input.action_press("attack")
	for i in 750:
		await physics_frame
		if not world._tutorial_post_cut_hold:
			break
		gunman_stays = gunman_stays and guard.global_position.distance_to(guard_post) < 0.01
		if i == 14:
			Input.action_release("attack")
		if DisplayServer.get_name() != "headless" and guard.pixel_actions.armed_cue_active:
			var bridge: Node3D = world._actor_bridge(guard)
			var weapon: Node2D = bridge.clone_roots[bridge.source_roots.find(guard.weapon_root)]
			var barrel := weapon.global_transform.x.normalized()
			var left_hand: Sprite2D = weapon.get_node(guard.weapon_root.get_path_to(guard.hand_presentation.grip_left))
			var right_hand: Sprite2D = weapon.get_node(guard.weapon_root.get_path_to(guard.hand_presentation.grip_right))
			if orders.beat == orders.Beat.DIALOGUE and orders.line_index >= orders.FIRST_GUNMAN_LINE:
				var body: Node2D = bridge.clone_roots[bridge.source_roots.find(guard.character_visual)]
				var upper := body.get_node(^"BodyPivot/Head") as Sprite2D
				var eye_frame := guard.enemy_head_frames.find(upper.texture)
				var seen: Array = gunman_eyes[orders.line_index - orders.FIRST_GUNMAN_LINE]
				if seen.is_empty() or seen.back() != eye_frame:
					seen.append(eye_frame)
			if orders.beat == orders.Beat.DIALOGUE and orders.line_index == orders.FIRST_GUNMAN_LINE:
				max_muzzle_pitch = maxf(max_muzzle_pitch, rad_to_deg(asin(clampf(-barrel.y, -1.0, 1.0))))
			if orders.beat == orders.Beat.DIALOGUE and orders.line_index == orders.SIGNAL_LINE:
				var air := -guard.pixel_actions.root_delta.y
				max_leap = maxf(max_leap, air)
				waves_in_air = waves_in_air or (air > 12.0 and left_hand.global_position.y < right_hand.global_position.y - 11.0)
			if orders.beat == orders.Beat.RETURN:
				var normal_grip := weapon.to_global(guard.weapon_root.to_local(guard.hand_presentation.grip_left.global_position))
				hands_back_on_weapon = hands_back_on_weapon or (absf(guard.pixel_actions.root_delta.y) < 0.01
					and guard.pixel_actions.muzzle_lift == 0.0 and left_hand.global_position.distance_to(normal_grip) < 0.01)
		if orders.beat == orders.Beat.DIALOGUE:
			var speech = orders.bubble
			if orders.line_index == 0 and not pause_checked:
				var before_pause: float = orders.elapsed
				paused = true
				await process_frame
				await process_frame
				paused = false
				check(is_equal_approx(before_pause, orders.elapsed), "Pausing holds the dialogue on its current line")
				pause_checked = true
			var line: String = speech.dialogue_label.text
			# The live label contains a growing prefix. Rich color and shake both
			# use the same control, so check the displayed BBCode for the effect.
			if speech.visible and not line.is_empty() and not expected[orders.line_index].begins_with(line):
				check(false, "Unexpected text during reveal: " + line)
			if speech.visible and line == expected[orders.line_index] and (spoken.is_empty() or spoken.back() != line):
				spoken.append(line)
				var shaking_label := speech.get_node_or_null("ShakingText") as RichTextLabel
				var rich_visible := shaking_label != null and shaking_label.is_visible_in_tree()
				var shaking := rich_visible and "[shake" in shaking_label.text
				if line == expected[2]:
					correct_text_shake = correct_text_shake and shaking and not speech.dialogue_label.visible \
						and shaking_label.get_parsed_text() == line
				else:
					correct_text_shake = correct_text_shake and not shaking and (speech.dialogue_label.visible \
							or (rich_visible and shaking_label.get_parsed_text() == line))
				if line in [expected[1], expected[2]]:
					right_camera = right_camera and world.dialogue_camera.current_speaker == world.exit_guard \
						and world.camera_rig.position.x > world.LINK_START_X - 5.0
					gunman_faces_rei = gunman_faces_rei and guard.last_facing_direction.dot(
						guard_post.direction_to(player.global_position)) > 0.98
			safe_during_speech = safe_during_speech and not player.attacking_enabled and not player.movement_enabled \
				and not world.exit_guard.room_runtime_active and not world._tutorial_empty_cue_shown
			for enemy in team:
				safe_during_speech = safe_during_speech and not enemy.room_runtime_active \
					and not enemy.visible and enemy.global_position.x > world.GARAGE_MOUTH_X * world.CELL_PIXELS
		if orders.beat in [orders.Beat.ENTRANCE, orders.Beat.RETURN]:
			for enemy in team:
				if enemy.visible and enemy.enemy_head_frame_index == 2:
					responder_blinks[enemy.get_instance_id()] = true
				if enemy.visible and enemy.velocity.x < 0.0 and enemy.global_position.x < world.GARAGE_MOUTH_X * world.CELL_PIXELS:
					crossed[enemy.get_instance_id()] = true
					faces_door = faces_door or world.dialogue_camera.current_speaker == world.exit_guard
	Input.action_release("attack")
	check(spoken == expected, "Three actor bubbles in order: " + str(spoken))
	check(correct_text_shake, "Only the command uses shaking text and preserves its punctuation")
	check(safe_during_speech and is_equal_approx(start_hp, player.current_health), "The cast waits for the order; held input cannot cut off the dialogue")
	check(right_camera and faces_door, "Camera cuts to the real right gunman and shows the doorway entrance")
	check(team.size() == 3 and crossed.size() == 3, "All three original melee actors run through the doorway")
	if DisplayServer.get_name() != "headless":
		check(max_muzzle_pitch > 72.0, "The real pistol raises about 76 degrees at the warning")
		check(max_leap > 15.0 and waves_in_air, "The signal combines the jump with a separate free-hand wave")
		check(hands_back_on_weapon and not guard.pixel_actions.armed_cue_active, "Gunman lands and returns the free hand to its grip before combat")
		check(gunman_eyes == [[0, 1, 2, 0], [0, 1, 2, 0]], "Rendered gunman closes and reopens his eyes during both lines: " + str(gunman_eyes))
	check(responder_blinks.size() == team.size(), "The three responders blink during their scripted entrance")
	check(not world._tutorial_post_cut_hold and player.movement_enabled and player.attacking_enabled and player.dash_enabled, "Camera and controls return to live combat")
	var before: Array[float] = []
	for enemy in team:
		before.append(enemy.global_position.distance_to(player.global_position))
	await ticks(35)
	check(gunman_stays and gunman_faces_rei and guard.holds_combat_position and guard.velocity.is_zero_approx()
		and guard.global_position.distance_to(guard_post) < 0.01, "Gunman faces Rei from the same post through the speech and gameplay handoff")
	for i in team.size():
		var enemy = team[i]
		check(enemy.room_runtime_active and enemy.hostile and enemy.global_position.distance_to(player.global_position) < before[i] - 16.0, "Responder %d keeps chasing Rei under normal combat AI" % (i + 1))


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
	check(is_instance_valid(stage_node.facility.air_dust) and not stage_node.facility.air_dust.visible,
		"Room dust stays out of the CRT close-up")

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
		check(station.screen_material.get_shader_parameter(&"display_content") == station.Content.SMILE
			and station.screen_mesh.gi_mode == GeometryInstance3D.GI_MODE_DISABLED
			and (station.custom_terminal_mode if station == tv0 else not station.custom_terminal_mode),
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

	# --- S0: OHI BIOS Self-Check & Stuttering Disk Load (opens directly flush on screen, no deploy anim) ---
	var intro: Node = stage_node.crt_intro
	var env: Environment = world._tutorial_environment
	var sfx_mgr := root.get_node_or_null("SFXManager")
	check(sfx_mgr == null or (not sfx_mgr.music_player.playing and sfx_mgr.current_music_id == &""),
		"Tutorial starts without background music")
	check(intro.phase == intro.Phase.S0_BOOT and not player.movement_enabled,
		"Intro opens directly on BIOS boot without lowering animation")
	check(arm.is_at_stop(true) and is_equal_approx(arm.extension(), 1.0),
		"Terminal arm starts latched in position before first frame")
	check(tv0.screen_active and bool(tv0.screen_material.get_shader_parameter(&"screen_power"))
		and bool(tv0.screen_material.get_shader_parameter(&"use_terminal_feed")),
		"Direct check-in CRT lights its glass immediately for the interactive OHI display")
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

	var expected_report := "\n".join([
		"OHI-BIOS v4.2.1 (C) OSHIMA HEAVY IND.", "INIT TERMINAL OS... OK",
		"EMPLOYEE ID: OHI-4092 [REI]", "BADGE SENSOR: ONLINE", "NETWORK MODE: RECEIVE ONLY",
	])
	var boot_log := intro.terminal.viewport.find_child("BootLog", true, false) as RichTextLabel
	var boot_edges := intro.terminal.viewport.get_node_or_null("TerminalUI/BootPhosphor/LetterEdges") as ColorRect
	var only_boot_report := is_instance_valid(boot_log)
	var saw_42 := false
	var saw_89 := false
	var saw_o := false
	var saw_oh := false
	var s0_text := ""
	# Three cursor blinks precede the first key. Sample both opening strikes before sync.
	for _w in 500:
		s0_text = intro.terminal.get_rendered_text_snapshot()
		if only_boot_report:
			var report := boot_log.get_parsed_text().trim_suffix(" █").get_slice("\n\nSYNCING PROFILE ", 0)
			only_boot_report = expected_report.begins_with(report)
			saw_o = saw_o or report == "O"
			saw_oh = saw_oh or report == "OH"
		var pct: int = intro.terminal.call("get_boot_progress_pct")
		if pct == 42:
			saw_42 = true
		elif pct == 89:
			saw_89 = true
		if "SYNCING PROFILE" in s0_text and pct >= 42:
			break
		await create_timer(0.03, false, false, true).timeout
	check(saw_o and saw_oh, "The opening O and H reach the screen on separate keystrokes")
	check(saw_42, "S0 disk load visibly stalls at 42% milestone")
	check("OHI-BIOS v4.2" in s0_text and "OSHIMA HEAVY IND." in s0_text
		and "EMPLOYEE ID: OHI-4092 [REI]" in s0_text
		and "NETWORK MODE: RECEIVE ONLY" in s0_text
		and not ("VLNK" in s0_text) and not ("再睡五分钟" in s0_text),
		"S0 OHI BIOS boot text exact, foreshadows RECEIVE ONLY, zero VLNK or forbidden title (got=%s)" % s0_text.replace("\n", " | "))
	check(only_boot_report and expected_report in s0_text, "S0 types the original five self-check lines without additional dialogue")
	check(is_instance_valid(boot_edges) and boot_edges.is_visible_in_tree() and boot_edges.material is ShaderMaterial,
		"S0 shows the letter-edge effect on the original boot report")
	await capture("t00a_s0_boot_ohi")

	var greet_edges := intro.terminal.viewport.get_node_or_null("TerminalUI/GreetingPhosphor/LetterEdges") as ColorRect
	var partial_greetings := {}
	var caret_moved := false
	var previous_caret := -1.0
	var previous_row := -1
	# Watch the camera's terminal through disk sync, all four printed lines and sign-in activation.
	for _w in 320:
		var pct2: int = intro.terminal.call("get_boot_progress_pct")
		if pct2 == 89:
			saw_89 = true
		if is_instance_valid(greet_edges) and greet_edges.is_visible_in_tree():
			var ink := greet_edges.material as ShaderMaterial
			var row := int(ink.get_shader_parameter("active_row"))
			var caret := float(ink.get_shader_parameter("caret_x"))
			var label: Label = intro.terminal._greet_labels[row]
			if label.visible_characters > 2 and label.visible_characters < label.text.length():
				partial_greetings[label.name] = true
				caret_moved = caret_moved or (previous_row == row and caret > previous_caret)
			previous_row = row
			previous_caret = caret
		if int(intro.phase) == intro.Phase.S1_CHECKIN and bool(intro.terminal.call("is_cursor_active")):
			break
		await create_timer(0.03, false, false, true).timeout
	check(saw_89, "S0 disk load visibly stalls at 89% milestone before finishing")
	check(partial_greetings.size() == 4 and caret_moved,
		"S1 prints each greeting in partial steps and advances the phosphor block across the row")
	check(int(intro.phase) == intro.Phase.S1_CHECKIN and bool(intro.terminal.call("is_cursor_active")),
		"S0 transitions cleanly to S1_CHECKIN and activates embedded SubViewport green cursor")

	# --- S1: OHI Check-In Screen + Embedded Green Pixel Cursor Hover + 5-Frame Phosphor Trails ---
	check(is_instance_valid(boot_edges) and not boot_edges.is_visible_in_tree()
		and is_instance_valid(boot_log) and not boot_log.is_visible_in_tree(),
		"S1 hides the boot report and its letter-edge effect before showing check-in")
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
	check(is_instance_valid(greet_edges) and not greet_edges.is_visible_in_tree(),
		"The greeting's typing effect is hidden on the separate confirmation screen")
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
	check(stage_node.facility.air_dust.visible, "Room dust returns after the CRT pullback")
	await create_timer(0.58, false, false, true).timeout
	check(int(intro.phase) == intro.Phase.DONE and stage_node.intro_handoff_ready,
		"S4 releases the signed-in player and begins the monitor handoff")
	check_keyboard_hint(&"move", Vector2(52, 34), "Room 1 displays only WASD keycaps above the player")
	await capture("t01_room1_wasd")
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
	check_keyboard_hint(&"roll", Vector2(82, 16), "Room 2 displays only Space + D keycaps above the player")
	check(stage_node.facility.zone_states.get(1, false), "Room 2 powers on cleanly")
	check(bool(stage_node.facility.room_top_blacks[0].get("covered", false)),
		"Room 1 top_black restores after entering Room 2")
	var roll_key_frame: int = stage_node.control_hint._key_frame
	await capture("t02_room2_movement")
	await create_timer(0.52, false, false, true).timeout
	check(stage_node.control_hint._key_frame > roll_key_frame, "Bare keycaps continue to alternate after the roll briefing")
	await capture("t02_room2_key_cycle")

	# Walk-across triggers amber fault -> return -> roll across pure-white ruler track within time window
	await walk_to(Vector2(-7.5, 5.0))
	check(stage_node.runway_state == stage_node.RunwayState.ARMED,
		"Standing inside start zone arms the timed runway sensor")
	var saw_fault := false
	for _walk_tick in 50:
		var delta_walk := Vector2(-3.5, 5.0) * FACILITY.CELL_PIXELS - player.global_position
		if delta_walk.length() <= 12.0:
			break
		_press_move(delta_walk.normalized())
		await physics_frame
		if stage_node.runway_state == stage_node.RunwayState.FAULT and stage_node.facility.dash_strip_mode == &"fault":
			saw_fault = true
	_release_move()
	await ticks(4)
	check(saw_fault and not stage_node.dashed and stage_node.stage == stage_node.Stage.JUMP_TEST,
		"Plain walking across Room 2 runway trips amber sensor fault instead of passing")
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
	check(stage_node.dashed and stage_node.runway_state == stage_node.RunwayState.PASSED and stage_node.stage == stage_node.Stage.RANGE_CALL, "Timed roll crosses 3.0m pass line within window and unlocks Room 3")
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
	check(not stage_node.pickup_key_hint.visible, "Pistol E icon is hidden out of pickup range")
	var text_hint: Control = stage_node.control_hint
	check(text_hint.background.is_visible_in_tree() and text_hint.position == Vector2(10, 40)
		and not text_hint.key_icons.is_visible_in_tree(), "Room 3 text can still use the scanned panel in the top left")

	# Pick up pistol from WeaponCabinet -> thick TrainingMannequin standee flips upright from floor with 30 HP (3 shots)
	await walk_to(Vector2(3.55, 2.35))
	var pickup_hint: TextureRect = stage_node.pickup_key_hint
	var pickup_hint_bottom := pickup_hint.position + Vector2(pickup_hint.size.x * 0.5, pickup_hint.size.y)
	var player_head: Vector2 = world.player_depth_bridge.get_player_head_hud_position()
	check(pickup_hint.is_visible_in_tree() and pickup_hint_bottom.distance_to(player_head - Vector2(0, 6)) < 1.0,
		"Approaching the cabinet shows the E icon above the player")
	await walk_to(Vector2(3.55, 4.2))
	check(not stage_node.pickup_key_hint.visible, "Leaving the pistol's pickup range hides the E icon")
	await walk_to(Vector2(3.55, 2.35))
	await press_e()
	await create_timer(0.50, false, false, true).timeout
	check(stage_node.picked and player.selected_weapon_id == "basic", "Picked up basic pistol from WeaponCabinet")
	check(not stage_node.pickup_key_hint.visible, "Picking up the pistol clears its E icon")
	check(stage_node.facility.target_board_raised and absf(stage_node.facility.target_board_hinge.rotation.x) < 0.08,
		"TrainingMannequin standee stands upright from floor after gun pickup")
	check(is_instance_valid(stage_node.training_target)
		and is_equal_approx(stage_node.training_target.current_health, 30.0)
		and stage_node.training_target.global_position.distance_to(Vector2(6.0, 5.5) * 32.0) < 2.0,
		"TrainingMannequin hitbox placed at (6.0, 5.5) with 30 HP (3 shots)")

	var range_target: Node2D = stage_node.training_target
	check(player.get_ammo_status().current == 15 and player.get_ammo_status().reserve == 0, "Training pistol starts with 15 rounds and no reserve")
	for _miss in 15:
		player.try_consume_ammo_for_attack()
	await ticks(2)
	check(player.get_ammo_status().current == 0, "Training range does not top up an empty magazine")
	await click_empty_attack()
	check(player.ranged_weapon_id.is_empty() and is_instance_valid(stage_node.pickup), "Throwing the exhausted training pistol puts a fresh one in the cabinet")
	await press_e()
	check(player.get_ammo_status().current == 15 and range_target == stage_node.training_target, "Replacement pistol lets the player continue the same exercise")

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
	check(is_equal_approx(Engine.time_scale, 1.0), "Normal speed (1.0x) maintained prior to the throw")
	var hardcut_img := await capture("t07_beat3_hardcut_corpse")
	if hardcut_img != null:
		check(mean_luminance(hardcut_img) > 0.02, "Beat 3 hard cut has ZERO black screen")

	await check_maintenance_orders()
	check(world.camera_3d.fov > 33.0, "Camera eases back to standard 0-1 FOV (%.2f)" % world.camera_3d.fov)
	check(sfx_mgr == null or (not sfx_mgr.music_player.playing and sfx_mgr.current_music_id == &""),
		"Prologue 0-1 runs without background music after hard cut")

	# The first empty press commits the actual throw and the authored cue.
	var throws: Array[Dictionary] = []
	player.weapon_drop_requested.connect(func(data: Dictionary): throws.append(data))
	await click_empty_attack()
	check(throws.size() == 1 and throws[0].weapon_id == "basic" and throws[0].loaded_rounds == 0
		and player.ranged_weapon_id.is_empty() and not player.has_meta(&"no_reload_weapon_lock"),
		"The same left click directly throws the empty pistol")
	var cue_shown := [false]
	for _w in 25:
		if is_instance_valid(world.run_interface) and is_instance_valid(world.run_interface.player_cue) \
				and world.run_interface.player_cue.active and world.run_interface.player_cue.presented:
			cue_shown[0] = true
			break
		await create_timer(0.02, false, false, true).timeout
	check(cue_shown[0], "Left click on the empty pistol triggers the fullscreen throw cue")
	if cue_shown[0]:
		var cue: CanvasLayer = world.run_interface.player_cue
		check(cue.current_message == "扔出去"
			and is_instance_valid(cue._print_masks) and cue._print_masks._red_message == "没子弹了",
			"Fullscreen cue pairs red '没子弹了' with white '扔出去'")
	check(is_equal_approx(Engine.time_scale, 0.05),
		"Engine.time_scale slows to 0.05x during empty-gun fullscreen cue (actual=%.3f)" % Engine.time_scale)
	await capture("t08_empty_throw_cue")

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

	check(world.restart_current_floor_after_death(), "Retry rebuilds the maintenance battle")
	await ticks(3)
	var retry_team := 0
	for enemy in world.enemy_root.get_children():
		if enemy is EmployeeEnemy and enemy._weapon_is_melee() and int(enemy.get_meta(&"dream_room_id", -1)) == 2 \
				and enemy.room_runtime_active and enemy.global_position.x > 32.0 * world.CELL_PIXELS:
			retry_team += 1
	check(retry_team == 3 and world.opening_enemy.dead and not world.is_tutorial_active() \
		and not world._tutorial_post_cut_hold and player.attacking_enabled, "Retry resumes with exactly three responders inside the right door and no repeated dialogue")

	print("SUMMARY checks=%d failures=%d" % [checks, failures.size()])
	for f in failures:
		print("FAILED:", f)
	quit(0 if failures.is_empty() else 1)
