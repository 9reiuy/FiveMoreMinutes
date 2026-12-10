extends SceneTree

const LEVEL := preload("res://scenes/preview/prologue_08_taxi.tscn")
const Driver := preload("res://scripts/preview/prologue_08_taxi/taxi_corridor.gd")
const Stops := preload("res://scripts/preview/prologue_08_taxi/taxi_harbor_stops.gd")
const Route := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const Station := preload("res://scripts/preview/prologue_08_taxi/taxi_station.gd")
const RESCUE_CAB := preload("res://art/h06_upper_dock/rescue_taxi.res")

var stage: Node3D
var output := ""
var failed := 0
var last_frame := 0
var sampling := false
var frame_ms: Array[float] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var settings := root.get_node("SettingsManager")
	if settings.get_volume(&"master_volume")!=0 or not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0,true)
		push_error("Private test audio configuration required.")
		quit(1)
		return
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--artifact-dir="):
			output = argument.trim_prefix("--artifact-dir=")
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	change_scene_to_packed(LEVEL)
	await scene_changed
	print("TAXI_CORRIDOR pid=",OS.get_process_id()," audio=",AudioServer.get_driver_name())
	stage = current_scene
	var player: CharacterBody3D = stage.taxi
	var stations: Array[Station] = stage.boarding.stations
	var traffic: Array = stage.city._fleet.background
	var fleet: Dictionary = {}
	var lower_flight := true
	for vehicle in traffic:
		fleet[vehicle.hull.mesh] = true
		lower_flight = lower_flight and vehicle.stream.y+vehicle.hull.mesh.get_aabb().end.y<-3.02
	var traffic_start: Vector3 = traffic[0].rig.position
	await _frames(20)
	_check(traffic.size()==72 and fleet.size()==7 and lower_flight and absf(traffic[0].rig.position.z-traffic_start.z)>1.0,
		"the native harbor vehicle streams keep multiple hulls below the taxi")
	_check(stage.city._city._sections.size()==Route.SECTOR_COUNT and stage.berths.size()==4,
		"the entire 1-8 circuit has four passenger rooms")
	var departure := stations[0].position.x
	_check(player.position.is_equal_approx(Vector3(departure,Stops.HOVER_Y,stage.dock_z(0))), "taxi starts alongside the diner berth")
	var rescue_model: Node3D = stage.art.model
	_check(rescue_model.scene_file_path==RESCUE_CAB.resource_path and stage.art.basis.z.x<-.99,
		"the loaded rescue cab points left on the normal play camera")
	var tailgate := rescue_model.find_child("Trunk_Hinge", true, false) as Node3D
	_check(rescue_model.has_node(^"M24GunCase") and tailgate!=null and absf(tailgate.rotation.x)>.04,
		"the rear cargo has the original M24 case under the propped hatch")
	_check(stage.camera.is_position_in_frustum(player.global_position), "the player taxi is in the starting frame")
	_check(stations.size()==4 and _all_doors_closed(stations),"four station rooms have closed sliding doors at departure")
	for index in stations.size():
		var station := stations[index]
		var street_door: Vector3 = stage.docks.to_local(station.threshold())
		var waiting_spot: Vector3 = stage.docks.to_local(station.waiting_spot())
		var berth = stage.berths[index]
		_check(station.roof==null and is_equal_approx(street_door.z,berth.wall_z)
			and (waiting_spot.z-berth.wall_z)*berth.side>1.92,"the station door is set into the building gallery")
	for index in stage.boarding.waiting.size():
		var rider: PixelActorPerformance = stage.boarding.waiting[index]
		_check(rider.action==&"wait" and rider.global_position.is_equal_approx(stations[index].waiting_spot()),
			"rider starts behind the doorway in station %d" % (index+1))
	_check(_front_cab_is_framed(),"the starting camera looks through the windshield from the front")
	var flight_fov: float = stage.camera.fov
	await _capture("departure")
	process_frame.connect(_sample_frame)
	sampling = true
	_key(KEY_W,true)
	await _frames(32)
	_check(player.position.x<departure-.75 and stage.boarding.rider==null,
		"the taxi can leave the first station without picking up a passenger")
	_key(KEY_W,false)
	_key(KEY_F5,true)
	await _frames(3)
	_key(KEY_F5,false)
	_key(KEY_E,true)
	await _frames(26)
	_key(KEY_E,false)
	var first: PixelActorPerformance = stage.boarding.waiting[0]
	_check(stations[0].door_open>.99 and stage.boarding.ramp.visible and first.action==&"walk"
		and is_equal_approx(player.position.x,departure),"the diner door opens and the passenger approaches while the taxi waits")
	_check(_front_cab_is_framed() and stage.camera.fov>flight_fov+3.0,
		"the camera widens for boarding while staying on the front centerline")
	sampling = false
	await _capture("boarding")
	sampling = true
	_check(await _wait_until(func(): return first.action==&"walk" and stations[0].to_local(first.global_position).z<Station.DOOR_DEPTH-.42,240),
		"the diner guest emerges through the doorway under the normal E action")
	_check(stations[0].door_open>.99,"the room stays open while the passenger crosses the threshold")
	sampling = false
	await _capture("diner_doorway")
	sampling = true
	_check(await _wait_until(func(): return stage.boarding.exchange==null,295),"the optional pickup finishes")
	_check(stage.boarding.rider==stage.boarding.waiting[0] and not stage.boarding.rider.visible and not stage.boarding.ramp.visible,
		"first passenger rides in the cabin and the boarding bridge retracts")
	_check(stations[0].door_open<.001,"the diner closes after the passenger boards")
	_key(KEY_W,true)
	await _hold_through_two_joins(player,first)
	var market: Vector3 = stations[1].position
	var brake_distance := Driver.MAX_SPEED*Driver.MAX_SPEED/(2.0*Driver.BRAKE_FORCE)
	_check(await _wait_until(func(): return player.position.x-market.x<=brake_distance,1250),
		"the market remains reachable on a later pass")
	_key(KEY_S,true)
	await _frames(65)
	_check(player.velocity.length()<.03 and stage.forward_speed<.03,"S brakes even while W is held")
	_key(KEY_W,false)
	_key(KEY_S,false)
	_check(stage.stop_index==1 and stage._at_stop() and not stage._can_board(),"a manual stop on the wrong bank cannot board")
	_key(KEY_E,true)
	await _frames(2)
	_key(KEY_E,false)
	_check(not stage.boarding.exchange,"the opposite curb cannot trigger a transfer across the flight lane")
	var safe_z: float = stage.dock_z(1)
	_key(KEY_A,true)
	await _wait_until(func(): return player.position.z>safe_z-.065,620)
	_key(KEY_A,false)
	_check(await _wait_until(func(): return stage._can_board(),65),"parking on the other bank enables transfer")
	_check(player.position.z>safe_z-.22 and player.position.z<safe_z+.025,
		"the taxi stops beside the boarding lip")
	_check(_front_cab_is_framed(),"the opposite curb uses the same front camera")
	sampling = false
	await _capture("roof_stop")
	_key(KEY_E,true)
	await _frames(37)
	_key(KEY_E,false)
	_check(stations[1].door_open>.99 and first.visible and first.action==&"walk",
		"first rider gets out and walks onto the second rooftop")
	await _capture("alighting")
	sampling = true
	_check(await _wait_until(func(): return stage.boarding.exchange==null,780),"the second rider boards after the first walks into the market")
	_check(stage.boarding.rider==stage.boarding.waiting[1] and first.global_position.is_equal_approx(stations[1].arrival_spot())
		and first.visible and stations[1].door_open<.001,"the first rider reaches the market interior and the door closes")
	_key(KEY_D,true)
	var far_lane: float = stage._axis(player.position.x)-stage.lane_clearance
	await _wait_until(func(): return player.position.z<far_lane+.065,620)
	_key(KEY_D,false)
	_check(player.position.z<far_lane+.22 and player.position.z>far_lane-.025,"D takes the taxi to the opposite side of the flight lane")
	_check(_front_cab_is_framed(),"the follow camera holds the front angle through steering")
	sampling = false
	_key(KEY_F5,true)
	await _frames(3)
	_key(KEY_F5,false)
	_check(stage.stop_index==0 and is_equal_approx(player.position.x,departure),
		"F5 restores the cab and passengers to the starting stops")
	_key(KEY_E,true)
	await _frames(23)
	_key(KEY_E,false)
	_key(KEY_F5,true)
	await _frames(4)
	_key(KEY_F5,false)
	_check(not stage.boarding.exchange and not stage.boarding.ramp.visible and first.action==&"wait"
		and first.global_position.is_equal_approx(stations[0].waiting_spot()) and _all_doors_closed(stations),
		"F5 cancels an open transfer, closes every door and returns the guest inside")
	_report_frames()
	print("TAXI_CORRIDOR failures=",failed," renderer=",RenderingServer.get_current_rendering_method())
	quit(1 if failed else 0)

