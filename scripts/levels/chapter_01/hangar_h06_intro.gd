extends Node
## 1-1 First-Visit OHI-H06 Spotlight Pan Cutscene (~4.8s).
## 0.0~1.2s: Rei halts at gallery rail facing central dim pit -> "这里是……？"
## 1.2~2.4s: Cubic ease-in-out pan & zoom to central OHI-H06 + spotlights slam on + breaker/hum SFX
## 2.4~4.0s: 1.6s hold on OHI-H06, red sensor blink + soft hydraulic hiss + off-screen "这东西……是什么？"
## 4.0~4.8s: Smooth pan back past green-lit Room 206 arc onto Rei and unlock controls.

const CONTROL_LOCK := preload("res://scripts/story/story_player_control_lock.gd")
const SPEECH := preload("res://scripts/ui/dialogue/speech_bubble_host.gd")
const BLIPS := preload("res://scripts/audio/dialogue_blips.gd")
const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
const RICH_MARKUP := preload("res://scripts/ui/dialogue/dialogue_rich_markup.gd")
const MECHANICS := preload("res://scripts/audio/mechanical_audio.gd")
const BREAKER_SFX := preload("res://sfx/tutorial/arm_lower_latch.res")
const RELAY_SFX := preload("res://sfx/action_foley/flashlight_on.res")
const HUM_SFX := preload("res://sfx/preview/screen_wall_ambience.res")
const HISS_SFX := preload("res://sfx/metro/door_air_open.wav")

const T_PAN_START := 1.20
const T_HOLD_START := 2.40
const T_BLINK_AT := 2.55
const T_LINE2_AT := 2.45
const T_RETURN_START := 4.00
const T_END := 4.80
const LINE_CPS := 18.0
const ZOOM_FOV := 34.0

signal finished

var active := false
var elapsed := 0.0
var _world: Node3D
var _control_lock: CONTROL_LOCK
var _hud_was_visible := true
var _bubble_layer: CanvasLayer
var _bubble: SPEECH.BUBBLE
var _voice: BLIPS
var _breaker_player: AudioStreamPlayer3D
var _hum_player: AudioStreamPlayer3D
var _hiss_player: AudioStreamPlayer3D
var _optic_light: OmniLight3D
var _optic_mesh: MeshInstance3D
var _spotlights_fired := false
var _blink_fired := false
var _line_index := -1
var _line_started_at := 0.0
var _line_parsed: Dictionary = {}
var _line_raw := ""
var _line1_text := ""
var _line2_text := ""


func start(world: Node3D) -> void:
	if active or not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	_world = world
	active = true
	elapsed = 0.0
	_spotlights_fired = false
	_blink_fired = false
	_line_index = -1

	_line1_text = YARN.get_line_text(YARN.CHAPTER_ONE, &"Chapter1_01_HangarFirst", &"hangar_in_1", "这里是[pause=0.4/]……？")
	_line2_text = YARN.get_line_text(YARN.CHAPTER_ONE, &"Chapter1_01_HangarFirst", &"hangar_in_2", "这东西[pause=0.4/]……是什么？")

	var player: Node2D = _world.player
	player.clear_scripted_locomotion()
	player.velocity = Vector2.ZERO
	if player.has_method(&"_apply_facing_direction"):
		player.call(&"_apply_facing_direction", Vector2.LEFT)
	_control_lock = CONTROL_LOCK.new(player)
	_control_lock.hold(true)
	if is_instance_valid(_world.run_interface):
		_hud_was_visible = _world.run_interface.is_gameplay_hud_visible()
		_world.run_interface.set_gameplay_hud_visible(false)

	_bubble_layer = CanvasLayer.new()
	_bubble_layer.name = "HangarH06IntroSpeech"
	_bubble_layer.layer = 70
	if get_tree() != null:
		_bubble_layer.custom_viewport = get_tree().root
	add_child(_bubble_layer)
	_bubble = SPEECH.mount(_bubble_layer, &"HangarH06IntroBubble")

	_voice = BLIPS.new()
	add_child(_voice)

	# This director is a plain Node. Keep the cues owned by it and use world coordinates.
	var rig: Node3D = world.blockout._spot_key
	var machine: Node3D = world.blockout.mech
	var power_at := rig.global_position if is_instance_valid(rig) else machine.global_position + Vector3.UP * 6.0
	_breaker_player = MECHANICS.voice(self, &"SpotlightBreaker", BREAKER_SFX, power_at, -9.0, 38.0)
	_hum_player = MECHANICS.voice(self, &"StandbyHum", HUM_SFX, machine.global_position + Vector3.UP, -26.0, 34.0, &"Environment")
	_hum_player.max_db = -19.0
	_hiss_player = MECHANICS.voice(self, &"PressureRelief", HISS_SFX,
			machine.global_position + Vector3(1.3, 1.35, .2), -17.5, 30.0)
	_hiss_player.pitch_scale = .78

	_begin_line(0, _line1_text)


