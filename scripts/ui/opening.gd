extends "res://scripts/ui/narration_screen.gd"

signal opening_finished
signal return_to_menu_requested

const CITY_FRAME_SECONDS := 2.0
const CITY_MOVE_DURATION_SECONDS := 6.0

@export var replacement_text_sound: AudioStream
@export var ending_mode := false
@export var text_event_id: StringName = &"opening_first_night"
var ending_paragraphs = []:
	set(value):
		_set_ending_paragraphs(value)
## 需要醒目显示的段落文本（如"你饿死了"）：红色 + 两倍字号 + 轻微抖动。
var dramatic_text := "" # Legacy compatibility; new events use line.style = "dramatic".

@onready var return_button: Button = $ReturnToMenu
@onready var option_group: PixelOptionGroup = $OptionGroup
@onready var city_night: TextureRect = $NightCityBackground
@onready var story_text: Label = $FrameArea/StoryText
@onready var continue_arrow: Polygon2D = $FrameArea/ContinueArrow
@onready var ending_canvas: EndingTextCanvas = $EndingCanvas

var city_textures: Array[Texture2D] = [
	preload("res://art/Background/citynight_1.png"),
	preload("res://art/Background/citynight_2.png"),
]
var city_move_tween: Tween
var city_frame_elapsed := 0.0
var city_frame_index := 0
var input_enabled := false


func setup_paragraphs(values: Array) -> void:
	presentation_lines.clear()
	for value in values:
		presentation_lines.append({"text": str(value), "typewriter_speed": 0.05, "text_color": "#C4C0C3", "font_size": 20, "wait_for_input": true, "blip": true})
	paragraphs = values.duplicate()
	paragraph_index = 0
	visible_characters = 0
	if is_node_ready():
		_apply_current_line()
		queue_redraw()


func setup_text_event(event_id: StringName, replacements: Dictionary = {}) -> void:
	text_event_id = event_id
	presentation_lines = TextContent.get_event_lines(event_id, replacements)
	paragraphs.clear()
	for line in presentation_lines:
		paragraphs.append(str(line.get("text", "")) if line is Dictionary else "")
	paragraph_index = 0
	visible_characters = 0
	if is_node_ready():
		_apply_current_line()
		queue_redraw()


func _set_ending_paragraphs(value: Variant) -> void:
	var normalized: Array = []
	if value is Array:
		normalized = value.duplicate()
	elif value is PackedStringArray:
		normalized = Array(value)
	setup_paragraphs(normalized)

func _ready() -> void:
	if presentation_lines.is_empty():
		setup_text_event(text_event_id)
	$FrameArea.visible = not ending_mode
	ending_canvas.visible = ending_mode
	ending_canvas.configure(self)
	return_button.visible = false
	return_button.add_theme_font_override("font", PixelFont.get_font())
	return_button.add_theme_color_override("font_color", Color("8fb3bc"))
	return_button.add_theme_color_override("font_hover_color", Color("d5dde0"))
	return_button.add_theme_color_override("font_pressed_color", Color("d5dde0"))
	option_group.register_options([return_button])
	return_button.pressed.connect(_on_return_to_menu)
	text_audio = AudioStreamPlayer.new()
	text_audio.bus = &"UI"
	text_audio.volume_db = config.opening_text_sound_volume_db
	text_audio.stream = replacement_text_sound if replacement_text_sound != null else TextBlipFactory.create(config)
	add_child(text_audio)
	story_text.add_theme_font_override("font", PixelFont.get_font())
	if not ending_mode:
		_start_city_sequence()
	_apply_current_line()
	_update_story_text()
	queue_redraw()
	await get_tree().create_timer(0.25, false).timeout
	input_enabled = true


func _process(delta: float) -> void:
	_update_city_frames(delta)
	_tick_paragraph(delta)
	_update_story_text()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if paragraphs.is_empty() or not input_enabled or not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	if pre_delay_remaining > 0.0:
		return
	if not _paragraph_is_complete():
		# First press completes the current paragraph without playing a burst of sounds.
		visible_characters = paragraphs[paragraph_index].length()
		_update_story_text()
		queue_redraw()
		_start_post_delay()
	elif not line_ready:
		return
	elif paragraph_index < paragraphs.size() - 1:
		_advance_line()
	else:
		text_audio.stop()
		if ending_mode:
			input_enabled = false
			return_to_menu_requested.emit()
		else:
			input_enabled = false
			opening_finished.emit()
	accept_event()


func _on_return_to_menu() -> void:
	if not ending_mode:
		return
	input_enabled = false
	return_button.disabled = true
	return_to_menu_requested.emit()


