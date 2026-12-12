extends Node
## The Boss gives his order at the 0-2 garage safety exit.

const EMPLOYEE := preload("res://scenes/entities/employee_enemy.tscn")
const CONTROL_LOCK := preload("res://scripts/story/story_player_control_lock.gd")
const BOSS_ART := preload("res://scripts/levels/prologue/metro/metro_boss_art.gd")
const CHARACTER_COVERAGE := preload("res://scripts/dream/character_coverage_material.gd")
const SPEECH := preload("res://scripts/ui/dialogue/speech_bubble_host.gd")
const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
const RICH_MARKUP := preload("res://scripts/ui/dialogue/dialogue_rich_markup.gd")
const BLIPS := preload("res://scripts/audio/dialogue_blips.gd")
const LINES := [
	"[color=#7ed2f2]4092[/color] 的顶替流程今早就走完了，表彰稿都排好了。",
	"底下的安保折损直接走季度[color=#ff6464]耗材账[/color][pause=0.4/]，谁按住她，谁免这轮优化。",
	"别让她回到公司。",
]
const YARN_IDS := [&"boss_order_1", &"boss_order_2", &"boss_order"]
const LINE_READ_MIN := [1.85, 2.25, 1.45]
const TYPE_CPS := 24.0
const ENTRY_HOLD_SECONDS := .24
const PAN_SECONDS := 2.40
const DIALOGUE_START_BEFORE_PASSAGE := 4.15
const CONTACTS := preload("res://scripts/audio/contact_audio.gd")
const ESCORT_OFFSET_METRES := Vector2(-.65, .68)
const GAIT := preload("res://scripts/story/pixel_actor_gait.gd")
const SPEECH_WALK_METRES_PER_SECOND := GAIT.WORLD_WALK_SPEED * .9
const EXIT_WALK_METRES_PER_SECOND := GAIT.WORLD_WALK_SPEED
const DARK_PASSAGE_METRES := .98
const CAMERA_LOOK_AHEAD_METRES := .82
const WALL_COLLISION_MASK := 1 << 2
const RETURN_SECONDS := 1.75

enum Beat { IDLE, HOLD, PAN, SPEAK, WALK, RETURN, DONE }

var beat := Beat.IDLE
var _world: Node3D
var _boss_steps: AudioStreamPlayer3D
var _escort_steps: AudioStreamPlayer3D
var _speaker: EmployeeEnemy
var _visual: Node3D
var _escort: EmployeeEnemy
var _escort_visual: Node3D
var _escort_offset: Vector2
var _camera_mark: Marker2D
var _speech: SPEECH
var _bubble: SPEECH.BUBBLE
var _voice: BLIPS
var _exit_seam_x: float
var _exit: Vector2
var _elapsed := 0.0
var _line_index := -1
var _line_duration := 1.8
var _line_parsed: Dictionary = {}
var _saved_zoom: float
var _control_lock: CONTROL_LOCK
var _saved_crosshair: bool


func play(world: Node3D, area_offset: Vector2i, passage: Rect2i, exit_gate: PhysicsBody2D) -> void:
	_world = world
	_boss_steps = CONTACTS.steps(self, &"GarageSpeakerSteps", -22.0, 32.0)
	_escort_steps = CONTACTS.steps(self, &"GarageEscortSteps", -23.0, 32.0)
	var seam := Vector2(area_offset) + Vector2(passage.end.x - .5, passage.get_center().y - .5)
	# Centre the walking lanes and continue into the unlit storage passage.
	seam.y -= ESCORT_OFFSET_METRES.y * .5
	_exit_seam_x = seam.x * world.CELL_PIXELS
	_escort_offset = ESCORT_OFFSET_METRES * world.CELL_PIXELS
	var approach_distance := (ENTRY_HOLD_SECONDS + PAN_SECONDS) * SPEECH_WALK_METRES_PER_SECOND
	var start: Vector2 = Vector2(area_offset.x + passage.position.x - DIALOGUE_START_BEFORE_PASSAGE - approach_distance,
		seam.y) * world.CELL_PIXELS
	_exit = (seam + Vector2(DARK_PASSAGE_METRES, 0.0)) * world.CELL_PIXELS
	_speaker = _spawn_actor(&"GarageBossSpeaker", start, &"boss")
	_escort = _spawn_actor(&"GarageBossEscort", start + _escort_offset, &"waitress")
	# Stagger the first blinks until both faces are in the shot.
	_speaker.enemy_blink_time_left = ENTRY_HOLD_SECONDS + PAN_SECONDS + .55
	_escort.enemy_blink_time_left = _speaker.enemy_blink_time_left + .63
	if is_instance_valid(exit_gate):
		_speaker.add_collision_exception_with(exit_gate)
		_escort.add_collision_exception_with(exit_gate)
	_visual = world._spawn_depth_bridge(_speaker, [^"CharacterVisual"])
	_escort_visual = world._spawn_depth_bridge(_escort, [^"CharacterVisual"])

	var player: CharacterBody2D = world.player
	_control_lock = CONTROL_LOCK.new(player, CONTROL_LOCK.Mode.COMBAT_DIALOGUE)
	_saved_crosshair = world.run_interface.crosshair.visible
	_control_lock.hold(true)
	player.velocity = Vector2.ZERO
	world.run_interface.crosshair.hide()

	_camera_mark = Marker2D.new()
	add_child(_camera_mark)
	_update_camera_mark()
	_saved_zoom = world.dialogue_camera.dialogue_zoom_factor
	beat = Beat.HOLD


