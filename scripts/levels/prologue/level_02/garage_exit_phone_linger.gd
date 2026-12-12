extends Node
## Follow Rei into the dark passage, hold there, then pan to the dropped phone.
## The phone lights up and buzzes twice before the cut to 0-3 Storage.

signal completed

const CONTROL_LOCK := preload("res://scripts/story/story_player_control_lock.gd")
const PHONE_BUILDER := preload("res://scripts/story/rei_dropped_phone.gd")
const GARAGE_AREA := preload("res://scripts/levels/prologue/level_02/parking_garage_area.gd")
const FOOTSTEP_SMOKE := preload("res://scripts/dream/nyangeon_footstep_smoke.gd")
const BUZZ_STREAM := preload("res://sfx/phone_buzz.wav")

const WALK_METRES_PER_SECOND := 2.4
const ARRIVAL_DISTANCE := 3.0
const DARK_HOLD_SECONDS := 2.5
const PAN_END := 0.60
const BUZZ1_START := 1.00
const BUZZ1_END := 1.38
const BUZZ2_START := 1.73 # 0.35s pause after buzz 1
const BUZZ2_END := 2.11
const FADE_START := 2.38
const TOTAL_DURATION := 2.62

var active := false
var elapsed := 0.0
var camera_locked := false
var camera_position := Vector3.ZERO
var buzz_count := 0

var _world: Node3D
var _phone: Node3D
var _start_camera_position := Vector3.ZERO
var _target_camera_position := Vector3.ZERO
var _exit_dest_2d := Vector2.ZERO
var _fade_start_x := 0.0
var _player_view: Node3D
var _player_view_was_visible := true
var _saved_transparency: Dictionary[Sprite3D, float] = {}
var _suppress_smoke := false
var _control_lock: CONTROL_LOCK
var _saved_crosshair := false
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _buzz_voice: AudioStreamPlayer3D
var _buzz_echo: AudioStreamPlayer3D
var _buzz1_played := false
var _buzz2_played := false
var _lit_triggered := false


func start(world: Node3D, garage_offset: Vector2i, phone_node: Node3D, passage_destination: Vector2, fade_start_x: float) -> void:
	_world = world
	_phone = phone_node
	active = true
	elapsed = -DARK_HOLD_SECONDS
	camera_locked = false
	buzz_count = 0
	_buzz1_played = false
	_buzz2_played = false
	_lit_triggered = false

	_exit_dest_2d = passage_destination
	_exit_dest_2d.x = maxf(_exit_dest_2d.x, world._player_ground_anchor_position().x)
	_fade_start_x = fade_start_x
	_target_camera_position = Vector3(garage_offset.x, 0.0, garage_offset.y) + PHONE_BUILDER.LOCAL_POS
	if is_instance_valid(_phone):
		_target_camera_position = world.to_local(_phone.global_position)

	# Lock player controls & hide crosshair
	var player: CharacterBody2D = world.player
	_control_lock = CONTROL_LOCK.new(player, CONTROL_LOCK.Mode.COMBAT_DIALOGUE)
	_saved_crosshair = is_instance_valid(world.run_interface) and is_instance_valid(world.run_interface.crosshair) and world.run_interface.crosshair.visible
	_control_lock.hold(true)
	if is_instance_valid(world.run_interface) and is_instance_valid(world.run_interface.crosshair):
		world.run_interface.crosshair.hide()
	_player_view = world.player_depth_bridge
	if is_instance_valid(_player_view):
		_player_view_was_visible = _player_view.visible
		for sprite: Sprite3D in [_player_view.actor_sprite, _player_view.weapon_sprite, _player_view.attachment_sprite]:
			if is_instance_valid(sprite):
				_saved_transparency[sprite] = sprite.transparency
	_suppress_smoke = not bool(player.get_meta(FOOTSTEP_SMOKE.SUPPRESSION_META, false))
	if _suppress_smoke:
		player.set_meta(FOOTSTEP_SMOKE.SUPPRESSION_META, true)

	# Keep the garage vents under the phone. The linked score ducks for both buzzes.
	if is_instance_valid(world.level_ambience):
		world.level_ambience.play_fixed_level(&"0-2", GARAGE_AREA.AMBIENCE_SOURCES, garage_offset)

	# Prepare concrete-conducted 3D buzz voice + subtle garage echo tap
	var phone_world := Vector3(
		float(garage_offset.x) + PHONE_BUILDER.LOCAL_POS.x,
		PHONE_BUILDER.LOCAL_POS.y + 0.05,
		float(garage_offset.y) + PHONE_BUILDER.LOCAL_POS.z
	)
	_buzz_voice = _make_buzz_player("PhoneConcreteBuzz", phone_world, -4.5, 0.86)
	_buzz_echo = _make_buzz_player("PhoneGarageEcho", phone_world + Vector3(0.35, 0.45, -0.35), -15.5, 0.84)

	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "GarageExitBlackCut"
	_fade_layer.layer = 89
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade_rect)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _make_buzz_player(node_name: String, at: Vector3, db: float, pitch: float) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.name = node_name
	voice.bus = &"SFX"
	voice.stream = BUZZ_STREAM
	voice.volume_db = db
	voice.pitch_scale = pitch
	voice.unit_size = 9.0
	voice.max_distance = 36.0
	add_child(voice)
	voice.global_position = at
	return voice


