extends SceneTree
## The West Inspection Area's filmic tonemapper changes old fire marker values.
const CHAPTER := preload("res://scripts/levels/chapter_01/chapter_world.gd")
const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const BURNING := preload("res://scripts/dream/burning_effects.gd")
var output := "res://.runtime/elemental_fire_color"


func _initialize() -> void:
	run.call_deferred()


func count_fire_colours(image: Image, region: Rect2i) -> Vector2i:
	var counts := Vector2i.ZERO
	var measured := region.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	for y in range(measured.position.y, measured.end.y):
		for x in range(measured.position.x, measured.end.x):
			var pixel := image.get_pixel(x, y)
			if pixel.r <= 0.73:
				continue
			if pixel.g > 0.25 and pixel.g - pixel.b > 0.10 and pixel.r - pixel.b > 0.21:
				counts.x += 1
			if pixel.b > 0.22 and pixel.b - pixel.g > 0.10 and pixel.r - pixel.g > 0.37:
				counts.y += 1
	return counts


func run() -> void:
	await process_frame
	var settings := root.get_node("SettingsManager")
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus" \
		or not AudioServer.is_bus_mute(0) or settings.get_volume(&"master_volume") != 0:
		AudioServer.set_bus_mute(0, true)
		quit(2)
		return
	create_timer(90.0, true, false, true).timeout.connect(func() -> void: quit(2))
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--artifact-dir="):
			output = argument.trim_prefix("--artifact-dir=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	settings.suppress_music(root)
	root.get_node("DreamTimeController").set_slow_time_enabled(false)
	root.size = Vector2i(1280, 720)
	set_meta(CHAPTER.RETRY_KEY, {"checkpoint": CHAPTER.Save.CALIBRATED})
	if change_scene_to_file("res://scenes/levels/chapter_01/Chapter1.tscn") != OK:
		quit(3)
		return
	await scene_changed
	var display = current_scene.presentation
	while is_instance_valid(display.entry_loading):
		await RenderingServer.frame_post_draw
	var world: Node3D = display.world
	if world.blockout.visit != PLAN.Visit.WEST or not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0, true)
		quit(3)
		return
	world.enemy_root.process_mode = Node.PROCESS_MODE_DISABLED
	world._place_feet(Vector2(-30.4, -14.2)) # West inspection crosswalk
	world.player.set_meta(&"aim_direction_override", Vector2.RIGHT)
	world.player.invulnerability_left = 20.0
	for frame in 55:
		await RenderingServer.frame_post_draw
	world.player.set_physics_process(false)
	world.set_process(false)
	world.set_physics_process(false)
	var controller := BURNING.install(world)
	controller.set_physics_process(false)
	var effects: Node3D = controller.effects
	effects.set_process(false)
	effects.clear()
	effects.rng.seed = 742061
	var fire_bank: MultiMesh = effects.banks[0]
	var camera: Camera3D = world.camera_3d
	var view: Viewport = display.world_viewport
	var point: Vector3 = controller.visual_position(world.player)
	var center := Vector2i(camera.unproject_position(point))
	if not camera.is_current() or not view.get_visible_rect().has_point(Vector2(center)) or not controller.ignite(world.player):
		quit(3)
		return
	var region := Rect2i(center - Vector2i(100, 136), Vector2i(200, 174))
	# The last completed frame was drawn before ignition and provides the baseline.
	var baseline := count_fire_colours(view.get_texture().get_image(), region)
	var valid := true
	for phase in 3:
		for frame in 13:
			effects.step(1.0 / 60.0)
		# Let the 3D SubViewport and root finish composing the uploaded particles.
		for frame in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var colours := count_fire_colours(view.get_texture().get_image(), region) - baseline
		var saved := root.get_texture().get_image().save_png(output.path_join("west_burning_%d.png" % phase)) == OK
		var passed := saved and fire_bank.visible_instance_count > 0 and colours.x > 150 and colours.y <= 8
		print("FIRE_COLOR phase=", phase, " warm=", colours.x, " pink=", colours.y, " pass=", passed)
		valid = valid and passed
	print("FIRE_COLOR_RESULT pid=", OS.get_process_id(), " renderer=", RenderingServer.get_current_rendering_method(),
		" driver=", AudioServer.get_driver_name(), " pass=", valid)
	quit(0 if valid else 1)
