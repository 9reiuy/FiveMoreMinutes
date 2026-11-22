extends "res://tests/h06_freight_chase_test.gd"
## Replay the actual passage twice: standing in the landing zone and rolling clear.
const ENTRY := preload("res://scripts/levels/chapter_01/freight_entry.gd")

func open_entry(save: int) -> void:
	set_meta(WORLD.RETRY_KEY,{"checkpoint":save})
	check(change_scene_to_file(LAB)==OK,"open chapter at the ordinary freight entry checkpoint")
	await scene_changed
	var headless := DisplayServer.get_name()=="headless"
	for i in 2400:
		await process_frame
		if current_scene.presentation==null: continue
		world = current_scene.presentation.world
		if world!=null and (headless or world.chapter_stream_ready) and current_scene.presentation.entry_loading==null: break
	if not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0,true)
		quit(2)
		return
	root.get_node("DreamTimeController").slow_time_enabled = false
	Engine.time_scale = 1.

func enter_freight() -> bool:
	Input.action_press("move_down")
	for i in 180:
		if world.freight_entry!=null: break
		await physics_frame
	Input.action_release("move_down")
	var started := world.blockout.visit==PLAN.Visit.FREIGHT and world.freight_entry!=null and world.freight_entry.active()
	check(started,"walking in from the empty hangar initiates the three-impact entrance")
	return started

func record_impact(index: int) -> void:
	var camera := world.camera_3d
	var gate := PLAN.REAR_GATE.get_center()
	var view := camera.get_viewport().get_visible_rect().grow(-28.)
	var points := [Vector3(PLAN.REAR_GATE.position.x,2.2,gate.y),Vector3(PLAN.REAR_GATE.end.x,2.2,gate.y),
		Vector3(world._feet().x,.8,world._feet().y)]
	check(points.all(func(at: Vector3): return view.has_point(camera.unproject_position(world.to_global(at)))),
		"normal gameplay camera frames the whole shutter and runner on impact %d"%index)
	var label := "impact-%d"%index
	var shot := camera.get_viewport().get_texture().get_image()
	if shot.save_png(evidence.path_join(label+".png"))==OK: visible_shots.append(label)

func record_warning(warning: Node3D) -> void:
	var camera := world.camera_3d
	var shot := camera.get_viewport().get_texture().get_image()
	var zone := PLAN.REAR_DEBRIS_ZONE
	var center := zone.get_center()
	var samples: Array[Vector2] = [Vector2(zone.position.x,center.y),Vector2(zone.end.x,center.y),
		Vector2(center.x,zone.end.y),center]
	for point in samples:
		var at := Vector2i(camera.unproject_position(world.to_global(Vector3(point.x,warning.position.y,point.y))))
		var area := Rect2i(at-Vector2i(13,13),Vector2i(26,26)).intersection(Rect2i(Vector2i.ZERO,shot.get_size()))
		var red_pixels := 0
		for x in range(area.position.x,area.end.x,2):
			for y in range(area.position.y,area.end.y,2):
				var pixel := shot.get_pixel(x,y)
				if pixel.r>.14 and pixel.r>maxf(pixel.g,pixel.b)*1.5: red_pixels += 1
		check(red_pixels>=10,"the actual camera shows red across the marked floor at "+str(point))
	if shot.save_png(evidence.path_join("dodge-warning.png"))==OK: visible_shots.append("dodge-warning")

