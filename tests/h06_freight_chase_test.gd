extends "res://tests/chapter1_route_test.gd"
## A matched sample on the two freight checkpoints, through the ordinary chapter scene.
const MOTION := preload("res://scripts/levels/chapter_01/crawler_motion.gd")
var sampling := false
var frame_times: Array[float] = []
var sections: Array[Dictionary] = []
var previous_usec := 0
var last_jump := MOTION.Jump.NONE
var observed_shutter := false
var shutter_contact := false
var beat_frames: Array[Dictionary] = []
var visible_shots: Array[String] = []
var start_frame := 0

func open_chase(save: int) -> void:
	set_meta(WORLD.RETRY_KEY,{"checkpoint":save})
	check(change_scene_to_file(LAB)==OK,"the normal chapter scene opens at the freight checkpoint")
	await scene_changed
	for i in 2400:
		await process_frame
		world = current_scene.world
		if world!=null and world._session_initialized and current_scene.entry_loading==null: break
	if not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0,true)
		quit(2)
		return
	root.get_node("DreamTimeController").slow_time_enabled = false
	Engine.time_scale = 1.
	check(is_instance_valid(world.crawler_motion) and world.stage==WORLD.Stage.CHASE,"the real six-legged chase is active")

func sample_frame() -> void:
	if not sampling: return
	var now := Time.get_ticks_usec()
	if previous_usec>0: frame_times.append((now-previous_usec)*.001)
	previous_usec = now

func begin_sample() -> void:
	frame_times.clear()
	beat_frames.clear()
	last_jump = MOTION.Jump.NONE
	observed_shutter = world.breached
	previous_usec = 0
	start_frame = Engine.get_process_frames()
	sampling = true

func observe_setpieces() -> void:
	if not sampling: return
	observe_crawler()
	var motion: MOTION = world.crawler_motion
	var at := motion.model.position
	if motion.jump!=last_jump:
		last_jump = motion.jump
		beat_frames.append({"kind":"jump","phase":motion.jump,"at":str(at),"frame":Engine.get_process_frames()})
	if world.breached and not observed_shutter:
		observed_shutter = true
		for index in motion.get_slide_collision_count():
			shutter_contact = shutter_contact or motion.get_slide_collision(index).get_collider()==motion.heavy_gate.get_parent()
		beat_frames.append({"kind":"shutter","contact":shutter_contact,"at":str(at),"frame":Engine.get_process_frames()})

func stage_shot(save: int, player_at: Vector2, mech_at: Vector2, yaw: float, next_jump: int) -> void:
	await open_chase(save)
	world._place_feet(player_at)
	world.crawler_motion.teleport(Vector3(mech_at.x,0.,mech_at.y),yaw)
	world.chase_distance = world.mech_path.get_closest_offset(mech_at)
	world._chase_jump_index = next_jump
	world.chase_grace = .80

func capture_setpiece(label: String, flight_progress: float) -> void:
	var motion := world.crawler_motion
	var shutter = world.blockout.heavy_shutter
	for i in 240:
		await physics_frame
		var at: Vector3
		if flight_progress>0.:
			if motion.jump!=MOTION.Jump.FLIGHT or motion.air_age<motion.flight_duration*flight_progress: continue
			at = motion.model.global_position+Vector3.UP*1.15
		else:
			if not shutter.is_physics_processing(): continue
			await frames(6)
			at = shutter.global_position+Vector3(0.,1.4,1.2)
		await RenderingServer.frame_post_draw
		var camera := world.camera_3d
		var subject: Vector3 = world.to_global(Vector3(world._feet().x,1.,world._feet().y))
		check(camera.is_position_in_frustum(subject) and absf(camera.fov-world.GAMEPLAY_CAMERA_FOV)<.5,"player framing is preserved for "+label)
		print("H06 camera ",label," impact in frustum ",camera.is_position_in_frustum(at))
		var screenshot := camera.get_viewport().get_texture().get_image()
		if screenshot.save_png(evidence.path_join(label+".png"))==OK:
			visible_shots.append(label)
		break
	check(label in visible_shots,"record the player view during "+label)

