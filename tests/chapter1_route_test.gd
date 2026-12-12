extends SceneTree
## Movement, blockers and real swept shots in the same GameTestLab scene as the launcher.
const LAB := "res://scenes/levels/chapter_01/Chapter1.tscn"
const WORLD := preload("res://scripts/levels/chapter_01/chapter_world.gd")
const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
var world: WORLD
var checks: Array[String] = []
var failures: Array[String] = []
var evidence := ""
var with_camera := false
var retired_roots: Array[WeakRef] = []
var vehicle_frames := 0
var clearance_failure := Vector2.INF
var climbed_ramp := false

func _initialize() -> void:
	create_timer(330.0).timeout.connect(func() -> void:
		push_error("Chapter 1 route test exceeded 330s")
		quit(2)
	)
	call_deferred("run")

func check(ok: bool,label: String) -> void:
	checks.append(label)
	if not ok:
		failures.append(label)
		push_error(label)
	print("PASS " if ok else "FAIL ",label)

func frames(n: int) -> void:
	for i in n: await physics_frame

func observe_crawler() -> void:
	if not is_instance_valid(world) or world.blockout==null: return
	if world.stage not in [WORLD.Stage.CHASE,WORLD.Stage.STAFF,WORLD.Stage.APPROACH]: return
	var model := world.blockout.mech
	if not is_instance_valid(model): return
	var p := Vector2(model.position.x,model.position.z)
	vehicle_frames += 1
	if clearance_failure==Vector2.INF and not PLAN.crawler_clear(p,world.vehicle_obstacles):
		var jumping := is_instance_valid(world.crawler_motion) and world.crawler_motion.jump==WORLD.CRAWLER_MOTION.Jump.FLIGHT
		var cut: Dictionary = PLAN.CHASE_JUMPS[1]
		var in_gap := p.distance_to(Geometry2D.get_closest_point_to_segment(p,cut.takeoff,cut.landing))<.4
		if not (jumping and in_gap and model.position.y>0.):
			clearance_failure=p
			print("Ground clearance lost at ",p," y=",model.position.y," flight=",jumping)
	if model.position.y>1.0 and model.position.y<6.0 and model.rotation.x<-.20 and model.is_visible_in_tree(): climbed_ramp=true

func interact() -> void:
	await process_frame
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.physical_keycode = KEY_E
	key.pressed = true
	Input.parse_input_event(key)
	await frames(2)
	await process_frame
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await frames(2)
	await process_frame

func see_window(key: String, file: String) -> void:
	if not world.blockout.windows.has(key):
		check(false,key+" staging window missing in active visit")
		return
	var window = world.blockout.windows[key]
	var before: float = window.elapsed
	await frames(22)
	check(window.started and (window.elapsed>before or before>=4.5),key+" staging responds to the passing player")
	check(not window.actors[0].is_in_group(&"dream_enemies") and world.player.movement_enabled,key+" performers are separate from combat and leave controls active")
	for actor: Sprite3D in window.actors:
		# Billboard culling bounds enclose every possible camera angle. Measure the drawn quad.
		var portrait := actor.get_item_rect()
		var height := portrait.size.y * actor.pixel_size
		var normal_scale:float=world.player.character_visual_scale
		check(height >= normal_scale and height <= 1.4*normal_scale and is_equal_approx(actor.pixel_size,normal_scale/32.0)
			and absf(portrait.position.y * actor.pixel_size) < .002 and absf(actor.position.y) <= .025,
			key+" engineer/scientist uses normal character proportions with feet on the walking path")
	if with_camera:
		var camera := world.camera_3d
		var frame := camera.get_viewport().get_visible_rect()
		var safe := frame.grow(-frame.size.y*.055)
		var witness := false
		for actor: Sprite3D in window.actors:
			var center := actor.global_position + camera.global_basis.y.normalized() * actor.get_item_rect().size.y * actor.pixel_size * .5
			if actor.visible and safe.has_point(camera.unproject_position(center)):
				witness = true
		check(witness,key+" has an on-screen performer in the real gameplay camera")
	await capture(file)

func capture(label: String) -> void:
	if not with_camera: return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(evidence.path_join(label+".png"))

func walk(mark: Vector2,speed: float=7.0) -> bool:
	var p = world.player
	var previous := world._feet()
	var stuck := 0
	for i in 1400:
		var pos := world._feet()
		var left := mark-pos
		if left.length()<.21:
			p.clear_scripted_locomotion()
			return true
		if p.dead: break
		stuck = stuck+1 if i>3 and pos.distance_to(previous)<.001 else 0
		if stuck>36: break
		previous = pos
		p.set_scripted_locomotion(left.normalized(),minf(speed,left.length()*24.0)*world.CELL_PIXELS)
		await physics_frame
	p.clear_scripted_locomotion()
	print("Walk stopped: ",mark," at ",world._feet()," stage ",world.stage," dead=",p.dead)
	return false

func via(points: Array,label: String) -> void:
	var ok := true
	for p: Vector2 in points:
		if not await walk(p): ok = false; break
	check(ok,label)

