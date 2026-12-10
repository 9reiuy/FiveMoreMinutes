class_name PrologueStoryDialogue
extends CanvasLayer

## Shared Katana ZERO style dialogue & 1-2 choice overlay for 3D prologue story scenes.
## Projects each speaker's 3D world anchor onto the 640x360 HUD, supports [Space] speed-up/skip,
## and presents branching 1-2 halftone choices cleanly without hijacking unrelated HUDs.

signal line_started(line_id: StringName, line: Dictionary)
signal choice_selected(line_id: StringName, choice_index: int, choice: Dictionary)
signal sequence_finished(last_line_id: StringName)

const SPEECH := preload("res://scripts/ui/dialogue/speech_bubble_host.gd")
const CHOICE_LIST := preload("res://scripts/ui/dialogue/cinematic_choice_list.gd")
const CHOICE_LAYOUT := preload("res://resources/ui/compact_story_choices.tres")
const PLAYER_EXPRESSIONS := preload("res://scripts/entities/player_expression_effect.gd")
const RICH_MARKUP := preload("res://scripts/ui/dialogue/dialogue_rich_markup.gd")

const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
const PlaybackProfile := preload("res://scripts/story/story_playback_profile.gd")
const DEFAULT_PLAYBACK := preload("res://resources/story/story_playback.tres")

@export_file("*.yarn") var yarn_path := YARN.P2_PROLOGUE
@export var playback: PlaybackProfile = DEFAULT_PLAYBACK:
	set(value):
		playback = value if value != null else DEFAULT_PLAYBACK
		if is_instance_valid(_voice_player):
			_voice_player.volume_db = playback.volume_db

const LOGICAL_SIZE := Vector2(640.0, 360.0)
const LETTERBOX := preload("res://scripts/ui/dialogue/cinematic_letterbox.gd")


var _camera: Camera3D
var _anchors: Dictionary = {}
var _actors: Dictionary = {}

var _root: Control
var _letterbox: LETTERBOX
var _bubble: SPEECH.BUBBLE
var _choice_box: CHOICE_LIST
var _voice_player: AudioStreamPlayer

var _nodes: Dictionary = {}
var _current_id: StringName = &""
var _current_line: Dictionary = {}
var _line_version := 0
var _active := false
var _elapsed := 0.0
var _typing_duration := 0.0
var _hold_duration := 2.2
var _typed_chars := 0
var _total_chars := 0
var _line_plain_text := ""
var _line_pauses: Dictionary = {}
var _active_pause := 0.0
var _char_accum := 0.0
var _current_cps := 0.0
var _last_blip_char := -1
var _choices_shown := false
var _choice_open_elapsed := 0.0
var _hold_advance_timer := 0.0
var _finish_fired := false


static func attach_to(parent: Node, overlay_name: StringName) -> PrologueStoryDialogue:
	var existing := parent.get_node_or_null(NodePath(overlay_name)) as PrologueStoryDialogue
	if existing != null:
		return existing
	var overlay := PrologueStoryDialogue.new()
	overlay.name = overlay_name
	parent.add_child(overlay)
	return overlay


func _ready() -> void:
	layer = 44
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "PrologueDialogueRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_letterbox = LETTERBOX.new()
	_letterbox.name = "CinematicLetterbox"
	_root.add_child(_letterbox)

	_bubble = SPEECH.mount(_root, &"SpeakerBubble")

	_choice_box = CHOICE_LIST.new()
	_choice_box.layout = CHOICE_LAYOUT
	_choice_box.option_picked.connect(select_choice)
	_choice_box.name = "ChoiceStack"
	_choice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choice_box.hide()
	_root.add_child(_choice_box)

	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "VoiceBlip"
	_voice_player.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	_voice_player.volume_db = playback.volume_db
	add_child(_voice_player)


func set_camera(camera: Camera3D) -> void:
	_camera = camera


func set_anchors(anchors: Dictionary) -> void:
	_anchors = anchors.duplicate()


func set_actors(actors: Dictionary) -> void:
	_actors = actors.duplicate()


func clear_actor_states() -> void:
	_stop_all_speech()
	for actor_key: Variant in _actors.keys():
		_apply_actor_state(actor_key as StringName, &"neutral", &"neutral", false)


## Existing callers can request an immediate or explicitly timed change.
func set_letterbox(enabled: bool, duration: float = NAN) -> void:
	_letterbox.set_framed(enabled, _letterbox.style.quick_seconds if is_nan(duration) else duration)