func review_setpieces() -> void:
	await stage_shot(WORLD.Save.CHASE,Vector2(-1.3,20.1),Vector2(-6.95,14.14),0.,0)
	await capture_setpiece("sorting-jump",.53)
	await stage_shot(WORLD.Save.CHASE,Vector2(2.25,41.2),Vector2(6.1,34.3),0.,1)
	await capture_setpiece("shutter-impact",0.)
	await stage_shot(WORLD.Save.MIDPOINT,Vector2(23.9,88.5),Vector2(13.05,74.5),PI*.5,1)
	await capture_setpiece("transfer-jump",.90)

func end_sample(label: String) -> void:
	sampling = false
	if frame_times.is_empty(): return
	var sorted := frame_times.duplicate()
	sorted.sort()
	sections.append({"section":label,"start_frame":start_frame,"frames_ms":frame_times.duplicate(),
		"events":beat_frames.duplicate(),"count":sorted.size(),
		"p50":sorted[floori(sorted.size()*.5)],"p95":sorted[floori(sorted.size()*.95)],
		"p99":sorted[floori(sorted.size()*.99)],"max":sorted[-1],
		"over20":sorted.filter(func(ms: float):return ms>20.).size()})

func check_jump(label: String) -> void:
	var phases := beat_frames.filter(func(row: Dictionary):return row.kind=="jump").map(func(row: Dictionary):return row.phase)
	check(phases==[MOTION.Jump.CROUCH,MOTION.Jump.PUSH,MOTION.Jump.FLIGHT,MOTION.Jump.COMPRESS,MOTION.Jump.RECOVER,MOTION.Jump.NONE],
		label+" completes one physical crouch, takeoff, flight and landing recovery")
	print("H06_FREIGHT_BEATS ",label," ",beat_frames)

