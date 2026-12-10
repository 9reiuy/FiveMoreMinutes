extends Node2D
## Installs the shared caption in an existing HUD, or hosts one over a 3D actor
## when the containing canvas is in native viewport pixels.

const BUBBLE := preload("res://scripts/ui/dialogue/growing_dialogue_bubble.gd")
const SCENE := preload("res://scenes/ui/dialogue/growing_dialogue_bubble.tscn")

@export var speech_style: BUBBLE.STYLE
var bubble: BUBBLE


static func mount(parent: Node, bubble_name: StringName = &"DreamDialogueBubble",
		style: BUBBLE.STYLE = null) -> BUBBLE:
	var caption := SCENE.instantiate() as BUBBLE
	caption.name = bubble_name
	if style != null:
		caption.speech_style = style
	parent.add_child(caption)
	return caption


## A presentation viewport can provide its own mapping (zoom/cropping included).
## Without one, only the source and target canvas sizes are needed.
static func to_canvas(point: Vector2, viewport_size: Vector2,
		canvas_size := DreamDialogueBubble.SCREEN_SIZE, presentation: Node = null) -> Vector2:
	if presentation != null and presentation.has_meta(&"presentation_world_to_hud"):
		var mapper: Variant = presentation.get_meta(&"presentation_world_to_hud")
		if mapper is Callable and mapper.is_valid():
			return mapper.call(point)
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		return point
	return point * canvas_size / viewport_size


func _ready() -> void:
	bubble = mount(self, &"DreamDialogueBubble", speech_style)


func follow(camera: Camera3D, head: Vector3) -> void:
	var viewport_size := camera.get_viewport().get_visible_rect().size
	scale = viewport_size / DreamDialogueBubble.SCREEN_SIZE
	bubble.set_speaker_hud_position(to_canvas(camera.unproject_position(head), viewport_size))


func present_employee_line(camera: Camera3D, head: Vector3, text: String, magnification: float) -> void:
	follow(camera, head)
	bubble.present_employee_line(bubble.get_speaker_hud_position(), text)
	bubble.scale = Vector2.ONE * magnification
	bubble.pivot_offset = Vector2(bubble.size.x * 0.5, bubble.size.y)
