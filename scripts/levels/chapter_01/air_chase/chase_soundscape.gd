extends Node3D
## Scene-owned sound for the three layers of traffic around the chase camera.

const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const FLEET := preload("res://scripts/levels/chapter_01/air_chase/chase_fleet.gd")
const RAIL := preload("res://scripts/levels/chapter_01/air_chase/chase_guideways.gd")
const UPPER := preload("res://scripts/levels/chapter_01/air_chase/chase_upper_traffic.gd")
const STREET_AMBIENCE := preload("res://scripts/levels/chapter_01/air_chase/chase_street_ambience.gd")
const CROWD := preload("res://sfx/chapter18/market.res")
const WIND := preload("res://sfx/chapter18/slipstream.res")
const HOVER_LIFT := preload("res://sfx/chapter18/hover_lift.res")
const HOVER_THRUST := preload("res://sfx/chapter18/hover_thrust.res")
const CONTACTS := preload("res://scripts/audio/contact_audio.gd")
const CARGO := preload("res://scripts/levels/chapter_01/rescue_taxi_cargo.gd")
const TAXI_AUDIO := preload("res://scripts/audio/hover_taxi_audio.gd")
const TRAIN := preload("res://sfx/metro/metro_roll.wav")
const PASS_CLIPS := [
	preload("res://sfx/chapter18/car_pass_a.res"),
	preload("res://sfx/chapter18/car_pass_b.res"),
]
const PASS_PEAK := 0.66
const WATCH_RADIUS := 47.0
const PASS_RADIUS := 38.0
const APPROACH_RADIUS := 27.0
const PASS_SPACING := 0.45
const TRAIN_DISTANCE := 83.0
const HOVER_DB := -26.0
const HOVER_PITCH := 0.93
const THRUST_IDLE_DB := -56.0
const THRUST_IDLE_PITCH := 0.88


class Vehicle:
	var body: Node3D
	var heavy: bool
	var previous_offset := Vector3.ZERO
	var relative_velocity := Vector3.ZERO
	var tracked := false
	var heard := false

	func _init(node: Node3D, is_heavy: bool) -> void:
		body = node
		heavy = is_heavy


class PassVoice:
	var player: AudioStreamPlayer3D
	var vehicle: Vehicle


var _camera: Camera3D
var _street: STREET_AMBIENCE
var _wind: AudioStreamPlayer3D
var _motor: AudioStreamPlayer3D
var _thrust: AudioStreamPlayer3D
var _boost_burst: AudioStreamPlayer3D
var _counter_jet: AudioStreamPlayer3D
var _lid: AudioStreamPlayer3D
var _case_stop: AudioStreamPlayer3D
var _braking := false
var _brake_ready := 0.0
var _lid_raised := false
var _case_origin := 0.0
var _last_case_time := -1.0
var _pursuit: AudioStreamPlayer3D
var _thrust_load := 0.0
var _markets: Array[AudioStreamPlayer3D] = []
var _rail_services: Array[RAIL.Run] = []
var _rail_voices: Array[AudioStreamPlayer3D] = []
var _vehicles: Array[Vehicle] = []
var _passes: Array[PassVoice] = []
var _market_height: float
var _pass_delay := 0.0
var _next_clip := 0


