extends SceneTree

const MODEL := preload("res://scripts/ui/phone_apps_model.gd")
const BLUE_SCREEN := preload("res://scripts/ui/protagonist2_phone_screen.gd")
const STORE := preload("res://scripts/app/game_save_store.gd")
const REPLY := "我到站了，晚点打给你。"
const SECOND_REPLY := "先吃饭，你也早点休息。"

var main
var phone
var failures: Array[String] = []
var checks := 0
var out_dir: String

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> bool:
	checks += 1
	print("COMMS ", "pass " if ok else "FAIL ", message)
	if not ok:
		failures.append(message)
	return ok

func frames(count: int = 2) -> void:
	for i in count:
		await process_frame

func key(code: Key, glyph: int = 0, shift: bool = false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.unicode = glyph
		event.pressed = down
		event.shift_pressed = shift
		root.push_input(event, true)

func click_lcd(point: Vector2) -> void:
	var at: Vector2 = phone.shell.screen_point_to_global(point)
	click_window(at)

func click_window(at: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		root.push_input(event, true)

func hit_control(control: Control) -> void:
	var point: Vector2 = control.get_global_transform_with_canvas() * (control.size * 0.5)
	if control.get_viewport() == root:
		click_window(point)
	else:
		click_lcd(point)

func settled() -> void:
	await frames(2)
	while phone.shell.is_animating:
		await process_frame
	await frames(2)

func message_count(model, text: String) -> int:
	var total := 0
	for msg in model.get_chat_history("mother"):
		if msg.text == text and msg.outgoing:
			total += 1
	return total

func is_muted() -> bool:
	if AudioServer.is_bus_mute(0):
		return true
	AudioServer.set_bus_mute(0, true)
	quit(3)
	return false

func capture() -> void:
	if out_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var scale := Vector2(frame.get_size()) / root.get_visible_rect().size
	var lcd := Rect2(phone.shell.screen_point_to_global(Vector2.ZERO), Vector2.ZERO)
	for corner in [Vector2(148,0), Vector2(0,230), Vector2(148,230)]:
		lcd = lcd.expand(phone.shell.screen_point_to_global(corner))
	var native := Rect2i(Rect2(lcd.position * scale, lcd.size * scale).grow(12))
	var region := frame.get_region(native.intersection(Rect2i(Vector2i.ZERO, frame.get_size())))
	check(region.save_png(out_dir.path_join("ChatDetail.png")) == OK, "captured the LCD on the real in-game phone")
	frame.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	check(frame.save_png(out_dir.path_join("Gameplay.png")) == OK, "captured the full Chapter 1-1 camera")

func run() -> void:
	await process_frame
	if not OS.get_user_data_dir().contains("phone_comms_") or not is_muted():
		quit(3)
		return
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--capture-dir=res://.runtime/"):
			out_dir = option.trim_prefix("--capture-dir=")
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	print("COMMS PID ",OS.get_process_id(), " ", DisplayServer.get_name(), " ", AudioServer.get_driver_name())
	root.get_node("SettingsManager").settings_loaded.connect(is_muted)
	create_timer(110.0, true, false, true).timeout.connect(func(): print("COMMS TIMEOUT"); quit(4))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		DisplayServer.window_set_position(Vector2i(-30000,-30000))
	main = load("res://scenes/app/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	while main.transition_running:
		await process_frame
	main.chapter_one.start_new()
	main.chapter_one.state.stage = "ASCENT"
	main.chapter_one.state.tutorial = true
	main.persistent_day_state.tutorial_completed = true
	main.chapter_one.resume()
	await process_frame
	while main.transition_running or not is_instance_valid(main._supported_dream_world):
		await process_frame
	phone = main.game_phone
	while not phone.can_open():
		await process_frame
	check(main._supported_dream_world.scene_file_path == "res://scenes/levels/chapter_01/Chapter1World.tscn", "reached formal Chapter 1-1 via Main")
	var world: Node3D = main._supported_dream_world
	var hud_was_visible: bool = world.run_interface.ui_layer.visible
	key(KEY_TAB)
	await settled()
	var camera: Camera3D = world.camera_3d
	var frame: Dictionary = world.player_depth_bridge.get_phone_pose_world_frame(camera)
	if not check(phone.is_open() and not frame.is_empty(), "the formal phone displays its complete player pose"):
		finish()
		return
	var viewport_size := camera.get_viewport().get_visible_rect().size
	var pose_center := camera.unproject_position(frame.center)
	var half_height := camera.global_basis.y * float(frame.height) * .5
	var pose_top := camera.unproject_position(frame.center + half_height)
	var pose_bottom := camera.unproject_position(frame.center - half_height)
	check(pose_center.distance_to(viewport_size * Vector2(.64,.50)) < 4.0 and absf((pose_bottom.y - pose_top.y) / viewport_size.y - .27) < .01, "the normal Chapter 1-1 camera frames the full player beside the phone")
	check(not world.run_interface.ui_layer.visible, "Chapter 1-1 gameplay HUD is hidden while the phone is open")
	var screen: Control = phone.screen
	var model = screen.apps_model
	var mother: Dictionary = {}
	for entry in main.persistent_day_state.get("online_messages", []):
		if entry.id == "mother_01":
			mother = entry
	if not check(not mother.is_empty() and not mother.is_read, "the authored first letter from Mother starts unread"):
		finish()
		return
	check(screen.get_control_point(&"shop") == Vector2(-1,-1) and screen.get_control_point(&"comms").x>0, "communications occupies the former shopping slot")
	click_lcd(screen.get_control_point(&"news"))
	await frames()
	check(screen.get_page_id()==&"news" and not mother.is_read, "reading news does not mark Mother's private letter read")
	var news_has_mother := false
	for item in model.get_messages():
		if item.id == "mother_01":
			news_has_mother = true
	check(not news_has_mother, "news feed excludes Mother's letter")
	key(KEY_ESCAPE)
	await frames()
	click_lcd(screen.get_control_point(&"comms"))
	await frames()
	if not check(screen.get_page_id()==&"comms" and not mother.is_read, "contacts open without reading the conversation"):
		finish()
		return
	var row := screen.find_child("contact_mother", true, false) as Control
	if not check(is_instance_valid(row), "Mother has an actual clickable conversation row"):
		finish()
		return
	hit_control(row)
	await frames()
	var edit: LineEdit
	for child in screen.find_children("*", "LineEdit", true, false):
		if child.is_visible_in_tree():
			edit = child
	var ui = edit.get_parent() if edit else null
	while ui!=null and not ui.has_method("is_editing"):
		ui = ui.get_parent()
	if not check(is_instance_valid(edit) and is_instance_valid(ui), "conversation opens with a visible editable composer"):
		finish()
		return
	check(mother.is_read and model.get_chat_history("mother")[0].text == mother.text, "opening Mother reveals and reads her original incoming message")
	var start: int = model.get_chat_history("mother").size()
	var player = main._supported_dream_world.player
	var start_position: Vector2 = player.global_position
	var base_time: float = main._supported_dream_world.run_interface.seconds
	hit_control(edit)
	await frames()
	for code in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E]:
		key(code, String.chr(code).to_lower().unicode_at(0))
	await frames()
	check(edit.text == "wasdqe" and not paused and player.global_position == start_position and main._supported_dream_world.run_interface.seconds > base_time, "typing edits the draft without moving the player, and the floor clock advances")
	for i in 6:
		key(KEY_BACKSPACE)
	key(KEY_SPACE, 32)
	key(KEY_ENTER)
	check(model.get_chat_history("mother").size() == start, "whitespace and Enter cannot create a message")
	key(KEY_BACKSPACE)
	root.push_text_input(REPLY)
	await frames()
	check(edit.text == REPLY, "root window IME text commit reaches the phone composer")
	key(KEY_ENTER)
	await frames()
	check(message_count(model, REPLY)==1 and edit.text.is_empty(), "Enter sends the exact Chinese message once and clears the editor")
	hit_control(edit)
	await frames()
	root.push_text_input(SECOND_REPLY)
	await frames()
	hit_control(ui.send_button)
	await frames()
	check(message_count(model, SECOND_REPLY)==1, "projected send button sends the second message once")
	await capture()
	hit_control(edit)
	await frames()
	var long_reply := "换乘到了，我会在站台等到下一班车。".repeat(4)
	root.push_text_input(long_reply)
	key(KEY_ENTER)
	await frames(5)
	var scrollable := false
	for scroll in ui.find_children("*", "ScrollContainer", true, false):
		if scroll.is_visible_in_tree() and scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page:
			scrollable = true
	check(message_count(model, long_reply)==1 and scrollable, "long Chinese message survives and the wrapped history scrolls")
	hit_control(edit)
	key(KEY_TAB)
	await settled()
	check(not phone.is_open() and not paused, "Tab stows the editing phone and restores gameplay")
	check(world.run_interface.ui_layer.visible == hud_was_visible, "the gameplay HUD returns to its original visibility")
	key(KEY_TAB)
	await settled()
	click_lcd(screen.get_control_point(&"comms"))
	await frames()
	row = screen.find_child("contact_mother", true, false)
	if row: hit_control(row)
	await frames()
	check(message_count(screen.apps_model, REPLY)==1, "reopening the phone keeps the sent history")
	var loaded: Dictionary = STORE.load_game()
	var restored = MODEL.new()
	restored.configure(main._merge_with_defaults(loaded))
	var outbound: Array[String] = []
	for item in restored.get_chat_history("mother"):
		if item.outgoing:
			outbound.append(item.text)
	check(not loaded.is_empty() and outbound == [REPLY, SECOND_REPLY, long_reply], "normal save file and reload preserve order and all sent content")
	var blue = BLUE_SCREEN.new()
	root.add_child(blue)
	blue.configure_apps(loaded)
	blue.set_context(&"game")
	blue.open_app(&"comms")
	check(blue.get_page_id()==&"comms" and blue.get_control_point(&"shop")==Vector2(-1,-1), "aqua phone opens the same communications interface")
	check(message_count(blue.apps_model, REPLY)==0, "the second protagonist does not inherit the first player's replies")
	blue.navigate(&"confirm")
	blue.navigate(&"confirm")
	var blue_editor: LineEdit = blue.find_child("Composer", true, false)
	if check(is_instance_valid(blue_editor) and blue_editor.is_editing(), "the aqua handset can start a draft with its confirm key"):
		blue_editor.insert_text_at_caret("我马上到。")
		blue.navigate(&"confirm")
		check(message_count(blue.apps_model,"我马上到。")==1 and message_count(restored,"我马上到。")==0, "aqua handset sends to its own history")
	blue.queue_free()
	key(KEY_TAB)
	await settled()
	finish()

func finish() -> void:
	print("COMMS RESULT ", checks, " checks, ", failures.size(), " failures")
	for fail in failures:
		print("COMMS FAILURE ", fail)
	quit(0 if failures.is_empty() else 1)
