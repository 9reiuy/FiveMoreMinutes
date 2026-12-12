extends Node
## Time and framing for the first H06 landing, from closing the deck gate to combat.
const LAMP_KIT := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const SIGNAL := preload("res://scripts/levels/chapter_01/equipment_signal.gd")
const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const CONTROL_LOCK := preload("res://scripts/story/story_player_control_lock.gd")
const CREW := preload("res://scripts/levels/chapter_01/evacuation_scene.gd")
const MOTOR := preload("res://sfx/h06/boarding_motor.res")
const CONTACT := preload("res://sfx/h06/boarding_contact.res")
const DESCENT := preload("res://sfx/h06/boarding_descent.res")
const REACTION := preload("res://sfx/h06/boarding_audience.res")
const MOTOR_RETURN := preload("res://sfx/h06/boarding_return.res")
const DEPARTURE := 58.0 / 30.0
# Elongated false-hope half-beat after "哈……安全了。" before OHI-H06 drops to crush!
const LIFT_LINE_3_AT := 5.20
const DROP := 6.35
const SILENCE := 0.30 # 14,400 silent stereo frames between the end of CONTACT and the first clap.
const HANDOFF := 73.0 / 30.0
const MARK := PLAN.BOSS_MARK + Vector2(3.55, 4.35)

var active := false
var elapsed := 0.0
var impact_at := -1.0
var native_camera: Transform3D
var world: Node3D
var crew: CREW
var motor := AudioStreamPlayer3D.new()
var audience := AudioStreamPlayer.new()
var descent := AudioStreamPlayer3D.new()
var _clock: Node
var _settings: Node
var _suppressed_music := false
var _world_cut := AudioEffectAmplify.new()
var _control_lock: CONTROL_LOCK
var _hud := false
var _walking := false
var _vehicle: Node
var _vehicle_physics := false
var _vehicle_input := false
var _carry_rest := Transform2D.IDENTITY
var _holding_weapon := false
var _security_lamp_root: Node3D
var _security_lamp_mat: StandardMaterial3D
var _security_lights: Array[OmniLight3D] = []
var _security_green := false

static func _setup_deck_voice(source: AudioStreamPlayer3D) -> void:
	# Preserve the authored mono level across the deck. At center the 3D
	# panner sends 1/sqrt(2) to each speaker, vs unity in the original mix.
	source.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	source.attenuation_filter_db = 0.0
	source.max_distance = 0.0
	source.volume_db = linear_to_db(sqrt(2.0))
	source.max_db = source.volume_db


func start(chapter: Node3D, has_chapter_score := false) -> void:
	world = chapter
	crew = world.blockout.evacuation
	native_camera = world.camera_3d.transform
	active = true
	var player = world.player
	_carry_rest = player.weapon_motion.transform
	_holding_weapon = not is_instance_valid(player.mounted_vehicle) and not player.selected_weapon_id.is_empty()
	_walking = player.movement_enabled and not is_instance_valid(player.mounted_vehicle)
	_control_lock = CONTROL_LOCK.new(player)
	_hud = world.run_interface.is_gameplay_hud_visible()
	world.run_interface.set_gameplay_hud_visible(false)
	player.clear_scripted_locomotion()
	_control_lock.hold(true)
	_vehicle = world.blockout.forklift
	if is_instance_valid(_vehicle):
		_vehicle_input = _vehicle.is_processing_unhandled_key_input()
		_vehicle.set_process_unhandled_key_input(false)
		_vehicle_physics = _vehicle.is_physics_processing()
		if is_instance_valid(_vehicle.driver):
			_vehicle.reset_motion()
			_vehicle.set_physics_process(false)

	_clock = get_node("/root/DreamTimeController")
	_clock.request_fullscreen_cue_time(self,1.0)
	_settings = get_node("/root/SettingsManager")
	# The chapter score has its own landing silence. Keep standalone rides muted.
	_suppressed_music = not has_chapter_score
	if _suppressed_music:
		_settings.suppress_music(self)
	_settings.setting_changed.connect(_on_setting_changed)
	# Cut only gameplay sounds. UI and the player's SFX volume stay live.
	_world_cut.volume_db = -INF
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"WorldSFX"),_world_cut)
	for voice in [motor,audience,descent]:
		voice.bus = &"SFX"
		voice.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(voice)
	_setup_deck_voice(motor)
	_setup_deck_voice(descent)
	motor.panning_strength = 0.55
	motor.global_position = world.blockout.inclined_lift.travel_audio.global_position
	motor.stream = MOTOR
	motor.play()
	_build_security_alarm_lights()


