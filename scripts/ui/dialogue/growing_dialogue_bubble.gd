extends DreamDialogueBubble
## Character dialogue: a speaker-anchored, four-sided fade that grows with the
## revealed text. Gameplay and countdown ownership remain in the controller.

const DIALOGUE_FONT := preload("res://scripts/ui/pixel_font.gd")
const RICH_MARKUP := preload("res://scripts/ui/dialogue/dialogue_rich_markup.gd")
const GRADIENT_SHADER := preload("res://shaders/dialogue_gradient_halftone.gdshader")
const STYLE := preload("res://scripts/ui/dialogue/speech_bubble_style.gd")
const DEFAULT_STYLE := preload("res://resources/themes/speaker_bubble.tres")
const SHAKE_PADDING := Vector2(4.0, 4.0)

@export var speech_style: STYLE = DEFAULT_STYLE

var _fade: Tween
var _prefix := ""
var arrow_tip := Vector2.ZERO
var _below := false
var text_clip: Control
var _shaking_label: RichTextLabel
var _bold_font: FontVariation
var _shake_text := false
var _highlight_text := ""
var _highlight_color := Color.WHITE
var _rich_parsed: Dictionary = {}
var _rich_active := false
var _raw_text := ""
var _extra_shake_phrase := ""
var _visible_char_count := 0
var _text_width := 0.0
var _hint := false
const BLIPS := preload("res://scripts/audio/dialogue_blips.gd")
var _caption_voice: BLIPS
var _voice_bus: StringName = &"UI"
var _last_spoken_hint := ""
var _last_spoken_bank: AudioStreamRandomizer
var _compact_mode := true
var gradient_panel: ColorRect
var gradient_material: ShaderMaterial
var _timer_fill: ColorRect


func _ready() -> void:
	if speech_style == null:
		speech_style = DEFAULT_STYLE
	_text_width = maxf(1.0, speech_style.minimum_size.x - speech_style.horizontal_padding * 2.0)
	super._ready()
	# The inherited layout writes both frame sizes explicitly for each line.
	background.set_anchors_preset(Control.PRESET_TOP_LEFT)
	margin_container.set_anchors_preset(Control.PRESET_TOP_LEFT)
	gradient_panel = ColorRect.new()
	gradient_panel.name = "GradientHalftone"
	gradient_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gradient_material = ShaderMaterial.new()
	gradient_material.shader = GRADIENT_SHADER
	gradient_material.set_shader_parameter(&"panel_tint", speech_style.panel_color)
	gradient_material.set_shader_parameter(&"halftone_tint", speech_style.halftone_color)
	gradient_panel.material = gradient_material
	add_child(gradient_panel)
	move_child(gradient_panel, 0)
	background.hide()
	# The fading panel replaces the solid frame and its pointer. The dialogue
	# remains anchored to the speaker and the timer keeps its existing clock.
	speaker_arrow.hide()
	progress_track.hide()
	progress_fill_bar.hide()
	_timer_fill = ColorRect.new()
	_timer_fill.name = "RemainingTime"
	_timer_fill.color = speech_style.timer_color
	_timer_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_fill_clip.add_child(_timer_fill)
	_timer_fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text_clip = Control.new()
	text_clip.name = "TextClip"
	text_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_clip.clip_contents = true
	add_child(text_clip)
	dialogue_label.reparent(text_clip)
	dialogue_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	dialogue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialogue_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	margin_container.hide()
	hide()


func _exit_tree() -> void:
	if _fade and _fade.is_valid():
		_fade.kill()
	super._exit_tree()


func _setup_font() -> void:
	if dialogue_label == null:
		return
	dialogue_label.add_theme_font_override(&"font", DIALOGUE_FONT.get_font())
	dialogue_label.add_theme_font_size_override(&"font_size", speech_style.font_size)
	dialogue_label.add_theme_color_override(&"font_color", speech_style.text_color)
	dialogue_label.add_theme_color_override(&"font_outline_color", speech_style.outline_color)
	dialogue_label.add_theme_constant_override(&"outline_size", speech_style.outline_size)


func set_voice_bus(bus_name: StringName) -> void:
	_voice_bus = bus_name if not String(bus_name).is_empty() else &"UI"
	if _caption_voice != null:
		_caption_voice.set_bus_name(_voice_bus)