func advance(delta: float) -> void:
	if not active:
		return
	if not is_instance_valid(_world) or not is_instance_valid(_world.player) or _world.player.dead:
		cancel()
		return
	elapsed += delta

	# Phase 2 (1.2s): fire overhead spotlight reveal + heavy breaker & standby electrical hum
	if not _spotlights_fired and elapsed >= T_PAN_START:
		_spotlights_fired = true
		if is_instance_valid(_bubble):
			_bubble.dismiss(0.14)
		if is_instance_valid(_voice):
			_voice.clear_line()
		if _world.blockout != null:
			_world.blockout.play_spotlight_reveal(false)
		if is_instance_valid(_breaker_player):
			_breaker_player.stream = BREAKER_SFX
			_breaker_player.play()
			get_tree().create_timer(0.11, false, false, true).timeout.connect(func() -> void:
				if is_instance_valid(_breaker_player):
					_breaker_player.stream = RELAY_SFX
					_breaker_player.play()
			)
		if is_instance_valid(_hum_player):
			_hum_player.play()
			var hum_tw := create_tween()
			hum_tw.tween_property(_hum_player, "volume_db", -19.0, 0.55)

	# Phase 3 (2.65s): H06 crimson sensor blink + subtle hydraulic hiss
	if not _blink_fired and elapsed >= T_BLINK_AT:
		_blink_fired = true
		_trigger_h06_sensor_blink()
		if is_instance_valid(_hiss_player):
			_hiss_player.play()

	if _line_index < 1 and elapsed >= T_LINE2_AT:
		_begin_line(1, _line2_text)

	if elapsed >= T_RETURN_START + 0.25 and is_instance_valid(_bubble) and _bubble.visible:
		_bubble.dismiss(0.20)
		if is_instance_valid(_voice):
			_voice.clear_line()

	_update_bubble()

	if elapsed >= T_END:
		_complete()


func get_camera_lead(feet: Vector2, base_elevation: float) -> Vector3:
	if not active or not is_instance_valid(_world) or _world.blockout == null or not is_instance_valid(_world.blockout.mech):
		return Vector3.ZERO
	var mech_pos: Vector3 = _world.blockout.mech.position
	var target_lead := Vector3(mech_pos.x - feet.x, -base_elevation * 0.72, mech_pos.z - feet.y)
	if elapsed < T_PAN_START:
		return Vector3.ZERO
	if elapsed < T_HOLD_START:
		var u := clampf((elapsed - T_PAN_START) / (T_HOLD_START - T_PAN_START), 0.0, 1.0)
		return target_lead * _cubic_in_out(u)
	if elapsed < T_RETURN_START:
		return target_lead
	var r := clampf((elapsed - T_RETURN_START) / (T_END - T_RETURN_START), 0.0, 1.0)
	var eased_r := _cubic_in_out(r)
	# Return smoothly while grazing slightly north-west toward green-lit Room 206 direction
	var room206_arc := Vector3(-1.45, 0.0, -3.10) * sin(PI * r) * 0.42
	return target_lead.lerp(Vector3.ZERO, eased_r) + room206_arc


func get_camera_fov(base_fov: float) -> float:
	if not active:
		return base_fov
	if elapsed < T_PAN_START:
		return base_fov
	if elapsed < T_HOLD_START:
		var u := clampf((elapsed - T_PAN_START) / (T_HOLD_START - T_PAN_START), 0.0, 1.0)
		return lerpf(base_fov, ZOOM_FOV, _cubic_in_out(u))
	if elapsed < T_RETURN_START:
		return ZOOM_FOV
	var r := clampf((elapsed - T_RETURN_START) / (T_END - T_RETURN_START), 0.0, 1.0)
	return lerpf(ZOOM_FOV, base_fov, _cubic_in_out(r))


func _cubic_in_out(t: float) -> float:
	if t < 0.5:
		return 4.0 * t * t * t
	return 1.0 - pow(-2.0 * t + 2.0, 3.0) * 0.5


func _begin_line(idx: int, raw: String) -> void:
	_line_index = idx
	_line_started_at = elapsed
	_line_raw = raw
	_line_parsed = RICH_MARKUP.parse(raw, 13, false)
	if is_instance_valid(_bubble):
		_bubble.begin_caption(raw, _speaker_hud_anchor())
	if is_instance_valid(_voice):
		var bank := BLIPS.protagonist_bank(&"player", _world.player)
		_voice.begin_line(bank, str(_line_parsed.get("plain", raw)))


func _update_bubble() -> void:
	if _line_index < 0 or not is_instance_valid(_bubble) or not _bubble.visible:
		return
	var age := maxf(0.0, elapsed - _line_started_at)
	var vis := RICH_MARKUP.revealed_chars_at_time(_line_parsed, age, LINE_CPS)
	_bubble.set_speaker_hud_position(_speaker_hud_anchor())
	_bubble.set_typing_progress(1.0, vis)
	if is_instance_valid(_voice):
		_voice.reveal(vis)
	if is_instance_valid(_world) and is_instance_valid(_world.player):
		_world.player.set_dialogue_speech_time(age if vis < str(_line_parsed.get("plain", "")).length() else -1.0)


