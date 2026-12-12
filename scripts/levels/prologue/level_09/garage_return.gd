extends Node3D
## Direct entry into B2 underground garage with the 3rd passenger already riding from 0-8:
## - Formal 0-2 top-down gameplay camera angle (with smooth zoom & speaker/P2 tracking).
## - Synchronized rolling shutter opening + high-impact Akira 90-deg drift-park
##   (over-rotation whip, lateral slide, billowing concrete dust, skid & red tail-light ribbons,
##   sparks, side brake vents, brake screech, camera shake & FOV kick); shutter stays open.
## - Smooth animated co-pilot disembark (seat -> sill -> floor) while cab hovers.

signal story_completed

const Ambience := preload("res://scripts/audio/level_ambience.gd")
const Garage := preload("res://scripts/levels/prologue/level_09/garage_return_set.gd")
const Cab := preload("res://scripts/levels/prologue/level_09/garage_return_cab.gd")
const SheetActor := preload("res://scripts/story/sheet_actor_3d.gd")
const DriftFX := preload("res://scripts/levels/prologue/level_09/garage_drift_fx.gd")
const CameraImpulse := preload("res://scripts/story/story_camera_impulse.gd")

const DOOR_OPEN := preload("res://sfx/metro/door_air_open.wav")
const DOOR_CLOSE := preload("res://sfx/metro/door_air_close.wav")
const TAXI_AUDIO := preload("res://scripts/audio/hover_taxi_audio.gd")

const FADE_IN := 0.32
const GAIT := preload("res://scripts/story/pixel_actor_gait.gd")

# Exact formal 0-2 ParkingGarageWorld top-down camera offset & FOV (0.8 * (0, 19.5, 11.25), -60 deg pitch).
const FORMAL_CAM_OFFSET := Vector3(0.0, 15.6, 9.0)
const FORMAL_BASE_FOV := 35.0

const GARAGE_ENTRY := Vector3(7.0, 0.0, -5.6)
const GARAGE_STOP := Vector3(7.0, 0.0, 6.75)
const PARKED_YAW := deg_to_rad(102.0) # Natural cocked drift stop (~12 deg past 90), left door angled toward shutter.
const SERVICE_WALK := Vector3(5.35, 0.012, 10.45)

@export var story_mode := false

@onready var _garage: Garage = $Garage
@onready var _cab: Cab = $Cab
@onready var _camera: Camera3D = $Camera
@onready var _listener: AudioListener3D = $GarageListener
@onready var _fade: ColorRect = $Screen/Fade
@onready var _replay: Label = $Screen/Replay
@onready var _door_voice: AudioStreamPlayer3D = $Cab/DoorVoice
@onready var _hover_voice: AudioStreamPlayer3D = $Cab/HoverVoice
@onready var _shutter_voice: AudioStreamPlayer3D = $Garage/ShutterVoice

var drift_fx: DriftFX

var _timeline: Tween
var _ambience := Ambience.new()
var _drift_sfx_player: AudioStreamPlayer3D
var _brake_sfx_player: AudioStreamPlayer3D
var _entry_shake := CameraImpulse.new(Vector2(94.0, 78.0), Vector3.RIGHT, Vector3.BACK)
var _elapsed := 0.0
var _drive := 0.0
var _inside := false
var _finished := false

var _entry_drift_active := false
var _entry_drift_elapsed := 0.0
var _entry_drift_duration := 1.85
var _entry_prev_pos := GARAGE_ENTRY
var _entry_snap_triggered := false

var _cam_focus := Vector3(7.0, 0.0, 2.2)
var _cam_target_focus := Vector3(7.0, 0.0, 2.2)
var _cam_fov := FORMAL_BASE_FOV
var _cam_target_fov := FORMAL_BASE_FOV
var _cam_follow_speed := 5.2
var _cam_zoom_speed := 3.8
var _cam_shake_offset := Vector3.ZERO


var _employee_steps := preload("res://scripts/levels/prologue/level_09/garage_footfalls.gd").new()


