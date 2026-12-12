extends SceneTree
## Actual 0-6 world: window trigger, inside-car contact, timed curved departure.
const TRAIN := preload("res://scripts/levels/prologue/metro/train_chapter.gd")
const PROJECTILE := preload("res://scenes/entities/basic_projectile.tscn")
var display: Control
var world: Node3D
var train: TRAIN
var output := ""
var checks := 0
var failures: Array[String] = []
var departure_seconds := 0.0
var recording := false
var recording_start := 0
var last_recording_frame := 0
var movie_frames: Array[Dictionary] = []

func _initialize() -> void:call_deferred("run")
func ticks(count: int) -> void:
	for i in count:await physics_frame
func check(ok: bool,label: String) -> void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures.append(label)
func pose_contact(at: Vector2) -> void:
	var offset: Vector2=world.player.body_collision.global_position-world.player.global_position
	world.player.global_position=train._pixels(at)-offset
	world.player.velocity=Vector2.ZERO
	train._ride_contact = at # Each teleported fixture starts a new movement sample.
	world._update_camera_and_actor_projection(0.0)
	await ticks(3)
func wait_phase(target: int,limit: float) -> void:
	var end:=Time.get_ticks_usec()+int(limit*1000000)
	while train.phase!=target and Time.get_ticks_usec()<end:
		record_frame()
		await process_frame
func seconds(value: float) -> void:
	var end:=Time.get_ticks_usec()+int(value*1000000)
	while Time.get_ticks_usec()<end:
		record_frame()
		await process_frame
func record_frame() -> void:
	if not recording or DisplayServer.get_name()=="headless":return
	var now:=Time.get_ticks_usec()
	if last_recording_frame>0 and now-last_recording_frame<33333:return
	last_recording_frame=now
	var file: String="frames/frame_%04d.png" % movie_frames.size()
	display.world_viewport.get_texture().get_image().save_png(output.path_join(file))
	movie_frames.append({"file":file,"seconds":(now-recording_start)/1000000.0})
func capture(label: String) -> void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image=display.world_viewport.get_texture().get_image()
	check(img.get_size()==Vector2i(1280,720),"Native 0-6 Camera resolution: "+label)
	check(img.save_png(output.path_join(label+".png"))==OK,"Actual Camera: "+label)
func check_boss_turn_registration(actor: EmployeeEnemy) -> void:
	var saved_facing := actor.facing_back
	for back: bool in [false, true, false]:
		actor._set_back_facing(back)
		var hem := actor.body_pivot_base_position.y + actor.body_base_position.y + actor.body.get_rect().end.y
		var left := actor.left_leg_base_position.y + actor.left_leg.get_rect().end.y
		var right := actor.right_leg_base_position.y + actor.right_leg.get_rect().end.y
		check(actor.body.texture.get_height() == 9 and Vector2(left - hem, right - hem) == Vector2(5, 5),
				"Boss jacket and both legs keep the painted height on turn, back=%s" % back)
	actor._set_back_facing(saved_facing)

func boss_contact_inside(label: String) -> void:
	var bridge: Node3D=train.boss.get_meta(&"depth_visual_bridge").get_ref()
	var contact: Vector3=train._boss_carriage.to_local(bridge._character_ground())
	check(contact.is_equal_approx(train._boss_seat),"Visual contact follows the actual carriage anchor: "+label)
	check(absf(contact.z)<.70 and absf(contact.x)<TRAIN.CONSIST.D.HALF_CAR-.7 and absf(contact.y-.12)<.005,"Boss contact remains inside the cabin and on its floor: "+label)
	print("BOSS_CONTACT ",label," local=",contact," actor=",train._local(train.boss.global_position)," rival_offset=",train.art.rival_train.root.position.x)

func flight_probe(at: Vector2, direction: Vector2, faction: StringName) -> Node2D:
	var shot := PROJECTILE.instantiate() as Node2D
	shot.position = train._pixels(at)
	shot.setup(direction, 100.0, 180.0, 320.0, faction)
	world.add_projectile(shot)
	return shot