func clear_bridge_post(exhaust_reserve := false) -> void:
	var motor = world.blockout.service_bridge
	var well: Rect2 = PLAN.LOWER.winch_well
	check(well.get_area()>=300. and well.has_point(motor.HANDLE) and well.position.y-PLAN.LOWER.receiving.end.y>=7. and well.end.x<PLAN.LOWER.search.position.x-9.,"the west switch room admits the player")
	check(PLAN.LOWER.power_link.position.y-PLAN.LOWER.landing.end.y>=1.5,"even the feeder corridor clears the exit landing")
	for key in PLAN.VISIT_ROOMS[PLAN.Visit.FREIGHT]:
		for room in ["winch_well","power_link","power_bend","salvage_garage","salvage_entry","salvage_yard","salvage_turn","transfer_bay"]:
			check(not PLAN.LOWER[room].intersects(PLAN.LOWER[key]),room+" stays clear of "+key)
	for room in ["salvage_garage","salvage_entry","salvage_yard","salvage_turn","transfer_bay"]:
		check(not PLAN.LOWER[room].intersects(PLAN.CUT_DECK) and not PLAN.LOWER[room].intersects(PLAN.CUT_MOUTH),"no intrusion into the crawler shortcut in "+room)
	check(motor.phase==motor.Phase.STANDBY and motor.barriers.BridgeWell.blocked and motor.deck.position.y< -1.,"the unpowered platform starts down")
	check(motor.entrance.roof.visible and motor.barriers.SupplyEntrance.blocked,"the switchroom and cable corridor are masked and sealed")
	await via([Vector2(-8.6,11.32),Vector2(-11.73,12.32)],"inspect the closed shutter first")
	await interact()
	check(motor.phase==motor.Phase.STANDBY and world.warehouse_squads.is_empty(),"approaching the left shutter cannot start combat")
	await via([Vector2(3.48,11.72)],"approach the call column to the right")
	Input.action_press("move_right")
	for tick in 32:
		if motor.phase==motor.Phase.REVEAL: break
		await physics_frame
	Input.action_release("move_right")
	await frames(8)
	check(motor.phase==motor.Phase.REVEAL and not world._can_enter_next() and motor.entrance.roof.visible and not world.player.movement_enabled,"see the failed lift before the supply corridor opens")
	var guarded := false
	var opening := false
	for i in 250:
		if motor.phase!=motor.Phase.REVEAL: break
		if motor.entrance.opened>.22 and motor.entrance.opened<.93:
			opening = not motor.entrance.roof.visible and motor.barriers.SupplyEntrance.blocked
		if is_instance_valid(motor.caption) and motor.caption.is_visible_in_tree() and motor.caption.modulate.a>0.:
			guarded = world.warehouse_squads[motor.POST].all(func(u): return not u.hostile)
		await physics_frame
	check(opening and guarded,"the slats retract before the threshold clears and the visible sentry waits for camera return")
	check(motor.phase==motor.Phase.CUT and motor.stalled and motor.entrance.opened==1. and not motor.barriers.SupplyEntrance.blocked and world.player.movement_enabled,"return control with the left opening clear")
	check(not world.warehouse_squads.has(motor.RELIEF),"no reinforcements through the inner shutter")
	await interact()
	check(not motor.done and motor.travel==0. and motor.deck.position.y< -1. and motor.barriers.WestLeaf.blocked,"early interaction cannot power the bridge")
	if exhaust_reserve: motor.reserve_left=.05
	for key in [motor.POST,motor.RELIEF]:
		if key==motor.RELIEF:
			for frame in 130:
				if not motor.barriers.WestLeaf.blocked: break
				await physics_frame
			check(motor.stalled and not motor.barriers.WestLeaf.blocked and not world.staff_story.rail_power,"the side curtain opens once and the breaker stays locked")
		var actors: Array = world.warehouse_squads.get(key,[])
		check(actors.size()==2 and actors.all(func(u): return is_instance_valid(u) and u.room_runtime_active and u.hostile),"active bridge group "+key)
		for unit in actors:
			if not is_instance_valid(unit): continue
			for n in 2:
				if not unit.dead: world.resolve_player_hit(unit,10000,world.player.global_position)
		await frames(6)
	await via([Vector2(-11.49,12.58),Vector2(-19.45,13.12),Vector2(-19.45,19.5),Vector2(-31.76,19.5),Vector2(-31.76,27.5)],"reach the local breaker past the generator")
	check(world.staff_story.rail_power and world.staff_story.reserve_power!=exhaust_reserve,"power is unlocked even without reserve")
	check(motor.phase==motor.Phase.SWITCH and motor.barriers.BridgeWell.blocked,"clearing the watch leaves a single manual restart")
	check(world.blockout.aftershock.spilled>0,"the shutter and lift impacts shake their surroundings")

func start_bridge() -> void:
	var motor = world.blockout.service_bridge
	await interact()
	await frames(22)
	check(motor.phase==motor.Phase.LIFT and motor.travel>0. and motor.barriers.BridgeWell.blocked,"one tap starts the motor, walkable only when level")
	await via([Vector2(-31.76,19.45),Vector2(-19.45,19.45),Vector2(-19.45,13.12),Vector2(-11.64,12.53),Vector2(5.25,11.7)],"follow the energized cable to the span")
	await frames(55)
	check(motor.done and motor.echoed and not motor.barriers.BridgeWell.blocked and world._can_enter_next(),"the winch latches without holding the key")
	check(world.staff_story.snapshot().bridge_ready,"the bridge state survives a save")