func _build_security_alarm_lights() -> void:
	_security_lamp_root = Node3D.new()
	_security_lamp_root.name = "LiftSecurityAlarmLights"
	world.add_child(_security_lamp_root)
	_security_lamp_mat = SIGNAL.lens(SIGNAL.STOP).duplicate() as StandardMaterial3D
	# Clamp to the rear guardrail. The boarding camera looks along the deck.
	var rail_z := PLAN.ARENA_DECK.position.y + .28
	for idx in 2:
		var mount := Node3D.new()
		mount.name = "SecurityBeacon%d" % (idx + 1)
		mount.position = Vector3(PLAN.BOSS_MARK.x + (-5.6 if idx == 0 else 5.6), 1.02, rail_z)
		_security_lamp_root.add_child(mount)
		LAMP_KIT.indicator(mount,"SecurityLens",Vector3(.84,.29,.20),Vector3(0.,0.,.116),
				_security_lamp_mat,Vector3.BACK)
		var omni := SIGNAL.local_spill(OmniLight3D.new())
		omni.name = "BeaconGlow%d" % (idx + 1)
		omni.position = Vector3(0.0, .04, .33)
		omni.light_color = SIGNAL.STOP
		omni.light_energy = .52
		omni.omni_range = 3.1
		omni.omni_attenuation = 1.35
		omni.shadow_enabled = false
		mount.add_child(omni)
		_security_lights.append(omni)


func _update_security_alarm_lights() -> void:
	if _security_lamp_mat == null:
		return
	var applause_live := impact_at >= 0.0 and elapsed >= impact_at + SILENCE
	_security_green = applause_live
	var quiet := impact_at >= 0.0 and elapsed >= impact_at and not applause_live
	var tint := SIGNAL.READY if applause_live else SIGNAL.STOP
	# Keep the red hold, then a single soft confirmation at the first clap.
	var cue := 1.-smoothstep(0.,.48,elapsed-impact_at-SILENCE) if applause_live else 0.
	_security_lamp_mat.albedo_color = tint.darkened(.30)
	_security_lamp_mat.emission = tint
	_security_lamp_mat.emission_energy_multiplier = SIGNAL.LAMP_GAIN * (.50 if quiet else .84+.26*cue)
	for omni in _security_lights:
		if is_instance_valid(omni):
			omni.light_color = tint
			omni.light_energy = .27 if quiet else .52+.32*cue

func _on_setting_changed(key: StringName,value: Variant) -> void:
	if key == &"canned_laughter_enabled" and not bool(value):
		audience.stop()

func advance(delta: float) -> void:
	# Closing a pause menu releases the fullscreen clock in the time controller.
	if not _clock.has_fullscreen_cue_time(self):
		_clock.request_fullscreen_cue_time(self,1.0)
	var before := elapsed
	elapsed += delta
	if _walking:
		var offset: Vector2 = MARK - world._feet()
		if offset.length() < .09 or elapsed >= DEPARTURE + .4:
			world.player.clear_scripted_locomotion()
			_walking = false
		else:
			world.player.set_scripted_locomotion(offset.normalized(),minf(4.65,offset.length()/delta)*world.CELL_PIXELS)

	if before < 23.0/30.0 and elapsed >= 23.0/30.0 and is_instance_valid(crew):
		crew.say_lift_line(0,1.45)
	if before < DEPARTURE and elapsed >= DEPARTURE:
		world.blockout.inclined_lift.start_ascent()
	if before < 78.0/30.0 and elapsed >= 78.0/30.0 and is_instance_valid(crew):
		crew.say_lift_line(1,2.20)
	if before < LIFT_LINE_3_AT and elapsed >= LIFT_LINE_3_AT and is_instance_valid(crew):
		crew.say_lift_line(CREW.GUIDE,2.25)
	if before < DROP and elapsed >= DROP:
		world._start_drop()
	if before < DROP+.4 and elapsed >= DROP+.4:
		world.blockout.mech.show()
	if elapsed > DROP and impact_at < 0:
		descent.global_position = world.blockout.mech.global_position
	if elapsed > DROP and impact_at < 0 and descent.stream == null and is_instance_valid(world.crawler_motion):
		var motion = world.crawler_motion
		if motion.flight_duration-motion.air_age <= DESCENT.get_length():
			descent.stream = DESCENT
			descent.play()
	if before < DROP + 0.85 and elapsed >= DROP + 0.85 and is_instance_valid(crew):
		crew.hide_speech()
	_update_security_alarm_lights()
	if impact_at < 0.0:
		return
	var bed_return := impact_at + 59.0/30.0
	if before < bed_return and elapsed >= bed_return:
		motor.global_position = world.blockout.inclined_lift.travel_audio.global_position
		motor.panning_strength = 0.55
		motor.stream = MOTOR_RETURN
		motor.play()
	if elapsed >= impact_at + HANDOFF:
		restore()
		world._begin_crawler_boss()
		# Let the recorded audience finish over the first playable beats.
		var fade := motor.create_tween()
		fade.tween_property(motor,"volume_db",-55.0,.32)
		fade.tween_callback(motor.stop)

