extends "res://tests/chapter1_route_test.gd"
## Check bridge combat, restart and the cooperative staff rescue in the streamed rooms.

func _open_room(save: int, story: Dictionary) -> void:
	set_meta(WORLD.RETRY_KEY,{"checkpoint":save,"staff_story":story})
	check(change_scene_to_file(LAB)==OK,"load checkpoint %d" % save)
	await scene_changed
	for i in 3200:
		await process_frame
		world = current_scene.world
		if world!=null and world._session_initialized and current_scene.entry_loading==null: break
	await frames(6)
	check(is_instance_valid(world) and world._session_initialized,"the chapter loaded")
	if not _silence_check(): return

func _check_winch() -> void:
	await _open_room(WORLD.Save.RETURN_BAY,{})
	await clear_bridge_post()
	var motor = world.blockout.service_bridge
	await start_bridge()
	var saved: Dictionary = world.story_checkpoint_snapshot().staff_story
	check(saved.bridge_ready and saved.rail_power and saved.reserve_power,"the winch latch is serialized")
	await via([Vector2(5.25,11.7),Vector2(19.75,11.7)],"walk across the grating")
	check(motor.crossing>0.,"a separate crossing cue played")
	await via([Vector2(19.75,18.85),Vector2(12,18.85),Vector2(5,18.85)],"walk past the skid")
	check(world.checkpoint==WORLD.Save.TRANSFER and world.blockout.visit==PLAN.Visit.FREIGHT,"crossing saves the freight side before the breach")
	await _open_room(WORLD.Save.TRANSFER,{})
	check(world.staff_story.bridge_ready and world._feet().distance_to(Vector2(19.75,11.7))<.4,"old transfer checkpoints start on the far bank")

func _palms_on_rail(actor, bridge, grips) -> bool:
	if grips.size()!=2: return false
	var cam: Camera3D = world.camera_3d
	var origin: Vector3 = bridge.get_attached_part_world_position(actor)
	for i in 2:
		var hand: Sprite2D = actor.left_hand if i==0 else actor.right_hand
		if not hand.visible or hand.texture==null: return false
		var center: Vector2 = actor.to_local(hand.to_global(hand.get_rect().get_center()))
		var palm := origin + cam.global_basis * Vector3(center.x,-center.y,0.) / float(bridge.PIXELS_PER_WORLD_CELL)
		var grip := cam.unproject_position(grips[i].global_position)
		if cam.unproject_position(palm).distance_to(grip)>2.: return false
	return true

func _legs_planted(actor) -> bool:
	# The engineer's live Head cell includes the jacket. Its trouser strips
	# join at (12,26) and (17,26), even when the jacket leans under load.
	for i in 2:
		var leg: Sprite2D = actor.left_leg if i==0 else actor.right_leg
		var rest: Vector2 = actor.left_leg_base_position if i==0 else actor.right_leg_base_position
		var rect := leg.get_rect()
		var top := Vector2(rect.get_center().x,rect.position.y)
		var hip: Vector2 = actor.head.to_local(leg.to_global(top))
		var sole := leg.transform * Vector2(top.x,rect.end.y)
		if hip.distance_to(Vector2(12+5*i,26))>.01 or absf(sole.y-rest.y-rect.end.y)>.01:
			return false
	return true

