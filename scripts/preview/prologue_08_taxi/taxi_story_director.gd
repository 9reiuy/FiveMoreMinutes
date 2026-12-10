class_name TaxiStoryDirector
extends Node

## Non-stop night-cruise director for 0-8 (story_mode).
## Never stops mid-air and skips station boarding/alighting animations completely:
## glides continuously with gentle S-curve turns, damped horizon-anchored camera tracking,
## original-size seated actors, shutter fades between fares,
## and expanded multi-turn exchanges highlighting each passenger's personality.

const DIALOGUE_SCRIPT := preload("res://scripts/story/prologue_story_dialogue.gd")
const CameraImpulse := preload("res://scripts/story/story_camera_impulse.gd")
const ACTOR_SCRIPT := preload("res://scripts/story/pixel_actor_performance.gd")
const SHEET_ACTOR_SCRIPT := preload("res://scripts/story/sheet_actor_3d.gd")
const RESIDENT_SCENE := preload("res://scenes/story/pixel_actor.tscn")
const TAXI_DRIVER_SCRIPT := preload("res://scripts/preview/prologue_08_taxi/taxi_driver.gd")
const RESCUE_TAXI := preload("res://scripts/levels/prologue/rescue_taxi.gd")
const FX_3D := preload("res://scripts/story/world_expression_fx_3d.gd")
const EXPRESSIONS := preload("res://scripts/entities/player_expression_effect.gd")
const BOOST_SFX := preload("res://sfx/chapter18/boost_burst.res")
const DOOR_OPEN_SFX := preload("res://sfx/metro/door_air_open.wav")
const DOOR_CLOSE_SFX := preload("res://sfx/metro/door_air_close.wav")
const CAMERA_SHUTTER_SFX := preload("res://sfx/prologue_taxi/camera_shutter.res")

# Register each seated sprite to its existing cabin position.
const DRIVER_SEAT_HIP := Vector3(0.318, -0.121, -0.132)
const PASSENGER_SEAT_HIP := Vector3(-0.320, -0.116, -0.104)
const FRONT_SEAT_DROP := 0.126
# Frame both speakers above the lower letterbox bar, which covers the taxi nose.
const CABIN_CAMERA_EYE := Vector3(0.0, 1.16, 4.98)
const CABIN_CAMERA_AIM := Vector3(0.0, 0.54, 0.13)
const CABIN_CAMERA_FOV := 45.4
const CABIN_JOLT_SCALE := 0.65
const SPEAKER_FOCUS_SPEED := 3.6

const SHUTTER_FADE_IN := 0.11
const SHUTTER_HOLD := 0.07
const SHUTTER_FADE_OUT := 0.15

enum AutoStage {
	LEG_0_TOURIST,
	CUT_TO_1,
	LEG_1_WORKER,
	CUT_TO_2,
	LEG_2_EMPLOYEE,
	TERMINAL_SURGE,
	DONE,
}

var _corridor: Node3D
var _taxi: Node3D
var _art: RESCUE_TAXI
var _driver: TAXI_DRIVER_SCRIPT
var _boarding: Node
var _camera: Camera3D
var _camera_rig: Node3D
var _berths: Array = []

var _dialogue: DIALOGUE_SCRIPT
var _shutter: ColorRect
var _shutter_tween: Tween
var _flash_rect: ColorRect
var _flash_tween: Tween
var _boost_player: AudioStreamPlayer
var _door_player: AudioStreamPlayer
var _door_close_player: AudioStreamPlayer
var _shutter_player: AudioStreamPlayer

var _seated_rider: PixelActorPerformance
var _sheet_rider: SHEET_ACTOR_SCRIPT
var _use_sheet_rider := false
var _rider_fx: FX_3D
var _sheet_rider_fx: FX_3D
var _rider_pose_tilt := 0.0
var _rider_talk_elapsed := -1.0
var _rider_pop := 0.0
var _drama_fov_bias := 0.0
var _drama_bank_bias := 0.0
var _camera_shake := CameraImpulse.new(Vector2(92.0, 74.0), Vector3.RIGHT * CABIN_JOLT_SCALE, Vector3.UP * 0.6 * CABIN_JOLT_SCALE)
var _stage: int = AutoStage.LEG_0_TOURIST
var _stage_elapsed := 0.0
var _flight_time := 0.0
var _leg_dialogue_done := false
var _last_taxi_x := 0.0
var _external_warp_ready := false
var _terminal_warp_elapsed := 0.0
var _finished := false

