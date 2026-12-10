class_name GarageStoryDirector
extends Node

## Story-mode performance director for 0-9 (返回车库):
## - Dresses the garage with native game pixel blood (BlackBloodEffect + blood_lit_ground_carrier)
##   and a fallen Employee_men_32x32 guard matching 0-2's aftermath.
## - Preserves the formal 0-2 top-down camera with smooth dialogue zoom, letterbox, and continuous
##   tracking of P2 as she sneaks out, picks up Rei's phone, and sprints back into the cab.
## - Drives P2 expressions & 效果.png FX both on foot (dream_player) and seated (taxi_driver),
##   including an animated crouch-reach-lift phone pickup sequence.
## - Hands off from the drift getaway to the employee who was left behind.

signal drama_finished

const DIALOGUE_SCRIPT := preload("res://scripts/story/prologue_story_dialogue.gd")
const ACTOR_SCENE := preload("res://scenes/story/pixel_actor.tscn")
const ACTOR_SCRIPT := preload("res://scripts/story/pixel_actor_performance.gd")
const SHEET_ACTOR := preload("res://scripts/story/sheet_actor_3d.gd")
const PLAYER_SCENE := preload("res://scenes/entities/dream_player.tscn")
const DEPTH_BRIDGE_SCENE := preload("res://scenes/dream/3d/ActorDepthBridge3D.tscn")
const EXPRESSIONS := preload("res://scripts/entities/player_expression_effect.gd")
const SIDE_BANGS := preload("res://scripts/entities/player_side_bangs.gd")
const FX_3D := preload("res://scripts/story/world_expression_fx_3d.gd")
const BLOOD_EFFECT := preload("res://scripts/entities/black_blood_effect.gd")
const BLOOD_GROUND_SHADER := preload("res://shaders/dream3d/blood_lit_ground_carrier.gdshader")
const BLOOD_DRAG_STAMP := preload("res://art/Dream/SceneDressing/HangarCrew/drag_03.res")
const CameraImpulse := preload("res://scripts/story/story_camera_impulse.gd")
const BoostExhaust := preload("res://scripts/levels/taxi_boost_exhaust.gd")

const P2_ATLAS := preload("res://art/Dream/dream_chr2_32x32.png")
const REI_WALLPAPER := preload("res://assets/ui/wallpapers/no_signal_halftone_computer.png")
const COW_CHARM_MESH := preload("res://art/ui/polish_cow_charm.res")
const DIALOGUE_FONT := preload("res://scripts/ui/crisp_interaction_font.gd")

const IRON := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_BaseColor.png")
const IRON_NORMAL := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Normal.png")
const IRON_ROUGH := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Roughness.png")
const WALNUT := preload("res://art/Dream/ReceptionLobby/walnut_veneer/albedo.jpg")
const WALNUT_NORMAL := preload("res://art/Dream/ReceptionLobby/walnut_veneer/normal.jpg")

const SFX_PHONE_CLOSE := preload("res://sfx/action_foley/phone_lid_close.res")
const SFX_DOOR_OPEN := preload("res://sfx/metro/door_air_open.wav")
const SFX_DOOR_CLOSE := preload("res://sfx/metro/door_air_close.wav")
const SFX_BOOST := preload("res://sfx/chapter18/boost_burst.res")
const SFX_BRAKE := preload("res://sfx/parking/van_brake.wav")
const SFX_ENGINE := preload("res://sfx/chapter18/hover_thrust.res")
const ENGINE_VOLUME_DB := -19.0

const GARAGE_STOP := Vector3(7.0, 0.0, 6.75)
const PARKED_YAW := deg_to_rad(102.0)
const EXIT_YAW := PI
const SERVICE_WALK := Vector3(5.35, 0.012, 10.45)
const PHONE_POS := Vector3(8.65, 0.016, 11.05)
const CREW_LEAD_POS := Vector3(4.85, 0.012, 11.40)
const FALLEN_GUARD_POS := Vector3(6.05, 0.012, 12.00)
const EMPLOYEE_RETURN_POS := Vector3(8.95, 0.012, 8.62)
const PEEL_LAUNCH_FOCUS := Vector3(7.85, 0.0, 6.80)
const PEEL_EXIT_POSITION := Vector3(7.0, 0.0, -9.2)
const PEEL_LAUNCH_PHASE := 0.14
const EMPLOYEE_AFTERMATH_NODE := &"Prologue_09_Garage_Aftermath"
const EMPLOYEE_BODY_CENTER := 0.54
const EMPLOYEE_EXIT_STEP := 0.62
const EMPLOYEE_STEP_SECONDS := 0.34
const EMPLOYEE_SHOT_SETTLE := 0.58
const EMPLOYEE_FINAL_HOLD := 0.50

# Formal top-down FOV presets (base 35 deg matches 0-2 ParkingGarageWorld).
const FOV_WIDE := 35.0
const FOV_DIALOGUE := 25.0
const FOV_TRACK_P2 := 24.5
const FOV_TIGHT := 21.5
const FOV_EMPLOYEE_AFTERMATH := 24.0
const FOV_EMPLOYEE_AND_CREW := 38.0

var _root: Node3D
var _garage: Node3D
var _cab: Node3D
var _camera: Camera3D
var _employee: SHEET_ACTOR
var _employee_fx: FX_3D
var _driver_seat: Node3D
var _drift_fx: Node3D

var _crew_lead: PixelActorPerformance
var _fallen_guard: SHEET_ACTOR
var _blood_marks: Array[Sprite3D] = []
var _dropped_phone: Node3D
var _phone_glint: OmniLight3D
var _phone_pickup_ring: MeshInstance3D
var _props_root: Node3D

var _p2_bridge: Node3D
var _p2_canvas: CanvasLayer
var _p2_actor: Node2D
var _p2_hair_springs: Array = []
var _p2_world_pos := Vector3(7.15, 0.018, 5.15)
var _p2_prev_world_pos := Vector3(7.15, 0.018, 5.15)
var _p2_walking := false
var _p2_exited := false
var _p2_reboarding := false
var _p2_seated_done := true
var _track_p2_camera := false
var _track_p2_fov := FOV_TRACK_P2

# P2 pickup pose overlay state (applied right onto dream_player body_pivot & hands each frame)
var _pickup_active := false
var _pickup_crouch := 0.0
var _pickup_tilt := 0.0
var _pickup_rhand := Vector2.ZERO
var _pickup_lhand := Vector2.ZERO
var _pickup_tween: Tween
var _phone_held := false
var _last_p2_expr_row := -1
var _last_p2_fx_row := -1

var _dialogue: DIALOGUE_SCRIPT
var _phone_card: PanelContainer
var _foley_player: AudioStreamPlayer
var _door_open_player: AudioStreamPlayer
var _door_close_player: AudioStreamPlayer
var _boost_player: AudioStreamPlayer
var _brake_player: AudioStreamPlayer
var _engine_player: AudioStreamPlayer3D

var _active := false
var _peel_out_active := false
var _peel_elapsed := 0.0
var _peel_duration := 1.48
var _peel_prev_pos := GARAGE_STOP
var _peel_launch_burst := false
var _employee_aftermath_active := false
var _glint_time := 0.0
var _timeline: Tween
var _door_tween: Tween
var _employee_walk_tween: Tween
var _camera_shake := CameraImpulse.new(Vector2(92.0, 76.0), Vector3.RIGHT, Vector3.BACK)
var _dialogue_focus := Vector3(6.0, 0.0, 10.6)
var _dialogue_fov := FOV_DIALOGUE


func setup(garage_root: Node3D, cab_node: Node3D, camera: Camera3D) -> void:
	_root = garage_root
	_cab = cab_node
	_camera = camera
	_garage = garage_root.get_node_or_null("Garage") as Node3D
	if _garage == null:
		_garage = garage_root
	_drift_fx = garage_root.get("drift_fx") as Node3D
	if is_instance_valid(_cab):
		_driver_seat = _cab.get("driver") as Node3D
		if _driver_seat == null:
			_driver_seat = _cab.find_child("Driver", true, false) as Node3D

	_ensure_audio()
	_build_p2_walker()
	_build_aftermath_set()
	_ensure_dialogue_and_card()


func get_dialogue() -> CanvasLayer:
	return _dialogue


func is_phone_card_visible() -> bool:
	return is_instance_valid(_phone_card) and _phone_card.visible


func is_p2_outside() -> bool:
	return _p2_walking


func is_tracking_p2_camera() -> bool:
	return _track_p2_camera


