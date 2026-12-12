extends Control
## Presents authored choices and the separate typing interrupt button.

signal interrupt_pressed
signal option_picked(index: int)

const INTERRUPT_SHADER := preload("res://shaders/ui/dialogue_choice_halftone.gdshader")
const ROW_SHADER := preload("res://shaders/ui/dialogue_choice_soft_edge.gdshader")
const READABLE_FONT := preload("res://scripts/ui/crisp_interaction_font.gd")
const LAYOUT := preload("res://scripts/ui/dialogue/dialogue_choice_layout.gd")
const DEFAULT_FRAME := Rect2(0.0, 0.0, 640.0, 360.0)
const SLIDE_SECONDS := LAYOUT.DEFAULT_SLIDE_SECONDS
const INTERRUPT_SLIDE_SECONDS := 0.16
const OPTION_EDGE_CLEARANCE := 14.0
const STANDARD_VISIBLE_ROWS := 2

@export var layout: LAYOUT = preload("res://resources/ui/cinematic_choices.tres")

@onready var interrupt_button := get_node_or_null("InterruptChoice") as Button

var interactive := false
var _rows: VBoxContainer
var _navigation: PixelOptionGroup
var _options: Array[Button] = []
var _selection := -2
var _preferred_index := 0
var _generated: Array[Button] = []
var _safe_frame := DEFAULT_FRAME
var _rest_position := Vector2.ZERO
var _slide: Tween
var _interrupt_slide: Tween
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _owns_mouse_mode := false


func _ready() -> void:
	preload("res://scripts/app/game_input_actions.gd").configure_menu_navigation()
	set_process(false)
	visibility_changed.connect(_sync_mouse_mode)
	if interrupt_button == null:
		interrupt_button = Button.new()
		interrupt_button.name = "InterruptChoice"
		interrupt_button.hide()
		add_child(interrupt_button)
	interrupt_button.size = Vector2(layout.min_width, layout.row_height)
	interrupt_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	interrupt_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	interrupt_button.add_theme_font_override(&"font", READABLE_FONT.get_font())
	interrupt_button.add_theme_font_size_override(&"font_size", layout.font_size)
	interrupt_button.add_theme_color_override(&"font_color", Color("ff7779"))
	for state in [&"font_hover_color", &"font_hover_pressed_color", &"font_pressed_color", &"font_focus_color"]:
		interrupt_button.add_theme_color_override(state, Color("ffa19c"))
	_style_row(interrupt_button, layout.min_width)
	var material := (interrupt_button.get_node("HalftoneRow") as ColorRect).material as ShaderMaterial
	material.set_shader_parameter(&"selected", 1.0)
	material.set_shader_parameter(&"selected_fill", Vector3(0.17, 0.038, 0.048))
	interrupt_button.mouse_entered.connect(_paint_interrupt)
	interrupt_button.mouse_exited.connect(_paint_interrupt)
	interrupt_button.focus_entered.connect(_paint_interrupt)
	interrupt_button.focus_exited.connect(_paint_interrupt)
	interrupt_button.pressed.connect(func(): interrupt_pressed.emit())
	_paint_interrupt()


func _sync_mouse_mode() -> void:
	if not layout.manage_mouse_visibility:
		return
	if not is_visible_in_tree():
		_restore_mouse_mode()
	elif not _owns_mouse_mode:
		_mouse_mode_before = Input.mouse_mode
		_owns_mouse_mode = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _restore_mouse_mode() -> void:
	if not _owns_mouse_mode:
		return
	_owns_mouse_mode = false
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = _mouse_mode_before


func _exit_tree() -> void:
	_restore_mouse_mode()


func attach(rows: VBoxContainer, navigation: PixelOptionGroup) -> void:
	_rows = rows
	_navigation = navigation
	_navigation.play_navigation_sound = layout.play_navigation_sound
	_navigation.hide()
	if _rows.get_parent() != self:
		_rows.reparent(self, false)
	_rows.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.add_theme_constant_override(&"separation", layout.row_gap)
	conceal()


## Accept plain labels or authored dictionaries with "text" and optional "enabled".
## option_picked returns the original index, including when a preceding option is disabled.
func present(choices: Array, default_index := 0, frame := DEFAULT_FRAME, framed := false) -> void:
	if _rows == null:
		var navigation := PixelOptionGroup.new()
		navigation.show_selection_frame = false
		navigation.enable_hover_scale = false
		add_child(navigation)
		var rows := VBoxContainer.new()
		rows.name = "Rows"
		add_child(rows)
		attach(rows, navigation)
	while _generated.size() < choices.size():
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_generated_pressed.bind(_generated.size()))
		_rows.add_child(button)
		_generated.append(button)
	for index in _generated.size():
		var button := _generated[index]
		button.visible = index < choices.size()
		if button.visible:
			var choice: Variant = choices[index]
			var label := str(choice.get("text", "")) if choice is Dictionary else str(choice)
			button.disabled = choice is Dictionary and not bool(choice.get("enabled", true))
			button.text = label
	_navigation.register_options(_generated)
	prepare(_generated, frame, framed)
	if not choices.is_empty():
		reveal(clampi(default_index, 0, choices.size() - 1))