func landed() -> void:
	if impact_at < 0.0:
		# Pose sources are captured into the visible crew sprites on the next render.
		impact_at = elapsed + CONTACT.get_length()
		# Start both voices on contact so the mixer's stop ramp cannot shorten the silence.
		motor.global_position = world.blockout.mech.global_position
		motor.panning_strength = 1.0
		motor.stream = CONTACT
		descent.stop()
		motor.play()
		if _settings.get_setting(&"canned_laughter_enabled",true):
			audience.stream = REACTION
			audience.play()

func compose(camera: Camera3D) -> void:
	var natural := camera.global_transform
	var game_lens := camera.fov
	var mark := Vector3(PLAN.BOSS_MARK.x,0,PLAN.BOSS_MARK.y)
	var approach := smoothstep(.65,4.68,elapsed)
	var aim := Vector3(-.12,.61,.90).lerp(Vector3(1.20,.63,2.12),approach)
	var boom := Vector3(.38,7.35,11.7).lerp(Vector3(1.22,4.15,7.20),approach)
	var lens := lerpf(43.,37.,approach)
	var after := elapsed-impact_at if impact_at >= 0.0 else -1.0
	# Hold the human eyeline through the approach. The real landing motivates the wide cut.
	if impact_at >= 0.0:
		aim = Vector3(.10,.82,.80)
		boom = Vector3(1.22,7.65,12.0)
		lens = 42.0
		if after >= 0.0 and after < .36 and world._screen_shake_enabled():
			aim.y -= .29*exp(-11.0*after)*sin(23.0*after)
		if after >= .72:
			# The lamp keeps moving after its owner falls. Stay on the same side of the line.
			aim = Vector3(1.13,.40,3.02)
			boom = Vector3(1.18,3.64,5.55)
			lens = 34.0
	var target := world.to_global(mark+aim)
	camera.global_position = target+boom
	camera.look_at(target,Vector3.UP)
	var weight := smoothstep(0.0,.31,elapsed)*(1.0-smoothstep(1.40,2.41,after))
	camera.global_transform = natural.interpolate_with(camera.global_transform,weight)
	camera.fov = lerpf(game_lens,lens,weight)
	if _holding_weapon: _place_carry_pose()

func _place_carry_pose() -> void:
	var player = world.player
	var bridge = world.player_depth_bridge
	if not is_instance_valid(bridge) or not player.hand_presentation.grip_root.visible: return
	var angle := lerp_angle(2.96,2.58,smoothstep(4.82,5.82,elapsed))
	var map_axis: Vector2 = bridge.compensate_weapon_pixel_offset(Vector2.from_angle(angle))
	player.weapon_motion.rotation = map_axis.angle()-player.hand_anchor.global_rotation-player.reload_visual_pivot.rotation-player.held_weapon_sprite.rotation
	var shoulder: Vector2 = player.head_part.to_global(Vector2(11.5,24.5))
	var relative: Vector2 = shoulder-player.weapon_root.global_position
	var grip_at: Vector2 = player.weapon_root.global_position+bridge.compensate_weapon_pixel_offset(relative)
	var error: Vector2 = grip_at-player.hand_presentation.grip_right.global_position
	player.weapon_motion.position += player.hand_anchor.global_transform.basis_xform_inv(error)

func restore() -> void:
	if not active:
		return
	active = false
	var bus := AudioServer.get_bus_index(&"WorldSFX")
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus,i) == _world_cut:
			AudioServer.remove_bus_effect(bus,i)
			break
	if _suppressed_music:
		_settings.release_music(self)
	_clock.release_fullscreen_cue_time(self)
	if is_instance_valid(_vehicle):
		_vehicle.set_process_unhandled_key_input(_vehicle_input)
		if is_instance_valid(_vehicle.driver):
			_vehicle.set_physics_process(_vehicle_physics)
	if is_instance_valid(world.camera_3d):
		world.camera_3d.transform = native_camera
	if is_instance_valid(world.run_interface.ui_layer):
		world.run_interface.set_gameplay_hud_visible(_hud)
	var player := _control_lock.actor
	if is_instance_valid(player) and not player.dead:
		if _holding_weapon: player.weapon_motion.transform = _carry_rest
		player.clear_scripted_locomotion()
	_control_lock.release()
	if is_instance_valid(_security_lamp_root):
		_security_lamp_root.queue_free()
		_security_lamp_root = null
		_security_lights.clear()

func _exit_tree() -> void:
	restore()

