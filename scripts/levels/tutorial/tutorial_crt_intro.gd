extends Node
## State machine driving S0 OHI BIOS boot -> S1 OHI check-in with embedded green cursor ->
## S2 0.9s confirmation hold -> S3 2.4s TRANS_QUART pullback -> S4 Room 1 +0.3s handoff.

signal phase_changed(new_phase: int)
signal early_control_unlocked
signal pullback_landed
signal handoff_ready

enum Phase {
	LOWER_TERMINAL = -1,
	S0_BOOT,
	S1_CHECKIN,
	S2_CONFIRM,
	S3_PULLBACK,
	S4_HANDOFF,
	DONE,
}

const TERMINAL_UI := preload("res://scripts/levels/tutorial/tutorial_checkin_terminal.gd")

const SFX_BOOT_BEEP := preload("res://sfx/computer_fault_candidates/clip_03_drive_beep.wav")
const SFX_HDD_CLICK := preload("res://sfx/computer_fault_candidates/clip_02_drive_clicks.wav")
const SFX_LOGO_TONE := preload("res://sfx/preview/screen_wall_hover.wav")
const SFX_HOVER_BLIP := preload("res://sfx/Kenno_Deep Tech Vol 1.zip/DS/Deep Tech_DS_Scifi_UI_Mouse Cursor Selected.wav")
const SFX_MOUSE_CLICK := preload("res://sfx/Kenno_Deep Tech Vol 1.zip/DS/Deep Tech_DS_Scifi_UI_Mouse Click Designer.wav")
const SFX_CONFIRM_DING := preload("res://sfx/elevator_candidates/ding_bright_single.wav")
const SFX_CRT_HUM := preload("res://sfx/computer_fault_candidates/clip_06_psu_buzz.wav")
const SFX_VENT_AMBIENCE := preload("res://sfx/tutorial/room_air.res")
const VENT_VOLUME_DB := -26.428879
const SFX_RIGHT_CHIME := preload("res://sfx/elevator_candidates/ding_soft_modern.wav")

const S2_DURATION := 0.90
const S3_DURATION := 2.40
const S3_GLASS_REFLECTION_DELAY := 0.35
const S3_GLASS_REFLECTION_DURATION := 1.40
const S3_GLASS_REFLECTION_TARGET := 0.55
const S3_AUDIO_CROSSFADE_DURATION := 1.50
const S3_EARLY_UNLOCK_RATIO := 0.85
const S4_HANDOFF_DELAY := 0.30
const CROSSHAIR_FADE_DURATION := 0.30

const ANCHOR_FOV := 36.0
const ANCHOR_NEAR := 0.05
const ARRIVAL_HOLD := 0.20
const FOCUS_DURATION := 0.95

var world: Node3D
var tv_station: Node3D
var right_station: Node3D
var terminal: Node

var phase: int = Phase.S0_BOOT
var _phase_elapsed := 0.0
var _total_elapsed := 0.0
var _cleaned := false
var _early_unlocked := false
var _crosshair_unlocked := false
var _glass_reflection := 0.0
var _focus_elapsed := 0.0
var _room_dust: MultiMeshInstance3D
var _room_dust_was_visible := false

var _crosshair_tween: Tween
var _boot_beep: AudioStreamPlayer
var _hdd_click: AudioStreamPlayer
var _logo_tone: AudioStreamPlayer
var _hover_blip: AudioStreamPlayer
var _mouse_click: AudioStreamPlayer
var _confirm_ding: AudioStreamPlayer
var _crt_hum_2d: AudioStreamPlayer
var _vents: Array[AudioStreamPlayer3D] = []
var _crt_hum_3d: AudioStreamPlayer3D
var _right_chime_3d: AudioStreamPlayer3D


