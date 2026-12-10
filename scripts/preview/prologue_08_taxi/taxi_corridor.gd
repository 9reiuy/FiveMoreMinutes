extends Node3D

signal story_completed

enum StoryArrival { FLIGHT, APPROACH, AT_BERTH, COMPLETE }

const Harbor := preload("res://scripts/preview/prologue_harbor_city.gd")
const Stops := preload("res://scripts/preview/prologue_08_taxi/taxi_harbor_stops.gd")
const Route := Harbor.Route
const PassengerBoarding := preload("res://scripts/preview/prologue_08_taxi/taxi_passengers.gd")
const FrontCamera := preload("res://scripts/preview/prologue_08_taxi/taxi_cinematic_camera.gd")
const StoryDirector := preload("res://scripts/preview/prologue_08_taxi/taxi_story_director.gd")
const TaxiSoundscape := preload("res://scripts/preview/prologue_08_taxi/taxi_soundscape.gd")
const TaxiDriver := preload("res://scripts/preview/prologue_08_taxi/taxi_driver.gd")
const RescueTaxi := preload("res://scripts/levels/prologue/rescue_taxi.gd")
const BoostExhaust := preload("res://scripts/levels/taxi_boost_exhaust.gd")
const MAX_SPEED := 15.5
const ACCELERATION := 7.4
const BRAKE_FORCE := 17.0
const COAST_DRAG := 3.1
const LATERAL_SPEED := 4.6
const MAX_YAW := 0.13
const BOARDING_RANGE := .56
const TERMINAL_APPROACH_DISTANCE := 15.0
const TERMINAL_HOLD_SECONDS := .55
const RECENTER_DISTANCE := Route.LOOP_LENGTH*8.0
const CONTROLS := "W 加速    S 刹车    A / D 并线"

@export var story_mode := false

@onready var city: Harbor = $City
@onready var docks: Node3D = $Berths
@onready var taxi: CharacterBody3D = $Taxi
@onready var art: RescueTaxi = $Taxi/TaxiArt
@onready var driver: TaxiDriver = $Taxi/TaxiArt/Driver
@onready var underglow: OmniLight3D = $Taxi/TaxiArt/Underglow
@onready var camera_rig: Node3D = $CameraRig
@onready var camera: Camera3D = $CameraRig/Camera3D
@onready var controls: Label = $DriveHUD/Controls
@onready var boarding: PassengerBoarding = $Boarding

var forward_speed := 0.0
var lateral_speed := 0.0
var hover_time := 0.0
var stop_index := 0
var body_width := 0.0
var lane_clearance := 0.0
var berths: Array[Stops.Berth] = []
var loop_origin := 0.0
var render_origin := 0.0
var harbor_time := 0.0
var _front_camera := FrontCamera.new()
var _story_arrival := StoryArrival.FLIGHT
var _terminal_hold := 0.0
var _story_director: StoryDirector
var _soundscape: TaxiSoundscape
var _boost_exhaust: BoostExhaust

func _ready() -> void:
	get_window().title = "0-8 · 夜航出租"
	# Gameplay X still moves right to left. The city, fog and air traffic use 1-8's world axes.
	global_transform = Transform3D(Basis(Vector3.UP,-PI*.5),Vector3.UP*Stops.FLIGHT_FLOOR)
	city.global_transform = Transform3D.IDENTITY
	camera.environment = city.build(false,Stops.boarding_frontages())
	_soundscape = TaxiSoundscape.new()
	_soundscape.name = "TaxiSoundscape"
	add_child(_soundscape)
	_soundscape.configure(taxi, art, city)
	const ATMO := preload("res://scripts/dream/scene_atmosphere_fx.gd")
	ATMO.apply_far_dof(camera, 52.0, 68.0, 0.048)
	berths = Stops.build(docks)
	for berth in berths:
		boarding.stations.append(berth.station)
	camera.transform = Transform3D.IDENTITY
	var settings := get_node_or_null("/root/SettingsManager")
	if settings!=null and get_viewport()==get_tree().root:
		settings.set_root_scene_msaa(self,Viewport.MSAA_4X)
	Stops.Set.OPTICS.install(self, true, false, camera)
	var dimensions := art.hull_bounds.size
	_boost_exhaust = BoostExhaust.mount(art, BoostExhaust.DEFAULT_REAR_OUTLET, BoostExhaust.FLIGHT_SPILL_RANGE)
	body_width = dimensions.x
	var hull := BoxShape3D.new()
	# Keep the banking shell clear of both railings even at full steering angle.
	hull.size = Vector3(dimensions.z, dimensions.y+0.18,
		dimensions.x*cos(MAX_YAW)+dimensions.z*sin(MAX_YAW)+0.12)
	$Taxi/Hull.shape = hull
	lane_clearance = Route.LANE_EDGE-hull.size.z*.5
	if story_mode:
		_story_director = StoryDirector.new()
		_story_director.name = "TaxiStoryDirector"
		add_child(_story_director)
		_story_director.setup(self)
	_restart()