var _cam_basis_initialized := false
var _cam_heading := Basis.IDENTITY
var _speaker_focus_x := 0.0
var _speaker_target_x := 0.0


func setup(corridor_root: Node3D) -> void:
	_corridor = corridor_root
	_taxi = corridor_root.get("taxi") as Node3D
	_art = corridor_root.get("art") as RESCUE_TAXI
	_driver = corridor_root.get("driver") as TAXI_DRIVER_SCRIPT
	_boarding = corridor_root.get("boarding") as Node
	_camera = corridor_root.get("camera") as Camera3D
	_camera_rig = corridor_root.get("camera_rig") as Node3D
	if _camera == null:
		var cams := corridor_root.find_children("*", "Camera3D", true, false)
		if not cams.is_empty():
			_camera = cams[0] as Camera3D
	var b: Variant = corridor_root.get("berths")
	if b is Array:
		_berths = b as Array

	_hide_manual_hud_hints()
	_art.lower_front_seats(FRONT_SEAT_DROP)
	if is_instance_valid(_driver):
		_driver.configure_story_seat(DRIVER_SEAT_HIP)
	_ensure_cabin_light()
	_ensure_audio()
	_ensure_dialogue()
	_ensure_shutter_overlay()
	_ensure_seated_rider()


func get_dialogue() -> CanvasLayer:
	return _dialogue


func get_seated_rider() -> Node3D:
	return _sheet_rider if _use_sheet_rider else _seated_rider


func ready_for_terminal() -> bool:
	return _external_warp_ready or _finished


func is_sequence_finished() -> bool:
	return _finished


func on_corridor_reset() -> void:
	_boost_player.stop()
	_door_player.stop()
	_door_close_player.stop()
	_shutter_player.stop()
	_stage = AutoStage.LEG_0_TOURIST
	_stage_elapsed = 0.0
	_flight_time = 0.0
	_leg_dialogue_done = false
	_external_warp_ready = false
	_terminal_warp_elapsed = 0.0
	_finished = false
	_cam_basis_initialized = false
	_speaker_focus_x = 0.0
	_speaker_target_x = 0.0
	if _shutter_tween and _shutter_tween.is_valid():
		_shutter_tween.kill()
	if is_instance_valid(_shutter):
		_shutter.hide()
		_shutter.modulate.a = 0.0
	if _dialogue != null:
		_dialogue.stop_sequence()
		_dialogue.play_letterbox_transition(true)

	_hide_platform_boarding()
	_rider_pose_tilt = 0.0
	_rider_talk_elapsed = -1.0
	_rider_pop = 0.0
	_drama_fov_bias = 0.0
	_drama_bank_bias = 0.0
	_camera_shake.clear()
	if is_instance_valid(_driver):
		_driver.apply_story_expression(&"neutral", -1, false)
		_driver.set_dialogue_speech_time(-1.0)
	if is_instance_valid(_rider_fx):
		_rider_fx.stop_effect()
	if is_instance_valid(_sheet_rider_fx):
		_sheet_rider_fx.stop_effect()
	if is_instance_valid(_flash_rect):
		_flash_rect.hide()
		_flash_rect.modulate.a = 0.0
	_place_taxi_mid_cruise(-28.0, 0.0, 15.8)
	_set_seated_sheet_passenger(SHEET_ACTOR_SCRIPT.SheetKind.TOURIST)
	_play_leg_0_dialogue()
	if is_instance_valid(_taxi):
		_last_taxi_x = _taxi.position.x