func advance(delta: float) -> void:
	if not active:
		return
	if not camera_locked:
		var player := _control_lock.actor
		if is_instance_valid(player):
			var remaining := _exit_dest_2d - player.global_position
			if remaining.length() > ARRIVAL_DISTANCE:
				var dark_x := _exit_dest_2d.x - ARRIVAL_DISTANCE
				_set_player_visibility(1.0 - smoothstep(_fade_start_x, dark_x, player.global_position.x))
				var speed := minf(WALK_METRES_PER_SECOND * float(_world.CELL_PIXELS), remaining.length() * 16.0)
				player.set_scripted_locomotion(remaining, speed)
				return
			player.clear_scripted_locomotion()
		# Start the hold only once the step and the visual fade have both ended.
		_set_player_visibility(0.0)
		_start_camera_position = _world.camera_rig.position
		camera_position = _start_camera_position
		_target_camera_position.y = _start_camera_position.y
		camera_locked = true
		return

	var dt := delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
	elapsed += dt
	if elapsed <= 0.0:
		return

	var pan_t := clampf(elapsed / PAN_END, 0.0, 1.0)
	camera_position = _start_camera_position.lerp(_target_camera_position, _cubic_ease_in_out(pan_t))

	# 1.0~2.2s: Cold-blue screen glow + two physical buzzes (0.35s gap), zero spoiler UI
	if elapsed >= BUZZ1_START and not _lit_triggered:
		_lit_triggered = true
		if is_instance_valid(_phone) and _phone.has_method(&"set_screen_lit"):
			_phone.call(&"set_screen_lit", true, 1.15)
	if _lit_triggered and is_instance_valid(_phone) and _phone.has_method(&"set_screen_lit"):
		var fade_glow := 1.0 - smoothstep(FADE_START, TOTAL_DURATION, elapsed)
		var pulse := 1.05 + 0.14 * sin((elapsed - BUZZ1_START) * 5.2)
		_phone.call(&"set_screen_lit", true, pulse * fade_glow)

	var in_buzz1 := elapsed >= BUZZ1_START and elapsed <= BUZZ1_END
	var in_buzz2 := elapsed >= BUZZ2_START and elapsed <= BUZZ2_END
	if in_buzz1 and not _buzz1_played:
		_buzz1_played = true
		buzz_count += 1
		_trigger_buzz_audio()
	if in_buzz2 and not _buzz2_played:
		_buzz2_played = true
		buzz_count += 1
		_trigger_buzz_audio()

	if is_instance_valid(_phone) and _phone.has_method(&"set_vibration_offset"):
		if in_buzz1:
			_phone.call(&"set_vibration_offset", true, elapsed - BUZZ1_START)
		elif in_buzz2:
			_phone.call(&"set_vibration_offset", true, elapsed - BUZZ2_START)
		else:
			_phone.call(&"set_vibration_offset", false, 0.0)

	# 2.38~2.62s: Crisp cut to black before transitioning into 0-3
	if is_instance_valid(_fade_rect):
		_fade_rect.color.a = smoothstep(FADE_START, TOTAL_DURATION, elapsed)

	if elapsed >= TOTAL_DURATION:
		finish()


func _trigger_buzz_audio() -> void:
	if is_instance_valid(_buzz_voice):
		_buzz_voice.stop()
		_buzz_voice.play(0.0)
	if is_instance_valid(_buzz_echo):
		get_tree().create_timer(0.085, true, false, true).timeout.connect(func() -> void:
			if is_instance_valid(_buzz_echo):
				_buzz_echo.stop()
				_buzz_echo.play(0.0)
		)


func _cubic_ease_in_out(t: float) -> float:
	if t < 0.5:
		return 4.0 * t * t * t
	var p := -2.0 * t + 2.0
	return 1.0 - (p * p * p) * 0.5


func handoff_black_cover() -> CanvasLayer:
	var cover := _fade_layer
	_fade_layer = null
	_fade_rect = null
	return cover


func _set_player_visibility(weight: float) -> void:
	for sprite: Sprite3D in _saved_transparency:
		if is_instance_valid(sprite):
			sprite.transparency = lerpf(1.0, _saved_transparency[sprite], weight)
	if is_instance_valid(_player_view):
		_player_view.visible = _player_view_was_visible and weight > 0.0


func _restore_player_presentation() -> void:
	_set_player_visibility(1.0)
	var player := _control_lock.actor if _control_lock != null else null
	if _suppress_smoke and is_instance_valid(player):
		player.remove_meta(FOOTSTEP_SMOKE.SUPPRESSION_META)


func finish() -> void:
	if not active:
		return
	active = false
	if is_instance_valid(_phone) and _phone.has_method(&"set_vibration_offset"):
		_phone.call(&"set_vibration_offset", false, 0.0)
	if is_instance_valid(_buzz_voice):
		_buzz_voice.stop()
	if is_instance_valid(_buzz_echo):
		_buzz_echo.stop()
	var player := _control_lock.actor if _control_lock != null else null
	if is_instance_valid(player):
		player.clear_scripted_locomotion()
		player.velocity = Vector2.ZERO
	_restore_player_presentation()
	if _control_lock != null:
		_control_lock.release()
		_control_lock = null
	if _saved_crosshair and is_instance_valid(_world) and is_instance_valid(_world.run_interface) and is_instance_valid(_world.run_interface.crosshair):
		_world.run_interface.crosshair.show()
	completed.emit()


func cancel() -> void:
	if active:
		active = false
		_restore_player_presentation()
		if _control_lock != null:
			if is_instance_valid(_control_lock.actor):
				_control_lock.actor.clear_scripted_locomotion()
			_control_lock.release()
			_control_lock = null
	if is_instance_valid(_fade_layer):
		_fade_layer.queue_free()
		_fade_layer = null
		_fade_rect = null


func _exit_tree() -> void:
	cancel()
