extends Control
## Type and settle a single line in the coordinate system of the 640x360 CRT feed.

const MESSAGE := "醒醒。"
const FONT := preload("res://assets/fonts/fusion_pixel/fusion-pixel-12px-proportional-zh_hans.ttf")
const INK := Color("#b8aaa8")
const BLOCK := Color("#fff6f0")
const PRINT_ANCHOR := Vector2(0.387, 0.477)
const PRINT_SCALE := 0.89 / 592.0
const FONT_SIZE := 24
const KEY_SETTLE := 0.085

@export var glass: ShaderMaterial
@export var message := MESSAGE
@export var centered := false
@export var first_key_at := 3.14
@export var full_text_hold := 1.43

var elapsed := 0.0
var letters := 0
var duration := 0.0
var _keys: Array[float] = []
var _ends: Array[float] = [0.0]
var _origin := Vector2.ZERO
var _last_key := 0.0
var _clear_at := 0.0


func _ready() -> void:
	var next_key := first_key_at
	for i in message.length():
		_keys.append(next_key)
		_ends.append(FONT.get_string_size(message.left(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
		next_key += 0.07 if message[i] in [" ", "/"] else 0.20
	_last_key = first_key_at if _keys.is_empty() else _keys.back()
	_clear_at = _last_key + full_text_hold
	duration = _clear_at + 0.15
	_origin = size * PRINT_ANCHOR
	if centered:
		# Center the finished line once so earlier characters stay put while the cursor moves.
		_origin = Vector2((size.x - _ends.back() * size.x * PRINT_SCALE) * 0.5, size.y * 0.5)
	glass.set_shader_parameter(&"print_geometry", Vector3(
		_origin.x, _origin.y, size.x * PRINT_SCALE))
	glass.set_shader_parameter(&"text_width", _ends.back())


func rewind() -> void:
	elapsed = 0.0
	letters = 0
	_update_glass()
	queue_redraw()


func advance(delta: float) -> void:
	var previous := elapsed
	elapsed = minf(elapsed + delta, duration)
	while letters < _keys.size() and elapsed >= _keys[letters]:
		letters += 1
	var ink_changes := ((previous < first_key_at and previous <= 1.66 and elapsed >= 1.57)
		or (letters > 0 and previous <= _keys[letters - 1] + KEY_SETTLE)
		or (previous <= _last_key + 0.15 and elapsed >= _last_key)
		or (previous <= _clear_at - 0.06 and elapsed >= _clear_at - 0.20)
		or (previous < _clear_at and elapsed >= _clear_at))
	if ink_changes or _cursor_on(previous) != _cursor_on(elapsed):
		_update_glass()
		queue_redraw()


func _update_glass() -> void:
	var key_age := KEY_SETTLE
	var letter_x := -100.0
	var letter_width := float(FONT_SIZE)
	if letters > 0:
		key_age = elapsed - _keys[letters - 1]
		letter_x = _ends[letters - 1]
		letter_width = _ends[letters] - letter_x
	var progress := clampf(key_age / KEY_SETTLE, 0.0, 1.0)
	var line_echo := maxf(_pulse(_last_key + 0.027, _last_key + 0.147), _pulse(_clear_at - 0.20, _clear_at - 0.06))
	var lead_echo := _pulse(1.57, 1.66) if elapsed < first_key_at else 0.0
	var cursor_echo := maxf(lead_echo, line_echo)
	glass.set_shader_parameter(&"glyph_width", letter_width)
	glass.set_shader_parameter(&"print_state", Vector4(letter_x, progress, line_echo, cursor_echo))
	glass.set_shader_parameter(&"block_memory", Vector3(
		0.36 * lead_echo, 0.32 * _pulse(_last_key + 0.01, _last_key + 0.07),
		0.50 * _pulse(_last_key + 0.031, _last_key + 0.143)))


func visible_text() -> String:
	return message.left(letters) if elapsed < _clear_at else ""


func _cursor_on(at: float) -> bool:
	if at < 0.14 or at >= _clear_at:
		return false
	# Each keystroke lights the head, even when it lands in the dark half of a blink.
	var key_hold := 0.102 if letters == _keys.size() else KEY_SETTLE
	var striking := letters > 0 and at >= _keys[letters - 1] and at < _keys[letters - 1] + key_hold
	return striking or fmod(at - 0.14, 1.0) < 0.50


func _draw() -> void:
	if elapsed >= _clear_at:
		return
	var unit := size.x * PRINT_SCALE
	draw_set_transform(_origin, 0.0, Vector2.ONE * unit)
	var words := visible_text()
	if not words.is_empty():
		draw_string(FONT, Vector2(0, 9), words, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, INK)
	if not _cursor_on(elapsed):
		return
	var cursor_x := -9.0 if letters == 0 else _ends[letters] + 24.0
	if letters == 1 and elapsed < first_key_at + 0.083:
		cursor_x = _ends[1] - 8.0
	elif letters > 0 and letters == _keys.size():
		var end_x: float = _ends.back()
		var age := elapsed - _last_key
		cursor_x = end_x + 15.0
		if age < 0.018:
			cursor_x = end_x + 24.0
		elif age < 0.068:
			var fold := age >= 0.033 and age < 0.049
			for row in 20:
				var travel := minf(row / 19.0, 0.56 if fold else 1.0)
				draw_rect(Rect2(end_x - 10.0 + 36.0 * travel, row - 10, 7.0, 1.0), BLOCK)
			return
		elif age < 0.102:
			cursor_x = end_x - 9.0
	draw_rect(Rect2(cursor_x, -10, 12, 20), BLOCK)


func _pulse(start: float, finish: float) -> float:
	if elapsed <= start or elapsed >= finish:
		return 0.0
	return sin(PI * (elapsed - start) / (finish - start))