func configure(camera: Camera3D, cab: Node3D, rear_outlet: Vector3, fleet: FLEET, upper: UPPER,
		services: Array[RAIL.Run], market_height: float) -> void:
	_camera = camera
	_market_height = market_height
	_street = STREET_AMBIENCE.new()
	_street.name = "StreetNoise"
	add_child(_street)

	_wind = _cab_loop(cab, "Slipstream", WIND, Vector3(0.59, 0.78, 0.90), -58.0)
	_motor = _cab_loop(cab, "HoverMotor", HOVER_LIFT, Vector3(0.0, 0.22, -0.16), HOVER_DB)
	_thrust = _cab_loop(cab, "TaxiThrust", HOVER_THRUST, rear_outlet, THRUST_IDLE_DB)
	# The chase listener rides 35 m behind the taxi, further back under boost.
	_boost_burst = TAXI_AUDIO.mount(cab, &"TaxiBoostBurst", TAXI_AUDIO.BURST, rear_outlet, -11.5, 110.0, 64.0)
	_counter_jet = TAXI_AUDIO.mount(cab, &"CounterJet", CONTACTS.COUNTER_JET, TAXI_AUDIO.FRONT, -17.5, 110.0, 64.0)
	# The first patrol is the lead pursuer, also used by the chase proximity indicator.
	if not fleet.patrols.is_empty():
		_pursuit = TAXI_AUDIO.mount(fleet.patrols[0].rig, &"PursuitThrust", HOVER_THRUST,
			TAXI_AUDIO.REAR, -24.0, 94.0, 48.0)
		_pursuit.panning_strength = 1.65
		_pursuit.pitch_scale = 1.12

	for i in 2:
		var market := _spatial_voice(self, "MarketBank%d" % i, 24.0, 72.0)
		market.stream = CROWD
		_markets.append(market)

	var train_loop := TRAIN.duplicate() as AudioStreamWAV
	train_loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	train_loop.loop_end = roundi(train_loop.get_length() * train_loop.mix_rate)
	_rail_services = services
	for service in _rail_services:
		var roll := _spatial_voice(service.train, "TrainRoll", 27.0, TRAIN_DISTANCE)
		roll.stream = train_loop
		roll.position.y = 0.55
		_rail_voices.append(roll)

	for craft in fleet.traffic:
		_vehicles.append(Vehicle.new(craft.rig, craft.hull.mesh == FLEET.MODELS[FLEET.SHUTTLE_MODEL]))
	for craft in fleet.background:
		_vehicles.append(Vehicle.new(craft.rig, craft.hull.mesh == FLEET.MODELS[FLEET.SHUTTLE_MODEL]))
	for craft in fleet.patrols:
		_vehicles.append(Vehicle.new(craft.rig, false))
	if upper != null:
		for body in upper.vehicles():
			_vehicles.append(Vehicle.new(body, true))
	for i in 3:
		var pass_voice := PassVoice.new()
		pass_voice.player = _spatial_voice(self, "VehiclePass%d" % i, 15.0, WATCH_RADIUS)
		pass_voice.player.attenuation_filter_cutoff_hz = 4200.0
		_passes.append(pass_voice)


func present(delta: float, origin_at: float, started: bool, run: ROUTE, throttle: float) -> void:
	var listener := _camera.global_position
	var camera_address := origin_at - _camera.position.z
	var momentum := smoothstep(7.0, ROUTE.BOOST_SPEED, run.speed)
	var moving := started and run.outcome != ROUTE.Outcome.CAUGHT
	var duck := 4.0 * smoothstep(0.20, 0.94, run.impact_time)
	_street.present(camera_address, origin_at, -19.0 - 3.0 * momentum * float(moving) - duck)
	var wind_db := lerpf(-44.0, -17.0, momentum) + (2.0 if run.boosting else 0.0)
	if not moving:
		wind_db = -58.0
	_wind.volume_db = lerpf(_wind.volume_db, wind_db - duck, 1.0 - exp(-delta * 7.0))
	_wind.pitch_scale = lerpf(0.96, 1.13, momentum)
	var speed := inverse_lerp(7.0, ROUTE.BOOST_SPEED, run.speed) if moving else 0.0
	var load := clampf(0.53 * speed + 0.26 * throttle + (0.52 if run.boosting else 0.0), 0.0, 1.0)
	_mix_propulsion(delta, speed, load if moving else 0.0, duck)

	if _pursuit != null:
		var proximity := 1.0 - smoothstep(5.0, 19.0, run.nearest_pursuer()) if moving else 0.0
		if proximity > 0.0 and not _pursuit.playing:
			_pursuit.play()
		_pursuit.volume_db = move_toward(_pursuit.volume_db, lerpf(-64.0, -24.0, proximity) - duck, 75.0 * delta)
		if proximity <= 0.0 and _pursuit.volume_db <= -63.0:
			_pursuit.stop()
	_mix_market(camera_address, origin_at, duck)
	_mix_trains(listener, delta, duck)
	if delta > 0.0:
		_mix_passes(listener, delta, duck)


func attach_cargo(cargo: CARGO.Tailgate) -> void:
	_lid = TAXI_AUDIO.mount(cargo.lid_anchor(), &"TailgateStop", CONTACTS.LID, Vector3.ZERO, -18.5, 100.0, 60.0)
	_case_stop = TAXI_AUDIO.mount(cargo.case_anchor(), &"CaseStop", CONTACTS.CASE_STOP, Vector3.ZERO, -20.0, 100.0, 60.0)


func update_brake(pressure: float, before: float, run: ROUTE) -> void:
	if pressure < .18:
		_braking = false
	elif not _braking and pressure >= .55:
		_braking = true
		if before >= 14.0 and run.speed < before and run.impact_time <= 0.0 and run.elapsed >= _brake_ready \
				and run.outcome == ROUTE.Outcome.RUNNING:
			_counter_jet.play()
			_brake_ready = run.elapsed + .65


