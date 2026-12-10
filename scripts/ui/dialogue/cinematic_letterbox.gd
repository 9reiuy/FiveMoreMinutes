class_name CinematicLetterbox
extends Control

## Add to a HUD Control. set_framed() returns the transition length so a camera
## can finish its move on the same beat. All dimensions are in local canvas units.
const Style := preload("res://scripts/ui/dialogue/cinematic_letterbox_style.gd")
const DEFAULT_STYLE := preload("res://resources/story/cinematic_letterbox.tres")

@export var style: Style = DEFAULT_STYLE:
	set(value):
		style = value if value != null else DEFAULT_STYLE
		if is_node_ready():
			_apply_style()

var enabled := false
var _top: ColorRect
var _bottom: ColorRect
var _coverage := 0.0:
	set(value):
		_coverage = value
		_update_height()
var _transition: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_top = ColorRect.new()
	_bottom = ColorRect.new()
	_top.name = "LetterboxTop"
	_bottom.name = "LetterboxBottom"
	for bar in [_top, _bottom]:
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
	_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_apply_style()
	_set_settled(enabled)
	resized.connect(_update_height)


## Layout uses the destination from the first frame, so text stays still as the bars move.
func target_safe_rect(canvas_size: Vector2) -> Rect2:
	var inset := _full_height(canvas_size.y) if enabled else 0.0
	return Rect2(0.0, inset, canvas_size.x, canvas_size.y - inset * 2.0)


func is_active() -> bool:
	return enabled or (is_instance_valid(_top) and _top.visible and _top.size.y > 0.5)


func set_framed(framed: bool, duration: float = NAN) -> float:
	enabled = framed
	if _transition != null:
		_transition.kill()
		_transition = null
	var span := style.enter_seconds if framed else style.exit_seconds
	if not is_nan(duration):
		span = duration
	if not is_node_ready() or span <= 0.0:
		if is_node_ready():
			_set_settled(framed)
		return 0.0
	_top.show()
	_bottom.show()
	_transition = create_tween()
	if framed:
		modulate.a = 1.0
		var slam := maxf(_coverage, 0.90)
		_transition.tween_property(self, "_coverage", slam, span * 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_transition.tween_property(self, "_coverage", 1.0, span * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		_transition.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_transition.tween_property(self, "_coverage", 0.0, span * 0.75)
		_transition.tween_property(self, "modulate:a", 0.0, span * 0.25)
		_transition.tween_callback(_set_settled.bind(false))
	return span


func _full_height(canvas_height: float) -> float:
	return clampf(style.bar_height, 0.0, canvas_height * 0.5)


func _update_height() -> void:
	var height := _coverage * _full_height(size.y)
	_top.offset_bottom = height
	_bottom.offset_top = -height


func _apply_style() -> void:
	_top.color = style.bar_color
	_bottom.color = style.bar_color
	_update_height()


func _set_settled(framed: bool) -> void:
	_coverage = 1.0 if framed else 0.0
	modulate.a = 1.0 if framed else 0.0
	_top.visible = framed
	_bottom.visible = framed