func apply_story_camera(delta: float) -> void:
	if not is_instance_valid(_art) or not is_instance_valid(_taxi) or not is_instance_valid(_camera_rig) or not is_instance_valid(_camera):
		return

	# Follow the nose in yaw so the two front seats stay in view through bends.
	var cab_forward := _art.global_basis.z.slide(Vector3.UP).normalized()
	_camera_shake.advance(delta)
	_drama_bank_bias = move_toward(_drama_bank_bias, 0.0, maxf(delta, 0.0) * 0.08)
	var subtle_bank := float(_corridor.get("lateral_speed")) * 0.008 + _drama_bank_bias
	var desired_up := Vector3.UP.rotated(cab_forward, clampf(subtle_bank, -0.075, 0.075))
	var cab_heading := Basis.looking_at(cab_forward, desired_up, true)

	if not _cam_basis_initialized or delta <= 0.0:
		_cam_heading = cab_heading
		_cam_basis_initialized = true
	else:
		var lag := 1.0 - exp(-7.0 * delta)
		_cam_heading = _cam_heading.slerp(cab_heading, lag).orthonormalized()

	# Keep the eye relative to the cab so recycling the route origin cannot move the shot.
	var cab_center := _art.global_position
	var focus_blend := 1.0 - exp(-SPEAKER_FOCUS_SPEED * maxf(delta, 0.0))
	_speaker_focus_x = lerpf(_speaker_focus_x, _speaker_target_x, focus_blend)
	var focus := Vector3.RIGHT * _speaker_focus_x
	var jolt_vec := _camera_shake.offset()
	var eye := cab_center + _cam_heading * (CABIN_CAMERA_EYE + focus * 1.6 + jolt_vec)
	var aim := cab_center + _cam_heading * (CABIN_CAMERA_AIM + focus * 0.75 + jolt_vec * 0.5)
	_camera_rig.global_transform = Transform3D(Basis.looking_at(aim - eye, _cam_heading.y), eye)
	var target_fov := (CABIN_CAMERA_FOV - 0.85 if _stage == AutoStage.TERMINAL_SURGE else CABIN_CAMERA_FOV) + _drama_fov_bias
	var fov_blend := 1.0 - exp(-4.5 * delta) if delta > 0.0 else 1.0
	_camera.fov = lerpf(_camera.fov, target_fov, fov_blend)
	var cabin_from_world := _art.global_transform.affine_inverse()
	if is_instance_valid(_driver):
		_driver.constrain_to_cabin(cabin_from_world)
	if is_instance_valid(_seated_rider):
		_seated_rider.material.set_shader_parameter(&"taxi_cabin_from_world", cabin_from_world)
	if is_instance_valid(_sheet_rider):
		_sheet_rider.constrain_to_cabin(cabin_from_world)
	if delta <= 0.0:
		_place_rider_card()


func _process(delta: float) -> void:
	_rider_pop = maxf(0.0, _rider_pop - delta * 4.5)
	if _use_sheet_rider:
		if is_instance_valid(_sheet_rider) and _sheet_rider.visible:
			_sheet_rider.advance(delta)
			_place_rider_card()
	elif is_instance_valid(_seated_rider) and _seated_rider.visible:
		_seated_rider.advance(delta)
		_place_rider_card()


func _place_rider_card() -> void:
	if not is_instance_valid(_camera):
		return
	var talk_tilt := sin(_rider_talk_elapsed * 15.0) * 0.032 if _rider_talk_elapsed >= 0.0 else 0.0
	var pop_tilt := -sin(_rider_pop * PI) * 0.055 if _rider_pop > 0.0 else 0.0
	if _use_sheet_rider:
		if not is_instance_valid(_sheet_rider) or not _sheet_rider.visible:
			return
		_sheet_rider.align_to_camera(_camera)
		_sheet_rider.card.rotate_object_local(Vector3.BACK, _rider_pose_tilt + talk_tilt + pop_tilt)
		if is_instance_valid(_sheet_rider_fx) and _sheet_rider_fx.is_effect_active():
			_sheet_rider_fx.global_basis = _camera.global_basis.orthonormalized().scaled_local(_sheet_rider_fx.scale)
		return
	if not is_instance_valid(_seated_rider) or not _seated_rider.visible:
		return
	_seated_rider.align_to_camera(_camera)
	# Keep hips anchored on the seat cushion (SEATING.CONTACT == global_position) while tilting/nodding around the hips.
	_seated_rider.card.rotate_object_local(Vector3.BACK, _rider_pose_tilt + talk_tilt + pop_tilt)
	var support: Vector3 = _seated_rider.global_position
	_seated_rider.card.global_position += support - _seated_rider.pixel_to_world(ACTOR_SCRIPT.SEATING.CONTACT)
	_seated_rider.material.set_shader_parameter(&"reference_depth_enabled", false)
	if is_instance_valid(_rider_fx) and _rider_fx.is_effect_active():
		_rider_fx.global_basis = _camera.global_basis.orthonormalized().scaled_local(_rider_fx.scale)