## Use the shared story entrance/release timing, also available to a matching camera move.
func play_letterbox_transition(enabled: bool) -> float:
	return _letterbox.set_framed(enabled)


func is_letterbox_active() -> bool:
	return is_instance_valid(_letterbox) and _letterbox.is_active()


## A scene supplies world anchors, actors and named stage cues. The Yarn node owns their order.
func play_yarn(node_title: StringName, camera: Camera3D, anchors: Dictionary, actors: Dictionary = {}, cues: Dictionary = {}) -> bool:
	var compiled := YARN.compile_node(yarn_path, node_title, YARN.dispatch_stage_cue.bind(cues, node_title), _cue_line_revision)
	var nodes: Dictionary = compiled.nodes
	var start_id: StringName = compiled.start_id
	if not nodes.has(start_id):
		return false
	stop_sequence()
	set_camera(camera)
	set_anchors(anchors)
	set_actors(actors)
	_start_nodes(nodes, start_id)
	return true


func _cue_line_revision() -> int:
	return _line_version if _active and not is_queued_for_deletion() else -1


func start_script(nodes: Dictionary, start_id: StringName = &"start") -> void:
	stop_sequence()
	if nodes.has(start_id):
		_start_nodes(nodes.duplicate(true), start_id)


func _start_nodes(nodes: Dictionary, start_id: StringName) -> void:
	_nodes = nodes
	_active = true
	_begin_line(start_id)


func stop_sequence() -> void:
	_line_version += 1
	clear_actor_states()
	_active = false
	_nodes = {}
	_current_id = &""
	_current_line = {}
	_choices_shown = false
	_finish_fired = false
	_hold_advance_timer = 0.0
	_choice_box.conceal()
	if is_instance_valid(_bubble) and _bubble.visible:
		_bubble.dismiss(0.0)


func is_active() -> bool:
	return _active


func current_line_id() -> StringName:
	return _current_id


func has_pending_choices() -> bool:
	return _active and _choices_shown and _choice_box.interactive


func select_choice(index: int) -> bool:
	if not _active or not _choices_shown:
		return false
	var choices: Array = _current_line.get("choices", [])
	if index < 0 or index >= choices.size():
		return false
	var choice := choices[index] as Dictionary
	if not bool(choice.get("enabled", true)):
		return false
	_play_ui_confirm()
	_choice_box.conceal()
	_choices_shown = false
	var picked_id := _current_id
	var version := _line_version
	choice_selected.emit(picked_id, index, choice)
	if version != _line_version:
		return true
	var on_pick: Variant = choice.get("on_pick")
	if on_pick is Callable and (on_pick as Callable).is_valid():
		(on_pick as Callable).call()
		if version != _line_version:
			return true
	var on_finish: Variant = _current_line.get("on_finish")
	if on_finish is Callable and (on_finish as Callable).is_valid():
		(on_finish as Callable).call()
	if version == _line_version:
		_advance_to(StringName(str(choice.get("next", _current_line.get("next", "")))))
	return true


func fast_forward_or_advance() -> void:
	if not _active:
		return
	if _typed_chars < _total_chars or _active_pause > 0.0:
		_complete_typing_immediately()
		return
	var choices: Array = _current_line.get("choices", [])
	if not choices.is_empty():
		if _choice_box.interactive:
			select_choice(_choice_box.selected_index())
		return
	_complete_current_line()


