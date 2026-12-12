extends Control
## One native-resolution gameplay viewport. 640x360 is only the logical HUD
## canvas; the former low-resolution rendering path is permanently retired.
const DEFAULT_PIXEL_SIZE := Vector2i(640, 360)
const TIME_RESERVE := preload("res://scripts/dream/player_time_reserve.gd")
const TIME_RESERVE_METER := preload("res://scripts/ui/player_time_reserve_meter.gd")
const TIME_RESERVE_OFFSET := Vector2(-27.0, 0.0)

@export var preview_seed := 42001
@export var muted := true
@export var preview_mode := true
@export var initial_selective_enabled := false
## Legacy scene metadata, ignored by rendering. Layout bases never downsample.
@export var pixel_size := DEFAULT_PIXEL_SIZE
@export var tonal_enhancement_enabled := true

@onready var _settings_manager := get_node("/root/SettingsManager")
@onready var _time_controller := get_node_or_null("/root/DreamTimeController")

var world: Node3D
var world_viewport: SubViewport
var container: SubViewportContainer
var semantic_material: ShaderMaterial
var camera_finish: Node
var status_label: Label
var time_reserve_meter: TIME_RESERVE_METER
var selective_enabled := false:
	set(_value):selective_enabled=false
## Rectangle in the root viewport's logical canvas coordinates.
var content_rect := Rect2()

var _original_canvas_viewports: Dictionary = {}
var _original_player_meta: Dictionary = {}
var _original_world_meta: Dictionary = {}
var _pointer_window := Vector2.ZERO
var _last_valid_pointer := Vector2.ZERO
var _pointer_seen := false
var _initialized := false
var _canvas_dirty := false
var _saved_mute := false
var _time_reserve_player: Node2D
var _time_reserve: TIME_RESERVE
## Preparation screens keep crisp UI hidden until the journey commits.
var staging := false


func _ready() -> void:
	add_to_group(&"dream_display")
	process_priority = 1000
	selective_enabled = false
	if not preview_mode and world == null:
		push_error("World display requires a gameplay world before entering the tree")
		return
	var master := AudioServer.get_bus_index(&"Master")
	if master >= 0 and muted and preview_mode:
		_saved_mute = AudioServer.is_bus_mute(master)
		AudioServer.set_bus_mute(master, true)
	# Standalone previews used to silently generate the retired random office.
	if world == null:
		var notice := Label.new()
		notice.text = "办公室预览已停用，请从具体关卡启动。"
		add_child(notice)
		notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.name = "OutsideDisplayBlack"
	background.color = Color.BLACK
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container = SubViewportContainer.new()
	container.name = "WorldDisplayContainer"
	container.stretch = true
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	container.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(container)
	world_viewport = SubViewport.new()
	world_viewport.name = "WorldViewport"
	# A prepared floor must not appear through the live lobby's camera.
	world_viewport.own_world_3d = staging
	world_viewport.size = pixel_size
	world_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_viewport.msaa_3d = Viewport.MSAA_DISABLED
	world_viewport.positional_shadow_atlas_size = 4096
	container.add_child(world_viewport)
	world.set_meta(&"tonal_enhancement_enabled",tonal_enhancement_enabled)
	if world.has_signal(&"level_msaa_changed"):
		world_viewport.msaa_3d = world.level_msaa_3d
		world.level_msaa_changed.connect(_on_world_msaa_changed)
	_settings_manager.track_gameplay_viewport(world_viewport)
	world_viewport.add_child(world)
	_sync_visual_enhancement()

	# Occlusion Cutout is single-pass inside this WorldViewport: occluder
	# furniture discards its hole core in the transparent list (see
	# office_low_pixel*.gdshader). No second
	# behind-camera render or full-screen composite overlay is used.
	if preview_mode:
		world.regenerate(preview_seed)
		for room in world.rooms:
			if String(room.get("archetype", "")) == "open_office":
				world.player.global_position = Vector2(room.center_cell) * world.CELL_PIXELS
				world.activate_room(int(room.id))
				break
		world.night_lighting.set_flashlight_enabled(false)
	_install_coordinate_mapping()
	_install_time_reserve_meter()
	# Only resolve reserved combat effect codes. Ordinary scene RGB passes
	# through unchanged; there is no palette, quantizer or colour scheme.
	var semantic_layer := CanvasLayer.new()
	semantic_layer.name = "WorldSemanticLayer"
	semantic_layer.layer = 18
	world_viewport.add_child(semantic_layer)
	var semantic_rect := ColorRect.new()
	semantic_rect.name = "CombatColourResolve"
	semantic_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	semantic_layer.add_child(semantic_rect)
	semantic_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	semantic_material = ShaderMaterial.new()
	semantic_material.shader = preload("res://shaders/world_semantic_decode.gdshader")
	semantic_rect.material = semantic_material
	# World-only RGB finish and soft vignette; root HUD/phone stay untouched.
	camera_finish = preload("res://scripts/dream/world_camera_finish.gd").install(self)
	if preview_mode:
		var controls := CanvasLayer.new()
		controls.layer = 40
		add_child(controls)
		status_label = Label.new()
		status_label.position = Vector2(12, 12)
		status_label.add_theme_font_size_override("font_size", 16)
		status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		controls.add_child(status_label)
	_initialized = true
	_update_layout(true)
	_retarget_canvas_layers()
	get_tree().node_added.connect(_on_node_added)
	_update_status()


