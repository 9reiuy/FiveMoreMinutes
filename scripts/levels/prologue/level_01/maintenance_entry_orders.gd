extends RefCounted
## The third shot cuts to the real maintenance encounter. The gunman's signal
## brings the three responders through the closed service threshold.

enum Beat { AFTER_SHOT, DIALOGUE, ENTRANCE, RETURN }

const ORDER_LINE := "控制住她"
const LINES := ["...?", "她有武器!", ORDER_LINE]
const READ_SECONDS := [0.95, 1.65, 1.10]
const FIRST_GUNMAN_LINE := 1
const SIGNAL_LINE := 2
const JUMP_RATE := 1.25
const WAVE_RATE := 2.0
const STAGE_MOTION := preload("res://scripts/story/pixel_actor_stage_motion.gd")
const BLIPS := preload("res://scripts/audio/dialogue_blips.gd")
const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
const RICH_MARKUP := preload("res://scripts/ui/dialogue/dialogue_rich_markup.gd")
const YARN_PATH := YARN.REI_PROLOGUE
const YARN_NODE := &"Prologue_01_Maintenance"
const YARN_IDS := [&"entry_rei", &"entry_weapon", &"entry_restrain"]
const TYPE_CPS := 26.0
const ENTRANCE_SPACING := 0.22
const RETURN_SECONDS := 0.36

var world: Node3D
var bubble: DreamDialogueBubble
var gunman: EmployeeEnemy
var responders: Array[EmployeeEnemy] = []
var beat := Beat.AFTER_SHOT
var line_index := -1
var elapsed := 0.0
var entrance_age := 0.0
var crosshair_was_visible := false
var _live_lines: Array[String] = []
var _active_parsed: Dictionary = {}
var _active_read_seconds := 1.0
var _bubble_line_index := -1
var _voice: BLIPS


func prepare(host: Node3D, speech: DreamDialogueBubble) -> void:
	world = host
	bubble = speech
	_live_lines.clear()
	for i in LINES.size():
		_live_lines.append(YARN.get_line_text(YARN_PATH, YARN_NODE, YARN_IDS[i], LINES[i]))
	_bubble_line_index = -1
	if _voice == null and is_instance_valid(world):
		_voice = BLIPS.new()
		world.add_child(_voice)
	gunman = world.exit_guard
	if is_instance_valid(gunman):
		# He calls from beside the traffic lane, leaving a clear route for all three.
		gunman.global_position = Vector2(world.LINK_START_X - 3.4, world.LINK.end.y + 0.1) * world.CELL_PIXELS
		gunman.velocity = Vector2.ZERO
		gunman.reset_physics_interpolation()
	for node in world.enemy_root.get_children():
		var enemy := node as EmployeeEnemy
		if enemy != null and not enemy.dead and int(enemy.get_meta(&"dream_room_id", -1)) == 1 and enemy._weapon_is_melee():
			var lane := _door_lane(responders.size())
			responders.append(enemy)
			enemy.global_position = Vector2(world.GARAGE_MOUTH_X + 0.65, lane) * world.CELL_PIXELS
			enemy.reset_physics_interpolation()
			enemy.state = EmployeeEnemy.State.ATTACK_PLAYER
			enemy._apply_live_facing(Vector2.LEFT)
	if is_instance_valid(world.run_interface) and is_instance_valid(world.run_interface.crosshair):
		crosshair_was_visible = world.run_interface.crosshair.visible
		world.run_interface.crosshair.hide()


func _door_lane(index: int) -> float:
	# Stagger the three feet across the two-metre opening.
	return float(world.LINK.position.y) + [0.02, 0.98, 0.50][index % 3]


func advance(delta: float) -> void:
	elapsed += delta
	_advance_gunman_cue(delta)
	match beat:
		Beat.AFTER_SHOT:
			if elapsed >= 0.32:
				_next_line()
		Beat.DIALOGUE:
			if elapsed >= _active_read_seconds:
				if line_index + 1 < _live_lines.size():
					_next_line()
				else:
					if _voice != null:
						_voice.clear_line()
					bubble.dismiss(0.0)
					beat = Beat.ENTRANCE
					elapsed = 0.0
		Beat.ENTRANCE, Beat.RETURN:
			_walk_through_door(delta)
			if beat == Beat.ENTRANCE and _all_inside():
				world.dialogue_camera.end_dialogue_focus(RETURN_SECONDS)
				beat = Beat.RETURN
				elapsed = 0.0
			elif beat == Beat.RETURN and world.dialogue_camera.state == Dream3DDialogueCamera.FocusState.INACTIVE:
				world.finish_tutorial_post_cut_hold()

func _advance_gunman_cue(delta: float) -> void:
	if line_index < FIRST_GUNMAN_LINE or not is_instance_valid(gunman) or gunman.dead:
		return
	# The actors are dormant during the shot, so the director advances their eyes.
	gunman._update_enemy_blink(delta)
	if gunman.pixel_actions == null:
		return
	var signalling := beat == Beat.DIALOGUE and line_index == SIGNAL_LINE
	var jump_time := elapsed * JUMP_RATE if signalling else -1.0
	var raise_muzzle := beat == Beat.DIALOGUE and (line_index == FIRST_GUNMAN_LINE
		or (signalling and jump_time < STAGE_MOTION.TOUCHDOWN))
	gunman.pixel_actions.advance_armed_cue(raise_muzzle, jump_time, elapsed * WAVE_RATE, delta)