func get_expression_snapshot() -> Dictionary:
	var p2_expr_row := _last_p2_expr_row
	var p2_fx_row := _last_p2_fx_row
	var p2_fx_vis := false
	if _p2_walking and is_instance_valid(_p2_actor):
		var ef: Node = _p2_actor.get("expression_effect")
		if ef != null:
			p2_fx_vis = bool(ef.get("visible"))
	elif is_instance_valid(_driver_seat) and _driver_seat.has_method(&"get_expression_state"):
		var st: Dictionary = _driver_seat.call(&"get_expression_state")
		p2_expr_row = int(st.get("expr_row", p2_expr_row))
		p2_fx_row = int(st.get("fx_row", p2_fx_row))
		p2_fx_vis = bool(st.get("fx_visible", false))
	return {
		"p2_expr_row": p2_expr_row,
		"p2_fx_row": p2_fx_row,
		"p2_fx_visible": p2_fx_vis,
		"pickup_active": _pickup_active,
		"phone_held": _phone_held,
		"tracking_p2": _track_p2_camera,
	}


func reset_director() -> void:
	_active = false
	_peel_out_active = false
	_peel_elapsed = 0.0
	_peel_prev_pos = GARAGE_STOP
	_peel_launch_burst = false
	_employee_aftermath_active = false
	_p2_walking = false
	_p2_exited = false
	_p2_reboarding = false
	_p2_seated_done = true
	_track_p2_camera = false
	_pickup_active = false
	_pickup_crouch = 0.0
	_pickup_tilt = 0.0
	_pickup_rhand = Vector2.ZERO
	_pickup_lhand = Vector2.ZERO
	_phone_held = false
	_last_p2_expr_row = -1
	_last_p2_fx_row = -1
	_camera_shake.clear()
	if _timeline and _timeline.is_valid():
		_timeline.kill()
	if _pickup_tween and _pickup_tween.is_valid():
		_pickup_tween.kill()
	if _door_tween and _door_tween.is_valid():
		_door_tween.kill()
	if _employee_walk_tween and _employee_walk_tween.is_valid():
		_employee_walk_tween.kill()
	for departure_sound in [_boost_player, _brake_player, _engine_player]:
		departure_sound.stop()
	_engine_player.volume_db = ENGINE_VOLUME_DB
	if _dialogue != null:
		_dialogue.stop_sequence()
		_dialogue.play_letterbox_transition(false)
	if is_instance_valid(_phone_card):
		_phone_card.hide()
		_phone_card.modulate.a = 1.0
	if is_instance_valid(_dropped_phone):
		_dropped_phone.position = PHONE_POS
		_dropped_phone.rotation = Vector3(0.0, 0.62, 0.0)
		_dropped_phone.scale = Vector3.ONE
		_dropped_phone.show()
	if is_instance_valid(_phone_glint):
		_phone_glint.light_energy = 0.42
	if is_instance_valid(_phone_pickup_ring):
		_phone_pickup_ring.hide()
	if is_instance_valid(_p2_bridge):
		_p2_bridge.hide()
		_p2_bridge.set("ground_surface_height", 0.0)
	if is_instance_valid(_p2_actor):
		_p2_actor.set("velocity", Vector2.ZERO)
		var wrp: Variant = _p2_actor.get("walk_run_pose")
		if wrp != null and wrp.has_method(&"reset"):
			wrp.call(&"reset")
		if _p2_actor.has_method(&"play_character_expression"):
			_p2_actor.call(&"play_character_expression", -1, false, -1)
	if is_instance_valid(_driver_seat):
		_driver_seat.show()
		if is_instance_valid(_cab):
			_driver_seat.set("seat_hip", _cab.get("driver_seat_local"))
		if _driver_seat.has_method(&"apply_story_expression"):
			_driver_seat.call(&"apply_story_expression", &"neutral", -1, false)
	if is_instance_valid(_employee_fx):
		_employee_fx.stop_effect()
	if is_instance_valid(_crew_lead):
		_crew_lead.face_right = true
		_crew_lead.play(&"wait")
	if is_instance_valid(_fallen_guard):
		_fallen_guard.face_right = false
		_fallen_guard.play(&"rest")


func begin_garage_drama(employee: SHEET_ACTOR) -> void:
	_employee = employee
	_ensure_employee_fx()
	_active = true
	_peel_out_active = false
	_peel_elapsed = 0.0
	_peel_launch_burst = false
	_p2_walking = false
	_p2_exited = false
	_p2_reboarding = false
	_p2_seated_done = true
	_track_p2_camera = false
	if is_instance_valid(_employee):
		_employee.face_right = false
		_employee.face_away = false
		_employee.play(&"wait")
	if is_instance_valid(_crew_lead):
		_crew_lead.play(&"wave")

	_dialogue_focus = Vector3(5.85, 0.0, 10.65)
	_dialogue_fov = FOV_DIALOGUE
	_apply_camera_goal(_dialogue_focus, _dialogue_fov, 4.4, 3.4)
	if _dialogue != null:
		_dialogue.play_letterbox_transition(true)

	_start_briefing_dialogue()


func _process(delta: float) -> void:
	_glint_time += delta
	if is_instance_valid(_dropped_phone) and _dropped_phone.visible and is_instance_valid(_phone_glint):
		_phone_glint.light_energy = 0.34 + 0.20 * sin(_glint_time * 4.5)

	_camera_shake.advance(delta)
	if is_instance_valid(_root) and _root.has_method(&"set_camera_shake_offset"):
		_root.call(&"set_camera_shake_offset", _camera_shake.offset())

	if is_instance_valid(_camera):
		if is_instance_valid(_crew_lead):
			_crew_lead.align_to_camera(_camera)
		if is_instance_valid(_fallen_guard):
			_fallen_guard.advance(delta)
			_fallen_guard.align_to_camera(_camera)
		if is_instance_valid(_employee_fx) and _employee_fx.is_effect_active():
			_employee_fx.global_basis = _camera.global_basis.orthonormalized().scaled_local(_employee_fx.scale)

	if _p2_walking and is_instance_valid(_p2_bridge) and _p2_bridge.visible:
		_step_p2_actor_visuals(delta)
		_sync_p2_bridge()
		if _track_p2_camera and not _peel_out_active:
			_apply_camera_goal(Vector3(_p2_world_pos.x, 0.0, _p2_world_pos.z), _track_p2_fov, 6.8, 4.2)

	if _peel_out_active and is_instance_valid(_cab):
		_step_drift_out(delta)


func _step_p2_actor_visuals(delta: float) -> void:
	if not is_instance_valid(_p2_actor):
		return
	# Compute live 2D pixel velocity from actual world-space XZ travel so DreamPlayer's real
	# walk_run_pose stride, arm swing, body bob, and twintail springs animate authentically!
	var move_vel := Vector2.ZERO
	if delta > 0.0001 and not _pickup_active:
		var disp := _p2_world_pos - _p2_prev_world_pos
		var xz := Vector2(disp.x, disp.z)
		if xz.length_squared() > 0.000001:
			move_vel = (xz / delta) * 32.0
			_p2_actor.set("last_move_direction", xz.normalized())
	_p2_prev_world_pos = _p2_world_pos
	_p2_actor.set("velocity", move_vel)
	if _p2_actor.has_method(&"_update_direction_animation"):
		_p2_actor.call(&"_update_direction_animation", move_vel, delta, move_vel)
	if _p2_actor.has_method(&"_update_player_blink"):
		_p2_actor.call(&"_update_player_blink", delta, delta)
	if _p2_actor.has_method(&"_update_visual_feedback"):
		_p2_actor.call(&"_update_visual_feedback")
	for strand in _p2_hair_springs:
		if is_instance_valid(strand) and strand.has_method(&"step_actor"):
			strand.call(&"step_actor", delta)
	# Overlay crouch/reach pickup pose cleanly onto dream_player's BodyPivot & Hands!
	if _pickup_active or _pickup_crouch > 0.001 or _pickup_rhand.length_squared() > 0.001:
		var bp := _p2_actor.get("body_pivot") as Node2D
		var rh := _p2_actor.get("right_hand_part") as Node2D
		var lh := _p2_actor.get("left_hand_part") as Node2D
		if bp != null:
			var base_bp: Vector2 = _p2_actor.get("body_base_position")
			var base_rot: float = float(_p2_actor.get("body_base_rotation"))
			bp.position = base_bp + Vector2(0.0, _pickup_crouch)
			bp.rotation = base_rot + _pickup_tilt
		if rh != null:
			var base_rh: Vector2 = _p2_actor.get("right_hand_base_position")
			rh.position = base_rh + _pickup_rhand
		if lh != null:
			var base_lh: Vector2 = _p2_actor.get("left_hand_base_position")
			lh.position = base_lh + _pickup_lhand