func _process(delta: float) -> void:
	harbor_time += delta
	var distance := loop_origin - taxi.position.x
	city.present(distance,harbor_time,render_origin)
	if _story_arrival != StoryArrival.COMPLETE:
		var dialogue_active := _story_director != null and _story_director._dialogue.is_active()
		_soundscape.present(delta, forward_speed, dialogue_active, render_origin - camera.global_position.z, render_origin)

func get_story_director() -> Node:
	return _story_director


func _physics_process(delta: float) -> void:
	var previous_speed := forward_speed
	var autonomous := story_mode and is_instance_valid(_story_director)
	match _story_arrival:
		StoryArrival.FLIGHT:
			if autonomous:
				_story_director.step_autonomous_flight(delta)
			elif not boarding.exchange:
				_drive(delta)
				if story_mode and taxi.position.x <= berths.back().station.position.x + TERMINAL_APPROACH_DISTANCE:
					_story_arrival = StoryArrival.APPROACH
		StoryArrival.APPROACH:
			_approach_terminal(delta)
		StoryArrival.AT_BERTH:
			if not boarding.exchange:
				_terminal_hold -= delta
				if _terminal_hold <= 0.0:
					_story_arrival = StoryArrival.COMPLETE
					_boost_exhaust.reset()
					_soundscape.stop()
					story_completed.emit()
					return
	var boost_power := 0.0
	if _story_arrival == StoryArrival.FLIGHT and not boarding.exchange and forward_speed > previous_speed:
		var braking := not autonomous and Input.get_action_strength(&"move_down") > 0.0
		if not braking and taxi.get_real_velocity().dot(-global_basis.x) > 0.001:
			var acceleration_ratio := (forward_speed - previous_speed) / (ACCELERATION * delta)
			boost_power = sqrt(acceleration_ratio)
	_boost_exhaust.set_power(boost_power)
	_sync_berths()
	stop_index = _closest_stop()
	hover_time += delta
	_pose_taxi()
	_follow_taxi(delta)
	_update_driver(delta, previous_speed)
	_update_dashboard()
	if _story_arrival == StoryArrival.FLIGHT and is_instance_valid(_story_director) and _story_director.is_sequence_finished():
		_story_arrival = StoryArrival.COMPLETE
		_boost_exhaust.reset()
		_soundscape.stop()
		story_completed.emit()

func _drive(delta: float) -> void:
	var throttle := Input.get_action_strength(&"move_up")
	var brake := Input.get_action_strength(&"move_down")
	var steering := Input.get_axis(&"move_right", &"move_left")
	var desired_speed := MAX_SPEED * throttle * (1.0-brake)
	var change := ACCELERATION if desired_speed > forward_speed else COAST_DRAG
	if brake > 0.0:
		change = BRAKE_FORCE
	forward_speed = move_toward(forward_speed, desired_speed, change*delta)
	var steer_speed := LATERAL_SPEED * lerpf(.68, 1.0, forward_speed/MAX_SPEED)
	lateral_speed = move_toward(lateral_speed, steering*steer_speed, 15.0*delta)
	var previous := taxi.position
	var next_x := previous.x-forward_speed*delta
	var limits := _lane_limits(next_x)
	var lateral := previous.z-_axis(previous.x)
	var desired_lane := lateral+lateral_speed*delta
	var lane := clampf(desired_lane,limits.x,limits.y)
	var next_z := _axis(next_x)+lane
	_move_taxi(next_x, next_z, delta)
	if not is_equal_approx(lane,desired_lane):
		lateral_speed = 0.0
	if _wrap_route_if_needed():
		boarding.refresh_waiting()

func _wrap_route_if_needed() -> bool:
	if taxi.position.x >= -Route.LOOP_LENGTH:
		return false
	var shift := Route.LOOP_LENGTH * (ceili(-taxi.position.x / Route.LOOP_LENGTH) - 1)
	loop_origin += shift
	# Keep the visual circuit fixed at ordinary lap joins, as in 1-8.
	var previous_origin := render_origin
	render_origin = floorf(loop_origin / RECENTER_DISTANCE) * RECENTER_DISTANCE
	global_position.z = render_origin - loop_origin
	taxi.position.x += shift
	camera_rig.position.x += shift
	taxi.reset_physics_interpolation()
	camera_rig.reset_physics_interpolation()
	_sync_berths()
	if render_origin != previous_origin:
		# The skyline and traffic must use the new origin on the same frame as the cab.
		city.present(loop_origin - taxi.position.x, harbor_time, render_origin)
	return true

