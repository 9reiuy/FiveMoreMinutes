extends Control
## Timed tutorial cues and proximity-driven overhead keyboard icons.
const INTERACTION := preload("res://scripts/ui/interaction_key_hint.gd")
const FONT := preload("res://scripts/ui/crisp_interaction_font.gd")
const BACKGROUND := preload("res://shaders/ui/tutorial_control_hint.gdshader")
const TEXT_MASK := preload("res://shaders/ui/tutorial_control_hint_text.gdshader")
const KEYBOARD_TILES := preload("res://art/ui/input_prompts/kenney/tutorial_keyboard.png")
const WIDTH := 228.0
const LIFETIME_MSEC := 3000
const ENTER_MSEC := 360.0
const FADE_MSEC := 320.0
const SWEEP_MSEC := 3000.0
const KEY_FRAME_MSEC := 500.0
const KEY_SIZE := 16.0
const HEAD_GAP := 8.0
const WASD_OFFSETS := [Vector2(18, 0), Vector2(0, 18), Vector2(18, 18), Vector2(36, 18)]
const CRANE_SEQUENCE := [0, 1, 2, 1, 3] # Rest, hold E, E+A, hold E, E+D.

var content: Control
var label: Label
var background: ColorRect
var key_icons: Control
var keyboard_layout: StringName = &""
var _background_material: ShaderMaterial
var _text_material: ShaderMaterial
var _key_frame := 0
var _started_at_msec := 0
var _reveal_progress := 0.0
var _closing_at_msec := -1
var _closing_duration_msec := FADE_MSEC
var _closing_from := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	content = Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.clip_contents = true
	add_child(content)
	background = ColorRect.new()
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background_material = ShaderMaterial.new()
	_background_material.shader = BACKGROUND
	background.material = _background_material
	content.add_child(background)
	label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_material = ShaderMaterial.new()
	_text_material.shader = TEXT_MASK
	label.material = _text_material
	label.add_theme_font_override("font", FONT.get_font())
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color("e5e9e6"))
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	content.add_child(label)
	key_icons = Control.new()
	key_icons.name = "KeyboardIcons"
	key_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_icons.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	key_icons.draw.connect(_draw_key_icons)
	add_child(key_icons)
	dismiss(true)

func present(message: String, keys: StringName = &"") -> void:
	var keys_size := Vector2.ZERO
	match keys:
		&"move":
			keys_size = Vector2(52, 34)
		&"roll":
			keys_size = Vector2(82, 16)
		&"crane":
			keys_size = Vector2(68, 16)
	var has_keys := keys_size.x > 0.0
	if not has_keys and message.is_empty():
		dismiss()
		return
	keyboard_layout = keys if has_keys else &""
	content.visible = not has_keys
	key_icons.visible = has_keys
	if has_keys:
		_key_frame = 0
		key_icons.size = keys_size
		key_icons.queue_redraw()
	else:
		_layout_text_panel(message)
	_started_at_msec = Time.get_ticks_msec()
	_closing_at_msec = -1
	_set_reveal(0.0)
	show()
	set_process(true)

func _layout_text_panel(message: String) -> void:
	label.text = message
	var height := maxf(30.0, float(message.split("\n").size()) * 14.0 + 14.0)
	size = Vector2(WIDTH, height)
	content.size = size
	background.size = size
	_background_material.set_shader_parameter("panel_size", size)
	_background_material.set_shader_parameter("sweep_phase", 0.0)
	label.position = Vector2(8, 6)
	label.size = size - Vector2(16, 12)

func place_keys_above(head: Vector2, reserved_height: float = 0.0) -> void:
	key_icons.visible = head.is_finite()
	if not key_icons.visible:
		return
	var right := maxf(8.0, get_viewport_rect().size.x - key_icons.size.x - 8.0)
	var left := clampf(head.x - key_icons.size.x * 0.5, 8.0, right)
	key_icons.global_position = Vector2(left, head.y - key_icons.size.y - HEAD_GAP - reserved_height).round()