func present_hint(speaker: Vector2, text: String = "...", shake_text: bool = false) -> void:
	if not visible or _is_dismissing or _raw_text != text:
		begin_caption(text, speaker)
		_hint = true
		set_typing_progress(0, _current_text.length())
	if shake_text:
		if not _shake_text:
			set_line_emphasis(true)
	elif _shake_text:
		_shake_text = false
		if _rich_active or not _highlight_text.is_empty():
			_update_emphasized_text(_prefix)
			_layout()
		else:
			_clear_line_emphasis()
	set_speaker_hud_position(speaker)


func present_employee_line(speaker: Vector2, text: String, shake_text := false) -> void:
	present_spoken_line(speaker, text, BLIPS.EMPLOYEE, shake_text)


func present_radio_line(speaker: Vector2, text: String, shake_text := false) -> void:
	present_spoken_line(speaker, text, BLIPS.TERMINAL, shake_text, &"OHI_Radio")


func present_spoken_line(speaker: Vector2, text: String, bank: AudioStreamRandomizer, shake_text := false, voice_bus: StringName = &"") -> void:
	present_hint(speaker, text, shake_text)
	var effective_bus := voice_bus if not String(voice_bus).is_empty() else _voice_bus
	if _last_spoken_hint == text and _last_spoken_bank == bank and (_caption_voice != null and _caption_voice.bus == effective_bus):
		return
	_last_spoken_hint = text
	_last_spoken_bank = bank
	if _caption_voice == null:
		_caption_voice = BLIPS.new()
		_caption_voice.target_bus = effective_bus
		add_child(_caption_voice)
		visibility_changed.connect(_stop_hidden_voice)
	else:
		_caption_voice.set_bus_name(effective_bus)
	_caption_voice.begin_line(bank, _current_text, true)


func _stop_hidden_voice() -> void:
	if is_instance_valid(_caption_voice) and not is_visible_in_tree():
		_caption_voice.clear_line()


func set_line_emphasis(shake: bool, highlight: String = "", color: Color = Color.WHITE) -> void:
	_shake_text = shake
	_highlight_text = highlight
	_highlight_color = color
	_update_emphasized_text(_prefix)
	_layout()


func emphasize_phrase(phrase: String, _highlight: String = "") -> void:
	_extra_shake_phrase = phrase
	if not _extra_shake_phrase.is_empty():
		_rich_active = true
	_update_emphasized_text(_prefix)
	_layout()


func _ensure_rich_label() -> void:
	if _shaking_label != null:
		return
	_shaking_label = RichTextLabel.new()
	_shaking_label.name = "ShakingText"
	_shaking_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shaking_label.scroll_active = false
	_shaking_label.fit_content = true
	_shaking_label.bbcode_enabled = true
	_shaking_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shaking_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_shaking_label.autowrap_mode = dialogue_label.autowrap_mode
	var base_font := dialogue_label.get_theme_font(&"font")
	var base_size := dialogue_label.get_theme_font_size(&"font_size")
	_bold_font = FontVariation.new()
	_bold_font.base_font = base_font
	_bold_font.variation_embolden = 0.50
	_bold_font.spacing_glyph = 1
	_shaking_label.add_theme_font_override(&"normal_font", base_font)
	_shaking_label.add_theme_font_override(&"bold_font", _bold_font)
	_shaking_label.add_theme_font_size_override(&"normal_font_size", base_size)
	_shaking_label.add_theme_font_size_override(&"bold_font_size", base_size)
	_shaking_label.add_theme_color_override(&"default_color", dialogue_label.get_theme_color(&"font_color"))
	_shaking_label.add_theme_color_override(&"font_outline_color", dialogue_label.get_theme_color(&"font_outline_color"))
	_shaking_label.add_theme_constant_override(&"outline_size", dialogue_label.get_theme_constant(&"outline_size"))
	_shaking_label.install_effect(RICH_MARKUP.BlinkEffect.new())
	_shaking_label.hide()
	add_child(_shaking_label)


func _update_emphasized_text(prefix: String) -> void:
	if not _rich_active and not _shake_text and _highlight_text.is_empty():
		return
	_ensure_rich_label()
	var styled := ""
	if _rich_active and not _rich_parsed.is_empty():
		styled = RICH_MARKUP.build_bbcode_prefix(_rich_parsed, _visible_char_count, speech_style.font_size, _extra_shake_phrase)
	else:
		styled = prefix.replace("[", "[lb]")
		if not _highlight_text.is_empty():
			var start := _current_text.find(_highlight_text)
			if start >= 0 and prefix.length() > start:
				var end := mini(prefix.length(), start + _highlight_text.length())
				styled = "%s[color=#%s]%s[/color]%s" % [prefix.left(start).replace("[", "[lb]"),
					_highlight_color.to_html(false), prefix.substr(start, end - start).replace("[", "[lb]"),
					prefix.substr(end).replace("[", "[lb]")]
	if _shake_text:
		styled = "[shake rate=18 level=10 connected=0]%s[/shake]" % styled
	_shaking_label.text = styled
	dialogue_label.hide()
	_shaking_label.show()