func _ready() -> void:
	_employee_steps.name = "GarageEmployeeSteps"
	_employee_steps.step_volume_db = -22.0
	add_child(_employee_steps)
	get_window().title = "序章 · 0-9 返回车库"
	$Pickup.hide()
	add_child(_ambience)
	get_viewport().audio_listener_enable_3d = true
	_listener.make_current()
	_drift_sfx_player = TAXI_AUDIO.mount(_cab, &"EntryJet", TAXI_AUDIO.BURST, TAXI_AUDIO.REAR, -12.0)
	_brake_sfx_player = TAXI_AUDIO.brake(_cab, &"EntryReverseJet")

	drift_fx = DriftFX.new()
	drift_fx.name = "GarageDriftFX"
	_garage.add_child(drift_fx)
	drift_fx.setup(_cab.art)

	var settings := get_node_or_null("/root/SettingsManager")
	if settings != null and get_viewport() == get_tree().root:
		settings.set_root_scene_msaa(self, Viewport.MSAA_4X)
	_restart()


func _process(delta: float) -> void:
	_elapsed += delta
	_entry_shake.advance(delta)
	if _entry_drift_active:
		_step_entry_drift(delta)
	_update_formal_camera(delta)
	_cab.present(_camera, delta, _drive)
	_hover_voice.volume_db = lerpf(-32.0, -19.5, _drive)
	_hover_voice.pitch_scale = lerpf(0.92, 1.18, _drive)


func set_camera_target(focus: Vector3, fov: float, follow_speed: float = 5.0, zoom_speed: float = 3.6) -> void:
	_cam_target_focus = focus
	_cam_target_fov = clampf(fov, 18.0, 44.0)
	_cam_follow_speed = follow_speed
	_cam_zoom_speed = zoom_speed


func set_camera_shake_offset(offset: Vector3) -> void:
	_cam_shake_offset = offset


func set_drive_intensity(val: float) -> void:
	_drive = clampf(val, 0.0, 1.0)


func get_shutter_fraction() -> float:
	return float(_garage.get("_shutter_fraction"))


func get_formal_camera_fov() -> float:
	return _camera.fov if is_instance_valid(_camera) else FORMAL_BASE_FOV


func _restart() -> void:
	if _timeline != null and _timeline.is_valid():
		_timeline.kill()
	if _emp_walk_tween != null and _emp_walk_tween.is_valid():
		_emp_walk_tween.kill()
	_finished = false
	_elapsed = 0.0
	_drive = 0.0
	_entry_drift_active = false
	_entry_drift_elapsed = 0.0
	_entry_snap_triggered = false
	_entry_prev_pos = GARAGE_ENTRY
	_entry_shake.clear()
	_cam_shake_offset = Vector3.ZERO
	_garage.set_shutter_fraction(0.0)
	if is_instance_valid(drift_fx):
		drift_fx.reset()
	_ambience.stop_immediately()
	_employee_steps.reset()
	_shutter_voice.stop()
	_door_voice.stop()
	_drift_sfx_player.stop()
	_brake_sfx_player.stop()
	_hover_voice.stop()
	_hover_voice.play()
	_replay.hide()
	_fade.color.a = 1.0
	_enter_garage()
	_cab.reset(_camera)
	_cab.rotation = Vector3.ZERO
	_cab.set_employee_seated(true, true)
	_cab.present(_camera, 0.0, 0.0)
	var director := get_node_or_null("GarageStoryDirector")
	if director == null:
		director = preload("res://scripts/levels/prologue/level_09/garage_story_director.gd").new()
		director.name = "GarageStoryDirector"
		add_child(director)
		director.setup(self, _cab, _camera)
		director.drama_finished.connect(_complete)
	else:
		director.reset_director()

	var employee: SheetActor = _cab.employee

	_timeline = create_tween()
	_stage_garage(employee)
	_timeline.tween_callback(director.begin_garage_drama.bind(employee))