func present_crane_above(head: Vector2, held: bool, direction: float) -> void:
	if not visible or keyboard_layout != &"crane":
		present("", &"crane")
		_set_reveal(1.0)
	place_keys_above(head)
	var step := floori(float(Time.get_ticks_msec() - _started_at_msec) / KEY_FRAME_MSEC)
	var frame: int = CRANE_SEQUENCE[step % CRANE_SEQUENCE.size()]
	if held:
		frame = 2 if direction < 0.0 else (3 if direction > 0.0 else 1)
	if frame != _key_frame:
		_key_frame = frame
		key_icons.queue_redraw()

func dismiss(immediate: bool = false) -> void:
	if immediate:
		hide()
		set_process(false)
		return
	if not visible or _closing_at_msec >= 0:
		return
	_closing_at_msec = Time.get_ticks_msec()
	_closing_from = _reveal_progress
	_closing_duration_msec = minf(FADE_MSEC, maxf(1.0, float(LIFETIME_MSEC - (_closing_at_msec - _started_at_msec))))
	set_process(true)

func _set_reveal(progress: float) -> void:
	_reveal_progress = clampf(progress, 0.0, 1.0)
	if keyboard_layout == &"":
		_background_material.set_shader_parameter("reveal_progress", _reveal_progress)
		_text_material.set_shader_parameter("reveal_progress", _reveal_progress)
	else:
		key_icons.modulate.a = _reveal_progress

func _draw_key_icons() -> void:
	match keyboard_layout:
		&"move":
			# Start with all keys released, then illustrate a press in each direction.
			var pressed_key := _key_frame % (WASD_OFFSETS.size() + 1) - 1
			for index in WASD_OFFSETS.size():
				_draw_key(float(index) * KEY_SIZE, KEY_SIZE, WASD_OFFSETS[index], index == pressed_key)
		&"roll":
			var pressed := _key_frame % 2 == 1
			_draw_key(64, 48, Vector2.ZERO, pressed)
			_draw_plus(53)
			_draw_key(48, 16, Vector2(66, 0), pressed)
		&"crane":
			var icon := INTERACTION.KEY_E_FILLED if _key_frame != 0 else INTERACTION.KEY_E_OUTLINE
			key_icons.draw_texture(icon, Vector2.ZERO)
			_draw_plus(21)
			_draw_key(16, 16, Vector2(34, 0), _key_frame == 2)
			_draw_key(48, 16, Vector2(52, 0), _key_frame == 3)

func _draw_plus(x: float) -> void:
	key_icons.draw_rect(Rect2(x, 7, 8, 2), Color.WHITE)
	key_icons.draw_rect(Rect2(x + 3, 4, 2, 8), Color.WHITE)

func _draw_key(source_x: float, width: float, at: Vector2, pressed: bool) -> void:
	# Atlas columns are W, A, S, D and a three-tile spacebar. The second row is pressed.
	var source := Rect2(source_x, KEY_SIZE if pressed else 0.0, width, KEY_SIZE)
	key_icons.draw_texture_rect_region(KEYBOARD_TILES, Rect2(at, source.size), source)

func _process(_delta: float) -> void:
	# The desk owns the lifetime and updates the held keys while in range.
	if keyboard_layout == &"crane" and _closing_at_msec < 0:
		if not visible or get_tree().paused:
			dismiss(true)
		return
	var elapsed := Time.get_ticks_msec() - _started_at_msec
	if elapsed >= LIFETIME_MSEC or get_tree().paused:
		dismiss(true)
		return
	if keyboard_layout == &"":
		_background_material.set_shader_parameter("sweep_phase", fmod(float(elapsed) / SWEEP_MSEC, 1.0))
	else:
		var frame := floori(float(elapsed) / KEY_FRAME_MSEC)
		if frame != _key_frame:
			_key_frame = frame
			key_icons.queue_redraw()
	if _closing_at_msec >= 0:
		var closing_elapsed := Time.get_ticks_msec() - _closing_at_msec
		if closing_elapsed >= _closing_duration_msec:
			dismiss(true)
			return
		_set_reveal(_closing_from * (1.0 - smoothstep(0.0, _closing_duration_msec, float(closing_elapsed))))
	else:
		var entering := smoothstep(0.0, ENTER_MSEC, float(elapsed))
		var leaving := 1.0 - smoothstep(LIFETIME_MSEC - FADE_MSEC, float(LIFETIME_MSEC), float(elapsed))
		_set_reveal(minf(entering, leaving))