func _hold_through_two_joins(player: CharacterBody3D, rider: PixelActorPerformance) -> void:
	var wrapped := 0
	var passed := [0,0]
	var cruising := true
	var facing_front := true
	for tick in ceili(Route.LOOP_LENGTH*120.0/Driver.MAX_SPEED)+180:
		var previous_x := player.position.x
		var previous_camera: Vector3 = stage.camera.global_position
		var previous_diner: Vector3 = stage.berths[0].station.global_position
		await physics_frame
		facing_front = facing_front and _front_cab_is_framed()
		var progress := previous_x-player.position.x
		if progress<-Route.LOOP_LENGTH*.5:
			progress += Route.LOOP_LENGTH
			wrapped += 1
			var camera_step: Vector3 = stage.camera.global_position-previous_camera
			_check(camera_step.length()<.35 and stage.boarding.rider==rider and not rider.visible,
				"join %d carries the camera and passenger onward" % wrapped)
			_check(stage.berths[0].station.global_position.distance_to(previous_diner)<.012,
				"the diner is already in place before join %d" % wrapped)
			if wrapped==2:
				break
			_key(KEY_T,true)
			await _frames(2)
			_key(KEY_T,false)
			_check(stage.city.daytime,"the later flight continues in daylight")
		else:
			for index in stage.berths.size():
				var stop: Vector3 = stage.berths[index].station.position
				if previous_x>stop.x and player.position.x<=stop.x:
					passed[wrapped] |= 1<<index
		if tick>150:
			cruising = cruising and progress>.24 and progress<.28 and stage.forward_speed>15.49
	_check(wrapped==2 and cruising and passed==[14,15] and Input.is_action_pressed(&"move_up"),
		"one held W passes every station and crosses two joins at cruising speed")
	_check(facing_front,"the windshield stays framed on the front centerline throughout both circuits")

