extends SceneTree
## Exercises the shipped menu and scene transitions. Move to the authored triggers
## and abbreviate encounters so both save recovery and the ending can run in one test.
const MAIN := "res://scenes/app/main.tscn"
const PROLOGUE := preload("res://scripts/levels/prologue/prologue_world.gd")
const CHAPTER := preload("res://scripts/levels/chapter_01/chapter_world.gd")
const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const TRAIN := preload("res://scripts/levels/prologue/metro/train_chapter.gd")
var main: Node
var out := ""
var checks := 0
var failures := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--artifact-dir="): out = arg.trim_prefix("--artifact-dir=").replace("\\", "/").simplify_path()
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

func camera_shot(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(not image.is_empty() and image.save_png(out.path_join(label + ".png")) == OK, "Game camera " + label)

func disk_chapter() -> Dictionary:
	return main._load_current_version_progress().get("chapter_one", {})

func place_in_prologue(world: PROLOGUE, point: Vector2) -> void:
	world.player.global_position = point * world.CELL_PIXELS
	world.player.velocity = Vector2.ZERO
	await ticks(12)

func clear_wave(world: PROLOGUE) -> void:
	for unit in world.enemy_root.get_children():
		if unit is EmployeeEnemy and not unit.dead:
			unit.take_damage(unit.maximum_health + 100.0, world.player.global_position, 0., &"campaign_test")
	await ticks(12)

func continue_via_menu() -> bool:
	main._exit_to_main_menu_from_pause()
	if not await wait_for(func(): return main.current_screen.has_signal("continue_requested") and not main.transition_running, "Back at the normal menu"): return false
	if DisplayServer.get_name() == "headless": main.current_screen.continue_requested.emit()
	else: main.current_screen._on_wall_action(&"continue")
	return await wait_for(func(): return not main.current_screen.has_signal("continue_requested") and not main.transition_running, "Continue restores a playable scene")

func run() -> void:
	AudioServer.set_bus_mute(0, true)
	main = load(MAIN).instantiate()
	root.add_child(main)
	current_scene = main
	if not await wait_for(func(): return is_instance_valid(main.current_screen) and main.current_screen.has_signal("new_game_requested"), "Formal main menu"): quit(1); return
	if DisplayServer.get_name() == "headless":
		main.current_screen.new_game_requested.emit()
	else:
		main.current_screen._on_wall_action(&"new_game")
		if main.current_screen.has_save: main.current_screen._on_primary()
	if not await wait_for(func(): return main._supported_dream_world is PROLOGUE and not main.transition_running, "New Game enters the authored prologue directly"): quit(1); return
	var pro: PROLOGUE = main._supported_dream_world
	check(pro.is_tutorial_active() and not main.game_phone.can_open(), "Ceiling-terminal tutorial owns input on a fresh run")
	var terminal: Node = pro._tutorial_stage.crt_intro
	check(terminal.phase == terminal.Phase.S0_BOOT and pro._tutorial_stage.facility.tv_stations[0].display_arm.is_at_stop(true), "The hanging terminal opens directly on BIOS check-in without lowering animation")
	await ticks(22)
	await camera_shot("01-tutorial")
	pro.skip_tutorial_to_maintenance()
	if not check(disk_chapter().get("prologue_checkpoint", {}).get("level") == 1, "The hard cut saves 0-1"): quit(1); return
	if not await continue_via_menu(): quit(1); return
	pro = main._supported_dream_world
	check(not pro.is_tutorial_active() and pro.opening_complete and pro.player.selected_weapon_id == "basic", "Continuing 0-1 restores the shot aftermath and the pistol")
	var sfx: Node = root.get_node_or_null("SFXManager")
	check(sfx == null or (not sfx.music_player.playing and sfx.current_music_id == &""), "Prologue 0-1 plays without background music")
	pro.player.dash_invulnerability_left = 600.0
	await clear_wave(pro)
	await place_in_prologue(pro, Vector2(41.36,5.5))
	if not check(disk_chapter().prologue_checkpoint.level==2 and pro.garage_visible, "Cross from 0-1 to 0-2 after the guards fall"): quit(1); return
	await place_in_prologue(pro, Vector2(pro.GARAGE_OFFSET)+Vector2(2.5,16.5))
	await place_in_prologue(pro, Vector2(pro.GARAGE_OFFSET)+Vector2(2.5,14.5))
	if not await wait_for(func(): return pro.van_ambush.stage==pro.VAN_AMBUSH.Stage.COMPLETE, "Garage ambush finishes unloading"): quit(1); return
	await clear_wave(pro)
	var stockroom_door := Vector2(pro.STORAGE_OFFSET)+Vector2(.92,.5)
	await place_in_prologue(pro, stockroom_door)
	if not check(disk_chapter().prologue_checkpoint.level==3 and pro.garage_exit_reached, "Cleared garage opens onto 0-3"): quit(1); return
	if not await continue_via_menu(): quit(1); return
	pro = main._supported_dream_world
	check(pro.garage_exit_reached and not pro.storage_finished and not pro.is_tutorial_active(), "Continue rebuilds the stockroom and its encounter")
	check(pro.player.global_position.distance_to(stockroom_door*pro.CELL_PIXELS)<70, "Stockroom resume spawns inside the saved doorway")
	pro.player.dash_invulnerability_left = 600.0
	await place_in_prologue(pro, Vector2(pro.STORAGE_OFFSET)+Vector2(8.2,2.8))
	await clear_wave(pro)
	await place_in_prologue(pro, Vector2(pro.TRANSIT_OFFSET)+Vector2(6.93,13.51))
	if not check(disk_chapter().prologue_checkpoint.level==4 and pro.storage_finished, "Stockroom reinforcements clear the route to 0-4"): quit(1); return
	await ticks(15)
	await clear_wave(pro)
	var station := Vector2(pro.METRO_OFFSET)
	await place_in_prologue(pro, station+Vector2(-.5,21.36))
	await place_in_prologue(pro, station+Vector2(-.5,19.0))
	if not check(disk_chapter().prologue_checkpoint.level==5 and pro.transit_finished, "Concourse exit opens into 0-5"): quit(1); return
	var metro := pro._metro
	if not await wait_for(func(): return metro.departure.beat==metro.DEPARTURE.Beat.DONE, "Station passengers finish their scene"): quit(1); return
	await clear_wave(pro)
	if not await wait_for(func(): return metro._tail_threshold.is_finite(), "Second train opens its rear door", 3400): quit(1); return
	check(main.chapter_one.state.stage=="PROLOGUE" and main._supported_dream_world==pro, "Station arrival cannot start Chapter One")
	pro.player.configure_weapon("assault_rifle", pro.config, {})
	pro.player.ammo_states["assault_rifle"]["current"] = 7
	pro.player.helmet_equipped = true
	await place_in_prologue(pro, station+Vector2(metro._tail_threshold.x,3.12))
	pro.player.set_scripted_locomotion(Vector2.UP, 120.)
	if not await wait_for(func(): return pro._train != null and not pro._train_transfer, "Boarding enters 0-6", 1600): quit(1); return
	pro.player.clear_scripted_locomotion()
	if not await continue_via_menu(): quit(1); return
	pro = main._supported_dream_world
	if not await wait_for(func(): return pro._train != null and not pro._train_transfer, "Continue boards the train again", 1600): quit(1); return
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
	await place_in_prologue(pro, consist + Vector2(train._dock_shift+TRAIN.ART.STAIR_X,TRAIN.ART.STAIR_BASE+.2))
	if not await wait_for(func(): return main._supported_dream_world is CHAPTER and not main.transition_running, "Top of the train stairs opens formal 1-1", 2400): quit(1); return
	var chapter: CHAPTER = main._supported_dream_world
	check(chapter.blockout.visit==PLAN.Visit.GALLERY and chapter.stage==CHAPTER.Stage.GALLERY and chapter.player.helmet_equipped and chapter.player.selected_weapon_id=="assault_rifle", "1-1 first visit has the equipment from 0-6")
	check(int(chapter.player.ammo_states.assault_rifle.current)==7, "Crossing into 1-1 carries actual remaining ammunition")
	check(sfx == null or (not sfx.music_player.playing and sfx.current_music_id == &""), "Chapter 1 plays without background music")
	await camera_shot("02-hangar")
	chapter.player.dash_invulnerability_left=600.0
	chapter._place_feet(PLAN.UPPER.observation.get_center())
	if not await wait_for(func(): return chapter.checkpoint==CHAPTER.Save.OBSERVATION, "Observation gallery checkpoint"): quit(1); return
	var scientist: Node = chapter.blockout.monitoring_scientist.actor
	chapter.resolve_player_hit(scientist, 1000., chapter.player.global_position)
	if not await wait_for(func(): return chapter.staff_story.scientist_killed and disk_chapter().h06_checkpoint.staff_story.scientist_killed, "Scientist outcome reaches disk in the monitoring room"): quit(1); return
	for visit in range(PLAN.Visit.ARENA):
		match visit:
			PLAN.Visit.WEST:
				chapter.stage=CHAPTER.Stage.RETURN
				chapter._set_lower(true)
			PLAN.Visit.EMPTY_HANGAR:
				if not await wait_for(func(): return chapter.checkpoint==CHAPTER.Save.RETURN_BAY, "1-1 return checkpoint"): quit(1); return
				if not await continue_via_menu(): quit(1); return
				chapter = main._supported_dream_world
				check(chapter.blockout.visit==PLAN.Visit.EMPTY_HANGAR and chapter.stage==CHAPTER.Stage.SEARCH, "Continue restores the return visit")
				check(chapter.staff_story.scientist_killed and chapter.blockout.hangar_crew.aftermath, "Return visit respects the scientist choice after reloading")
			PLAN.Visit.FREIGHT: chapter._start_chase(CHAPTER.Save.CHASE)
			PLAN.Visit.STAFF:
				chapter._place_feet(PLAN.LOWER.duty.get_center())
				if not await wait_for(func(): return chapter.stage==CHAPTER.Stage.APPROACH, "Staff duty room opens access to 1-5"): quit(1); return
		var door: Dictionary = PLAN.PASSAGES[visit]
		chapter._place_feet(door.at - door.forward * 0.7)
		await ticks(3)
		chapter._place_feet(door.at + door.forward * 1.1)
		if not await wait_for(func(): return chapter.blockout.visit==visit+1, "Cross doorway into %s" % ["1-2", "1-1 return", "1-3", "1-4", "1-5"][visit], 300): quit(1); return
		if chapter.blockout.visit in [PLAN.Visit.WEST, PLAN.Visit.FREIGHT, PLAN.Visit.ARENA]:
			if not await continue_via_menu(): quit(1); return
			chapter = main._supported_dream_world
			if not check(chapter.blockout.visit==visit+1, "Continue stays on the far side of doorway %d" % visit): quit(1); return
			chapter.player.dash_invulnerability_left = 600.0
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
	if not await wait_for(func(): return main.chapter_one.state.stage=="COMPLETE" and main.chapter_one.state.complete and not main.transition_running, "The upper dock scene ends Chapter 1 cleanly", 600): quit(1); return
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