func _on_world_msaa_changed(mode: Viewport.MSAA) -> void:
	_settings_manager.set_gameplay_viewport_scene_msaa(world_viewport, mode)


func _install_coordinate_mapping() -> void:
	var player: Node = world.get("player")
	if is_instance_valid(player):
		for key in [&"presentation_pointer_gate", &"presentation_pointer_position", &"presentation_world_to_hud"]:
			var present := player.has_meta(key)
			_original_player_meta[key] = {"present": present, "value": player.get_meta(key) if present else null}
		player.set_meta(&"presentation_pointer_gate", Callable(self, "_pointer_inside"))
		player.set_meta(&"presentation_pointer_position", Callable(self, "_pointer_content"))
		player.set_meta(&"presentation_world_to_hud", Callable(self, "world_to_hud"))
	var world_key := &"presentation_world_to_hud"
	var present := world.has_meta(world_key)
	_original_world_meta[world_key] = {"present": present, "value": world.get_meta(world_key) if present else null}
	world.set_meta(world_key, Callable(self, "world_to_hud"))


func _process(_delta: float) -> void:
	if not _initialized:
		return
	_update_layout()
	if _canvas_dirty:
		_canvas_dirty = false
		_retarget_canvas_layers()
	container.mouse_filter = Control.MOUSE_FILTER_STOP if _pointer_inside() else Control.MOUSE_FILTER_IGNORE
	_update_time_reserve_meter()


func _install_time_reserve_meter() -> void:
	var actor := world.get(&"player") as Node2D
	if _time_controller == null or not is_instance_valid(actor) or not world.has_method(&"get_gameplay_world_position"):
		return
	_time_reserve = actor.get(&"time_reserve") as TIME_RESERVE
	if _time_reserve == null:
		return
	_time_reserve_player = actor
	time_reserve_meter = TIME_RESERVE_METER.new()
	time_reserve_meter.name = &"PlayerTimeReserveMeter"
	add_child(time_reserve_meter)
	time_reserve_meter.set_capacity_silently(_time_reserve.capacity / TIME_RESERVE.CAPACITY)
	_reset_time_reserve_meter()
	_time_reserve.capacity_changed.connect(_on_time_reserve_capacity_changed)
	_time_reserve.changed.connect(_on_time_reserve_changed)
	_time_reserve.recovered_passively.connect(_on_time_reserve_recovered_passively)
	_time_reserve.toggled.connect(_on_time_reserve_toggled)
	_time_reserve.reserve_reset.connect(_reset_time_reserve_meter)