func rescue_worker(retry := false) -> void:
	var bay = world.blockout.transfer
	var aisle = bay.yard
	var box_at: Transform3D = bay.release_station.transform
	var locked: float = bay.release_lock.position.z
	check(bay.release_station.visible and bay.release_station.position.y==0. and bay.RELEASE_BASE.end.x<bay.JAM.position.x and world.blockout.fixture_barriers.has(bay.RELEASE_BASE),"the switch is already mounted beside the left rack, clear of the truck lane")
	check(bay.EXIT.position.x-bay.ENTRY.end.x>1.25 and bay.ENTRY.position.y-bay.EXIT.end.y>2.,"lift jamb is separated from the orthogonal service leaf by a solid corner")
	check(bay.barriers.RescueGate.blocked and not bay.breached,"the shock jams the cargo gate")
	await via([Vector2(31.55,42.15),Vector2(31.55,45.78),Vector2(26.38,45.78)],"pass the fallen rack through the staff room")
	check(aisle.dropped and aisle.barriers.SpilledRack.blocked and aisle.barriers.Jam.blocked,"both blockages have physical collision")
	Input.action_press("pickup_weapon")
	await frames(15)
	Input.action_release("pickup_weapon")
	check(not aisle.engaged and aisle.hoisted==0. and not bay.breached,"no remote control under the moving hook")
	await via([Vector2(24.44,45.78)],"stand in front of the operating desk")
	await interact()
	var hint = aisle.key_hint
	check(hint.is_visible_in_tree() and hint.keyboard_layout==&"crane" and hint.key_icons.size==Vector2(68,16) and not hint.content.visible and aisle.hold_caption==null,"only the tutorial E + A D keycaps appear over the crane operator")
	check(not aisle.raised and not bay.cleared,"a tap cannot clear the load")
	var origin := world._feet()
	var shift := "move_left" if retry else "move_right"
	Input.action_press("pickup_weapon")
	await frames(25)
	check(hint._key_frame==1,"holding the interaction key lights E alone")
	Input.action_press(shift)
	await frames(29)
	check(hint._key_frame==(2 if retry else 3),"holding E lights only the chosen horizontal direction")
	Input.action_release(shift)
	Input.action_release("pickup_weapon")
	await frames(4)
	var parked: float = aisle.crate_x
	await frames(15)
	check(not aisle.engaged and not aisle.raised and absf(parked-aisle.HOOK_X)>1. and is_equal_approx(parked,aisle.crate_x) and is_equal_approx(parked,aisle.hoist.position.x),"releasing holds the hook on the cable")
	check(world._feet().distance_to(origin)<.15 and not world.player.scripted_locomotion_active,"controls move the hoist while the operator stays by the lever")
	Input.action_press("pickup_weapon")
	await frames(3)
	Input.action_press(shift)
	for i in 112:
		if aisle.raised: break
		await physics_frame
	Input.action_release(shift)
	Input.action_release("pickup_weapon")
	await frames(4)
	check(aisle.raised and not aisle.barriers.Jam.blocked and bay.barriers.RescueGate.blocked,"parking on either bed opens the garage only")
	check(not hint.visible,"completing the crane move dismisses the keycaps")
	await via([Vector2(21.05,45.78),Vector2(21.05,38.5),Vector2(22.19,28.6),aisle.SEAT],"walk through the cleared aisle to the driver's seat")
	await interact()
	var truck = aisle.truck
	check(is_instance_valid(truck) and truck.driver==world.player and not bay.breached,"boarding does not open the gate")
	if not is_instance_valid(truck): return
	if retry:
		Input.action_press("move_up")
		await frames(38)
		Input.action_release("move_up")
		truck.take_damage(truck.hp)
		await frames(66)
		check(bay.retries==1 and world._feet().distance_to(aisle.SEAT)<.4 and not truck.destroyed and aisle.raised and not is_instance_valid(truck.driver),"vehicle loss resets the forklift and preserves hoist progress")
		await interact()
		check(truck.driver==world.player,"board the reset vehicle")
		# Neither partial throttle nor a flat-out sprint should outrun the rack.
		for throttle: float in [.85,1.]:
			var before: int = bay.retries
			var outside: bool = aisle.road.outer
			Input.action_press("move_up",throttle)
			for tick in 275:
				if aisle.road.crushed: break
				await physics_frame
			Input.action_release("move_up")
			check(aisle.road.crushed and truck.pinned and not bay.breached,"a straight drive is caught at the first collapse before the crane")
			await frames(64)
			check(bay.retries==before+1 and aisle.road.outer!=outside and not truck.pinned and aisle.raised and world._feet().distance_to(aisle.SEAT)<.4,"a crush resets the fork and changes the next drop without repeating the hoist")
			await interact()
			check(truck.driver==world.player,"remount after the falling rack")
	check(aisle.road.cleared==0 and not aisle.barriers.Toppled.blocked,"the route is intact when boarding")
	var brushed := false
	var warned := false
	var cover_opened := false
	var visible_when_blocked := true
	for i in 2150:
		if aisle.barriers.LooseLift.blocked and aisle.road.hoist.body.transparency>0.: visible_when_blocked = false
		if aisle.road.lifted and aisle.road.hoist.body.transparency>.8: cover_opened = true
		if aisle.road.garage.warning.visible and not aisle.barriers.BayLoad.blocked: warned = true
		if truck.parked: break
		if retry and not brushed and int(truck.get_meta(&"test_mark",0))==18:
			preload("res://tests/support/world_walk_input.gd").release()
			Input.action_press("move_up",.25)
			if truck.bump_delay>0.:
				brushed = true
				check(not bay.breached and bay.barriers.RescueGate.blocked,"a slow bump cannot unlatch the door")
				Input.action_release("move_up")
				Input.action_press("move_down")
				await frames(62)
				Input.action_release("move_down")
		else:
			preload("res://tests/support/rescue_drive.gd").advance(truck)
		await physics_frame
	check(warned and aisle.road.cleared==6 and aisle.barriers.BayLoad.blocked and aisle.barriers.Toppled.blocked and aisle.barriers.Crossbeam.blocked,"six distinct events with the entry slalom and final corner physically blocked")
	check(aisle.barriers.SecondInside.blocked==aisle.barriers.Outside.blocked and aisle.barriers.SecondOutside.blocked==aisle.barriers.Inside.blocked,"the next load blocks the lane the first load left open")
	check(truck.get_meta(&"braked",false) and aisle.road.lifts>=1 and aisle.road.passed and not aisle.barriers.LooseLift.blocked,"brake ahead of the moving chain hoist and cross during the opening")
	check(visible_when_blocked and cover_opened and aisle.road.hoist.body.transparency==0.,"the hoist clears the camera only while the truck passes underneath")
	check(aisle.barriers.Inside.blocked!=aisle.barriers.Outside.blocked and aisle.barriers.Outside.blocked==retry,"alternate lane stays open after the cross-aisle drop")
	if retry: check(brushed,"test the low-speed warning and reversing before the second approach")
	preload("res://tests/support/world_walk_input.gd").release()
	check(truck.parked and bay.breached and bay.barriers.CrewLiftShutter.blocked,"fork impact opens the cargo gate before the crew lift")
	check(bay.release_station.visible and bay.release_station.transform==box_at and bay.release_lock.position.z==locked and bay.pull==0.,"the fixed handle stays locked through retries and initial contact")
	await frames(40)
	check(bay.moving and not bay.barriers.RescueGate.blocked and not bay.cleared and not is_instance_valid(truck.driver),"safe exit and guide release follow actual contact")
	check(bay.release_station.visible and bay.release_station.transform==box_at and bay.release_lock.position.z<locked and bay.pull==0. and bay.barriers.ServiceLeaf.blocked,"the gate retracts the lever stop without moving the switch or lifting the clinic shutter")
	check(world.blockout.evacuation.helper_pose.applied and not world._kind_worker_intro.brace.applied,"the second worker carries the rail while the guide runs to the release")
	await via([Vector2(world._feet().x,38.35),Vector2(40.42,36.1),Vector2(39.5,33.3)],"meet the guide through the breached gate")
	var pulled_outside := false
	for i in 240:
		if bay.cleared: break
		if bay.pull>0. and bay.pull<1. and bay.guide.distance_to(bay.RELEASE_POINT)<.04 and bay.guide.y>bay.JAM.end.y:
			pulled_outside = true
		await physics_frame
	check(pulled_outside and bay.release_station.transform==box_at and bay.release_station.visible,"the guide reaches out to the original yard switch before the shutter opens")
	check(bay.cleared and bay.pull==1. and bay.returning and bay.guide.distance_to(bay.START_SPOT)<.06,"worker pulls the release and returns to his own evacuation slot")
	check(bay.retries==(3 if retry else 0),"only the vehicle loss and the two direct hits cause retries")

func check_black_wall() -> void:
	var art = world.blockout
	for wall: MeshInstance3D in art.wall_root.find_children("Wall*","MeshInstance3D",true,false):
		var mesh := wall.mesh
		if mesh==null or mesh.get_surface_count()!=2: continue
		if mesh.surface_get_material(0)!=art.cutout.top_black: continue
		# Godot packs normals when committing the mesh. Check their direction after decoding.
		var black_normals: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		var inner_normals: PackedVector3Array = mesh.surface_get_arrays(1)[Mesh.ARRAY_NORMAL]
		var cap_vertices := 0
		for normal in black_normals:
			if normal.dot(Vector3.UP)>.999: cap_vertices += 1
		var vertical_face := not inner_normals.is_empty() and absf(inner_normals[0].y)<.001
		check(cap_vertices>=3 and vertical_face and mesh.surface_get_material(1)!=art.cutout.top_black,"region %d has black wall tops and a separate interior finish" % (art.region+1))
		return
	check(false,"expected a two-sided wall finish in region %d" % (art.region+1))

func visit_security_room() -> void:
	var room: Node3D = world.blockout.floor_root.get_node("SecurityAndRecords")
	var env: Environment = world.get_node("Lighting/WorldEnvironment").environment
	var sky_fill := env.ambient_light_energy
	check(world.room_fill_weight>.99 and sky_fill<world.blockout.HANGAR_AMBIENT*.40 and world.blockout.lights_root.has_node("CameraConsolePool") and world.blockout.lights_root.has_node("SortingLampPool"),"the roofed office uses local task lights with reduced sky fill")
	check(room.find_children("CameraPicture","MeshInstance3D",true,false).size()==3 and
		room.has_node("ArchivePlanBoard"),"room 206 contains the monitoring stations and records board")
	await via([Vector2(-2.35,-17.85)],"reach the operator aisle")
	var into_desk := Vector2(0,2.1)*world.CELL_PIXELS
	check(world.player.test_move(world.player.global_transform,into_desk) and
		not world.is_player_dash_landing_allowed(world.player.global_position+into_desk),"the operator desk stops both walking and rolling")
	await frames(15)
	await capture("01c-monitoring")
	await via([Vector2(4.9,-17.10)],"cross the open partition into the records room")
	await frames(15)
	await capture("01d-records")
	await via([Vector2(-5.5,-17.6),Vector2(-5.5,-18.4)],"return from records to the northern exit aisle")
	await frames(22)
	var expected := 1.0 if world.staff_story.monitoring_shutter_open else 0.0
	check(is_equal_approx(world.blockout.threshold_open,expected),"the monitoring shutter reflects the persistent 206 decision")
	await capture("01e-west-recess")

