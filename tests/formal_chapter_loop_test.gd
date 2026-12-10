extends SceneTree
## Exercises the shipped menu and scene transitions. Move to the authored triggers
## and abbreviate encounters so both save recovery and the ending can run in one test.
const MAIN := "res://scenes/app/main.tscn"
const DINER := "res://scenes/preview/rooftop_diner.tscn"
const TAXI := "res://scenes/preview/prologue_08_taxi.tscn"
const GARAGE_RETURN := "res://scenes/levels/prologue/level_09/GarageReturn.tscn"
const DISTRICT := "res://scenes/levels/chapter_01/Chapter18District.tscn"
const PROLOGUE := preload("res://scripts/levels/prologue/prologue_world.gd")
const CHAPTER := preload("res://scripts/levels/chapter_01/chapter_world.gd")
const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const TRAIN := preload("res://scripts/levels/prologue/metro/train_chapter.gd")
const READING := preload("res://tests/support/operating_room_reading.gd")
var main: Node
var out := ""
var checks := 0
var failures := 0
var linked_transitions_only := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--artifact-dir="): out = arg.trim_prefix("--artifact-dir=").replace("\\", "/").simplify_path()
		elif arg == "--linked-transitions-only": linked_transitions_only = true
	if out.is_empty() or not OS.get_user_data_dir().replace("\\", "/").simplify_path().begins_with(out + "/"):
		printerr("Run with --artifact-dir and a private game profile beneath that directory.")
		quit(2)
		return
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
	print("PASS " if ok else "FAIL ", label)
	return ok

func wait_for(condition: Callable, label: String, frames := 1000) -> bool:
	# Transitions use wall time; cinematics use physics time. A fixed-FPS
	# offscreen run can supply hundreds of simulation frames during one fade.
	var deadline := Time.get_ticks_msec() + 8000
	var i := 0
	while i < frames or Time.get_ticks_msec() < deadline:
		if condition.call(): return check(true, label)
		await process_frame
		i += 1
	print("TIMEOUT ",label," screen=", main.current_screen.scene_file_path if is_instance_valid(main.current_screen) else "none",
		" transition=",main.transition_running, " stage=",main.chapter_one.state.get("stage", ""), " paused=",paused)
	return check(false, label)

func ticks(count: int) -> void:
	for i in count: await physics_frame

func advance_story_node(director_or_cutscene: Node) -> void:
	if not is_instance_valid(director_or_cutscene) or not director_or_cutscene.has_method(&"get_dialogue"):
		return
	var dlg: CanvasLayer = director_or_cutscene.call(&"get_dialogue")
	if is_instance_valid(dlg) and dlg.is_active():
		if dlg.has_pending_choices():
			await press_key(KEY_1)
		else:
			await press_key(KEY_SPACE)


func press_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	await ticks(2)
	var released := event.duplicate() as InputEventKey
	released.pressed = false
	Input.parse_input_event(released)

