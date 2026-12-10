extends SceneTree
## Exercises the official Main and records the camera at the three new handoffs.
## Existing debug placement skips walking to the range; the pistol itself still fires.
const MAIN := "res://scenes/app/main.tscn"
const SPLASH := preload("res://scripts/ui/chapter_percent_splash.gd")
const INTRO := preload("res://scripts/story/intro_operating_room.gd")
const BOOT_NAME := &"PrologueBiosBoot"
const PHOSPHOR := preload("res://shaders/ui/ohi_terminal_phosphor.gdshader")
const GLASS := preload("res://shaders/ui/ohi_loading_glass.gdshader")
const PERCENT_SHADER := preload("res://shaders/transitions/chapter_percent.gdshader")
const ACQUISITION_DRAWABLES := [^"Feed/Raster", ^"Feed/Phosphor", ^"Root", ^"Root/Glass"]
const REI := preload("res://scripts/data/player_character_atlas.gd")
const READING := preload("res://tests/support/operating_room_reading.gd")

var main: Node
var out := ""
var checks := 0
var failures := 0
var reached_end := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--artifact-dir="):
			out = arg.trim_prefix("--artifact-dir=").replace("\\", "/").simplify_path()
	if out.is_empty() or not OS.get_user_data_dir().replace("\\", "/").simplify_path().begins_with(out + "/"):
		printerr("This test needs its own profile below --artifact-dir.")
		quit(2)
		return
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
	print("PASS " if ok else "FAIL ", label)
	return ok

func until(predicate: Callable, label: String, seconds := 20.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return check(predicate.call(), label)

func capture(name_: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		check(image != null and not image.is_empty() and image.save_png(out.path_join(name_ + ".png")) == OK, name_)

func run() -> void:
	var config := ConfigFile.new()
	if config.load("user://game_settings.cfg") != OK or config.get_value("audio", "master_volume", -1) != 0 or root.get_node("SettingsManager").get_volume(&"master_volume") != 0 or not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0, true)
		printerr("Private test audio settings failed verification.")
		quit(2)
		return
	preload("res://tests/support/background_gpu.gd").start(self)
	print("STORY_ROUTE pid=", OS.get_process_id(), " renderer=", RenderingServer.get_current_rendering_method(), " driver=", AudioServer.get_driver_name())
	main = load(MAIN).instantiate()
	root.add_child(main)
	current_scene = main
	if "--hangar" in OS.get_cmdline_user_args():
		await check_hangar()
	else:
		await check_opening_and_reversal()
	check(reached_end, "All requested handoffs were exercised")
	print("STORY_ROUTE checks=", checks, " failures=", failures)
	main.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)

func wait_for_read_line(room: INTRO, id: StringName) -> bool:
	return await until(func(): return main.current_screen == room and room.dialogue.active_line == id and room.dialogue.is_line_complete(), "Fully revealed line waiting for click: " + str(id))

func draws_with(control: CanvasItem, shader: Shader) -> bool:
	if not is_instance_valid(control) or not control.is_visible_in_tree():
		return false
	var material := control.material as ShaderMaterial
	return material != null and material.shader == shader

func uses_terminal_display(display: Node, page: CanvasItem) -> bool:
	if display == null or page == null:
		return false
	var feed := display.get_node_or_null("Feed") as SubViewport
	var phosphor := display.get_node_or_null("Feed/Phosphor") as ColorRect
	var glass := display.get_node_or_null("Root/Glass") as TextureRect
	if feed == null or not draws_with(phosphor, PHOSPHOR) or not draws_with(glass, GLASS):
		return false
	var output := glass.texture as ViewportTexture
	return page.get_viewport() == feed and phosphor.z_index > page.z_index \
		and output != null and display.get_node_or_null(output.viewport_path) == feed

func shows_percent(surface: ColorRect, splash: SPLASH, value: int) -> bool:
	if not draws_with(surface, PERCENT_SHADER):
		return false
	var material := surface.material as ShaderMaterial
	var progress := float(value) / 100.0
	return material.get_shader_parameter(&"value") == value \
		and material.get_shader_parameter(&"atlas") == SPLASH.Glyphs.get_atlas() \
		and material.get_shader_parameter(&"ink_top") == splash.highlight_palette.sample(progress) \
		and material.get_shader_parameter(&"ink_bottom") == splash.shadow_palette.sample(progress)