func _on_generated_pressed(index: int) -> void:
	if interactive:
		option_picked.emit(index)


func selected_index() -> int:
	var active := _navigation.get_active_index() if _navigation != null else -1
	if active >= 0:
		return active
	if _preferred_index >= 0 and _preferred_index < _options.size() and _options[_preferred_index].visible and not _options[_preferred_index].disabled:
		return _preferred_index
	for index in _options.size():
		if _options[index].visible and not _options[index].disabled:
			return index
	return -1


## Returns false for cancel and unrelated input so the scene retains its own exit policy.
func handle_navigation(event: InputEvent) -> bool:
	if not is_visible_in_tree() or not event.is_pressed() or event.is_echo():
		return false
	var code := KEY_NONE
	if event is InputEventKey:
		code = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if layout.number_shortcuts:
			var index := -1
			if code >= KEY_1 and code <= KEY_9:
				index = code - KEY_1
			elif code >= KEY_KP_1 and code <= KEY_KP_9:
				index = code - KEY_KP_1
			if index >= 0 and index < _options.size() and _options[index].visible and not _options[index].disabled:
				option_picked.emit(index)
				return true
	var up := event.is_action_pressed(&"ui_up") or code == KEY_W
	var down := event.is_action_pressed(&"ui_down") or code == KEY_S
	if up or down:
		var current := selected_index()
		if _navigation.get_active_index() < 0 and current >= 0:
			_navigation.activate_option(_options[current], false)
		_navigation.activate_delta(-1 if up else 1)
		_preferred_index = selected_index()
		_paint_selection(_preferred_index)
		return true
	if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"pickup_weapon") or code in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]:
		if interactive:
			var index := selected_index()
			if index >= 0 and index < _options.size() and not _options[index].disabled:
				_options[index].pressed.emit()
		return true
	return false


func prepare(options: Array[Button], frame := DEFAULT_FRAME, framed := false) -> void:
	_conceal_choices()
	if not interrupt_button.visible:
		hide()
	_options = options
	_safe_frame = frame
	var width := layout.min_width
	var count := 0
	for button in options:
		if not button.visible:
			continue
		count += 1
		button.add_theme_font_override(&"font", READABLE_FONT.get_font())
		button.add_theme_font_size_override(&"font_size", layout.font_size)
		var label_width := button.get_theme_font(&"font").get_string_size(button.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size(&"font_size")).x
		width = maxf(width, label_width + layout.label_left + layout.label_right + layout.extra_text_padding)
	var left := maxf(frame.position.x, frame.end.x - layout.right_inset - layout.min_width)
	var width_limit := maxf(1.0, minf(layout.max_width, frame.end.x - left - OPTION_EDGE_CLEARANCE))
	var requested_width := ceilf(width)
	width = minf(requested_width, width_limit)
	for button in options:
		if button.visible:
			_style_row(button, width)
			if requested_width > width:button.tooltip_text = button.text
	var height := count * layout.row_height + maxi(0, count - 1) * layout.row_gap
	_rows.size = Vector2(width, height)
	var reserved_rows := maxi(STANDARD_VISIBLE_ROWS, count)
	var reserved_height := reserved_rows * layout.row_height + (reserved_rows - 1) * layout.row_gap
	var bottom := frame.end.y - (layout.framed_bottom_inset if framed else layout.bottom_inset)
	# Keep the same starting line for normal one- and two-option prompts.
	_rest_position = Vector2(left, maxf(frame.position.y + layout.top_inset, bottom - reserved_height))
	_rows.position = _rest_position
	_selection = -2
	_paint_selection(-1)


