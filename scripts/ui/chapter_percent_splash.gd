extends CanvasLayer

signal finished

const Glyphs := preload("res://scripts/ui/chapter_percent_glyphs.gd")
const Cues := preload("res://scripts/ui/chapter_percent_audio.gd")
const HIGHLIGHTS := preload("res://art/ui/chapter_percent_highlights.tres")
const SHADOWS := preload("res://art/ui/chapter_percent_shadows.tres")

## The last three chapter cuts are reserved until their destination scenes exist.
const TRANSITIONS := {
	&"prologue_opening": Vector2i(1, 3),
	&"prologue_to_chapter_1": Vector2i(24, 27),
	&"chapter_1_to_2": Vector2i(46, 51),
	&"chapter_2_to_3": Vector2i(73, 78),
	&"chapter_4_to_recovery": Vector2i(91, 94),
}
const NG_PLUS_SHATTER_VALUE := 4
const BLACK_HOLD := 0.15
const IMPACT_TIME := 0.06
const START_HOLD := 0.25
const TICK_INTERVAL := 0.10
const TARGET_HOLD := 0.85
const BEFORE_FRACTURE := 0.35
const FRACTURE_TIME := 0.30

enum Phase { BLACK, COUNT, TARGET, INTACT, TORN }

@export var highlight_palette: Gradient = HIGHLIGHTS
@export var shadow_palette: Gradient = SHADOWS

var displayed_value := -1
var is_shattering := false
var is_playing := false
var _phase := Phase.BLACK
var _first := 0
var _target := 0
var _next_at := 0.0
var _struck_at := -1.0
var _torn_at := 0.0
@onready var _surface: ShaderMaterial = $Feed/Screen.material
@onready var _phosphor: ShaderMaterial = $Feed/Phosphor.material

func _ready() -> void:
	set_process(false)
	_surface.set_shader_parameter(&"atlas", Glyphs.get_atlas())
	$Tick.stream = Cues.CONTACT
	$PowerCut.stream = Cues.power_cut()

static func set_ink(material: ShaderMaterial, value: int, highlights: Gradient = HIGHLIGHTS, shadows: Gradient = SHADOWS) -> void:
	var progress := float(value) / 100.0
	material.set_shader_parameter(&"ink_top", highlights.sample(progress))
	material.set_shader_parameter(&"ink_bottom", shadows.sample(progress))

func play_transition(key: StringName, signal_locked := false) -> void:
	if not TRANSITIONS.has(key):
		push_error("Unknown chapter percent transition: %s" % key)
		return
	var values: Vector2i = TRANSITIONS[key]
	play(values.x, values.y, signal_locked)

func play(start_value: int, target_value: int, signal_locked := false) -> void:
	_begin()
	_first = clampi(start_value, 0, 100)
	_target = clampi(target_value, _first, 100)
	var now := _now()
	if signal_locked:
		_show_first_value(now)
	else:
		_phase = Phase.BLACK
		_next_at = now + BLACK_HOLD

func play_shatter(value: int = NG_PLUS_SHATTER_VALUE) -> void:
	_begin()
	_first = clampi(value, 0, 100)
	_phase = Phase.INTACT
	_next_at = INF
	_set_value(_first, false)
	# Releasing the tutorial can occupy the render thread before the first field.
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		if not is_inside_tree() or is_queued_for_deletion() or _phase != Phase.INTACT:
			return
	$Tick.play()
	_next_at = _now() + BEFORE_FRACTURE

func _process(_delta: float) -> void:
	# Scene preparation can stall the preceding frame. Timing from the actual
	# cut prevents that frame's delta from consuming the black or the final hold.
	var now := _now()
	if _struck_at >= 0.0:
		var remaining := clampf(1.0 - (now - _struck_at) / IMPACT_TIME, 0.0, 1.0)
		_phosphor.set_shader_parameter(&"beam_kick", remaining * remaining)
		if remaining == 0.0:
			_struck_at = -1.0
	if _phase == Phase.TORN:
		_set_fracture(clampf((now - _torn_at) / FRACTURE_TIME, 0.0, 1.0))
	if now < _next_at:
		return
	match _phase:
		Phase.BLACK:
			_show_first_value(now)
		Phase.COUNT:
			_set_value(displayed_value + 1)
			if displayed_value == _target:
				_phase = Phase.TARGET
				_next_at = now + TARGET_HOLD
			else:
				_next_at = maxf(_next_at + TICK_INTERVAL, now + 0.08)
		Phase.INTACT:
			is_shattering = true
			_set_fracture(0.0)
			$PowerCut.play()
			_torn_at = now
			_phase = Phase.TORN
			_next_at = now + FRACTURE_TIME
		Phase.TARGET, Phase.TORN:
			_finish()

func _now() -> float:
	return Time.get_ticks_usec() * 0.000001

func _show_first_value(now: float) -> void:
	_set_value(_first)
	_phase = Phase.TARGET if _first == _target else Phase.COUNT
	_next_at = now + (TARGET_HOLD if _first == _target else IMPACT_TIME + START_HOLD + TICK_INTERVAL)

func _begin() -> void:
	$Tick.stop()
	$PowerCut.stop()
	# Draw the very first locked field even when the texture has no visibility history.
	$Feed.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	visible = true
	is_playing = true
	is_shattering = false
	_struck_at = -1.0
	_set_value(-1)
	_phosphor.set_shader_parameter(&"beam_kick", 0.0)
	_set_fracture(-1.0)
	set_process(true)

func _set_value(value: int, play_contact := true) -> void:
	if displayed_value == value:
		return
	displayed_value = value
	_surface.set_shader_parameter(&"value", value)
	if value < 0:
		return
	set_ink(_surface, value, highlight_palette, shadow_palette)
	_struck_at = _now()
	_phosphor.set_shader_parameter(&"beam_kick", 1.0)
	if play_contact:
		$Tick.play()

func _set_fracture(amount: float) -> void:
	_surface.set_shader_parameter(&"fracture", amount)

func _finish() -> void:
	# The caller reveals the next scene with a hard cut after its first frame is ready.
	is_playing = false
	set_process(false)
	finished.emit()