func _input(event: InputEvent) -> void:
	if _corridor == null or not bool(_corridor.get("story_mode")):
		return
	for act: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		if event.is_action(act):
			get_viewport().set_input_as_handled()
			return
	if event.is_action(&"pickup_weapon") and (_dialogue == null or not _dialogue.has_pending_choices()):
		get_viewport().set_input_as_handled()


func step_autonomous_flight(delta: float) -> void:
	if not is_instance_valid(_taxi):
		return

	# External warp compatibility (e.g. full-loop harness jumping directly near terminal berth)
	if not _external_warp_ready and _berths.size() >= 4 and absf(_taxi.position.x - _last_taxi_x) > 42.0 and _taxi.position.x <= _berth_x(3) + 25.0:
		_external_warp_ready = true
		_terminal_warp_elapsed = 0.0
		_stage = AutoStage.TERMINAL_SURGE
		if _dialogue != null:
			_dialogue.stop_sequence()
			_dialogue.play_letterbox_transition(false)
		_speaker_target_x = 0.0

	_last_taxi_x = _taxi.position.x
	_stage_elapsed += delta
	_flight_time += delta

	if _external_warp_ready:
		_terminal_warp_elapsed += delta
		_steer_continuous_curve(24.0, 0.0, delta, 18.0)
		if _terminal_warp_elapsed >= 0.35:
			_stage = AutoStage.DONE
			_finished = true
		_hide_manual_hud_hints()
		return

	match _stage:
		AutoStage.LEG_0_TOURIST:
			# Scenic gentle S-curves along the canyon while chatting with the tourist
			var lane_wave := sin(_flight_time * 0.44) * 2.10 + sin(_flight_time * 0.19) * 0.95
			_steer_continuous_curve(15.8, lane_wave, delta, 14.0)
			if _leg_dialogue_done:
				_begin_fare_shutter_cut(AutoStage.CUT_TO_1)

		AutoStage.CUT_TO_1:
			_steer_continuous_curve(17.5, sin(_flight_time * 0.44) * 1.6, delta, 14.0)

		AutoStage.LEG_1_WORKER:
			# Brisker lane weaving past midtown towers
			var lane_wave_1 := sin(_flight_time * 0.54) * 2.35 + cos(_flight_time * 0.24) * 0.95
			_steer_continuous_curve(18.2, lane_wave_1, delta, 16.0)
			if _leg_dialogue_done:
				_begin_fare_shutter_cut(AutoStage.CUT_TO_2)

		AutoStage.CUT_TO_2:
			_steer_continuous_curve(20.0, sin(_flight_time * 0.54) * 1.5, delta, 16.0)

		AutoStage.LEG_2_EMPLOYEE:
			# Urgent sweeping turns toward the B2 ramp
			var lane_wave_2 := sin(_flight_time * 0.62) * 2.50 - sin(_flight_time * 0.27) * 1.15
			_steer_continuous_curve(21.5, lane_wave_2, delta, 18.0)
			if _leg_dialogue_done:
				_stage = AutoStage.TERMINAL_SURGE
				_stage_elapsed = 0.0
				if is_instance_valid(_boost_player):
					_boost_player.play()

		AutoStage.TERMINAL_SURGE:
			var ramp_sweep := sin(_flight_time * 0.72) * 1.85
			_steer_continuous_curve(31.5, ramp_sweep, delta, 24.0)
			if _stage_elapsed >= 1.15:
				_stage = AutoStage.DONE
				_finished = true

	_hide_manual_hud_hints()