func _spawn_actor(actor_name: StringName, start: Vector2, archetype: StringName) -> EmployeeEnemy:
	var actor := EMPLOYEE.instantiate() as EmployeeEnemy
	actor.name = actor_name
	actor.position = start
	actor.configure_archetype(archetype)
	actor.remove_from_group(&"dream_enemies")
	actor.remove_from_group(&"employee_enemies")
	actor.set_meta(&"narrative_character_pose", true)
	add_child(actor)
	actor.set_room_runtime_active(false)
	actor.set_room_preview_visible(true)
	actor.collision_mask = WALL_COLLISION_MASK
	actor.body_collision.set_deferred(&"disabled", false)
	actor.hurtbox.set_deferred(&"monitorable", false)
	actor.hurtbox.set_deferred(&"collision_layer", 0)
	if archetype == &"boss":
		BOSS_ART.apply(actor)
	for part in actor.outline_controller.target_sprites:
		if part.material is ShaderMaterial:
			part.material.set_shader_parameter(&"color_filter", Color.BLACK)
	actor._apply_live_facing(Vector2.RIGHT)
	actor.pixel_actions = EmployeeEnemy.PIXEL_ACTIONS.new(start)
	actor.pixel_actions.unarmed_heading = Vector2.RIGHT
	actor.pixel_actions.advance(&"stand", Vector2.ZERO, 1.0, 0.0)
	return actor


func advance(delta: float) -> void:
	match beat:
		Beat.HOLD:
			_advance_walk(delta)
			_elapsed += delta
			if _elapsed >= ENTRY_HOLD_SECONDS:
				_begin_pan()
		Beat.PAN:
			_advance_walk(delta)
			if _world.dialogue_camera.state == Dream3DDialogueCamera.FocusState.ACTIVE:
				beat = Beat.SPEAK
				_elapsed = 0.0
				_line_index = -1
				_world._update_camera_and_actor_projection()
				_advance_line()
		Beat.SPEAK, Beat.WALK:
			var reached_exit := _advance_walk(delta)
			if beat == Beat.SPEAK:
				_elapsed += delta
				if is_instance_valid(_bubble) and not _line_parsed.is_empty():
					var vis := RICH_MARKUP.revealed_chars_at_time(_line_parsed, _elapsed, TYPE_CPS)
					_bubble.set_typing_progress(0.0, vis)
					if is_instance_valid(_voice):
						_voice.reveal(vis)
				if _elapsed >= _line_duration:
					if _line_index + 1 < LINES.size():
						_advance_line()
					else:
						if is_instance_valid(_voice):
							_voice.clear_line()
						if is_instance_valid(_bubble):
							_bubble.dismiss(.14)
						beat = Beat.WALK
			if beat == Beat.WALK and reached_exit:
				_escort.hide()
				if is_instance_valid(_escort_visual):
					_escort_visual.hide()
				_world.dialogue_camera.end_dialogue_focus(RETURN_SECONDS)
				beat = Beat.RETURN
		Beat.RETURN:
			if _world.dialogue_camera.state == Dream3DDialogueCamera.FocusState.INACTIVE:
				_finish()


func _advance_walk(delta: float) -> bool:
	var leaving := beat == Beat.WALK
	var speed := EXIT_WALK_METRES_PER_SECOND if leaving else SPEECH_WALK_METRES_PER_SECOND
	var boss_target := _exit if leaving else Vector2(_exit_seam_x - .39 * _world.CELL_PIXELS, _exit.y)
	var boss_at_exit := _walk_actor(_speaker, boss_target, speed, delta)
	_darken_in_passage(_speaker, _visual)
	var escort_target := _speaker.position + _escort_offset
	if leaving and boss_at_exit:
		if _speaker.visible:
			_speaker.hide()
			if is_instance_valid(_visual):
				_visual.hide()
		# Once the leader has left, let the second actor reach the same threshold.
		escort_target = _exit + Vector2(0.0, _escort_offset.y)
	var escort_at_target := _walk_actor(_escort, escort_target, speed, delta)
	_darken_in_passage(_escort, _escort_visual)
	_update_camera_mark()
	return leaving and boss_at_exit and escort_at_target