func observe_entry(dodge: bool, record: bool) -> void:
	var entry := world.freight_entry
	var door = world.blockout.rear_shutter
	var warning: MeshInstance3D = world.blockout.rear_debris_warning
	var health: float = world.player.current_health
	var impacts: Array[float] = []
	var seen_warning := false
	var rolled := false
	var last_phase := entry.phase
	var photographed_debris := false
	var photographed_warning := false
	var lamp_checked := false
	var incoming := 0
	var fast_strips := true
	var incoming_duration := INF
	var breach_at := Vector3.INF
	var initial_advance := 0.
	var last_breach_z := -INF
	var forward_through_door := true
	check(not world.player.movement_enabled and door.leaf.visible and not world.crawler_motion.rear_gate.disabled,
		"the runner faces a solid closed door at the start of the shot")
	begin_sample()
	for i in 660:
		await physics_frame
		if entry.phase!=last_phase:
			last_phase = entry.phase
			beat_frames.append({"kind":"phase","phase":entry.phase,"frame":Engine.get_process_frames(),
				"crawler_z":world.crawler_motion.model.position.z})
			if entry.phase==ENTRY.Phase.DEBRIS:
				breach_at = world.crawler_motion.model.position
				for panel in door.panels:
					if not panel.airborne_hazard: continue
					incoming += 1
					var launch: Vector3 = panel.velocity
					fast_strips = fast_strips and Vector2(launch.x,launch.z).length()>14. and launch.y<3.5
				check(not world.blockout.rear_top_black.visible and world.blockout.mech.visible,
					"TopBlack opens and H06 is revealed with the torn steel")
		if entry.phase==ENTRY.Phase.DEBRIS:
			var crawler_z: float = world.crawler_motion.model.position.z
			forward_through_door = forward_through_door and crawler_z>=last_breach_z-.003
			last_breach_z = crawler_z
			if not door.has_incoming_debris():
				incoming_duration = minf(incoming_duration,entry.phase_age)
			if entry.phase_age<=.034:
				initial_advance = maxf(initial_advance,crawler_z-breach_at.z)
		if entry.hit_count>impacts.size():
			impacts.append(door.buckle_depth)
			var collision := false
			for j in world.crawler_motion.get_slide_collision_count():
				collision = collision or world.crawler_motion.get_slide_collision(j).get_collider()==world.crawler_motion.rear_gate.get_parent()
			check(collision,"impact %d originates from a physical shutter collision"%entry.hit_count)
			if entry.hit_count<3:
				check(door.leaf.visible and not world.crawler_motion.rear_gate.disabled,
					"the damaged sheet stays solid for the first two strikes")
				check(world.blockout.rear_top_black.visible and not world.blockout.mech.visible,
					"TopBlack keeps H06 out of sight until the door tears")
			else:
				check(entry.phase==ENTRY.Phase.DEBRIS and door.broken and not door.leaf.visible
					and world.crawler_motion.rear_gate.disabled and world.blockout.mech.visible
					and world.crawler_motion.velocity.y>1.0*MOTION.PIXELS,
					"the third contact breaks the sheet, reveals H06 and carries forward momentum in the same tick")
			beat_frames.append({"kind":"shutter","hit":entry.hit_count,"frame":Engine.get_process_frames(),"depth":door.buckle_depth})
			if record:
				await RenderingServer.frame_post_draw
				record_impact(entry.hit_count)
		if warning.visible and not seen_warning:
			seen_warning = true
			var zone := PLAN.REAR_DEBRIS_ZONE
			var warning_material: ShaderMaterial = warning.material_override
			check(entry.hit_count==2 and world.player.movement_enabled and world.player.attacking_enabled
				and entry.dodge_at.distance_to(world._feet())<.1 and door.leaf.visible
				and Vector2(warning.position.x,warning.position.z).is_equal_approx(zone.get_center())
				and warning_material.get_shader_parameter("half_size")==zone.size*.5,
				"the full warning stays fixed in front of the shutter and releases controls before the final impact")
		if record and seen_warning and not photographed_warning and entry.phase==ENTRY.Phase.WINDUP and entry.phase_age>.21:
			photographed_warning = true
			await RenderingServer.frame_post_draw
			record_warning(warning)
		if not dodge and seen_warning and not lamp_checked and entry.phase==ENTRY.Phase.WINDUP and entry.phase_age>.61:
			lamp_checked = true
			var lamp: Node3D = world.blockout.rear_worklamp
			var ray := -lamp.basis.z
			var pool := lamp.position+ray*(.02-lamp.position.y)/ray.y
			var lit_at := Vector2(pool.x,pool.z)
			var landing: Vector2 = world.player.global_position+(lit_at-world._feet())*world.CELL_PIXELS
			check(lit_at.distance_to(entry.dodge_at)>2. and world.is_player_dash_landing_allowed(landing),"the hinged worklamp sweeps beyond the debris mark onto a reachable roll landing")
		if dodge and seen_warning and not rolled:
			Input.action_press("move_right")
			await frames(2)
			Input.action_press("roll")
			await frames(3)
			rolled = world.player.dashing
			Input.action_release("roll")
			Input.action_release("move_right")
		if record and entry.phase==ENTRY.Phase.DEBRIS and entry.phase_age>.42 and not photographed_debris:
			photographed_debris = true
			await RenderingServer.frame_post_draw
			var shot := world.camera_3d.get_viewport().get_texture().get_image()
			if shot.save_png(evidence.path_join("debris.png"))==OK: visible_shots.append("debris")
		if not entry.active(): break
	end_sample("roll" if dodge else "stationary")
	check(impacts==[.54,1.,1.58],"three contacts progressively deform the sheet")
	check(incoming==2 and door.panels.size()>incoming,"only two sections are launched toward the player")
	check(fast_strips and incoming_duration>.20 and incoming_duration<.56,
		"the two strips leave sharply with a low arc and finish flight within 0.56 seconds")
	check(seen_warning and door.broken and not door.leaf.visible and world.crawler_motion.rear_gate.disabled,
		"only the third contact tears the leaf off its guides and opens the crawler lane")
	var motion: MOTION = world.crawler_motion
	check(initial_advance>.05 and forward_through_door and last_breach_z>PLAN.REAR_GATE.end.y
		and last_breach_z-breach_at.z>3.75 and (motion.global_position/MOTION.PIXELS).is_equal_approx(Vector2(motion.model.position.x,motion.model.position.z)),
		"the six-legged collision body advances immediately and physically runs through the opening")
	if dodge:
		check(rolled and not PLAN.REAR_DEBRIS_ZONE.has_point(world._feet()) and world.player.current_health==health,
			"the actual Space roll leaves the marked landing area without taking damage")
	else:
		check(entry.debris_hit and is_equal_approx(world.player.current_health,health-ENTRY.DEBRIS_DAMAGE),
			"the actual incoming steel hits a stationary player once")
	check(not entry.active() and not warning.visible and world.checkpoint==WORLD.Save.CHASE,
		"the warning clears and the chase checkpoint starts after the volley")
	await frames(40)
	check(world.camera_lead.length()<.15 and absf(world.camera_3d.fov-35.)<.4,
		"the camera hands back to the regular player follow shot")
	if dodge:
		await via([Vector2(2.4,20.05)],"the player continues from the real entrance into the inspection lane")
		await roll("move_down")
		check(world._feet().y>22.4 and not world.player.dead,"the original traversal continues after the entrance")
		for i in 200:
			if world._chase_jump_index>=1 or world.player.dead: break
			await physics_frame
		check(world._chase_jump_index==1 and not world.player.dead,
			"the door rush feeds straight into the first inspection trench jump")

