extends CanvasLayer
## A near-camera steel support crosses both shots in the window's canvas.
const STEEL := preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_Color.png")
const SHADER := preload("res://art/h06_lift_exterior/lift_pillar.gdshader")
const COVER_SECONDS := 0.13
const CLEAR_SECONDS := 0.14
const CANVAS_LAYER := 96

var face := ShaderMaterial.new()
var rect := ColorRect.new()
var _covered_frame := false

func _init() -> void:
	# Stay owned by this lift when the presentation moves ordinary HUD layers.
	set_meta(&"world_post_effect", true)

func _ready() -> void:
	name = "ForegroundPillar"
	layer = CANVAS_LAYER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.focus_mode = Control.FOCUS_NONE
	face.shader = SHADER
	face.set_shader_parameter(&"steel", STEEL)
	rect.material = face
	add_child(rect)
	_fit_window()
	get_window().size_changed.connect(_fit_window)
	# Prime the canvas pipeline with the support completely above the frame.
	place(-1.0)
	if DisplayServer.get_name() == "headless":
		reset()
	else:
		RenderingServer.frame_post_draw.connect(_finish_warmup, CONNECT_ONE_SHOT)

func _fit_window() -> void:
	# Chapter3D renders in a SubViewport, but the finished frame uses window canvas units.
	rect.size = get_window().get_visible_rect().size

func _finish_warmup() -> void:
	if is_equal_approx(float(face.get_shader_parameter(&"travel")), -1.0):
		hide()

func place(offset: float, shadow: float = 0.0) -> void:
	face.set_shader_parameter(&"travel", offset)
	face.set_shader_parameter(&"shadow", shadow)
	show()

func covered_on_screen() -> bool:
	if _covered_frame or DisplayServer.get_name() == "headless":
		return true
	if not RenderingServer.frame_post_draw.is_connected(_on_covered_frame):
		RenderingServer.frame_post_draw.connect(_on_covered_frame, CONNECT_ONE_SHOT)
	return false

func _on_covered_frame() -> void:
	_covered_frame = true

func reset() -> void:
	if RenderingServer.frame_post_draw.is_connected(_on_covered_frame):
		RenderingServer.frame_post_draw.disconnect(_on_covered_frame)
	_covered_frame = false
	hide()