func setup(owner_world: Node3D, primary_tv: Node3D, guide_tv: Node3D, room_dust: MultiMeshInstance3D) -> void:
	world = owner_world
	tv_station = primary_tv
	right_station = guide_tv
	name = "TutorialCRTIntro"
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Close-up dust can project as bright squares over the green glass.
	_room_dust = room_dust
	if is_instance_valid(_room_dust):
		_room_dust_was_visible = _room_dust.visible
		_room_dust.hide()

	terminal = TERMINAL_UI.new()
	terminal.name = "TerminalUI"
	add_child(terminal)

	terminal.connect("hdd_tick_requested", _on_hdd_tick)
	terminal.connect("boot_finished", _on_boot_finished)
	terminal.connect("logo_revealed", _on_logo_revealed)
	terminal.connect("button_hover_changed", _on_button_hover_changed)
	terminal.connect("sign_in_clicked", _on_sign_in_clicked)

	_setup_audio()
	if tv_station.get("display_arm") != null:
		tv_station.display_arm.latched.connect(_on_first_monitor_latched)
		tv_station.call("snap_deployed", true)
	_enter_phase(Phase.S0_BOOT)
	call_deferred("_sync_locked_mouse_and_crosshair")


func _make_looping_wav(base: AudioStream) -> AudioStream:
	if base is AudioStreamWAV:
		var dup := base.duplicate() as AudioStreamWAV
		dup.loop_mode = AudioStreamWAV.LOOP_FORWARD
		dup.loop_begin = 0
		var sample_count := int(dup.get_length() * float(maxi(dup.mix_rate, 1)))
		if sample_count > 0:
			dup.loop_end = sample_count
		return dup
	return base


func _make_player_2d(
	title: String,
	stream: AudioStream,
	bus_name: StringName,
	db: float,
	pitch := 1.0
) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = title
	p.stream = stream
	p.bus = bus_name
	p.volume_db = db
	p.pitch_scale = pitch
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	return p


func _setup_audio() -> void:
	_boot_beep = _make_player_2d("IntroBootBeep", SFX_BOOT_BEEP, &"UI", -9.0, 1.0)
	_hdd_click = _make_player_2d("IntroHDDClick", SFX_HDD_CLICK, &"UI", -11.0, 1.04)
	_logo_tone = _make_player_2d("IntroLogoTone", SFX_LOGO_TONE, &"UI", -11.0, 0.96)
	_hover_blip = _make_player_2d("IntroHoverBlip", SFX_HOVER_BLIP, &"UI", -12.0, 1.08)
	_mouse_click = _make_player_2d("IntroMouseClick", SFX_MOUSE_CLICK, &"UI", -9.0, 1.0)
	_confirm_ding = _make_player_2d("IntroConfirmDing", SFX_CONFIRM_DING, &"UI", -6.0, 1.02)

	var hum_stream := _make_looping_wav(SFX_CRT_HUM)
	_crt_hum_2d = _make_player_2d("IntroCRTHum2D", hum_stream, &"SFX", -17.0, 1.0)
	for x: float in [-13.5, -5.5, 2.0]:
		var vent := AudioStreamPlayer3D.new()
		vent.name = "TutorialOverheadReturn%d" % (_vents.size() + 1)
		vent.stream = SFX_VENT_AMBIENCE
		vent.bus = &"SFX"
		vent.volume_db = -80.0
		vent.max_db = -80.0
		vent.unit_size = 4.2
		vent.max_distance = 12.0
		vent.panning_strength = 1.45
		vent.attenuation_filter_db = -6.0
		vent.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(vent)
		vent.global_position = world.to_global(Vector3(x, 2.86, 8.15))
		_vents.append(vent)

	var tv_node := tv_station.call("get_television_node") as Node3D if is_instance_valid(tv_station) else null
	if is_instance_valid(tv_node):
		_crt_hum_3d = AudioStreamPlayer3D.new()
		_crt_hum_3d.name = "IntroCRTHum3D"
		_crt_hum_3d.stream = hum_stream
		_crt_hum_3d.bus = &"SFX"
		_crt_hum_3d.volume_db = -80.0
		_crt_hum_3d.unit_size = 2.6
		_crt_hum_3d.max_distance = 14.0
		_crt_hum_3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		_crt_hum_3d.panning_strength = 1.8
		tv_node.add_child(_crt_hum_3d)

	var right_tv := right_station.call("get_television_node") as Node3D if is_instance_valid(right_station) else null
	if is_instance_valid(right_tv):
		_right_chime_3d = AudioStreamPlayer3D.new()
		_right_chime_3d.name = "RightRoomGuideChime"
		_right_chime_3d.stream = SFX_RIGHT_CHIME
		_right_chime_3d.bus = &"UI"
		_right_chime_3d.volume_db = -4.0
		_right_chime_3d.unit_size = 4.0
		_right_chime_3d.max_distance = 22.0
		right_tv.add_child(_right_chime_3d)