func _clear_line_emphasis() -> void:
	_shake_text = false
	_highlight_text = ""
	_extra_shake_phrase = ""
	_rich_active = false
	_rich_parsed = {}
	_visible_char_count = 0
	if _shaking_label != null and _shaking_label.visible:
		_shaking_label.hide()
		_shaking_label.text = ""
		dialogue_label.show()


func _setup_options() -> void:
	if _compact_mode:
		_is_interrupt_mode = false
		interrupt_container.hide()
		normal_options_container.hide()
		options_container.hide()
	else:
		super._setup_options()


func show_dialogue(text: String, speaker: Vector2, choices: Array, interrupt_text: String = "") -> void:
	_clear_line_emphasis()
	_raw_text = text
	_rich_parsed = RICH_MARKUP.parse(text, speech_style.font_size)
	var plain := str(_rich_parsed.get("plain", text))
	_rich_active = bool(_rich_parsed.get("has_style", false))
	if _fade and _fade.is_valid():
		_fade.kill()
	if _dismiss_tween and _dismiss_tween.is_valid():
		_dismiss_tween.kill()
	_hint = false
	_compact_mode = choices.is_empty() and interrupt_text.is_empty()
	super.show_dialogue(plain, speaker, choices, interrupt_text)
	background.hide()
	speaker_arrow.hide()
	dialogue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialogue_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prefix = ""
	dialogue_label.text = ""
	dialogue_label.visible_characters = -1
	custom_minimum_size = Vector2.ZERO
	size = speech_style.minimum_size
	_text_width = maxf(1.0, size.x - speech_style.horizontal_padding * 2.0)
	if _compact_mode:
		options_container.hide()
	modulate.a = 0.0
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 1.0, speech_style.fade_in_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_layout()


func set_typing_progress(progress_ratio: float, visible_chars: int) -> void:
	_progress = clampf(progress_ratio, 0.0, 1.0)
	_visible_char_count = clampi(visible_chars, 0, _current_text.length())
	var prefix := _current_text.substr(0, _visible_char_count)
	if prefix != _prefix or _rich_active:
		var changed := prefix != _prefix
		_prefix = prefix
		dialogue_label.text = prefix
		dialogue_label.visible_characters = -1
		if changed or (_rich_active and _shaking_label == null):
			_update_emphasized_text(prefix)
			var longest_line := _measure_visible_width(prefix)
			var padding := speech_style.horizontal_padding * 2.0
			var width := clampf(longest_line + padding, speech_style.minimum_size.x, maxf(speech_style.minimum_size.x, speech_style.maximum_width))
			_text_width = maxf(1.0, width - padding)
			dialogue_label.size = Vector2(_text_width, 0)
			var content_h := dialogue_label.get_minimum_size().y
			if _shaking_label != null and _shaking_label.visible:
				_shaking_label.size = Vector2(_text_width + SHAKE_PADDING.x * 2.0, 0)
				content_h = maxf(content_h, float(_shaking_label.get_content_height()))
			var height := maxf(speech_style.minimum_size.y, content_h + speech_style.top_padding + speech_style.bottom_padding)
			size = Vector2(ceilf(width), ceilf(height))
	if not _compact_mode and _progress > 0.20 and _is_interrupt_mode:
		transition_to_normal_options()
	_layout()


func _measure_visible_width(prefix: String) -> float:
	var base_font: Font = DIALOGUE_FONT.get_font()
	if not _rich_active or _rich_parsed.is_empty():
		var longest := 0.0
		for line in prefix.split("\n"):
			longest = maxf(longest, base_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, speech_style.font_size).x)
		return longest
	var runs: Array = _rich_parsed.get("runs", [])
	var remaining := _visible_char_count
	var cur_line := 0.0
	var max_line := 0.0
	var has_bold := false
	for run in runs:
		if remaining <= 0:
			break
		var rtext := str(run.get("text", ""))
		if rtext.is_empty():
			continue
		var slice := rtext.left(mini(remaining, rtext.length()))
		remaining -= slice.length()
		var is_bold := bool(run.get("bold", false))
		if is_bold:
			has_bold = true
		var rfont: Font = _bold_font if (is_bold and _bold_font != null) else base_font
		var rsize := int(run.get("size", speech_style.font_size))
		var parts := slice.split("\n")
		for idx in range(parts.size()):
			if idx > 0:
				max_line = maxf(max_line, cur_line)
				cur_line = 0.0
			if not parts[idx].is_empty():
				cur_line += rfont.get_string_size(parts[idx], HORIZONTAL_ALIGNMENT_LEFT, -1, rsize).x
	max_line = maxf(max_line, cur_line)
	return max_line + (4.0 if has_bold else 0.0)


