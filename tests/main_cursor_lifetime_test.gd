extends SceneTree
## Run with a native display and private muted settings. The dummy display
## doesn't retain registered cursor images, so it cannot reproduce this leak.

func _initialize() -> void:
	_run.call_deferred()


func _check_audio() -> bool:
	if AudioServer.is_bus_mute(0) and root.get_node("SettingsManager").get_volume(&"master_volume") == 0:
		return true
	AudioServer.set_bus_mute(0, true)
	quit(2)
	return false


func _run() -> void:
	print("CURSOR_LIFETIME pid=", OS.get_process_id(), " display=", DisplayServer.get_name())
	if DisplayServer.get_name() == "headless":
		print("SKIP native cursor test requires a display")
		quit()
		return
	if not _check_audio(): return
	create_timer(10.0, true, false, true).timeout.connect(func() -> void: quit(3))
	root.get_node("SettingsManager").settings_loaded.connect(_check_audio)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-30000, -30000))
	# Load after the project's autoloads are available to the UI scripts.
	var app: Node = load("res://scenes/app/main.tscn").instantiate()
	root.add_child(app)
	await RenderingServer.frame_post_draw
	if not (app.get(&"cursor_pointer_scaled") is ImageTexture and app.get(&"cursor_hand_scaled") is ImageTexture):
		push_error("Main did not create both cursor textures")
		quit(1)
		return
	var arrow: WeakRef = weakref(app.cursor_pointer_scaled)
	var hand: WeakRef = weakref(app.cursor_hand_scaled)
	app.queue_free()
	await process_frame
	await process_frame
	# No manual cursor reset here. Main must release both native references.
	var released := not is_instance_valid(app) and arrow.get_ref() == null and hand.get_ref() == null
	print("CURSOR_LIFETIME released=", released, " arrow=", arrow.get_ref(), " hand=", hand.get_ref())
	if not released: push_error("The native display retained cursor textures after Main exited")
	quit(0 if released else 1)
