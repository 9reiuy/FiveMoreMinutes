extends Node3D
## A quiet mix from inside the cab, with passing traffic tied to visible vehicles.

const HARBOR := preload("res://scripts/preview/prologue_harbor_city.gd")
const RAIL := preload("res://scripts/levels/chapter_01/air_chase/chase_guideways.gd")
const STREET_AMBIENCE := preload("res://scripts/levels/chapter_01/air_chase/chase_street_ambience.gd")
const EXHAUST := preload("res://scripts/levels/taxi_boost_exhaust.gd")
const RAIN := preload("res://sfx/prologue_taxi/windscreen_rain.res")
const LIFT := preload("res://sfx/chapter18/hover_lift.res")
const THRUST := preload("res://sfx/chapter18/hover_thrust.res")
const WIND := preload("res://sfx/chapter18/slipstream.res")
const TRAIN := preload("res://sfx/metro/metro_roll.wav")
const PASSES := [
	preload("res://sfx/chapter18/car_pass_a.res"),
	preload("res://sfx/chapter18/car_pass_b.res"),
]
const WATCH_RADIUS := 36.0
const METRO_RADIUS := 62.0
const PASS_PEAK_SECONDS := 0.66

class Traffic:
	var body: Node3D
	var previous_offset := Vector3.ZERO
	var tracked := false
	var heard := false

	func _init(craft: Node3D) -> void:
		body = craft

var _cab: Node3D
var _city: STREET_AMBIENCE
var _rain: AudioStreamPlayer3D
var _motor: AudioStreamPlayer3D
var _thrust: AudioStreamPlayer3D
var _wind: AudioStreamPlayer3D
var _roll: AudioStreamPlayer3D
var _pass: AudioStreamPlayer3D
var _trains: Array[RAIL.Run]
var _traffic: Array[Traffic]
var _passing: Node3D
var _pass_delay := 0.0
var _next_pass := 0
var _voice_duck := 0.0
var _last_speed := 0.0


func configure(cab: Node3D, art: Node3D, harbor: HARBOR) -> void:
	_cab = cab
	_city = STREET_AMBIENCE.new()
	_city.name = "DistantCity"
	add_child(_city)
	_rain = _cab_loop(art, "CabinRain", RAIN, Vector3(0.0, 0.42, 0.83), -12.0)
	_motor = _cab_loop(art, "HoverMotor", LIFT, Vector3(0.0, -0.44, -0.16), -34.0)
	_thrust = _cab_loop(art, "ThrustAir", THRUST, EXHAUST.DEFAULT_REAR_OUTLET, -56.0)
	_wind = _cab_loop(art, "Slipstream", WIND, Vector3(0.64, 0.27, 0.69), -54.0)
	_pass = _spatial(self, "PassingVehicle", 15.0, WATCH_RADIUS, 3300.0)
	_roll = _spatial(self, "MetroRoll", 22.0, METRO_RADIUS, 3100.0)
	var loop := TRAIN.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	_roll.stream = loop
	_trains = harbor._city.rail_services()
	for craft in harbor._fleet.background:
		_traffic.append(Traffic.new(craft.rig))
	for craft in harbor._upper.vehicles():
		_traffic.append(Traffic.new(craft))


func reset(speed: float) -> void:
	_pass.stop()
	_roll.stop()
	_passing = null
	_pass_delay = 0.0
	_next_pass = 0
	_voice_duck = 0.0
	_last_speed = speed
	for traffic in _traffic:
		traffic.tracked = false
		traffic.heard = false
	for player in [_rain, _motor, _thrust, _wind]:
		if not player.playing:
			player.play()


func stop() -> void:
	_city.stop()
	for player in [_rain, _motor, _thrust, _wind, _pass, _roll]:
		player.stop()
	_passing = null