func check_percentage_palette(splash: SPLASH) -> bool:
	for ramp: Gradient in [splash.highlight_palette, splash.shadow_palette]:
		for value in range(4):
			if ramp.sample(value / 100.0).s > 0.07:
				return check(false, "Opening ink stays neutral at %02d%%" % value)
		for value in [10, 15, 20]:
			var blue := ramp.sample(value / 100.0)
			if blue.b < blue.r + 0.04 or blue.g < blue.r or blue.b < blue.g:
				return check(false, "The ink is pale blue at %02d%%" % value)
		for value in [30, 35, 40]:
			var green := ramp.sample(value / 100.0)
			if green.g < maxf(green.r, green.b) + 0.03:
				return check(false, "The ink is green at %02d%%" % value)
		var final_ink := ramp.sample(1.0)
		if final_ink.r < maxf(final_ink.g, final_ink.b) + 0.1 or ramp.interpolation_mode == Gradient.GRADIENT_INTERPOLATE_CONSTANT:
			return check(false, "Later percentages progress through interpolated ink colours into red")
	for value in [0, 1, 3, 15, 35, 65, 95, 100]:
		var position: float = value / 100.0
		if splash.highlight_palette.sample(position).get_luminance() <= splash.shadow_palette.sample(position).get_luminance():
			return check(false, "The ink retains a highlight and a shadow at %02d%%" % value)
	return check(true, "Both percentage ink ramps run from neutral through blue and green to red, with highlights throughout")

func only_signal_drawn(boot: Node) -> bool:
	if boot.find_child("Clock", true, false) != null:
		return false
	var feed := boot.get_node("Feed")
	for item: CanvasItem in boot.find_children("*", "CanvasItem", true, false):
		if not item.is_visible_in_tree():
			continue
		if item is Label or item is RichTextLabel:
			return false
		# Internal source textures can supply chopped picture fragments to the raster.
		if item.get_viewport() in [feed, boot.get_viewport()] and boot.get_path_to(item) not in ACQUISITION_DRAWABLES:
			return false
	return true

func opening_ink(frame: Image) -> Dictionary:
	var ink: Array[int] = [0, 0, 0]
	if frame == null or frame.is_empty():
		return {"counts": ink, "height": 0.0}
	var sample := frame.duplicate() as Image
	# Nearest retains the actual colour of fine strokes beside their split RGB edges.
	sample.resize(320, 180, Image.INTERPOLATE_NEAREST)
	var columns := PackedInt32Array()
	columns.resize(sample.get_width())
	var left := sample.get_width()
	var right := -1
	var top := sample.get_height()
	var bottom := -1
	for y in range(sample.get_height()):
		for x in range(sample.get_width()):
			var pixel := sample.get_pixel(x, y)
			if pixel.v >= 0.25:
				top = mini(top, y)
				bottom = maxi(bottom, y)
			if pixel.get_luminance() >= 0.42 and pixel.s <= 0.12:
				columns[x] += 1
				left = mini(left, x)
				right = maxi(right, x)
	for x in range(left, right + 1):
		var third := floori(3.0 * (x - left) / (right + 1 - left))
		ink[third] += columns[x]
	return {"counts": ink, "height": maxf(0.0, float(bottom + 1 - top) / sample.get_height())}

func capture_lock_frames(frames: Array[Dictionary]) -> void:
	# A render submitted before the signal can still have a pending post-draw callback.
	for i in 3:
		await RenderingServer.frame_pre_draw
		await RenderingServer.frame_post_draw
		var surface := root.get_texture().get_image()
		var feed := main.current_screen.get_node_or_null("Feed") as SubViewport
		var source := feed.get_texture().get_image() if feed != null else null
		frames.append({"surface": surface, "feed": source, "draw": Engine.get_frames_drawn()})