func _on_time_reserve_capacity_changed(seconds_ceiling: float) -> void:
	if _can_show_time_reserve():
		time_reserve_meter.set_capacity(seconds_ceiling / TIME_RESERVE.CAPACITY)
	else:
		time_reserve_meter.set_capacity_silently(seconds_ceiling / TIME_RESERVE.CAPACITY)


func _on_time_reserve_changed(seconds: float) -> void:
	if _can_show_time_reserve():
		time_reserve_meter.set_reserve(seconds / TIME_RESERVE.CAPACITY)
	else:
		time_reserve_meter.set_reserve_silently(seconds / TIME_RESERVE.CAPACITY)


func _on_time_reserve_recovered_passively(seconds: float) -> void:
	time_reserve_meter.set_reserve_silently(seconds / TIME_RESERVE.CAPACITY)


func _on_time_reserve_toggled(seconds: float, active: bool) -> void:
	if _can_show_time_reserve():
		time_reserve_meter.show_toggle(seconds / TIME_RESERVE.CAPACITY, active)
	else:
		_reset_time_reserve_meter()


func _reset_time_reserve_meter() -> void:
	time_reserve_meter.reset_meter(_time_reserve.seconds / TIME_RESERVE.CAPACITY)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_instance_valid(time_reserve_meter):
		time_reserve_meter.hide_immediately()


func _can_show_time_reserve() -> bool:
	return not staging and is_visible_in_tree() and _time_controller.can_use_manual_time(_time_reserve_player)


func _update_time_reserve_meter() -> void:
	if time_reserve_meter == null:
		return
	if not _can_show_time_reserve():
		time_reserve_meter.hide_immediately()
		return
	time_reserve_meter.modulate.a = 0.0 if _time_reserve_player.get(&"phone_input_locked") == true else 1.0
	var bridge := world.get(&"player_depth_bridge") as Node3D
	# The depth bridge deliberately hides the source canvas. The actor's local
	# visibility still matches the rendered character's own visibility.
	if not _time_reserve_player.visible or (bridge != null and not bridge.is_visible_in_tree()):
		time_reserve_meter.hide_immediately()
		return
	var camera := world_viewport.get_camera_3d()
	if camera == null:
		time_reserve_meter.hide_immediately()
		return
	var center: Vector3
	var offset := TIME_RESERVE_OFFSET
	if bridge != null and bridge.configured:
		# The visible body's midpoint sits above its torso contact marker.
		var head: Vector3 = bridge.get_status_mark_world_position()
		var torso: Vector3 = bridge.get_hit_feedback_world_position()
		center = head.lerp(torso, 0.68)
	else:
		center = world.get_gameplay_world_position(_time_reserve_player.global_position, 0.65)
		offset.y = -19.0
	if camera.is_position_behind(center):
		time_reserve_meter.hide_immediately()
		return
	var actor_point := world_to_hud(camera.unproject_position(center))
	var anchor := actor_point + offset
	var half_height := TIME_RESERVE_METER.HALF_HEIGHT
	var safe_rect := content_rect.grow_individual(-5.0, -half_height, -5.0, -half_height)
	if not content_rect.has_point(actor_point) or not safe_rect.has_point(anchor):
		time_reserve_meter.hide_immediately()
		return
	time_reserve_meter.position = anchor
	time_reserve_meter.sync_draining(_time_reserve.active)
	time_reserve_meter.advance_real(_time_controller.get_real_delta(), _time_reserve.quiet_age)
	time_reserve_meter.visible = time_reserve_meter.is_revealed()



func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_pointer_window = event.position
		_pointer_seen = true
	if _initialized:
		for action in [&"dash", &"roll"]:
			if event.is_action_pressed(action) and not _pointer_inside():
				Input.action_release(action)
				get_viewport().set_input_as_handled()


func set_selective_enabled(_value: bool) -> void:
	# Compatibility for archived previews. The low-resolution path is retired.
	selective_enabled = false
	_sync_visual_enhancement()
	if _initialized:
		_update_layout(true)
		_update_status()

