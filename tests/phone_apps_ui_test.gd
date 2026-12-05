extends SceneTree
const SCREEN := preload("res://scripts/ui/phone_settings_screen.gd")
const MODEL := preload("res://scripts/ui/phone_apps_model.gd")
var checks := 0
var failures: Array[String] = []
var screen: Control
var feedback: Array = []

func _initialize() -> void: _run.call_deferred()
func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok: failures.append(text); push_error(text)
func frames(n: int = 3) -> void:
	for i in n: await process_frame

func _run() -> void:
	if not OS.get_user_data_dir().contains("phone_settings_sample"):
		push_error("Test needs isolated phone_settings_sample profile"); quit(2); return
	var state := {"balance": 100000, "online_messages": [{"id": "a", "category": "主管", "text": "今晚请准时到岗。", "is_read": false}, {"id": "quicklink_news_debt_1993", "text": "速联讯息", "is_read": false}, {"id": "day5_northern_times", "text": "特殊讯息", "is_read": false}]}
	screen = SCREEN.new()
	root.add_child(screen)
	screen.configure_apps(state, null, func(): return {"time": "23:45", "battery": 0.5})
	screen.set_context(&"game")
	screen.feedback_requested.connect(func(action: StringName, pressed: bool): feedback.append([action, pressed]))
	check(screen.get_page_id() == &"home", "Game context opens phone apps, not pause options")
	screen.navigate(&"left"); screen.navigate(&"up")
	check(screen.get_selected_index() == 0, "Top-left navigation clamps")
	screen.navigate(&"right"); screen.navigate(&"right")
	check(screen.get_selected_index() == 1, "Top-right navigation clamps")
	screen.navigate(&"down"); screen.navigate(&"down")
	check(screen.get_selected_index() == 3 and screen.get_focus_region() == &"footer" and screen.get_focused_softkey() == &"back", "Bottom-right Down enters existing Back footer while preserving app index")
	var stationary := InputEventMouseMotion.new()
	stationary.position = screen.get_control_point(&"news")
	stationary.relative = Vector2.ZERO
	screen._gui_input(stationary)
	check(screen.get_selected_index() == 3, "Stationary projected pointer cannot steal keyboard selection")
	stationary.relative = Vector2(1, 0)
	screen._gui_input(stationary)
	check(screen.get_selected_index() == 0 and feedback.is_empty(), "Real hover selects without pressing physical keys")
	screen.navigate(&"home")
	check(screen.get_page_id() == &"settings", "Q/home opens settings from homepage")
	screen.navigate(&"confirm")
	check(screen.get_page_id() == &"sounds", "Settings first row opens sounds")
	var manager: Node = root.get_node("SettingsManager")
	var master := AudioServer.get_bus_index(&"Master")
	if master<0 or not AudioServer.is_bus_mute(master):
		if master>=0:AudioServer.set_bus_mute(master,true)
		quit(1);return
	# Automated UI navigation must retain the private profile's muted master.
	screen.navigate(&"down")
	for key in [&"music_volume", &"sfx_volume"]:
		manager.set_volume(key, 45)
		screen.navigate(&"right")
		check(manager.get_volume(key) == 50, "Volume row adjusts real manager: " + String(key))
		screen.navigate(&"down")
	check(manager.get_volume(&"master_volume")==0 and AudioServer.is_bus_mute(master),"Sound UI test preserves private Master=0")
	check(screen.get_selected_index() == 2 and screen.get_focus_region() == &"footer", "Last sound row Down enters footer without wrapping its content index")
	_click(screen.get_control_point(&"sfx_volume_min"), true)
	check(manager.get_volume(&"sfx_volume") == 0 and screen.get_interaction_locked(), "Slider press writes exact zero and freezes phone tilt")
	_click(screen.get_control_point(&"sfx_volume_max"), false)
	check(not screen.get_interaction_locked() and feedback.back()[1] == false, "Pointer release clears feedback and interaction lock")
	screen.navigate(&"back"); screen.navigate(&"down"); screen.navigate(&"confirm")
	check(screen.get_page_id() == &"graphics", "Graphics page remains reachable")
	check(screen.get_control_point(&"pixelation_enabled")==Vector2(-1,-1),"Retired pixelation control is absent from the phone")
	manager.set_setting(&"shadow_quality", "high")
	screen.navigate(&"right")
	check(manager.get_shadow_quality() == "high", "Shadow quality clamps at upper edge")
	screen.set_context(&"game")
	screen.open_app(&"news")
	await frames()
	check(bool(state.online_messages[0].is_read) and bool(state.online_messages[1].is_read), "Opening messages updates live shared read state")
	check(bool(state.quicklink_news_read) and not bool(state.online_messages[2].is_read), "Existing story-specific read exceptions are preserved")
	var messages: Array = screen.apps_model.get_messages()
	for message in messages:
		if message.id == "day5_northern_times": screen.apps_model.hover_message(message)
	check(bool(state.day5_northern_times_deleted) and bool(state.online_messages[2].is_read), "Special message hover retains original deletion state transition")
	check(screen.apps_model.get_message_category(state.online_messages[2]) == "匿名", "Deleted message reuses authored anonymous attribution")
	var old_mail := {"id": "mother_01", "category": "生活", "text": "最近还好吗？有空记得回个电话。", "is_read": true, "received_day_id": 0}
	var new_mail := {"id": "mom_hunger_day3", "category": "妈妈", "text": "你一个人在外面上班有没有好好吃饭啊，记得吃饭。", "is_read": false, "received_day_id": 3}
	var legacy_profile := {"online_messages": [old_mail, new_mail]}
	var contacts := MODEL.new()
	contacts.configure(legacy_profile)
	contacts.open_messages()
	check(contacts.get_messages().is_empty() and contacts.get_chat_unread_count() == 1, "Legacy family mail is moved out of News and keeps its read flags")
	contacts.configure(legacy_profile)
	var history := contacts.get_chat_history("mother")
	check(history.size() == 2 and history[0].text == old_mail.text and history[1].text == new_mail.text, "Reopening family mail preserves authored stage order without duplication")
	contacts.mark_chat_read("mother")
	check(new_mail.is_read and contacts.get_chat_unread_count() == 0, "Reading family mail also updates the source story state")
	check(not contacts.send_chat_message("missing", "你好") and not contacts.send_chat_message("mother", "  "), "An unknown recipient or blank message cannot add a chat record")
	var sorted_model := MODEL.new()
	sorted_model.configure({"online_messages": [{"received_day_id": 2, "message_sequence": 3}, {"received_day_id": 1, "message_sequence": 99}, {"received_day_id": 2, "message_sequence": 5}]})
	check(int(sorted_model.get_messages()[0].message_sequence) == 5 and int(sorted_model.get_messages()[2].received_day_id) == 1, "Message order matches day then real message_sequence authority")
	check(screen.apps_model.get_status().time == "23:45", "Status time uses supplied game clock")
	screen.open_app(&"comms")
	screen.navigate(&"confirm")
	var later_letter := new_mail.duplicate()
	later_letter.is_read = false
	screen.configure_apps({"online_messages": [later_letter]})
	screen.set_context(&"game")
	check(not later_letter.is_read, "A previously open family thread does not read new mail when the phone reopens to its home screen")
	screen.open_app(&"call")
	check(screen.get_page_id() == &"call", "Phone placeholder app is accessible")
	for context in [&"game", &"bedroom"]:
		screen.set_context(context)
		check(screen.get_control_point(&"shop") == Vector2(-1, -1), "Shopping is no longer a phone shortcut")
		screen.open_app(&"shop")
		check(screen.get_page_id() == &"home", "Former shop cannot be opened by its old ID")
		screen.open_app(&"comms")
		check(screen.get_page_id() == &"comms", "Communications is available in " + String(context))
	var model = screen.apps_model
	var audio: Node = root.get_node("SFXManager")
	var music: AudioStreamPlayer = audio.music_player
	var old_id: StringName = audio.current_music_id
	var old_owner: int = audio.current_music_owner_id
	var old_stream: AudioStream = music.stream
	var old_paused := music.stream_paused
	var child_count := audio.get_child_count()
	audio.current_music_id = &"battle"; audio.current_music_owner_id = 7654
	music.stream = audio.MUSIC_STREAMS[&"battle"]; music.play(); music.stream_paused = false
	model.toggle_music(self)
	check(music.stream_paused and audio.current_music_owner_id == 7654, "Music pause preserves current scene ownership")
	model.toggle_music(self)
	check(not music.stream_paused and audio.music_player == music and audio.get_child_count() == child_count, "Music resumes same existing player without duplicate AudioPlayers")
	audio.current_music_id = old_id; audio.current_music_owner_id = old_owner
	music.stop(); music.stream = old_stream; music.stream_paused = old_paused
	screen.free()
	await frames()
	for player in root.find_children("*", "AudioStreamPlayer", true, false): player.stop()
	await create_timer(0.15, true, false, true).timeout
	print("PHONE_APPS_UI checks=%d failures=%d" % [checks, failures.size()])
	for failure in failures: push_error(failure)
	quit(0 if failures.is_empty() else 1)

func _click(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point; event.button_index = MOUSE_BUTTON_LEFT; event.pressed = pressed
	screen._gui_input(event)