func check_safe_lane() -> void:
	await open_entry(WORLD.Save.TRANSFER)
	await via([Vector2(.5,15.55),Vector2(4.45,15.55)],"the player can enter from the unmarked side of the shutter")
	if not await enter_freight(): return
	var entry := world.freight_entry
	var health: float = world.player.current_health
	var outside: bool = not PLAN.REAR_DEBRIS_ZONE.has_point(world._feet())
	for i in 420:
		if not entry.active(): break
		await physics_frame
	check(outside and not entry.active() and entry.hit_count==3 and PLAN.REAR_DEBRIS_ZONE.has_point(entry.dodge_at)
		and not entry.debris_hit and world.player.current_health==health,
		"a player already in the clear lane can stand still outside the marked debris range")

func run() -> void:
	evidence = OS.get_environment("FORKLIFT_EVIDENCE")
	preload("res://tests/support/background_gpu.gd").start(self)
	if DisplayServer.get_name()=="headless":
		Engine.max_fps = 120
	else:
		Engine.max_fps = 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	process_frame.connect(sample_frame)
	await open_entry(WORLD.Save.TRANSFER)
	if await enter_freight(): await observe_entry(false,OS.get_environment("H06_RECORD_CHASE")=="1")
	var old: WeakRef = weakref(world.blockout.floor_root)
	await open_entry(WORLD.Save.TRANSFER)
	check(old.get_ref()==null,"reloading unloads all pieces of the former entrance")
	if await enter_freight(): await observe_entry(true,false)
	await open_entry(WORLD.Save.CHASE)
	check(world.freight_entry==null and world.blockout.rear_shutter.broken and world.player.movement_enabled,
		"checkpoint after the performance restores the opened door and player controls")
	await check_safe_lane()
	var result := {"pid":OS.get_process_id(),"checks":checks,"failures":failures,"samples":sections,
		"camera_shots":visible_shots,"renderer":RenderingServer.get_current_rendering_method(),
		"audio":AudioServer.get_driver_name(),"muted":AudioServer.is_bus_mute(0)}
	FileAccess.open(evidence.path_join("freight-entry.json"),FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("H06_FREIGHT_ENTRY checks=",checks.size()," failures=",failures.size())
	current_scene.queue_free()
	await frames(8)
	quit(0 if failures.is_empty() else 1)
