extends CanvasLayer

const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
const SPEECH := preload("res://scripts/ui/dialogue/speech_bubble_host.gd")
const STYLE := preload("res://scripts/ui/dialogue/speech_bubble_style.gd")
const DEFAULT_STYLE := preload("res://resources/themes/speaker_bubble.tres")
const MARKUP := preload("res://scripts/ui/dialogue/dialogue_rich_markup.gd")
const BLIPS := preload("res://scripts/audio/dialogue_blips.gd")
const BASE_CANVAS := DreamDialogueBubble.SCREEN_SIZE
const BUBBLE_WIDTH := 182.0

var active_line: StringName = &""
var first_line: StringName = &""
var bubble: SPEECH.BUBBLE
var _continue_arrow: Polygon2D
var _camera: Camera3D
var _anchors: Dictionary[StringName, Node3D]
var _lines: Dictionary
var _speaker: StringName
var _blips: BLIPS
var _parsed: Dictionary
var _elapsed := 0.0
var _cps := 20.0
var _line_complete := false
var _left_held := false
var _fresh_press := false

func _ready() -> void:
	layer = 57
	_left_held = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	set_process(false)

func setup(camera: Camera3D, left_anchor: Node3D, right_anchor: Node3D, reversal: bool,
		stage_command: Callable = Callable()) -> void:
	clear()
	_camera = camera
	_anchors = {&"dark_left": left_anchor, &"dark_right": right_anchor}
	var node := &"Intro_OperatingRoom_Reversal" if reversal else &"Intro_OperatingRoom"
	var compiled := YARN.compile_node(YARN.REI_PROLOGUE, node, stage_command)
	_lines = compiled.nodes
	first_line = compiled.start_id
	if bubble == null:
		var style := DEFAULT_STYLE.duplicate() as STYLE
		style.maximum_width = BUBBLE_WIDTH
		style.horizontal_padding = 8.0
		style.minimum_size = Vector2(42, 28)
		bubble = SPEECH.mount(self, &"OperatingRoomBubble", style)
		bubble.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		# The same muted down-arrow used by the opening narration, sized for a speech bubble.
		_continue_arrow = Polygon2D.new()
		_continue_arrow.name = "ContinueArrow"
		_continue_arrow.color = Color(0.55, 0.56, 0.60)
		_continue_arrow.polygon = PackedVector2Array([Vector2(-4, -2), Vector2(4, -2), Vector2(0, 3)])
		_continue_arrow.hide()
		bubble.add_child(_continue_arrow)
		_blips = BLIPS.new()
		_blips.target_bus = &"SFX"
		_blips.line_gain_db = -3.0
		var emitter := AudioStreamPlayer3D.new()
		emitter.name = "SpatialBlips"
		emitter.unit_size = 6.0
		emitter.max_distance = 42.0
		_blips.spatial_output = emitter
		_blips.add_child(emitter)
		add_child(_blips)

## The opening cue belongs to the start of the shot. Closing cues run on player confirmation.
func run_cue(id: StringName, event: StringName) -> void:
	var line: Dictionary = _lines.get(id, {})
	var cue: Callable = line.get(event, Callable())
	if cue.is_valid():
		cue.call()

func show_line(id: StringName) -> void:
	var line: Dictionary = _lines.get(id, {})
	if line.is_empty():
		return
	clear()
	active_line = id
	_speaker = line.speaker
	var anchor := _anchors.get(_speaker) as Node3D
	if not is_instance_valid(anchor):
		push_error("Missing operating-room speaker anchor for %s." % id)
		clear()
		return
	_elapsed = 0.0
	_cps = float(line.cps)
	_parsed = MARKUP.parse(str(line.text), bubble.speech_style.font_size, false)
	bubble.begin_caption(str(line.text), _screen_anchor(anchor))
	bubble.set_typing_progress(1.0, 0)
	var bank := BLIPS.RECEPTIONIST if _speaker == &"dark_right" else BLIPS.EMPLOYEE
	if id == &"or_mon_1":
		bank = BLIPS.TERMINAL
	_blips.spatial_output.global_position = anchor.global_position
	_blips.begin_line(bank, _parsed.plain)
	set_process(true)

func clear() -> void:
	set_process(false)
	active_line = &""
	_line_complete = false
	_fresh_press = false
	if bubble != null:
		_continue_arrow.hide()
		bubble.dismiss(0.0)
	if _blips != null:
		_blips.clear_line()

func _process(delta: float) -> void:
	var anchor := _anchors[_speaker]
	bubble.set_speaker_hud_position(_screen_anchor(anchor))
	_blips.spatial_output.global_position = anchor.global_position
	if not _line_complete:
		_elapsed += delta / maxf(Engine.time_scale, 0.001)
		var shown := MARKUP.revealed_chars_at_time(_parsed, _elapsed, _cps)
		bubble.set_typing_progress(1.0, shown)
		_blips.reveal(shown)
		if shown == String(_parsed.plain).length():
			_wait_for_click()

func is_line_complete() -> bool:
	return _line_complete

func _wait_for_click() -> void:
	_line_complete = true
	_continue_arrow.position = Vector2(roundf(bubble.size.x * 0.5), bubble.size.y + 2.0)
	_continue_arrow.show()

func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_left_held = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		_fresh_press = false

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# Observe both edges even when a menu takes the click. Only an unhandled
		# new press that started on a live line can turn its page.
		_fresh_press = event.pressed and not event.canceled and not _left_held and not active_line.is_empty()
		_left_held = event.pressed and not event.canceled

func _unhandled_input(event: InputEvent) -> void:
	if not _fresh_press or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	_fresh_press = false
	get_viewport().set_input_as_handled()
	if not _line_complete:
		_blips.clear_line()
		bubble.set_typing_progress(1.0, String(_parsed.plain).length())
		_wait_for_click()
		return
	var confirmed := active_line
	var next := StringName(_lines[confirmed].get("next", &""))
	clear()
	run_cue(confirmed, &"on_finish")
	if not next.is_empty():
		run_cue(next, &"on_start")
		show_line(next)

func _screen_anchor(anchor: Node3D) -> Vector2:
	var view_size := _camera.get_viewport().get_visible_rect().size
	scale = view_size / BASE_CANVAS
	var point := SPEECH.to_canvas(_camera.unproject_position(anchor.global_position), view_size)
	# Reserve the chair's spotlight and the outer screen margin even for the
	# longest line. The projected anchors still follow movement on the other axis.
	var half_width := BUBBLE_WIDTH * 0.5
	var edge := DreamDialogueBubble.SCREEN_MARGIN + half_width
	var inner := BASE_CANVAS.x * 0.5 - BASE_CANVAS.y * 0.355 - half_width
	if _speaker == &"dark_left":
		point.x = clampf(point.x, edge, inner)
	else:
		point.x = clampf(point.x, BASE_CANVAS.x - inner, BASE_CANVAS.x - edge)
	return point
