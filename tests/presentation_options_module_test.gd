extends SceneTree

const SETTINGS := preload("res://scripts/app/game_option_catalog.gd")
const STORY := preload("res://scripts/story/prologue_story_dialogue.gd")
const CHAPTER_PANEL := preload("res://scripts/story/chapter_panel.gd")
const BUILDS := preload("res://scripts/story/maintenance_build_catalog.gd")
const PHONES := [
	preload("res://scripts/ui/phone_settings_screen.gd"),
	preload("res://scripts/ui/preview/amber_phone_screen.gd"),
	preload("res://scripts/ui/preview/receiver_phone_screen.gd"),
	preload("res://scripts/ui/preview/no_signal_phone_screen.gd"),
]

var checks := 0
var failures := 0
var finished_sections := 0
var picks: Array[int] = []

class UpgradeStats extends Node:
	var acquired_damage_multiplier := 1.5
	var acquired_attack_speed_multiplier := 2.0
	var acquired_range_pixels := 8.0
	func apply_damage_upgrade(amount: float) -> void: acquired_damage_multiplier *= amount
	func apply_attack_speed_upgrade(amount: float) -> void: acquired_attack_speed_multiplier *= amount
	func apply_range_upgrade(amount: float) -> void: acquired_range_pixels += amount


func _initialize() -> void:
	run.call_deferred()


func check(passed: bool, label: String) -> void:
	checks += 1
	if not passed:
		failures += 1
		push_error(label)


func run() -> void:
	var private_root := ProjectSettings.globalize_path("res://.runtime/").replace("\\", "/").to_lower().trim_suffix("/") + "/"
	var data_dir := OS.get_user_data_dir().replace("\\", "/").to_lower()
	if not data_dir.begins_with(private_root) or AudioServer.get_driver_name() != "Dummy" or not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0, true)
		push_error("Use a pre-muted profile under the project's .runtime directory and Dummy audio.")
		quit(2)
		return
	root.size = Vector2i(640, 360)
	root.content_scale_size = Vector2i(640, 360)
	await check_choices()
	await check_settings()
	check_maintenance()
	check(finished_sections == 3, "All three regression sections reached their final check")
	preload("res://scripts/audio/sfx_manager.gd").stop_event(&"confirm")
	await create_timer(0.3).timeout
	print("PRESENTATION OPTIONS checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func check_choices() -> void:
	var story := STORY.new()
	root.add_child(story)
	story.choice_selected.connect(func(_id: StringName, index: int, _choice: Dictionary): picks.append(index))
	var branches := {&"start": {"text": "", "choices": [{"text": "One", "next": "end"}, {"text": "Two", "next": "end"}]},
		&"end": {"text": "End"}}
	story.start_script(branches)
	key(KEY_ENTER)
	check(picks.is_empty(), "Accept stays locked during the slide")
	await create_timer(0.25).timeout
	var first := story._choice_box.get_node("Rows").get_child(0) as Button
	check(story.has_pending_choices() and first.text == "1  One", "Numbered compact layout is visible")
	check(is_equal_approx(first.get_global_rect().end.x, 624.0), "Compact right inset remains 16")
	key(KEY_ESCAPE)
	check(story.has_pending_choices(), "Escape does not select a story branch")
	pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_A)
	check(picks == [1] and story.current_line_id() == &"end", "Gamepad commits the highlighted branch")
	story.set_letterbox(true, 0.0)
	story.start_script(branches)
	await create_timer(0.25).timeout
	var second := story._choice_box.get_node("Rows").get_child(1) as Button
	check(is_equal_approx(second.get_global_rect().end.y, 280.0), "Framed options sit eight pixels above the matte")
	var point := first.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = point
	click.global_position = point
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)
	check(picks == [1, 0], "Mouse chooses one reused row exactly once")
	story.start_script(branches)
	key(KEY_KP_2)
	check(picks == [1, 0, 1], "Keypad shortcut works during entry")
	story.start_script(branches)
	story.stop_sequence()
	await create_timer(0.25).timeout
	check(not story.has_pending_choices() and not story._choice_box.visible, "Stopped sequence cannot reopen stale rows")
	branches[&"start"].choices[0].enabled = false
	branches[&"start"].default_choice = 0
	story.start_script(branches)
	await create_timer(0.25).timeout
	key(KEY_1)
	check(story.has_pending_choices() and story._choice_box.selected_index() == 1, "Disabled rows preserve authored indices and cannot be picked by shortcut")
	key(KEY_ENTER)
	check(picks == [1, 0, 1, 1], "Accept chooses the enabled fallback")
	story.free()
	finished_sections += 1