func _on_hdd_tick() -> void:
	if is_instance_valid(_hdd_click):
		_hdd_click.pitch_scale = randf_range(0.98, 1.08)
		_hdd_click.play()


func _on_boot_finished() -> void:
	if phase == Phase.S0_BOOT:
		_enter_phase(Phase.S1_CHECKIN)


func _on_logo_revealed() -> void:
	if is_instance_valid(_logo_tone):
		_logo_tone.play()


func _on_button_hover_changed(hovered: bool) -> void:
	if hovered and is_instance_valid(_hover_blip):
		_hover_blip.play()


func _on_sign_in_clicked() -> void:
	if is_instance_valid(_mouse_click):
		_mouse_click.play()
	if phase in [Phase.S0_BOOT, Phase.S1_CHECKIN]:
		_enter_phase(Phase.S2_CONFIRM)


func _enter_phase(next_phase: int) -> void:
	phase = next_phase
	_phase_elapsed = 0.0
	match phase:
		Phase.LOWER_TERMINAL:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		Phase.S0_BOOT:
			terminal.set_process(true)
			tv_station.call("set_terminal_feed", terminal.call("get_texture"))
			_apply_glass_reflection(0.0)
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			if is_instance_valid(_crt_hum_2d) and not _crt_hum_2d.playing:
				_crt_hum_2d.volume_db = -17.0
				_crt_hum_2d.play()
			if is_instance_valid(_crt_hum_3d) and not _crt_hum_3d.playing:
				_crt_hum_3d.volume_db = -80.0
				_crt_hum_3d.play()
			if is_instance_valid(_boot_beep):
				_boot_beep.play()
		Phase.S1_CHECKIN:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		Phase.S2_CONFIRM:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			if is_instance_valid(_confirm_ding):
				_confirm_ding.play()
		Phase.S3_PULLBACK:
			if is_instance_valid(terminal):
				terminal.call("schedule_viewport_freeze", 14)
			if is_instance_valid(_crt_hum_3d) and not _crt_hum_3d.playing:
				_crt_hum_3d.volume_db = -80.0
				_crt_hum_3d.play()
			for index in _vents.size():
				var vent := _vents[index]
				if not vent.playing:
					vent.play(SFX_VENT_AMBIENCE.get_length() * index / _vents.size())
		Phase.S4_HANDOFF:
			tv_station.call("set_terminal_feed", null)
			_restore_room_dust()
			_apply_glass_reflection(S3_GLASS_REFLECTION_TARGET)
			_unlock_early_controls()
			if is_instance_valid(_crt_hum_2d):
				_crt_hum_2d.stop()
			if is_instance_valid(_crt_hum_3d):
				_crt_hum_3d.volume_db = -12.0
			_set_vent_gain(VENT_VOLUME_DB)
			pullback_landed.emit()
		Phase.DONE:
			handoff_ready.emit()
	phase_changed.emit(phase)


func _on_first_monitor_latched(extended: bool) -> void:
	if not extended and is_instance_valid(_crt_hum_3d):
		_crt_hum_3d.stop()


func play_right_room_chime() -> void:
	if not _cleaned and is_instance_valid(_right_chime_3d):
		_right_chime_3d.play()


func _process(delta: float) -> void:
	if _cleaned or phase == Phase.DONE or get_tree().paused:
		return
	var real_delta := maxf(delta / maxf(Engine.time_scale, 0.001), 0.0)
	_total_elapsed += real_delta
	_phase_elapsed += real_delta

	if not _early_unlocked:
		_sync_locked_mouse_and_crosshair()

	match phase:
		Phase.LOWER_TERMINAL:
			# Finish the physical stroke before taking the player into the glass.
			if tv_station.display_arm.extension() >= 1.0:
				_focus_elapsed += real_delta
				if _focus_elapsed >= ARRIVAL_HOLD + FOCUS_DURATION:
					_enter_phase(Phase.S0_BOOT)
		Phase.S2_CONFIRM:
			if _phase_elapsed >= S2_DURATION:
				_enter_phase(Phase.S3_PULLBACK)
		Phase.S3_PULLBACK:
			var t := clampf(_phase_elapsed / S3_DURATION, 0.0, 1.0)
			var refl_t := clampf((_phase_elapsed - S3_GLASS_REFLECTION_DELAY) / S3_GLASS_REFLECTION_DURATION, 0.0, 1.0)
			_apply_glass_reflection(refl_t * S3_GLASS_REFLECTION_TARGET)
			var audio_u := clampf(_phase_elapsed / S3_AUDIO_CROSSFADE_DURATION, 0.0, 1.0)
			_update_pullback_audio(audio_u)
			if not _early_unlocked and t >= S3_EARLY_UNLOCK_RATIO:
				_unlock_early_controls()
			if t >= 1.0:
				_enter_phase(Phase.S4_HANDOFF)
		Phase.S4_HANDOFF:
			if _phase_elapsed >= S4_HANDOFF_DELAY:
				_enter_phase(Phase.DONE)