func _speaker_hud_anchor() -> Vector2:
	if not is_instance_valid(_world) or not is_instance_valid(_world.camera_3d):
		return Vector2(320.0, 200.0)
	var cam: Camera3D = _world.camera_3d
	var bridge: Node3D = _world.player_depth_bridge
	var head: Vector3 = bridge.get_status_mark_world_position() if is_instance_valid(bridge) else _world.get_gameplay_world_position(_world.player.global_position, 1.4)
	var vp: Vector2 = cam.get_viewport().get_visible_rect().size
	var canvas_sz: Vector2 = get_tree().root.get_visible_rect().size if get_tree() != null else DreamDialogueBubble.SCREEN_SIZE
	if not cam.is_position_behind(head):
		var pt := cam.unproject_position(head)
		if cam.get_viewport().get_visible_rect().grow(-18.0).has_point(pt):
			return SPEECH.to_canvas(pt, vp, canvas_sz, _world)
	# Line 2 off-screen voice floats cleanly from Rei's gallery side (bottom-right)
	return Vector2(canvas_sz.x * 0.78, canvas_sz.y * 0.80)


func _trigger_h06_sensor_blink() -> void:
	if not is_instance_valid(_world) or _world.blockout == null or not is_instance_valid(_world.blockout.mech):
		return
	var mech: Node3D = _world.blockout.mech
	_optic_light = OmniLight3D.new()
	_optic_light.name = "H06IntroSensorBlink"
	_optic_light.position = Vector3(0.32, 1.25, 0.58)
	_optic_light.light_color = Color("ff241c")
	_optic_light.light_energy = 0.0
	_optic_light.omni_range = 4.6
	_optic_light.omni_attenuation = 1.4
	_optic_light.shadow_enabled = false
	mech.add_child(_optic_light)

	_optic_mesh = MeshInstance3D.new()
	_optic_mesh.name = "H06IntroSensorLens"
	var sphere := SphereMesh.new()
	sphere.radius = 0.11
	sphere.height = 0.22
	_optic_mesh.mesh = sphere
	_optic_mesh.position = Vector3(0.28, 1.22, 0.52)
	var lens_mat := StandardMaterial3D.new()
	lens_mat.albedo_color = Color("ff2820")
	lens_mat.emission_enabled = true
	lens_mat.emission = Color("ff2418")
	lens_mat.emission_energy_multiplier = 0.0
	lens_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_optic_mesh.material_override = lens_mat
	mech.add_child(_optic_mesh)

	var tw := create_tween()
	tw.tween_property(_optic_light, "light_energy", 5.2, 0.07)
	tw.parallel().tween_property(lens_mat, "emission_energy_multiplier", 7.5, 0.07)
	tw.tween_property(_optic_light, "light_energy", 0.35, 0.11)
	tw.parallel().tween_property(lens_mat, "emission_energy_multiplier", 0.4, 0.11)
	tw.tween_property(_optic_light, "light_energy", 3.4, 0.08)
	tw.parallel().tween_property(lens_mat, "emission_energy_multiplier", 5.0, 0.08)
	tw.tween_property(_optic_light, "light_energy", 0.0, 0.42).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(lens_mat, "emission_energy_multiplier", 0.0, 0.42).set_trans(Tween.TRANS_SINE)


func _complete() -> void:
	_cleanup()
	finished.emit()


func cancel() -> void:
	if not active:
		return
	if is_instance_valid(_world) and _world.blockout != null and not _spotlights_fired:
		_world.blockout.play_spotlight_reveal(true)
	_cleanup()


func _cleanup() -> void:
	active = false
	if is_instance_valid(_world) and is_instance_valid(_world.player):
		_world.player.set_dialogue_speech_time(-1.0)
	if _control_lock != null:
		_control_lock.release()
		_control_lock = null
	if is_instance_valid(_world) and is_instance_valid(_world.run_interface):
		_world.run_interface.set_gameplay_hud_visible(_hud_was_visible)
	if is_instance_valid(_voice):
		_voice.clear_line()
	if is_instance_valid(_hum_player):
		_hum_player.stop()
	if is_instance_valid(_hiss_player):
		_hiss_player.stop()
	if is_instance_valid(_optic_light):
		_optic_light.queue_free()
		_optic_light = null
	if is_instance_valid(_optic_mesh):
		_optic_mesh.queue_free()
		_optic_mesh = null
	if is_instance_valid(_bubble_layer):
		_bubble_layer.queue_free()
		_bubble_layer = null
		_bubble = null


func _exit_tree() -> void:
	_cleanup()