func update_cargo(lift: float, slide: float, time: float) -> void:
	# Only the first return from a full lift clicks. The two smaller rebounds stay quiet.
	if lift >= .46:
		_lid_raised = true
	elif _lid_raised and lift <= .065:
		_lid_raised = false
		_lid.play()
	if absf(slide) >= .999 and absf(slide - _case_origin) > .55:
		_case_origin = slide
		if time - _last_case_time >= .35:
			_case_stop.play()
			_last_case_time = time


func _stop_contacts() -> void:
	_counter_jet.stop()
	if _lid != null:
		_lid.stop()
		_case_stop.stop()
	_braking = false
	_brake_ready = 0.0
	_lid_raised = false
	_case_origin = 0.0
	_last_case_time = -1.0


func play_boost_burst() -> void:
	_boost_burst.play()


func reset() -> void:
	_stop_contacts()
	_boost_burst.stop()
	if _pursuit != null:
		_pursuit.stop()
		_pursuit.volume_db = -64.0
	for voice in _passes:
		voice.player.stop()
		voice.vehicle = null
	for vehicle in _vehicles:
		vehicle.tracked = false
		vehicle.heard = false
	for voice in _rail_voices:
		voice.stop()
		voice.volume_db = -65.0
	_wind.volume_db = -58.0
	_thrust_load = 0.0
	_motor.volume_db = HOVER_DB
	_motor.pitch_scale = HOVER_PITCH
	_thrust.volume_db = THRUST_IDLE_DB
	_thrust.pitch_scale = THRUST_IDLE_PITCH
	for voice in [_wind, _motor, _thrust]:
		if not voice.playing:
			voice.play()
	for i in _markets.size():
		if not _markets[i].playing:
			_markets[i].play(9.7 * i)
	_pass_delay = 0.0
	_next_clip = 0


func stop() -> void:
	_street.stop()
	_stop_contacts()
	_boost_burst.stop()
	if _pursuit != null:
		_pursuit.stop()
		_pursuit.volume_db = -64.0
	for voice in [_wind, _motor, _thrust]:
		voice.stop()
	for voice in _markets:
		voice.stop()
	for voice in _rail_voices:
		voice.stop()
	for voice in _passes:
		voice.player.stop()


func _mix_propulsion(delta: float, speed: float, load: float, duck: float) -> void:
	var response := 10.0 if load > _thrust_load else 5.0
	_thrust_load = lerpf(_thrust_load, load, 1.0 - exp(-delta * response))
	var blend := 1.0 - exp(-delta * 8.0)
	var pitch := HOVER_PITCH + 0.18 * speed + 0.07 * _thrust_load
	_motor.pitch_scale = lerpf(_motor.pitch_scale, pitch, blend)
	_motor.volume_db = lerpf(_motor.volume_db, lerpf(HOVER_DB, -15.5, speed) - 0.5 * duck, blend)
	_thrust.pitch_scale = lerpf(THRUST_IDLE_PITCH, 1.29, _thrust_load)
	_thrust.volume_db = lerpf(THRUST_IDLE_DB, -17.0, smoothstep(0.05, 0.90, _thrust_load)) - duck


func _mix_market(camera_address: float, origin_at: float, duck: float) -> void:
	var level := -8.0
	for i in _markets.size():
		var offset := 0.25 + 0.5 * float(i)
		var address := (roundf(camera_address / ROUTE.SECTOR_LENGTH - offset) + offset) * ROUTE.SECTOR_LENGTH
		var bank := -1.0 if i == 0 else 1.0
		var voice := _markets[i]
		voice.position = Vector3(ROUTE.market_axis(address) + 15.6 * bank,
			_market_height + 1.3, origin_at - address)
		# Fade below the street bed before moving to the adjacent section.
		var proximity := 1.0 - smoothstep(6.0, ROUTE.SECTOR_LENGTH * 0.5, absf(address - camera_address))
		voice.volume_db = level + linear_to_db(maxf(0.002, proximity)) - duck


