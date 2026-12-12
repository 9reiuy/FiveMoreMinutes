extends RefCounted
## The diner owns this sequence and its clock, so pausing or leaving the room also stops it.

const Taxi := preload("res://scripts/preview/rooftop_diner/diner_departure_taxi.gd")
const BoardingActor := preload("res://scripts/preview/rooftop_diner/diner_boarding_actor.gd")
const SFX := preload("res://scripts/audio/sfx_manager.gd")
const MOTOR := preload("res://sfx/chapter18/hover_lift.res")
const MECHANICS := preload("res://scripts/audio/mechanical_audio.gd")
const AIR_OPEN := preload("res://sfx/metro/door_air_open.wav")
const AIR_CLOSE := preload("res://sfx/metro/door_air_close.wav")
const OPEN_SECONDS := 0.50
const BOARD_SECONDS := 1.02
const CLOSE_SECONDS := 0.58
const FLIGHT_SECONDS := 2.75

enum Phase { APPROACH, OPEN, BOARD, CLOSE, TAKEOFF, FINISHED }

var phase := Phase.APPROACH
var elapsed := 0.0
var _taxi: Taxi
var _performer := BoardingActor.new()
var _camera: Camera3D
var _motor: AudioStreamPlayer3D
var _door_air: AudioStreamPlayer3D
var _sill_step: AudioStreamPlayer3D
var _parked: Transform3D
var _initial_camera: Transform3D
var _initial_fov: float
var _route := Curve3D.new()
var _route_length: float
var _approach_seconds: float
var _stand: Vector3
var _face_door: Vector3


func begin(room: Node3D, taxi: Taxi) -> void:
	_taxi = taxi
	_taxi.begin_departure()
	_parked = taxi.global_transform
	_stand = taxi.driver_stand_world()
	_face_door = taxi.driver_seat_world() - _stand
	_face_door.y = 0.0
	_face_door = _face_door.normalized()
	_camera = room.camera
	_initial_camera = _camera.global_transform.orthonormalized()
	_initial_fov = _camera.fov
	room.focus_profile.dof_blur_near_enabled = false
	_make_route(taxi.to_local(room.player.global_position), taxi.to_local(_stand))
	_performer.setup(room, taxi)
	_motor = AudioStreamPlayer3D.new()
	_motor.name = "DepartureLiftMotor"
	_motor.stream = MOTOR
	_motor.bus = &"Environment"
	_motor.unit_size = 2.0
	_motor.max_distance = 38.0
	_motor.volume_db = -34.0
	_motor.max_db = -24.0
	taxi.add_child(_motor)
	# The rooftop can hide the source model while showing its proxy.
	# The car owns its door audio just like its takeoff motor.
	var sill := taxi.to_local(taxi.driver_sill_world())
	_door_air = MECHANICS.voice(taxi, &"DriverDoorAir", AIR_OPEN, sill, -18.5, 19.0)
	_sill_step = MECHANICS.voice(taxi, &"SillStep", SFX.STREAMS[&"taxi_boarding"], sill, -18.5, 19.0, &"Characters")


func _make_route(start: Vector3, stand: Vector3) -> void:
	_approach_seconds = 0.75
	if start.distance_squared_to(stand) < 0.00000025:
		_route.add_point(stand)
		return
	var points: Array[Vector3] = [start]
	var hull := _taxi.hull_bounds
	var nose := hull.end.z + 0.42
	var far_side := hull.position.x - 0.35
	if start.x >= hull.end.x:
		if start.x < hull.end.x + 0.31:
			# At a bumper corner, step out from the bodywork before turning along it.
			points.append(Vector3(stand.x, stand.y, start.z))
	elif start.z <= hull.position.z - 0.28:
		points.append(Vector3(stand.x, stand.y, start.z))
	else:
		# The pedestrian aisle between the two cars is wide enough to clear the bonnet.
		var aisle_x := start.x
		if start.z < hull.end.z:
			aisle_x = minf(start.x, far_side)
			if start.z < hull.position.z:
				points.append(Vector3(aisle_x, stand.y, start.z))
		if start.z < nose:
			points.append(Vector3(aisle_x, stand.y, nose))
		points.append(Vector3(stand.x, stand.y, nose))
	points.append(stand)
	for i in range(points.size() - 1, 0, -1):
		if points[i].distance_squared_to(points[i - 1]) < 0.000001:
			points.remove_at(i)
	_route.bake_interval = 0.045
	_route.add_point(start)
	for i in range(1, points.size() - 1):
		var corner := points[i]
		var incoming := corner - points[i - 1]
		var outgoing := points[i + 1] - corner
		var radius := minf(0.12, 0.24 * minf(incoming.length(), outgoing.length()))
		if radius < 0.004:
			continue
		incoming = incoming.normalized() * radius
		outgoing = outgoing.normalized() * radius
		_route.add_point(corner - incoming, Vector3.ZERO, incoming * 0.55)
		_route.add_point(corner + outgoing, -outgoing * 0.55, Vector3.ZERO)
	_route.add_point(stand)
	_route_length = _route.get_baked_length()
	_approach_seconds = maxf(_approach_seconds, _route_length / 2.5 + 0.15)