func _approach_terminal(delta: float) -> void:
	# The final station has no reverse approach on the route, so taking the berth
	# as part of the arrival prevents overshooting it and needing a second lap.
	var index := berths.size() - 1
	var berth := berths[index]
	var target_x := berth.station.position.x
	var target_z := dock_z(index)
	var previous := taxi.position
	var remaining := absf(previous.x - target_x)
	var approach_speed := clampf(sqrt(2.0 * BRAKE_FORCE * remaining) * .60, 1.4, MAX_SPEED)
	forward_speed = move_toward(forward_speed, approach_speed, BRAKE_FORCE * delta)
	var next_x := move_toward(previous.x, target_x, forward_speed * delta)
	var next_z := move_toward(previous.z, target_z, LATERAL_SPEED * delta)
	var limits := _lane_limits(next_x)
	var route_z := _axis(next_x)
	next_z = clampf(next_z, route_z + limits.x, route_z + limits.y)
	_move_taxi(next_x, next_z, delta)
	forward_speed = absf(taxi.position.x - previous.x) / delta
	lateral_speed = (taxi.position.z - previous.z) / delta
	if absf(taxi.position.x - target_x) > .035 or absf(taxi.position.z - target_z) > .045:
		return
	taxi.velocity = Vector3.ZERO
	forward_speed = 0.0
	lateral_speed = 0.0
	_story_arrival = StoryArrival.AT_BERTH
	_boost_exhaust.reset()
	_terminal_hold = TERMINAL_HOLD_SECONDS
	if boarding.rider != null:
		boarding.start_exchange(index, taxi.position, body_width, berth.curb_z, berth.side)

func _move_taxi(next_x: float, next_z: float, delta: float) -> void:
	var displacement := Vector3(next_x - taxi.position.x, 0.0, next_z - taxi.position.z)
	taxi.velocity = global_basis * displacement / delta
	taxi.move_and_slide()

func _sync_berths() -> void:
	for berth in berths:
		var offset := berth.route_x(taxi.position.x)-berth.station.position.x
		if berth.district_anchor.position.x!=offset:
			berth.district_anchor.position.x = offset
			berth.district_anchor.reset_physics_interpolation()

static func _axis(x: float) -> float:
	return -Route.axis(-x)

func _lane_limits(x: float) -> Vector2:
	var limit := Vector2(-lane_clearance,lane_clearance)
	for index in berths.size():
		var berth := berths[index]
		var distance := absf(berth.route_x(x)-x)
		var apron := 1.0-smoothstep(1.5,12.4,distance)
		if apron<=0.0:
			continue
		var wanted := dock_z(index)-_axis(x)
		if berth.side>0.0:
			limit.y = lerpf(limit.y,maxf(wanted,limit.y),apron)
		else:
			limit.x = lerpf(limit.x,minf(wanted,limit.x),apron)
	return limit

func _closest_stop() -> int:
	var nearest := 0
	var distance := INF
	for index in berths.size():
		var away := absf(taxi.position.x-berths[index].route_x(taxi.position.x))
		if away<distance:
			distance = away
			nearest = index
	return nearest

func dock_z(index: int) -> float:
	var berth := berths[index]
	return berth.curb_z-berth.side*(($Taxi/Hull.shape as BoxShape3D).size.z*.5+.115)

func _at_stop() -> bool:
	return absf(taxi.position.x-berths[stop_index].route_x(taxi.position.x))<BOARDING_RANGE

func _can_board() -> bool:
	return (_at_stop() and absf(taxi.position.z-dock_z(stop_index))<.37 and forward_speed<.62
		and absf(lateral_speed)<.52 and boarding.can_exchange(stop_index))

func _pose_taxi() -> void:
	var yaw := clampf(lateral_speed*0.034, -MAX_YAW, MAX_YAW)
	var drift := (_axis(taxi.position.x-.75)-_axis(taxi.position.x+.75))/1.50
	var heading := Vector3(-1.0,0.0,tan(yaw)+drift*smoothstep(1.7,7.0,forward_speed)).normalized()
	var roll := lateral_speed/LATERAL_SPEED * 0.155
	art.basis = Basis.looking_at(heading, Vector3.UP, true).rotated(heading, roll)
	art.position.y = 0.0 if boarding.exchange else sin(hover_time*3.4)*0.043
	underglow.light_energy = lerpf(0.68, 1.22, forward_speed/MAX_SPEED)