func _stage_garage(employee: SheetActor) -> void:
	# 1. Fade in while rolling shutter lifts AND cab simultaneously charges in for Akira 90-deg drift-park.
	# Shutter stays OPEN (never drops back down) so P2 can drift back out at the end.
	_timeline.tween_property(_fade, "color:a", 0.0, FADE_IN)
	_timeline.parallel().tween_callback(_shutter_voice.play).set_delay(0.04)
	_timeline.parallel().tween_method(_garage.set_shutter_fraction, 0.0, 1.0, 0.78).set_delay(0.04)
	_timeline.parallel().tween_callback(_begin_entry_drift).set_delay(0.08)
	_timeline.tween_interval(_entry_drift_duration + 0.14)

	# 2. Brief hover-settle beat, then open passenger (South-facing) gullwing.
	_timeline.tween_callback(_play_cab_door.bind(DOOR_OPEN))
	_timeline.tween_method(_cab.set_passenger_door, 0.0, 1.0, 0.44).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# 3. Animated co-pilot disembark: seat -> sill -> step down onto concrete floor (zero teleport!).
	_timeline.tween_callback(_begin_employee_disembark)
	_timeline.tween_method(_tween_employee_seat_to_sill, 0.0, 1.0, RISE_TO_SILL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_timeline.tween_callback(_begin_employee_step_down)
	_timeline.tween_method(_tween_employee_sill_to_floor, 0.0, 1.0, 0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# 4. Walk from passenger side smoothly to cleanup crew on the SAME timeline so arrival and idle blend seamlessly.
	_timeline.tween_callback(_begin_employee_walk_to_crew.bind(employee))
	var stand := GARAGE_STOP + _cab.passenger_stand.rotated(Vector3.UP, PARKED_YAW)
	_timeline.tween_method(_step_employee_walk_to_crew, 0.0, 1.0, GAIT.walk_duration(stand.distance_to(SERVICE_WALK)))
	_timeline.parallel().tween_callback(_play_cab_door.bind(DOOR_CLOSE)).set_delay(0.22)
	_timeline.parallel().tween_method(_cab.set_passenger_door, 1.0, 0.0, 0.44).set_delay(0.22)
	_timeline.tween_callback(_finish_employee_walk.bind(employee))
	_timeline.tween_interval(0.10)


func _enter_garage() -> void:
	_inside = true
	_drive = 0.0
	$Pickup.hide()
	_garage.show()
	_camera.environment = _garage.environment
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.far = 96.0
	_cab.position = GARAGE_ENTRY
	_cab.rotation = Vector3.ZERO
	_cab.reset_physics_interpolation()
	_cam_focus = Vector3(7.0, 0.0, 2.2)
	_cam_target_focus = Vector3(7.0, 0.0, 2.2)
	_cam_fov = FORMAL_BASE_FOV
	_cam_target_fov = FORMAL_BASE_FOV
	_apply_formal_camera_now()
	_camera.reset_physics_interpolation()
	_ambience.play_level(&"0-2", [
		{
			"anchor": _garage.get_node(^"CeilingLights/GarageAtmosphere/GarageDrainSteam"),
			"position": Vector3(0.0, 0.28, 0.0),
			"radius": 18.0,
			"unit_size": 5.0,
			"gain_db": -2.0,
			"label": &"GarageVent",
		},
		{
			"anchor": _garage.get_node(^"Portals/VehicleEntry/ApproachFluorescent"),
			"position": Vector3.ZERO,
			"radius": 14.0,
			"unit_size": 3.5,
			"gain_db": -6.0,
			"label": &"GarageRamp",
		},
	])


func _begin_entry_drift() -> void:
	_entry_drift_active = true
	_entry_drift_elapsed = 0.0
	_entry_snap_triggered = false
	_entry_prev_pos = GARAGE_ENTRY
	if is_instance_valid(_drift_sfx_player):
		_drift_sfx_player.play()


func _step_entry_drift(delta: float) -> void:
	_entry_drift_elapsed += delta
	var t := clampf(_entry_drift_elapsed / _entry_drift_duration, 0.0, 1.0)
	var pos := Vector3.ZERO
	var yaw := 0.0

	if t < 0.36:
		# Phase 1: Fast straight entry through the rising rolling shutter (clean, no harsh neon floor rails).
		var u := t / 0.36
		var z := lerpf(GARAGE_ENTRY.z, 3.35, pow(u, 1.12))
		var x := GARAGE_STOP.x + sin(u * PI) * 0.18
		pos = Vector3(x, 0.0, z)
		yaw = -0.05 * sin(u * PI)
		_drive = 0.85
		_cab.drift_roll = 0.05 * sin(u * PI)
		_cab.drift_pitch = -0.038
		_cab.hover_dip = -0.020
		_cab.steering_input = 0.25 * sin(u * PI)
		if is_instance_valid(drift_fx):
			drift_fx.set_thrusters(0.65 * (1.0 - u * 0.5), 0.0)
		_cam_target_focus = Vector3(7.0, 0.0, lerpf(2.2, 4.7, u))
		_cam_target_fov = lerpf(FORMAL_BASE_FOV, 37.2, u)
		_cam_zoom_speed = 5.5
	else:
		# Phase 2: One continuous decelerating drift-to-stop settling naturally at +102 deg (no forced snap-back to 90!).
		if not _entry_snap_triggered:
			_entry_snap_triggered = true
			if is_instance_valid(_brake_sfx_player):
				_brake_sfx_player.play()
			_entry_shake.play(0.11, 0.38)
			if is_instance_valid(drift_fx):
				drift_fx.burst_launch_wave(_cab.position, Vector3(-0.65, 0.0, 0.75).normalized())
		var u := (t - 0.36) / 0.64
		var slide_ease := 1.0 - pow(1.0 - u, 2.75)
		var yaw_ease := 1.0 - pow(1.0 - u, 2.55)
		var slip_power := pow(1.0 - u, 1.35) * sin(minf(1.0, u * 1.45) * PI)
		var z := lerpf(3.35, GARAGE_STOP.z, slide_ease)
		var x := GARAGE_STOP.x - 0.74 * sin(u * PI) * (1.0 - u * 0.35)
		pos = Vector3(x, 0.0, z)
		yaw = lerpf(0.0, PARKED_YAW, yaw_ease)
		_drive = lerpf(0.80, 0.0, slide_ease)
		_cab.drift_roll = -0.20 * slip_power
		_cab.drift_pitch = 0.072 * slip_power
		_cab.hover_dip = -0.070 * slip_power + 0.028 * sin(u * PI) * u
		_cab.steering_input = -0.95 * (1.0 - slide_ease)
		var slip := pos - _entry_prev_pos
		if is_instance_valid(drift_fx):
			drift_fx.set_thrusters(0.0, 0.0)
			if u < 0.78:
				drift_fx.emit_drift_frame(delta, -slip, clampf(slip_power * 1.35, 0.0, 0.95), u < 0.62)
		_cam_target_focus = Vector3(lerpf(7.0, 6.85, slip_power), 0.0, lerpf(4.7, 6.95, slide_ease))
		_cam_target_fov = lerpf(37.2, FORMAL_BASE_FOV, slide_ease)
		_cam_zoom_speed = 5.2

	_entry_prev_pos = pos
	_cab.position = pos
	_cab.rotation = Vector3(0.0, yaw, 0.0)

	if t >= 1.0:
		_entry_drift_active = false
		_drive = 0.0
		_cab.position = GARAGE_STOP
		_cab.rotation = Vector3(0.0, PARKED_YAW, 0.0)
		_cab.drift_roll = 0.0
		_cab.drift_pitch = 0.0
		_cab.hover_dip = 0.0
		_cab.steering_input = 0.0
		if is_instance_valid(drift_fx):
			drift_fx.set_thrusters(0.0, 0.0)
			drift_fx.break_trails()


var _emp_disembark_start := Vector3.ZERO
const RISE_TO_SILL := 0.34
var _emp_sill_world := Vector3.ZERO
var _emp_stand_world := Vector3.ZERO
var _emp_walk_start := Vector3.ZERO
var _emp_walk_tween: Tween


func _begin_employee_disembark() -> void:
	_emp_disembark_start = _cab.get_employee_seat_world()
	_emp_sill_world = _cab.to_global(_cab.passenger_sill)
	_emp_stand_world = _cab.to_global(_cab.passenger_stand)
	_emp_stand_world.y = 0.012
	_cab.set_employee_seated(false)
	_cab.employee.global_position = _emp_disembark_start
	_cab.employee.face_right = false
	_cab.employee.face_away = false
	_cab.employee.play(&"stand_up", RISE_TO_SILL)
	_cab.employee.set_shadow_visible(false)


func _tween_employee_seat_to_sill(w: float) -> void:
	var p := _emp_disembark_start.lerp(_emp_sill_world, w)
	p.y += sin(w * PI) * 0.07
	_cab.employee.global_position = p


func _begin_employee_step_down() -> void:
	_employee_steps.plant(_emp_sill_world, true, -1.0)
	_cab.employee.set_shadow_visible(true)
	_cab.employee.walk_speed_scale = 0.85
	_cab.employee.play(&"walk")


func _tween_employee_sill_to_floor(w: float) -> void:
	var p := _emp_sill_world.lerp(_emp_stand_world, w)
	p.y = lerpf(_emp_sill_world.y, 0.012, pow(w, 1.35)) + sin(w * PI) * 0.06
	_cab.employee.global_position = p


func _begin_employee_walk_to_crew(employee: SheetActor) -> void:
	_emp_walk_start = employee.global_position
	_emp_walk_start.y = 0.012
	employee.global_position = _emp_walk_start
	_employee_steps.plant(_emp_walk_start)
	_employee_steps.begin_walk()
	employee.walk_speed_scale = 1.0
	_face_employee(SERVICE_WALK - _emp_walk_start)
	_cam_target_focus = Vector3(6.2, 0.0, 9.3)


func _step_employee_walk_to_crew(t: float) -> void:
	var w := GAIT.walk_progress(t)
	var employee: SheetActor = _cab.employee
	var previous := employee.global_position
	employee.global_position = _emp_walk_start.lerp(SERVICE_WALK, w)
	_employee_steps.advance_walk(previous, employee.global_position)
	# Keep walking up to the final shoe contact instead of sliding in a wait pose.
	employee.walk_speed_scale = smoothstep(0.0, GAIT.WALK_RAMP, 1.0 - t)


func _finish_employee_walk(employee: SheetActor) -> void:
	employee.global_position = SERVICE_WALK
	employee.walk_speed_scale = 0.0
	employee.face_right = false
	employee.face_away = false
	employee.play(&"wait")


func _face_employee(direction: Vector3) -> void:
	var employee: SheetActor = _cab.employee
	var across := _camera.global_basis.inverse() * direction
	employee.face_right = across.x > 0.0
	employee.face_away = across.z < -absf(across.x)
	employee.play(&"walk")


func _update_formal_camera(delta: float) -> void:
	if not is_instance_valid(_camera):
		return
	var f_blend := 1.0 - exp(-_cam_follow_speed * maxf(delta, 0.0))
	var z_blend := 1.0 - exp(-_cam_zoom_speed * maxf(delta, 0.0))
	_cam_focus = _cam_focus.lerp(_cam_target_focus, f_blend)
	_cam_fov = lerpf(_cam_fov, _cam_target_fov, z_blend)
	_apply_formal_camera_now()


func _apply_formal_camera_now() -> void:
	if not is_instance_valid(_camera):
		return
	var target := _cam_focus + _cam_shake_offset + _entry_shake.offset()
	var eye := target + FORMAL_CAM_OFFSET
	_camera.fov = _cam_fov
	_camera.look_at_from_position(eye, target, Vector3.UP)
	# Listen at human height on the same ground focus, independent of camera shake and zoom.
	_listener.position = Vector3(_cam_focus.x, 1.35, _cam_focus.z)


func _play_cab_door(stream: AudioStream) -> void:
	_door_voice.stream = stream
	_door_voice.play()


func _complete() -> void:
	_finished = true
	_replay.visible = not story_mode
	story_completed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F5:
		if story_mode and _finished:
			return
		get_viewport().set_input_as_handled()
		_restart()