func check_first_lock_pixels(frames: Array[Dictionary]) -> bool:
	if not check(frames.size() == 3, "Observed the first draw after signal lock and two following draws"): return false
	var heights: Array[float] = []
	for i in frames.size():
		var frame := frames[i]
		var stem := "00-first-locked-01" if i == 0 else "00-lock-follow-%d" % i
		var screen: Image = frame.surface
		var feed: Image = frame.feed
		if not check(screen != null and feed != null and screen.save_png(out.path_join(stem + ".png")) == OK
			and feed.save_png(out.path_join(stem + "-feed.png")) == OK, "Recorded lock draw %d and its source viewport" % (i + 1)): return false
		var ink := opening_ink(screen)
		heights.append(ink.height)
		print("LOCK_DRAW ", frame.draw, " screen=", ink, " feed=", opening_ink(feed))
		if not check(ink.counts.min() >= 12 and ink.height >= 0.48 and ink.height <= 0.57,
			"Locked 01%% has neutral stroke centres at about half screen height on draw %d" % (i + 1)): return false
	return check(heights.max() - heights.min() <= 0.02, "The phosphor settles without enlarging the 01% glyphs")

func check_settled_opening(splash: SPLASH, value: int, name_: String) -> bool:
	if DisplayServer.get_name() == "headless": return true
	await RenderingServer.frame_pre_draw
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if not check(splash.displayed_value == value and frame != null and frame.save_png(out.path_join(name_ + ".png")) == OK,
		"Recorded the visible %02d%% frame" % value): return false
	var ink := opening_ink(frame)
	return check(ink.counts.min() >= 12 and ink.height >= 0.48 and ink.height <= 0.57,
		"Settled %02d%% retains neutral stroke centres at about half screen height (%s)" % [value, ink])

func check_terminal_type(atlas: Texture2D) -> bool:
	if DisplayServer.get_name() == "headless": return true
	var image := atlas.get_image()
	if not check(image != null and not image.is_empty(), "The percent material supplies its rendered glyph atlas"): return false
	var width: int = SPLASH.Glyphs.GRID.x * SPLASH.Glyphs.CELL.x
	var cell_height: int = SPLASH.Glyphs.CELL.y
	var occupied := 0
	for y in range(0, image.get_height(), cell_height):
		var row := image.get_region(Rect2i(0, y, width, mini(cell_height, image.get_height() - y)))
		if row.get_used_rect().has_area():
			occupied += 1
	return check(occupied >= 22 and occupied <= 26, "The rendered zero contains %d printed rows of terminal marks" % occupied)

func record_reversal_front(splash: SPLASH, exposure: Array[Dictionary]) -> void:
	# Arm before the pistol shot. Disposing of the tutorial can take several physics ticks.
	var began := Time.get_ticks_usec()
	var torn_draws := 0
	while main.current_screen == splash and torn_draws < 2:
		await RenderingServer.frame_pre_draw
		await RenderingServer.frame_post_draw
		if not is_instance_valid(splash) or main.current_screen != splash: return
		var surface := splash.get_node_or_null("Feed/Screen") as ColorRect
		if surface == null: return
		var fracture := float((surface.material as ShaderMaterial).get_shader_parameter(&"fracture"))
		exposure.append({"ms": (Time.get_ticks_usec() - began) / 1000.0, "fracture": fracture, "image": root.get_texture().get_image()})
		if fracture >= 0.0: torn_draws += 1

func check_reversal_front(exposure: Array[Dictionary]) -> bool:
	var first_ms := -1.0
	var torn_ms := -1.0
	for draw in exposure:
		if draw.fracture >= 0.0 and torn_ms < 0.0: torn_ms = draw.ms
		if first_ms >= 0.0: continue
		var ink := opening_ink(draw.image)
		if ink.counts.min() >= 12 and ink.height >= 0.48 and ink.height <= 0.57:
			if not check(draw.image.save_png(out.path_join("04-intact.png")) == OK, "Recorded a readable neutral 04% before the tear"): return false
			first_ms = draw.ms
	print("REVERSAL_FRONT sampled=", exposure.size(), " first_visible_ms=", first_ms, " tear_ms=", torn_ms)
	return check(first_ms >= 0.0 and torn_ms > first_ms, "The player sees a complete 04% before its red and blue strokes separate")