func cross_passage(id: int, roll_through := false) -> void:
	var door: Dictionary = PLAN.PASSAGES[id]
	var dir: Vector2 = door.forward
	var at: Vector2 = door.at
	var title := "1-%d to 1-%d" % [PLAN.REGION_FOR_VISIT[id]+1,PLAN.REGION_FOR_VISIT[id+1]+1]
	check(await walk(at-dir*1.05),title+" reaches the near lip")
	var old = world.blockout
	var upcoming = world.prepared
	if id==PLAN.Visit.GALLERY and is_instance_valid(upcoming):
		var near_deck: MeshInstance3D = old.floor_root.get_node("WestThresholdFloor")
		var far_deck: MeshInstance3D = upcoming.floor_root.get_node("WestThresholdFloor")
		check(near_deck.global_transform.is_equal_approx(far_deck.global_transform) and near_deck.get_aabb().size.is_equal_approx(far_deck.get_aabb().size) and near_deck.material_overlay==null and far_deck.material_overlay==null,"both sides share one lit recessed floor at the same height")
	check(old.visit==id and is_instance_valid(upcoming) and upcoming.visit==id+1 and not upcoming.floor_root.is_visible_in_tree() and not upcoming.lights_root.is_visible_in_tree() and not upcoming.physics_root.can_process(),title+" keeps the far region hidden and inactive until entry")
	if not is_instance_valid(upcoming): return
	var former: Array[WeakRef] = []
	for node: Node in [old.floor_root,old.wall_root,old.lights_root,old.physics_root]:
		former.append(weakref(node))
	var scrap := []
	for p: Node2D in world.world_weapon_root.get_children(): scrap.append(weakref(p))
	var player_id: int = world.player.get_instance_id()
	var equipped: String = world.player.selected_weapon_id
	if with_camera and id in [0,3]: await capture("passage-%d-before" % (id+1))
	if roll_through:
		await roll("move_up")
	else:
		check(await walk(at+dir*.21),title+" can stand inside the threshold")
		check(world.blockout.visit==id,title+" does not reveal at the edge")
		check(await walk(at+dir*1.15),title+" crosses to the far floor")
	check(world.blockout==upcoming and world.blockout.live and world.blockout.physics_root.can_process(),title+" activates the far floor, collision and lights")
	check(world.player.get_instance_id()==player_id and world.player.selected_weapon_id==equipped,title+" keeps the player and loadout")
	if world.blockout.visit!=id+1: return
	check_black_wall()
	for ref: WeakRef in former:
		var node: Node = ref.get_ref()
		check(not is_instance_valid(node) or (not node.can_process() and not node.is_visible_in_tree()),title+" retires an old scene root immediately")
		retired_roots.append(ref)
	for ref: WeakRef in scrap:
		var gun: Node2D = ref.get_ref()
		check(not is_instance_valid(gun) or not gun.can_process(),title+" retires weapons left behind")
	var retreat := (at-dir*1.5-world._feet())*world.CELL_PIXELS
	check(world.player.test_move(world.player.global_transform,retreat) and not world.is_player_dash_landing_allowed(world.player.global_position+retreat),title+" blocks walking and rolling back")
	if with_camera and id in [0,3]: await capture("passage-%d-after" % (id+1))

func fire_at(target: Node2D,until_defeated: bool=false) -> bool:
	var old: float = target.current_health
	var shooter := world.player
	var pointer := InputEventMouseMotion.new()
	pointer.position = current_scene.content_rect.get_center()
	root.push_input(pointer,true)
	if not InputMap.has_action("attack"): InputMap.add_action("attack")
	var muzzle: Vector2 = shooter.get_projectile_origin()
	shooter.set_meta(&"aim_direction_override",muzzle.direction_to(target.global_position))
	await frames(3)
	Input.action_press("attack")
	var strafe_x := 44.0
	for i in (1000 if until_defeated else 65):
		if until_defeated:
			var feet := world._feet()
			if absf(feet.x-strafe_x)<.4: strafe_x = 32.0 if strafe_x>38 else 44.0
			var strafe := feet.direction_to(Vector2(strafe_x,1.5))
			shooter.set_scripted_locomotion(strafe,6.4*world.CELL_PIXELS)
		shooter.set_meta(&"aim_direction_override",shooter.get_projectile_origin().direction_to(target.global_position))
		await physics_frame
		if target.dead or shooter.dead or (not until_defeated and target.current_health < old): break
	Input.action_release("attack")
	if until_defeated: shooter.clear_scripted_locomotion()
	shooter.remove_meta(&"aim_direction_override")
	var hit: bool = target.dead or (not until_defeated and target.current_health < old)
	if not hit:
		print("Firing positions ",shooter.global_position," / ",target.global_position,
			" current camera ",world.camera_3d.is_current()," weapon ",shooter.selected_weapon_id,
			" aim gate ",shooter._presentation_pointer_input_allowed()," range ",shooter.auto_weapon.attack_range)
	return hit

func clear_wave(expected: String,count: int) -> void:
	var targets:Array=world.warehouse_squads.get(expected,world.members)
	check(world.wave==expected and targets.size()==count,expected+" has the authored enemies")
	if world.blockout.gates.has(expected):
		check(world.blockout.closed[expected],expected+" exit locked until last kill")
	else:
		check(world.blockout.closed.pump,"warehouse stair exit remains locked during "+expected)
	if targets.is_empty(): return
	if expected=="guard": check(await fire_at(targets[1]),"real round hits a western guard")
	for unit: EmployeeEnemy in targets.duplicate():
		if not unit.dead: world.resolve_player_hit(unit,10000,world.player.global_position)
		if not unit.dead and unit.current_health == 1.0 and not unit.helmet_equipped:
			world.resolve_player_hit(unit,10000,world.player.global_position)
	await frames(3)
	if world.blockout.gates.has(expected):
		check(not world.blockout.closed[expected],expected+" exit opens after the last kill")