func _next_line() -> void:
	line_index += 1
	beat = Beat.DIALOGUE
	elapsed = 0.0
	_bubble_line_index = -1
	var raw_text: String = _live_lines[line_index] if line_index < _live_lines.size() else LINES[line_index]
	_active_parsed = RICH_MARKUP.parse(raw_text)
	var typing_dur := RICH_MARKUP.total_typing_duration(_active_parsed, TYPE_CPS)
	var base_read: float = READ_SECONDS[line_index] if line_index < READ_SECONDS.size() else 1.2
	_active_read_seconds = maxf(base_read, typing_dur + 0.45)
	if line_index == FIRST_GUNMAN_LINE:
		world.player.set_dialogue_speech_time(-1.0)
		if not is_instance_valid(gunman) or gunman.dead:
			world.finish_tutorial_post_cut_hold()
			return
		gunman._apply_live_facing(gunman.global_position.direction_to(world.player.global_position))
		_show_waiting_actor(gunman, 0.95)
		# Cut directly across the long corridor. The door and the speaker stay
		# in the same shot until the last responder has crossed its threshold.
		var camera: Dream3DDialogueCamera = world.dialogue_camera
		var previous_duration := camera.dialogue_enter_duration
		camera.dialogue_enter_duration = 0.0
		world.begin_dialogue_focus(gunman, Dream3DDialogueCamera.FocusMode.SPEAKER_FOCUS)
		camera.dialogue_enter_duration = previous_duration
		world.reset_tutorial_camera_push(0.22)
	elif line_index == SIGNAL_LINE and is_instance_valid(gunman) and not gunman.dead:
		gunman.enemy_blink_time_left = STAGE_MOTION.TOUCHDOWN / JUMP_RATE + 0.10


func update_bubble() -> void:
	if beat != Beat.DIALOGUE or not is_instance_valid(bubble):
		return
	var speaker: Node2D = world.player if line_index < FIRST_GUNMAN_LINE else gunman
	if not is_instance_valid(speaker):
		return
	var bridge: Node3D = world.player_depth_bridge if speaker == world.player else world._actor_bridge(speaker)
	var head: Vector3 = bridge.get_status_mark_world_position() if is_instance_valid(bridge) else world.get_gameplay_world_position(speaker.global_position, 1.05)
	var point: Vector2 = world.camera_3d.unproject_position(head)
	var line: String = _live_lines[line_index] if line_index < _live_lines.size() else LINES[line_index]
	var hud := world.player.get_presentation_hud_position(point) as Vector2
	if _bubble_line_index != line_index:
		_bubble_line_index = line_index
		bubble.begin_caption(line, hud)
		if line_index == SIGNAL_LINE and not bool(_active_parsed.get("has_style", false)):
			bubble.call(&"set_line_emphasis", true)
		if _voice != null:
			var bank: AudioStreamRandomizer = BLIPS.protagonist_bank(&"player", speaker) if speaker == world.player else BLIPS.EMPLOYEE
			_voice.begin_line(bank, str(_active_parsed.get("plain", line)))
	bubble.set_speaker_hud_position(hud)
	var vis := RICH_MARKUP.revealed_chars_at_time(_active_parsed, elapsed, TYPE_CPS)
	bubble.set_typing_progress(0.0, vis)
	if _voice != null:
		_voice.reveal(vis)
	if speaker == world.player:
		world.player.set_dialogue_speech_time(elapsed)


func _show_waiting_actor(enemy: EmployeeEnemy, blink_delay: float) -> void:
	enemy.enemy_blink_time_left = blink_delay
	enemy._update_weapon_aim()
	enemy._update_hand_presentation()
	enemy.set_room_preview_visible(true)
	enemy.set_player_vision_visible(true)
	world._wake_bridge(world._actor_bridge(enemy), true)


func _walk_through_door(delta: float) -> void:
	entrance_age += delta
	for i in responders.size():
		var enemy := responders[i]
		var step := clampf(entrance_age - i * ENTRANCE_SPACING, 0.0, delta)
		if step <= 0.0 or not is_instance_valid(enemy) or enemy.dead:
			continue
		if not enemy.room_preview_visible:
			_show_waiting_actor(enemy, 0.24 + 0.09 * i)
		enemy.velocity = Vector2.LEFT * enemy._get_current_move_speed()
		enemy.global_position += enemy.velocity * step
		enemy._update_human_animation(step)
		enemy._update_enemy_blink(step)
		enemy._update_weapon_aim()
		enemy._update_hand_presentation()


func _all_inside() -> bool:
	for enemy in responders:
		if is_instance_valid(enemy) and not enemy.dead and enemy.global_position.x > (world.LINK_START_X - 0.4) * world.CELL_PIXELS:
			return false
	return true


func finish() -> void:
	world.player.set_dialogue_speech_time(-1.0)
	if _voice != null and is_instance_valid(_voice):
		_voice.clear_line()
		_voice.queue_free()
		_voice = null
	if is_instance_valid(gunman) and gunman.pixel_actions != null and gunman.pixel_actions.armed_cue_active:
		gunman.pixel_actions.advance(&"", Vector2.ZERO, 1.0, 0.0)
	if is_instance_valid(bubble):
		bubble.dismiss(0.0)
	world.clear_dialogue_focus()
	for i in responders.size():
		var enemy := responders[i]
		if not is_instance_valid(enemy) or enemy.dead:
			continue
		# A continued save or an explicit skip starts just inside the same door.
		if beat != Beat.RETURN:
			enemy.global_position = Vector2(world.LINK_START_X - 1.5 + i * 0.4, _door_lane(i)) * world.CELL_PIXELS
			enemy.reset_physics_interpolation()
		world.sync_employee_ground_region(enemy)
	if crosshair_was_visible and is_instance_valid(world.run_interface):
		world.run_interface.crosshair.show()
