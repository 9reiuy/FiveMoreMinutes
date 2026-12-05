extends SceneTree

const NIVALIS_ADS := preload("res://scripts/levels/chapter_01/air_chase/chase_nivalis_ads.gd")
const OUT_DIR := "C:/Users/Administrator/.gemini/antigravity/brain/69d813d4-6c99-4555-88cb-0b6d359e2cfe/scratch"

var _failed := false


func _fail(msg: String) -> void:
	push_error("TEST FAIL: " + msg)
	printerr("TEST FAIL: " + msg)
	_failed = true


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)


func _initialize() -> void:
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame


func _capture(filename: String) -> Image:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img == null or img.is_empty():
		_fail("Empty viewport capture for " + filename)
		return Image.new()
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var path := OUT_DIR.path_join(filename)
	var err := img.save_png(path)
	_assert(err == OK, "Failed to save screenshot: " + path)
	print("Saved screenshot: %s (%dx%d)" % [filename, img.get_width(), img.get_height()])
	return img


func _check_mat(mat: Material, found: Dictionary) -> void:
	if not (mat is ShaderMaterial):
		return
	var sm := mat as ShaderMaterial
	var sh := sm.shader
	if sh == NIVALIS_ADS.NEON_SHADER:
		var is_ch := bool(sm.get_shader_parameter(&"is_channel_front"))
		var raw_po = sm.get_shader_parameter(&"phase_offset")
		if raw_po == null:
			return
		var ph := snappedf(float(raw_po), 0.01)
		if is_ch:
			found["brand:" + str(ph)] = true
		elif ph >= 0.0 and ph < 50.0:
			found["neon:" + str(ph)] = true
	elif sh == NIVALIS_ADS.BILLBOARD_SHADER:
		found["bb:" + str(sm.get_shader_parameter(&"base_rect"))] = true
	elif sh == NIVALIS_ADS.HOLO_SHADER and not bool(sm.get_shader_parameter(&"is_beam")):
		if bool(sm.get_shader_parameter(&"is_3d_mesh")):
			var h_ph := snappedf(float(sm.get_shader_parameter(&"phase_offset")), 0.01)
			found["holo:" + str(h_ph)] = true