func _check_transfer(lost: bool) -> void:
	await _open_room(WORLD.Save.ARMORY if lost else WORLD.Save.STAFF,{"scientist_killed":lost,"reserve_power":not lost})
	var crowd = world.blockout.evacuation
	var bay = world.blockout.transfer
	var box_at: Transform3D = bay.release_station.transform
	var workers: Array = bay.yard.casualties.duplicate()
	check(bay.release_station.visible and box_at.origin==Vector3(bay.RELEASE_BOX.x,0.,bay.RELEASE_BOX.y),"the exterior switch is visible on arrival")
	check(workers.size()==3 and workers.all(func(worker):return worker.collision_layer==0 and worker.collision_mask==0 and worker not in crowd.actors),"the three fallen workers are independent of the walking crowd and traffic")
	check(workers.filter(func(worker):return worker.dead and worker.death_landed).size()==2 and bay.yard.injured.wounded_crawl.hold_at_end,"two workers are still and the third has a breathing pose")
	check(crowd.active_headcount==(4 if lost else 7),"the scientist branch controls the crowd")
	check(crowd.crowd_paused and not crowd.actors[crowd.GUIDE].visible,"only one copy of the guide waits at the gate")
	await frames(82)
	var guide = world._kind_worker_intro
	check(guide.brace.applied and bay.grip_weight>.99 and bay.guide.distance_to(bay.BRACE)<.04 and guide.actor.body_pivot.rotation<0.,"worker leans into the gate with both hands planted")
	var caught_height: float = bay.leaf.position.y
	check(guide.actor.body_pivot.find_children("*","Line2D",true,false).is_empty(),"the worker has no drawn shoulder or sleeve overlays")
	check(_palms_on_rail(guide.actor,guide.bridge,bay.hand_grips) and caught_height>0.55 and caught_height<1.32,"both original hand sprites meet the rail")
	var helper = crowd.actors[crowd.HELPER]
	check(crowd.helper_pose.applied and _legs_planted(helper) and _palms_on_rail(helper,crowd.bridges[crowd.HELPER],bay.support_grips),"the other worker braces the opposite end of the rail")
	check(_legs_planted(guide.actor),"both legs join the jacket with the soles on the ground")
	if not lost:
		await via([Vector2(43,34),Vector2(36,34),Vector2(31.55,34)],"pass the held gate")
	await via([Vector2(31.55,36)],"go through the clinic")
	if not lost:
		check(bay.leaf.position.y<caught_height-.16 and bay.grip_weight>.99,"the shutter sags in his grasp after the first impact")
		check(_palms_on_rail(guide.actor,guide.bridge,bay.hand_grips),"both hands stay on the lowered rail")
		check(_legs_planted(guide.actor),"the hips follow the jacket as the shutter sinks")
	var standing := world._feet()
	await frames(4590)
	check(bay.age>75. and bay.retries==0 and bay.rewind<=0. and world._feet().distance_to(standing)<.08,"waiting beyond both former time limits never resets the rescue")
	check(not is_instance_valid(bay.yard.notice) or not bay.yard.notice.visible,"the rescue has no countdown or top banner")
	check(bay.release_station.visible and bay.release_station.transform==box_at and bay.release_lock.position.z>.33 and not bay.returning,"waiting leaves the exposed switch in place with the stop engaged")
	for i: int in crowd.CLINIC_START:
		if crowd.active_slots[i]:
			check((crowd.actors[i].position/world.CELL_PIXELS).distance_to(crowd.STAFF_ROUTES[i][0])<.02 and crowd.STAFF_ROUTES[i][0].x<bay.ENTRY.position.x,"clinic evacuee %d waits on the clinic side" % i)
	check(bay.crossed and bay.barriers.CrewLiftShutter.blocked and bay.barriers.ServiceLeaf.blocked,"both doors stay closed before the rescue")
	check(crowd.helper_pose.applied and guide.brace.applied and not bay.cleared,"both workers can hold the shutter indefinitely")
	await rescue_worker(lost)
	await frames(3)
	check(bay.cleared and not bay.barriers.ServiceLeaf.blocked and not bay.barriers.CrewLiftShutter.blocked,"release both doors")
	check(bay.yard.casualties==workers and not bay.yard.injured.dead,"retries and an unlimited wait neither duplicate the casualties nor advance the injury")
	check(not crowd.helper_pose.applied and (not is_instance_valid(bay.yard.notice) or not bay.yard.notice.visible),"the helper lets go and retry notices are cleared")
	check(not crowd.crowd_paused and crowd.actors[crowd.GUIDE].visible and not is_instance_valid(world._kind_worker_intro),"the guide rejoins his original slot")
	var saved: Dictionary = world.story_checkpoint_snapshot().staff_story
	check(saved.cart_cleared,"the rescue is serialized")
	await via([Vector2(40.33,31.65),Vector2(40.33,29.26),Vector2(37.5,26.65),Vector2(37.5,21)],"walk to the supplies")
	await frames(144)
	for i: int in crowd.CLINIC_START:
		if crowd.active_slots[i]:
			check(crowd.actors[i].position.y/world.CELL_PIXELS<bay.EXIT.position.y,"clinic evacuee %d clears both gates" % i)
	check(crowd.actors[crowd.GUIDE].visible,"the guide waits when the player stays behind")
	await via([Vector2(38,14.5),Vector2(38,7.7)],"follow the guide onto the bridge")
	check(world.blockout.visit==PLAN.Visit.ARENA and world.blockout.evacuation.active_headcount==(3 if lost else 6),"the right group boards the lift")
	if lost:
		await _open_room(WORLD.Save.ARMORY,saved)
		bay = world.blockout.transfer
		check(bay.release_station.visible and bay.release_station.transform==box_at and bay.pull==1. and bay.release_lock.position.z<.3,"the same yard switch loads already pulled and unlocked")
		check(bay.yard.casualties.size()==workers.size(),"checkpoint loads one set of fallen workers")
		check(world.blockout.transfer.cleared and not is_instance_valid(world._kind_worker_intro),"reloading after the rescue skips the gate and guide intro")
		await via([Vector2(31.55,34),Vector2(39.7,34.),Vector2(40.33,31.65),Vector2(40.33,29.26),Vector2(37.5,26.65),Vector2(37.5,21)],"return from the clinic without a second forklift drive")

func run() -> void:
	if not _silence_check(): return
	root.get_node("SettingsManager").settings_loaded.connect(_silence_check)
	preload("res://tests/support/background_gpu.gd").start(self)
	print("H06_PASSAGE pid=",OS.get_process_id()," audio=",AudioServer.get_driver_name())
	await _check_winch()
	await _open_room(WORLD.Save.RETURN_BAY,{})
	await clear_bridge_post(true)
	var story: Dictionary = world.staff_story.snapshot()
	await _open_room(WORLD.Save.RETURN_BAY,story)
	check(world.blockout.service_bridge.phase==world.blockout.service_bridge.Phase.SWITCH and not world.blockout.service_bridge.entrance.roof.visible and not world.blockout.service_bridge.barriers.SupplyEntrance.blocked and world.warehouse_squads.is_empty(),"a pre-lift save resumes at the switch without another fight")
	await _open_room(WORLD.Save.RETURN_BAY,{"bridge_ready":true})
	check(world.blockout.service_bridge.done and world.warehouse_squads.is_empty(),"an older raised bridge stays powered")
	await _check_transfer(false)
	await _check_transfer(true)
	unload_current_scene()
	await frames(8)
	print("H06_PASSAGE checks=",checks.size()," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