func verify_private_mute() -> bool:
	var settings := root.get_node_or_null("SettingsManager")
	var persisted := ConfigFile.new()
	var profile := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	return not output.is_empty() and profile.begins_with(output + "/") \
		and persisted.load("user://game_settings.cfg") == OK \
		and float(persisted.get_value("audio", "master_volume", -1)) == 0.0 \
		and settings != null and settings.get_volume(&"master_volume") == 0.0 and AudioServer.is_bus_mute(0)

func clear_last_guard(last_guard: EmployeeEnemy) -> bool:
	var front := Vector2(TRAIN.CONSIST.center(TRAIN.FRONT), 0.0)
	train.active_car = TRAIN.FRONT
	world.set_current_room_id(TRAIN.FRONT)
	await pose_contact(front - Vector2(1.25, 0.0))
	train._activate_crew(last_guard, TRAIN.FRONT)
	last_guard.global_position = train._pixels(front + Vector2(1.15, 0.0))
	last_guard.set_physics_process(false)
	world.player.dash_invulnerability_left = 1000.0
	world._update_camera_and_actor_projection(0.0)
	var clock: Node = world._get_dream_time_controller()
	clock.begin_manual_bullet_time()
	await ticks(3)
	check(is_equal_approx(Engine.time_scale, clock.MANUAL_TIME_SCALE), "Manual slow time works before the last shot")
	var target := train._local(last_guard.hurtbox_collision.global_position)
	var passing := flight_probe(front - Vector2(2.2, .52), Vector2.RIGHT, &"player")
	# Inject pending combat feedback on the real death signal, before arrival starts.
	last_guard.defeated.connect(func(_at: Vector2, _legacy: int) -> void:
		clock.begin_reaction_time()
		clock.reset_hit_stop()
		clock.request_hit_stop(.03, .3, 0.0), CONNECT_ONE_SHOT)
	var shot := flight_probe(target - Vector2(.62, 0.0), Vector2.RIGHT, &"player")
	for step in 100:
		if last_guard.dead: break
		await physics_frame
	var killed: bool = last_guard.dead and (not is_instance_valid(shot) or shot.consumed)
	check(killed, "The last regular guard dies to a real projectile")
	if not killed: return false
	var travel_before: float = passing.traveled if is_instance_valid(passing) else INF
	var body_before := last_guard.global_position
	var pose_before := last_guard.character_visual.transform
	var head_before := last_guard.ragdoll_head_pos
	var age_before := last_guard.corpse_elapsed_time
	await ticks(7)
	check(train.phase == TRAIN.Phase.COAST and not world.player.movement_enabled and not world.player.attacking_enabled,
		"Completing the player train starts the original station approach with input held")
	check(is_equal_approx(Engine.time_scale, 1.0) and clock.reaction_remaining_real == 0.0 and not clock.hitstop_active,
		"Arrival releases last-hit slow time while the player's manual reserve is held")
	check(is_instance_valid(passing) and passing.traveled > travel_before + 8.0,
		"The in-flight projectile keeps traveling during the station approach")
	var body_moved := not last_guard.global_position.is_equal_approx(body_before) \
		or not last_guard.character_visual.transform.is_equal_approx(pose_before) \
		or not last_guard.ragdoll_head_pos.is_equal_approx(head_before)
	check(last_guard.corpse_elapsed_time > age_before and body_moved,
		"The last guard's actual corpse keeps moving during the station approach")
	await capture("05a_station_last_kill")
	return true