func _update_driver(delta: float, previous_speed: float) -> void:
	var motion := Vector2(lateral_speed / LATERAL_SPEED,
		clampf((forward_speed - previous_speed) / (delta * ACCELERATION), -1.0, 1.0))
	var pedals := Vector2.ZERO
	var steering := 0.0
	if not boarding.exchange and _story_arrival == StoryArrival.FLIGHT:
		if story_mode and is_instance_valid(_story_director):
			steering = clampf(lateral_speed / LATERAL_SPEED, -1.0, 1.0)
			pedals.y = clampf(forward_speed / MAX_SPEED, 0.0, 1.0)
		else:
			steering = Input.get_axis(&"move_right", &"move_left")
			pedals.x = Input.get_action_strength(&"move_down")
			pedals.y = Input.get_action_strength(&"move_up") * (1.0 - pedals.x)
	elif _story_arrival == StoryArrival.APPROACH:
		steering = clampf(lateral_speed / LATERAL_SPEED, -1.0, 1.0)
		pedals.x = maxf(0.0, -motion.y)
	driver.present(camera, delta, steering, motion, pedals)

func _follow_taxi(delta: float) -> void:
	if story_mode and is_instance_valid(_story_director):
		_story_director.apply_story_camera(delta)
	else:
		var docking := boarding.exchange != null or _story_arrival != StoryArrival.FLIGHT
		_front_camera.update(camera_rig, camera, art, delta, docking)

func _update_dashboard() -> void:
	var action := CONTROLS
	if story_mode:
		action += "    ·    前往" + Stops.TITLES[-1]
	if boarding.exchange:
		action = "乘客上下车中"
	elif _story_arrival == StoryArrival.APPROACH:
		action = "正在靠泊" + Stops.TITLES[-1]
	elif _story_arrival == StoryArrival.AT_BERTH:
		action = "已抵达" + Stops.TITLES[-1]
	elif _can_board():
		action = "E 先下后上"
		if not boarding.rider:
			action = "E 上客"
		elif not boarding.waiting_at(stop_index):
			action = "E 下客"
	elif forward_speed<3.5 and _at_stop() and boarding.can_exchange(stop_index):
		var key := "A" if taxi.position.z<dock_z(stop_index) else "D"
		action = "%s 靠站   S 刹车" % key if absf(taxi.position.z-dock_z(stop_index))>=.37 else "停稳后按 E"
	if controls.text!=action:
		controls.text = action

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if _story_arrival == StoryArrival.COMPLETE:
		return
	if event.keycode==KEY_F5:
		get_viewport().set_input_as_handled()
		_restart()
	elif event.keycode==KEY_T and not story_mode:
		get_viewport().set_input_as_handled()
		camera.environment = city.switch_time()
		underglow.visible = not city.daytime
	elif not story_mode and event.is_action_pressed(&"pickup_weapon") and _story_arrival == StoryArrival.FLIGHT and _can_board():
		get_viewport().set_input_as_handled()
		forward_speed = 0.0
		lateral_speed = 0.0
		taxi.velocity = Vector3.ZERO
		_boost_exhaust.reset()
		var berth := berths[stop_index]
		boarding.start_exchange(stop_index,taxi.position,body_width,berth.curb_z,berth.side)

func _restart() -> void:
	_boost_exhaust.reset()
	_story_arrival = StoryArrival.FLIGHT
	_terminal_hold = 0.0
	stop_index = 0
	loop_origin = 0.0
	render_origin = 0.0
	global_position.z = 0.0
	taxi.position = Vector3(berths[0].station.position.x,Stops.HOVER_Y,dock_z(0))
	taxi.velocity = Vector3.ZERO
	forward_speed = 0.0
	lateral_speed = 0.0
	hover_time = 0.0
	harbor_time = 0.0
	if is_instance_valid(_story_director):
		_story_director.on_corridor_reset()
	else:
		boarding.reset()
	_sync_berths()
	docks.reset_physics_interpolation()
	taxi.reset_physics_interpolation()
	_pose_taxi()
	_follow_taxi(0.0)
	camera_rig.reset_physics_interpolation()
	driver.reset_pose(camera)
	city.present(-taxi.position.x,harbor_time)
	_soundscape.reset(forward_speed)
	_update_dashboard()

