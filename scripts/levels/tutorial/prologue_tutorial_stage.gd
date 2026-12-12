extends Node
## Horizontal Tutorial controller embedded inside PrologueWorld with 3-beat range + 0-1 hard cut.

signal beat_completed(beat_index: int)
signal beat2_subliminal_flash_started
signal beat2_subliminal_flash_ended
signal hard_cut_completed
signal monitor_destroyed
signal punchline_started
signal punchline_cut_off
signal target_board_raised_signal
signal camera_pushed_in(step: int, target_fov: float)

enum Stage {
	INTRO,
	JUMP_CALL,
	JUMP_TEST,
	JUMP_DONE,
	RANGE_CALL,
	RANGE_PICKUP,
	RANGE_BEAT_1,
	RANGE_BEAT_2,
	RANGE_BEAT_3,
	MAINTENANCE_ORDERS,
	FINISHED,
}

enum RunwayState {
	IDLE,
	ARMED,
	TIMING,
	FAULT,
	PASSED,
}

const FACILITY := preload("res://scripts/levels/tutorial/tutorial_horizontal_facility.gd")
const MONITOR_FEED := preload("res://scripts/levels/tutorial/tutorial_monitor_feed.gd")
const MONITOR_TARGET := preload("res://scripts/levels/tutorial/tutorial_monitor_target.gd")
const CRT_INTRO := preload("res://scripts/levels/tutorial/tutorial_crt_intro.gd")
const TV_SPEECH_AUDIO := preload("res://scripts/levels/tutorial/tutorial_tv_speech_audio.gd")
const INTERACTION_RESOLVER := preload("res://scripts/dream/dream_interaction_resolver.gd")
const WEAPON_PICKUP_SCENE := preload("res://scenes/dream/world_weapon_pickup.tscn")
const MANNEQUIN_SCENE := preload("res://scenes/story/TrainingMannequin.tscn")
const CONTROL_HINT_SCENE := preload("res://scenes/ui/tutorial_control_hint.tscn")
const INTERACTION_KEY_HINT := preload("res://scripts/ui/interaction_key_hint.gd")
const SPEECH := preload("res://scripts/ui/dialogue/speech_bubble_host.gd")
const CRISP_FONT := preload("res://scripts/ui/crisp_interaction_font.gd")
const SFX := preload("res://scripts/audio/sfx_manager.gd")

const MECHANICS := preload("res://scripts/audio/mechanical_audio.gd")
const STREAM_ARM_LOWER := preload("res://sfx/tutorial/arm_lower_motor.res")
const STREAM_ARM_LATCH := preload("res://sfx/tutorial/arm_lower_latch.res")
const STREAM_TARGET_RAISE := preload("res://sfx/tutorial/target_raise.res")
const STREAM_WOOD_SHATTER := preload("res://sfx/wood_shatter.wav")
const STREAM_DING := preload("res://sfx/elevator_candidates/ding_bright_single.wav")
const STREAM_GOLF_CLAP := preload("res://sfx/golf_clap.wav")
const STREAM_APPLAUSE := preload("res://sfx/audience_applause.wav")
const STREAM_STATIC := preload("res://sfx/preview/screen_wall_static.res")
const STREAM_BUZZ := preload("res://sfx/computer_fault_candidates/clip_06_psu_buzz.wav")
const STREAM_CRT_OFF := preload("res://sfx/preview/screen_wall_power_off.wav")
const STREAM_TAPE_BRAKE := preload("res://sfx/vinyl_scratch_brake.wav")

const CONTROL_HINTS := {
	&"pickup": "靠近武器柜拿取手枪",
	&"shoot": "左键瞄准假人开火",
}

const PICKUP_RADIUS := 60.0
const GUIDE_SPEECH_DELAY := 0.22
const TARGET_BOARD_MAX_HP := 30.0
const SHOT_CAMERA_FOV_STEPS: Array[float] = [35.0, 31.0, 27.5, 24.5, 23.0]
const SHOT_AIM_SCALE_STEPS: Array[float] = [1.0, 0.72, 0.48, 0.28, 0.22]
const RUNWAY_WINDOW_SECONDS := 0.34
const RUNWAY_FAULT_FLASH_SECONDS := 0.65

var world: Node3D
var facility: FACILITY
var stage := Stage.INTRO

var talked := false
var dashed := false
var picked := false
var intro_handoff_ready := false
var visited: Array[bool] = [false, false, false]
var room_entered: Array[bool] = [true, false, false]
var vacated: Array[bool] = [false, false, false]
var sealed: Array[bool] = [false, false, false]
var lights_retired: Array[bool] = [false, false, false]
var room_revealed: Array[bool] = [true, false, false]
var room_tv_spoke: Array[bool] = [true, false, false]
var _auto_dialogue_started: Array[bool] = [false, false, false]
var _monitor_room := 0
var _lowering_monitor_room := -1

var dialogue_busy := false
var call_elapsed := 0.0
var sample_was_dashing := false
var dash_origin := Vector2.ZERO
var runway_state: int = RunwayState.IDLE
var _runway_timer := 0.0
var _runway_fault_left := 0.0
var _runway_rolled_through := false
var _runway_reached_finish_in_time := false
var interaction_consumed_until_release := false

var pickup: Node2D
var training_target: Node2D
var _target_bridge: Node3D
var _target_layers: Array = []
var _recoil: Tween
var _active_beat := 0
var _board_hits_taken := 0
var _shot_push_step := 0
var _beat2_flashing := false
var _hard_cut_done := false
var _suppress_player_projectile_frame := -1
var _monitor_absorbed_muzzle := false
var _third_shot_on_board := false
var _range_blackout_active := false
var range_monitor: MONITOR_TARGET

var crt_intro: Node
var monitor_feed: Node
var interaction_resolver: DreamInteractionResolver
var dialogue_controller: DreamDialogueController
var tv_speech_audio: TV_SPEECH_AUDIO
var active_terminal: Node2D
var _tv_speech_room := -1

var ui_layer: CanvasLayer
var talk_prompt: DreamDialogueBubble
var dialogue_bubble: DreamDialogueBubble
var control_hint: Control
var pickup_key_hint: INTERACTION_KEY_HINT

var _shown_control_hints: Dictionary = {}
var _active_control_hint: StringName = &""
var _signature: Array = []