func _step_drift_out(delta: float) -> void:
	_peel_elapsed += delta
	var t := clampf(_peel_elapsed / _peel_duration, 0.0, 1.0)
	var pos := _cab.position
	var yaw := _cab.rotation.y

	if t >= PEEL_LAUNCH_PHASE and not _peel_launch_burst:
		_peel_launch_burst = true
		if is_instance_valid(_brake_player):
			_brake_player.play()
		if is_instance_valid(_drift_fx):
			# Throw the launch dust toward the empty left side of the lane.
			_drift_fx.call(&"burst_launch_wave", _cab.position, Vector3(-0.93, 0.0, 0.36).normalized())
		_camera_shake.play(0.16, 0.42)
		_start_employee_exit_step()

	if t < PEEL_LAUNCH_PHASE:
		# Phase 1: Door slam + coil/squat pre-load + plasma flare before whip launch!
		var u := t / PEEL_LAUNCH_PHASE
		var squat := sin(u * PI * 0.5)
		pos = GARAGE_STOP + Vector3(0.18 * u, 0.0, 0.0)
		yaw = PARKED_YAW - 0.06 * squat
		_cab.set("hover_dip", -0.09 * squat)
		_cab.set("drift_pitch", -0.055 * squat)
		_cab.set("drift_roll", 0.07 * squat)
		_cab.set("steering_input", -0.65)
		if _root.has_method(&"set_drive_intensity"):
			_root.call(&"set_drive_intensity", lerpf(0.25, 0.9, u))
		if is_instance_valid(_drift_fx):
			_drift_fx.call(&"set_thrusters", lerpf(0.45, 1.35, u), 0.0)
			_drift_fx.call(&"emit_drift_frame", delta, Vector3(-1.0, 0.0, 0.3), 0.55, false)
	elif t < 0.58:
		# Phase 2: Whip drift left out of the cocked 102-deg park toward the open rolling shutter!
		var u := inverse_lerp(PEEL_LAUNCH_PHASE, 0.58, t)
		var ease_u := 1.0 - pow(1.0 - u, 2.15)
		var apex := sin(u * PI)
		var x := GARAGE_STOP.x + 0.74 * sin(u * PI * 0.88)
		var z := lerpf(GARAGE_STOP.z, 4.45, pow(u, 1.45))
		pos = Vector3(x, 0.0, z)
		yaw = lerpf(PARKED_YAW, EXIT_YAW + 0.18, ease_u)
		_cab.set("hover_dip", -0.070 * apex)
		_cab.set("drift_roll", -0.22 * apex - 0.05 * (1.0 - u))
		_cab.set("drift_pitch", -0.088 * ease_u)
		_cab.set("steering_input", -1.0)
		if _root.has_method(&"set_drive_intensity"):
			_root.call(&"set_drive_intensity", 1.0)
		var slip := pos - _peel_prev_pos
		if is_instance_valid(_drift_fx):
			_drift_fx.call(&"set_thrusters", 1.55, 0.0)
			_drift_fx.call(&"emit_drift_frame", delta, -slip, 0.92, true)
	else:
		# Phase 3: Align straight on x=7.0 & afterburner blast OUT the open shutter!
		var v := (t - 0.58) / 0.42
		var snap := 1.0 - pow(1.0 - minf(1.0, v * 2.2), 2.5)
		var x := lerpf(GARAGE_STOP.x + 0.74 * sin(PI * 0.88), PEEL_EXIT_POSITION.x, snap)
		var z := lerpf(4.45, PEEL_EXIT_POSITION.z, v * v * 0.72 + v * 0.28)
		pos = Vector3(x, 0.0, z)
		yaw = lerpf(EXIT_YAW + 0.18, EXIT_YAW, snap)
		_cab.set("hover_dip", lerpf(-0.02, 0.02, v))
		_cab.set("drift_roll", lerpf(float(_cab.get("drift_roll")), 0.0, minf(1.0, delta * 12.0)))
		_cab.set("drift_pitch", -0.080)
		_cab.set("steering_input", lerpf(0.35, 0.0, snap))
		if _root.has_method(&"set_drive_intensity"):
			_root.call(&"set_drive_intensity", 1.0)
		if is_instance_valid(_drift_fx):
			_drift_fx.call(&"set_thrusters", 1.85, 0.0)
			if v < 0.45:
				_drift_fx.call(&"emit_drift_frame", delta, Vector3(0.0, 0.0, 1.0), (1.0 - v * 2.0) * 0.65, false)
		_apply_camera_goal(Vector3(7.0, 0.0, lerpf(4.4, 1.6, v)), lerpf(38.5, 40.5, v), 4.6, 4.2)

	_peel_prev_pos = pos
	_cab.position = pos
	_cab.rotation = Vector3(0.0, yaw, 0.0)

	if t >= 1.0:
		_peel_out_active = false
		if is_instance_valid(_drift_fx):
			_drift_fx.call(&"set_thrusters", 0.0, 0.0)
		_begin_employee_aftermath()


func _apply_camera_goal(focus: Vector3, fov: float, follow_speed: float = 5.0, zoom_speed: float = 3.6) -> void:
	if is_instance_valid(_root) and _root.has_method(&"set_camera_target"):
		_root.call(&"set_camera_target", focus, fov, follow_speed, zoom_speed)


func _ensure_audio() -> void:
	var bus := &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	_foley_player = AudioStreamPlayer.new()
	_foley_player.stream = SFX_PHONE_CLOSE
	_foley_player.bus = bus
	_foley_player.volume_db = -3.0
	add_child(_foley_player)

	_door_open_player = AudioStreamPlayer.new()
	_door_open_player.stream = SFX_DOOR_OPEN
	_door_open_player.bus = bus
	_door_open_player.volume_db = -4.0
	add_child(_door_open_player)

	_door_close_player = AudioStreamPlayer.new()
	_door_close_player.stream = SFX_DOOR_CLOSE
	_door_close_player.bus = bus
	_door_close_player.volume_db = -2.0
	add_child(_door_close_player)

	_boost_player = AudioStreamPlayer.new()
	_boost_player.stream = SFX_BOOST
	_boost_player.bus = bus
	_boost_player.volume_db = -1.5
	add_child(_boost_player)

	_brake_player = AudioStreamPlayer.new()
	_brake_player.stream = SFX_BRAKE
	_brake_player.bus = bus
	_brake_player.volume_db = -3.0
	add_child(_brake_player)

	_engine_player = AudioStreamPlayer3D.new()
	_engine_player.name = &"CabThrust"
	_engine_player.stream = SFX_ENGINE
	_engine_player.bus = bus
	_engine_player.volume_db = ENGINE_VOLUME_DB
	var outlet := BoostExhaust.DEFAULT_REAR_OUTLET
	_engine_player.position = Vector3(0.0, outlet.y, outlet.z)
	_engine_player.unit_size = 4.0
	_engine_player.max_distance = 27.0
	_engine_player.max_db = ENGINE_VOLUME_DB
	_cab.get_node(^"TaxiArt").add_child(_engine_player)


func _ensure_employee_fx() -> void:
	if not is_instance_valid(_employee) or is_instance_valid(_employee_fx):
		return
	_employee_fx = FX_3D.new()
	_employee_fx.name = "EmployeeExpressionFX"
	_employee.card.add_child(_employee_fx)
	_employee_fx.configure(Vector3(0.24, 0.88, 0.12), 0.85, 8, -1)