func _update_pullback_audio(u: float) -> void:
	var t := clampf(u, 0.0, 1.0)
	if is_instance_valid(_crt_hum_2d):
		_crt_hum_2d.volume_db = -80.0 if t >= 0.99 else lerpf(-17.0, -78.0, smoothstep(0.0, 0.95, t))
	if is_instance_valid(_crt_hum_3d):
		_crt_hum_3d.volume_db = lerpf(-76.0, -12.0, smoothstep(0.05, 0.95, t))
	_set_vent_gain(lerpf(-78.0, VENT_VOLUME_DB, smoothstep(0.10, 0.95, t)))

func _set_vent_gain(gain_db: float) -> void:
	for vent in _vents:
		vent.volume_db = gain_db
		vent.max_db = gain_db


func _apply_glass_reflection(w: float) -> void:
	_glass_reflection = clampf(w, 0.0, 1.0)
	if is_instance_valid(tv_station):
		tv_station.call("set_glass_reflection", _glass_reflection)


func _sync_locked_mouse_and_crosshair() -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not is_instance_valid(world):
		return
	var ri: Variant = world.get("run_interface")
	if not is_instance_valid(ri):
		return
	var ch := ri.get("crosshair") as Control
	if is_instance_valid(ch) and not _crosshair_unlocked:
		ch.visible = false
		ch.modulate.a = 0.0


func _unlock_early_controls() -> void:
	if _early_unlocked:
		return
	_early_unlocked = true
	_crosshair_unlocked = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var root_vp := get_tree().root if get_tree() != null else null
	if root_vp != null:
		Input.warp_mouse(Vector2(root_vp.size) * 0.5)
	if is_instance_valid(world):
		var ri: Variant = world.get("run_interface")
		if is_instance_valid(ri):
			var ch := ri.get("crosshair") as Control
			if is_instance_valid(ch):
				ch.visible = true
				ch.modulate.a = 0.0
				if is_instance_valid(_crosshair_tween):
					_crosshair_tween.kill()
				_crosshair_tween = create_tween().set_ignore_time_scale(true)
				_crosshair_tween.tween_property(ch, "modulate:a", 1.0, CROSSHAIR_FADE_DURATION)
	early_control_unlocked.emit()


func _input(event: InputEvent) -> void:
	if _cleaned or phase >= Phase.S3_PULLBACK:
		return
	if phase == Phase.S1_CHECKIN and is_instance_valid(terminal):
		if bool(terminal.call("handle_input", event)):
			_mark_input_handled()
			return
	# Swallow stray attack/interact/dash clicks while terminal intro owns screen focus.
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_mark_input_handled()
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed:
			var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
			if code in [KEY_F, KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_TAB]:
				_mark_input_handled()


func _mark_input_handled() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()
	if get_tree() != null and get_tree().root != null and get_tree().root != vp:
		get_tree().root.set_input_as_handled()


func is_movement_locked() -> bool:
	return not _cleaned and not _early_unlocked and phase <= Phase.S3_PULLBACK


func is_input_locked() -> bool:
	return not _cleaned and phase < Phase.S4_HANDOFF and not _early_unlocked


func is_intro_blocking_hud() -> bool:
	return not _cleaned and phase < Phase.DONE


func is_camera_overridden() -> bool:
	return not _cleaned and phase <= Phase.S3_PULLBACK


func get_pullback_progress() -> float:
	if phase < Phase.S3_PULLBACK:
		return 0.0
	if phase == Phase.S3_PULLBACK:
		return clampf(_phase_elapsed / S3_DURATION, 0.0, 1.0)
	return 1.0