func _steer_continuous_curve(cruise_x: float, wanted_lane: float, delta: float, accel: float) -> void:
	if delta <= 0.0:
		return
	var prev := _taxi.position
	var cur_fwd := float(_corridor.get("forward_speed"))
	var next_fwd := move_toward(cur_fwd, cruise_x, accel * delta)
	var next_x := prev.x - next_fwd * delta

	var axis_cur := float(_corridor.call(&"_axis", prev.x))
	var axis_next := float(_corridor.call(&"_axis", next_x))
	var limits := _corridor.call(&"_lane_limits", next_x) as Vector2
	var safe_min := limits.x * 0.72
	var safe_max := limits.y * 0.72
	var clamped_target := clampf(wanted_lane, safe_min, safe_max)

	var cur_lane := prev.z - axis_cur
	var desired_lat := clampf((clamped_target - cur_lane) * 2.1, -3.4, 3.4)
	var cur_lat := float(_corridor.get("lateral_speed"))
	var next_lat := move_toward(cur_lat, desired_lat, 7.5 * delta)
	var next_lane := clampf(cur_lane + next_lat * delta, safe_min, safe_max)
	var next_z := axis_next + next_lane

	_corridor.set("forward_speed", next_fwd)
	_corridor.set("lateral_speed", next_lat)
	if _corridor.has_method(&"_move_taxi"):
		_corridor.call(&"_move_taxi", next_x, next_z, delta)
	if _corridor.call(&"_wrap_route_if_needed"):
		_last_taxi_x = _taxi.position.x