var _sfx_wood: AudioStreamPlayer
var _sfx_board_pop: AudioStreamPlayer3D
var _arm_lower_motor: AudioStreamPlayer3D
var _arm_lower_latch: AudioStreamPlayer3D
var _sfx_ding: AudioStreamPlayer
var _sfx_clap: AudioStreamPlayer
var _sfx_glitch: AudioStreamPlayer
var _punch_applause: AudioStreamPlayer
var _punch_voice: AudioStreamPlayer
var _punch_buzz: AudioStreamPlayer
var _punch_cutoff: AudioStreamPlayer
var _punch_brake: AudioStreamPlayer


func setup(owner_world: Node3D) -> void:
	world = owner_world
	name = "PrologueTutorialStage"
	facility = FACILITY.new()
	facility.build(world)
	for room in facility.tv_stations.size():
		var arm: Node3D = facility.tv_stations[room].display_arm
		arm.travel_started.connect(_on_monitor_travel_started.bind(room))
		arm.latched.connect(_on_monitor_latched.bind(room))

	_setup_ui()
	_setup_audio()
	range_monitor = MONITOR_TARGET.new()
	range_monitor.configure(world, facility.tv_stations[2])
	range_monitor.shattered.connect(_black_out_range)
	range_monitor.shatter_presented.connect(func(): monitor_destroyed.emit())
	_setup_dialogue()
	_setup_interaction()
	_spawn_pickup()
	world.player.weapon_drop_requested.connect(_on_training_weapon_dropped)
	call_deferred("_setup_monitor_feed")

	world.player.configure_weapon("", world.config, {})
	world.player.set_meta(&"tutorial_loan_weapon", true)
	world.player.global_position = FACILITY.PLAYER_SPAWN

	crt_intro = CRT_INTRO.new()
	add_child(crt_intro)
	crt_intro.setup(world, facility.tv_stations[0], facility.tv_stations[1], facility.air_dust)
	crt_intro.early_control_unlocked.connect(func():
		if not _hard_cut_done:
			_sync_progression(true))
	crt_intro.pullback_landed.connect(func():
		if _hard_cut_done:
			return
		talked = true
		if stage == Stage.INTRO:
			stage = Stage.JUMP_CALL
		_sync_progression(true))
	crt_intro.handoff_ready.connect(func():
		if _hard_cut_done:
			return
		intro_handoff_ready = true
		_sync_progression(true))

	_sync_progression(true)


func _setup_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "TutorialUI"
	ui_layer.layer = 62
	add_child(ui_layer)

	talk_prompt = SPEECH.mount(ui_layer, &"TalkPrompt")
	dialogue_bubble = SPEECH.mount(ui_layer)

	control_hint = CONTROL_HINT_SCENE.instantiate()
	control_hint.name = "ControlHint"
	ui_layer.add_child(control_hint)
	pickup_key_hint = INTERACTION_KEY_HINT.new()
	pickup_key_hint.name = "PickupKeyHint"
	ui_layer.add_child(pickup_key_hint)


func _setup_audio() -> void:
	_sfx_wood = _make_player("WoodShatterAudio", STREAM_WOOD_SHATTER, &"SFX", -8.0, 1.15)
	_sfx_board_pop = MECHANICS.voice(self, &"TargetBoardPopAudio", STREAM_TARGET_RAISE, Vector3.ZERO, -15.147385, 27.0)
	_arm_lower_motor = MECHANICS.voice(self, &"MonitorLowerMotorAudio", STREAM_ARM_LOWER, Vector3.ZERO, -18.747385, 25.0)
	_arm_lower_latch = MECHANICS.voice(self, &"MonitorLowerLatchAudio", STREAM_ARM_LATCH, Vector3.ZERO, -18.547385, 25.0)
	for voice: AudioStreamPlayer3D in [_sfx_board_pop, _arm_lower_motor, _arm_lower_latch]:
		voice.process_mode = Node.PROCESS_MODE_PAUSABLE
	_sfx_ding = _make_player("CalibDingAudio", STREAM_DING, &"UI", -5.0, 1.0)
	_sfx_clap = _make_player("CalibClapAudio", STREAM_GOLF_CLAP, &"UI", -8.0, 1.0)
	_sfx_glitch = _make_player("FlashGlitchAudio", STREAM_STATIC, &"UI", -10.0, 1.25)

	_punch_applause = _make_player("PunchlineApplause", STREAM_APPLAUSE, &"UI", -5.0, 1.04)
	_punch_voice = _make_player("PunchlineVoiceStatic", STREAM_STATIC, &"UI", -16.0, 1.18)
	_punch_buzz = _make_player("PunchlineBuzz", STREAM_BUZZ, &"UI", -26.0, 1.0)
	_punch_cutoff = _make_player("PunchlineCutoff", STREAM_CRT_OFF, &"UI", -4.0, 1.0)
	_punch_brake = _make_player("PunchlineBrake", STREAM_TAPE_BRAKE, &"UI", -8.0, 1.0)


