extends TextureRect
## Animate the E key directly above the player.

const KEY_E_OUTLINE := preload("res://art/ui/input_prompts/kenney/key_e.png")
const KEY_E_FILLED := preload("res://art/ui/input_prompts/kenney/key_e_filled.png")
const KEY_FRAME_MSEC := 500.0
const HEAD_GAP := 6.0
var _shown_at_msec := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture = KEY_E_OUTLINE
	size = texture.get_size()
	# The transparent key face stays legible over illuminated props.
	var face := ColorRect.new()
	face.color = Color("171c20")
	face.position = Vector2(3, 3)
	face.size = Vector2(9, 9)
	face.show_behind_parent = true
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(face)
	hide()


func present_above(head: Vector2) -> void:
	if not head.is_finite():
		hide()
		return
	position = (head - Vector2(size.x * 0.5, size.y + HEAD_GAP)).round()
	var now := Time.get_ticks_msec()
	if not visible:
		_shown_at_msec = now
	var pressed := fmod(float(now - _shown_at_msec), KEY_FRAME_MSEC * 2.0) >= KEY_FRAME_MSEC
	var next_texture := KEY_E_FILLED if pressed else KEY_E_OUTLINE
	if texture != next_texture:
		texture = next_texture
	show()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		hide()