func _start_city_sequence() -> void:
	# NightCity 按当前视口和纹理比例计算 Cover 尺寸，只做一次从下往上的位移。
	# 帧循环由 _update_city_frames 独立驱动，因此位移结束后仍继续播放。
	city_night.texture = city_textures[0]
	city_frame_index = 0
	city_frame_elapsed = 0.0
	var viewport_size := get_viewport_rect().size
	var source_size := city_night.texture.get_size()
	# 预留视口高度 12% 的纵向超扫描区域，保证不同宽高比下移动全程也不会露黑边。
	var desired_travel := viewport_size.y * 0.12
	var cover_scale := maxf(
		viewport_size.x / maxf(source_size.x, 1.0),
		(viewport_size.y + desired_travel) / maxf(source_size.y, 1.0)
	)
	var display_size := (source_size * cover_scale).ceil()
	var vertical_overflow := maxf(display_size.y - viewport_size.y, 0.0)
	var travel_distance := minf(desired_travel, vertical_overflow)
	var final_y := viewport_size.y - display_size.y
	var start_position := Vector2((viewport_size.x - display_size.x) * 0.5, final_y + travel_distance).round()
	var final_position := Vector2((viewport_size.x - display_size.x) * 0.5, final_y).round()
	city_night.position = start_position
	city_night.size = display_size
	city_move_tween = create_tween()
	city_move_tween.tween_property(city_night, "position", final_position, CITY_MOVE_DURATION_SECONDS).set_trans(Tween.TRANS_LINEAR)
	city_move_tween.finished.connect(func() -> void:
		# 位移只执行一次；结束时落在整数像素且不重启 Tween。
		city_night.position = final_position.round()
	)


func _update_city_frames(delta: float) -> void:
	if ending_mode or city_textures.is_empty():
		return
	city_frame_elapsed += delta
	while city_frame_elapsed >= CITY_FRAME_SECONDS:
		city_frame_elapsed -= CITY_FRAME_SECONDS
		city_frame_index = (city_frame_index + 1) % city_textures.size()
		city_night.texture = city_textures[city_frame_index]


func _update_story_text() -> void:
	if ending_mode or paragraphs.is_empty() or paragraph_index >= paragraphs.size():
		return
	story_text.text = paragraphs[paragraph_index].substr(0, visible_characters)
	story_text.modulate.a = line_fade_alpha
	story_text.add_theme_color_override("font_color", _current_text_color())
	story_text.add_theme_font_size_override("font_size", _current_font_size())
	story_text.horizontal_alignment = _current_alignment()
	continue_arrow.visible = _paragraph_is_complete() and line_ready and input_enabled and not return_button.visible
	if continue_arrow.visible:
		continue_arrow.position.y = 310.0 + sin(Time.get_ticks_msec() * 0.008) * 3.0


func _draw() -> void:
	if ending_mode or paragraphs.is_empty():
		return
	var font := PixelFont.get_font()
	var visible_text: String = paragraphs[paragraph_index].substr(0, visible_characters)
	var is_dramatic := _is_current_line_dramatic()
	if is_dramatic:
		# 醒目结局文本：红色 + 两倍字号 + 字间距 + 每个字独立轻微抖动。
		_draw_dramatic_text(self, font, visible_text)
	story_text.visible = not ending_mode and not is_dramatic
	continue_arrow.visible = not ending_mode and not is_dramatic and _paragraph_is_complete() and line_ready and input_enabled and not return_button.visible


func draw_ending_content(canvas: CanvasItem) -> void:
	if not ending_mode or paragraphs.is_empty() or paragraph_index >= paragraphs.size():
		return
	var font := PixelFont.get_font()
	var visible_text: String = paragraphs[paragraph_index].substr(0, visible_characters)
	var is_dramatic := _is_current_line_dramatic()
	if is_dramatic:
		_draw_dramatic_text(canvas, font, visible_text)
	else:
		canvas.draw_string(font, Vector2(0, _current_text_y()), visible_text, _current_alignment(), size.x, _current_font_size(), Color(_current_text_color(), _current_text_color().a * line_fade_alpha))


## 逐字绘制醒目文本：每字独立抖动（相位错开）+ 字间距，整行居中。
func _draw_dramatic_text(canvas: CanvasItem, font: Font, text: String) -> void:
	var glyph_size := _current_font_size()
	var letter_spacing := 10.0
	var chars: PackedStringArray = []
	for index in text.length():
		chars.append(text[index])
	# 测量每个字宽度并计算总宽，保证整行居中。
	var widths: Array[float] = []
	var total := 0.0
	for character in chars:
		var char_width := maxf(font.get_string_size(character, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size).x, float(glyph_size) * 0.9)
		widths.append(char_width)
		total += char_width
	if chars.size() > 1:
		total += letter_spacing * float(chars.size() - 1)
	var cursor_x := (size.x - total) * 0.5
	var time := Time.get_ticks_msec() * 0.001
	for index in chars.size():
		# 每个字独立的抖动相位，互不同步。
		var shake := Vector2(
			sin(time * 41.0 + float(index) * 2.3) * 2.0,
			cos(time * 33.0 + float(index) * 1.7) * 2.0
		)
		var dramatic_color := _current_text_color()
		canvas.draw_string(font, Vector2(cursor_x, _current_text_y()) + shake, chars[index], HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size, Color(dramatic_color, dramatic_color.a * line_fade_alpha))
		cursor_x += widths[index] + letter_spacing


func _on_line_loaded() -> void:
	if is_instance_valid(story_text):
		match str(current_line.get("position", "bottom")):
			"top": story_text.position.y = 55.0
			"center", "middle": story_text.position.y = 152.0
			_: story_text.position.y = 245.0


func _advance_line() -> void:
	super._advance_line()
	_update_story_text()
	queue_redraw()


func _on_auto_continue() -> void:
	if paragraph_index < paragraphs.size() - 1:
		_advance_line()
	else:
		input_enabled = false
		if ending_mode:
			return_to_menu_requested.emit()
		else:
			opening_finished.emit()


func _is_current_line_dramatic() -> bool:
	return str(current_line.get("style", "")) == "dramatic" or (not dramatic_text.is_empty() and paragraphs[paragraph_index] == dramatic_text)
