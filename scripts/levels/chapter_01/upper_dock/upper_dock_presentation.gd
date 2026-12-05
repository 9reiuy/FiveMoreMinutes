extends CanvasLayer
## The dock has its own world so its lights and cameras can be prepared while
## the exterior is still live. Its image sits directly underneath the pillar.

const DOCK := preload("res://scenes/levels/chapter_01/Chapter17UpperDock.tscn")
const DIRECTOR := preload("res://scripts/levels/chapter_01/upper_dock/upper_dock.gd")
const PILLAR := preload("res://scripts/levels/chapter_01/lift_pillar_pass.gd")

var scene: DIRECTOR
var _view := SubViewport.new()
var _image := TextureRect.new()
var _pillar: PILLAR
var _ride_view: SubViewport
var _ride_update_mode: SubViewport.UpdateMode
var _ride_listener := false

func _init() -> void:
	name = "UpperDockPresentation"
	set_meta(&"world_post_effect", true)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	hide()

func _ready() -> void:
	layer = PILLAR.CANVAS_LAYER - 1
	_view.name = "UpperDockViewport"
	_view.own_world_3d = true
	_view.world_2d = World2D.new()
	_view.gui_disable_input = true
	_view.positional_shadow_atlas_size = 4096
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	get_node("/root/SettingsManager").track_gameplay_viewport(_view)

	_image.texture = _view.get_texture()
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_image)
	get_viewport().size_changed.connect(_resize)
	if get_viewport() != get_window():
		get_window().size_changed.connect(_resize)
	_resize()

	scene = DOCK.instantiate() as DIRECTOR
	scene.standalone = false
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	_view.add_child(scene)
	scene.get_node("ActorViewport").render_target_update_mode = SubViewport.UPDATE_DISABLED
	set_process(false)

func _resize() -> void:
	var parent_view := get_viewport()
	_view.size = (parent_view as SubViewport).size if parent_view is SubViewport else get_window().size
	# The canvas is attached to the window, while this node lives under the
	# native-size gameplay viewport. Lay out in the window's logical units.
	_image.size = get_window().get_visible_rect().size

func warm_up() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for cue in [
		DIRECTOR.HOLD_START+DIRECTOR.ESCAPE.BREACH+.21,
		DIRECTOR.HOLD_START+DIRECTOR.ESCAPE.INVITE,
		DIRECTOR.HOLD_START,
		DIRECTOR.SPOT_START+.25,
		0.0,
	]:
		scene.pose_for_warmup(cue)
		for frame in 4:
			await RenderingServer.frame_post_draw
			if not is_inside_tree() or is_queued_for_deletion():
				return
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	scene.get_node("ActorViewport").render_target_update_mode = SubViewport.UPDATE_DISABLED

func enter_under_pillar(pillar: PILLAR, incoming_speed: float, motor_position: float) -> void:
	_pillar = pillar
	_ride_view = get_viewport() as SubViewport
	if _ride_view != null:
		_ride_update_mode = _ride_view.render_target_update_mode
		_ride_listener = _ride_view.audio_listener_enable_3d
		_ride_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_ride_view.audio_listener_enable_3d = false
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.audio_listener_enable_3d = true
	scene.process_mode = Node.PROCESS_MODE_PAUSABLE
	scene.continue_ride(incoming_speed, motor_position)
	show()
	set_process(true)

func _process(_delta: float) -> void:
	var progress := scene.elapsed / PILLAR.CLEAR_SECONDS
	if progress < 1.0:
		_pillar.place(progress, 1.0)
	else:
		_pillar.reset()
		_pillar = null
		set_process(false)

func _exit_tree() -> void:
	if is_instance_valid(_ride_view):
		_ride_view.render_target_update_mode = _ride_update_mode
		_ride_view.audio_listener_enable_3d = _ride_listener
