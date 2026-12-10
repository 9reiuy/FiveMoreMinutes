extends RefCounted

const ROOM := preload("res://scripts/story/intro_operating_room.gd")

static func left_click(viewport: Viewport) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = viewport.get_visible_rect().size * 0.5
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		viewport.push_input(event, true)

static func confirm_read_line(screen: Node) -> void:
	if screen is ROOM and screen.dialogue.is_line_complete():
		left_click(screen.get_viewport())