func _rasterize_native_blood_pool(seed_val: int, intensity: float, dir: Vector2) -> ImageTexture:
	# Generate exact ground pixel coordinates using the game's real BlackBloodEffect painter.
	var fx := BLOOD_EFFECT.new()
	fx.office_pool_core = false
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	fx.setup_death_pool(rng, 0, intensity, 0.0, 1.0, 1.0, dir)
	var half := 56
	var dim := half * 2
	var img := Image.create(dim, dim, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col := Color("df741e")
	var total := fx.ground_pixels.size()
	for i in range(total):
		var p := fx.ground_pixels[i].round()
		var cx := int(p.x) + half
		var cy := int(p.y) + half
		var st: int = fx.ground_pixel_types[i] if i < fx.ground_pixel_types.size() else BLOOD_EFFECT.StampType.STANDARD_DROP
		var h := (int(p.x) * 374761393 + int(p.y) * 668265263) & 0x7fffffff
		match st:
			BLOOD_EFFECT.StampType.PIXEL_CELL:
				_put_px(img, cx, cy, col)
			BLOOD_EFFECT.StampType.CORE_SPLAT:
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						_put_px(img, cx + dx, cy + dy, col)
				if (h & 1) != 0: _put_px(img, cx + 2, cy, col)
				if (h & 2) != 0: _put_px(img, cx - 2, cy, col)
				if (h & 4) != 0: _put_px(img, cx, cy + 2, col)
				if (h & 8) != 0: _put_px(img, cx, cy - 2, col)
			BLOOD_EFFECT.StampType.SATELLITE_DOT:
				var m := h % 3
				_put_px(img, cx, cy, col)
				if m == 1: _put_px(img, cx + 1, cy, col)
				elif m == 2: _put_px(img, cx, cy + 1, col)
			_:
				for dy in range(-1, 1):
					for dx in range(-1, 1):
						_put_px(img, cx + dx, cy + dy, col)
	fx.free()
	return ImageTexture.create_from_image(img)


func _put_px(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, col)


func _spawn_native_blood_mark(label: String, tex: Texture2D, world_pos: Vector3, yaw: float = 0.0) -> Sprite3D:
	var mark := Sprite3D.new()
	mark.name = label
	mark.texture = tex
	mark.pixel_size = 1.0 / 32.0
	mark.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mark.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	mark.alpha_scissor_threshold = 0.05
	mark.position = world_pos
	mark.rotation = Vector3(-PI * 0.5, yaw, 0.0)
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = BLOOD_GROUND_SHADER
	mat.set_shader_parameter(&"capture_texture", tex)
	mark.material_override = mat
	_props_root.add_child(mark)
	_blood_marks.append(mark)
	return mark


func _build_aftermath_set() -> void:
	if _props_root != null:
		return
	_props_root = Node3D.new()
	_props_root.name = "AftermathProps"
	_garage.add_child(_props_root)

	# 1. Native game orange pixel blood pools & drag smear (BlackBloodEffect + blood_lit_ground_carrier.gdshader)
	var main_pool_tex := _rasterize_native_blood_pool(90211, 1.55, Vector2(0.8, 0.4))
	_spawn_native_blood_mark("PixelBloodPoolMain", main_pool_tex, Vector3(5.85, 0.015, 12.05), 0.18)
	var side_pool_tex := _rasterize_native_blood_pool(90227, 0.95, Vector2(-0.6, 0.5))
	_spawn_native_blood_mark("PixelBloodPoolSide", side_pool_tex, Vector3(4.95, 0.016, 11.45), -0.45)
	_spawn_native_blood_mark("PixelBloodDragSmear", BLOOD_DRAG_STAMP, Vector3(5.45, 0.017, 12.45), 0.35)

	# Overturned industrial crate & shell casings from 0-2 tussle
	var crate_mat := StandardMaterial3D.new()
	crate_mat.albedo_texture = WALNUT
	crate_mat.albedo_color = Color("5e665c")
	crate_mat.normal_enabled = true
	crate_mat.normal_texture = WALNUT_NORMAL
	crate_mat.normal_scale = 0.50
	crate_mat.roughness = 0.72
	crate_mat.uv1_triplanar = true
	crate_mat.uv1_world_triplanar = true

	var crate := MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(0.56, 0.36, 0.42)
	crate.mesh = cbox
	crate.position = Vector3(4.75, 0.18, 12.60)
	crate.rotation = Vector3(0.18, 0.42, -0.35)
	crate.material_override = crate_mat
	_props_root.add_child(crate)

	var bag_mat := StandardMaterial3D.new()
	bag_mat.albedo_texture = IRON
	bag_mat.albedo_color = Color("1f2326")
	bag_mat.normal_enabled = true
	bag_mat.normal_texture = IRON_NORMAL
	bag_mat.normal_scale = 0.35
	bag_mat.roughness_texture = IRON_ROUGH
	bag_mat.roughness = 0.52
	var bag := MeshInstance3D.new()
	var bbox := BoxMesh.new()
	bbox.size = Vector3(0.42, 0.14, 0.62)
	bag.mesh = bbox
	bag.position = Vector3(6.62, 0.07, 11.70)
	bag.rotation.y = -0.28
	bag.material_override = bag_mat
	_props_root.add_child(bag)

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color("d4a448")
	brass_mat.metallic = 0.82
	brass_mat.roughness = 0.28
	brass_mat.normal_enabled = true
	brass_mat.normal_texture = IRON_NORMAL
	brass_mat.normal_scale = 0.25
	for off: Vector3 in [Vector3(5.6, 0.015, 11.1), Vector3(5.9, 0.015, 11.35), Vector3(6.4, 0.015, 11.95)]:
		var shell := MeshInstance3D.new()
		var scyl := CylinderMesh.new()
		scyl.top_radius = 0.018
		scyl.bottom_radius = 0.018
		scyl.height = 0.07
		shell.mesh = scyl
		shell.position = off
		shell.rotation = Vector3(PI * 0.5, randf() * PI, 0.0)
		shell.material_override = brass_mat
		_props_root.add_child(shell)

	# Cleanup crew lead (standing) + Fallen 0-2 guard using Employee_men_32x32!
	_crew_lead = ACTOR_SCENE.instantiate() as PixelActorPerformance
	_crew_lead.name = "CleanupCrewLead"
	_crew_lead.skin = ACTOR_SCRIPT.Costume.SCIENTIST_B
	_crew_lead.face_right = true
	_crew_lead.position = CREW_LEAD_POS
	_props_root.add_child(_crew_lead)
	_crew_lead.play(&"wait")

	_fallen_guard = SHEET_ACTOR.new()
	_fallen_guard.name = "FallenGarageGuard"
	_fallen_guard.sheet_kind = SHEET_ACTOR.SheetKind.EMPLOYEE_MEN
	_fallen_guard.externally_driven = true
	_fallen_guard.pixel_shadow_enabled = false
	_fallen_guard.face_right = false
	_fallen_guard.position = FALLEN_GUARD_POS
	_props_root.add_child(_fallen_guard)
	_fallen_guard.play(&"rest")

	# Rei's dropped ice-blue flip phone + Polish Cow charm
	_dropped_phone = Node3D.new()
	_dropped_phone.name = "ReiDroppedPhone"
	_dropped_phone.position = PHONE_POS
	_dropped_phone.rotation.y = 0.62
	_props_root.add_child(_dropped_phone)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_texture = IRON
	body_mat.albedo_color = Color("8fc0de")
	body_mat.metallic = 0.58
	body_mat.roughness_texture = IRON_ROUGH
	body_mat.roughness = 0.34
	body_mat.normal_enabled = true
	body_mat.normal_texture = IRON_NORMAL
	body_mat.normal_scale = 0.42
	body_mat.uv1_triplanar = true
	body_mat.uv1_world_triplanar = true

	var key_half := MeshInstance3D.new()
	var km := BoxMesh.new()
	km.size = Vector3(0.11, 0.018, 0.17)
	key_half.mesh = km
	key_half.material_override = body_mat
	_dropped_phone.add_child(key_half)

	var lid_pivot := Node3D.new()
	lid_pivot.position = Vector3(0.0, 0.010, -0.084)
	lid_pivot.rotation.x = -0.72
	_dropped_phone.add_child(lid_pivot)

	var top_half := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.106, 0.014, 0.165)
	top_half.mesh = tm
	top_half.position = Vector3(0.0, 0.0, -0.082)
	top_half.material_override = body_mat
	lid_pivot.add_child(top_half)

	var lcd_mat := StandardMaterial3D.new()
	lcd_mat.albedo_texture = REI_WALLPAPER
	lcd_mat.emission_enabled = true
	lcd_mat.emission_texture = REI_WALLPAPER
	lcd_mat.emission = Color("8fd8ff")
	lcd_mat.emission_energy_multiplier = 1.1
	lcd_mat.roughness = 0.14
	lcd_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var lcd := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.084, 0.132)
	lcd.mesh = qm
	lcd.position = Vector3(0.0, 0.008, -0.080)
	lcd.rotation.x = -PI * 0.5
	lcd.material_override = lcd_mat
	lid_pivot.add_child(lcd)

	var cow_node := MeshInstance3D.new()
	cow_node.name = "PolishCowCharmMesh"
	cow_node.mesh = COW_CHARM_MESH
	cow_node.position = Vector3(0.072, 0.012, -0.058)
	cow_node.scale = Vector3.ONE * 0.048
	cow_node.rotation = Vector3(PI * 0.5, 0.4, 0.25)
	_dropped_phone.add_child(cow_node)

	_phone_glint = OmniLight3D.new()
	_phone_glint.position = Vector3(0.0, 0.22, 0.0)
	_phone_glint.light_color = Color("7ad7ff")
	_phone_glint.light_energy = 0.42
	_phone_glint.omni_range = 1.95
	_phone_glint.omni_attenuation = 1.4
	_dropped_phone.add_child(_phone_glint)

	# Tactile pickup cyan ring pulse on the concrete when P2 grabs the phone
	_phone_pickup_ring = MeshInstance3D.new()
	_phone_pickup_ring.name = "PhonePickupPulseRing"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.18
	ring_mesh.outer_radius = 0.24
	_phone_pickup_ring.mesh = ring_mesh
	_phone_pickup_ring.position = PHONE_POS + Vector3(0.0, 0.025, 0.0)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color("8ce8ff")
	ring_mat.emission_enabled = true
	ring_mat.emission = Color("6be6ff")
	ring_mat.emission_energy_multiplier = 3.2
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_phone_pickup_ring.material_override = ring_mat
	_phone_pickup_ring.hide()
	_props_root.add_child(_phone_pickup_ring)