func clear_west_shutter_cohorts()->void:
	var encounter=world.west_shutter_encounter
	await frames(60)
	check(world.warehouse_triggered.has("inspection") and world.warehouse_triggered.has("archive"),"both west shutters triggered on initial warehouse entry")
	check(encounter.first.size()==5 and encounter.second.size()==5,"paired shutter encounter retains two five-person cohorts")
	for unit:EmployeeEnemy in encounter.first:
		if encounter.first_alive()<=2:break
		if unit.dead:continue
		world.resolve_player_hit(unit,10000,world.player.global_position)
		if not unit.dead and unit.current_health==1.0:world.resolve_player_hit(unit,10000,world.player.global_position)
		await frames(2)
	for i in 600:
		if encounter.phase>=encounter.Phase.SECOND and encounter.second.all(func(u):return u.dead or u.room_runtime_active):break
		await frames(1)
	check(encounter.phase>=encounter.Phase.SECOND and encounter.second.all(func(u):return u.dead or u.room_runtime_active),"second cohort activates after the first falls to two survivors")
	for unit:EmployeeEnemy in encounter.first+encounter.second:
		if not unit.dead:world.resolve_player_hit(unit,10000,world.player.global_position)
		if not unit.dead and unit.current_health==1.0:world.resolve_player_hit(unit,10000,world.player.global_position)
	for i in 120:
		if encounter.finished():break
		await frames(1)
	check(encounter.finished(),"both shutter cohorts clear before the original pump exit encounter")

func roll(action: String) -> void:
	Input.action_press(action)
	await frames(2)
	Input.action_press("roll")
	await frames(2)
	Input.action_release("roll")
	await frames(44)
	Input.action_release(action)
	await frames(3)

func press_restart(keycode: Key) -> bool:
	var previous_id := current_scene.get_instance_id()
	var key := InputEventKey.new()
	key.keycode = keycode
	key.physical_keycode = keycode
	key.pressed = true
	root.push_input(key,true)
	var release := key.duplicate() as InputEventKey
	release.pressed = false
	root.push_input(release,true)
	for i in 150:
		await process_frame
		if is_instance_valid(current_scene) and current_scene.get_instance_id() != previous_id:
			return true
	return false

func sample(label: String) -> Dictionary:
	var raw: Array[float] = []
	for i in 14: await process_frame
	var last := Time.get_ticks_usec()
	for i in 90:
		await process_frame
		var now := Time.get_ticks_usec()
		raw.append((now-last)*.001)
		last=now
	var sorted := raw.duplicate()
	sorted.sort()
	return {"area":label,"count":raw.size(),"p50_ms":sorted[44],"p95_ms":sorted[85],"p99_ms":sorted[89],"max_ms":sorted[-1],"frames_ms":raw}

func _silence_check() -> bool:
	if AudioServer.is_bus_mute(0) and root.get_node("SettingsManager").get_volume(&"master_volume")==0: return true
	AudioServer.set_bus_mute(0,true)
	push_error("A private muted test profile is required.")
	quit(3)
	return false

