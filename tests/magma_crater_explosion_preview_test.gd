extends SceneTree

const PREVIEW_SCENE := preload("res://scenes/preview/magma_crater_explosion_preview.tscn")

var output := "res://.runtime/v4_multifloor_run/renders"
var checks: Array[Dictionary] = []
var native := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--artifact-dir="):
			output = arg.trim_prefix("--artifact-dir=")
	call_deferred("run")


func check(ok: bool, desc: String) -> void:
	checks.append({"pass": ok, "description": desc})
	print("PASS " if ok else "FAIL ", desc)


func frames(count: int = 3) -> void:
	for _i in count:
		await process_frame


func snapshot(name: String) -> void:
	if not native:
		return
	await frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(name + ".png"))


func run() -> void:
	var master := AudioServer.get_bus_index(&"Master")
	if master < 0 or not AudioServer.is_bus_mute(master):
		if master >= 0:
			AudioServer.set_bus_mute(master, true)
		push_error("Private mute check failed; aborting.")
		quit(1)
		return

	native = DisplayServer.get_name() != "headless"
	if native:
		preload("res://tests/support/background_gpu.gd").start(self)
	DirAccess.make_dir_recursive_absolute(output)
	create_timer(180.0, true, false, true).timeout.connect(func():
		push_error("Stylized explosion multi-floor preview test timed out.")
		quit(2)
	)

	var preview: Control = PREVIEW_SCENE.instantiate()
	root.add_child(preview)
	var deadline := Time.get_ticks_msec() + 60000
	while not preview.ready_to_burst and Time.get_ticks_msec() < deadline:
		await process_frame

	check(preview.ready_to_burst, "Preview prepares LabWorld and multi-floor camera")
	if not preview.ready_to_burst:
		quit(1)
		return

	var fx: Node3D = preview.effect
	check(is_instance_valid(fx), "Stylized explosion node exists under floor_root")
	check(fx.get_node_or_null("BroadRaggedShock") == null, "Hemisphere shock dome remains removed")
	check(fx.get_node_or_null("VisualDebris") == null, "Dirty floor debris cubes remain removed")
	check(fx._smoke.multimesh.mesh is QuadMesh, "Smoke renders as soft billboard quads instead of 3D spheres")
	check(is_instance_valid(fx.get_node_or_null("CrackFlameWisps")), "Perimeter crack flame wisps layer exists")
	check(fx.TOTAL_DURATION <= 1.15, "Blast duration stays compact and synced (<= 1.15s)")
	check(preview.get_floor_surface_count() == 4, "Preview provides 4 distinct real game floor surfaces")

	# 1. Verify random variation across consecutive triggers of the same variant.
	var s_a: Dictionary = preview.trigger_variant(0, 1001)
	var s_b: Dictionary = preview.trigger_variant(0, 2002)
	check(not is_equal_approx(float(s_a.seed_angle), float(s_b.seed_angle)), "Consecutive blasts randomize Voronoi rotation")
	check(not is_equal_approx(float(s_a.slab_seed), float(s_b.slab_seed)), "Consecutive blasts randomize Voronoi slab seed")
	check(Vector3(s_a.main_plume_velocity) != Vector3(s_b.main_plume_velocity), "Consecutive blasts vary plume trajectory velocity")

	# 2. Multi-floor showcase across all 4 floor materials (side close-up + topdown).
	preview.set_side_view(true)
	for f in preview.get_floor_surface_count():
		preview.set_floor_surface(f)
		preview.trigger_variant(0, 5101)
		fx.set_process(false)
		preview._update_title()

		fx.set_age(0.24)
		await snapshot("floor%d_01_peak_0240ms" % f)

		fx.set_age(0.52)
		await snapshot("floor%d_02_fade_0520ms" % f)

		fx.set_age(0.88)
		if f == 0:
			check(not fx._cracks.visible and not fx._flames.visible, "Ground cracks disappear cleanly together with extinguishing flames")
		await snapshot("floor%d_03_gone_0880ms" % f)

	preview.set_side_view(false)
	for f in preview.get_floor_surface_count():
		preview.set_floor_surface(f)
		preview.trigger_variant(0, 5101)
		fx.set_process(false)
		preview._update_title()
		fx.set_age(0.24)
		await snapshot("floor%d_topdown_0240ms" % f)
		if f == 0:
			fx.set_age(0.52)
			await snapshot("floor0_topdown_0520ms")
			fx.set_age(0.88)
			await snapshot("floor0_topdown_0880ms")

	# 3. Capture all 4 variants across 5 keyframes on default dark office floor.
	preview.set_floor_surface(0)
	preview.set_side_view(true)
	var seeds := [5101, 5202, 5303, 5404]
	var summaries: Array[Dictionary] = []

	for v in 4:
		var info: Dictionary = preview.trigger_variant(v, seeds[v])
		summaries.append(info)
		fx.set_process(false)
		preview._update_title()

		fx.set_age(0.035)
		await snapshot("v%d_01_starflash_0035ms" % v)

		fx.set_age(0.11)
		await snapshot("v%d_02_peakpuffs_0110ms" % v)

		fx.set_age(0.24)
		await snapshot("v%d_03_plumevoronoi_0240ms" % v)

		fx.set_age(0.52)
		await snapshot("v%d_04_translucentveil_0520ms" % v)

		fx.set_age(0.88)
		await snapshot("v%d_05_gone_0880ms" % v)

	check(Vector2(summaries[1].radial_bias).length() > 0.5, "Directional variant applies strong lateral crater and plume bias")
	check(float(summaries[2].cell_scale) < float(summaries[0].cell_scale), "Heavy core variant cuts larger Voronoi stone blocks")
	check(int(summaries[3].active_sparks) > int(summaries[0].active_sparks), "Starburst shatter variant emits denser radial needle spikes")

	# 4. Verify live playback advances and cleans up cleanly.
	preview.trigger_variant(2, 7777)
	check(fx.playing and fx.visible, "Trigger starts visible live playback")
	await create_timer(0.18, true, false, true).timeout
	check(fx.age > 0.08, "Live explosion clock advances over frames")
	fx.stop()
	check(not fx.playing and not fx.visible, "Stopping burst hides meshes cleanly")

	var fx_id := fx.get_instance_id()
	preview.queue_free()
	await frames(10)
	check(not is_instance_id_valid(fx_id), "Leaving preview frees explosion node cleanly")

	var failed := checks.filter(func(c): return not c.pass).size()
	var result := {
		"pid": OS.get_process_id(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"audio": AudioServer.get_driver_name(),
		"native": native,
		"checks": checks,
		"failed": failed,
	}
	var file := FileAccess.open(output.path_join("result.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(result, "\t"))
	print("STYLIZED_MAGMA_EXPLOSION_V4 checks=", checks.size(), " failures=", failed)
	quit(1 if failed > 0 else 0)