func _build_p2_walker() -> void:
	if _p2_bridge != null:
		return
	_p2_canvas = CanvasLayer.new()
	_p2_canvas.name = "P2GarageSourceCanvas"
	_p2_canvas.layer = -5
	_p2_canvas.visible = false
	# Disable DreamPlayer's autonomous _physics_process (just like 0-7 rooftop_diner.tscn)
	# so movement_enabled=false never zeros velocity or wipes walk_run_pose between frames!
	_p2_canvas.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_p2_canvas)

	_p2_actor = PLAYER_SCENE.instantiate() as Node2D
	_p2_actor.name = "P2GarageActor"
	_p2_actor.set("twintail_atlas", P2_ATLAS)
	_p2_actor.set("collision_layer", 0)
	_p2_actor.set("collision_mask", 0)
	_p2_actor.set_meta(&"aim_direction_override", Vector2.DOWN)
	_p2_actor.set_process_input(false)
	_p2_actor.set_process_unhandled_input(false)
	_p2_canvas.add_child(_p2_actor)
	_p2_actor.set("movement_enabled", false)
	if _p2_actor.has_method(&"set_attacking_enabled"):
		_p2_actor.call(&"set_attacking_enabled", false)
	if _p2_actor.has_method(&"set_dash_enabled"):
		_p2_actor.call(&"set_dash_enabled", false)
	if _p2_actor.has_method(&"equip_weapon"):
		_p2_actor.call(&"equip_weapon", "", _p2_actor.get("runtime_config"))
	var expr_fx: Node = _p2_actor.get("expression_effect")
	if expr_fx != null:
		expr_fx.process_mode = Node.PROCESS_MODE_PAUSABLE
	_p2_hair_springs.clear()
	var head_part: Node = _p2_actor.get("head_part")
	if head_part != null:
		for strand in head_part.get_children():
			if strand is SIDE_BANGS:
				_p2_hair_springs.append(strand)
	for hide_name: String in ["WeaponRoot", "PlayerHPBar"]:
		var sub := _p2_actor.get_node_or_null(hide_name) as CanvasItem
		if sub != null:
			sub.hide()

	_p2_bridge = DEPTH_BRIDGE_SCENE.instantiate() as Node3D
	_p2_bridge.name = "P2GarageDepthBridge"
	_garage.add_child(_p2_bridge)
	_p2_bridge.set("character_pixel_shadow_enabled", true)
	_p2_bridge.set("office_linear_lighting", RenderingServer.get_current_rendering_method() == "forward_plus")
	var vp := _p2_bridge.get_node("ActorDepthViewport") as SubViewport
	var render_root := _p2_bridge.get_node("ActorDepthViewport/ActorDepthRenderRoot") as Node2D
	_p2_bridge.call(&"configure", _p2_actor, vp, render_root, _p2_canvas)
	_p2_bridge.call(&"set_world_camera", _camera)
	_p2_actor.set_meta(&"depth_visual_bridge", weakref(_p2_bridge))
	_p2_bridge.hide()
	_sync_p2_bridge()


func _sync_p2_bridge() -> void:
	if not is_instance_valid(_p2_actor) or not is_instance_valid(_p2_bridge):
		return
	var offset_v := Vector2.ZERO
	var body_col := _p2_actor.get("body_collision") as Node2D
	if body_col != null:
		offset_v = body_col.position
	_p2_actor.position = Vector2(_p2_world_pos.x, _p2_world_pos.z) * 32.0 - offset_v
	_p2_bridge.set("ground_surface_height", maxf(0.0, _p2_world_pos.y - 0.018))
	if is_instance_valid(_camera):
		_p2_bridge.call(&"set_world_camera", _camera)


func _ensure_dialogue_and_card() -> void:
	if _dialogue == null:
		_dialogue = DIALOGUE_SCRIPT.attach_to(self, &"GarageStoryDialogue")
		_dialogue.process_mode = Node.PROCESS_MODE_INHERIT
		_dialogue.line_started.connect(_on_dialogue_line)
		_dialogue.sequence_finished.connect(_on_dialogue_finished)

	if _phone_card == null:
		_phone_card = PanelContainer.new()
		_phone_card.name = "ReiPhoneInspectCard"
		_phone_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_phone_card.position = Vector2(18.0, 18.0)
		_phone_card.size = Vector2(150.0, 224.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.08, 0.12, 0.94)
		sb.border_width_left = 2
		sb.border_width_right = 2
		sb.border_width_top = 2
		sb.border_width_bottom = 2
		sb.border_color = Color("7bc8f0")
		sb.corner_radius_top_left = 3
		sb.corner_radius_top_right = 3
		sb.corner_radius_bottom_left = 3
		sb.corner_radius_bottom_right = 3
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 7
		sb.content_margin_bottom = 7
		_phone_card.add_theme_stylebox_override(&"panel", sb)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override(&"separation", 5)
		_phone_card.add_child(vbox)

		var header := Label.new()
		header.text = "拾得物 // 银蓝翻盖终端"
		header.add_theme_font_override(&"font", DIALOGUE_FONT.get_font())
		header.add_theme_font_size_override(&"font_size", 9)
		header.add_theme_color_override(&"font_color", Color("9cdbf7"))
		vbox.add_child(header)

		var tex := TextureRect.new()
		tex.texture = REI_WALLPAPER
		tex.custom_minimum_size = Vector2(130.0, 108.0)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		vbox.add_child(tex)

		var msg_box := PanelContainer.new()
		msg_box.name = "UnreadMessagePreview"
		msg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var msg_sb := StyleBoxFlat.new()
		msg_sb.bg_color = Color(0.08, 0.14, 0.21, 0.96)
		msg_sb.border_width_left = 2
		msg_sb.border_width_right = 1
		msg_sb.border_width_top = 1
		msg_sb.border_width_bottom = 1
		msg_sb.border_color = Color("7ed2f2")
		msg_sb.corner_radius_top_left = 2
		msg_sb.corner_radius_top_right = 2
		msg_sb.corner_radius_bottom_left = 2
		msg_sb.corner_radius_bottom_right = 2
		msg_sb.content_margin_left = 6
		msg_sb.content_margin_right = 6
		msg_sb.content_margin_top = 4
		msg_sb.content_margin_bottom = 4
		msg_box.add_theme_stylebox_override(&"panel", msg_sb)
		vbox.add_child(msg_box)

		var msg_vb := VBoxContainer.new()
		msg_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		msg_vb.add_theme_constant_override(&"separation", 2)
		msg_box.add_child(msg_vb)

		var msg_meta := Label.new()
		msg_meta.name = "UnreadMessageHeader"
		msg_meta.text = "未读短信 (1) · 凌晨 02:14"
		msg_meta.add_theme_font_override(&"font", DIALOGUE_FONT.get_font())
		msg_meta.add_theme_font_size_override(&"font_size", 9)
		msg_meta.add_theme_color_override(&"font_color", Color("7ed2f2"))
		msg_vb.add_child(msg_meta)

		var msg_body := Label.new()
		msg_body.name = "UnreadMessageBody"
		msg_body.text = "「老地方等你，别又加到死」"
		msg_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		msg_body.add_theme_font_override(&"font", DIALOGUE_FONT.get_font())
		msg_body.add_theme_font_size_override(&"font_size", 9)
		msg_body.add_theme_color_override(&"font_color", Color("eef7ff"))
		msg_vb.add_child(msg_body)

		var footer := Label.new()
		footer.text = "壁纸：旧CRT主机 · 挂件：涂装小奶牛"
		footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		footer.add_theme_font_override(&"font", DIALOGUE_FONT.get_font())
		footer.add_theme_font_size_override(&"font_size", 9)
		footer.add_theme_color_override(&"font_color", Color("d5e6f2"))
		vbox.add_child(footer)

		_phone_card.hide()
		_dialogue.add_child(_phone_card)


func _apply_p2_expression(expr_key: Variant, fx_key: Variant = null, loop: bool = true) -> void:
	var row := EXPRESSIONS.resolve_row(expr_key if expr_key != null else &"neutral", true)
	var fx_override := -2
	if fx_key != null:
		fx_override = EXPRESSIONS.resolve_fx_row(fx_key)
	var eff_fx := fx_override if fx_override >= -1 else (EXPRESSIONS.TWINTAIL_EFFECT_ROWS[row] if row >= 0 else -1)
	_last_p2_expr_row = row
	_last_p2_fx_row = eff_fx
	if is_instance_valid(_p2_actor) and _p2_actor.has_method(&"play_character_expression"):
		_p2_actor.call(&"play_character_expression", row, loop, fx_override)
	if is_instance_valid(_driver_seat) and _driver_seat.has_method(&"apply_story_expression"):
		_driver_seat.call(&"apply_story_expression", expr_key, fx_key, loop)


func _set_p2_speech(elapsed: float) -> void:
	if is_instance_valid(_p2_actor) and _p2_actor.has_method(&"set_dialogue_speech_time"):
		_p2_actor.call(&"set_dialogue_speech_time", elapsed)
	if is_instance_valid(_driver_seat) and _driver_seat.has_method(&"set_dialogue_speech_time"):
		_driver_seat.call(&"set_dialogue_speech_time", elapsed)