func run() -> void:
	if not _silence_check(): return
	root.get_node("SettingsManager").settings_loaded.connect(_silence_check)
	evidence = OS.get_environment("H06_EVIDENCE")
	if evidence.is_empty(): evidence = "user://h06_whitebox_test"
	DirAccess.make_dir_recursive_absolute(evidence)
	with_camera = DisplayServer.get_name()!="headless"
	if with_camera: preload("res://tests/support/background_gpu.gd").start(self)
	check(change_scene_to_file(LAB)==OK,"launch chapter through GameTestLab")
	await scene_changed
	await frames(5)
	world = current_scene.world
	physics_frame.connect(observe_crawler)
	var metrics := []
	check(world.stage==WORLD.Stage.GALLERY and world.player.has_any_weapon(),"entry has the real player and a weapon")
	check(world.blockout.mech.visible and not world._spotlight_triggered,"H06 first appears in its original bay")
	var holding := PLAN.CHASE_PATH[0]
	check(holding.is_equal_approx(PLAN.EXHIBIT_TRANSFER[-1]) and holding.distance_to(holding.clamp(PLAN.REAR_GATE.position,PLAN.REAR_GATE.end))>=PLAN.CRAWLER_RADIUS,"the bay opens onto the chase staging floor with six feet behind the closed freight shutter")
	check(world.blockout.region==PLAN.Region.GALLERY and world.prepared==null and not world.floor_cells.has(Vector2i(38,-5)),"new game loads only the entrance gallery")
	check_black_wall()
	check(PLAN.Region.size()==5 and PLAN.REGION_FOR_VISIT==[0,1,0,2,3,4],"five districts include a second visit to the red hangar")
	await via([Vector2(5.5,6),PLAN.HATCH],"find the hatch at the foot of the eastern flight")
	check(not world.blockout.secret_visible and not is_instance_valid(world.blockout.service_model),"upper gallery conceals the optional room")
	await capture("01-gallery")
	await interact()
	await frames(38)
	check(world.on_lower_floor and not world.climbing and world._feet().distance_to(PLAN.LADDER_FOOT)<.18,"climb down beneath the original stairs without changing district")
	await via([Vector2(9.7,1.5),Vector2(14.3,1.25)],"walk east through the under-stair opening into the yellow plant room")
	check(world.player.test_move(world.player.global_transform,Vector2(0,-67))
		and not world.is_player_dash_landing_allowed(Vector2(14.3,-1.2)*world.CELL_PIXELS),"the raised deck is only reachable through its central stair")
	await via([Vector2(14.3,2.65),Vector2(17.3,2.65),Vector2(17.3,1.0)],"step onto the middle of the five concrete treads")
	await frames(8)
	var stair_y := PLAN.lower_height(world._feet())
	check(stair_y>.22 and stair_y<.70 and absf(world.player_depth_bridge.ground_surface_height-stair_y)<.04
		and absf(world._camera_elevation-stair_y)<.06,"actor and camera follow the utility stair elevation")
	await capture("01a-plant-stairs")
	await via([Vector2(17.3,-1.05),PLAN.MODEL_BENCH+Vector2(0,1.32)],"reach the prototype trolley on the raised equipment floor")
	check(absf(world.player_depth_bridge.ground_surface_height-PLAN.SERVICE_RISE)<.04,"the plant room equipment deck supports the player at its real height")
	var plant: Node3D = world.blockout.floor_root.get_node("UnderStairPlantRoom")
	check(plant.has_node("CeladonPressureTank") and plant.find_children("WallBasin*","Node3D",false,false).size()==2,"green pressure tank and both wall basins are built on the raised floor")
	await interact()
	check(world.discovered and is_instance_valid(world.blockout.service_model) and world.blockout.model_cycle.is_running(),"optional prototype exhibit runs independently of the main H06")
	check(world.blockout.model_legs.size()==6,"the prototype cycles all six original leg joints")
	await capture("01a-secret")
	await via([Vector2(21,-1.05),Vector2(22.5,-.35)],"approach the secret room east wall")
	check(world.player.test_move(world.player.global_transform,Vector2(65,0))
		and not world.is_player_dash_landing_allowed(Vector2(25,-.4)*world.CELL_PIXELS),"yellow room has no walk or roll shortcut into the final arena")
	await via([Vector2(17.3,-.64),Vector2(17.3,2.65),Vector2(14.4,2.6),Vector2(12.0,1.55),Vector2(9.4,1.45),PLAN.LADDER_FOOT],"descend the plant stairs and return through the same hidden doorway")
	await interact()
	await frames(40)
	check(not world.on_lower_floor and not world.climbing and absf(world.player_depth_bridge.ground_surface_height-PLAN.upper_height(PLAN.HATCH))<.10,"climb back to the gallery with controls and height restored")
	await via([Vector2(5.5,-6.45),Vector2(.05,-6.45)],"reach the north gallery wall above the stairs")
	var facade: Node3D = world.blockout.wall_root
	check(not facade.has_node("DoorLeafN_204") and not facade.has_node("DoorLeafN_205") and
		not facade.has_node("OfficeBay204_Sill") and facade.has_node("OfficeBay205_Sill") and
		facade.has_node("PlaqueN_206"),"the marked doors and middle window are removed while the 206 entrance and its adjoining window remain")
	await frames(15)
	await capture("01b-north-gallery-wall")
	await via([Vector2(-6.05,-6.45)],"walk the original elevated gallery to door 206")
	check(world._spotlight_triggered and absf(world.player_depth_bridge.ground_surface_height-3.04)<.05,"light reveal and correct gallery height")
	await via([Vector2(-6.05,-15.6),Vector2(-5.5,-18.4)],"walk through 206 into the open observation room")
	check(world.checkpoint==WORLD.Save.OBSERVATION,"observation is the red district exit checkpoint")
	await visit_security_room()
	var pending: WeakRef = weakref(world.prepared)
	var pending_floor: WeakRef = weakref(world.prepared.floor_root)
	world.player.force_hazard_death(&"test_unentered_passage")
	check(await press_restart(KEY_R),"retry while the unseen western room is preparing")
	await frames(5)
	world = current_scene.world
	check(world.blockout.region==PLAN.Region.GALLERY and world.discovered and world.wave.is_empty(),"retry restores the red gallery and optional discovery")
	check(not is_instance_valid(pending.get_ref()) and not is_instance_valid(pending_floor.get_ref()),"retry releases the unrevealed room")
	await cross_passage(0)
	await via([Vector2(-5.5,-27.35)],"clear the matching recessed entrance on the west side")
	await frames(30)
	check(world.blockout.west_entry_closed and world.blockout.threshold_open==0.0,"the west side visibly closes the retired entrance")
	await capture("02-west-entrance")
	await via([Vector2(-5.5,-27),Vector2(-8.6,-27.6),Vector2(-8.6,-34.6),Vector2(-6.0,-34.6)],"reach the blue calibration floor")
	await see_window("calibration","02a-calibration-glass")
	check(not world.blockout.lamps.has("calibration") and world.blockout.closed.calibration,"calibration console removed and western barrier starts closed")
	check(not world.is_player_dash_landing_allowed(Vector2(-14,-29.2)*32),"a roll cannot cross the closed calibration barrier")
	await interact()
	check(world.blockout.closed.calibration,"remote E cannot open the barrier railing")
	var pre_guards: Array = world.warehouse_squads.get("guard",[])
	var pre_pumps: Array = world.warehouse_squads.get("pump",[])
	check(pre_guards.size()==2 and pre_pumps.size()==2,"warehouse room squads are already present inside their rooms before breaching")
	check(pre_guards.all(func(u): return is_instance_valid(u) and not u.dead and u.visible and not u.hostile),"guard enemies wait visibly inside the room without spawning from thin air")
	await via([Vector2(-2.60,-32.2),Vector2(-2.48,-31.42)],"approach the forklift beside the north cab side")
	await interact()
	check(is_instance_valid(world.blockout.forklift) and world.player.mounted_vehicle==world.blockout.forklift,"player boards the forklift with E")
	Input.action_press("move_up")
	for i in 220:
		await physics_frame
		if not world.blockout.closed.calibration and world._feet().x <= -12.8:
			break
	Input.action_release("move_up")
	Input.action_press("roll")
	for i in 60:
		await physics_frame
		if absf(world.blockout.forklift.speed) < 0.12:
			break
	Input.action_release("roll")
	await frames(2)
	check(not world.blockout.closed.calibration and world.checkpoint>=WORLD.Save.CALIBRATED,"driving the forklift west smashes the barrier railing open")
	check(world._feet().x <= -12.5,"forklift drives cleanly across the calibration threshold into the guard room")
	check(pre_guards.all(func(u): return world.members.has(u) and is_instance_valid(u) and u.hostile),"breaching activates the pre-existing guard units in place")
	await interact()
	check(world.player.mounted_vehicle==null,"player dismounts the forklift cleanly in the guard aisle")
	await via([Vector2(-16.2,-27.4)],"step clear south-west of the parked forklift into the guard firing lane")
	check(world.room_fill_weight<.01 and is_equal_approx(world.get_node("Lighting/KeyLight").light_energy,world.blockout.HANGAR_KEY),"leaving the inspection room restores the surrounding wing lighting")
	await clear_wave("guard",2)
	await via([Vector2(-22.6,-27.4),Vector2(-22.6,-30.7),Vector2(-34.5,-30.7)],"walk directly through the west doorway to inspection")
	await clear_west_shutter_cohorts()
	await via([Vector2(-35.0,-35.2)],"look into the sample handling room")
	await see_window("inspection","02b-sample-window")
	await via([Vector2(-38.6,-30.5),Vector2(-38.6,-20)],"enter the sample archive through the adjoining doorway")
	await via([Vector2(-38.6,-14.2),Vector2(-27,-14.2)],"go straight from the archive shelves into the pump floor")
	await clear_wave("pump",2)
	await via([Vector2(-29.2,-14.2),Vector2(-29.2,-6.2),Vector2(-38.6,-6.2),Vector2(-38.6,-22.6),Vector2(-15.0,-22.6),Vector2(-15.0,-6.2)],"loop unobstructed through the open ring-connected warehouse")
	await via([Vector2(-18.5,-4),Vector2(-18.5,8)],"descend the broad western staff stair")
	await cross_passage(1)
	await via([Vector2(-7.8,8)],"enter the empty red hangar at ground level")
	check(world.stage==WORLD.Stage.SEARCH and world.blockout.region==PLAN.Region.GALLERY and not is_instance_valid(world.blockout.mech) and world.on_lower_floor,"the same red district returns with an empty illuminated exhibit")
	await capture("02c-empty-bay")
	check(not world.blockout.closed.cargo_access and world._nearby_console(PLAN.RELAY_CONSOLE).is_empty(),
		"the south exit is already open with no console interaction")
	if world.blockout.visit!=PLAN.Visit.EMPTY_HANGAR:
		push_error("The west wing route ended before the bridge post.")
		quit(1)
		return
	await clear_bridge_post()
	await start_bridge()
	await via([Vector2(5.25,11.7),Vector2(19.75,11.7)],"cross the service span to the east landing")
	await cross_passage(2)
	check(world.checkpoint==WORLD.Save.TRANSFER,"walking through the south exit records the transfer checkpoint")
	await via([Vector2(19.75,18.85),Vector2(12.,18.85),Vector2(5.,18.85)],"approach the shutter from the service landing")
	check(world.blockout.windows.has("west_bank") and world.blockout.windows.west_bank.started,"reaching the west bank starts the dispatch vignette")
	await see_window("west_bank","03a-evacuation")
	Input.action_press("move_left")
	for i in 120:
		if world.freight_entry!=null: break
		await physics_frame
	Input.action_release("move_left")
	check(world.stage==WORLD.Stage.CHASE and world.blockout.rear_top_black.visible and world.freight_entry!=null,
		"entering the freight floor starts the rear shutter performance")
	for i in 240:
		if world.blockout.rear_debris_warning.visible: break
		await physics_frame
	await via([world._feet()+Vector2.RIGHT*2.2],"move clear of the marked area before the third impact")
	for i in 240:
		if world.freight_entry==null or not world.freight_entry.active(): break
		await physics_frame
	check(world.blockout.rear_shutter.broken and world.blockout.mech.visible and world.checkpoint==WORLD.Save.CHASE,
		"the third collision opens the entrance and reveals H06")
	await capture("03b-rear-door")
	await via([Vector2(2.4,20.05)],"approach the transverse inspection trench")
	check(world.player.test_move(world.player.global_transform,Vector2(0,40)),"walking cannot skip the open trench")
	await capture("03c-trench")
	await roll("move_down")
	check(world._feet().y>22.4 and world.jump_time<0 and world.player.movement_enabled,"Space roll crosses south across the trench")
	await via([Vector2(-4.9,27),Vector2(-4.9,37.5)],"cross the open sorting floor to the personnel shutter")
	check(world.player.test_move(world.player.global_transform,Vector2(0,42)),"standing movement blocked by low shutter")
	await capture("03d-sorting")
	await roll("move_down")
	check(world._feet().y>38.6 and not world.player.dashing,"Space roll clears the personnel shutter")
	await via([Vector2(-4.9,44),Vector2(-3.5,55.5),Vector2(-3.5,59.8),Vector2(12.1,60.1),Vector2(12.1,62.7)],"weave along sorting and loading walkways into the outbound dock")
	check(world.checkpoint==WORLD.Save.MIDPOINT and world.breached,"midpoint earned and machine broke the freight shutter")
	check(PLAN.HEAVY_GATE.size.x>=2*PLAN.CRAWLER_RADIUS and world.blockout.heavy_shutter.broken
		and not world.blockout.freight_leaf.visible and world.blockout.freight_stop.collision_layer==0,
		"the ruptured freight shutter opens a lane for the full moving H06 hull")
	check(retired_roots.all(func(ref: WeakRef): return not is_instance_valid(ref.get_ref())),"the first three visited room sets have been freed")
	await capture("03e-loading")
	for i in 450:
		if world.player.dead: break
		await physics_frame
	check(world.player.dead and world.player.last_damage_source==&"h06_chase","staying in the freight yard lets the pursuing H06 catch the player")
	if not world.player.dead: world.player.force_hazard_death(&"h06_test")
	var retried := await press_restart(KEY_R)
	check(retried,"R restarts from the death screen")
	if not retried:
		world.restart_current_floor_after_death()
		await scene_changed
	await frames(5)
	world = current_scene.world
	check(world.stage==WORLD.Stage.CHASE and world._feet().distance_to(Vector2(12.1,62.7))<.7 and not world.player.dead,"fresh scene resumes at the freight midpoint")
	await via([Vector2(12.1,77),Vector2(12.1,88.5),Vector2(25.8,88.5),Vector2(25.8,99.0),Vector2(37.5,99.0),Vector2(37.5,88.5)],"detour south around missile-shattered transfer chasm to transfer hall")
	await see_window("transfer_floor","03f-crane-window")
	check(not world.is_player_dash_landing_allowed(Vector2(31.8,88.5)*world.CELL_PIXELS),"missile-shattered chasm blocks straight shortcut across transfer floor")
	check(not world.is_player_dash_landing_allowed(PLAN.BELT.get_center()*world.CELL_PIXELS),"approaching transfer south bay shatters BELT platform into chasm")
	await via([Vector2(45.9,88.55),Vector2(47.75,95.9),Vector2(56.,96.2),Vector2(65.8,96.),Vector2(66.5,88.4),Vector2(77.5,88.5),Vector2(77.5,74.0)],"round H06 on the outer lane before the inbound corridor")
	check(world.checkpoint==WORLD.Save.CROSS_DOCK,"transfer hall awards the second chase checkpoint")
	check(not world.is_player_dash_landing_allowed(Vector2(68.5,81.5)*world.CELL_PIXELS),"inbound southwest missile fracture blocks shortcut")
	await via([Vector2(66.0,74.0),Vector2(66.0,50.0)],"ascend inbound east S-curve around broken pits and dropped crane bays")
	check(not world.is_player_dash_landing_allowed(PLAN.ROLLER.get_center()*world.CELL_PIXELS),"return_bay west missile fracture shatters roller lane")
	await via([Vector2(66.0,34.0),Vector2(50.3,34.0)],"follow north corridor and exit west beneath dispatch tiered cargo seals")
	check(not world.is_player_dash_landing_allowed(Vector2(58.0,28.0)*world.CELL_PIXELS),"dispatch north multi-tier crane cargo drops seal off ramp approach")
	await cross_passage(3)
	await via([Vector2(44.5,34)],"cross west into the green common room")
	check(world.stage==WORLD.Stage.STAFF and world.blockout.closed.refuge,"fire door shuts behind player")
	await via([Vector2(40.0,32.5),Vector2(35.5,31.8)],"enter the logistics hub command hall from the east airlock portal")
	if world.blockout.visit!=PLAN.Visit.STAFF:
		push_error("The route did not reach the staff wing.")
		quit(1)
		return
	var hub: Node3D = world.blockout.floor_root.get_node("LogisticsHub")
	check(hub.has_node("SortingHubKiosk") and hub.has_node("ConveyorChute_SW") and hub.has_node("ConveyorChute_SE") and hub.has_node("OverheadConveyorArm"),"central sorting kiosk, dual roller conveyors and overhead arm belong to hub 1-4")
	check(hub.has_node("DispatchControlOffice") and hub.has_node("ForkliftCorridorBay") and hub.has_node("ReceivingVestibule") and hub.has_node("SouthCargoVault"),"compartmentalized dispatch office, forklift bay, receiving pods and cargo vault belong to hub 1-4")
	check(hub.has_node("NorthConcourse") and hub.has_node("ArmoryPegAndLamps") and hub.has_node("ArmoryWorkbench") and hub.has_node("ArmoryRightLockers"),"north concourse and image-2 exit-corner armory workshop belong to hub 1-4")
	await capture("04c-hub-entry")
	var at_rest: float = world.player.current_health
	await frames(100)
	check(world.members.is_empty() and get_nodes_in_group(&"dream_enemies").is_empty() and world.player.current_health==at_rest,"the logistics hub remains a safe respite after the chase")
	check(not world.is_player_dash_landing_allowed(Vector2(33.8,28.6)*world.CELL_PIXELS),"sorting kiosk blocks dash landing")
	check(not world.is_player_dash_landing_allowed(Vector2(34.8,36.8)*world.CELL_PIXELS),"logistics forklift blocks dash landing")
	check(not world.is_player_dash_landing_allowed(Vector2(30.4,24.8)*world.CELL_PIXELS),"dispatch control office bulkhead window blocks dash landing")
	check(not world.is_player_dash_landing_allowed(Vector2(43.3,17.65)*world.CELL_PIXELS),"exit-corner armory workbench blocks dash landing")
	await capture("04a-sorting-rotunda")
	await via([Vector2(35.5,34),Vector2(31.55,34),PLAN.MEDICINE+Vector2(0,.91)],"enter the partitioned med-bay directly from the forklift corridor")
	world.player.receive_damage(8.0,&"test_medical")
	check(world.player.current_health<world.player.maximum_health,"arrive at first aid with missing health")
	await interact()
	check(world.medicine_used and world.player.current_health==world.player.maximum_health,"clinic restores health")
	await via([Vector2(31.55,36)],"step into the emergency lane")
	await rescue_worker()
	check(world.staff_story.snapshot().cart_cleared,"save only after the worker reaches the shutter")
	await via([Vector2(40.33,31.65),Vector2(40.33,29.26),Vector2(37.5,26.65),Vector2(37.5,21.0),Vector2(41.2,16.5)],"traverse command bunker north to the open exit-corner weapon bay")
	var stock := []
	for gun in world.world_weapon_root.get_children():
		if PLAN.LOWER.duty.has_point(gun.position/world.CELL_PIXELS): stock.append(gun.weapon_id)
	check(stock.size()==3 and stock.has("assault_rifle") and stock.has("shotgun") and stock.has("mp5"),"three pickup weapons are mounted in the exit-corner armory")
	await capture("04b-exit-armory")
	for id: String in ["shotgun","mp5","assault_rifle"]:
		var front: Vector2 = PLAN.RACK[id]+Vector2(0,.78)
		check(await walk(front),"approach the "+id+" rack slot from the front")
		await frames(4)
		if id!="assault_rifle":
			await interact()
			check(world.player.selected_weapon_id==id,"use E to equip "+id)
	var aimed = world.current_world_weapon_target
	check(is_instance_valid(aimed) and aimed.weapon_id=="assault_rifle" and aimed.interaction_targeted,"the normal proximity outline selects the gun on the front of the rack")
	await interact()
	check(world.player.selected_weapon_id=="assault_rifle","standard pickup equips the visible rifle")
	await via([Vector2(38.0,14.5)],"exit armory directly to the north exit elevator lobby")
	check(world.checkpoint==WORLD.Save.ARENA,"pre-boss retry point set")
	check(climbed_ramp and world.ramp_distance>=world.escape_path.get_baked_length()-.1,"the full-scale H06 climbs the vehicle ramp and reaches the elevated hoist before the boss retry")
	check(not is_instance_valid(world.blockout.crawler_floor),"the last freight floor unloads after all six feet have reached the permanent vehicle deck")
	check(vehicle_frames>400 and clearance_failure==Vector2.INF,"the moving crawler keeps six-leg clearance in the actual chase, during handoff and on the approach")
	if clearance_failure!=Vector2.INF: print("First footprint obstruction: ",clearance_failure)
	check(retired_roots.all(func(ref: WeakRef): return not is_instance_valid(ref.get_ref())),"freight geometry, collision and lighting have unloaded inside the staff wing")
	world.player.force_hazard_death(&"test_arena_retry")
	check(await press_restart(KEY_R),"retry at the end of the staff wing")
	await frames(5)
	world = current_scene.world
	check(world.player.selected_weapon_id=="assault_rifle" and world.stage==WORLD.Stage.APPROACH,"arena retry keeps the weapon chosen in the armory")
	if with_camera: metrics.append(await sample("staff"))
	await cross_passage(4,true)
	for i in 320:
		if world.blockout.inclined_lift.is_docked:break
		await physics_frame
	await via([PLAN.ARENA_BRIDGE.get_center(),PLAN.LIFT_ENTRY+Vector2(0,-1.7)],"cross the grated bridge and board the docked freight platform")
	for i in 520:
		if world.stage==WORLD.Stage.DROP: break
		await physics_frame
	check(world.stage==WORLD.Stage.DROP and world.blockout.closed.boarding,"the overhead ambush starts mid-ride")
	await frames(25)
	await capture("05a-drop")
	for i in 300:
		if world.stage==WORLD.Stage.BOSS: break
		await physics_frame
	check(is_instance_valid(world.boss) and world.blockout.closed.arena,"H06 lands as an attackable arena boss")
	check(world.blockout.hoist_bridge==null and world.blockout.inclined_lift.speed>0.,"H06 lands on the clear moving deck")
	if is_instance_valid(world.boss):
		check(await fire_at(world.boss),"real player projectile damages the H06 body")
		await capture("05b-boss")
		var hp: float = world.player.current_health
		world.boss.wait = .01
		await frames(2)
		check(world.boss.winding and world.boss.warning.visible,"stomp telegraphs before dealing damage")
		world.boss.wait = .01
		await frames(3)
		check(world.player.current_health<hp,"standing in the warning receives stomp damage")
		if with_camera: metrics.append(await sample("boss"))
		check(await fire_at(world.boss,true),"armory rifle defeats the H06 via standard firing")
		await frames(4)
		check(world.stage==WORLD.Stage.EXIT and world.blockout.inclined_lift.travel==world.blockout.inclined_lift.Travel.ARRIVING,"boss defeat continues the ride to the upper stop")
		check(retired_roots.all(func(ref: WeakRef): return not is_instance_valid(ref.get_ref())),"all five previous sets of floors, walls, lights and collision have actually been freed")
		var lift := world.blockout.inclined_lift
		var ride_seconds := lift.ARRIVAL_TIME + lift.EXTERIOR_CRUISE + WORLD.UPPER_DOCK.DIRECTOR.END_TIME
		for i in ceili((ride_seconds + 1.0) * Engine.physics_ticks_per_second):
			if world.stage==WORLD.Stage.DONE:break
			await physics_frame
		check(world.stage==WORLD.Stage.DONE and is_zero_approx(world.blockout.inclined_lift.speed),"the upper dock sequence completes the chapter")
		await frames(24)
		await capture("05c-finish")
		check(await press_restart(KEY_F5),"F5 restarts the chapter after completion")
		await frames(4)
		world = current_scene.world
		check(world.stage==WORLD.Stage.GALLERY and world.blockout.mech.visible,"new game restores the exhibit and the entrance")
		var door: Dictionary = PLAN.PASSAGES[PLAN.Visit.GALLERY]
		await via([Vector2(5.5,6),Vector2(5.5,-6.45),Vector2(-6.05,-6.45),Vector2(-6.05,-15.6),door.at-door.forward*1.20],"reach the recessed passage without using the service hatch")
		await roll("move_up")
		check(world.blockout.region==PLAN.Region.WEST and not world.discovered,"a roll through the north recess enters the west wing on a fresh run")
	var report := {"checks":checks,"failures":failures,"renderer":RenderingServer.get_current_rendering_method(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"display":DisplayServer.get_name(),
		"scene":LAB,"pid":OS.get_process_id(),"vehicle_physics_frames":vehicle_frames,"samples":metrics}
	var f := FileAccess.open(evidence.path_join("result.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"  "))
	f.close()
	print("Chapter 1 route: ",checks.size()," checks, ",failures.size()," failures")
	unload_current_scene()
	world = null
	for i in 10: await process_frame
	quit(0 if failures.is_empty() else 1)