func present(delta: float, speed: float, dialogue_active: bool, address: float, origin_at: float) -> void:
	if delta <= 0.0:
		return
	var mix := 1.0 - exp(-7.0 * delta)
	_voice_duck = lerpf(_voice_duck, 4.0 if dialogue_active else 0.0, mix)
	var pace := smoothstep(1.0, 29.0, speed)
	var acceleration := (speed - _last_speed) / delta
	var drive_load := maxf(pace, 0.72 * smoothstep(0.0, 12.0, acceleration))
	_last_speed = speed
	_city.present(address, origin_at, -29.0 - 2.0 * pace - _voice_duck)
	_rain.volume_db = -12.0 - _voice_duck
	_motor.volume_db = lerpf(_motor.volume_db, lerpf(-34.0, -23.5, pace) - _voice_duck, mix)
	_motor.pitch_scale = lerpf(_motor.pitch_scale, lerpf(0.93, 1.17, pace), mix)
	_thrust.volume_db = lerpf(_thrust.volume_db, lerpf(-57.0, -27.0, drive_load) - _voice_duck, mix)
	_thrust.pitch_scale = lerpf(_thrust.pitch_scale, lerpf(0.88, 1.22, drive_load), mix)
	_wind.volume_db = lerpf(_wind.volume_db, lerpf(-54.0, -26.0, pace) - _voice_duck, mix)
	_wind.pitch_scale = lerpf(0.96, 1.14, pace)
	var listener := _cab.global_position
	_mix_train(listener, delta)
	_mix_passes(listener, delta)


func _mix_train(listener: Vector3, delta: float) -> void:
	var closest: RAIL.Run
	var reach := METRO_RADIUS * METRO_RADIUS
	for service in _trains:
		var distance := service.train.global_position.distance_squared_to(listener)
		if distance < reach and service.train.is_visible_in_tree():
			reach = distance
			closest = service
	if closest == null:
		_roll.stop()
		_roll.volume_db = -70.0
		return
	_roll.global_position = closest.train.global_position + Vector3.UP * 0.55
	var rolling := smoothstep(0.10, 0.96, closest.speed_ratio)
	var outdoor_db := lerpf(-46.0, -22.0, closest.exposure)
	_roll.volume_db = move_toward(_roll.volume_db, lerpf(-64.0, outdoor_db, rolling) - _voice_duck, delta * 60.0)
	_roll.pitch_scale = lerpf(0.80, 1.08, closest.speed_ratio)
	_roll.attenuation_filter_cutoff_hz = lerpf(650.0, 3000.0, closest.exposure)
	if not _roll.playing:
		_roll.play()


func _mix_passes(listener: Vector3, delta: float) -> void:
	_pass_delay = maxf(_pass_delay - delta, 0.0)
	if _pass.playing and is_instance_valid(_passing):
		_pass.global_position = _passing.global_position
		_pass.volume_db = -23.0 - _voice_duck

	var closest: Traffic
	var approach_window := 16.0 * 16.0
	var approach_time := 0.0
	for traffic in _traffic:
		var offset := traffic.body.global_position - listener
		if not traffic.body.is_visible_in_tree() or offset.length_squared() > WATCH_RADIUS * WATCH_RADIUS:
			traffic.tracked = false
			traffic.heard = false
			continue
		var speed := (offset - traffic.previous_offset) / delta if traffic.tracked else Vector3.ZERO
		traffic.previous_offset = offset
		traffic.tracked = true
		if traffic.heard or _pass.playing or _pass_delay > 0.0:
			continue
		var sq_speed := speed.length_squared()
		if sq_speed < 25.0 or sq_speed > 85.0 * 85.0:
			continue
		var seconds := -offset.dot(speed) / sq_speed
		if seconds < 0.08 or seconds > 0.68:
			continue
		var separation := (offset + speed * seconds).length_squared()
		if separation < approach_window:
			approach_window = separation
			approach_time = seconds
			closest = traffic
	if closest == null:
		return
	closest.heard = true
	_passing = closest.body
	_pass.global_position = _passing.global_position
	_pass.stream = PASSES[_next_pass]
	_pass.pitch_scale = 0.96 if _next_pass == 0 else 1.04
	_pass.volume_db = -23.0 - _voice_duck
	_pass.play(maxf(0.0, PASS_PEAK_SECONDS - approach_time * _pass.pitch_scale))
	_next_pass = (_next_pass + 1) % PASSES.size()
	_pass_delay = 0.85


func _cab_loop(art: Node3D, title: String, stream: AudioStream, at: Vector3, db: float) -> AudioStreamPlayer3D:
	var voice := _spatial(art, title, 5.2, 22.0, 6100.0)
	voice.position = at
	voice.max_db = 0.0
	voice.stream = stream
	voice.volume_db = db
	return voice


func _spatial(parent: Node3D, title: String, unit: float, reach: float, cutoff: float) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.name = title
	voice.bus = &"Environment"
	voice.unit_size = unit
	voice.max_distance = reach
	voice.attenuation_filter_cutoff_hz = cutoff
	voice.volume_db = -70.0
	parent.add_child(voice)
	return voice