func set_visual_enhancement(value: bool) -> void:
	tonal_enhancement_enabled=value
	_sync_visual_enhancement()
	for component in get_tree().get_nodes_in_group("office_dither_lighting"):
		if component.get_parent()!=world: continue
		for material in component.materials.values():
			if material is ShaderMaterial: material.set_shader_parameter("office_tonal_sample",bool(world.get_meta(&"tonal_enhancement_enabled",false)))

func _sync_visual_enhancement() -> void:
	if not is_instance_valid(world): return
	var enabled:=tonal_enhancement_enabled and not bool(world.get_meta(&"preserve_authored_colour",false))
	world.set_meta(&"tonal_enhancement_enabled",enabled)
	world.set_meta(&"pixel_stability_enabled",false)


func set_preview_pixel_size(value: Vector2i) -> void:
	if not preview_mode or value not in [Vector2i(640, 360), Vector2i(960, 540)]:
		return
	pixel_size = value
	if _initialized:
		_update_layout(true)
		_update_status()


func _pointer_inside() -> bool:
	return content_rect.has_point(_pointer_window)


func _pointer_content() -> Vector2:
	var local := window_to_content(_pointer_window)
	if local.is_finite():
		_last_valid_pointer = local
	return _last_valid_pointer


## Root logical input point -> active Camera3D viewport pixel point.
func window_to_content(point: Vector2) -> Vector2:
	if not content_rect.has_point(point) or not is_instance_valid(world_viewport):
		return Vector2.INF
	return (point - content_rect.position) * Vector2(world_viewport.size) / content_rect.size


## Camera3D projection point -> root logical HUD canvas point.
func world_to_hud(point: Vector2) -> Vector2:
	if not is_instance_valid(world_viewport):
		return point
	return content_rect.position + point * content_rect.size / Vector2(world_viewport.size)


func _update_layout(force := false) -> void:
	var logical_size := get_viewport_rect().size
	# canvas_items can already letterbox the root viewport before this Control
	# is laid out. Derive its actual physical display area from the viewport
	# transform rather than using the whole OS window a second time.
	var to_physical := get_viewport().get_final_transform()
	var physical_top_left := to_physical * Vector2.ZERO
	var physical_size := to_physical * logical_size - physical_top_left
	if logical_size.x <= 0.0 or logical_size.y <= 0.0 or physical_size.x <= 0.0 or physical_size.y <= 0.0:
		return
	var fit := minf(physical_size.x / float(pixel_size.x), physical_size.y / float(pixel_size.y))
	var display_physical := Vector2(pixel_size) * fit
	var physical_origin := physical_top_left + ((physical_size - display_physical) * 0.5).floor()
	var from_physical := to_physical.affine_inverse()
	var logical_origin := from_physical * physical_origin
	var next := Rect2(logical_origin, from_physical * (physical_origin + display_physical) - logical_origin)
	var next_world_size := Vector2i(display_physical.round())
	if not force and next == content_rect and world_viewport.size == next_world_size:
		return
	var previous_size := world_viewport.size
	content_rect = next
	container.position = next.position
	# SubViewportContainer.stretch sizes its child from the unscaled Control
	# rectangle. Scale only the final display; this permits a 1280x720
	# native world inside the project's 640x360 logical UI canvas.
	container.size = Vector2(next_world_size)
	container.scale = next.size / Vector2(next_world_size)
	if not _pointer_seen:
		_pointer_window = next.get_center()
		_last_valid_pointer = Vector2(next_world_size) * 0.5
	elif next.has_point(_pointer_window):
		_last_valid_pointer = (_pointer_window - next.position) * Vector2(next_world_size) / next.size
	elif previous_size.x > 0 and previous_size.y > 0:
		_last_valid_pointer *= Vector2(next_world_size) / Vector2(previous_size)


