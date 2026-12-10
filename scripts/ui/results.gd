extends "res://scripts/ui/narration_screen.gd"

const SFX := preload("res://scripts/audio/sfx_manager.gd")
const FORMAT := preload("res://scripts/ui/display_format.gd")

signal new_day_requested



@onready var start_button: Button = $StartNewDay
@onready var option_group: PixelOptionGroup = $OptionGroup

var summary: Dictionary = {}
var showing_summary := false
var door_transition_alpha := 0.0
var new_day_sequence_running := false
var work_sfx_played := false


func _ready() -> void:
	var early_special := (
		not bool(summary.get("is_sunday", false))
		and str(summary.get("reason", "")) == "梦中倒下"
		and float(summary.get("dream_end_minutes", 9999.0)) < float(config.early_nightmare_death_cutoff_minutes)
	)
	if early_special:
		presentation_lines = TextContent.get_event_lines(&"nightmare_early_death")
	else:
		match str(summary.get("attendance_status", "正常上班")):
			"正常上班": presentation_lines = TextContent.get_event_lines(&"wake_normal")
			"轻微迟到": presentation_lines = TextContent.get_event_lines(&"wake_slightly_late")
			"严重迟到": presentation_lines = TextContent.get_event_lines(&"wake_severely_late")
			"休息日": presentation_lines = TextContent.get_event_lines(&"wake_sunday")
			"失业": presentation_lines = TextContent.get_event_lines(&"wake_unemployed")
			_: presentation_lines = TextContent.get_event_lines(&"wake_absent")
	for weapon_name in summary.get("weapon_unlocks", []):
		presentation_lines.append_array(TextContent.get_event_lines(&"weapon_unlock_notice", {"weapon_name": weapon_name}))
	if bool(summary.get("unemployment_triggered", false)):
		presentation_lines.append_array(TextContent.get_event_lines(&"unemployment_notice"))
	for line in presentation_lines:
		paragraphs.append(str(line.get("text", "")) if line is Dictionary else "")
	_apply_current_line()
	text_audio = AudioStreamPlayer.new()
	text_audio.bus = &"UI"
	text_audio.volume_db = config.opening_text_sound_volume_db
	text_audio.stream = TextBlipFactory.create(config)
	add_child(text_audio)
	start_button.add_theme_font_override("font", PixelFont.get_font())
	start_button.add_theme_color_override("font_color", Color("8fb3bc"))
	start_button.add_theme_color_override("font_hover_color", Color("d5dde0"))
	start_button.add_theme_color_override("font_pressed_color", Color("d5dde0"))
	option_group.register_options([start_button])
	start_button.pressed.connect(_on_start_new_day)
	if paragraphs.is_empty():
		showing_summary = true
		start_button.show()
	queue_redraw()


func _process(delta: float) -> void:
	if not showing_summary:
		_tick_paragraph(delta)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if showing_summary or not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	if pre_delay_remaining > 0.0:
		return
	if not _paragraph_is_complete():
		visible_characters = paragraphs[paragraph_index].length()
		_start_post_delay()
	elif not line_ready:
		return
	elif paragraph_index < paragraphs.size() - 1:
		_advance_line()
	else:
		showing_summary = true
		start_button.visible = true
		text_audio.stop()
		_play_work_if_applicable()
	queue_redraw()
	accept_event()


func _on_start_new_day() -> void:
	if new_day_sequence_running:
		return
	new_day_sequence_running = true
	start_button.disabled = true
	SFX.play_event(&"home_door")
	var transition := create_tween()
	transition.tween_method(func(value: float): door_transition_alpha = value; queue_redraw(), 0.0, 1.0, maxf(0.12, config.door_open_close_gap_seconds))
	await transition.finished
	await get_tree().create_timer(0.18, false).timeout
	new_day_requested.emit()


func _play_work_if_applicable() -> void:
	if work_sfx_played or str(summary.get("attendance_status", "")) != "正常上班":
		return
	work_sfx_played = true
	SFX.play_event(&"work")


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("14151d"))
	var font := PixelFont.get_font()
	if not showing_summary:
		var visible_text: String = paragraphs[paragraph_index].substr(0, visible_characters)
		var line_color := _current_text_color()
		draw_string(font, Vector2(0, _current_text_y(178.0)), visible_text, _current_alignment(), 640, _current_font_size(), Color(line_color, line_color.a * line_fade_alpha))
		if _paragraph_is_complete() and line_ready:
			var bounce := sin(Time.get_ticks_msec() * 0.008) * 3.0
			var p := Vector2(320, 298 + bounce)
			draw_colored_polygon(PackedVector2Array([p+Vector2(-7,-4),p+Vector2(7,-4),p+Vector2(0,5)]),Color("8d8e98"))
		return
	draw_rect(Rect2(106, 55, 428, 200), Color("20212a"))
	_draw_result_row(font, 102, "醒来时间", str(summary.get("wake_time", "--:--")))
	var wage := int(summary.get("wage", 0))
	_draw_result_row(font, 156, "今日工资", ("+" if wage > 0 else "") + FORMAT.format_currency(wage))
	_draw_result_row(font, 210, "余额", FORMAT.format_currency(int(summary.get("total_balance", 0))))
	if door_transition_alpha > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.01, 0.015, door_transition_alpha))


func _draw_result_row(font: Font, y: float, label: String, value: String) -> void:
	draw_string(font, Vector2(178, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("858590"))
	draw_string(font, Vector2(360, y), value, HORIZONTAL_ALIGNMENT_RIGHT, 100, 16, Color("d2c7c5"))


func _default_cps() -> float:
	return config.results_characters_per_second


func _on_auto_continue() -> void:
	_advance_result_line_automatically.call_deferred(paragraph_index)


func _advance_result_line_automatically(expected_index: int) -> void:
	if showing_summary or not line_ready or paragraph_index != expected_index:
		return
	if paragraph_index < paragraphs.size() - 1:
		_advance_line()
	else:
		showing_summary = true
		start_button.visible = true
		text_audio.stop()
		_play_work_if_applicable()
	queue_redraw()