func _process(delta: float) -> void:
	if not _active:
		return
	_sync_speaker_position()
	var holding_space := _is_speed_key_down()
	var speed := playback.fast_forward_multiplier if holding_space else 1.0

	if _typed_chars < _total_chars or _active_pause > 0.0:
		_elapsed += delta * speed
		if _active_pause > 0.0:
			_stop_all_speech()
			_active_pause = maxf(0.0, _active_pause - delta * speed)
			if _active_pause <= 0.0:
				if _typed_chars >= _total_chars:
					_on_typing_finished()
					return
				# Reveal the next glyph immediately when the timed pause ends (keeps 0.3s / 0.6s exact).
				_char_accum = 1.0
			else:
				_apply_bubble_progress(clampf(float(_typed_chars) / maxf(1.0, float(_total_chars)), 0.0, 1.0))
				return
		_sync_active_speaker_speech()
		_char_accum += delta * speed * _current_cps
		var step_chars := int(floor(_char_accum))
		if step_chars > 0:
			_char_accum -= float(step_chars)
			var prev_chars := _typed_chars
			var next_chars := _typed_chars
			for _k in step_chars:
				if next_chars >= _total_chars:
					break
				next_chars += 1
				if _line_pauses.has(next_chars):
					_active_pause = float(_line_pauses[next_chars])
					_line_pauses.erase(next_chars)
					_char_accum = 0.0
					break
			if next_chars > prev_chars:
				_on_chars_revealed(prev_chars, next_chars, holding_space)
				_typed_chars = next_chars
		if _typed_chars >= _total_chars and _active_pause <= 0.0:
			_on_typing_finished()
		else:
			_apply_bubble_progress(clampf(float(_typed_chars) / maxf(1.0, float(_total_chars)), 0.0, 1.0))
		return

	# Typing complete: either wait for choice or wait for player click / Space
	var choices: Array = _current_line.get("choices", [])
	if choices.is_empty():
		# Manual click/Space mode unless line explicitly declares auto_advance: true (e.g. mid-sentence phone interrupt)
		if _hold_duration < 0.0:
			_bubble.set_typing_progress(1.0, _total_chars)
			return
		_elapsed += delta * speed
		var hold_elapsed := _elapsed - _typing_duration
		var hold_ratio := clampf(hold_elapsed / maxf(0.05, _hold_duration), 0.0, 1.0)
		_bubble.set_typing_progress(hold_ratio, _total_chars)
		if hold_ratio >= 1.0:
			_complete_current_line()
		return

	# Choices active
	_choice_open_elapsed += delta
	var auto_timeout := float(_current_line.get("choice_timeout", 0.0))
	if auto_timeout > 0.0:
		var remain := clampf(_choice_open_elapsed / auto_timeout, 0.0, 1.0)
		_bubble.set_typing_progress(remain, _total_chars)
		if remain >= 1.0:
			var default_index := clampi(int(_current_line.get("default_choice", 0)), 0, choices.size() - 1)
			if not select_choice(default_index):
				select_choice(_choice_box.selected_index())
	else:
		_bubble.set_typing_progress(1.0, _total_chars)


func _input(event: InputEvent) -> void:
	if not _active:
		return
	if _choices_shown and _choice_box.handle_navigation(event):
		get_viewport().set_input_as_handled()
		return
	if not _choices_shown and event is InputEventJoypadButton and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		fast_forward_or_advance()
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		if not _choices_shown and code in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]:
			get_viewport().set_input_as_handled()
			fast_forward_or_advance()
			return
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if not _choices_shown:
				get_viewport().set_input_as_handled()
				fast_forward_or_advance()


func _begin_line(line_id: StringName) -> void:
	if not _nodes.has(line_id):
		_finish_sequence()
		return
	_current_id = line_id
	_line_version += 1
	var version := _line_version
	_current_line = (_nodes[line_id] as Dictionary).duplicate(true)
	var text := str(_current_line.get("text", ""))
	var parsed := RICH_MARKUP.parse(text)
	_line_plain_text = str(parsed.get("plain", text))
	_line_pauses = (parsed.get("pauses", {}) as Dictionary).duplicate()
	_active_pause = float(_line_pauses.get(0, 0.0))
	if _line_pauses.has(0):
		_line_pauses.erase(0)
	_current_cps = playback.line_cps(_current_line)
	_total_chars = _line_plain_text.length()
	_typed_chars = 0
	_char_accum = 0.0
	_elapsed = 0.0
	_typing_duration = float(_total_chars) / _current_cps if _total_chars > 0 else 0.0
	if bool(_current_line.get("auto_advance", false)):
		_hold_duration = float(_current_line.get("hold", playback.auto_hold_seconds))
	else:
		_hold_duration = -1.0
	_last_blip_char = -1
	_choices_shown = false
	_finish_fired = false
	_choice_open_elapsed = 0.0
	_hold_advance_timer = 0.0
	_choice_box.conceal()

	var hud_pos := _resolve_speaker_hud_pos()
	_bubble.begin_caption(text, hud_pos, true)
	_bubble.set_typing_progress(0.0, 0)
	_apply_line_emphasis()
	_apply_line_actor_states()
	_sync_speaker_position()

	var on_start: Variant = _current_line.get("on_start")
	if on_start is Callable and (on_start as Callable).is_valid():
		(on_start as Callable).call()
		if version != _line_version:
			return
	line_started.emit(line_id, _current_line)
	if version != _line_version:
		return

	if _total_chars == 0:
		_on_typing_finished()
	else:
		_sync_active_speaker_speech()