func _ease_in_out_quart(t: float) -> float:
	if t < 0.5:
		return 8.0 * t * t * t * t
	var f := -2.0 * t + 2.0
	return 1.0 - (f * f * f * f) * 0.5


func apply_camera_override(camera: Camera3D, target_room1_xform: Transform3D, target_room1_fov: float) -> bool:
	if not is_camera_overridden() or not is_instance_valid(camera) or not is_instance_valid(tv_station):
		return false
	var anchor_xform: Transform3D = tv_station.call("get_anchor_tv_global_transform")
	camera.near = ANCHOR_NEAR
	if phase == Phase.LOWER_TERMINAL:
		var wide := Transform3D(Basis.IDENTITY, tv_station.to_global(Vector3(-2.74, 3.60, 4.83)))
		wide = wide.looking_at(tv_station.to_global(Vector3(0.0, 1.89, 0.0)), tv_station.global_basis.y)
		var travel := smoothstep(0.0, FOCUS_DURATION, _focus_elapsed - ARRIVAL_HOLD)
		camera.global_transform = wide.interpolate_with(anchor_xform, travel)
		camera.fov = lerpf(37.0, ANCHOR_FOV, travel)
		return true
	if phase in [Phase.S0_BOOT, Phase.S1_CHECKIN, Phase.S2_CONFIRM]:
		var final_xform := anchor_xform
		if phase == Phase.S1_CHECKIN:
			var jitter := Vector3(sin(_total_elapsed * 17.0) * 0.0004, cos(_total_elapsed * 55.0) * 0.0005, 0.0)
			final_xform = final_xform.translated_local(jitter)
		camera.global_transform = final_xform
		camera.fov = ANCHOR_FOV
		return true

	# S3_PULLBACK: seamless 2.4s quadratic Bezier + TRANS_QUART EASE_IN_OUT curve toward Anchor_Room1
	var raw_t := clampf(_phase_elapsed / S3_DURATION, 0.0, 1.0)
	var u := _ease_in_out_quart(raw_t)
	var p0 := anchor_xform.origin
	var p2 := target_room1_xform.origin
	var p1 := Vector3(
		lerpf(p0.x, p2.x, 0.45),
		lerpf(p0.y, p2.y, 0.24),
		lerpf(p0.z, p2.z, 0.58)
	)
	var one_m := 1.0 - u
	var pos := one_m * one_m * p0 + 2.0 * one_m * u * p1 + u * u * p2
	var q0 := anchor_xform.basis.orthonormalized().get_rotation_quaternion()
	var q2 := target_room1_xform.basis.orthonormalized().get_rotation_quaternion()
	camera.global_transform = Transform3D(Basis(q0.slerp(q2, u)), pos)
	camera.fov = lerpf(ANCHOR_FOV, target_room1_fov, u)
	return true


func _restore_room_dust() -> void:
	if is_instance_valid(_room_dust):
		_room_dust.visible = _room_dust_was_visible
	_room_dust = null


func cleanup() -> void:
	if _cleaned:
		return
	_cleaned = true
	phase = Phase.DONE
	_early_unlocked = true
	_crosshair_unlocked = true
	if is_instance_valid(tv_station) and tv_station.custom_terminal_mode:
		tv_station.call("set_terminal_feed", null)
	_restore_room_dust()
	_apply_glass_reflection(S3_GLASS_REFLECTION_TARGET)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if is_instance_valid(_crosshair_tween):
		_crosshair_tween.kill()
		_crosshair_tween = null
	if is_instance_valid(world):
		var ri: Variant = world.get("run_interface")
		if is_instance_valid(ri):
			var ch := ri.get("crosshair") as Control
			if is_instance_valid(ch):
				ch.visible = true
				ch.modulate.a = 1.0
	for p in [
		_boot_beep, _hdd_click, _logo_tone, _hover_blip,
		_mouse_click, _confirm_ding, _crt_hum_2d,
		_crt_hum_3d, _right_chime_3d
	] + _vents:
		if is_instance_valid(p):
			p.stop()
			p.queue_free()
	_vents.clear()
	if is_instance_valid(terminal):
		terminal.queue_free()


func _exit_tree() -> void:
	var ancestor: Node = self
	while ancestor != null:
		if ancestor.has_meta(&"display_reparenting"):
			return
		ancestor = ancestor.get_parent()
	cleanup()