func check_signal_lock(boot: Node) -> bool:
	var raster := boot.get_node_or_null("Feed/Raster") as ColorRect
	if not check(raster != null and raster.is_visible_in_tree() and raster.material is ShaderMaterial
		and uses_terminal_display(boot, raster), "The acquisition raster feeds the game's phosphor and curved glass"): return false
	var signal_material := raster.material as ShaderMaterial
	var lock_time: Array[float] = []
	var lock_frames: Array[Dictionary] = []
	boot.finished.connect(func():
		lock_time.append(float(boot.get(&"_elapsed")))
		if DisplayServer.get_name() != "headless":
			capture_lock_frames(lock_frames)
	, CONNECT_ONE_SHOT)
	var signal_samples: Array[Vector2] = []
	var peak := 0.0
	var previous_time := -1.0
	var deadline := Time.get_ticks_msec() + 5000
	while main.current_screen == boot and Time.get_ticks_msec() < deadline:
		var elapsed = boot.get(&"_elapsed")
		var level = boot.get(&"signal_level")
		if boot.get(&"phase_name") != &"acquiring" or typeof(elapsed) != TYPE_FLOAT or typeof(level) != TYPE_FLOAT:
			return check(false, "Acquisition exposes its phase, elapsed time and signal level on every frame")
		if not is_finite(elapsed) or elapsed < previous_time or not is_finite(level) or level < 0.0 or not only_signal_drawn(boot):
			return check(false, "Each acquisition frame has a valid signal and only the text-free CRT at %.3f s" % elapsed)
		if elapsed > 0.0 and not is_equal_approx(level, signal_material.get_shader_parameter(&"signal_level")):
			return check(false, "The visible interference follows signal level at %.3f s" % elapsed)
		signal_samples.append(Vector2(elapsed, level))
		previous_time = elapsed
		peak = maxf(peak, level)
		await process_frame
	if not check(lock_time.size() == 1 and lock_time[0] >= 1.45 and lock_time[0] <= 1.65,
		"Text-free acquisition locks after about 1.50 s (observed %s)" % [lock_time]): return false
	var bursts: Array[float] = []
	var active := false
	for sample: Vector2 in signal_samples:
		if active and sample.y <= peak * 0.15:
			active = false
		elif not active and sample.y >= peak * 0.30:
			bursts.append(snappedf(sample.x, 0.001))
			active = true
	if not check(peak > 0.0 and bursts.size() >= 2,
		"Signal breaks into distinct bursts separated by dropout (starts %s)" % [bursts]): return false
	var splash := main.current_screen as SPLASH
	if not check(splash != null and splash.scene_file_path == main.CHAPTER_PERCENT_SPLASH.resource_path
		and splash.displayed_value == 1 and shows_percent(splash.get_node_or_null("Feed/Screen") as ColorRect, splash, 1),
		"At handoff the formal ChapterPercentSplash already displays 01% on its first update"): return false
	if not check_percentage_palette(splash): return false
	if DisplayServer.get_name() != "headless":
		while lock_frames.size() < 3 and Time.get_ticks_msec() < deadline:
			await process_frame
		return check_first_lock_pixels(lock_frames)
	return true