func run() -> void:
	if not _silence_check(): return
	root.get_node("SettingsManager").settings_loaded.connect(_silence_check)
	evidence = OS.get_environment("FORKLIFT_EVIDENCE")
	if evidence.is_empty(): evidence = "user://h06_freight"
	DirAccess.make_dir_recursive_absolute(evidence)
	preload("res://tests/support/background_gpu.gd").start(self)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	process_frame.connect(sample_frame)
	physics_frame.connect(observe_setpieces)
	await open_chase(WORLD.Save.CHASE)
	check(world.blockout.freight_leaf.visible and world.blockout.freight_stop.collision_layer!=0,
		"the heavy shutter starts as a solid closed door")
	var gate:Vector2 = world.PLAN.HEAVY_GATE.get_center()
	var crawler := gate+Vector2.UP*3.5
	var visible_feet := gate+Vector2.UP*1.6
	var hidden_feet := gate+Vector2.DOWN*2.
	var visible_line:bool = world._searchlight_has_line(crawler,visible_feet)
	var blocked_line:bool = world._searchlight_has_line(crawler,hidden_feet)
	check(visible_line and not blocked_line and world._chase_facing(crawler,visible_feet,visible_line,.016)==visible_feet,
		"the pursuit fixes on the runner in the visible vehicle lane")
	check(world._chase_facing(crawler,hidden_feet,blocked_line,.35)==visible_feet
		and world._chase_facing(crawler,hidden_feet,blocked_line,.55)==Vector2.INF,
		"the closed shutter briefly preserves the last sighting, then releases the crawler to face its route")
	begin_sample()
	await via([Vector2(2.4,20.05)],"the real player approaches the inspection trench")
	await roll("move_down")
	await via([Vector2(-4.9,27),Vector2(-4.9,37.5)],"the chase crosses the inspection trench to the personnel shutter")
	await roll("move_down")
	await via([Vector2(-4.9,44),Vector2(-3.5,55.5),Vector2(-3.5,59.8),Vector2(12.1,60.1),Vector2(12.1,62.7)],
		"the sorting and loading route reaches the midpoint")
	end_sample("sorting")
	check_jump("inspection trench")
	check(absf(world.camera_3d.fov-world.GAMEPLAY_CAMERA_FOV)<.5 and world.camera_lead.length()<.05,"normal chase framing never pans back to the crawler")
	check(world.blockout.aftershock.spilled>0 and world.blockout.aftershock.plume>0,"impacts shed cargo and make dust near the player")
	check(world.breached and shutter_contact and world.checkpoint==WORLD.Save.MIDPOINT,
		"the actual H06 collider strikes and clears the heavy shutter before the midpoint")
	check(not world.blockout.freight_leaf.visible and world.blockout.freight_stop.collision_layer==0
		and world.blockout.heavy_shutter.panels.all(func(panel):return panel.mesh.visible),
		"the opened doorway shows bent sections and no longer blocks the vehicle lane")
	var previous_room: WeakRef = weakref(world.blockout.floor_root)
	await open_chase(WORLD.Save.MIDPOINT)
	check(previous_room.get_ref()==null,"loading the midpoint frees the previous room and its flying debris")
	check(world.breached and world.blockout.heavy_shutter.panels.all(func(panel):return panel.settled),
		"a midpoint retry restores the broken shutter and its settled panels")
	begin_sample()
	await via([Vector2(12.1,77),Vector2(12.1,88.5),Vector2(25.8,88.5),Vector2(25.8,99.),Vector2(37.5,99.),
		Vector2(37.5,88.5),Vector2(45.9,88.55),Vector2(47.75,95.9),Vector2(56.,96.2)],"the worker takes the outside lane around H06")
	check(world._chase_jump_index>=2 and world.blockout.mech.position.z<90. and not world._cut_committed,"H06 has crossed the inside deck and waits clear of the outside lane")
	await via([Vector2(65.8,96),Vector2(66.5,88.4)],"the outer lane reconnects beyond the landing")
	end_sample("transfer")
	check(vehicle_frames>400 and not clearance_failure.is_finite(),"grounded H06 clears the inside corner and both landings")
	check_jump("transfer hall")
	await via([Vector2(77.5,88.5),Vector2(77.5,74),Vector2(66,74),Vector2(66,50),Vector2(66,34),Vector2(50.3,34)],
		"the chased player reaches the staff fire door")
	await cross_passage(3)
	check(world.stage==WORLD.Stage.STAFF and world.blockout.closed.refuge,"the standard passage still ends the chase and shuts the fire door")
	await frames(75)
	await via([Vector2(43.,34.),Vector2(36.,34.),Vector2(31.55,34.),Vector2(31.55,36.)],"reach the clinic under fire door pressure")
	await frames(165)
	check(world.ramp_distance<.1 and world.blockout.transfer.strikes>0,"the pursuer stays below while the fire door is under load")
	physics_frame.connect(observe_crawler)
	await rescue_worker()
	physics_frame.disconnect(observe_crawler)
	for i in 1440:
		observe_crawler()
		if world.ramp_distance>=world.escape_path.get_baked_length()-.1: break
		await physics_frame
	check(climbed_ramp and world.ramp_distance>=world.escape_path.get_baked_length()-.1 and not clearance_failure.is_finite(),
		"the crawler has room to turn from the ramp onto the hoist bridge")
	if OS.get_environment("H06_RECORD_CHASE")=="1": await review_setpieces()
	var result := {"pid":OS.get_process_id(),"checks":checks,"failures":failures,"samples":sections,
		"camera_shots":visible_shots,
		"renderer":RenderingServer.get_current_rendering_method(),"audio":AudioServer.get_driver_name(),"muted":AudioServer.is_bus_mute(0)}
	FileAccess.open(evidence.path_join("freight-chase.json"),FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("H06_FREIGHT_CHASE checks=",checks.size()," failures=",failures.size())
	current_scene.queue_free()
	await frames(8)
	quit(0 if failures.is_empty() else 1)