func _apply_employee_expression(expr_key: Variant, fx_key: Variant = null, loop: bool = true) -> void:
	if not is_instance_valid(_employee):
		return
	var norm := str(expr_key if expr_key != null else &"neutral").strip_edges().to_lower()
	match norm:
		"angry", "stern", "annoyed", "fierce", "tired", "gloom":
			_employee.eyes = SHEET_ACTOR.Eyes.HALF
		"closed", "sigh":
			_employee.eyes = SHEET_ACTOR.Eyes.CLOSED
		"shocked", "panic":
			_employee.eyes = SHEET_ACTOR.Eyes.OPEN
		_:
			_employee.eyes = SHEET_ACTOR.Eyes.AUTO
	if is_instance_valid(_employee_fx):
		var resolved: Variant = fx_key
		if resolved == null and norm in ["", "neutral", "normal", "none", "clear"]:
			resolved = -1
		elif resolved == null:
			resolved = norm
		_employee_fx.play_effect(resolved, loop)


func _start_briefing_dialogue() -> void:
	_play_garage_dialogue(&"Prologue_09_Garage", {
		&"look_at": _set_shot,
		&"look_at_phone": _set_phone_shot,
		&"crew_react_p2_sneak": _crew_reacts,
		&"walk_to_phone": _walk_to_phone,
		&"show_phone_card": _show_phone_card,
		&"hide_card_return_cab": _return_to_cab,
		&"reboard": _finish_p2_reboard,
		&"employee_return": _walk_employee_back,
		&"peel_out": _request_peel_out,
	})


func _play_garage_dialogue(node_title: StringName, cues: Dictionary) -> bool:
	var anchors := {
		&"employee": func() -> Vector3:
			return _employee.global_position + Vector3(0.0, 1.32, 0.0),
		&"crew": func() -> Vector3:
			return CREW_LEAD_POS + Vector3(0.0, 1.32, 0.0),
		&"p2": func() -> Vector3:
			if _p2_walking:
				return _p2_world_pos + Vector3(0.0, 1.34, 0.0)
			return _cab.global_position + Vector3(0.0, 1.32, -0.35),
	}
	var actors := {
		&"p2": {
			"apply": Callable(self, &"_apply_p2_expression"),
			"speech": Callable(self, &"_set_p2_speech"),
		},
		&"employee": {
			"apply": Callable(self, &"_apply_employee_expression"),
		},
	}
	return _dialogue.play_yarn(node_title, _camera, anchors, actors, cues)


func _on_dialogue_line(line_id: StringName, line: Dictionary) -> void:
	if _employee_aftermath_active:
		return
	# Keep formal top-down camera angle while zooming in & tracking P2 whenever she is moving outside!
	var sp := StringName(line.get("speaker", &""))
	var target_fov := FOV_DIALOGUE
	var focus := _dialogue_focus
	match line_id:
		&"p2_step_out":
			_track_p2_camera = true
			_track_p2_fov = FOV_TRACK_P2
			focus = Vector3(_p2_world_pos.x, 0.0, _p2_world_pos.z)
			target_fov = FOV_TRACK_P2
		&"p2_notice_glint":
			_track_p2_camera = true
			_track_p2_fov = FOV_TIGHT
			focus = Vector3(_p2_world_pos.x, 0.0, _p2_world_pos.z)
			target_fov = FOV_TIGHT
		&"p2_recognize_rei", &"p2_branch_rei", &"p2_branch_hide":
			_track_p2_camera = false
			focus = PHONE_POS + Vector3(-0.08, 0.0, -0.10)
			target_fov = FOV_TIGHT
		&"p2_pocket_silent":
			# Continuously track P2 all the way back around the cab!
			_track_p2_camera = true
			_track_p2_fov = FOV_TRACK_P2
			focus = Vector3(_p2_world_pos.x, 0.0, _p2_world_pos.z)
			target_fov = FOV_TRACK_P2
		&"emp_rushes_back":
			if not _p2_reboarding:
				_track_p2_camera = false
				focus = GARAGE_STOP + Vector3(0.0, 0.0, 0.85)
				target_fov = FOV_DIALOGUE
		&"p2_sorry_urgent":
			_track_p2_camera = false
			focus = GARAGE_STOP + Vector3(0.0, 0.0, 0.45)
			target_fov = FOV_TIGHT
		_:
			_track_p2_camera = false
			if sp == &"employee" and is_instance_valid(_employee):
				focus = Vector3(_employee.global_position.x, 0.0, _employee.global_position.z)
			elif sp == &"crew":
				focus = Vector3(CREW_LEAD_POS.x + 0.35, 0.0, CREW_LEAD_POS.z - 0.3)
			elif sp == &"p2":
				focus = Vector3(_p2_world_pos.x, 0.0, _p2_world_pos.z) if _p2_walking else GARAGE_STOP
	_dialogue_focus = focus
	_dialogue_fov = target_fov
	if not _track_p2_camera:
		_apply_camera_goal(focus, target_fov, 4.6, 3.8)


func _set_shot(_x: float, _y: float, _z: float, target_x: float, _target_y: float, target_z: float) -> void:
	# Honor Yarn focus coordinates while never abandoning P2 mid-reboard!
	_dialogue_focus = Vector3(target_x, 0.0, target_z)
	_dialogue_fov = FOV_DIALOGUE
	if _track_p2_camera and (_p2_walking or _p2_reboarding):
		return
	_apply_camera_goal(_dialogue_focus, _dialogue_fov, 4.6, 3.6)


func _set_phone_shot(_x: float, _y: float, _z: float, dx: float, _dy: float, dz: float) -> void:
	_dialogue_focus = Vector3(PHONE_POS.x + dx, 0.0, PHONE_POS.z + dz)
	_dialogue_fov = FOV_TIGHT
	if _track_p2_camera and _p2_walking:
		_track_p2_fov = FOV_TIGHT
		return
	_apply_camera_goal(_dialogue_focus, _dialogue_fov, 5.0, 4.0)


func _driver_sill_world() -> Vector3:
	if is_instance_valid(_cab):
		return _cab.to_global(_cab.get("driver_sill") as Vector3)
	return Vector3(7.15, 0.36, 5.73)


func _driver_stand_world() -> Vector3:
	if is_instance_valid(_cab):
		var p: Vector3 = _cab.to_global(_cab.get("driver_stand") as Vector3)
		p.y = 0.018
		return p
	return Vector3(7.15, 0.018, 5.15)