func _collect_nivalis_materials(node: Node, found: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		_check_mat(mi.material_override, found)
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				_check_mat(mi.mesh.surface_get_material(s), found)
	elif node is MultiMeshInstance3D:
		var mmi := node as MultiMeshInstance3D
		_check_mat(mmi.material_override, found)
		if mmi.multimesh != null and mmi.multimesh.mesh != null:
			var m := mmi.multimesh.mesh
			for s in m.get_surface_count():
				_check_mat(m.surface_get_material(s), found)
	for child in node.get_children():
		_collect_nivalis_materials(child, found)


func _run() -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, true)

	# 1. Verify catalog counts (>= 30 required, we have 36)
	var counts := NIVALIS_ADS.catalog_count()
	print("Catalog counts: ", counts)
	_assert(counts.total == 36 and counts.total >= 30, "Expected 36 total items")
	_assert(counts.neon == 14, "Expected 14 neon signs")
	_assert(counts.billboards == 12, "Expected 12 billboards")
	_assert(counts.holo_brand == 10, "Expected 10 brand/hologram items")
	_assert(counts.holograms == 4, "Expected 4 holograms")
	_assert(counts.brands == 6, "Expected 6 3D extruded channel brands")

	# 2. Gallery 3D Forward+ Scene check + captures
	var gal_scene := load("res://scenes/preview/chapter18_billboard_gallery.tscn") as PackedScene
	_assert(gal_scene != null, "Gallery scene loads cleanly")
	var gal := gal_scene.instantiate()
	root.add_child(gal)
	await _wait_frames(5)
	_assert(gal._item_pos.size() == 36, "Gallery should instantiate all 36 3D items")

	var gal_found := {}
	_collect_nivalis_materials(gal, gal_found)
	print("Gallery active unique Nivalis surfaces: %d" % gal_found.size())
	_assert(gal_found.size() == 36, "All 36 unique Nivalis assets present in gallery (got %d)" % gal_found.size())

	var ps_cache: Dictionary = gal.get_node("World").get_meta(&"_ps_cache", {})
	var holo_meshes: Dictionary = ps_cache.get("holo_meshes", {})
	for hi in NIVALIS_ADS.HOLOGRAM_ITEMS.size():
		var hmesh: Mesh = holo_meshes.get(hi)
		_assert(hmesh != null and hmesh.get_surface_count() > 0, "Holo_%d sculpted mesh loaded" % hi)
		var arrs := hmesh.surface_get_arrays(0)
		var v_cnt: int = (arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		print("Giant CC0 holo_%d vertex count: %d" % [hi + 1, v_cnt])
		_assert(v_cnt >= 1500, "Holo_%d must be high-detail CC0 sculpt (verts=%d)" % [hi + 1, v_cnt])

	gal.set_view(0)
	await _wait_frames(3)
	await _capture("v6_gallery_overview.png")

	gal.set_view(1)
	await _wait_frames(3)
	await _capture("v6_gallery_neon_14.png")

	gal.set_view(2)
	await _wait_frames(3)
	var img_bb0 := await _capture("v6_gallery_billboards_t0.png")
	await create_timer(0.55).timeout
	await _wait_frames(2)
	var img_bb1 := await _capture("v6_gallery_billboards_t1.png")
	await create_timer(0.75).timeout
	await _wait_frames(2)
	var img_bb2 := await _capture("v6_gallery_billboards_t2.png")
	await create_timer(1.10).timeout
	await _wait_frames(2)
	await _capture("v6_gallery_billboards_t3.png")
	_assert(img_bb0.get_data() != img_bb1.get_data(), "PPT transition frames t0 -> t1 must visibly animate")
	_assert(img_bb1.get_data() != img_bb2.get_data(), "PPT transition frames t1 -> t2 must visibly continue animating")

	gal.set_view(3)
	await _wait_frames(3)
	await _capture("v6_gallery_holo_brands.png")

	gal.set_view(4)
	await _wait_frames(3)
	await _capture("v6_kabukicho_street_mix.png")

	# Close-up angled captures of all 4 Giant CC0 3D volumetric hologram projections (indices 26..29)
	gal.focus_item(26, true)
	await _wait_frames(3)
	await _capture("v6_closeup_h01_koi.png")

	gal.focus_item(27, true)
	await _wait_frames(3)
	await _capture("v6_closeup_h02_whale.png")

	gal.focus_item(28, true)
	await _wait_frames(3)
	await _capture("v6_closeup_h03_oracle.png")

	gal.focus_item(29, true)
	await _wait_frames(3)
	await _capture("v6_closeup_h04_venus.png")

	gal.queue_free()
	await _wait_frames(2)

	# 3. Verify Chapter 1-8 Air Chase (district_study = false)
	var chase_scene := load("res://scenes/levels/chapter_01/Chapter18AirChase.tscn") as PackedScene
	_assert(chase_scene != null, "Chapter18AirChase scene loads cleanly")
	var chase := chase_scene.instantiate()
	root.add_child(chase)
	chase.set_physics_process(false)
	await _wait_frames(4)
	var chase_found := {}
	_collect_nivalis_materials(chase, chase_found)
	print("Chapter18AirChase unique Nivalis assets placed: %d" % chase_found.size())
	_assert(chase_found.size() >= 30, "Chapter18AirChase should use >= 30 unique Nivalis assets (got %d)" % chase_found.size())

	for d: float in [18.0, 88.0]:
		chase.run.distance = d
		chase._present(0.0)
		chase.taxi.reset_physics_interpolation()
		chase.camera.reset_physics_interpolation()
		await _wait_frames(4)
		await _capture("v6_air_chase_%dm.png" % int(d))

	chase.queue_free()
	await _wait_frames(2)

	# 4. Verify Chapter 1-8 District Study (district_study = true)
	var study_scene := load("res://scenes/preview/chapter18_district_study.tscn") as PackedScene
	_assert(study_scene != null, "chapter18_district_study scene loads cleanly")
	var study := study_scene.instantiate()
	root.add_child(study)
	study.set_physics_process(false)
	await _wait_frames(4)
	var study_found := {}
	_collect_nivalis_materials(study, study_found)
	print("Chapter18DistrictStudy unique Nivalis assets placed: %d" % study_found.size())
	_assert(study_found.size() >= 36, "DistrictStudy should mount all 36 unique Nivalis assets (got %d)" % study_found.size())

	for d: float in [20.0, 92.0]:
		study.run.distance = d
		study._present(0.0)
		study.taxi.reset_physics_interpolation()
		study.camera.reset_physics_interpolation()
		await _wait_frames(4)
		await _capture("v6_district_study_%dm.png" % int(d))

	study.queue_free()
	await _wait_frames(2)

	if _failed:
		print("VERIFICATION FAILED")
		quit(1)
	else:
		print("ALL CHECKS PASSED (36/36 Procedural 3D & Stylized assets verified across Gallery, AirChase, DistrictStudy)")
		quit(0)
