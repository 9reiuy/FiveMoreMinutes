extends "res://tests/h06_hangar_crew_entry_test.gd"
const RADIO := preload("res://scripts/levels/chapter_01/west_return_radio.gd")

func snap(label: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(evidence.path_join(label+".png"))

func hear_call(killed: bool) -> void:
	test_staff_story = {"scientist_killed":killed,"introduction_seen":true,"monitoring_shutter_open":true}
	await enter(CHAPTER.Save.PUMP)
	var radio: RADIO = world.blockout.west_radio
	check(is_instance_valid(radio) and not radio.started,"the intercom is idle on entry")
	if not is_instance_valid(radio): return
	world.player.dash_invulnerability_left = 1000.
	world._place_feet(Vector2(-24.,-9.))
	for i in 300:
		for enemy in world.members:
			if is_instance_valid(enemy) and not enemy.dead:
				enemy.take_damage(enemy.maximum_health+100.,world.player.global_position,0.,&"test_clear")
		if world.stage==CHAPTER.Stage.RETURN: break
		await physics_frame
	check(world.stage==CHAPTER.Stage.RETURN,"clearing the pump unlocks the stair")
	world._place_feet(RADIO.FEET+Vector2(2.,1.5))
	for i in 24: await physics_frame
	check(radio.started and radio.phase==0 and radio.caption=="机库呼叫 206。" and not radio.voice.playing and world.player.movement_enabled,
		"the receiver displays its call silently without holding the player")
	if not killed: await snap("radio-call")
	for i in 240:
		if radio.phase==1: break
		await physics_frame
	await frames(12)
	if killed:
		check(radio.voice.stream==RADIO.STATIC and radio.voice.playing and radio.caption.is_empty(),
			"the unanswered receiver plays only static")
	else:
		check(not radio.voice.playing and radio.caption.replace("\n", "")=="收到。你们三个，撤到设备间。",
			"the monitoring scientist replies in a silent caption")
	await snap("radio-static" if killed else "radio-reply")
	await frames(260)
	check(not radio.is_processing() and not radio.voice.playing and not radio.bubble.visible,
		"the radio signs off once and releases its caption")
	var old: WeakRef = weakref(radio)
	world._set_lower(true)
	var exit_door: Dictionary = PLAN.PASSAGES[PLAN.Visit.WEST]
	world._place_feet(exit_door.at-exit_door.forward*.85)
	world.previous_feet = world._feet()
	world.player.set_scripted_locomotion(exit_door.forward,3.3*32.)
	for i in 200:
		await physics_frame
		if world.blockout.visit==PLAN.Visit.EMPTY_HANGAR and world.stage==CHAPTER.Stage.SEARCH: break
	world.player.clear_scripted_locomotion()
	check(world.blockout.visit==PLAN.Visit.EMPTY_HANGAR and world.checkpoint==CHAPTER.Save.RETURN_BAY,
		"the real passage reaches the empty bay and sets the return checkpoint")
	if world.blockout.visit==PLAN.Visit.EMPTY_HANGAR:
		await frames(28)
		if killed: await snap("return-bay")
		world._place_feet(Vector2(.5,9.8))
		await frames(4)
		check(world._can_enter_next() and world.run_interface.ui_layer.get_node_or_null("ChapterObjective")==null,
			"the south passage is available without an objective on the HUD")
		check(world.blockout.hangar_crew.aftermath==killed,"the response agrees with the crew actually found on return")
	# The chapter frees the previous area in batches on rendered/process frames.
	for frame in 360:
		if old.get_ref()==null: break
		await process_frame
	check(old.get_ref()==null,"the streamed-out intercom and its voice are released")

func run() -> void:
	evidence = OS.get_environment("FORKLIFT_EVIDENCE")
	preload("res://tests/support/background_gpu.gd").start(self)
	create_timer(145,true,false,true).timeout.connect(func():quit(3))
	await hear_call(false)
	await hear_call(true)
	await enter(CHAPTER.Save.RETURN_BAY)
	check(world.blockout.visit==PLAN.Visit.EMPTY_HANGAR and world.stage==CHAPTER.Stage.SEARCH
		and world.run_interface.ui_layer.get_node_or_null("ChapterObjective")==null,
		"retry restores the return bay without recreating the objective HUD")
	var failures := checks.filter(func(row: Dictionary):return not row.pass)
	FileAccess.open(evidence.path_join("return.json"),FileAccess.WRITE).store_string(JSON.stringify(checks,"\t"))
	current_scene.queue_free()
	await frames(8)
	print("RETURN_RADIO checks=",checks.size()," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
