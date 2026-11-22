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
		if current_scene.presentation!=null:
			world = current_scene.presentation.world
			if world!=null and world.chapter_stream_ready and current_scene.presentation.entry_loading==null: break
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
		if not camera.get_viewport().get_visible_rect().grow(-30.).has_point(camera.unproject_position(at)): break
		var screenshot := camera.get_viewport().get_texture().get_image()
		if screenshot.save_png(evidence.path_join(label+".png"))==OK:
			visible_shots.append(label)
		break
	check(label in visible_shots,"the staged "+label+" is visible from the regular player camera")

func review_setpieces() -> void:
	await stage_shot(WORLD.Save.CHASE,Vector2(-1.3,20.1),Vector2(-6.95,14.14),0.,0)
	await capture_setpiece("sorting-jump",.53)
	await stage_shot(WORLD.Save.CHASE,Vector2(2.25,41.2),Vector2(6.1,34.3),0.,1)
	await capture_setpiece("shutter-impact",0.)
	await stage_shot(WORLD.Save.MIDPOINT,Vector2(42.7,86.52),Vector2(23.90,91.25),PI*.5,1)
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
	evidence = OS.get_environment("FORKLIFT_EVIDENCE")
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
		Vector2(37.5,88.5),Vector2(49.3,88.5),Vector2(61.5,88.5)],"the worker route reaches the far end of the transfer hall")
	end_sample("transfer")
	check_jump("transfer hall")
	await via([Vector2(77.5,88.5),Vector2(77.5,74),Vector2(66,74),Vector2(66,50),Vector2(66,34),Vector2(50.3,34)],
		"the chased player reaches the staff fire door")
	await cross_passage(3)
	check(world.stage==WORLD.Stage.STAFF and world.blockout.closed.refuge,"the standard passage still ends the chase and shuts the fire door")
	if OS.get_environment("H06_RECORD_CHASE")=="1": await review_setpieces()
	var result := {"pid":OS.get_process_id(),"checks":checks,"failures":failures,"samples":sections,
		"camera_shots":visible_shots,
		"renderer":RenderingServer.get_current_rendering_method(),"audio":AudioServer.get_driver_name(),"muted":AudioServer.is_bus_mute(0)}
	FileAccess.open(evidence.path_join("freight-chase.json"),FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("H06_FREIGHT_CHASE checks=",checks.size()," failures=",failures.size())
	current_scene.queue_free()
	await frames(8)
	quit(0 if failures.is_empty() else 1)