func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func _frames(count: int) -> void:
	for i in count:
		await physics_frame

func _wait_until(predicate: Callable, frames: int) -> bool:
	for i in frames:
		if predicate.call():
			return true
		await physics_frame
	return predicate.call()

func _all_doors_closed(stations: Array[Station]) -> bool:
	for station in stations:
		if station.door_open>.001:
			return false
	return true

func _front_cab_is_framed() -> bool:
	var camera: Camera3D = stage.camera
	var art: Node3D = stage.art
	var eye := art.to_local(camera.global_position)
	return absf(eye.x)<.004 and eye.z>3.0 \
		and camera.is_position_in_frustum(art.to_global(Vector3(-.46,.42,.20))) \
		and camera.is_position_in_frustum(art.to_global(Vector3(.46,.42,.20)))

func _capture(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless":
		return
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	_check(picture!=null and picture.save_png(output.path_join(label+".png"))==OK,"game camera capture "+label)

func _sample_frame() -> void:
	var now := Time.get_ticks_usec()
	if sampling and last_frame>0:
		frame_ms.append((now-last_frame)*.001)
	last_frame = now if sampling else 0

func _report_frames() -> void:
	if frame_ms.is_empty():
		return
	frame_ms.sort()
	var over_20 := 0
	for duration in frame_ms:
		if duration>20.0:
			over_20 += 1
	print("DRIVE_SAMPLE frames=",frame_ms.size()," median_ms=",frame_ms[frame_ms.size()/2],
		" p95_ms=",frame_ms[floori((frame_ms.size()-1)*.95)]," max_ms=",frame_ms.back()," over_20ms=",over_20)

func _check(condition: bool, label: String) -> void:
	if not condition:
		failed += 1
	print(("OK " if condition else "FAIL ")+label)