func _tween_driver_door(to_val: float, dur: float, play_sfx: bool = true) -> void:
	if not is_instance_valid(_cab) or not _cab.has_method(&"set_driver_door"):
		return
	var cur := float(_cab.call(&"get_driver_door_fraction"))
	if absf(cur - to_val) < 0.01:
		return
	if play_sfx:
		if to_val > cur and is_instance_valid(_door_open_player):
			_door_open_player.play()
		elif to_val < cur and is_instance_valid(_door_close_player):
			_door_close_player.play()
	if _door_tween and _door_tween.is_valid():
		_door_tween.kill()
	_door_tween = create_tween()
	_door_tween.tween_method(_cab.set_driver_door, cur, to_val, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _crew_reacts() -> void:
	_crew_lead.play(&"wait")
	if is_instance_valid(_fallen_guard):
		_fallen_guard.play(&"rest")
	_begin_p2_sneak_out()


func _begin_p2_sneak_out() -> void:
	if _p2_exited:
		return
	_p2_exited = true
	_p2_seated_done = false
	_p2_reboarding = false
	if _timeline and _timeline.is_valid():
		_timeline.kill()

	var sill := _driver_sill_world()
	var stand := _driver_stand_world()
	var seat_hip: Vector3 = _cab.get("driver_seat_local") if is_instance_valid(_cab) else Vector3(0.20, -0.22, -0.03)
	var sill_slide_hip := seat_hip + Vector3(0.56, 0.16, 0.14)

	_tween_driver_door(1.0, 0.42, true)

	_timeline = create_tween()
	_timeline.tween_interval(0.20)
	_timeline.tween_method(func(w: float):
		if is_instance_valid(_driver_seat):
			_driver_seat.set("seat_hip", seat_hip.lerp(sill_slide_hip, w)),
		0.0, 1.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_timeline.tween_callback(func():
		if is_instance_valid(_driver_seat):
			_driver_seat.hide()
			_driver_seat.set("seat_hip", seat_hip)
		_p2_walking = true
		_p2_world_pos = sill
		_p2_prev_world_pos = sill
		if is_instance_valid(_p2_actor):
			_p2_actor.set_meta(&"aim_direction_override", Vector2.UP)
			_p2_actor.set("last_move_direction", Vector2.UP)
		_sync_p2_bridge()
		if is_instance_valid(_p2_bridge):
			_p2_bridge.show())
	_timeline.tween_method(func(w: float):
		var p := sill.lerp(stand, w)
		p.y = lerpf(sill.y, 0.018, pow(w, 1.35)) + sin(w * PI) * 0.06
		_p2_world_pos = p
		if is_instance_valid(_p2_actor):
			var vel := (stand - sill) / 0.36
			_p2_actor.set("velocity", Vector2(vel.x, vel.z) * 32.0 if w < 0.96 else Vector2.ZERO)
		_sync_p2_bridge(),
		0.0, 1.0, 0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_append_p2_walk_segment(stand, Vector3(9.35, 0.018, 5.40), 0.70)
	_timeline.tween_callback(func():
		if is_instance_valid(_p2_actor):
			_p2_actor.set("velocity", Vector2.ZERO)
			_p2_actor.set_meta(&"aim_direction_override", Vector2.DOWN)
		_sync_p2_bridge())


func _walk_to_phone(duration: float) -> void:
	if not _p2_walking:
		if is_instance_valid(_driver_seat):
			_driver_seat.hide()
		_p2_walking = true
		_p2_world_pos = _driver_stand_world()
		_p2_prev_world_pos = _p2_world_pos
		_sync_p2_bridge()
		if is_instance_valid(_p2_bridge):
			_p2_bridge.show()
	_track_p2_camera = true
	_track_p2_fov = FOV_TIGHT
	var dest := PHONE_POS + Vector3(0.24, 0.0, -0.22)
	dest.y = 0.018
	var pts: Array[Vector3] = []
	if _p2_world_pos.z < 5.9:
		pts.append(Vector3(9.55, 0.018, 5.65))
	if _p2_world_pos.z < 7.9:
		pts.append(Vector3(9.55, 0.018, 7.95))
	pts.append(dest)
	_walk_p2_path(pts, maxf(0.65, duration))


func _show_phone_card() -> void:
	if _timeline and _timeline.is_valid():
		_timeline.kill()
	_p2_world_pos = PHONE_POS + Vector3(0.24, 0.0, -0.22)
	_p2_world_pos.y = 0.018
	if is_instance_valid(_p2_actor):
		_p2_actor.set("velocity", Vector2.ZERO)
		_p2_actor.set_meta(&"aim_direction_override", Vector2.DOWN)
	_sync_p2_bridge()

	# Play animated crouch -> reach down -> grab & lift 3D phone -> inspect!
	_play_phone_pickup_motion()

	if is_instance_valid(_phone_card):
		_phone_card.show()
		_phone_card.modulate.a = 0.0
		var ctw := create_tween()
		ctw.tween_interval(0.26)
		ctw.tween_property(_phone_card, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE)


func _play_phone_pickup_motion() -> void:
	if _pickup_tween and _pickup_tween.is_valid():
		_pickup_tween.kill()
	_pickup_active = true
	_phone_held = false
	_pickup_crouch = 0.0
	_pickup_tilt = 0.0
	_pickup_rhand = Vector2.ZERO
	_pickup_lhand = Vector2.ZERO

	var hold_pos := _p2_world_pos + Vector3(-0.10, 0.62, 0.16)
	_pickup_tween = create_tween()
	# 1. Crouch down & reach right hand toward the glowing blue phone on the concrete.
	_pickup_tween.tween_method(func(w: float):
		_pickup_crouch = lerpf(0.0, 5.8, w)
		_pickup_tilt = lerpf(0.0, -0.24, w)
		_pickup_rhand = Vector2(lerpf(0.0, -5.5, w), lerpf(0.0, 8.8, w))
		_pickup_lhand = Vector2(lerpf(0.0, 2.2, w), lerpf(0.0, 2.0, w)),
		0.0, 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# 2. Grab contact pulse + foley click!
	_pickup_tween.tween_callback(func():
		_phone_held = true
		if is_instance_valid(_foley_player):
			_foley_player.play()
		if is_instance_valid(_phone_pickup_ring):
			_phone_pickup_ring.scale = Vector3.ONE * 0.45
			_phone_pickup_ring.show()
			var rtw := create_tween()
			rtw.set_parallel(true)
			rtw.tween_property(_phone_pickup_ring, "scale", Vector3.ONE * 1.9, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			var rmat := _phone_pickup_ring.material_override as StandardMaterial3D
			if rmat != null:
				rmat.albedo_color.a = 0.9
				rtw.tween_property(rmat, "albedo_color:a", 0.0, 0.28)
			rtw.chain().tween_callback(_phone_pickup_ring.hide))
	# 3. Straighten up while smoothly lifting the glowing 3D phone into P2's hands at chest height!
	_pickup_tween.tween_method(func(w: float):
		_pickup_crouch = lerpf(5.8, 0.0, w)
		_pickup_tilt = lerpf(-0.24, 0.0, w)
		_pickup_rhand = Vector2(lerpf(-5.5, -2.0, w), lerpf(8.8, -2.6, w))
		_pickup_lhand = Vector2(lerpf(2.2, 2.0, w), lerpf(2.0, -2.0, w))
		if is_instance_valid(_dropped_phone):
			_dropped_phone.position = PHONE_POS.lerp(hold_pos, w)
			_dropped_phone.rotation.x = lerpf(0.0, 0.55, w)
			_dropped_phone.scale = Vector3.ONE * lerpf(1.0, 1.25, w),
		0.0, 1.0, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _return_to_cab(duration: float) -> void:
	if is_instance_valid(_phone_card):
		_phone_card.hide()
	if _pickup_tween and _pickup_tween.is_valid():
		_pickup_tween.kill()
	# Quick pocket-tuck gesture + phone snap close foley!
	_pickup_tween = create_tween()
	_pickup_tween.tween_method(func(w: float):
		_pickup_crouch = 0.0
		_pickup_tilt = 0.0
		_pickup_rhand = Vector2(lerpf(-2.0, 0.0, w), lerpf(-2.6, 0.0, w))
		_pickup_lhand = Vector2(lerpf(2.0, 0.0, w), lerpf(-2.0, 0.0, w))
		if is_instance_valid(_dropped_phone) and _dropped_phone.visible:
			_dropped_phone.scale = Vector3.ONE * lerpf(1.25, 0.15, w),
		0.0, 1.0, 0.14)
	_pickup_tween.tween_callback(func():
		_pickup_active = false
		_phone_held = false
		if is_instance_valid(_dropped_phone):
			_dropped_phone.hide())

	if is_instance_valid(_foley_player):
		_foley_player.play()

	# LOCK camera continuously onto P2 as she sprints back around the cab!
	_track_p2_camera = true
	_track_p2_fov = FOV_TRACK_P2
	var stand := _driver_stand_world()
	var pts: Array[Vector3] = [
		Vector3(9.55, 0.018, 7.95),
		Vector3(9.55, 0.018, 5.50),
		stand,
	]
	_walk_p2_path(pts, maxf(0.85, duration))


func _finish_p2_reboard() -> void:
	if _p2_reboarding or _p2_seated_done:
		return
	_p2_reboarding = true
	_track_p2_camera = true
	_track_p2_fov = FOV_TRACK_P2
	if _timeline and _timeline.is_valid():
		_timeline.kill()

	var stand := _driver_stand_world()
	var sill := _driver_sill_world()
	var seat_hip: Vector3 = _cab.get("driver_seat_local") if is_instance_valid(_cab) else Vector3(0.20, -0.22, -0.03)
	var sill_slide_hip := seat_hip + Vector3(0.56, 0.16, 0.14)

	_timeline = create_tween()
	var cur := _p2_world_pos
	if cur.z > 6.0:
		_append_p2_walk_segment(cur, Vector3(9.55, 0.018, 5.50), 0.34)
		cur = Vector3(9.55, 0.018, 5.50)
	if cur.distance_to(stand) > 0.25:
		_append_p2_walk_segment(cur, stand, clampf(cur.distance_to(stand) / 3.2, 0.18, 0.42))

	# Step UP smoothly from garage floor onto the left gullwing sill while camera follows!
	_timeline.tween_method(func(w: float):
		var p := stand.lerp(sill, w)
		p.y = lerpf(0.018, sill.y, pow(w, 0.78)) + sin(w * PI) * 0.05
		_p2_world_pos = p
		if is_instance_valid(_p2_actor):
			var vel := (sill - stand) / 0.30
			_p2_actor.set("velocity", Vector2(vel.x, vel.z) * 32.0)
			_p2_actor.set_meta(&"aim_direction_override", Vector2.DOWN)
		_sync_p2_bridge(),
		0.0, 1.0, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Seamless handoff into driver seat, slide into wheel, close left gullwing, then pan smoothly to frame cab + employee!
	_timeline.tween_callback(func():
		_p2_walking = false
		_pickup_active = false
		if is_instance_valid(_p2_actor):
			_p2_actor.set("velocity", Vector2.ZERO)
		if is_instance_valid(_p2_bridge):
			_p2_bridge.hide()
			_p2_bridge.set("ground_surface_height", 0.0)
		if is_instance_valid(_driver_seat):
			_driver_seat.set("seat_hip", sill_slide_hip)
			_driver_seat.show())
	_timeline.tween_method(func(w: float):
		if is_instance_valid(_driver_seat):
			_driver_seat.set("seat_hip", sill_slide_hip.lerp(seat_hip, w)),
		0.0, 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_timeline.tween_callback(func():
		_p2_seated_done = true
		_p2_reboarding = false
		_track_p2_camera = false
		_tween_driver_door(0.0, 0.34, true)
		_apply_camera_goal(GARAGE_STOP + Vector3(0.0, 0.0, 0.75), FOV_DIALOGUE, 4.6, 3.6))


func _walk_p2_path(waypoints: Array[Vector3], total_dur: float) -> void:
	if _timeline and _timeline.is_valid():
		_timeline.kill()
	if waypoints.is_empty():
		return
	var segs: Array[Array] = []
	var prev := _p2_world_pos
	var total_dist := 0.0
	for pt in waypoints:
		var d := prev.distance_to(pt)
		if d > 0.03:
			segs.append([prev, pt, d])
			total_dist += d
			prev = pt
	if segs.is_empty():
		return
	_timeline = create_tween()
	for seg in segs:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var d: float = seg[2]
		var seg_dur := maxf(0.10, total_dur * (d / maxf(0.01, total_dist)))
		_append_p2_walk_segment(a, b, seg_dur)
	_timeline.tween_callback(func():
		if is_instance_valid(_p2_actor):
			_p2_actor.set("velocity", Vector2.ZERO)
			_p2_actor.set_meta(&"aim_direction_override", Vector2.DOWN)
		_sync_p2_bridge())


func _append_p2_walk_segment(start: Vector3, dest: Vector3, dur: float) -> void:
	var move_vec := Vector2(dest.x - start.x, dest.z - start.z)
	var aim_dir := move_vec.normalized() if move_vec.length_squared() > 0.001 else Vector2.DOWN
	_timeline.tween_callback(func():
		if is_instance_valid(_p2_actor):
			_p2_actor.set("last_move_direction", aim_dir)
			_p2_actor.set_meta(&"aim_direction_override", aim_dir))
	_timeline.tween_method(func(t: float):
		_p2_world_pos = start.lerp(dest, t)
		if is_instance_valid(_p2_actor):
			var vel := (dest - start) / maxf(0.05, dur)
			_p2_actor.set("velocity", Vector2(vel.x, vel.z) * 32.0 if t < 0.97 else Vector2.ZERO)
		_sync_p2_bridge(),
		0.0, 1.0, dur)


func _walk_employee_back() -> void:
	if not is_instance_valid(_employee):
		return
	if _employee_walk_tween and _employee_walk_tween.is_valid():
		_employee_walk_tween.kill()
	var start := _employee.global_position
	var finish := EMPLOYEE_RETURN_POS
	_employee.face_right = finish.x > start.x
	_employee.face_away = true
	_employee.walk_speed_scale = 1.0
	_employee.play(&"walk")
	_employee_walk_tween = create_tween()
	_employee_walk_tween.tween_method(func(t: float):
		_employee.global_position = start.lerp(finish, t)
		if t > 0.80:
			_employee.walk_speed_scale = lerpf(1.0, 0.20, (t - 0.80) / 0.20),
		0.0, 1.0, 0.90).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_employee_walk_tween.tween_callback(func():
		_employee.global_position = finish
		_employee.walk_speed_scale = 0.0
		_employee.face_away = true
		_employee.play(&"wave"))


func _request_peel_out() -> void:
	# Fast-forward can finish the last line while the passenger is still
	# walking back. Let him reach the side of the cab before it pulls away.
	if _employee_walk_tween and _employee_walk_tween.is_running():
		_employee_walk_tween.finished.connect(_trigger_peel_out, CONNECT_ONE_SHOT)
		return
	_trigger_peel_out()


func _trigger_peel_out() -> void:
	if _timeline and _timeline.is_valid():
		_timeline.kill()
	if _pickup_tween and _pickup_tween.is_valid():
		_pickup_tween.kill()
	_p2_walking = false
	_p2_reboarding = false
	_p2_seated_done = true
	_track_p2_camera = false
	_pickup_active = false
	if is_instance_valid(_p2_bridge):
		_p2_bridge.hide()
		_p2_bridge.set("ground_surface_height", 0.0)
	if is_instance_valid(_driver_seat):
		if is_instance_valid(_cab):
			_driver_seat.set("seat_hip", _cab.get("driver_seat_local"))
		_driver_seat.show()
	_tween_driver_door(0.0, 0.14, true)
	if is_instance_valid(_cab) and _cab.has_method(&"set_passenger_door"):
		if float(_cab.call(&"get_passenger_door_fraction")) > 0.01:
			var ptw := create_tween()
			ptw.tween_method(_cab.set_passenger_door, float(_cab.call(&"get_passenger_door_fraction")), 0.0, 0.14)

	if is_instance_valid(_boost_player):
		_boost_player.play()
	if is_instance_valid(_engine_player):
		_engine_player.play()
	if is_instance_valid(_employee):
		_employee.face_away = true
		_employee.play(&"flinch")
		_apply_employee_expression(&"shocked", &"fierce", false)
	if is_instance_valid(_crew_lead):
		_crew_lead.play(&"flinch")

	_apply_camera_goal(PEEL_LAUNCH_FOCUS, FOV_WIDE, 14.0, 14.0)
	_camera_shake.play(0.15, 0.36)
	_peel_out_active = true
	_peel_elapsed = 0.0
	_peel_launch_burst = false
	_peel_prev_pos = _cab.position if is_instance_valid(_cab) else GARAGE_STOP
	if is_instance_valid(_drift_fx):
		_drift_fx.call(&"break_trails")


func _start_employee_exit_step() -> void:
	if not is_instance_valid(_employee):
		return
	var toward_exit := PEEL_EXIT_POSITION - _employee.global_position
	toward_exit.y = 0.0
	var step_end := _employee.global_position + toward_exit.normalized() * EMPLOYEE_EXIT_STEP
	_employee.face_away = true
	_employee.walk_speed_scale = 0.80
	_employee.play(&"run")
	_apply_employee_expression(&"neutral", &"none", false)
	_employee_walk_tween = create_tween()
	var step := _employee_walk_tween.tween_property(_employee, "global_position", step_end, EMPLOYEE_STEP_SECONDS)
	step.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_employee_walk_tween.tween_callback(func() -> void:
		_employee.walk_speed_scale = 0.0
		_employee.play(&"wait"))


func _begin_employee_aftermath() -> void:
	if not is_instance_valid(_employee):
		_finish_garage_drama()
		return
	_employee_aftermath_active = true
	_frame_employee_aftermath(FOV_EMPLOYEE_AFTERMATH)

	# The employee has already stopped by the time the cab leaves frame.
	_timeline = create_tween()
	_timeline.tween_property(_engine_player, "volume_db", -48.0, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_timeline.parallel().tween_callback(_engine_player.stop).set_delay(0.52)
	_timeline.parallel().tween_interval(EMPLOYEE_SHOT_SETTLE)
	_timeline.tween_callback(_start_employee_aftermath_dialogue)


func _frame_employee_aftermath(fov: float) -> void:
	# The employee's pixel card is aligned to camera up. Aim at its centre
	# rather than at the character's ground point.
	var centre := _employee.global_position + _camera.global_basis.y.normalized() * EMPLOYEE_BODY_CENTER
	_apply_camera_goal(centre, fov, 13.0, 10.0)


func _start_employee_aftermath_dialogue() -> void:
	if not _play_garage_dialogue(EMPLOYEE_AFTERMATH_NODE, {&"employee_turn_to_crew": _turn_employee_to_crew}):
		_finish_garage_drama()


func _turn_employee_to_crew() -> void:
	var direction := _camera.global_basis.inverse() * (CREW_LEAD_POS - _employee.global_position)
	_employee.face_right = direction.x > 0.0
	_employee.face_away = direction.z < -absf(direction.x)
	if is_instance_valid(_crew_lead):
		_crew_lead.face_right = not _employee.face_right
		_crew_lead.play(&"wait")
		_frame_employee_aftermath(FOV_EMPLOYEE_AND_CREW)


func _on_dialogue_finished(_last_line_id: StringName) -> void:
	if not _employee_aftermath_active:
		return
	_timeline = create_tween()
	_timeline.tween_interval(EMPLOYEE_FINAL_HOLD)
	_timeline.tween_callback(_finish_garage_drama)


func _finish_garage_drama() -> void:
	if not _active:
		return
	_active = false
	_employee_aftermath_active = false
	if not bool(_root.get("story_mode")):
		_dialogue.play_letterbox_transition(false)
	drama_finished.emit()