func _mix_trains(listener: Vector3, delta: float, duck: float) -> void:
	for i in _rail_services.size():
		var service := _rail_services[i]
		var voice := _rail_voices[i]
		var distance := listener.distance_to(voice.global_position)
		if distance > TRAIN_DISTANCE:
			if voice.playing:
				voice.stop()
			voice.volume_db = -65.0
			continue
		if not voice.playing:
			voice.play()
		var rolling := smoothstep(0.12, 0.95, service.speed_ratio)
		var rail_db := lerpf(-30.0, -11.0, service.exposure)
		var target_db := lerpf(-65.0, rail_db, rolling) - duck
		target_db -= 20.0 * smoothstep(60.0, TRAIN_DISTANCE, distance)
		voice.volume_db = move_toward(voice.volume_db, target_db, delta * 85.0)
		voice.pitch_scale = lerpf(0.80, 1.08, service.speed_ratio)
		voice.attenuation_filter_cutoff_hz = lerpf(580.0, 4000.0, service.exposure)


func _mix_passes(listener: Vector3, delta: float, duck: float) -> void:
	_pass_delay = maxf(0.0, _pass_delay - delta)
	var available: PassVoice
	for voice in _passes:
		if not voice.player.playing:
			voice.vehicle = null
			available = voice
		elif voice.vehicle.body.is_visible_in_tree():
			voice.player.global_position = voice.vehicle.body.global_position
			voice.player.volume_db = _pass_level(voice.vehicle) - duck
		else:
			# The tail can finish behind the camera after the hull is culled.
			voice.player.volume_db = move_toward(voice.player.volume_db, -70.0, delta * 140.0)
			if voice.player.volume_db <= -68.0:
				voice.player.stop()

	var nearest: Vehicle
	var closest_time := 0.0
	var nearest_score := INF
	for vehicle in _vehicles:
		if not vehicle.body.is_visible_in_tree():
			vehicle.tracked = false
			vehicle.heard = false
			continue
		var at := vehicle.body.global_position
		var offset := at - listener
		var distance_sq := offset.length_squared()
		if distance_sq > WATCH_RADIUS * WATCH_RADIUS:
			vehicle.tracked = false
			vehicle.heard = false
			continue
		var frame_velocity := (offset - vehicle.previous_offset) / delta
		vehicle.relative_velocity = vehicle.relative_velocity.lerp(frame_velocity, minf(delta * 22.0, 1.0)) \
			if vehicle.tracked else Vector3.ZERO
		vehicle.previous_offset = offset
		vehicle.tracked = true
		if vehicle.heard or available == null or _pass_delay > 0.0:
			continue
		var velocity := vehicle.relative_velocity
		var speed_sq := velocity.length_squared()
		if distance_sq > PASS_RADIUS * PASS_RADIUS or speed_sq < 36.0 or speed_sq > 85.0 * 85.0:
			continue
		var seconds := -offset.dot(velocity) / speed_sq
		if seconds < 0.08 or seconds > 0.82:
			continue
		var closest := (offset + velocity * seconds).length_squared()
		if closest > APPROACH_RADIUS * APPROACH_RADIUS or not _camera.is_position_in_frustum(at):
			continue
		var score := closest + 0.15 * distance_sq
		if score < nearest_score:
			nearest = vehicle
			closest_time = seconds
			nearest_score = score

	if nearest != null:
		_play_pass(available, nearest, closest_time, duck)


func _play_pass(voice: PassVoice, vehicle: Vehicle, closest_time: float, duck: float) -> void:
	vehicle.heard = true
	voice.vehicle = vehicle
	voice.player.global_position = vehicle.body.global_position
	voice.player.stream = PASS_CLIPS[_next_clip]
	var variation := 0.96 if _next_clip == 0 else 1.03
	voice.player.pitch_scale = variation * (0.77 if vehicle.heavy else 1.0)
	voice.player.volume_db = _pass_level(vehicle) - duck
	voice.player.play(maxf(0.0, PASS_PEAK - closest_time * voice.player.pitch_scale))
	_next_clip = (_next_clip + 1) % PASS_CLIPS.size()
	_pass_delay = PASS_SPACING


static func _pass_level(vehicle: Vehicle) -> float:
	return -12.5 if vehicle.heavy else -14.0


static func _cab_loop(cab: Node3D, title: String, stream: AudioStream, at: Vector3, db: float) -> AudioStreamPlayer3D:
	var voice := _spatial_voice(cab, title, 36.0, 90.0)
	voice.position = at
	voice.attenuation_filter_cutoff_hz = 6800.0
	voice.stream = stream
	voice.volume_db = db
	return voice


static func _spatial_voice(parent: Node3D, title: String, unit: float, reach: float) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.name = title
	voice.bus = &"Environment"
	voice.unit_size = unit
	voice.max_distance = reach
	voice.max_db = 0.0
	voice.volume_db = -65.0
	voice.panning_strength = 1.0
	parent.add_child(voice)
	return voice