func _begin_fare_shutter_cut(cut_stage: int) -> void:
	_stage = cut_stage
	_stage_elapsed = 0.0
	_leg_dialogue_done = false
	if is_instance_valid(_door_player):
		_door_player.play()
	if _shutter_tween and _shutter_tween.is_valid():
		_shutter_tween.kill()
	_shutter.show()
	_shutter.modulate.a = 0.0
	_shutter_tween = create_tween()
	_shutter_tween.tween_property(_shutter, "modulate:a", 1.0, SHUTTER_FADE_IN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_shutter_tween.tween_callback(func():
		var target_next := AutoStage.LEG_1_WORKER if cut_stage == AutoStage.CUT_TO_1 else AutoStage.LEG_2_EMPLOYEE
		_begin_next_fare(target_next)
	)
	_shutter_tween.tween_interval(SHUTTER_HOLD)
	_shutter_tween.tween_property(_shutter, "modulate:a", 0.0, SHUTTER_FADE_OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_shutter_tween.tween_callback(func():
		_shutter.hide()
		if _stage == AutoStage.LEG_1_WORKER:
			_play_leg_1_dialogue()
		elif _stage == AutoStage.LEG_2_EMPLOYEE:
			_play_leg_2_dialogue()
	)


func _begin_next_fare(next_stage: int) -> void:
	_door_close_player.play()
	_stage = next_stage
	_stage_elapsed = 0.0
	_leg_dialogue_done = false
	# Only the rider and its dialogue change under the shutter. The camera
	# and taxi keep their road position, speed and heading through the edit.
	if next_stage == AutoStage.LEG_1_WORKER:
		_set_seated_passenger(ACTOR_SCRIPT.Costume.ENGINEER, ACTOR_SCRIPT.Style.BRISK)
	else:
		_set_seated_sheet_passenger(SHEET_ACTOR_SCRIPT.SheetKind.EMPLOYEE_MEN)


func _place_taxi_mid_cruise(x: float, lane_offset: float, fwd_speed: float) -> void:
	if not is_instance_valid(_taxi) or not is_instance_valid(_corridor):
		return
	var z := float(_corridor.call(&"_axis", x)) + lane_offset
	_taxi.position = Vector3(x, 1.15, z)
	_taxi.velocity = Vector3.ZERO
	_corridor.set("forward_speed", fwd_speed)
	_corridor.set("lateral_speed", 0.0)


func _ensure_seated_rider() -> void:
	if not is_instance_valid(_art):
		return
	if not is_instance_valid(_seated_rider):
		_seated_rider = RESIDENT_SCENE.instantiate() as PixelActorPerformance
		_seated_rider.name = "StorySeatedRider"
		_seated_rider.externally_driven = true
		_seated_rider.pixel_shadow_enabled = false
		_seated_rider.position = PASSENGER_SEAT_HIP
		_art.add_child(_seated_rider)
		_seated_rider.material.set_shader_parameter(&"taxi_cabin_clip_enabled", true)
		_rider_fx = FX_3D.new()
		_rider_fx.name = "RiderExpressionFX"
		_seated_rider.card.add_child(_rider_fx)
		_rider_fx.configure(Vector3(0.070, 0.10, 0.245), 0.78, 8, -1)
	if not is_instance_valid(_sheet_rider):
		_sheet_rider = SHEET_ACTOR_SCRIPT.new()
		_sheet_rider.name = "StorySeatedSheetRider"
		_sheet_rider.externally_driven = true
		_sheet_rider.pixel_shadow_enabled = false
		_sheet_rider.position = PASSENGER_SEAT_HIP
		_art.add_child(_sheet_rider)
		_sheet_rider.set_cabin_clip_enabled(true)
		_sheet_rider_fx = FX_3D.new()
		_sheet_rider_fx.name = "SheetRiderExpressionFX"
		_sheet_rider.card.add_child(_sheet_rider_fx)
		_sheet_rider_fx.configure(Vector3(0.075, SHEET_ACTOR_SCRIPT.SEATED_TORSO_Y + 0.065, 0.240), 0.78, 8, -1)
		_sheet_rider.hide()


func _set_seated_sheet_passenger(kind: int) -> void:
	_ensure_seated_rider()
	_use_sheet_rider = true
	if is_instance_valid(_seated_rider):
		_seated_rider.hide()
	if is_instance_valid(_rider_fx):
		_rider_fx.stop_effect()
	if not is_instance_valid(_sheet_rider):
		return
	_sheet_rider.set_sheet(kind)
	_sheet_rider.reset_pose()
	_sheet_rider.face_right = false
	_sheet_rider.face_away = false
	_sheet_rider.eyes = SHEET_ACTOR_SCRIPT.Eyes.AUTO
	_rider_pose_tilt = 0.0
	_rider_talk_elapsed = -1.0
	if is_instance_valid(_sheet_rider_fx):
		_sheet_rider_fx.stop_effect()
	_sheet_rider.play(&"sit")
	_sheet_rider.show()
	_sheet_rider.advance(0.0)
	_place_rider_card()
	_sheet_rider.reset_physics_interpolation()


func _set_seated_passenger(skin_id: int, style_id: int) -> void:
	_ensure_seated_rider()
	_use_sheet_rider = false
	if is_instance_valid(_sheet_rider):
		_sheet_rider.hide()
	if is_instance_valid(_sheet_rider_fx):
		_sheet_rider_fx.stop_effect()
	if not is_instance_valid(_seated_rider):
		return
	_seated_rider.skin = skin_id
	_seated_rider.style = style_id
	_seated_rider.reset_pose()
	_seated_rider.face_right = true
	_seated_rider.face_away = false
	_seated_rider.eyes = ACTOR_SCRIPT.Eyes.AUTO
	_rider_pose_tilt = 0.0
	_rider_talk_elapsed = -1.0
	if is_instance_valid(_rider_fx):
		_rider_fx.stop_effect()
	_seated_rider.play(&"sit")
	_seated_rider.show()
	_seated_rider.advance(0.0)
	_place_rider_card()
	_seated_rider.reset_physics_interpolation()


func _hide_platform_boarding() -> void:
	if _boarding == null:
		return
	if _boarding.has_method(&"reset"):
		_boarding.call(&"reset")
	var waiting: Variant = _boarding.get("waiting")
	if waiting is Array:
		for actor in waiting as Array:
			if actor is Node3D:
				(actor as Node3D).hide()
	var ramp := _boarding.get("ramp") as Node3D
	if ramp != null:
		ramp.hide()


func _berth_x(idx: int) -> float:
	if idx < 0 or idx >= _berths.size():
		return 0.0
	var b: Variant = _berths[idx]
	if b != null and b.get("station") != null:
		return (b.get("station") as Node3D).position.x
	return 0.0


func _hide_manual_hud_hints() -> void:
	var hud := _corridor.get_node_or_null("DriveHUD") as CanvasLayer
	if hud != null:
		hud.visible = false
	var ctrl := _corridor.get_node_or_null("DriveHUD/Controls") as CanvasItem
	if ctrl != null:
		ctrl.hide()
	for lbl in _corridor.find_children("*", "Label", true, false):
		if lbl is Label:
			var t := (lbl as Label).text
			if "加速" in t or "刹车" in t or "并线" in t or "前往西岸" in t or "上客" in t:
				(lbl as Label).hide()


func _ensure_cabin_light() -> void:
	if not is_instance_valid(_art) or _art.get_node_or_null("StoryCabinFill") != null:
		return
	var fill := OmniLight3D.new()
	fill.name = "StoryCabinFill"
	fill.position = Vector3(-0.04, 0.72, 0.58)
	fill.light_color = Color("d8f0ff")
	fill.light_energy = 0.44
	fill.omni_range = 3.2
	fill.omni_attenuation = 1.2
	_art.add_child(fill)


func _ensure_audio() -> void:
	var bus := &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	_boost_player = AudioStreamPlayer.new()
	_boost_player.stream = BOOST_SFX
	_boost_player.bus = bus
	_boost_player.volume_db = -3.5
	add_child(_boost_player)

	_door_player = AudioStreamPlayer.new()
	_door_player.stream = DOOR_OPEN_SFX
	_door_player.bus = bus
	_door_player.volume_db = -8.0
	add_child(_door_player)

	_door_close_player = AudioStreamPlayer.new()
	_door_close_player.name = "FareDoorClose"
	_door_close_player.stream = DOOR_CLOSE_SFX
	_door_close_player.bus = bus
	_door_close_player.volume_db = -22.5
	add_child(_door_close_player)

	_shutter_player = AudioStreamPlayer.new()
	_shutter_player.name = "CameraShutter"
	_shutter_player.stream = CAMERA_SHUTTER_SFX
	_shutter_player.bus = bus
	_shutter_player.volume_db = -18.0
	add_child(_shutter_player)


func _ensure_dialogue() -> void:
	if _dialogue != null:
		return
	_dialogue = DIALOGUE_SCRIPT.attach_to(self, &"TaxiStoryDialogue")
	_dialogue.line_started.connect(_on_dialogue_line)
	_dialogue.sequence_finished.connect(_on_dialogue_finished)


func _ensure_shutter_overlay() -> void:
	if _dialogue == null or _shutter != null:
		return
	_shutter = ColorRect.new()
	_shutter.name = "FareTransitionShutter"
	_shutter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shutter.color = Color(0.01, 0.014, 0.02, 1.0)
	_shutter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shutter.modulate.a = 0.0
	_shutter.hide()
	_dialogue.add_child(_shutter)

	_flash_rect = ColorRect.new()
	_flash_rect.name = "PhotoSnapFlash"
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(0.95, 0.98, 1.0, 1.0)
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.modulate.a = 0.0
	_flash_rect.hide()
	_dialogue.add_child(_flash_rect)


func _trigger_shutter_flash() -> void:
	if not is_instance_valid(_flash_rect):
		return
	_shutter_player.play()
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_rect.show()
	_flash_rect.modulate.a = 0.28
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash_rect, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_flash_tween.tween_callback(_flash_rect.hide)


func _cab_anchors() -> Dictionary:
	return {
		&"p2": func() -> Vector3:
			if is_instance_valid(_art):
				return _art.to_global(Vector3(DRIVER_SEAT_HIP.x, 0.64, DRIVER_SEAT_HIP.z))
			return _taxi.global_position + Vector3(0.32, 1.22, 0.0),
		&"rider": func() -> Vector3:
			if is_instance_valid(_art):
				return _art.to_global(Vector3(PASSENGER_SEAT_HIP.x, 0.64, PASSENGER_SEAT_HIP.z))
			return _taxi.global_position + Vector3(-0.31, 1.22, 0.0),
	}


func _cab_actors() -> Dictionary:
	var actors := {
		&"rider": {
			"apply": Callable(self, &"_apply_rider_expression"),
			"speech": Callable(self, &"_set_rider_speech"),
		}
	}
	if is_instance_valid(_driver):
		actors[&"p2"] = _driver
	return actors


func _apply_rider_expression(expr_key: Variant, fx_key: Variant = null, loop: bool = true) -> void:
	var active_fx: FX_3D = _sheet_rider_fx if _use_sheet_rider else _rider_fx
	var eyes_val: int = ACTOR_SCRIPT.Eyes.AUTO
	var norm := str(expr_key if expr_key != null else &"neutral").strip_edges().to_lower()
	match norm:
		"happy", "sparkle", "excited":
			eyes_val = ACTOR_SCRIPT.Eyes.OPEN
			_rider_pose_tilt = 0.055
			_rider_pop = 1.0
		"shocked", "panic", "startled":
			eyes_val = ACTOR_SCRIPT.Eyes.OPEN
			_rider_pose_tilt = -0.075
			_rider_pop = 1.0
		"angry", "stern", "annoyed", "fierce":
			eyes_val = ACTOR_SCRIPT.Eyes.HALF
			_rider_pose_tilt = 0.04
			_rider_pop = 0.65
		"tired", "gloom", "speechless", "half":
			eyes_val = ACTOR_SCRIPT.Eyes.HALF
			_rider_pose_tilt = -0.045
		"closed", "eyes_closed", "sigh", "sleepy", "sad", "teary":
			eyes_val = ACTOR_SCRIPT.Eyes.CLOSED
			_rider_pose_tilt = -0.06
		_:
			eyes_val = ACTOR_SCRIPT.Eyes.AUTO
			_rider_pose_tilt = 0.0
	if _use_sheet_rider:
		if is_instance_valid(_sheet_rider):
			_sheet_rider.eyes = eyes_val
	elif is_instance_valid(_seated_rider):
		_seated_rider.eyes = eyes_val
	if is_instance_valid(active_fx):
		var resolved_fx: Variant = fx_key
		if resolved_fx == null and norm in ["", "neutral", "normal", "none", "clear", "reset"]:
			resolved_fx = -1
		elif resolved_fx == null:
			resolved_fx = norm
		active_fx.play_effect(resolved_fx, loop)


func _set_rider_speech(elapsed: float) -> void:
	_rider_talk_elapsed = elapsed


func get_expression_snapshot() -> Dictionary:
	var active_fx: FX_3D = _sheet_rider_fx if _use_sheet_rider else _rider_fx
	var rider_eyes := -1
	if _use_sheet_rider and is_instance_valid(_sheet_rider):
		rider_eyes = _sheet_rider.eyes
	elif is_instance_valid(_seated_rider):
		rider_eyes = _seated_rider.eyes
	return {
		"driver": _driver.get_expression_state() if is_instance_valid(_driver) else {},
		"rider_eyes": rider_eyes,
		"rider_fx_row": active_fx.fx_row if is_instance_valid(active_fx) else -1,
		"rider_fx_visible": is_instance_valid(active_fx) and active_fx.visible,
	}


func _play_leg_0_dialogue() -> void:
	_play_yarn_leg(&"Prologue_08_Leg0")


func _play_leg_1_dialogue() -> void:
	_play_yarn_leg(&"Prologue_08_Leg1")


func _play_leg_2_dialogue() -> void:
	_play_yarn_leg(&"Prologue_08_Leg2")


func _play_yarn_leg(node_title: StringName) -> void:
	_drama_fov_bias = 0.0
	_dialogue.play_yarn(node_title, _camera, _cab_anchors(), _cab_actors(), {
		&"bank": func(value: float): _drama_bank_bias = value,
		&"fov_bias": func(value: float): _drama_fov_bias = value,
		&"shake": _camera_shake.play,
		&"shutter_flash": _trigger_shutter_flash,
	})


func _on_dialogue_line(_line_id: StringName, line: Dictionary) -> void:
	match line.get("speaker", &""):
		&"p2": _speaker_target_x = DRIVER_SEAT_HIP.x
		&"rider": _speaker_target_x = PASSENGER_SEAT_HIP.x


func _on_dialogue_finished(_last_id: StringName) -> void:
	_drama_fov_bias = 0.0
	if _stage == AutoStage.LEG_2_EMPLOYEE:
		_speaker_target_x = 0.0
		_dialogue.play_letterbox_transition(false)
	_leg_dialogue_done = true
