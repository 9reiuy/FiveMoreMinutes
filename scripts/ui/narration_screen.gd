extends Control
## Shared text-event presenter for opening, ending and day results.
## Each screen owns its destination, artwork and controls.

const PLAYBACK := preload("res://resources/story/story_playback.tres")
const SILENT_CHARACTERS := " \t\n，。！？、；：,.!?;:\"“”‘’"

@export var config: DemoConfig
var paragraphs: Array = []
var presentation_lines: Array = []
var current_line: Dictionary = {}
var paragraph_index := 0
var visible_characters := 0
var text_audio: AudioStreamPlayer
var pre_delay_remaining := 0.0
var post_delay_remaining := 0.0
var line_ready := false
var line_fade_alpha := 1.0
var _line_fade_elapsed := 0.0
var _character_accumulator := 0.0
var _audible_characters := 0


func _apply_current_line() -> void:
	current_line = {}
	visible_characters = 0
	_character_accumulator = 0.0
	_audible_characters = 0
	line_ready = false
	pre_delay_remaining = 0.0
	post_delay_remaining = 0.0
	if paragraph_index < 0 or paragraph_index >= paragraphs.size():
		return
	if paragraph_index < presentation_lines.size() and presentation_lines[paragraph_index] is Dictionary:
		current_line = presentation_lines[paragraph_index]
	pre_delay_remaining = maxf(0.0, float(current_line.get("pre_delay", 0.0)))
	_line_fade_elapsed = 0.0
	line_fade_alpha = 0.0 if float(current_line.get("fade_in", 0.0)) > 0.0 else 1.0
	_on_line_loaded()
	if pre_delay_remaining == 0.0:
		_begin_reveal()


func _begin_reveal() -> void:
	if str(paragraphs[paragraph_index]).is_empty() or _character_seconds() <= 0.0:
		visible_characters = str(paragraphs[paragraph_index]).length()
		_start_post_delay()


func _tick_paragraph(delta: float) -> void:
	if paragraph_index < 0 or paragraph_index >= paragraphs.size():
		return
	_update_line_fade(delta)
	if pre_delay_remaining > 0.0:
		pre_delay_remaining = maxf(0.0, pre_delay_remaining - delta)
		if pre_delay_remaining == 0.0:
			_begin_reveal()
		return
	if _paragraph_is_complete():
		if post_delay_remaining > 0.0:
			post_delay_remaining = maxf(0.0, post_delay_remaining - delta)
			if post_delay_remaining == 0.0:
				_mark_line_ready()
		return
	var text: String = paragraphs[paragraph_index]
	_character_accumulator += delta / maxf(0.001, _character_seconds())
	var count := mini(floori(_character_accumulator), text.length() - visible_characters)
	_character_accumulator -= count
	for i in range(visible_characters, visible_characters + count):
		_play_character_sound(text[i])
	visible_characters += count
	if _paragraph_is_complete():
		_start_post_delay()


func _advance_line() -> void:
	paragraph_index += 1
	_apply_current_line()


func _paragraph_is_complete() -> bool:
	return paragraph_index >= 0 and paragraph_index < paragraphs.size() and visible_characters >= str(paragraphs[paragraph_index]).length()


func _start_post_delay() -> void:
	post_delay_remaining = maxf(0.0, float(current_line.get("post_delay", current_line.get("display_duration", 0.0))))
	if post_delay_remaining == 0.0:
		_mark_line_ready()


func _mark_line_ready() -> void:
	if line_ready:
		return
	line_ready = true
	if not bool(current_line.get("wait_for_input", true)) and bool(current_line.get("auto_continue", false)):
		_on_auto_continue()


func _update_line_fade(delta: float) -> void:
	var fade_in := float(current_line.get("fade_in", 0.0))
	if fade_in > 0.0 and _line_fade_elapsed < fade_in:
		_line_fade_elapsed += delta
		line_fade_alpha = clampf(_line_fade_elapsed / fade_in, 0.0, 1.0)
	var fade_out := float(current_line.get("fade_out", 0.0))
	if fade_out > 0.0 and _paragraph_is_complete() and post_delay_remaining > 0.0 and post_delay_remaining <= fade_out:
		line_fade_alpha = clampf(post_delay_remaining / fade_out, 0.0, 1.0)


func _play_character_sound(character: String) -> void:
	if not bool(current_line.get("blip", true)) or SILENT_CHARACTERS.contains(character):
		return
	_audible_characters += 1
	if (_audible_characters - 1) % maxi(1, config.opening_text_sound_every_characters) == 0:
		text_audio.stop()
		text_audio.play()


func _character_seconds() -> float:
	return PLAYBACK.character_seconds(current_line, 1.0 / maxf(1.0, _default_cps()))


func _default_cps() -> float:
	return config.opening_characters_per_second


func _on_line_loaded() -> void:
	pass


func _on_auto_continue() -> void:
	pass


func _current_text_color() -> Color:
	return Color.from_string(str(current_line.get("text_color", "#C4C0C3")), Color("c4c0c3"))


func _current_font_size() -> int:
	return maxi(8, int(current_line.get("font_size", 20)))


func _current_alignment() -> HorizontalAlignment:
	match str(current_line.get("alignment", "center")):
		"left": return HORIZONTAL_ALIGNMENT_LEFT
		"right": return HORIZONTAL_ALIGNMENT_RIGHT
		_: return HORIZONTAL_ALIGNMENT_CENTER


func _current_text_y(center_y: float = 180.0) -> float:
	match str(current_line.get("position", "center")):
		"top": return 82.0
		"bottom": return 282.0
		_: return center_y