func check_opening_and_reversal() -> void:
	var visited_screens: Array[String] = []
	main.scene_container.child_entered_tree.connect(func(screen: Node): visited_screens.append(screen.scene_file_path))
	main.current_screen.new_game_requested.emit()
	if not check(main.current_screen.name == BOOT_NAME and not main.debug_force_ng_plus, "Fresh menu starts CRT signal acquisition, NG+ off"): return
	var boot_path: String = main.current_screen.scene_file_path
	if not await check_signal_lock(main.current_screen): return
	for val: int in [1, 2, 3]:
		if not await until(func(): return main.current_screen is SPLASH and main.current_screen.displayed_value == val, "Opening shows %02d%% before the first scene" % val): return
		var splash: SPLASH = main.current_screen
		var feed := splash.get_node_or_null("Feed") as SubViewport
		var screen := splash.get_node_or_null("Feed/Screen") as ColorRect
		if not check(feed != null and feed.render_target_update_mode in [SubViewport.UPDATE_WHEN_VISIBLE, SubViewport.UPDATE_WHEN_PARENT_VISIBLE, SubViewport.UPDATE_ALWAYS]
			and shows_percent(screen, splash, val) and uses_terminal_display(splash, screen),
			"Opening %02d%% displays the original colored ASCII through the BIOS phosphor and glass" % val): return
		if val > 1 and not await check_settled_opening(splash, val, "01-two-percent" if val == 2 else "01-three-percent"): return
		if val == 3 and not check_terminal_type((screen.material as ShaderMaterial).get_shader_parameter(&"atlas")): return
	if not await until(func(): return main.current_screen is INTRO and not main.current_screen.reversal, "03% → operating-room opening"): return
	var room: INTRO = main.current_screen
	if not check(visited_screens == [boot_path, main.CHAPTER_PERCENT_SPLASH.resource_path, room.scene_file_path],
		"New game acquires signal, shows ASCII 01–03%, then enters the operating room"): return
	check(room.get_node_or_null("OldTerminal") == null and room.get_node_or_null("Induction/Subtitle") == null, "The camera stage has no terminal prop or subtitle strip")
	check_operating_room_rig(room)
	check_authored_frame(room.patient, 2)
	if not await wait_for_read_line(room, &"or_a1"): return
	if not await until(func(): return main.current_screen == room and room._elapsed > 12.0, "Wait past the former automatic end with no input"): return
	if not check(room.dialogue.active_line == &"or_a1" and room.dialogue.bubble.is_visible_in_tree() and not room.dialogue.bubble.progress_bar_container.visible, "First line stays readable with no countdown"): return
	READING.left_click(root)
	if not check(room.dialogue.active_line == &"or_b1", "Left click selects the next speaker"): return
	READING.left_click(root)
	if not check(room.dialogue.active_line == &"or_b1" and room.dialogue.is_line_complete(), "Click while typing reveals only the current line"): return
	READING.left_click(root)
	if not await wait_for_read_line(room, &"or_mon_1"): return
	await capture("02-operating-room")
	if not check(main.chapter_one.state.stage == "INTRO_OPERATING_ROOM", "Room checkpoint is held until the last click"): return
	READING.left_click(root)
	if not await until(func(): return main._supported_dream_world != null and main._supported_dream_world.is_tutorial_active(), "Final click → formal 0-0"): return
	check(visited_screens.count(main.CHAPTER_PERCENT_SPLASH.resource_path) == 1, "The opening percentage plays once, before dialogue")
	var world: Node3D = main._supported_dream_world
	check(is_instance_valid(world._tutorial_stage.crt_intro) and main._load_current_version_progress().chapter_one.stage == "TUTORIAL", "Original CRT check-in and resumable tutorial checkpoint")
	await capture("03-checkin")
	main.debug_force_ng_plus = true
	var training: Node = world._tutorial_stage
	training.force_skip_to_range_beat(1)
	var glass: MeshInstance3D = training.facility.tv_stations[2].screen_mesh
	world.player.set_meta(&"presentation_pointer_gate", func(): return true)
	world.player.set_meta(&"presentation_pointer_position", func(): return world.camera_3d.unproject_position(glass.global_position))
	if not await until(func(): return training.range_monitor.aim_active, "The range signals that the pistol has a clear line to the glass"): return
	if not InputMap.has_action("attack"):
		InputMap.add_action("attack")
	var exposure: Array[Dictionary] = []
	if DisplayServer.get_name() != "headless":
		main.scene_container.child_entered_tree.connect(func(scene: Node):
			if scene is SPLASH: record_reversal_front(scene, exposure)
		, CONNECT_ONE_SHOT)
	Input.action_press("attack")
	await physics_frame
	await physics_frame
	Input.action_release("attack")
	if not await until(func(): return main.current_screen is SPLASH and main.current_screen.displayed_value == 4, "Real pistol shot → 04%"): return
	var shatter: SPLASH = main.current_screen
	var shatter_screen := shatter.get_node_or_null("Feed/Screen") as ColorRect
	if not check(shows_percent(shatter_screen, shatter, 4) and uses_terminal_display(shatter, shatter_screen),
		"NG+ 04% uses the same CRT as the opening before its screen tears"): return
	await until(func(): return main.current_screen is SPLASH and main.current_screen.is_shattering, "04% → torn digits")
	await capture("04-shatter")
	if DisplayServer.get_name() != "headless" and not await check_awake_cut_frames(shatter_screen.material as ShaderMaterial):
		return
	if DisplayServer.get_name() != "headless" and not check_reversal_front(exposure): return
	if not await until(func(): return main.current_screen is INTRO and main.current_screen.reversal, "Shatter → same room in reversal mode"): return
	if not await until(func(): return main.current_screen is INTRO and main.current_screen._elapsed > 2.2, "Rei rises in the room"): return
	check_authored_frame(main.current_screen.patient, 0)
	await capture("05-awake")
	var awake: INTRO = main.current_screen
	if not await wait_for_read_line(awake, &"or_ng_1"): return
	READING.left_click(root)
	if not await wait_for_read_line(awake, &"or_ng_2"): return
	READING.left_click(root)
	if not await until(func(): return main.chapter_one.state.stage == "CHAPTER4_REVENGE", "Awakening → chapter 4 handoff"): return
	var pending := "已触发二周目反转：直通第四章复仇线（待接入 4-X 场景）"
	check(main.current_screen.detail.text == pending, "Empty destination shows the exact fallback notice")
	var saved: Dictionary = main._load_current_version_progress()
	check(saved.ng_plus_early_awake and YarnScriptRuntime.get_var("$ng_plus_early_awake") and not saved.game_cleared_once, "Awake flag saved and mirrored to Yarn; Inspector preview does not grant a clear")
	main.current_screen.choice_selected.emit("menu")
	main.chapter4_revenge_scene = "res://scenes/levels/operating_room/OperatingRoom.tscn"
	main.current_screen.continue_requested.emit()
	check(main.current_screen.scene_file_path == main.chapter4_revenge_scene, "Continue with a configured destination enters that PackedScene")
	check(main.mark_game_cleared(), "Full-game completion hook saves the account flag")
	main._show_main_menu()
	main.debug_force_ng_plus = false
	main.current_screen.new_game_requested.emit()
	check(main.current_screen.name == BOOT_NAME and main.persistent_day_state.game_cleared_once and not main.persistent_day_state.ng_plus_early_awake and not YarnScriptRuntime.get_var("$ng_plus_early_awake", true), "New playthrough powers on, keeps completion and clears its own awakening")
	main._show_main_menu()
	var before_jump := visited_screens.size()
	main._on_debug_level_jump_requested(0, 0)
	if await until(func(): return main._supported_dream_world != null and not main.transition_running, "Numbered 0-0 jump goes straight to check-in"):
		var jump_screens := visited_screens.slice(before_jump)
		check(main._supported_dream_world.is_tutorial_active() and not jump_screens.has(boot_path)
			and not jump_screens.has(main.CHAPTER_PERCENT_SPLASH.resource_path) and not jump_screens.has(main.OPERATING_ROOM_INTRO.resource_path),
			"Direct 0-0 opens the tutorial without replaying BIOS, ASCII or the operating room")
		check(main._supported_dream_world.game_cleared_once and not main._supported_dream_world.debug_force_ng_plus, "Formal world receives persisted NG+ without the Inspector override")
		reached_end = true

