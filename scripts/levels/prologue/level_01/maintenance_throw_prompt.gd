extends TextureRect

const RIGHT_MOUSE_OUTLINE := preload("res://art/ui/input_prompts/kenney/mouse_right.png")
const RIGHT_MOUSE_FILLED := preload("res://art/ui/input_prompts/kenney/mouse_right_filled.png")
const ICON_FRAME_SECONDS := 0.5
const HEAD_GAP := 6.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture = RIGHT_MOUSE_OUTLINE
	size = texture.get_size()
	hide()


func reveal_after_cue(_message: String, _completed: bool) -> void:
	if is_queued_for_deletion():
		return
	show()
	var cycle := create_tween().set_ignore_time_scale(true).set_loops()
	cycle.tween_callback(set.bind(&"texture", RIGHT_MOUSE_FILLED)).set_delay(ICON_FRAME_SECONDS)
	cycle.tween_callback(set.bind(&"texture", RIGHT_MOUSE_OUTLINE)).set_delay(ICON_FRAME_SECONDS)


func place_above(head: Vector2) -> void:
	position = (head - Vector2(size.x * 0.5, size.y + HEAD_GAP)).round()


func _input(event: InputEvent) -> void:
	# Listen while the card plays too, so an early throw cannot leave a stale prompt.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		dismiss()


func dismiss() -> void:
	hide()
	set_process_input(false)
	queue_free()
