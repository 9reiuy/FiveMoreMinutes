extends CanvasLayer
## Opt-in review host. Production scenes keep their current entrypoints until approval.
const SHELL=preload("res://scripts/ui/flip_phone_shell.gd")
const SCREEN=preload("res://scripts/ui/phone_settings_screen.gd")
var screen_script: GDScript = SCREEN
var shell_script: GDScript = SHELL
var lcd_render_scale := 1
const PAUSE_REASON: StringName=&"PHONE_SETTINGS_SAMPLE"
const SFX=preload("res://scripts/audio/sfx_manager.gd")
const GAME_CONFIG := preload("res://resources/demo_config.tres")
signal closed
signal action_requested(action:StringName)
var shell:Control
var screen:Control
var backdrop:ColorRect
var canvas:Control
var active:=false
var _owns_pause:=false
var _pauses:Node
var _sample_profile: Dictionary = {}
var _bedroom_phone: Control
var _bedroom_phone_was_visible := false
var _previous_mouse_mode:int
var environment_bridge:Node
var _environment_materials:Array[Dictionary]=[]
var _fallback_environment:Texture2D

func _ready()->void:
	layer=1100;process_mode=Node.PROCESS_MODE_ALWAYS
	_pauses=get_tree().root.get_node("PauseManager")
	canvas=Control.new();canvas.name="PhoneSampleRoot";add_child(canvas)
	backdrop=ColorRect.new();backdrop.color=Color(0.015,0.02,0.045,0.58)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);canvas.add_child(backdrop)
	shell=shell_script.new();canvas.add_child(shell)
	screen=screen_script.new()
	var layout_size := Vector2i(screen.get_lcd_layout_size())
	shell.screen_size = layout_size
	shell.screen_root.custom_minimum_size = layout_size
	shell.screen_root.size = layout_size
	shell._ui.size = layout_size * lcd_render_scale
	if lcd_render_scale > 1:
		# Stretch only the render target. Controls, cursor and IME still use LCD coordinates.
		shell._ui.size_2d_override = layout_size
		shell._ui.size_2d_override_stretch = true
		shell._ui.msaa_2d = Viewport.MSAA_2X
		shell._view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shell.set_screen_content(screen)
	shell.action_pressed.connect(_navigate)
	shell.animation_finished.connect(_animation_finished)
	screen.close_requested.connect(close_sample)
	screen.action_requested.connect(_request_action)
	screen.profile_changed.connect(_save_sample_profile)
	canvas.visible=false
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()

func _fit_to_viewport()->void:
	var logical_size:=get_viewport().get_visible_rect().size
	canvas.size=logical_size
	# Left-hand device: the long keypad may extend below the game frame.
	shell.position=Vector2(16,maxf(6,(logical_size.y-shell.size.y)*.5))

func show_sample(context: StringName, bedroom_phone: Control = null, animated := true, game_source: Node = null) -> void:
	_stop_environment()
	if not active:_capture_background()
	_restore_bedroom()
	if _owns_pause:_pauses.release_pause(PAUSE_REASON);_owns_pause=false
	_previous_mouse_mode=Input.mouse_mode;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	canvas.visible=true;active=true
	_fit_to_viewport()
	if context == &"bedroom" and is_instance_valid(bedroom_phone):
		_bedroom_phone = bedroom_phone
		_bedroom_phone_was_visible = bedroom_phone.visible
		bedroom_phone.hide()
		_sample_profile = bedroom_phone.persistent_state
	var clock := Callable()
	if is_instance_valid(game_source):
		var live_profile: Dictionary = game_source.persistent_day_state
		var day_id := int(live_profile.get("calendar_day_id", 0))
		_sample_profile["calendar_day_id"] = day_id
		_sample_profile["weekday_index"] = int(live_profile.get("weekday_index", day_id % 7))
		clock = _game_status.bind(game_source)
	screen.configure_apps(_sample_profile, _bedroom_phone, clock)
	if context!=&"bedroom":
		_pauses.request_pause(PAUSE_REASON);_owns_pause=true
	screen.set_context(context)
	_configure_environment()
	shell.open_phone(animated)

func _game_status(main: Node) -> Dictionary:
	if not is_instance_valid(main) or not is_instance_valid(main.game_phone):
		return {}
	# The game phone supplies the battery and night-start time while the preview owns the open session.
	var status: Dictionary = main.game_phone._clock_data()
	var world := main.get("_supported_dream_world") as Node3D
	var run := world.get("run_interface") as Node if is_instance_valid(world) and "run_interface" in world else null
	if is_instance_valid(run):
		var config := world.get("config") as DemoConfig if "config" in world else null
		if config == null:
			config = GAME_CONFIG
		var minutes := config.dream_start_minutes + float(run.seconds) / maxf(config.real_seconds_per_game_minute, 0.001)
		status["time"] = RunSettlement.format_time(minutes)
	return status