func _retarget_canvas_layers() -> void:
	if not is_instance_valid(world):
		return
	# Collect layers first to avoid mutation during iteration after reparent.
	var layers_to_process: Array[CanvasLayer] = []
	for item in world.find_children("*", "CanvasLayer", true, false):
		var layer := item as CanvasLayer
		if layer == null:
			continue
		# Physics/gameplay coordinates and the floor-footprint mask belong to
		# Camera3D's viewport. UI and world prompts draw on the root canvas.
		if layer == world.get("gameplay_canvas") or layer.name == &"OutsideFootprintMaskLayer" or layer.get_meta(&"world_post_effect",false):
			continue
		layers_to_process.append(layer)

	for layer in layers_to_process:
		var id := layer.get_instance_id()
		if not _original_canvas_viewports.has(id):
			_original_canvas_viewports[id] = {
				"node": weakref(layer),
				"viewport": layer.custom_viewport,
				"original_parent": weakref(layer.get_parent()),
				"staging_visible": layer.visible,
			}
		# Reparent the CanvasLayer out of the SubViewport tree into
		# SelectivePixelPreview (on the root Window canvas).  This gives
		# child Controls the native 640x360 logical size and lets them
		# receive mouse input without the SubViewportContainer distorting
		# coordinates or intercepting clicks.
		if layer.get_parent() != self:
			layer.reparent(self)
			# After reparenting, the layer naturally uses its new parent's
			# viewport (root Window). No need to set custom_viewport.
		if staging: layer.hide()

func commit_staging() -> void:
	staging = false
	_retarget_canvas_layers()
	# Previously retargeted layers no longer descend from world.
	for record in _original_canvas_viewports.values():
		var layer: CanvasLayer = record.node.get_ref()
		if is_instance_valid(layer): layer.visible = record.staging_visible
	show()


func _on_node_added(node: Node) -> void:
	if _initialized and is_instance_valid(world) and world.is_ancestor_of(node) and node is CanvasLayer:
		# world_post_effect layers are always skipped by _retarget_canvas_layers();
		# do not schedule a whole-world CanvasLayer scan for them.
		if node.get_meta(&"world_post_effect", false):
			return
		_canvas_dirty = true


func _update_status() -> void:
	if is_instance_valid(status_label):
		status_label.text = "Native world | silent"


func get_stats() -> Dictionary:
	var shadow_lights := 0
	for light in world.find_children("*", "Light3D", true, false):
		if light.visible and light.shadow_enabled:
			shadow_lights += 1
	return {"selective": selective_enabled, "world_size": world_viewport.size, "content_rect": content_rect, "world_render_viewport_count": 1, "viewport_count": find_children("*", "SubViewport", true, false).size(), "draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "shadow_lights": shadow_lights, "renderer": RenderingServer.get_video_adapter_name()}


func _exit_tree() -> void:
	_initialized = false
	if is_instance_valid(world):
		var player: Node = world.get("player")
		if is_instance_valid(player):
			for key in _original_player_meta:
				var state: Dictionary = _original_player_meta[key]
				if state.present:
					player.set_meta(key, state.value)
				else:
					player.remove_meta(key)
		for key in _original_world_meta:
			var state: Dictionary = _original_world_meta[key]
			if state.present:
				world.set_meta(key, state.value)
			else:
				world.remove_meta(key)
	for id in _original_canvas_viewports:
		var state: Dictionary = _original_canvas_viewports[id]
		var layer := (state.node as WeakRef).get_ref() as CanvasLayer
		if is_instance_valid(layer):
			var orig_parent_ref: WeakRef = state.get("original_parent", WeakRef.new()) as WeakRef
			var orig_parent: Node = orig_parent_ref.get_ref() if orig_parent_ref != null else null
			if is_instance_valid(orig_parent) and orig_parent != self:
				layer.reparent(orig_parent)
			# Only restore custom_viewport if it was explicitly set originally.
			if state.viewport != null and is_instance_valid(state.viewport):
				layer.custom_viewport = state.viewport
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	if muted and preview_mode:
		var master := AudioServer.get_bus_index(&"Master")
		if master >= 0:
			AudioServer.set_bus_mute(master, _saved_mute)