func _process(_delta: float) -> void:
	if visible:
		_layout()
		if not _compact_mode:
			_update_options_position()


func _layout() -> void:
	_update_bubble_position()
	if is_instance_valid(gradient_panel):
		gradient_panel.size = size
		gradient_material.set_shader_parameter(&"panel_size", size)
	if is_instance_valid(text_clip):
		text_clip.position = Vector2(speech_style.horizontal_padding, speech_style.top_padding)
		text_clip.size = Vector2(maxf(1, size.x - speech_style.horizontal_padding * 2.0), maxf(1, size.y - speech_style.top_padding - speech_style.bottom_padding))
		dialogue_label.position = Vector2.ZERO
		dialogue_label.size = Vector2(_text_width, dialogue_label.get_minimum_size().y)
		if _shaking_label != null and _shaking_label.visible:
			_shaking_label.position = text_clip.position - SHAKE_PADDING
			_shaking_label.size = Vector2(_text_width, maxf(dialogue_label.size.y, text_clip.size.y)) + SHAKE_PADDING * 2.0
	progress_bar_container.position = Vector2(speech_style.horizontal_padding, roundf(size.y - 5.0))
	progress_bar_container.size = Vector2(maxf(1, size.x - speech_style.horizontal_padding * 2.0), 1.0)
	_update_progress_bar(_progress)


func _update_progress_bar(progress_ratio: float) -> void:
	_progress = clampf(progress_ratio, 0.0, 1.0)
	if not is_instance_valid(progress_bar_container) or not is_instance_valid(progress_fill_clip):
		return
	if is_instance_valid(progress_track):
		progress_track.hide()
	if is_instance_valid(progress_fill_bar):
		progress_fill_bar.hide()
	var full_width := progress_bar_container.size.x
	var cut := roundf(full_width * _progress)
	progress_fill_clip.position = Vector2(cut, 0)
	progress_fill_clip.size = Vector2(maxf(0.0, full_width - cut), 1.0)
	progress_fill_clip.visible = _progress < 1.0


func _update_bubble_position() -> void:
	_below = _speaker_hud_pos.y - size.y - speech_style.space_above < SCREEN_MARGIN
	var y := _speaker_hud_pos.y + speech_style.space_below if _below else _speaker_hud_pos.y - size.y - speech_style.space_above
	position = Vector2(roundf(clampf(_speaker_hud_pos.x - size.x * 0.5, SCREEN_MARGIN, maxf(SCREEN_MARGIN, SCREEN_SIZE.x - size.x - SCREEN_MARGIN))), roundf(clampf(y, SCREEN_MARGIN, maxf(SCREEN_MARGIN, SCREEN_SIZE.y - size.y - SCREEN_MARGIN))))
	update_speaker_position()


func update_speaker_position() -> void:
	if is_instance_valid(speaker_arrow):
		speaker_arrow.hide()
	arrow_tip = (_speaker_hud_pos - position + Vector2(0, 4 if _below else -3)).round()


func dismiss(fade_time: float = NAN) -> void:
	if is_nan(fade_time):
		fade_time = speech_style.fade_out_seconds
	_last_spoken_hint = ""
	_last_spoken_bank = null
	if _caption_voice != null:
		_caption_voice.clear_line()
	if _is_dismissing:
		return
	_is_dismissing = true
	if _fade and _fade.is_valid():
		_fade.kill()
	if fade_time <= 0.0:
		hide()
		_raw_text = ""
		_clear_line_emphasis()
		options_container.hide()
		_is_dismissing = false
		return
	_fade = create_tween()
	_fade.set_parallel(true)
	_fade.tween_property(self, "modulate:a", 0.0, fade_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not _compact_mode:
		_fade.tween_property(options_container, "modulate:a", 0.0, fade_time)
	_fade.chain().tween_callback(func():
		hide()
		_raw_text = ""
		_clear_line_emphasis()
		options_container.hide()
		_is_dismissing = false
	)