func _make_player(node_name: String, s: AudioStream, bus_name: StringName, db: float, pitch: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.stream = s
	p.bus = bus_name
	p.volume_db = db
	p.pitch_scale = pitch
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	return p


func _setup_dialogue() -> void:
	dialogue_controller = DreamDialogueController.new()
	dialogue_controller.name = "DreamDialogueController"
	dialogue_controller.speaker_resolver = Callable(world, &"resolve_dialogue_speaker")
	add_child(dialogue_controller)
	dialogue_controller.dialogue_line_started.connect(_on_controller_line_started)
	dialogue_controller.progress_updated.connect(func(_r, _c): _update_tv_speech_audio())
	dialogue_controller.state_changed.connect(func(_o, _n): _update_tv_speech_audio())

	tv_speech_audio = TV_SPEECH_AUDIO.new()
	tv_speech_audio.name = "TelevisionSpeechAudio"
	tv_speech_audio.spectrum_enabled = true
	add_child(tv_speech_audio)


func _setup_interaction() -> void:
	interaction_resolver = INTERACTION_RESOLVER.new()
	interaction_resolver.name = "TutorialInteractionResolver"
	add_child(interaction_resolver)
	interaction_resolver.configure(world.player, [&"tutorial_interaction_targets"])
	for index in facility.tv_stations.size():
		var target := facility.tv_stations[index].interaction_target as Node2D
		if is_instance_valid(target):
			target.interaction_requested.connect(_on_terminal_interaction_requested.bind(index))


func _setup_monitor_feed() -> void:
	if not is_inside_tree() or _hard_cut_done:
		return
	if not is_instance_valid(world) or not is_instance_valid(world.camera_3d):
		return
	monitor_feed = MONITOR_FEED.new()
	monitor_feed.name = "TutorialMonitors"
	add_child(monitor_feed)
	monitor_feed.configure(world.camera_3d, world.player, FACILITY.FLOOR_SECTIONS.slice(0, 3), facility.tv_stations)


func _spawn_pickup() -> void:
	pickup = WEAPON_PICKUP_SCENE.instantiate() as Node2D
	world.gameplay_world.add_child(pickup)
	pickup.global_position = FACILITY.CABINET_PICKUP_POSITION
	pickup.configure("basic")
	pickup.freeze = true
	var bridge: Node3D = world._spawn_depth_bridge(pickup, [NodePath("WeaponSprite")], Vector2(64.0, 64.0),
		BaseMaterial3D.BILLBOARD_ENABLED, FACILITY.CABINET_WEAPON_HEIGHT, 0.0, Vector3.ZERO, false)
	if is_instance_valid(bridge) and "shadow_proxy_enabled" in bridge:
		bridge.set("shadow_proxy_enabled", false)
	_set_pickup_visible(true)


func _on_training_weapon_dropped(drop_data: Dictionary) -> void:
	if _hard_cut_done or not picked or is_instance_valid(pickup):
		return
	if drop_data.get("weapon_id") != "basic" or int(drop_data.get("loaded_rounds", -1)) != 0:
		return
	if bool(drop_data.get("forced_drop", false)):
		return
	# The player can fetch a fresh training pistol and finish the same target.
	_spawn_pickup()
	_shown_control_hints.erase(&"pickup")


func _set_pickup_visible(enabled: bool) -> void:
	if not is_instance_valid(pickup):
		return
	pickup.visible = enabled
	if "room_runtime_active" in pickup:
		pickup.set("room_runtime_active", enabled)
	var ref: Variant = pickup.get_meta(&"depth_visual_bridge", null)
	var bridge: Node3D = ref.get_ref() if ref is WeakRef else null
	if is_instance_valid(bridge):
		bridge.visible = enabled
		if bridge.has_method("set_room_presentation_active"):
			bridge.set_room_presentation_active(enabled)


func _spawn_target_board_hitbox(initial_hp := TARGET_BOARD_MAX_HP) -> void:
	_clear_dummy()
	if is_instance_valid(facility):
		facility.set_target_led_state(&"active")
	training_target = MANNEQUIN_SCENE.instantiate() as Node2D
	training_target.name = "TargetBoardHitbox"
	world.gameplay_world.add_child(training_target)
	training_target.global_position = FACILITY.TARGET_POSITION
	training_target.configure(world.player, TARGET_BOARD_MAX_HP, 0.0, Rect2(FACILITY.TARGET_POSITION - Vector2(100, 100), Vector2(200, 200)), 0.0, 0.0, world.config)
	training_target.prepare_model()
	training_target.current_health = initial_hp
	training_target.room_runtime_active = true
	training_target.remove_from_group(&"dormant_room_enemy")

	# Hide 2D sprite & skip ActorDepthBridge: the 3D hinged target board is the visual authority
	var visual := training_target.get_node_or_null("CharacterVisual") as CanvasItem
	if visual != null:
		visual.visible = false

	_target_layers.clear()
	for object in [training_target] + training_target.find_children("*", "CollisionObject2D", true, false):
		if object is CollisionObject2D:
			_target_layers.append([object, object.collision_layer])


func _clear_dummy() -> void:
	if is_instance_valid(_recoil):
		_recoil.kill()
		_recoil = null
	if is_instance_valid(_target_bridge):
		_target_bridge.hide()
		if _target_bridge.has_method("set_room_presentation_active"):
			_target_bridge.set_room_presentation_active(false)
		_target_bridge.queue_free()
		_target_bridge = null
	if is_instance_valid(training_target):
		training_target.queue_free()
		training_target = null
	_target_layers.clear()


func is_player_dash_landing_allowed(point: Vector2) -> bool:
	if _hard_cut_done:
		return false
	var cell := point / FACILITY.CELL_PIXELS
	for room in 3:
		var rect: Rect2i = FACILITY.FLOOR_SECTIONS[room]
		if Rect2(Vector2(rect.position) - Vector2.ONE * 0.5, Vector2(rect.size)).has_point(cell) and not can_enter_room(room):
			return false
	return true


func can_enter_room(room: int) -> bool:
	if _hard_cut_done:
		return false
	return room_revealed[room] and not sealed[room] and (room == 0 or (room == 1 and stage >= Stage.JUMP_CALL) or (room == 2 and stage >= Stage.RANGE_CALL))


func request_tv_interaction(room: int) -> void:
	if dialogue_busy or world.player.dead or _hard_cut_done:
		return
	if room > 0 and not _guide_can_speak(room):
		return
	if room == 0 and stage == Stage.INTRO:
		_run_dialogue(0, &"tutorial_tv_intro", Stage.JUMP_CALL)
	elif room == 1 and stage == Stage.JUMP_CALL:
		_run_dialogue(1, &"tutorial_jump_brief", Stage.JUMP_TEST)
	elif room == 2 and stage == Stage.RANGE_CALL:
		_run_dialogue(2, &"tutorial_range_brief", Stage.RANGE_PICKUP)


func _on_terminal_interaction_requested(room: int) -> void:
	request_tv_interaction(room)


func _run_dialogue(room: int, id: StringName, next_stage: int) -> void:
	dialogue_busy = true
	_sync_progression(true)
	var completed := await _show_tv_dialogue(room, id)
	if not is_inside_tree() or _hard_cut_done:
		return
	dialogue_busy = false
	if completed:
		if stage == Stage.INTRO:
			talked = true
		stage = next_stage
	_sync_progression(true)


func _show_tv_dialogue(room: int, dialogue_id: StringName) -> bool:
	var data: Dictionary = TextContent.get_dialogue(dialogue_id)
	var lines: Array = data.get("lines", [])
	if lines.is_empty() or dialogue_controller.is_active():
		return false
	active_terminal = facility.tv_stations[room].interaction_target as Node2D
	_tv_speech_room = room
	var finished: Array[bool] = [false]
	var on_finished := func(): finished[0] = true
	dialogue_controller.dialogue_sequence_finished.connect(on_finished, CONNECT_ONE_SHOT)

	world.player.movement_enabled = not world.player.dead
	world.player.set_attacking_enabled(false)
	world.player.set_dash_enabled(false)

	var speaker_hud := func() -> Vector2:
		return _get_terminal_hud_position(room)
	var player_hud := func() -> Vector2:
		return world.player.get_presentation_hud_position(
			world.camera_3d.unproject_position(world.get_gameplay_world_position(world.player.global_position, 0.65)))
	dialogue_controller.start_dialogue_sequence(dialogue_bubble, lines, speaker_hud,
		{"compact_dialogue": true, "interrupt_text": "", "countdown_extra": 0.85, "blip_sound": &""}, player_hud)
	_update_tv_speech_audio()

	while is_inside_tree() and dialogue_controller.is_active() and not _hard_cut_done:
		await get_tree().process_frame
	if not is_inside_tree():
		return false
	if dialogue_controller.dialogue_sequence_finished.is_connected(on_finished):
		dialogue_controller.dialogue_sequence_finished.disconnect(on_finished)
	active_terminal = null
	_tv_speech_room = -1
	_update_tv_speech_audio()
	world.player.movement_enabled = not world.player.dead
	return finished[0] and not world.player.dead


func _on_controller_line_started(_idx: int, _line_data: Dictionary) -> void:
	_update_tv_speech_audio.call_deferred()


func _get_terminal_hud_position(room: int) -> Vector2:
	var station := facility.tv_stations[room]
	return world.player.get_presentation_hud_position(
		world.camera_3d.unproject_position(station.get_speaker_position()))


func _get_call_state() -> Dictionary:
	if dialogue_busy or _hard_cut_done or not intro_handoff_ready:
		return {}
	var room: int = 1 if stage == Stage.JUMP_CALL else (2 if stage == Stage.RANGE_CALL else -1)
	if room < 0 or not _guide_can_speak(room):
		return {}
	return {"room": room, "text": "请到这边来" if room == 1 else "到这边来", "visible": fmod(call_elapsed - GUIDE_SPEECH_DELAY, 2.1) < 1.55}


func _guide_can_speak(room: int) -> bool:
	return room == _monitor_room and room_tv_spoke[room] and not lights_retired[room] \
			and facility.tv_stations[room].display_arm.is_at_stop(true)


func _sync_monitor_handoff() -> void:
	var destination := -1
	if not intro_handoff_ready:
		destination = 0
	elif stage <= Stage.JUMP_DONE:
		destination = 1
	else:
		destination = 2

	if _monitor_room != destination:
		if _monitor_room >= 0:
			var departing := facility.tv_stations[_monitor_room]
			departing.set_deployed(false)
			if not departing.display_arm.is_at_stop(false):
				return
		_monitor_room = destination
		call_elapsed = 0.0
	if destination >= 0:
		room_revealed[destination] = true
		facility.tv_stations[destination].set_deployed(true)


func _on_monitor_travel_started(room: int) -> void:
	if _hard_cut_done:
		return
	if facility.tv_stations[room].display_arm.deployed:
		_lowering_monitor_room = room
		_arm_lower_latch.stop()
		_arm_lower_motor.global_position = facility.tv_stations[room].display_arm.lift.global_position
		_arm_lower_motor.play()
	elif room == _lowering_monitor_room:
		_lowering_monitor_room = -1
		_arm_lower_motor.stop()


func _on_monitor_latched(extended: bool, room: int) -> void:
	if extended and room == _lowering_monitor_room:
		_lowering_monitor_room = -1
		_arm_lower_motor.stop()
		_arm_lower_latch.global_position = facility.tv_stations[room].screen_mesh.global_position
		_arm_lower_latch.play()
	if not extended and room == _monitor_room and not _hard_cut_done:
		_sync_progression(true)


func _update_guide_cue(real_delta: float) -> void:
	if _monitor_room < 1 or world.player.dead or not facility.tv_stations[_monitor_room].display_arm.is_at_stop(true):
		return
	call_elapsed += real_delta
	if call_elapsed >= GUIDE_SPEECH_DELAY and not room_tv_spoke[_monitor_room]:
		room_tv_spoke[_monitor_room] = true
		if _monitor_room == 1:
			crt_intro.play_right_room_chime()


func guide_camera_subject() -> Node3D:
	if _monitor_room < 1 or dialogue_busy or stage not in [Stage.JUMP_CALL, Stage.RANGE_CALL]:
		return null
	if not facility.tv_stations[_monitor_room].display_arm.deployed or call_elapsed > GUIDE_SPEECH_DELAY + 1.55:
		return null
	return facility.tv_stations[_monitor_room]


func _update_tv_speech_audio() -> void:
	if not is_instance_valid(tv_speech_audio):
		return
	var speaking := false
	var listening := false
	var room := -1
	if not _hard_cut_done and is_instance_valid(world) and is_instance_valid(world.player) and not world.player.dead:
		if dialogue_controller.is_active():
			room = _tv_speech_room
			speaking = dialogue_controller.is_typing() and not dialogue_controller._is_transitioning_line
			listening = dialogue_controller.is_waiting_input() and not dialogue_controller._is_transitioning_line
		else:
			var call_info := _get_call_state()
			if not call_info.is_empty() and bool(call_info.visible):
				room = int(call_info.room)
				speaking = true
	if speaking and room >= 0 and room < facility.tv_stations.size():
		var st := facility.tv_stations[room]
		speaking = st.power_available and st.screen_active
		if speaking:
			tv_speech_audio.global_position = st.screen_mesh.global_position
	else:
		speaking = false
	tv_speech_audio.set_speaking(speaking)
	for index in facility.tv_stations.size():
		facility.tv_stations[index].set_speaking(speaking and index == room, listening and index == room)


func _set_runway_state(next_state: int) -> void:
	if runway_state == next_state:
		return
	runway_state = next_state
	if not is_instance_valid(facility):
		return
	var mode: StringName = &"idle"
	match runway_state:
		RunwayState.ARMED:
			mode = &"armed"
		RunwayState.TIMING:
			mode = &"timing"
		RunwayState.FAULT:
			mode = &"fault"
		RunwayState.PASSED:
			mode = &"passed"
	facility.set_dash_strip_state(bool(facility.zone_states.get(1, false)), mode)


func _trigger_runway_fault() -> void:
	_runway_fault_left = RUNWAY_FAULT_FLASH_SECONDS
	_runway_timer = 0.0
	_runway_rolled_through = false
	_runway_reached_finish_in_time = false
	_set_runway_state(RunwayState.FAULT)
	SFX.play_event(&"forbidden")


func _physics_process(delta: float) -> void:
	if _hard_cut_done or not is_instance_valid(world) or world.player.dead or get_tree().paused:
		return
	var jumping: bool = world.player.is_phase_dash_active()
	var at: Vector2 = world.player.global_position
	var in_lane: bool = at.y >= FACILITY.DASH_LANE_Z_MIN and at.y <= FACILITY.DASH_LANE_Z_MAX
	var in_start_zone: bool = in_lane and at.x >= -8.65 * FACILITY.CELL_PIXELS and at.x <= FACILITY.START_LINE_X
	if jumping and not sample_was_dashing:
		dash_origin = world.player.phase_dash.origin
		if stage == Stage.JUMP_TEST and not dialogue_busy \
				and dash_origin.x <= FACILITY.START_LINE_X + 18.0 \
				and dash_origin.y >= FACILITY.DASH_LANE_Z_MIN and dash_origin.y <= FACILITY.DASH_LANE_Z_MAX:
			_runway_timer = 0.0
			_runway_fault_left = 0.0
			_runway_rolled_through = true
			_runway_reached_finish_in_time = false
			_set_runway_state(RunwayState.TIMING)
	if stage == Stage.JUMP_TEST and not dialogue_busy:
		match runway_state:
			RunwayState.FAULT:
				_runway_fault_left -= delta
				if _runway_fault_left <= 0.0:
					_set_runway_state(RunwayState.ARMED if in_start_zone else RunwayState.IDLE)
			RunwayState.IDLE:
				if in_start_zone:
					_set_runway_state(RunwayState.ARMED)
			RunwayState.ARMED:
				if not in_lane or at.x < -8.65 * FACILITY.CELL_PIXELS:
					_set_runway_state(RunwayState.IDLE)
				elif at.x > FACILITY.START_LINE_X:
					_runway_timer = 0.0
					_runway_rolled_through = jumping
					_runway_reached_finish_in_time = false
					_set_runway_state(RunwayState.TIMING)
			RunwayState.TIMING:
				_runway_timer += delta
				if jumping:
					_runway_rolled_through = true
				if at.x < FACILITY.START_LINE_X - 8.0 and not jumping:
					_set_runway_state(RunwayState.ARMED if in_start_zone else RunwayState.IDLE)
				elif in_lane and at.x >= FACILITY.FINISH_LINE_X:
					if _runway_timer <= RUNWAY_WINDOW_SECONDS and _runway_rolled_through:
						_runway_reached_finish_in_time = true
					elif not jumping and not _runway_reached_finish_in_time:
						_trigger_runway_fault()
				elif _runway_timer > RUNWAY_WINDOW_SECONDS and not _runway_reached_finish_in_time:
					_trigger_runway_fault()
	if stage == Stage.JUMP_TEST and not jumping and sample_was_dashing:
		if dash_origin.x <= FACILITY.START_LINE_X + 18.0 and at.x >= FACILITY.FINISH_LINE_X - 18.0 \
				and in_lane and (_runway_reached_finish_in_time or _runway_timer <= RUNWAY_WINDOW_SECONDS):
			dashed = true
			stage = Stage.JUMP_DONE
			_set_runway_state(RunwayState.PASSED)
			facility.set_dash_strip_power(true, true)
			if is_instance_valid(_sfx_ding):
				_sfx_ding.play()
			_run_dialogue(1, &"tutorial_jump_good", Stage.RANGE_CALL)
		elif runway_state == RunwayState.TIMING:
			_trigger_runway_fault()
	sample_was_dashing = jumping


func _process(delta: float) -> void:
	if _hard_cut_done or not is_instance_valid(world) or get_tree().paused:
		return
	if _beat2_flashing:
		return

	var real_delta: float = maxf(delta / maxf(Engine.time_scale, 0.001), 0.0)
	_update_guide_cue(real_delta)

	if is_instance_valid(monitor_feed):
		monitor_feed.update_frame()

	if dialogue_controller.is_active():
		if is_instance_valid(active_terminal) and world.player.global_position.distance_to(active_terminal.global_position) > 720.0:
			dialogue_controller.dismiss_if_active()
		elif is_instance_valid(active_terminal):
			dialogue_bubble.set_speaker_hud_position(_get_terminal_hud_position(_tv_speech_room))
			var player_hud: Vector2 = world.player.get_presentation_hud_position(
				world.camera_3d.unproject_position(world.get_gameplay_world_position(world.player.global_position, 0.65)))
			dialogue_bubble.set_player_hud_position(player_hud)

	if not Input.is_action_pressed("pickup_weapon"):
		interaction_consumed_until_release = false
	var ui_blocked := dialogue_controller.is_active()
	if ui_blocked:
		interaction_resolver.clear_target()
	else:
		interaction_resolver.update_target()
		if Input.is_action_just_pressed("pickup_weapon") and not interaction_consumed_until_release:
			if _range_weapon_in_reach() and pickup_range_weapon():
				interaction_consumed_until_release = true

	_update_rooms()
	_sync_progression()
	_update_prompts()
	_update_control_hint()
	if control_hint.visible and control_hint.keyboard_layout != &"":
		var reserved_height: float = pickup_key_hint.size.y + INTERACTION_KEY_HINT.HEAD_GAP if pickup_key_hint.visible else 0.0
		control_hint.place_keys_above(world.player_depth_bridge.get_player_head_hud_position(), reserved_height)
	if _lowering_monitor_room >= 0 and _arm_lower_motor.playing:
		_arm_lower_motor.global_position = facility.tv_stations[_lowering_monitor_room].display_arm.lift.global_position
	_update_tv_speech_audio()
	if _monitor_room >= 0:
		var station := facility.tv_stations[_monitor_room]
		var player_world: Vector3 = world.get_gameplay_world_position(world.player.global_position, 0.65)
		station.look_toward_player(player_world, real_delta)
		if station.displays_spectrum():
			station.set_frequency_bands(tv_speech_audio.sample_spectrum(real_delta))


func _input(event: InputEvent) -> void:
	if _hard_cut_done or dialogue_busy or world.player.dead or get_tree().paused:
		return
	if not event is InputEventKey or not event.pressed or event.echo or event.physical_keycode != KEY_E:
		return
	if not _range_weapon_in_reach():
		return
	pickup_range_weapon()
	interaction_consumed_until_release = true
	get_viewport().set_input_as_handled()


func _range_weapon_in_reach() -> bool:
	return stage >= Stage.RANGE_PICKUP and not _hard_cut_done and is_instance_valid(pickup) \
		and world.player.global_position.distance_to(pickup.global_position) <= PICKUP_RADIUS


func pickup_range_weapon() -> bool:
	if not is_instance_valid(pickup):
		return false
	if pickup.request_player_pickup(world.player):
		pickup_key_hint.hide()
		world.player.equip_weapon("basic", world.config, {}, pickup.skin_index, pickup.get_loaded_rounds(world.config))
		pickup.queue_free()
		pickup = null
		if picked:
			return true
		picked = true
		refresh_monitor_playthrough()
		stage = Stage.RANGE_BEAT_1
		_active_beat = 1
		_board_hits_taken = 0
		if is_instance_valid(facility):
			facility.reset_target_board_damage()
			facility.set_target_board_raised(true, false)
		if is_instance_valid(_sfx_board_pop):
			_sfx_board_pop.global_position = facility.target_board_hinge.global_position
			_sfx_board_pop.play()
		_spawn_target_board_hitbox(TARGET_BOARD_MAX_HP)
		target_board_raised_signal.emit()
		_sync_progression(true)
		return true
	return false


func _update_rooms() -> void:
	var cell: Vector2 = world.player.global_position / FACILITY.CELL_PIXELS
	for destination in [1, 2]:
		var next_rect: Rect2i = FACILITY.FLOOR_SECTIONS[destination]
		var inside_next := Rect2(Vector2(next_rect.position) - Vector2.ONE * 0.5, Vector2(next_rect.size))
		if can_enter_room(destination) and inside_next.has_point(cell):
			if cell.y <= 7.80:
				room_entered[destination] = true
				visited[destination] = true
				for previous in destination:
					lights_retired[previous] = true
					sealed[previous] = true
				if not dialogue_busy and _guide_can_speak(destination):
					if destination == 1 and stage == Stage.JUMP_CALL and not _auto_dialogue_started[1]:
						_auto_dialogue_started[1] = true
						_run_dialogue(1, &"tutorial_jump_brief", Stage.JUMP_TEST)
					elif destination == 2 and stage == Stage.RANGE_CALL and not _auto_dialogue_started[2]:
						_auto_dialogue_started[2] = true
						_run_dialogue(2, &"tutorial_range_brief", Stage.RANGE_PICKUP)
	for room in [0, 1]:
		var rect: Rect2i = FACILITY.FLOOR_SECTIONS[room]
		var bounds := Rect2(Vector2(rect.position) - Vector2.ONE * 0.5, Vector2(rect.size))
		if bounds.has_point(cell) and can_enter_room(room):
			visited[room] = true
			vacated[room] = false
		elif visited[room] and not bounds.grow_individual(0.36, 0.36, 0.36, 0.95).has_point(cell):
			var completed := talked if room == 0 else dashed
			if completed:
				sealed[room] = true
			else:
				vacated[room] = true
				var gate: Node3D = facility.gates["PreparationDoor" if room == 0 else "EntryToDash"]
				if world.player.velocity.y < -0.1 and absf(cell.x - gate.position.x) < 1.5 and cell.y < 10.2:
					vacated[room] = false


func _sync_progression(force := false) -> void:
	if _hard_cut_done:
		return
	var intro_locked: bool = is_instance_valid(crt_intro) and bool(crt_intro.call("is_movement_locked"))
	var stamp := [stage, picked, dialogue_busy, intro_locked, intro_handoff_ready,
		sealed[0], sealed[1], vacated[0], vacated[1],
		room_entered[1], room_entered[2], lights_retired[0], lights_retired[1],
		room_revealed[0], room_revealed[1], room_revealed[2]]
	if not force and stamp == _signature:
		return
	_signature = stamp
	_sync_monitor_handoff()

	var can_act: bool = not dialogue_busy and not intro_locked and not world.player.dead
	world.player.movement_enabled = not world.player.dead and not intro_locked
	world.player.set_meta(&"tutorial_loan_weapon", true)
	world.player.set_dash_enabled(can_act and (stage == Stage.JUMP_TEST or stage >= Stage.RANGE_PICKUP))
	world.player.set_attacking_enabled(can_act and (stage == Stage.JUMP_TEST or (picked and stage in [Stage.RANGE_BEAT_1, Stage.RANGE_BEAT_2, Stage.RANGE_BEAT_3])))

	var instant_cover := force and stage == Stage.INTRO
	for room in 3:
		var unlocked := room == 0 or (room == 1 and stage >= Stage.JUMP_CALL) or (room == 2 and stage >= Stage.RANGE_CALL)
		var tv_powered := unlocked and (not lights_retired[room] or room == _monitor_room)
		var show_room := tv_powered and room_revealed[room]
		facility.set_room_top_black(room, not show_room, instant_cover)
		facility.set_zone_enabled(room, show_room)
		var station: Node3D = facility.tv_stations[room]
		station.set_power_available(tv_powered)
		var source: Node2D = station.interaction_target
		if is_instance_valid(source):
			source.set_interaction_enabled(false)
		var gate: Node3D = facility.gates[["PreparationDoor", "EntryToDash", "DashToRange"][room]]
		gate.set_indicator_power_enabled(tv_powered)
		var gate_open := false
		if room == 0:
			gate_open = not sealed[0] and not vacated[0] and stage >= Stage.JUMP_CALL
		elif room == 1:
			gate_open = show_room and not sealed[1] and not vacated[1] and stage >= Stage.JUMP_CALL and (not room_entered[1] or stage >= Stage.RANGE_CALL)
		else:
			gate_open = show_room and not sealed[2] and not vacated[2] and stage >= Stage.RANGE_CALL and not room_entered[2]
		gate.set_open(gate_open)

	facility.gates["Exit"].set_indicator_power_enabled(true)
	facility.gates["Exit"].set_open(false)


func _update_prompts() -> void:
	if _hard_cut_done or world.player.dead or dialogue_controller.is_active():
		pickup_key_hint.hide()
		talk_prompt.dismiss()
		return
	var call_info := _get_call_state()
	if not call_info.is_empty():
		pickup_key_hint.hide()
		if call_info.visible:
			talk_prompt.present_hint(_get_terminal_hud_position(int(call_info.room)), String(call_info.text))
		else:
			talk_prompt.dismiss()
		return
	talk_prompt.dismiss()
	if _range_weapon_in_reach():
		pickup_key_hint.present_above(world.player_depth_bridge.get_player_head_hud_position())
	else:
		pickup_key_hint.hide()


func _update_control_hint() -> void:
	if _hard_cut_done or world.player.dead or dialogue_busy \
			or (is_instance_valid(crt_intro) and bool(crt_intro.call("is_intro_blocking_hud"))):
		control_hint.dismiss()
		return
	var cue: StringName = &""
	if stage <= Stage.JUMP_CALL and not room_entered[1]:
		cue = &"move"
	elif stage == Stage.JUMP_TEST:
		cue = &"roll"
	elif stage >= Stage.RANGE_PICKUP and is_instance_valid(pickup):
		cue = &"pickup"
	elif stage == Stage.RANGE_BEAT_1:
		cue = &"shoot"
	if cue != _active_control_hint:
		control_hint.dismiss()
		_active_control_hint = cue
	if cue != &"" and not _shown_control_hints.has(cue):
		_shown_control_hints[cue] = true
		if cue in [&"move", &"roll"]:
			control_hint.present("", cue)
		else:
			control_hint.present(CONTROL_HINTS[cue])


func should_suppress_player_projectile(_projectile: Node2D, source_actor: Node2D) -> bool:
	return _hard_cut_done and _suppress_player_projectile_frame == Engine.get_process_frames() and source_actor == world.player


func refresh_monitor_playthrough() -> void:
	if picked and not _hard_cut_done and is_instance_valid(range_monitor):
		range_monitor.arm(world.game_cleared_once or world.debug_force_ng_plus)


func _trigger_shot_camera_push() -> void:
	_shot_push_step = mini(_shot_push_step + 1, SHOT_CAMERA_FOV_STEPS.size() - 1)
	var target_fov: float = SHOT_CAMERA_FOV_STEPS[_shot_push_step]
	var target_aim: float = SHOT_AIM_SCALE_STEPS[_shot_push_step]
	if is_instance_valid(world) and world.has_method("set_tutorial_camera_push"):
		world.set_tutorial_camera_push(target_fov, target_aim, 0.24, 1.4)
	camera_pushed_in.emit(_shot_push_step, target_fov)


func inspect_range_projectile(projectile: Node2D, source_actor: Node2D) -> void:
	if _hard_cut_done or not picked or source_actor != world.player or projectile.get("source_weapon_id") != &"basic":
		return
	_third_shot_on_board = false
	_monitor_absorbed_muzzle = range_monitor.try_hit(projectile)
	if _monitor_absorbed_muzzle:
		projectile.consumed = true
		projectile.hide()
		projectile.set_physics_process(false)
		projectile.queue_free()
		return
	if stage != Stage.RANGE_BEAT_3 or not is_instance_valid(training_target):
		return
	# Match on the muzzle flash only when the live bullet's first ballistic hit is the board.
	var origin := projectile.global_position
	var end: Vector2 = origin + projectile.direction * projectile.max_distance
	var hit: Dictionary = projectile._cast_movement_segment(origin, end)
	var collider: Node = hit.get("collider")
	_third_shot_on_board = collider == training_target or (is_instance_valid(collider)
			and collider.has_method("get_damage_owner") and collider.get_damage_owner() == training_target)


func on_weapon_muzzle(_at_position: Vector2, _direction: Vector2, _effect_kind: StringName, source_actor: Node2D) -> void:
	if _hard_cut_done or source_actor != world.player:
		return
	if _monitor_absorbed_muzzle:
		_monitor_absorbed_muzzle = false
		return
	if stage in [Stage.RANGE_BEAT_1, Stage.RANGE_BEAT_2, Stage.RANGE_BEAT_3]:
		_trigger_shot_camera_push()
	if _third_shot_on_board and stage == Stage.RANGE_BEAT_3:
		_third_shot_on_board = false
		_execute_beat3_hard_cut()


func _black_out_range() -> void:
	_hard_cut_done = true
	_range_blackout_active = true
	world.player.set_attacking_enabled(false)
	world.player.movement_enabled = false
	world.player.set_dash_enabled(false)
	talk_prompt.dismiss(true)
	control_hint.dismiss(true)
	pickup_key_hint.hide()
	tv_speech_audio.stop_speaking()
	world._clear_muzzle_and_burning_vfx()
	world.run_interface.crosshair.hide()
	for zone in facility.tv_stations.size():
		facility.tv_stations[zone].set_power_available(false)
		facility.set_zone_enabled(zone, false)
	for gate: Node in facility.gates.values():
		gate.set_indicator_power_enabled(false)
	for light: Light3D in world.find_children("*", "Light3D", true, false):
		light.hide()
	for label: Label3D in facility.root.find_children("*", "Label3D", true, false):
		label.hide()
	facility.target_led.hide()
	if is_instance_valid(world._tutorial_environment):
		world._tutorial_environment.ambient_light_energy = 0.0
	for voice: AudioStreamPlayer in find_children("*", "AudioStreamPlayer", true, false):
		voice.stop()
	for source: AudioStreamPlayer3D in find_children("*", "AudioStreamPlayer3D", true, false):
		source.stop()
	SFX.set_dead_silence(self, true)


func handle_player_hit(enemy: Node, base_damage: float, hit_origin: Vector2, _damage_source: StringName) -> bool:
	if _hard_cut_done or enemy != training_target or not is_instance_valid(training_target) or training_target.dead:
		return false

	if stage == Stage.RANGE_BEAT_1 and _active_beat == 1:
		training_target.take_damage(clampf(base_damage, 10.0, 10.0), hit_origin, 1.0)
		_board_hits_taken = 1
		_active_beat = 2
		stage = Stage.RANGE_BEAT_2
		_run_beat1_sequence()
		return true

	if stage == Stage.RANGE_BEAT_2 and _active_beat == 2 and not _beat2_flashing:
		training_target.take_damage(clampf(base_damage, 10.0, 10.0), hit_origin, 1.0)
		_board_hits_taken = 2
		_run_beat2_flash_sequence()
		return true

	if stage == Stage.RANGE_BEAT_3 and _active_beat == 3:
		_execute_beat3_hard_cut()
		return true

	return false


func _run_beat1_sequence() -> void:
	# Room 3 shooting stays silent on HUD & chime feedback; only the board reacts
	if is_instance_valid(facility):
		facility.recoil_target_board(1)
		facility.set_target_led_state(&"hit")
	beat_completed.emit(1)

	await get_tree().create_timer(0.45, false, false, true).timeout
	if not is_inside_tree() or _hard_cut_done:
		return
	if _board_hits_taken == 1 and not _beat2_flashing and is_instance_valid(facility):
		facility.set_target_led_state(&"active")


func _run_beat2_flash_sequence() -> void:
	_beat2_flashing = true
	var time_controller: Node = world._get_dream_time_controller()
	if time_controller != null and time_controller.has_method("request_hit_stop"):
		time_controller.call("request_hit_stop", 0.02, 0.06, 0.0)

	# Hide dim tutorial + target board and reveal dark 0-1 + real uniformed guard for 3 rendered frames (~0.05s)
	if is_instance_valid(facility) and is_instance_valid(facility.root):
		facility.root.hide()
	if is_instance_valid(training_target):
		training_target.hide()

	world.set_tutorial_flash_preview(true)
	if is_instance_valid(_sfx_glitch):
		_sfx_glitch.play()
	beat2_subliminal_flash_started.emit()

	for _frame in 3:
		await get_tree().process_frame
		if not is_inside_tree():
			return

	if is_instance_valid(_sfx_glitch):
		_sfx_glitch.stop()
	world.set_tutorial_flash_preview(false)
	_beat2_flashing = false

	if _hard_cut_done:
		return
	if is_instance_valid(facility) and is_instance_valid(facility.root):
		facility.root.show()
	if is_instance_valid(training_target):
		training_target.show()

	if is_instance_valid(facility):
		facility.recoil_target_board(2)
		facility.set_target_led_state(&"hit")
	beat2_subliminal_flash_ended.emit()
	beat_completed.emit(2)

	# Allow 3rd shot immediately while dummy stays upright with 2 bullet holes (10 HP remaining)
	_active_beat = 3
	stage = Stage.RANGE_BEAT_3

	await get_tree().create_timer(0.45, false, false, true).timeout
	if not is_inside_tree() or _hard_cut_done:
		return
	if _board_hits_taken == 2 and is_instance_valid(facility):
		facility.set_target_led_state(&"active")


func _execute_beat3_hard_cut() -> void:
	if _hard_cut_done:
		return
	_hard_cut_done = true
	range_monitor.disarm()
	_beat2_flashing = false
	stage = Stage.MAINTENANCE_ORDERS
	_suppress_player_projectile_frame = Engine.get_process_frames()

	# Clear dummy bullet(s) from the tutorial shot synchronously so no extra bullet flies in 0-1
	for node in get_tree().get_nodes_in_group(&"dream_projectiles"):
		if is_instance_valid(node) and int(node.get("shooter_instance_id")) == world.player.get_instance_id():
			node.consumed = true
			node.visible = false
			node.set_physics_process(false)
			node.queue_free()

	# Stop tutorial monitors, intro controller, UI hints, dialogue and dummy immediately without fade or black screen
	_lowering_monitor_room = -1
	for voice: AudioStreamPlayer3D in [_arm_lower_motor, _arm_lower_latch, _sfx_board_pop]:
		voice.stop()
	if is_instance_valid(crt_intro):
		crt_intro.call("cleanup")
	if is_instance_valid(monitor_feed):
		monitor_feed.queue_free()
		monitor_feed = null
	if is_instance_valid(dialogue_controller) and dialogue_controller.is_active():
		dialogue_controller.dismiss_if_active()
	if is_instance_valid(tv_speech_audio):
		tv_speech_audio.stop_speaking()
	if is_instance_valid(talk_prompt):
		talk_prompt.dismiss(true)
	if is_instance_valid(control_hint):
		control_hint.dismiss(true)
	pickup_key_hint.hide()
	_clear_dummy()

	facility.cleanup_deferred()
	world.commit_tutorial_hard_cut_to_maintenance()
	beat_completed.emit(3)
	hard_cut_completed.emit()


func finish_maintenance_handoff() -> void:
	if stage != Stage.MAINTENANCE_ORDERS:
		return
	stage = Stage.FINISHED
	punchline_cut_off.emit()
	queue_free()


func restart_from_tutorial_checkpoint() -> bool:
	if not is_inside_tree() or _hard_cut_done or not is_instance_valid(world) or not world.player.dead:
		return false
	world.player.revive_for_floor_restart("basic" if picked else "", world.config, {})
	var room: int = 0 if stage == Stage.INTRO else (1 if stage < Stage.RANGE_CALL else 2)
	world.player.global_position = FACILITY.ROOM_RESTART_POSITIONS[room]
	vacated[room] = false
	room_entered[room] = true
	lights_retired[room] = false
	sample_was_dashing = false
	_shot_push_step = 0
	if world.has_method("reset_tutorial_camera_push"):
		world.reset_tutorial_camera_push(0.0)
	_sync_progression(true)
	return true


func force_skip_to_range_beat(beat: int = 1) -> void:
	if is_instance_valid(crt_intro):
		crt_intro.call("cleanup")
	intro_handoff_ready = true
	talked = true
	dashed = true
	picked = true
	refresh_monitor_playthrough()
	if is_instance_valid(pickup):
		pickup.queue_free()
		pickup = null
	world.player.equip_weapon("basic", world.config, {}, 0, world.config.basic_magazine_size)
	world.player.global_position = Vector2(2.6, 5.5) * FACILITY.CELL_PIXELS
	for z in 3:
		lights_retired[z] = z < 2
		room_revealed[z] = z == 2
		room_tv_spoke[z] = true
		room_entered[z] = true
		sealed[z] = z < 2
	_shot_push_step = clampi(beat - 1, 0, SHOT_CAMERA_FOV_STEPS.size() - 1)
	_board_hits_taken = clampi(beat - 1, 0, 2)
	_active_beat = clampi(beat, 1, 3)
	if is_instance_valid(facility):
		facility.set_target_board_raised(true, true)
		facility.reset_target_board_damage()
	stage = Stage.RANGE_BEAT_1 if beat == 1 else (Stage.RANGE_BEAT_2 if beat == 2 else Stage.RANGE_BEAT_3)
	var hp := TARGET_BOARD_MAX_HP - float(_board_hits_taken) * 10.0
	_spawn_target_board_hitbox(maxf(hp, 10.0))
	_sync_progression(true)


func _exit_tree() -> void:
	var ancestor: Node = self
	while ancestor != null:
		if ancestor.has_meta(&"display_reparenting"):
			return
		ancestor = ancestor.get_parent()
	if _range_blackout_active:
		SFX.set_dead_silence(self, false)
	if is_instance_valid(crt_intro):
		crt_intro.call("cleanup")
	if is_instance_valid(facility):
		facility.disable_all_collisions()
	_clear_dummy()
	if is_instance_valid(ui_layer) and ui_layer.get_parent() != self:
		ui_layer.queue_free()
	if is_instance_valid(world) and is_instance_valid(world.player):
		world.player.remove_meta(&"tutorial_loan_weapon")