func check_operating_room_rig(room: INTRO) -> void:
	var native := room.room
	var expected := Transform3D(Basis.IDENTITY, native.ENTRY_CAMERA).looking_at(native.ENTRY_FOCUS)
	check(room.shot == native.camera and room.shot.transform.is_equal_approx(expected)
		and room.shot.projection == Camera3D.PROJECTION_PERSPECTIVE and is_equal_approx(room.shot.fov, 42.0),
		"Both takes use the operating room's own entry camera and original framing")
	check(room.spotlight.global_basis.z.is_equal_approx(Vector3.UP), "Chair spotlight points straight down independently of the camera")
	var seat := native.get_node("MedicalEquipment/SurgicalChair/Seat") as Node3D
	var pillow := native.get_node("MedicalEquipment/SurgicalChair/Headrest") as Node3D
	var source := native.get_node("Lighting/OverheadSurgicalBoom/LampOptics/SurgicalDiffuser") as MeshInstance3D
	var cushion := room.shot.unproject_position(seat.global_position)
	var head := room.shot.unproject_position(pillow.global_position)
	check(head.x > cushion.x and head.y < cushion.y and room.shot.unproject_position(source.global_position).y < head.y
		and source.transparency < 1.0 and (source.layers & room.shot.cull_mask) != 0,
		"The lamp is on camera above the chair; its back rises to the right")

func check_authored_frame(patient: Node3D, blink: int) -> void:
	var visible_parts := patient.find_children("*", "GeometryInstance3D", true, false).filter(
		func(part: GeometryInstance3D) -> bool: return part.is_visible_in_tree())
	if not check(visible_parts.size() == 3, "Rei has the original body and both painted legs"):
		return
	var remaining := [REI.upper_region(REI.Facing.DOWN, blink), REI.foot_region(false, true), REI.foot_region(false, false)]
	var pixel_size := 0.0
	for part in visible_parts:
		var sprite := part as Sprite3D
		if not check(sprite != null and sprite.texture == REI.ART and sprite.region_enabled and remaining.has(sprite.region_rect),
			"Visible body part uses its original Rei atlas region"):
			return
		remaining.erase(sprite.region_rect)
		if pixel_size == 0.0:
			pixel_size = sprite.pixel_size
		check(is_equal_approx(pixel_size, sprite.pixel_size) and sprite.global_basis.get_scale().is_equal_approx(Vector3.ONE),
			"Original proportions shared by the body, legs and shoes")