func _walk_actor(actor: EmployeeEnemy, target: Vector2, speed: float, delta: float) -> bool:
	var previous := actor.position
	var step := previous.move_toward(target, speed * _world.CELL_PIXELS * delta) - previous
	var obstacle := actor.move_and_collide(step)
	var movement := actor.position - previous
	actor.velocity = movement / delta if delta > 0.0 else Vector2.ZERO
	var moving := not movement.is_zero_approx()
	var actions := actor.pixel_actions
	var previous_phase := actions.phase
	var walking := actions.action == &"walk"
	actions.advance(&"walk" if moving else &"stand", actor.velocity, actor.velocity.length() / DemoConfig.DEFAULT_PLAYER_MOVE_SPEED, delta)
	# This director owns the audio while combat is dormant. Only sound a
	# footfall when the displayed shoe reaches the middle of its support.
	if walking and moving and actor.visible and floori(previous_phase * 2.0 + .5) % 2 != floori(actions.phase * 2.0 + .5) % 2:
		var steps := _boss_steps if actor == _speaker else _escort_steps
		CONTACTS.plant(steps, _world.get_gameplay_world_position(actor.global_position, .05))
	# This director owns animation while the actors' combat processing is dormant.
	actor._update_enemy_blink(delta)
	return obstacle != null or actor.position.is_equal_approx(target)


func _darken_in_passage(actor: EmployeeEnemy, visual: Node3D) -> void:
	if actor.position.x <= _exit_seam_x:
		return
	var brightness := 1.0 - smoothstep(_exit_seam_x, _exit.x, actor.position.x)
	if actor.modulate.r == 1.0 and is_instance_valid(visual) and visual.lit_material != null:
		CHARACTER_COVERAGE.set_parameter(visual.lit_material, &"actor_pixel_rim_enabled", false)
	actor.modulate = Color(brightness, brightness, brightness)
	# The parts' outline shader supplies its own RGB and ignores CanvasItem modulate.
	for part in actor.outline_controller.target_sprites:
		if part.material is ShaderMaterial:
			part.material.set_shader_parameter(&"color_filter_strength", 1.0 - brightness)


func _update_camera_mark() -> void:
	var cell_size: float = _world.CELL_PIXELS
	var focus := _speaker.position.lerp(_escort.position, .5)
	focus.x = minf(focus.x + CAMERA_LOOK_AHEAD_METRES * cell_size, _exit_seam_x - cell_size)
	_camera_mark.position = focus


func _begin_pan() -> void:
	var camera: Dream3DDialogueCamera = _world.dialogue_camera
	var enter_duration := camera.dialogue_enter_duration
	camera.dialogue_zoom_factor = .73
	camera.dialogue_enter_duration = PAN_SECONDS
	_world.begin_dialogue_focus(_camera_mark, Dream3DDialogueCamera.FocusMode.SPEAKER_FOCUS)
	camera.dialogue_enter_duration = enter_duration
	beat = Beat.PAN


func cancel() -> void:
	if beat not in [Beat.IDLE, Beat.DONE]:
		_finish()


func _exit_tree() -> void:
	cancel()


func _advance_line() -> void:
	_line_index += 1
	_elapsed = 0.0
	if not is_instance_valid(_speech):
		var layer := CanvasLayer.new()
		layer.name = "GarageBossSpeech"
		layer.layer = 24
		layer.set_meta(&"world_post_effect", true)
		add_child(layer)
		_speech = SPEECH.new()
		layer.add_child(_speech)
		_bubble = _speech.bubble
	if not is_instance_valid(_voice):
		_voice = BLIPS.new()
		add_child(_voice)
	var fallback: String = LINES[_line_index]
	var live_line := YARN.get_line_text(YARN.REI_PROLOGUE, &"Prologue_02_Garage", YARN_IDS[_line_index], fallback)
	_line_parsed = RICH_MARKUP.parse(live_line)
	var typing_sec := RICH_MARKUP.total_typing_duration(_line_parsed, TYPE_CPS)
	_line_duration = maxf(float(LINE_READ_MIN[_line_index]), typing_sec + 0.55)
	_speech.follow(_world.camera_3d, _speech_head())
	_bubble.scale = Vector2.ONE * 1.15
	_bubble.begin_caption(live_line, _bubble.get_speaker_hud_position())
	_bubble.set_typing_progress(0.0, 1)
	_bubble.pivot_offset = Vector2(_bubble.size.x * 0.5, _bubble.size.y)
	_voice.begin_line(BLIPS.EMPLOYEE, str(_line_parsed.get("plain", live_line)), false)
	_voice.reveal(1)


func _speech_head() -> Vector3:
	return _world.get_gameplay_world_position(_speaker.global_position, 1.04)


func update_speech_anchor() -> void:
	if beat not in [Beat.SPEAK, Beat.WALK] or not is_instance_valid(_speech):
		return
	_speech.follow(_world.camera_3d, _speech_head())


func _finish() -> void:
	beat = Beat.DONE
	if is_instance_valid(_voice):
		_voice.clear_line()
	var player := _control_lock.actor
	_control_lock.release()
	for visual in [_visual, _escort_visual]:
		if is_instance_valid(visual):
			visual.hide()
			visual.queue_free()
	if not is_instance_valid(_world):
		return
	if is_instance_valid(_world.dialogue_camera):
		_world.clear_dialogue_focus()
		_world.dialogue_camera.dialogue_zoom_factor = _saved_zoom
	if is_instance_valid(player) and not player.dead and is_instance_valid(_world.run_interface.crosshair):
		_world.run_interface.crosshair.visible = _saved_crosshair