func _apply_line_emphasis() -> void:
	var shake_text := str(_current_line.get("shake", ""))
	if not shake_text.is_empty():
		_bubble.emphasize_phrase(shake_text)


func _apply_line_actor_states() -> void:
	_stop_all_speech()
	if _actors.is_empty():
		return
	var speaker_key := StringName(str(_current_line.get("speaker", "")))
	var keep_expr := bool(_current_line.get("keep_expr", false))
	var keep_listener := bool(_current_line.get("keep_listener", false))
	var expr_loop := bool(_current_line.get("expr_loop", true))
	if _actors.has(speaker_key):
		var sp_expr: Variant = _current_line.get("expr", &"neutral") if (not keep_expr or _current_line.has("expr")) else null
		var sp_fx: Variant = _current_line.get("fx", null)
		if sp_expr != null or sp_fx != null:
			_apply_actor_state(speaker_key, sp_expr, sp_fx, expr_loop)

	var listener_target := StringName(str(_current_line.get("listener_target", "")))
	var has_listener_override := _current_line.has("listener_expr") or _current_line.has("listener_fx")
	var l_expr: Variant = _current_line.get("listener_expr", &"neutral" if has_listener_override else null)
	var l_fx: Variant = _current_line.get("listener_fx", &"neutral" if has_listener_override else null)
	for raw_key: Variant in _actors.keys():
		var other_key := raw_key as StringName
		if other_key == speaker_key:
			continue
		if has_listener_override and (listener_target == &"" or other_key == listener_target):
			_apply_actor_state(other_key, l_expr, l_fx, true)
		elif not keep_listener:
			_apply_actor_state(other_key, &"neutral", &"neutral", false)


func _apply_actor_state(actor_key: StringName, expr_key: Variant, fx_key: Variant, loop: bool) -> void:
	if not _actors.has(actor_key):
		return
	var target: Variant = _actors[actor_key]
	if target is Dictionary:
		var apply_cb: Variant = (target as Dictionary).get("apply")
		if apply_cb is Callable and (apply_cb as Callable).is_valid():
			(apply_cb as Callable).call(expr_key, fx_key, loop)
		return
	if not is_instance_valid(target as Object):
		return
	var node := target as Object
	if node.has_method(&"play_character_expression"):
		var twintails := node.get(&"twintail_atlas") != null
		var resolved_row := PLAYER_EXPRESSIONS.resolve_row(expr_key if expr_key != null else &"neutral", twintails)
		var fx_override := -2
		if fx_key != null:
			fx_override = PLAYER_EXPRESSIONS.resolve_fx_row(fx_key)
		node.call(&"play_character_expression", resolved_row, loop, fx_override)
	elif node.has_method(&"apply_story_expression"):
		node.call(&"apply_story_expression", expr_key, fx_key, loop)


func _sync_active_speaker_speech() -> void:
	var speaker_key := StringName(str(_current_line.get("speaker", "")))
	_set_actor_speech(speaker_key, _elapsed)


func _stop_all_speech() -> void:
	for raw_key: Variant in _actors.keys():
		_set_actor_speech(raw_key as StringName, -1.0)


func _set_actor_speech(actor_key: StringName, elapsed: float) -> void:
	if not _actors.has(actor_key):
		return
	var target: Variant = _actors[actor_key]
	if target is Dictionary:
		var speech_cb: Variant = (target as Dictionary).get("speech")
		if speech_cb is Callable and (speech_cb as Callable).is_valid():
			(speech_cb as Callable).call(elapsed)
		return
	if is_instance_valid(target as Object) and (target as Object).has_method(&"set_dialogue_speech_time"):
		(target as Object).call(&"set_dialogue_speech_time", elapsed)


func _sync_speaker_position() -> void:
	var hud_pos := _resolve_speaker_hud_pos()
	_bubble.set_speaker_hud_position(hud_pos)