## Inspect rendered frames across the swap. Reading the viewport before post-draw can
## return the previous scene even after Main has installed the operating room.
func check_awake_cut_frames(tear: ShaderMaterial) -> bool:
	var deadline := Time.get_ticks_msec() + 10000
	var frames := 0
	var empty_frames := 0
	var recorded_tear := false
	while Time.get_ticks_msec() < deadline:
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		var sample := frame.duplicate() as Image
		sample.resize(96, 54, Image.INTERPOLATE_BILINEAR)
		frames += 1
		var peak := 0.0
		var chair_pixels := 0
		var red_pixels := 0
		var blue_pixels := 0
		for y in range(5, 49):
			for x in range(7, 89):
				var pixel := sample.get_pixel(x, y)
				peak = maxf(peak, pixel.v)
				if pixel.r > 0.28 and pixel.r > 1.6 * maxf(pixel.g, pixel.b):
					red_pixels += 1
				if pixel.b > 0.28 and pixel.b > 1.5 * maxf(pixel.g, pixel.r):
					blue_pixels += 1
				if x >= 42 and x <= 54 and pixel.v > 0.20 and pixel.s < 0.24:
					chair_pixels += 1
		if peak < 0.08:
			empty_frames += 1
		if not recorded_tear and main.current_screen is SPLASH and float(tear.get_shader_parameter(&"fracture")) >= 0.30 and red_pixels > 4 and blue_pixels > 4:
			recorded_tear = frame.save_png(out.path_join("04-mid-shatter.png")) == OK
		# The chair is neutral under white light; the torn digits are saturated red/blue.
		if main.current_screen is INTRO and main.current_screen.reversal and chair_pixels >= 4:
			if not check(recorded_tear, "The visible 04% tear still separates its red and blue strokes"): return false
			check(frame.save_png(out.path_join("04b-first-awake-frame.png")) == OK, "Recorded first rendered chair after 04%")
			print("AWAKE_CUT sampled=", frames, " blank=", empty_frames, " scene_time=", main.current_screen._elapsed)
			return check(empty_frames == 0, "No empty rendered frame between the torn digits and the illuminated chair")
	return check(false, "The first reversal chair frame is visible")

func check_hangar() -> void:
	# Use the normal scene and its public end signal, with abbreviated dialogue.
	main._on_debug_level_jump_requested(0, 9)
	if not await until(func(): return main.current_screen.scene_file_path.ends_with("/GarageReturn.tscn") and not main.transition_running, "Formal 0-9 loaded"): return
	main.current_screen.story_completed.emit()
	if not await until(func(): return is_instance_valid(main.get_node_or_null("ChapterPercentSplash")) and main.get_node("ChapterPercentSplash").displayed_value == 24, "0-9 completion → 24%", 120.0): return
	var splash: SPLASH = main.get_node("ChapterPercentSplash")
	check(not main.loading_overlay.visible, "The loading terminal stays off during the numbered handoff")
	var screen := splash.get_node_or_null("Feed/Screen") as ColorRect
	for value: int in [24, 25, 26, 27]:
		if not await until(func(): return is_instance_valid(splash) and splash.displayed_value == value, "Hangar handoff reaches %d%%" % value): return
		if not check(shows_percent(screen, splash, value) and uses_terminal_display(splash, screen),
			"The live 0-9 → 1-1 readout sends %d%% through the BIOS phosphor and glass" % value): return
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_pre_draw
			await capture("06-hangar-percent" if value == 27 else "06-hangar-%d" % value)
	if not await until(func(): return not main.transition_running and main._supported_dream_world != null and main._supported_dream_world.scene_file_path.ends_with("/Chapter1World.tscn"), "27% → formal 1-1 hangar"): return
	check(not paused and main.chapter_one.state.stage == "ASCENT", "Hangar input resumes at the entry checkpoint")
	await capture("07-hangar")
	reached_end = true