func check_settings() -> void:
	var manager := root.get_node("SettingsManager")
	var main := (load("res://scenes/app/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var menu: Control = main.current_screen
	check(menu != null and menu.scene_file_path == "res://scenes/ui/main_menu.tscn", "Formal Main starts its normal menu")
	for display in menu.wall_view._actionable_displays():
		pad(JOY_BUTTON_DPAD_DOWN)
		if menu.wall_view.hovered != null and menu.wall_view.hovered.action_id == &"settings":
			break
	check(menu.wall_view.hovered != null and menu.wall_view.hovered.action_id == &"settings", "Gamepad moves focus to the Settings television")
	await create_timer(0.5).timeout
	pad(JOY_BUTTON_A)
	check(menu.settings_television.is_open() and menu.settings_television.settings_open, "Main menu opens its real settings television")
	var panel: UnifiedSettingsPanel = menu.settings_television.settings_panel
	check(panel.volume_sliders.size() == 3 and panel.cycle_options.size() == 2, "Shared catalog populates desktop controls")
	for key_name: StringName in SETTINGS.OPTIONS:
		var control: Control = panel._controls[key_name]
		check(control.get_parent().get_node("Desc").text == SETTINGS.OPTIONS[key_name].label, "Desktop title %s" % key_name)
	panel.ceiling_lights_desc.pressed.emit()
	check(manager.get_setting(&"show_ceiling_lights") == true, "Desktop checkbox writes the shared game setting")
	panel.assistance_button.pressed.emit()
	await create_timer(0.2).timeout
	check(panel.assistance_options.visible and panel.row_select.get_selectable_options().size() == 4, "Assistance page exposes three focusable rows and Back")
	pad(JOY_BUTTON_B)
	check(not menu.settings_television.is_open(), "Gamepad Cancel closes main-menu settings")
	var pause: CanvasLayer = main.pause_menu
	pause.open_pause()
	pause._open_settings()
	check(pause.settings_open and pause.settings_panel.ceiling_lights_check.button_pressed, "Pause reads the same saved checkbox")
	pause.handle_escape()
	check(pause.is_open() and not pause.settings_open, "Escape from pause settings returns to pause")
	pause.close_pause()
	main.free()

	for phone_script: Script in PHONES:
		var phone: Control = phone_script.new()
		root.add_child(phone)
		phone._push_page(&"graphics")
		var rows: Array = phone._rows()
		check(rows.size() == 3 and rows[2][0] == &"show_ceiling_lights", "Phone skin receives the same graphic rows")
		manager.set_setting(&"shadow_quality", "high")
		phone.navigate(&"right")
		check(manager.get_shadow_quality() == "high", "Phone shadow quality stops at its upper boundary")
		phone.navigate(&"down")
		manager.set_setting(&"antialiasing", "msaa_4x")
		phone.navigate(&"right")
		check(manager.get_antialiasing() == "scene", "Phone antialiasing wraps through all available values")
		phone.navigate(&"down")
		var previous: bool = manager.get_setting(&"show_ceiling_lights")
		phone.navigate(&"confirm")
		check(manager.get_setting(&"show_ceiling_lights") != previous, "Phone confirm toggles the setting without losing focus")
		phone.navigate(&"back")
		check(phone._page == &"home", "Phone returns to its previous page")
		phone.free()
	var legacy := ConfigFile.new()
	legacy.set_value("audio", "master_volume", 0)
	legacy.set_value("audio", "music_volume", 37)
	legacy.set_value("graphics", "pixelation_enabled", true)
	legacy.set_value("graphics", "antialiasing", "obsolete")
	legacy.set_value("graphics", "show_ceiling_lights", "bad")
	var path := "user://catalog_legacy_check.cfg"
	check(legacy.save(path) == OK, "Write isolated older config")
	manager._load_settings(path)
	if manager.get_volume(&"master_volume") != 0 or not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0, true)
		push_error("Private test volume changed on reload")
		quit(2)
		return
	check(manager.get_volume(&"music_volume") == 37 and manager.get_antialiasing() == "scene", "Saved volumes survive and invalid AA falls back")
	check(not manager.get_setting(&"show_ceiling_lights") and manager.get_setting(&"auto_vault_enabled"), "Missing and malformed flags retain their established defaults")
	var rewritten := ConfigFile.new()
	rewritten.load(path)
	check(not rewritten.has_section_key("graphics", "pixelation_enabled"), "Retired graphics keys stay retired")
	finished_sections += 1


func check_maintenance() -> void:
	var stats := UpgradeStats.new()
	var choices := BUILDS.choices_for(stats)
	check(choices.size() == 3 and choices[2][1].ends_with("+8 → +72"), "Build preview uses the amount that will be applied")
	check(BUILDS.apply(stats, choices[2][0]) and is_equal_approx(stats.acquired_range_pixels, 72.0), "Old range save id applies the advertised amount")
	check(not BUILDS.apply(stats, "retired"), "Unknown build id cannot apply an upgrade")
	var panel := CHAPTER_PANEL.new()
	root.add_child(panel)
	panel.offer("Localized terminal", "", choices, CHAPTER_PANEL.OfferStyle.MAINTENANCE)
	check((panel.choices.get_child(0) as Button).icon != null, "Maintenance appearance is independent of translated title")
	panel.offer("MAINT in ordinary text", "", [["close", "Continue"]])
	var first := panel.choices.get_child(0) as Button
	check(first.icon == null and first.has_focus() and panel.choices.get_child_count() == 1, "Normal prompt restores focus and removes old rows immediately")
	panel.free()
	stats.free()
	finished_sections += 1