func _resolve_speaker_hud_pos() -> Vector2:
	var speaker_key: Variant = _current_line.get("speaker", &"")
	var world_pos := Vector3.ZERO
	var found := false
	var custom_anchor: Variant = _current_line.get("anchor")
	if custom_anchor is Vector3:
		world_pos = custom_anchor as Vector3
		found = true
	elif custom_anchor is Callable and (custom_anchor as Callable).is_valid():
		var res: Variant = (custom_anchor as Callable).call()
		if res is Vector3:
			world_pos = res as Vector3
			found = true
	elif _anchors.has(speaker_key):
		var anchor: Variant = _anchors[speaker_key]
		if anchor is Vector3:
			world_pos = anchor as Vector3
			found = true
		elif anchor is Callable and (anchor as Callable).is_valid():
			var res2: Variant = (anchor as Callable).call()
			if res2 is Vector3:
				world_pos = res2 as Vector3
				found = true

	if found and is_instance_valid(_camera) and _camera.is_inside_tree():
		if _camera.is_position_behind(world_pos):
			return Vector2(LOGICAL_SIZE.x * 0.5, LOGICAL_SIZE.y * 0.42)
		var projected := SPEECH.to_canvas(_camera.unproject_position(world_pos), get_viewport().get_visible_rect().size, LOGICAL_SIZE)
		var frame := _letterbox.target_safe_rect(LOGICAL_SIZE)
		var min_y := minf(frame.get_center().y, frame.position.y + (46.0 if _letterbox.enabled else 82.0))
		var max_y := maxf(frame.get_center().y, frame.end.y - (14.0 if _letterbox.enabled else 46.0))
		return Vector2(
			clampf(projected.x, 86.0, LOGICAL_SIZE.x - 86.0),
			clampf(projected.y, min_y, max_y)
		)
	return _current_line.get("hud_pos", Vector2(LOGICAL_SIZE.x * 0.5, LOGICAL_SIZE.y * 0.46)) as Vector2


func _complete_typing_immediately() -> void:
	if _typed_chars >= _total_chars and _active_pause <= 0.0:
		return
	_active_pause = 0.0
	_line_pauses.clear()
	_typed_chars = _total_chars
	_elapsed = _typing_duration
	_on_typing_finished()


func _on_typing_finished() -> void:
	_typed_chars = _total_chars
	_stop_all_speech()
	var choices: Array = _current_line.get("choices", [])
	_apply_bubble_progress(0.0 if (not choices.is_empty() or _hold_duration >= 0.0) else 1.0)
	if not choices.is_empty() and not _choices_shown:
		_show_choices(choices)


func _complete_current_line() -> void:
	if _finish_fired:
		return
	_finish_fired = true
	var version := _line_version
	var on_finish: Variant = _current_line.get("on_finish")
	if on_finish is Callable and (on_finish as Callable).is_valid():
		(on_finish as Callable).call()
	if version == _line_version:
		_advance_to(StringName(str(_current_line.get("next", ""))))


func _advance_to(next_id: StringName) -> void:
	if next_id == &"" or not _nodes.has(next_id):
		_finish_sequence()
	else:
		_begin_line(next_id)


func _finish_sequence() -> void:
	var last_id := _current_id
	stop_sequence()
	sequence_finished.emit(last_id)


func _apply_bubble_progress(bar_ratio: float) -> void:
	if is_instance_valid(_bubble):
		_bubble.set_typing_progress(bar_ratio, _typed_chars)


func _on_chars_revealed(from_idx: int, to_idx: int, fast: bool) -> void:
	if to_idx - _last_blip_char < (playback.characters_per_blip * (2 if fast else 1)):
		return
	var text := _line_plain_text
	var ch := text.substr(clampi(to_idx - 1, 0, maxi(0, text.length() - 1)), 1)
	if ch.strip_edges().is_empty():
		return
	var voice_key := StringName(str(_current_line.get("voice", "p2")))
	if voice_key == &"none" or not playback.voice_streams.has(voice_key):
		return
	_last_blip_char = to_idx
	if not is_instance_valid(_voice_player) or not _voice_player.is_inside_tree():
		return
	var stream := playback.voice_streams[voice_key] as AudioStream
	if stream == null:
		return
	_voice_player.stream = stream
	var base_pitch: float = playback.voice_pitches.get(voice_key, 1.0)
	_voice_player.pitch_scale = base_pitch + randf_range(-playback.pitch_variation, playback.pitch_variation)
	_voice_player.play()


func _show_choices(choices: Array) -> void:
	_choices_shown = true
	_choice_open_elapsed = 0.0
	_choice_box.present(choices, int(_current_line.get("default_choice", 0)),
		_letterbox.target_safe_rect(LOGICAL_SIZE), _letterbox.enabled)


func _is_speed_key_down() -> bool:
	return Input.is_key_pressed(KEY_SPACE)


func _play_ui_confirm() -> void:
	if is_instance_valid(_voice_player) and _voice_player.is_inside_tree():
		var bank := playback.voice_streams.get(playback.confirm_voice) as AudioStream
		if bank != null:
			_voice_player.stream = bank
			_voice_player.pitch_scale = playback.confirm_pitch
			_voice_player.play()