func _style_row(button: Button, width: float) -> void:
	button.custom_minimum_size = Vector2(0.0, layout.row_height)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.tooltip_text = button.text if width >= layout.max_width else ""
	var inset := StyleBoxEmpty.new()
	inset.content_margin_left = layout.label_left
	inset.content_margin_right = layout.label_right
	for state in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		button.add_theme_stylebox_override(state, inset)
	button.add_theme_color_override(&"font_disabled_color", Color("87949b"))
	var decoration := button.get_node_or_null("HalftoneRow") as ColorRect
	if decoration == null:
		decoration = ColorRect.new()
		decoration.name = "HalftoneRow"
		decoration.show_behind_parent = true
		decoration.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var new_material := ShaderMaterial.new()
		new_material.shader = INTERRUPT_SHADER if button == interrupt_button else ROW_SHADER
		decoration.material = new_material
		button.add_child(decoration)
		decoration.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material := decoration.material as ShaderMaterial
	material.set_shader_parameter(&"row_size", Vector2(width, layout.row_height))
	material.set_shader_parameter(&"disabled", float(button.disabled))
	material.set_shader_parameter(&"accent", Vector3(layout.accent.r, layout.accent.g, layout.accent.b))


func reveal(default_index := 0) -> void:
	if interactive or _slide != null:
		return
	interactive = false
	_preferred_index = default_index
	_navigation.set_hover_suppressed(true)
	for button in _options:
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.position = Vector2(_safe_frame.end.x + layout.slide_overshoot, _rest_position.y)
	_rows.modulate.a = 0.25
	_rows.show()
	_hide_interrupt()
	show()
	_paint_selection(selected_index())
	_slide = create_tween().set_parallel(true).set_ignore_time_scale(layout.ignore_time_scale)
	_slide.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide.tween_property(_rows, "position:x", _rest_position.x, layout.slide_seconds)
	_slide.tween_property(_rows, "modulate:a", 1.0, layout.slide_seconds * layout.fade_ratio)
	_slide.finished.connect(_finish_slide, CONNECT_ONE_SHOT)


func _finish_slide() -> void:
	_slide = null
	interactive = true
	_navigation.set_hover_suppressed(false)
	for button in _options:
		button.mouse_filter = Control.MOUSE_FILTER_STOP
	if _navigation.get_active_index() < 0:
		var index := selected_index()
		if index >= 0:
			_navigation.activate_option(_options[index], false)
	_paint_selection(_navigation.get_active_index())
	set_process(true)


func show_interrupt(label: String) -> void:
	_conceal_choices()
	if interrupt_button.text != label:
		interrupt_button.text = label
	if interrupt_button.visible:
		return
	var rest_x := _safe_frame.end.x - layout.right_inset - layout.min_width
	interrupt_button.position = Vector2(rest_x + 64.0, _safe_frame.end.y - layout.bottom_inset - layout.row_height)
	interrupt_button.modulate.a = 0.45
	interrupt_button.show()
	show()
	_paint_interrupt()
	_interrupt_slide = create_tween().set_parallel(true).set_ignore_time_scale(true)
	_interrupt_slide.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_interrupt_slide.tween_property(interrupt_button, "position:x", rest_x, INTERRUPT_SLIDE_SECONDS)
	_interrupt_slide.tween_property(interrupt_button, "modulate:a", 1.0, INTERRUPT_SLIDE_SECONDS)


func _hide_interrupt() -> void:
	if _interrupt_slide != null and _interrupt_slide.is_valid():
		_interrupt_slide.kill()
	_interrupt_slide = null
	interrupt_button.hide()


func _paint_interrupt() -> void:
	var lit := interrupt_button.is_hovered() or interrupt_button.has_focus()
	var material := (interrupt_button.get_node("HalftoneRow") as ColorRect).material as ShaderMaterial
	material.set_shader_parameter(&"accent", Vector3(1.0, 0.55, 0.52) if lit else Vector3(0.92, 0.32, 0.36))


func conceal() -> void:
	_conceal_choices()
	_hide_interrupt()
	hide()


func _conceal_choices() -> void:
	if _rows == null:
		return
	if not _rows.visible and _slide == null and not interactive:
		return
	if _slide != null and _slide.is_valid():
		_slide.kill()
	_slide = null
	interactive = false
	if _rows.is_visible_in_tree():
		_navigation.clear_highlight()
	_navigation.set_hover_suppressed(false)
	_rows.hide()
	set_process(false)


func _process(_delta: float) -> void:
	_preferred_index = selected_index()
	_paint_selection(_preferred_index)


func _paint_selection(index: int) -> void:
	if index == _selection:
		return
	_selection = index
	for row_index in _options.size():
		var button := _options[row_index]
		var decoration := button.get_node_or_null("HalftoneRow") as ColorRect
		if decoration == null:
			continue
		var material := decoration.material as ShaderMaterial
		var active := row_index == index and not button.disabled
		material.set_shader_parameter(&"selected", float(active))
		var text_color := layout.selected_text if active else layout.idle_text
		for key in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
			button.add_theme_color_override(key, text_color)
