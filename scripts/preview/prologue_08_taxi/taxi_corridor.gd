extends Node3D

const Harbor := preload("res://scripts/preview/prologue_harbor_city.gd")
const Stops := preload("res://scripts/preview/prologue_08_taxi/taxi_harbor_stops.gd")
const Route := Harbor.Route
const PassengerBoarding := preload("res://scripts/preview/prologue_08_taxi/taxi_passengers.gd")
const TaxiDriver := preload("res://scripts/preview/prologue_08_taxi/taxi_driver.gd")
const RescueTaxi := preload("res://scripts/levels/prologue/rescue_taxi.gd")
const MAX_SPEED := 15.5
const ACCELERATION := 7.4
const BRAKE_FORCE := 17.0
const COAST_DRAG := 3.1
const LATERAL_SPEED := 4.6
const MAX_YAW := 0.13
const BOARDING_RANGE := .56
const RECENTER_DISTANCE := Route.LOOP_LENGTH*8.0
const CONTROLS := "W 加速    S 刹车    A / D 并线"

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

func _ready() -> void:
	get_window().title = "0-8 · 夜航出租"
	# Gameplay X still moves right to left. The city, fog and air traffic use 1-8's world axes.
	global_transform = Transform3D(Basis(Vector3.UP,-PI*.5),Vector3.UP*Stops.FLIGHT_FLOOR)
	city.global_transform = Transform3D.IDENTITY
	camera.environment = city.build(false,Stops.boarding_frontages())
	berths = Stops.build(docks)
	for berth in berths:
		boarding.stations.append(berth.station)
	camera.transform = Transform3D.IDENTITY
	var settings := get_node_or_null("/root/SettingsManager")
	if settings!=null and get_viewport()==get_tree().root:
		settings.set_root_scene_msaa(self,Viewport.MSAA_4X)
	Stops.Set.OPTICS.install(self, true, false, camera)
	var dimensions := art.hull_bounds.size
	body_width = dimensions.x
	var hull := BoxShape3D.new()
	# Keep the banking shell clear of both railings even at full steering angle.
	hull.size = Vector3(dimensions.z, dimensions.y+0.18,
		dimensions.x*cos(MAX_YAW)+dimensions.z*sin(MAX_YAW)+0.12)
	$Taxi/Hull.shape = hull
	lane_clearance = Route.LANE_EDGE-hull.size.z*.5
	_restart()

func _process(delta: float) -> void:
	harbor_time += delta
	city.present(loop_origin-taxi.position.x,harbor_time,render_origin)

func _physics_process(delta: float) -> void:
	var previous_speed := forward_speed
	if not boarding.exchange:
		_drive(delta)
	_sync_berths()
	stop_index = _closest_stop()
	hover_time += delta
	_pose_taxi()
	_follow_taxi(delta)
	_update_driver(delta, previous_speed)
	_update_dashboard()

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
	taxi.velocity = global_basis*Vector3(-forward_speed,0.0,(next_z-previous.z)/delta)
	taxi.move_and_slide()
	if not is_equal_approx(lane,desired_lane):
		lateral_speed = 0.0
	if taxi.position.x < -Route.LOOP_LENGTH:
		loop_origin += Route.LOOP_LENGTH
		# Keep the visual circuit fixed at ordinary lap joins, as in 1-8.
		render_origin = floorf(loop_origin/RECENTER_DISTANCE)*RECENTER_DISTANCE
		global_position.z = render_origin-loop_origin
		taxi.position.x += Route.LOOP_LENGTH
		camera_rig.position.x += Route.LOOP_LENGTH
		taxi.reset_physics_interpolation()
		camera_rig.reset_physics_interpolation()
		_sync_berths()
		boarding.refresh_waiting()

func _sync_berths() -> void:
	for berth in berths:
		var offset := berth.route_x(taxi.position.x)-berth.station.position.x
		if berth.district_anchor.position.x!=offset:
			berth.district_anchor.position.x = offset
			berth.district_anchor.reset_physics_interpolation()

static func _axis(x: float) -> float:
	return -Route.axis(-x,true)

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
	if not boarding.exchange:
		steering = Input.get_axis(&"move_right", &"move_left")
		pedals.x = Input.get_action_strength(&"move_down")
		pedals.y = Input.get_action_strength(&"move_up") * (1.0 - pedals.x)
	driver.present(camera, delta, steering, motion, pedals)

func _follow_taxi(delta: float) -> void:
	var berth := berths[stop_index]
	var x := taxi.position.x
	var distance := absf(x-berth.route_x(x))
	var side := taxi.position.z-_axis(x)
	var near_station := (1.0-smoothstep(1.5,10.3,distance))*(1.0-smoothstep(1.9,9.4,forward_speed))
	var lining_up := smoothstep(2.4,8.0,side*berth.side)
	var dock_view := near_station*lining_up
	var eye := Vector3(x+18.2,5.18,_axis(x+18.2)+6.0+clampf(side*.16,-1.8,1.36))
	var look := Vector3(x-12.9,-3.75,_axis(x-12.9)-2.55+side*.47)
	var dock_eye := Vector3(x+8.6,7.10,lerpf(_axis(x+8.6),dock_z(stop_index),.52))
	var dock_look := Vector3(x-.64,1.00,lerpf(dock_z(stop_index),berth.wall_z,.53))
	eye = eye.lerp(dock_eye,dock_view)
	look = look.lerp(dock_look,dock_view)
	var aim := Basis.looking_at(look-eye,Vector3.UP).get_rotation_quaternion()
	var blend := 1.0-exp(-8.6*delta) if delta>0.0 else 1.0
	camera_rig.position = camera_rig.position.lerp(eye,blend)
	camera_rig.quaternion = camera_rig.quaternion.slerp(aim,blend)

func _update_dashboard() -> void:
	var action := CONTROLS
	if boarding.exchange:
		action = "乘客上下车中"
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
	if event.keycode==KEY_F5:
		get_viewport().set_input_as_handled()
		_restart()
	elif event.keycode==KEY_T:
		get_viewport().set_input_as_handled()
		camera.environment = city.switch_time()
		underglow.visible = not city.daytime
	elif event.is_action_pressed(&"pickup_weapon") and not boarding.exchange and _can_board():
		get_viewport().set_input_as_handled()
		forward_speed = 0.0
		lateral_speed = 0.0
		taxi.velocity = Vector3.ZERO
		var berth := berths[stop_index]
		boarding.start_exchange(stop_index,taxi.position,body_width,berth.curb_z,berth.side)

func _restart() -> void:
	stop_index = 0
	loop_origin = 0.0
	render_origin = 0.0
	global_position.z = 0.0
	taxi.position = Vector3(berths[0].station.position.x,Stops.HOVER_Y,dock_z(0))
	_sync_berths()
	docks.reset_physics_interpolation()
	boarding.reset()
	taxi.velocity = Vector3.ZERO
	taxi.reset_physics_interpolation()
	forward_speed = 0.0
	lateral_speed = 0.0
	hover_time = 0.0
	harbor_time = 0.0
	_pose_taxi()
	_follow_taxi(0.0)
	camera_rig.reset_physics_interpolation()
	driver.reset_pose(camera)
	city.present(-taxi.position.x,harbor_time)
	_update_dashboard()