## Returns true exactly once, after the cab has cleared the berth.
func advance(delta: float) -> bool:
	if phase == Phase.FINISHED:
		return false
	var before := elapsed
	elapsed += delta
	var board_at := _approach_seconds + OPEN_SECONDS
	var close_at := board_at + BOARD_SECONDS
	var fly_at := close_at + CLOSE_SECONDS
	var flight := clampf((elapsed - fly_at) / FLIGHT_SECONDS, 0.0, 1.0)
	if elapsed >= fly_at:
		_taxi.set_takeoff(flight)
	_frame_camera(close_at, fly_at)

	if before < _approach_seconds and elapsed >= _approach_seconds:
		_door_air.pitch_scale = 1.09
		_door_air.play()
	if before < close_at + .06 and elapsed >= close_at + .06:
		_door_air.stream = AIR_CLOSE
		_door_air.volume_db = -20.0
		_door_air.pitch_scale = 1.24
		_door_air.play()

	if elapsed < _approach_seconds:
		if _route_length == 0.0:
			_performer.walk_to(_stand, _face_door, delta)
			return false
		var distance := _route_length * smoothstep(0.0, _approach_seconds, elapsed)
		var feet := _parked * _route.sample_baked(distance)
		var tangent := _route.sample_baked(minf(_route_length, distance + 0.07)) - _route.sample_baked(maxf(0.0, distance - 0.07))
		tangent.y = 0.0
		var facing := (_parked.basis * tangent).normalized() if tangent.length_squared() > 0.00001 else _face_door
		_performer.walk_to(feet, facing, delta)
	elif elapsed < board_at:
		phase = Phase.OPEN
		_taxi.set_driver_door(smoothstep(_approach_seconds, board_at, elapsed))
		_performer.walk_to(_stand, _face_door, delta)
	elif elapsed < close_at:
		phase = Phase.BOARD
		_taxi.set_driver_door(1.0)
		var step_sound_at := board_at + BOARD_SECONDS * 0.36
		if before < step_sound_at and elapsed >= step_sound_at:
			_sill_step.play()
			var manager := _taxi.get_node_or_null("/root/SFXManager")
			if manager != null:
				manager.emit_signal(&"sfx_played", &"taxi_boarding")
		_performer.board((elapsed - board_at) / BOARD_SECONDS, _stand, delta)
	elif elapsed < fly_at:
		phase = Phase.CLOSE
		_taxi.set_driver_door(1.0 - smoothstep(close_at + 0.06, fly_at, elapsed))
		_performer.ride(delta)
	else:
		phase = Phase.TAKEOFF
		_taxi.set_driver_door(0.0)
		_performer.ride(delta, smoothstep(0.05, 0.78, flight))
		if before < fly_at:
			_motor.play()
		_motor.volume_db = -34.0 + 14.0 * smoothstep(0.0, 0.28, flight) - 11.0 * smoothstep(0.64, 1.0, flight)
		_motor.pitch_scale = lerpf(0.90, 1.16, smoothstep(0.03, 0.82, flight))
		if flight >= 1.0:
			phase = Phase.FINISHED
			_motor.stop()
			return true
	return false


func _frame_camera(close_at: float, fly_at: float) -> void:
	var enter := smoothstep(0.0, minf(_approach_seconds + 0.10, 1.05), elapsed)
	var widen := smoothstep(close_at + 0.12, fly_at + 1.46, elapsed)
	var travel := _taxi.global_position - _parked.origin
	# Shoot past the end of the handrail so the step over the sill is visible.
	var eye := _parked * Vector3(2.47, 2.75, 4.55)
	var wide_eye := _parked * Vector3(4.80, 3.90, -1.10) + travel * 0.12
	eye = eye.lerp(wide_eye, widen)
	var target := _parked * Vector3(0.52, 0.05, 0.00)
	target = target.lerp(_parked.origin + Vector3.UP * 0.12 + travel * 0.96, widen)
	var direction := Basis.looking_at(target - eye, Vector3.UP)
	_camera.global_transform = Transform3D(_initial_camera.basis.slerp(direction, enter), _initial_camera.origin.lerp(eye, enter))
	_camera.fov = lerpf(_initial_fov, lerpf(36.0, 44.0, widen), enter)