func run() -> void:
	create_timer(100.0,true,false,true).timeout.connect(func() -> void:quit(2))
	Engine.max_fps=60
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--artifact-dir="):
			output = arg.trim_prefix("--artifact-dir=").replace("\\", "/").simplify_path()
	if not verify_private_mute():
		AudioServer.set_bus_mute(0, true)
		printerr("The train test requires a private profile beneath --artifact-dir with Master set to 0.")
		quit(2)
		return
	print("BOSS_WINDOW pid=", OS.get_process_id(), " audio=", AudioServer.get_driver_name())
	preload("res://tests/support/background_gpu.gd").start(self)
	display=load("res://scenes/levels/prologue/Prologue.tscn").instantiate()
	root.add_child(display)
	current_scene=display
	world=display.world
	world._begin_train_preparation()
	var prepared_art: TRAIN.ART = world._prepared_train.art
	while not prepared_art.preparation_complete():
		prepared_art.prepare_step()
	check(world._train == null and not prepared_art.root.is_visible_in_tree(), "Prepared train stays hidden before boarding")
	var prepared_solids: Node2D = prepared_art.player_train._solids
	check(prepared_solids.get_child_count() > 0 and prepared_solids.get_children().all(func(body: Node) -> bool:
		return body is StaticBody2D and body.collision_layer == 0), "Prepared train collision stays inactive before boarding")
	var prepared_root_ref: WeakRef = weakref(prepared_art.root)
	var prepared_solids_ref: WeakRef = weakref(prepared_solids)
	world.regenerate(world.seed)
	await ticks(5)
	check(world._prepared_train == null and prepared_root_ref.get_ref() == null and prepared_solids_ref.get_ref() == null,
		"Restart releases the unboarded train and its inactive collision")
	await world.begin_train_chapter(true)
	if not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0,true)
		quit(2)
		return
	train=world._train
	check(RenderingServer.get_current_rendering_method()=="forward_plus","Project uses Forward+ for the actual 0-6 world")
	world.player.set_physics_process(false)
	world.player.dash_invulnerability_left=1000.0
	train.active_car=TRAIN.BOSS_TRIGGER_CAR
	for i in range(TRAIN.BOSS_TRIGGER_CAR):TRAIN.CONSIST.open_gate(train.art.player_train.car_gates[i],1.0)
	check(TRAIN.BOSS_TRIGGER_CAR == TRAIN.CONSIST.CAR_COUNT - 3 and train.crews[TRAIN.BOSS_TRIGGER_CAR].is_empty()
		and world.enemy_root.get_children().all(func(enemy: Node) -> bool:
			return int(enemy.get_meta(&"dream_room_id", -1)) != TRAIN.BOSS_TRIGGER_CAR),
		"The third-from-last car contains no regular enemies")
	await pose_contact(Vector2(TRAIN.CONSIST.center(TRAIN.BOSS_TRIGGER_CAR-1)+4.25,.92))
	check(train.phase==TRAIN.Phase.RIDE and train.boss==null,"The prior car's facing glass does not trigger")
	await pose_contact(Vector2(TRAIN.CONSIST.joint(TRAIN.BOSS_TRIGGER_CAR-1)+.6,.92))
	check(train.phase==TRAIN.Phase.RIDE and train.boss==null,"The third-from-last car's gangway does not trigger")
	await pose_contact(Vector2(TRAIN.BOSS_TRIGGER_CENTER,.92))
	check(train.phase==TRAIN.Phase.RIDE and train.boss==null,"Central window mullion does not trigger")
	await pose_contact(Vector2(TRAIN.BOSS_TRIGGER_CENTER+2.5,.92))
	check(train.phase==TRAIN.Phase.RIDE and train.boss==null,"Solid wall infill does not trigger the glass encounter")
	await pose_contact(Vector2(TRAIN.BOSS_TRIGGER_X-.2,0.0))
	check(train.phase==TRAIN.Phase.RIDE and train.boss==null,"Aisle before the forward glass does not trigger early")
	await pose_contact(Vector2(TRAIN.BOSS_TRIGGER_X-.2,-.92))
	check(train.phase==TRAIN.Phase.RIDE and train.boss==null,"Opposite-side window does not trigger")
	var rear_pane: Vector2 = TRAIN.CONSIST.WINDOW_SPANS[1]
	await pose_contact(Vector2(TRAIN.BOSS_TRIGGER_CENTER + rear_pane.x - .13, .92))
	# Cross the rearward pane before the forward-aisle trigger can apply.
	var contact_offset: Vector2 = world.player.body_collision.global_position - world.player.global_position
	world.player.global_position = train._pixels(Vector2(TRAIN.BOSS_TRIGGER_CENTER + rear_pane.y + .16, .92)) - contact_offset
	await ticks(3)
	check(train.phase==TRAIN.Phase.APPROACH and is_instance_valid(train.boss),"Moving across a facing pane triggers even when the step ends past it")
	var captured_arrival:=false
	var captured_talk:=false
	var end:=Time.get_ticks_usec()+12000000
	while train.phase==TRAIN.Phase.APPROACH and Time.get_ticks_usec()<end:
		if not captured_arrival and train._phase_elapsed>=TRAIN.APPROACH_SECONDS-.05:
			captured_arrival=true
			await capture("01_parallel_window_arrival")
		if not captured_talk and train._taunt_line==0:
			captured_talk=true
			await seconds(.25)
			await capture("02_speaker_inside_car")
		await process_frame
	check(train.phase==TRAIN.Phase.BOSS,"Dialogue completes into ordinary boss combat")
	if train.phase!=TRAIN.Phase.BOSS:quit(1);return
	check(absf(train._local(train.boss.body_collision.global_position).x-train._local(world.player.body_collision.global_position).x)<.12,"Boss arrives parallel to the player's window")
	boss_contact_inside("combat")
	check_boss_turn_registration(train.boss)
	await capture("03_combat_inside_car")
	var actual_car:=train._boss_carriage
	check(actual_car==train.art.rival_train._car(TRAIN.FRONT),"Speaker belongs to the rival's actual front carriage despite the relative offset")
	var alive_before:=0
	for crew: Array in train.crews:
		for enemy in crew:
			if is_instance_valid(enemy) and not enemy.dead:alive_before+=1
	check(alive_before>0 and train._local(world.player.global_position).x<TRAIN.CONSIST.joint(TRAIN.FRONT-1),"Early defeat fixture still has frontward combat and is far from the first carriage")
	var player_at := train._local(world.player.body_collision.global_position)
	var player_shot := flight_probe(player_at + Vector2(0.0,-.55),Vector2.LEFT,&"player")
	var enemy_shot := flight_probe(player_at + Vector2(-.85,0.0),Vector2.RIGHT,&"enemy")
	world.player.dash_invulnerability_left = 0.0
	world.player.invulnerability_left = 0.0
	var player_hp: float = world.player.current_health
	var defeated_at:=Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(output.path_join("frames"))
	recording=true
	recording_start=defeated_at
	world.request_hit_stop(&"heavy")
	world.resolve_player_hit(train.boss, TRAIN.BOSS_HEALTH+100.0, world.player.global_position, &"player_projectile")
	check(train.phase==TRAIN.Phase.FALL and not world.player.movement_enabled,"Defeat immediately starts the timed cinematic wait")
	check(not train._intro_frozen.is_empty(),"Nearby guards wait during the departure cinematic")
	check(player_shot.is_physics_processing() and enemy_shot.is_physics_processing(),"In-flight shots retain simulation at the moment of defeat")
	await ticks(4)
	check(is_instance_valid(player_shot) and player_shot.traveled > 8.0 and is_equal_approx(Engine.time_scale,1.0),
		"A live shot advances at normal speed during the Boss fall")
	await ticks(8)
	check((not is_instance_valid(enemy_shot) or enemy_shot.consumed) and world.player.current_health == player_hp,
		"A live enemy shot finishes its flight safely while controls are held")
	await seconds(1.65)
	check(train.phase==TRAIN.Phase.FALL,"Train remains parallel during the two-second defeat pause")
	await wait_phase(TRAIN.Phase.SPLIT,2.0)
	departure_seconds=(Time.get_ticks_usec()-defeated_at)/1000000.0
	check(train.phase==TRAIN.Phase.SPLIT and departure_seconds>=1.90 and departure_seconds<2.25,"Turning begins two seconds after defeat without waiting for the front carriage")
	print("DEPARTURE_SECONDS ",departure_seconds)
	await seconds(.45)
	check(absf(actual_car.rotation.y)>.02,"Rival follows a curved turnout immediately after the delay")
	boss_contact_inside("turning")
	await capture("04_curved_departure")
	await wait_phase(TRAIN.Phase.CLEAR_CARS,5.0)
	record_frame()
	recording=false
	FileAccess.open(output.path_join("movie_timing.json"),FileAccess.WRITE).store_string(JSON.stringify(movie_frames,"\t"))
	check(train.phase==TRAIN.Phase.CLEAR_CARS and world.player.movement_enabled,"Rival departure restores movement for remaining carriage combat")
	check(not train.art.rival_train.root.visible and train.boss==null and train._intro_frozen.is_empty(),"Departed boss and frozen-combat state clean up")
	check(train.art.station==null,"Station does not bypass remaining live guards")
	var alive_after:=0
	var last_guard: EmployeeEnemy = train.crews[TRAIN.FRONT].back()
	for crew: Array in train.crews:
		for enemy in crew:
			if is_instance_valid(enemy) and not enemy.dead:
				alive_after+=1
				if enemy != last_guard:
					enemy.take_damage(enemy.maximum_health+100.0,world.player.global_position,0.0,&"route_finish_test")
	check(alive_after==alive_before,"Departure does not delete remaining player-train enemies")
	if not await clear_last_guard(last_guard):
		quit(1)
		return
	await wait_phase(TRAIN.Phase.PLATFORM,10.0)
	check(train.phase==TRAIN.Phase.PLATFORM and world.player.movement_enabled,"Departure still leads to a usable station exit")
	check(is_instance_valid(last_guard) and last_guard.death_landed, "The last guard's body has landed by the time the platform opens")
	await ticks(3)
	var clock: Node = world._get_dream_time_controller()
	check(clock.is_manual_bullet_time_active() and is_equal_approx(Engine.time_scale, clock.MANUAL_TIME_SCALE),
		"Manual slow time still works when controls return at the platform")
	clock.end_manual_bullet_time()
	await capture("05_station_after_departure")
	var previous: WeakRef=weakref(train.art.root)
	world.regenerate(world.seed)
	await ticks(5)
	check(previous.get_ref()==null and world._train==null,"Reset releases train anchors, countdown and turnout")
	await world.begin_train_chapter(true)
	train=world._train
	world.player.set_physics_process(false)
	train.active_car=TRAIN.BOSS_TRIGGER_CAR
	await pose_contact(Vector2(TRAIN.CONSIST.joint(TRAIN.BOSS_TRIGGER_CAR-1)+.6,.92))
	check(train.phase==TRAIN.Phase.RIDE,"Repeat entry does not retain an old boss trigger")
	await pose_contact(Vector2(TRAIN.BOSS_TRIGGER_X,.92))
	check(train.phase==TRAIN.Phase.APPROACH,"Repeat entry still triggers at the glass")
	world.regenerate(world.seed)
	await ticks(5)
	check(world._train==null and world.player.movement_enabled and not world.player.combat_dialogue_active,"Reset during dialogue restores player control")
	await world.begin_train_chapter(true)
	train=world._train
	world.player.set_physics_process(false)
	train.active_car=TRAIN.BOSS_TRIGGER_CAR
	await pose_contact(Vector2(TRAIN.BOSS_TRIGGER_CENTER+.8,.92))
	check(train.phase==TRAIN.Phase.APPROACH,"Restored central glass also triggers, without requiring one particular pane")
	world.regenerate(world.seed)
	await ticks(5)
	check(world._train==null and world.player.movement_enabled,"Repeated central-window reset leaves no control lock")
	display.free()
	await ticks(3)
	FileAccess.open(output.path_join("validation.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"departure_seconds":departure_seconds,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"scope":"Actual 0-6 window trigger, cabin contact, 2s early-defeat curved departure with live guards, remaining own-train combat, station and repeated/reset activation; Camera readbacks are not a performance sample."},"\t"))
	print("BOSS_WINDOW checks=",checks," failures=",failures)
	quit(0 if failures.is_empty() else 1)