func camera_shot(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(not image.is_empty() and image.save_png(out.path_join(label + ".png")) == OK, "Game camera " + label)

func disk_chapter() -> Dictionary:
	return main._load_current_version_progress().get("chapter_one", {})

func story_screen_is(path: String) -> bool:
	return is_instance_valid(main.current_screen) and main.current_screen.scene_file_path == path \
		and main.current_screen.story_mode and not main.transition_running

func verify_private_mute() -> bool:
	var persisted := ConfigFile.new()
	var settings := root.get_node_or_null("SettingsManager")
	if settings != null and persisted.load("user://game_settings.cfg") == OK \
			and float(persisted.get_value("audio", "master_volume", -1)) == 0.0 \
			and settings.get_volume(&"master_volume") == 0 and AudioServer.is_bus_mute(0):
		return true
	AudioServer.set_bus_mute(0, true)
	printerr("Formal route verification requires the private profile to start with Master muted.")
	quit(2)
	return false

func place_in_prologue(world: PROLOGUE, point: Vector2) -> void:
	world.player.global_position = point * world.CELL_PIXELS
	world.player.velocity = Vector2.ZERO
	await ticks(12)

func clear_wave(world: PROLOGUE) -> void:
	for unit in world.enemy_root.get_children():
		if unit is EmployeeEnemy and not unit.dead:
			unit.take_damage(unit.maximum_health + 100.0, world.player.global_position, 0., &"campaign_test")
	await ticks(12)

func visible_storage_guard_ids(world: PROLOGUE) -> Array[int]:
	var guards: Array[int] = []
	for unit in world.enemy_root.get_children():
		if unit is EmployeeEnemy and unit.get_meta(&"dream_room_id", -1) == world.STORAGE_ROOM_ID \
				and not unit.dead and unit.room_runtime_active:
			var bridge := world._actor_bridge(unit)
			if is_instance_valid(bridge) and is_instance_valid(bridge.actor_sprite) and bridge.actor_sprite.is_visible_in_tree():
				guards.append(unit.get_instance_id())
	return guards

func leave_for_menu() -> bool:
	main._exit_to_main_menu_from_pause()
	return await wait_for(func(): return main.current_screen.has_signal("continue_requested") and not main.transition_running, "Back at the normal menu")

func continue_from_menu() -> bool:
	if DisplayServer.get_name() == "headless": main.current_screen.continue_requested.emit()
	else: main.current_screen._on_wall_action(&"continue")
	if not await wait_for(func(): return not main.current_screen.has_signal("continue_requested") and not main.transition_running, "Continue restores a playable scene"): return false
	return verify_private_mute()

func continue_via_menu() -> bool:
	return await leave_for_menu() and await continue_from_menu()

func run() -> void:
	print("FORMAL_CHAPTER_LOOP pid=", OS.get_process_id(), " renderer=", RenderingServer.get_current_rendering_method(), " audio_driver=", AudioServer.get_driver_name())
	if not verify_private_mute(): return
	main = load(MAIN).instantiate()
	root.add_child(main)
	current_scene = main
	if not await wait_for(func(): return is_instance_valid(main.current_screen) and main.current_screen.has_signal("new_game_requested"), "Formal main menu"): quit(1); return
	var train_ready := false
	if linked_transitions_only:
		train_ready = await resume_train_checkpoint()
	else:
		train_ready = await play_to_train()
	if not train_ready: quit(1); return
	await finish_from_train()

func resume_train_checkpoint() -> bool:
	main.persistent_day_state = main._create_initial_state()
	main.chapter_one.start_new()
	main._commit_day_start()
	var checkpoint := {"level": 6, "helmet": true, "loadout": {
		"active": "assault_rifle", "reserve": "", "ammo": {"assault_rifle": {"current": 7}}
	}}
	if not check(main.chapter_one.commit("intro_finished") and main.chapter_one.commit("tutorial", {"level": 1}) and main.chapter_one.commit("prologue_room", checkpoint), "Seed an existing 0-6 save in the private profile"):
		return false
	if not await continue_via_menu(): return false
	if not check(main._supported_dream_world is PROLOGUE, "Continue loads the formal prologue from the train checkpoint"):
		return false
	var pro: PROLOGUE = main._supported_dream_world
	return await wait_for(func(): return pro._train != null and not pro._train_transfer, "Continue boards the train again", 1600)

func play_to_train() -> bool:
	if DisplayServer.get_name() == "headless":
		main.current_screen.new_game_requested.emit()
	else:
		main.current_screen._on_wall_action(&"new_game")
		if main.current_screen.has_save: main.current_screen._on_primary()
	if not await wait_for(func(): return main.current_screen.scene_file_path == main.PROLOGUE_BIOS_BOOT.resource_path, "New Game starts by powering on the CRT"): return false
	if not await wait_for(func(): return main.current_screen.phase_name == &"acquiring" and main.current_screen.signal_level > 0.1, "CRT picks up the incoming signal"): return false
	if not await wait_for(func(): return main.current_screen.scene_file_path == main.CHAPTER_PERCENT_SPLASH.resource_path, "Boot leads into the percent cut"): return false
	if not await wait_for(func(): return main.current_screen.scene_file_path == main.OPERATING_ROOM_INTRO.resource_path, "Percent cut opens the operating room"): return false
	var intro: Node = main.current_screen
	for line_id: StringName in [&"or_a1", &"or_b1", &"or_mon_1"]:
		if not await wait_for(func(): return intro.dialogue.active_line == line_id and intro.dialogue.is_line_complete(), "Read %s" % line_id): return false
		READING.left_click(root)
	if not await wait_for(func(): return main._supported_dream_world is PROLOGUE and not main.transition_running, "Operating-room reveal hands off to original tutorial"): return false
	var pro: PROLOGUE = main._supported_dream_world
	check(pro.is_tutorial_active() and not main.game_phone.can_open(), "Ceiling-terminal tutorial owns input on a fresh run")
	var terminal: Node = pro._tutorial_stage.crt_intro
	check(terminal.phase in [terminal.Phase.S0_BOOT, terminal.Phase.S1_CHECKIN] \
		and pro._tutorial_stage.facility.tv_stations[0].display_arm.is_at_stop(true), "The hanging terminal is already deployed during BIOS boot and check-in")
	await ticks(22)
	await camera_shot("01-tutorial")
	pro.skip_tutorial_to_maintenance()
	if not check(disk_chapter().get("prologue_checkpoint", {}).get("level") == 1, "The hard cut saves 0-1"): return false
	if not await continue_via_menu(): return false
	pro = main._supported_dream_world
	check(not pro.is_tutorial_active() and pro.opening_complete and pro.player.selected_weapon_id == "basic", "Continuing 0-1 restores the shot aftermath and the pistol")
	var sfx: Node = root.get_node_or_null("SFXManager")
	check(sfx == null or (not sfx.music_player.playing and sfx.current_music_id == &""), "Prologue 0-1 plays without background music")
	pro.player.dash_invulnerability_left = 600.0
	await clear_wave(pro)
	var wounded := pro.wounded_guard_dialogue
	for dialogue_line in [0, 1, 3]:
		if not await wait_for(func(): return wounded.line == dialogue_line and wounded.choices.interactive, "Exit guard dialogue offers choice on line %d" % dialogue_line): return false
		await press_key(KEY_E)
	if not await wait_for(func(): return wounded.spared and not wounded.is_active(), "Sparing the wounded guard completes the exit dialogue"): return false
	await place_in_prologue(pro, Vector2(41.36,5.5))
	if not check(disk_chapter().prologue_checkpoint.level == 2 and pro.garage_visible and is_instance_valid(pro._garage_boss)
		and not pro.player.movement_enabled, "Crossing from 0-1 starts the Boss scene at 0-2 entry"): return false
	if not await continue_via_menu(): return false
	pro = main._supported_dream_world
	var boss := pro._garage_boss
	if not check(is_instance_valid(boss) and pro.garage_visible and not pro.garage_exit_reached
		and not pro.player.movement_enabled and not pro._storage_backstop.disabled,
		"Continuing the 0-2 checkpoint plays the entrance scene with Rei and the safety gate held"): return false
	var guard := pro.enemy_root.get_node_or_null(^"MiddleLeftGuard") as EmployeeEnemy
	if not check(is_instance_valid(guard) and not guard.room_runtime_active and pro.van_ambush.stage == pro.VAN_AMBUSH.Stage.WAITING
		and not pro.van_ambush.is_physics_processing() and not is_instance_valid(pro._garage_exit_linger),
		"The garage fight and van are dormant during the Boss scene"): return false
	var rei_at_entry := pro.player.global_position
	var camera_start := pro.camera_3d.global_position
	if not await wait_for(func():
		return is_instance_valid(boss) and boss.beat == boss.Beat.PAN and not is_instance_valid(boss._bubble) \
			and pro.camera_3d.global_position.distance_to(camera_start) > 0.5,
		"The actual camera travels from the 0-2 entry toward the safety exit before the speech"): return false
	if not await wait_for(func(): return is_instance_valid(boss) and boss.beat == boss.Beat.SPEAK and is_instance_valid(boss._bubble),
		"The Boss speaks after the camera arrives"): return false
	await ticks(2)
	var gait := boss._speaker.pixel_actions
	if not check(gait != null and gait.action == &"walk", "The speaker plays the shared walk pose during the dialogue"): return false
	var previous_walk_phase := gait.phase
	var speech_start_x: float = boss._speaker.global_position.x
	await ticks(8)
	check(is_instance_valid(boss) and boss.beat == boss.Beat.SPEAK and is_instance_valid(boss._bubble)
		and boss._bubble.is_visible_in_tree() and boss._speaker.global_position.x > speech_start_x + 1.0
		and not is_equal_approx(gait.phase, previous_walk_phase),
		"The Boss advances both position and walk animation while the speech bubble is visible")
	var last_order := "别让她回到公司。"
	if not await wait_for(func():
		return is_instance_valid(boss) and boss._line_index == 2 and boss._line_parsed.get("plain", "") == last_order \
			and is_instance_valid(boss._bubble) and boss._bubble.is_visible_in_tree() \
			and boss._bubble._visible_char_count >= last_order.length(),
		"The full final order is readable in the Boss's speech bubble"): return false
	if not check(pro.find_child("BossOrderRedFlash", true, false) == null,
		"The final order uses only the speech bubble"): return false
	if not await wait_for(func(): return not is_instance_valid(pro._garage_boss) and pro.player.movement_enabled,
		"The Boss leaves and restores control at the 0-2 entrance"): return false
	if not check(pro.player.global_position.distance_to(rei_at_entry) < 2.0 and pro.garage_visible
		and guard.room_runtime_active and pro.van_ambush.is_physics_processing() and not pro._storage_backstop.disabled,
		"The garage fight and van tracking start after the camera returns to Rei"): return false
	pro.player.dash_invulnerability_left = 600.0
	await place_in_prologue(pro, Vector2(pro.GARAGE_OFFSET)+Vector2(2.5,16.5))
	await place_in_prologue(pro, Vector2(pro.GARAGE_OFFSET)+Vector2(2.5,14.5))
	if not await wait_for(func(): return pro.van_ambush.stage==pro.VAN_AMBUSH.Stage.COMPLETE, "Garage ambush finishes unloading"): return false
	await clear_wave(pro)
	await place_in_prologue(pro, Vector2(pro.GARAGE_OFFSET) + Vector2(12.65, 1.5))
	if not check(not is_instance_valid(pro._garage_boss) and pro._storage_backstop.disabled and pro.player.movement_enabled,
		"Clearing the garage opens the safety gate without replaying the Boss scene"): return false
	pro.player.set_scripted_locomotion(Vector2.RIGHT, 100.0)
	var linger_started := await wait_for(func(): return is_instance_valid(pro._garage_exit_linger),
		"Walking through the safety exit starts the phone linger after the Boss")
	pro.player.clear_scripted_locomotion()
	if not linger_started: return false
	if not await wait_for(func(): return is_instance_valid(pro._garage_exit_linger) and pro._garage_exit_linger.buzz_count == 2,
		"The garage phone still vibrates twice"): return false
	var stockroom_door := Vector2(pro.STORAGE_OFFSET)+Vector2(.92,.5)
	if not await wait_for(func(): return pro.garage_exit_reached and not is_instance_valid(pro._garage_exit_linger), "0-2 exit phone linger finishes and opens onto 0-3", 480): return false
	if not check(disk_chapter().prologue_checkpoint.level==3 and pro.garage_exit_reached, "Cleared garage opens onto 0-3"): return false
	if not check(pro.player.movement_enabled and not is_instance_valid(pro._garage_boss), "Crossing into 0-3 gives Rei immediate control"): return false
	if not await wait_for(func(): return visible_storage_guard_ids(pro).size() == 8, "All eight 0-3 guards appear on entry"): return false
	if not await continue_via_menu(): return false
	pro = main._supported_dream_world
	check(pro.garage_exit_reached and not pro.storage_finished and not pro.is_tutorial_active(), "Continue rebuilds the stockroom and its encounter")
	check(pro.player.global_position.distance_to(stockroom_door*pro.CELL_PIXELS)<70, "Stockroom resume spawns inside the saved doorway")
	if not check(pro.player.movement_enabled and not is_instance_valid(pro._garage_boss), "Continuing from the 0-3 entrance gives Rei immediate control"): return false
	if not await wait_for(func(): return visible_storage_guard_ids(pro).size() == 8, "Continuing from 0-3 restores all eight guards at the entrance"): return false
	var storage_guards := visible_storage_guard_ids(pro)
	pro.player.dash_invulnerability_left = 600.0
	await place_in_prologue(pro, Vector2(pro.STORAGE_OFFSET)+Vector2(8.2,2.8))
	check(pro.player.movement_enabled and not is_instance_valid(pro._garage_boss)
		and visible_storage_guard_ids(pro) == storage_guards, "Rei enters the warehouse with the same eight guards and the Boss does not replay")
	await clear_wave(pro)
	await place_in_prologue(pro, Vector2(pro.TRANSIT_OFFSET)+Vector2(6.93,13.51))
	if not check(disk_chapter().prologue_checkpoint.level==4 and pro.storage_finished, "Clearing the stockroom guards opens the route to 0-4"): return false
	await ticks(15)
	await clear_wave(pro)
	var station := Vector2(pro.METRO_OFFSET)
	await place_in_prologue(pro, station+Vector2(-.5,21.36))
	await place_in_prologue(pro, station+Vector2(-.5,19.0))
	if not check(disk_chapter().prologue_checkpoint.level==5 and pro.transit_finished, "Concourse exit opens into 0-5"): return false
	var metro := pro._metro
	if not await wait_for(func(): return metro._service==metro.Service.WAITING_FOR_CLEAR, "Station passengers finish disembarking"): return false
	await clear_wave(pro)
	if not await wait_for(func(): return metro._tail_threshold.is_finite(), "Second train opens its rear door", 3400): return false
	check(main.chapter_one.state.stage=="PROLOGUE" and main._supported_dream_world==pro, "Station arrival cannot start Chapter One")
	pro.player.configure_weapon("assault_rifle", pro.config, {})
	pro.player.ammo_states["assault_rifle"]["current"] = 7
	pro.player.helmet_equipped = true
	await place_in_prologue(pro, station+Vector2(metro._tail_threshold.x,3.12))
	pro.player.set_scripted_locomotion(Vector2.UP, 120.)
	if not await wait_for(func(): return pro._train != null and not pro._train_transfer, "Boarding enters 0-6", 1600): return false
	pro.player.clear_scripted_locomotion()
	if not await continue_via_menu(): return false
	pro = main._supported_dream_world
	return await wait_for(func(): return pro._train != null and not pro._train_transfer, "Continue boards the train again", 1600)

func finish_from_train() -> void:
	var pro: PROLOGUE = main._supported_dream_world
	check(pro.player.selected_weapon_id=="assault_rifle" and pro.player.helmet_equipped, "Train checkpoint restores equipped rifle and helmet")
	check(int(pro.player.ammo_states.assault_rifle.current)==7, "Train checkpoint restores partially used magazine")
	var train := pro._train
	pro.player.dash_invulnerability_left = 600.0
	var consist := Vector2(TRAIN.ART.OFFSET)
	for car in range(1, TRAIN.CONSIST.CAR_COUNT):
		await place_in_prologue(pro, consist + Vector2(TRAIN.CONSIST.joint(car-1)-1.1,0))
		if not await wait_for(func(): return train.active_car == car, "Open gangway to car %d" % (car+1)): quit(1); return
		for unit: EmployeeEnemy in train.crews[car]:
			if not unit.dead: unit.take_damage(unit.maximum_health+100., pro.player.global_position, 0., &"campaign_test")
		if car == TRAIN.BOSS_TRIGGER_CAR:
			await place_in_prologue(pro, consist+Vector2(TRAIN.BOSS_TRIGGER_X,.92))
			if not await wait_for(func(): return train.phase == TRAIN.Phase.BOSS, "The facing window triggers the rival-train encounter"): quit(1); return
			train.boss.take_damage(train.boss.maximum_health+100., pro.player.global_position, 0., &"campaign_test")
			if not await wait_for(func(): return train.phase == TRAIN.Phase.CLEAR_CARS, "The rival train takes the turnout", 2400): quit(1); return
	await place_in_prologue(pro, consist + Vector2(TRAIN.CONSIST.center(TRAIN.FRONT),0))
	if not await wait_for(func(): return train.phase == TRAIN.Phase.PLATFORM, "Clearing the train opens the arrival platform", 1800): quit(1); return
	pro.player.ammo_states["assault_rifle"]["current"] = 5
	pro.player.time_reserve.reset(6.25)
	await place_in_prologue(pro, consist + Vector2(train._dock_shift+TRAIN.ART.STAIR_X,TRAIN.ART.STAIR_BASE+.2))
	if not await wait_for(func(): return story_screen_is(DINER), "Top of the train stairs opens formal 0-7", 2400): quit(1); return
	var diner_save := disk_chapter()
	var train_equipment: Dictionary = diner_save.get("h06_checkpoint", {})
	var train_loadout: Dictionary = train_equipment.get("loadout", {})
	var train_reserve := float(train_equipment.get("time_reserve_seconds", -1.0))
	check(diner_save.stage == "PROLOGUE_DINER" and bool(train_equipment.get("helmet", false)) \
		and train_loadout.get("active", "") == "assault_rifle" \
		and int(train_loadout.get("ammo", {}).get("assault_rifle", {}).get("current", -1)) == 5, "0-7 checkpoint saves the final train equipment")
	check(train_reserve >= 6.25 and train_reserve < 12.0, "0-7 checkpoints the partially depleted reserve from the stairs")
	if not await continue_via_menu() or not check(story_screen_is(DINER), "Continue resumes formal 0-7"): quit(1); return
	await camera_shot("01a-rooftop-diner")
	var diner: Node3D = main.current_screen
	var diner_cutscene: Node = diner.get_story_cutscene() if diner.has_method(&"get_story_cutscene") else null
	for _cut_step in 120:
		if not is_instance_valid(diner_cutscene) or not diner_cutscene.is_blocking_controls():
			break
		await advance_story_node(diner_cutscene)
		await ticks(4)
	check(not is_instance_valid(diner_cutscene) or not diner_cutscene.is_blocking_controls(), "0-7 bar counter dialogue finishes and unlocks player movement")
	diner.player.position = Vector3(7.49, 0.018, -0.22)
	diner.player.velocity = Vector3.ZERO
	diner.player.reset_physics_interpolation()
	if not await wait_for(func(): return diner._can_board_taxi(), "0-7 right-side berth offers taxi boarding"): quit(1); return
	await press_key(KEY_E)
	if not await wait_for(func(): return story_screen_is(TAXI), "Boarding the 0-7 taxi opens formal 0-8"): quit(1); return
	check(disk_chapter().stage == "PROLOGUE_TAXI", "0-8 entry is saved to disk")
	if not await continue_via_menu() or not check(story_screen_is(TAXI), "Continue resumes formal 0-8"): quit(1); return
	await camera_shot("01b-night-taxi")
	var night_taxi: Node3D = main.current_screen
	var terminal_approach: float = night_taxi.berths.back().station.position.x + 13.0
	night_taxi.taxi.position = Vector3(terminal_approach, night_taxi.Stops.HOVER_Y, night_taxi._axis(terminal_approach))
	night_taxi.taxi.velocity = Vector3.ZERO
	night_taxi.taxi.reset_physics_interpolation()
	if not await wait_for(func(): return story_screen_is(GARAGE_RETURN), "0-8 docks at the west transfer platform and opens formal 0-9", 2400): quit(1); return
	var return_save := disk_chapter()
	check(return_save.stage == "PROLOGUE_RETURN" and return_save.get("h06_checkpoint", {}) == train_equipment, "0-9 saves its own entry and preserves the train checkpoint")
	if not await continue_via_menu() or not check(story_screen_is(GARAGE_RETURN), "Continue resumes formal 0-9"): quit(1); return
	await camera_shot("01c-garage-return")
	var garage_screen: Node = main.current_screen
	var garage_director: Node = garage_screen.get_node_or_null("GarageStoryDirector") if is_instance_valid(garage_screen) else null
	for _g_step in 280:
		if main._supported_dream_world is CHAPTER and not main.transition_running:
			break
		if is_instance_valid(garage_director):
			await advance_story_node(garage_director)
		await ticks(6)
	if not await wait_for(func(): return main._supported_dream_world is CHAPTER and not main.transition_running, "The 0-9 performance opens formal 1-1", 2400): quit(1); return
	var chapter: CHAPTER = main._supported_dream_world
	check(chapter.blockout.visit==PLAN.Visit.GALLERY and chapter.stage==CHAPTER.Stage.GALLERY and chapter.player.helmet_equipped and chapter.player.selected_weapon_id=="assault_rifle", "1-1 first visit has the equipment from 0-6")
	check(int(chapter.player.ammo_states.assault_rifle.current)==5, "Crossing into 1-1 carries actual remaining ammunition")
	var arrival_reserve: float = chapter.player.time_reserve.seconds
	check(arrival_reserve >= train_reserve and arrival_reserve <= train_reserve + 3.0, "1-1 carries the train reserve, allowing for passive recovery at arrival")
	var sfx: Node = root.get_node_or_null("SFXManager")
	check(sfx == null or (not sfx.music_player.playing and sfx.current_music_id == &""), "Chapter 1 plays without background music")
	await camera_shot("02-hangar")
	if linked_transitions_only:
		var arena_checkpoint := chapter.story_checkpoint_snapshot()
		arena_checkpoint.merge({"checkpoint": CHAPTER.Save.ARENA, "visit": PLAN.Visit.ARENA}, true)
		if not await leave_for_menu(): quit(1); return
		if not check(main.chapter_one.remember_h06(arena_checkpoint), "Seed the existing arena checkpoint in the private profile"): quit(1); return
		if not await continue_from_menu(): quit(1); return
		chapter = main._supported_dream_world
		if not check(chapter.blockout.visit == PLAN.Visit.ARENA, "Continue enters the authentic H06 arena before 1-7"): quit(1); return
	else:
		if not await play_to_arena(chapter): quit(1); return
		chapter = main._supported_dream_world
	await finish_from_arena(chapter)

func play_to_arena(chapter: CHAPTER) -> bool:
	chapter.player.dash_invulnerability_left=600.0
	chapter._place_feet(PLAN.UPPER.observation.get_center())
	if not await wait_for(func(): return chapter.checkpoint==CHAPTER.Save.OBSERVATION, "Observation gallery checkpoint"): return false
	var scientist: Node = chapter.blockout.monitoring_scientist.actor
	chapter.resolve_player_hit(scientist, 1000., chapter.player.global_position)
	if not await wait_for(func(): return chapter.staff_story.scientist_killed and disk_chapter().h06_checkpoint.staff_story.scientist_killed, "Scientist outcome reaches disk in the monitoring room"): return false
	for visit in range(PLAN.Visit.ARENA):
		match visit:
			PLAN.Visit.WEST:
				chapter.stage=CHAPTER.Stage.RETURN
				chapter._set_lower(true)
			PLAN.Visit.EMPTY_HANGAR:
				if not await wait_for(func(): return chapter.checkpoint==CHAPTER.Save.RETURN_BAY, "1-1 return checkpoint"): return false
				if not await continue_via_menu(): return false
				chapter = main._supported_dream_world
				check(chapter.blockout.visit==PLAN.Visit.EMPTY_HANGAR and chapter.stage==CHAPTER.Stage.SEARCH, "Continue restores the return visit")
				check(chapter.staff_story.scientist_killed and chapter.blockout.hangar_crew.aftermath, "Return visit respects the scientist choice after reloading")
			PLAN.Visit.FREIGHT: chapter._start_chase(CHAPTER.Save.CHASE)
			PLAN.Visit.STAFF:
				chapter._place_feet(PLAN.LOWER.duty.get_center())
				if not await wait_for(func(): return chapter.stage==CHAPTER.Stage.APPROACH, "Staff duty room opens access to 1-5"): return false
		var door: Dictionary = PLAN.PASSAGES[visit]
		chapter._place_feet(door.at - door.forward * 0.7)
		await ticks(3)
		chapter._place_feet(door.at + door.forward * 1.1)
		if not await wait_for(func(): return chapter.blockout.visit==visit+1, "Cross doorway into %s" % ["1-2", "1-1 return", "1-3", "1-4", "1-5"][visit], 300): return false
		if chapter.blockout.visit in [PLAN.Visit.WEST, PLAN.Visit.FREIGHT, PLAN.Visit.ARENA]:
			if not await continue_via_menu(): return false
			chapter = main._supported_dream_world
			if not check(chapter.blockout.visit==visit+1, "Continue stays on the far side of doorway %d" % visit): return false
			chapter.player.dash_invulnerability_left = 600.0
	return true

func finish_from_arena(chapter: CHAPTER) -> void:
	chapter.player.dash_invulnerability_left=600.0
	chapter._place_feet(PLAN.ARENA_DECK.get_center())
	if not await wait_for(func(): return is_instance_valid(chapter.boss), "Boarding performance leads to H06", 1600): quit(1); return
	await camera_shot("03-h06")
	chapter.boss.take_damage(10000., chapter.player.global_position, 0., &"player_projectile")
	if not await wait_for(func(): return chapter._viewing_lift_exterior(), "The defeated H06 gives way to the city ride"): quit(1); return
	await ticks(170)
	await camera_shot("04-city")
	if not await wait_for(func(): return is_instance_valid(chapter.upper_dock) and chapter.upper_dock.visible, "The final city pillar opens directly onto 1-7", 2700): quit(1); return
	check(chapter.upper_dock._image.size==root.get_visible_rect().size, "The upper dock image fits the logical window rather than the native viewport")
	check(main.chapter_one.state.stage=="ASCENT" and not main.transition_running, "The dock plays before the chapter completion transaction")
	var dock := chapter.upper_dock.scene
	check(dock.lift.speed>0.0 and dock.lift.travel_audio.playing, "The lift and its motor continue through the last pillar")
	await ticks(12)
	check(dock.carriage.position.z<dock.ART.RISE_RUN-.10 and dock.lift.speed>0.0, "The car is already climbing when the shaft is revealed")
	if not await wait_for(func(): return dock.elapsed>=dock.HOLD_START, "The dock reaches the armed standoff", 1500): quit(1); return
	await camera_shot("05-upper-dock")
	if not await wait_for(func(): return story_screen_is(DISTRICT), "1-7 rescue taxi departure opens formal 1-8", 1600): quit(1); return
	check(disk_chapter().stage == "H06_CHASE" and not disk_chapter().complete, "1-8 entry is saved before chapter completion")
	if not await continue_via_menu() or not check(story_screen_is(DISTRICT), "Continue resumes the district chase"): quit(1); return
	await camera_shot("05a-district-chase")
	var district: Node3D = main.current_screen
	district.run.distance = 50.0
	await press_key(KEY_F5)
	check(main.current_screen == district and district.run.distance < 1.0 and not district.started, "F5 restarts 1-8 without leaving the chapter")
	var final_approach: float = district.STORY_EXIT_DISTANCE - 0.5
	district.started = true
	district.run.distance = final_approach
	district.run.previous_distance = final_approach
	district.run.pursuit_distance = PackedFloat64Array([final_approach - 14.0, final_approach - 19.0, final_approach - 24.0])
	Input.action_press(&"move_up")
	await ticks(6)
	Input.action_release(&"move_up")
	if not check(district.run.outcome == district.RUN.Outcome.ESCAPED, "Driving beyond the district's final bridge escapes the chase"): quit(1); return
	if not await wait_for(func(): return main.chapter_one.state.stage=="COMPLETE" and main.chapter_one.state.complete and not main.transition_running, "1-8 escape ends Chapter 1 cleanly", 600): quit(1); return
	check(disk_chapter().stage=="COMPLETE", "Chapter 1 completion is saved to disk")
	check(main.current_screen.has_signal("return_to_menu_requested"), "Chapter 1 shows completion card without bedroom or coast transition")
	var ending_card: Node = main.current_screen
	await wait_for(func(): return ending_card.get("input_enabled") == true, "Ending card accepts input", 120)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	for i in 40:
		if not is_instance_valid(ending_card) or main.current_screen != ending_card: break
		if not main.transition_running: ending_card._gui_input(click)
		await ticks(4)
	if not await wait_for(func(): return is_instance_valid(main.current_screen) and main.current_screen.has_signal("new_game_requested") and not main.transition_running, "Clicking completion card returns to the main menu", 600): quit(1); return
	await ticks(30)
	await camera_shot("06-complete")
	print("FORMAL_CHAPTER_LOOP checks=",checks," failures=",failures)
	main.queue_free()
	await ticks(6)
	quit(1 if failures else 0)