func _save_sample_profile() -> void:
	var main := get_tree().root.find_child("Main", true, false)
	if main and is_same(main.persistent_day_state, _sample_profile): main._save_progress()

func _restore_bedroom() -> void:
	if is_instance_valid(_bedroom_phone): _bedroom_phone.visible = _bedroom_phone_was_visible
	_bedroom_phone = null

func _capture_background()->void:
	_fallback_environment=null
	if DisplayServer.get_name()=="headless":return
	# Freeze a clean frame before either the phone or its dimming layer appears.
	var texture:=get_viewport().get_texture()
	if texture==null:return
	var image:=texture.get_image()
	if image==null or image.is_empty():return
	image.resize(256,144,Image.INTERPOLATE_BILINEAR)
	_fallback_environment=ImageTexture.create_from_image(image)

func _configure_environment()->void:
	var source_world:Node3D
	var source_camera:Camera3D
	var main:=get_tree().root.find_child("Main",true,false)
	if main!=null:
		source_world=main.get("_supported_dream_world") as Node3D
		if is_instance_valid(source_world):source_camera=source_world.get("camera_3d") as Camera3D
	environment_bridge=shell.create_environment_bridge()
	if screen.has_method(&"get_cover_glass_shader"):
		environment_bridge.lcd_shader = screen.get_cover_glass_shader()
	elif lcd_render_scale > 1:
		environment_bridge.lcd_shader = preload("res://scripts/ui/preview/receiver_lcd_surface.gdshader")
	add_child(environment_bridge)
	environment_bridge.configure(source_world,source_camera,shell._camera,shell._stage.get_parent(),shell._ui.get_texture(),_fallback_environment)
	for mesh in shell._stage.find_children("*","MeshInstance3D",true,false):
		var previous:Material=mesh.material_override
		if mesh==shell._screen_plane:
			_environment_materials.append({"mesh":mesh,"material":previous})
			mesh.material_override=environment_bridge.get_lcd_material()
		elif previous is StandardMaterial3D:
			_environment_materials.append({"mesh":mesh,"material":previous})
			mesh.material_override=environment_bridge.get_body_material(previous)
	environment_bridge.start()

func _stop_environment()->void:
	for record in _environment_materials:
		if is_instance_valid(record.mesh):record.mesh.material_override=record.material
	_environment_materials.clear()
	if is_instance_valid(environment_bridge):
		environment_bridge.stop()
		environment_bridge.free()
	environment_bridge=null

func _navigate(action:StringName)->void:
	if not active or not shell.is_open or shell.is_animating:return
	SFX.play_event(&"phone_operation")
	screen.navigate(action)

func _request_action(action:StringName)->void:
	action_requested.emit(action)
	if action in [&"resume",&"exit_to_menu"]:close_sample()

func close_sample()->void:
	if not active:return
	active=false;shell.close_phone(true)

func _animation_finished(opened:bool)->void:
	if opened:return
	canvas.hide();_stop_environment();_restore_bedroom()
	if _owns_pause:_pauses.release_pause(PAUSE_REASON);_owns_pause=false
	Input.mouse_mode=_previous_mouse_mode
	closed.emit()

func _input(event:InputEvent)->void:
	if not active and not shell.is_animating:return
	if not event is InputEventKey:return
	if active and shell.is_text_entry_active():
		if event.keycode == KEY_TAB or (event.keycode == KEY_ESCAPE and not screen.message_editor().has_ime_text()):
			get_viewport().set_input_as_handled()
			if event.pressed and not event.echo:
				if event.keycode == KEY_TAB: close_sample()
				else: shell.end_text_entry()
		return
	# Outside text entry the physical keys navigate the phone.
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo or shell.is_animating:return
	var action:StringName=&""
	match event.keycode:
		KEY_UP,KEY_W:action=&"up"
		KEY_DOWN,KEY_S:action=&"down"
		KEY_LEFT,KEY_A:action=&"left"
		KEY_RIGHT,KEY_D:action=&"right"
		KEY_ENTER,KEY_KP_ENTER,KEY_E:action=&"confirm"
		KEY_ESCAPE,KEY_BACKSPACE:action=&"back"
		KEY_HOME:action=&"home"
	if not action.is_empty():_navigate(action)

func _exit_tree()->void:
	_stop_environment()
	_restore_bedroom()
	if _owns_pause:_pauses.release_pause(PAUSE_REASON)
