extends "res://scripts/ui/flip_phone_shell.gd"
## Violet cat-ear clamshell with a recessed LCD and a separate outer clock.

const SHAPE := preload("res://scripts/ui/preview/no_signal_handset_mesh.gd")
const DIAL_FONT := preload("res://assets/fonts/signage/ChakraPetch-Bold.ttf")
const BODY_FINISH := preload("res://shaders/ui/aqua_phone_body.gdshader")
const LCD_GLASS := preload("res://shaders/ui/aqua_phone_lcd.gdshader")
const STICKER_SURFACE := preload("res://shaders/ui/protagonist2_sticker.gdshader")
const STICKER_WRAP := preload("res://scripts/ui/protagonist2_sticker_wrap.gd")
const STICKER_PRINT := preload("res://assets/ui/preview/protagonist2_stickers/print.png")
const STICKER_FINISH := preload("res://assets/ui/preview/protagonist2_stickers/finish.png")
const STICKER_LABELS := preload("res://assets/ui/preview/protagonist2_stickers/labels.png")
const STICKER_LABEL_FINISH := preload("res://assets/ui/preview/protagonist2_stickers/label_finish.png")
const CASE_WEAR := preload("res://assets/ui/preview/protagonist2_stickers/case_wear.png")
const SHARK_CHARM := preload("res://scripts/ui/shark_phone_charm.gd")
const COATING := preload("res://assets/ui/preview/no_signal_handset/pebbled_coat.png")
const BRUSHED := preload("res://assets/ui/preview/no_signal_handset/satin_brush.png")
const NAV_Y := -0.592
const WIDTH := 1.57
const HALF_LENGTH := 3.02
var cover_clock: Label3D
var _surface_light: AreaLight3D
var _page_settle: Tween


class VioletEnvironmentBridge extends PhoneEnvironmentBridge:
	func get_body_material(source: StandardMaterial3D) -> ShaderMaterial:
		if source != null and source.has_meta(&"sticker_finish"):
			return _get_sticker_material(source)
		var material := super.get_body_material(source)
		if material != null:
			material.set_shader_parameter("finish_texture", source.get_meta("finish_texture", COATING))
			material.set_shader_parameter("finish_strength", source.get_meta("finish_strength", 0.18))
			if source.has_meta(&"wear_strength"):
				material.set_shader_parameter("wear_texture", CASE_WEAR)
				material.set_shader_parameter("wear_strength", source.get_meta(&"wear_strength"))
		return material

	func _get_sticker_material(source: StandardMaterial3D) -> ShaderMaterial:
		var key := source.get_instance_id()
		if _body_materials.has(key):
			return _body_materials[key]
		var sticker := ShaderMaterial.new()
		sticker.shader = STICKER_SURFACE
		sticker.set_shader_parameter("sticker_print", source.albedo_texture)
		sticker.set_shader_parameter("sticker_finish", source.get_meta(&"sticker_finish"))
		_body_materials[key] = sticker
		_publish_material(sticker)
		return sticker


func create_environment_bridge() -> PhoneEnvironmentBridge:
	var bridge := VioletEnvironmentBridge.new()
	bridge.body_shader = BODY_FINISH
	bridge.lcd_shader = LCD_GLASS
	bridge.compensate_light_distance = true
	return bridge


func _ready() -> void:
	_ui.size_2d_override = SCREEN_SIZE
	_ui.size_2d_override_stretch = true
	_ui.size = SCREEN_SIZE * 3
	_ui.msaa_2d = Viewport.MSAA_2X


func set_screen_content(content: Control) -> void:
	super.set_screen_content(content)
	if content is PhoneSettingsScreen:
		content.page_changed.connect(_on_page_changed)


func _on_page_changed(_page: StringName) -> void:
	if not is_open or is_animating:
		return
	if _page_settle:
		_page_settle.kill()
	_set_page_gain(0.87)
	_page_settle = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	_page_settle.tween_method(_set_page_gain, 0.87, 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_page_gain(gain: float) -> void:
	_screen_plane.set_instance_shader_parameter(&"lcd_page_gain", gain)


func _finished_material(key: String, colour: String, roughness: float, metallic: float, normal_strength: float, texture: Texture2D = COATING) -> StandardMaterial3D:
	var material := _material(key, Color(colour), roughness)
	material.metallic = metallic
	material.metallic_specular = 0.45
	material.set_meta("finish_texture", texture)
	material.set_meta("finish_strength", normal_strength)
	return material


func _build_handset() -> void:
	_camera.position = Vector3(0, 1.01, 11.18)
	_camera.fov = 26.1
	_lid.position = Vector3(0, 0, 0.205)
	_closed_angle = PI - 0.015
	_panel_smooth_group = -1
	var enamel := _finished_material("violet_enamel", "825ac5", 0.42, 0.18, 0.28)
	var rim := _finished_material("dark_violet_rim", "4f3095", 0.34, 0.31, 0.26)
	var deck := _finished_material("keypad_deck", "7450af", 0.48, 0.14, 0.23)
	var keycap := _finished_material("dial_key", "5c4099", 0.52, 0.12, 0.29)
	var softkey := _finished_material("lilac_softkey", "d4b8f4", 0.44, 0.06, 0.21)
	var steel := _finished_material("violet_alloy", "ad99c4", 0.34, 0.68, 0.37, BRUSHED)
	var gasket := _finished_material("violet_gasket", "2b1a45", 0.71, 0.01, 0.15)
	var bezel := _finished_material("glass_edge", "160c25", 0.28, 0.15, 0.15)
	var silk := _finished_material("key_print", "eddcfc", 0.76, 0.0, 0.06)
	var violet_ink := _finished_material("softkey_print", "47246c", 0.72, 0.0, 0.06)

	_build_upper_case()
	SHAPE.panel(_lid, "LCDRecess", Vector3(0, 1.52, .086), Vector3(1.320, 2.281, .020), .034, .008, steel)
	SHAPE.panel(_lid, "LCDSeal", Vector3(0, 1.52, .099), Vector3(1.282, 2.240, .016), .025, .006, bezel)
	_add_display(Vector3(0, 1.52, .110), Vector2(1.216, 2.158))
	_build_receiver(gasket, bezel)
	_build_cover_clock(gasket)

	SHAPE.panel(_pointer_pose, "LowerCase", Vector3(0, -1.60, -.080), Vector3(WIDTH, HALF_LENGTH, .178), .302, .045, rim)
	SHAPE.panel(_pointer_pose, "BatteryCover", Vector3(0, -1.58, -.151), Vector3(1.500, 2.935, .057), .272, .027, enamel)
	SHAPE.panel(_pointer_pose, "KeyDeck", Vector3(0, -1.60, .004), Vector3(1.516, 2.966, .056), .277, .024, deck)
	for y in [-1.31, -1.64]:
		SHAPE.panel(_pointer_pose, "SideKey", Vector3(.785, y, -.070), Vector3(.035, .192, .052), .015, .008, steel)
	_build_hinge(steel, rim, enamel, gasket)
	_build_case_stickers()

	_charm = SHARK_CHARM.new()
	_charm.name = "SharkCharm"
	_charm.position = Vector3(WIDTH * .5 - .016, -.013, .168)
	_charm.case_half_width = WIDTH * .5
	_charm.clasp_material = steel
	_pointer_pose.add_child(_charm)

	_key_plane = Node3D.new()
	_key_plane.name = "PhysicalKeyPlane"
	_key_plane.position.z = .035
	_pointer_pose.add_child(_key_plane)
	_build_navigation(keycap, softkey, steel, gasket, silk, violet_ink)
	_build_dial_keys(keycap, gasket)
	for x in [-.088, 0.0, .088]:
		_disc(_key_plane, Vector3(x, -2.914, 0), .013, .008, gasket, 12).name = "MicrophonePort"

	# The LCD and the casing share this broad reflection source in the handset viewport.
	_surface_light = AreaLight3D.new()
	_surface_light.name = "HandsetSurfaceLight"
	_surface_light.position = Vector3(-0.50, 1.56, 1.10)
	_surface_light.rotation.z = deg_to_rad(-22.0)
	_surface_light.area_size = Vector2(0.56, 1.55)
	_surface_light.area_range = 4.5
	_surface_light.area_normalize_energy = true
	_surface_light.light_energy = 0.78
	_surface_light.light_color = Color("e4f2f8")
	_surface_light.light_specular = 0.65
	_surface_light.shadow_enabled = false
	_surface_light.hide()
	_stage.get_parent().add_child(_surface_light)


func _build_upper_case() -> void:
	var paint := _finished_material("violet_lid_paint", "865dc9", .37, .18, .36)
	var trim := _finished_material("violet_lid_trim", "67439d", .33, .54, .35, BRUSHED)
	var ear_trim := _finished_material("violet_ear_insert", "5a3b83", .62, .06, .29)
	paint.set_meta(&"wear_strength", .89)
	trim.set_meta(&"wear_strength", .76)

	# Short rounded ears flow into the taller central arch.
	var right_half := PackedVector2Array([
		Vector2(.632, .090), Vector2(.692, .101), Vector2(.741, .133),
		Vector2(.775, .181), Vector2(.785, .241), Vector2(.785, 2.576),
		Vector2(.779, 2.661), Vector2(.756, 2.738), Vector2(.729, 2.807),
		Vector2(.710, 2.864), Vector2(.703, 2.932), Vector2(.693, 2.985),
		Vector2(.676, 3.035), Vector2(.654, 3.077), Vector2(.631, 3.104),
		Vector2(.604, 3.116), Vector2(.571, 3.107), Vector2(.536, 3.078),
		Vector2(.502, 3.038), Vector2(.467, 2.994), Vector2(.436, 2.960),
		Vector2(.409, 2.944), Vector2(.382, 2.949), Vector2(.330, 2.983),
		Vector2(.275, 3.015), Vector2(.211, 3.040), Vector2(.142, 3.055),
		Vector2(.071, 3.064), Vector2(0, 3.067),
	])
	var outline := right_half.duplicate()
	for index in range(right_half.size() - 2, -1, -1):
		outline.append(right_half[index] * Vector2(-1, 1))
	var lid_centre := Vector3(0, 1.60, 0)
	for index in outline.size():
		outline[index].y -= lid_centre.y
	_moulded_plate(_lid, "LidChassis", lid_centre, outline, .160, .036, trim)
	_moulded_plate(_lid, "InnerBezel", lid_centre + Vector3(0, 0, .063),
		_inset_outline(outline, .018), .044, .022, paint)
	_moulded_plate(_lid, "RearCover", lid_centre + Vector3(0, 0, -.079),
		_inset_outline(outline, .013), .060, .023, paint)

	var inset := PackedVector2Array([
		Vector2(-.097, -.047), Vector2(-.071, -.066), Vector2(.019, -.063),
		Vector2(.062, -.040), Vector2(.079, -.012), Vector2(.078, .025),
		Vector2(.055, .064), Vector2(.035, .082), Vector2(.010, .080),
		Vector2(-.032, .045), Vector2(-.075, -.011),
	])
	for side in [-1, 1]:
		var at := Vector3(side * .569, 2.971, .085)
		var suffix := "Right" if side > 0 else "Left"
		_moulded_plate(_lid, "EarInset" + suffix, at, _mirror_outline(inset, side),
			.012, .009, ear_trim)


func _build_case_stickers() -> void:
	var holder := Node3D.new()
	holder.name = "CaseStickers"
	_lid.add_child(holder)

	var paper := _sticker_paper("illustrated_stickers", STICKER_PRINT, STICKER_FINISH)
	var lettering := _sticker_paper("lettered_stickers", STICKER_LABELS, STICKER_LABEL_FINISH)
	_add_sticker(holder, "StickerRabbit", Vector3(-.314, 2.791, .087), Vector2(.352, .243), .065, 0, paper)
	_add_sticker(holder, "StickerStar", Vector3(.325, 2.800, .087), Vector2(.224, .225), -.10, 1, paper)
	_add_sticker(holder, "StickerTinyHeart", Vector3(.586, 2.736, .087), Vector2(.110, .103), .19, 2, paper)
	_add_sticker(holder, "StickerBat", Vector3(-.340, .254, .087), Vector2(.470, .224), .062, 3, paper)
	_add_sticker(holder, "StickerHeart", Vector3(.112, .249, .087), Vector2(.293, .217), -.107, 2, paper)
	_add_sticker(holder, "StickerTinyStar", Vector3(.372, .279, .087), Vector2(.108, .107), .14, 1, paper)
	_add_sticker(holder, "StickerMoonTape", Vector3(-.705, 1.623, .087), Vector2(.071, .620), 0.0, 0, lettering)
	_add_sticker(holder, "StickerRimBeads", Vector3(.707, 1.176, .087), Vector2(.242, .060), -PI / 2.0, 3, lettering)
	_add_sticker(holder, "StickerEdgeHeart", Vector3(0, .247, 0), Vector2(.242, .195), 0.0, 2, paper, true)

	_add_sticker(holder, "StickerNight", Vector3(-.115, 1.953, -.111), Vector2(.878, .746), .16, 3, paper)
	_add_sticker(holder, "StickerRearRabbit", Vector3(.325, 2.550, -.111), Vector2(.473, .473), -.15, 0, paper)
	_add_sticker(holder, "StickerRearStar", Vector3(-.408, 2.550, -.111), Vector2(.297, .297), .13, 1, paper)
	_add_sticker(holder, "StickerRearHeart", Vector3(.364, 1.375, -.111), Vector2(.355, .329), -.17, 2, paper)
	_add_sticker(holder, "StickerNightCall", Vector3(-.048, .449, -.111), Vector2(.808, .151), -.081, 2, lettering)

	var deck_stickers := Node3D.new()
	deck_stickers.name = "KeyDeckStickers"
	_pointer_pose.add_child(deck_stickers)
	_add_sticker(deck_stickers, "StickerDreamClub", Vector3(-.028, -.207, .034),
		Vector2(.674, .110), .019, 1, lettering)
	_add_sticker(deck_stickers, "StickerDeckStar", Vector3(.505, -.226, .034),
		Vector2(.109, .093), .148, 1, paper)


func _sticker_paper(name: String, artwork: Texture2D, finish: Texture2D) -> StandardMaterial3D:
	var paper := _material(name, Color.WHITE, .53)
	paper.albedo_texture = artwork
	paper.set_meta(&"sticker_finish", finish)
	var image := artwork.get_image()
	var tile_size := Vector2i(Vector2(image.get_size()) * .5)
	var regions: Array[Rect2i] = []
	for index in 4:
		var tile := Rect2i(Vector2i(index % 2, floori(index / 2.0)) * tile_size, tile_size)
		var cutout := image.get_region(tile).get_used_rect().grow(1)
		cutout.position += tile.position
		regions.append(cutout)
	paper.set_meta(&"sticker_regions", regions)
	paper.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	paper.alpha_scissor_threshold = .48
	paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	return paper


func _add_sticker(holder: Node3D, label: String, at: Vector3, fit: Vector2, turn: float,
		index: int, material: StandardMaterial3D, wraps_edge := false) -> void:
	var region: Rect2i = material.get_meta(&"sticker_regions")[index]
	var texture_size := material.albedo_texture.get_size()
	var atlas := Rect2(Vector2(region.position) / texture_size, Vector2(region.size) / texture_size)
	var pixels := Vector2(region.size)
	var size := pixels * minf(fit.x / pixels.x, fit.y / pixels.y)
	var decal := MeshInstance3D.new()
	decal.name = label
	decal.material_override = material
	decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if wraps_edge:
		decal.mesh = STICKER_WRAP.right_edge(_lid, at.y, size, atlas)
	else:
		var quad := QuadMesh.new()
		quad.size = size
		var arrays := quad.get_mesh_arrays()
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		for vertex in uvs.size():
			uvs[vertex] = atlas.position + uvs[vertex] * atlas.size
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		var geometry := ArrayMesh.new()
		geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		decal.mesh = geometry
		decal.position = at
		decal.rotation = Vector3(PI if at.z < 0.0 else 0.0, 0.0, turn)
	decal.set_instance_shader_parameter(&"sticker_rect",
		Vector4(atlas.position.x, atlas.position.y, atlas.size.x, atlas.size.y))
	decal.set_instance_shader_parameter(&"foil_cells", size * 106.0)
	holder.add_child(decal)


func _build_receiver(gasket: Material, bezel: Material) -> void:
	for row in 2:
		var hole_count := 4 - row
		for index in hole_count:
			var x := (index - (hole_count - 1) * .5) * .095
			var position := Vector3(x, 2.804 + row * .086, .085)
			_annulus(_lid, position, .018, .030, .010, gasket).name = "ReceiverPort"
			_disc(_lid, position - Vector3(0, 0, .001), .018, .006, bezel, 16).name = "ReceiverRecess"
	_disc(_lid, Vector3(.490, .223, .085), .022, .012, bezel).name = "LidSensor"


func _build_hinge(steel: Material, rim: Material, enamel: Material, gasket: Material) -> void:
	# A narrow chromed barrel leaves a clear band between the hinge and the keys.
	_cylinder(_pointer_pose, _lid.position, 1.46, .059, gasket, true, 20).name = "PivotPin"
	_cylinder(_lid, Vector3.ZERO, .810, .106, steel, true, 24).name = "LidKnuckle"
	for side in [-1, 1]:
		var shoulder := _lid.position + Vector3(side * .590, -.009, -.035)
		SHAPE.panel(_pointer_pose, "HingeShoulder", shoulder, Vector3(.343, .193, .193), .071, .025, enamel)
		_cylinder(_pointer_pose, _lid.position + Vector3(side * .414, 0, 0), .018, .080, rim, true, 16).name = "PivotCollar"
	var anchor := Vector3(WIDTH * .5 - .022, -.016, .172)
	SHAPE.panel(_pointer_pose, "LanyardMount", anchor, Vector3(.076, .077, .075), .026, .012, rim)


func _build_cover_clock(gasket: Material) -> void:
	var cover := Node3D.new()
	cover.name = "OutsideClock"
	_lid.add_child(cover)
	cover.position = Vector3(0,.914,-.104)
	# Folding reverses the lid's local up direction as well as its normal.
	cover.rotation.x = PI
	_box(cover,Vector3.ZERO,Vector3(.943,.246,.036),.012,gasket)
	var polarizer := _finished_material("clock_glass", "4d366c", 0.33, 0.18, 0.12)
	SHAPE.panel(cover, "OuterClockGlass", Vector3(0, 0, .020), Vector3(.914, .216, .012), .027, .005, polarizer)
	cover_clock = _legend(cover,"--:--",Vector3(0,.002,.029),25,Color("ece2ff"))
	cover_clock.name = "Time"
	cover_clock.font = ThemeDB.fallback_font
	cover_clock.shaded = false
	cover_clock.pixel_size = .0072


func _sync_cover_clock() -> void:
	var screen := screen_root.get_child(0) as PhoneSettingsScreen if screen_root.get_child_count() else null
	if screen != null:
		cover_clock.text = str(screen.apps_model.get_status().time)


func open_phone(animated: bool = true) -> void:
	_sync_cover_clock()
	_surface_light.show()
	super.open_phone(animated)


func close_phone(animated: bool = true) -> void:
	_sync_cover_clock()
	if _page_settle:
		_page_settle.kill()
		_page_settle = null
		_set_page_gain(1.0)
	super.close_phone(animated)


func _set_lid_angle(angle: float) -> void:
	super._set_lid_angle(angle)
	_screen_plane.set_instance_shader_parameter(&"lcd_power", 1.0 - smoothstep(0.15, 1.58, angle))


func _finish_motion(opened: bool) -> void:
	_surface_light.visible = opened
	_screen_plane.set_instance_shader_parameter(&"lcd_power", 1.0 if opened else 0.0)
	super._finish_motion(opened)


func _build_navigation(violet: Material, pale: Material, steel: Material, gasket: Material, silk: Material, ink: Material) -> void:
	_annulus(_key_plane, Vector3(0, NAV_Y, .006), .297, .319, .016, steel).name = "DirectionPadRim"
	_ring_mesh = _round_rocker(violet)
	_ring_rest_rotation = _ring_mesh.rotation
	_ring_rest_z = _ring_mesh.position.z
	_ring_mesh.set_meta(&"key_clearance_role", &"dpad_moving")
	for index in 4:
		var turn := float(index) * PI * 0.5
		var tip := Vector2(0, .254).rotated(turn)
		var left := Vector2(-.030, .228).rotated(turn)
		var right := Vector2(.030, .228).rotated(turn)
		_mark(_ring_mesh, [PackedVector2Array([left, tip, right])], silk, .016, .010)
	_disc(_key_plane, Vector3(0, NAV_Y, .003), .139, .013, gasket, 24).name = "ConfirmRecess"
	_centre_mesh = SHAPE.panel(_key_plane, "RoundConfirm", Vector3(0, NAV_Y, .026), Vector3(.240, .240, .033), .118, .009, pale)
	_centre_mesh.set_meta(&"key_clearance_role", &"centre_moving")
	_centre_rest_z = _centre_mesh.position.z
	_legend(_centre_mesh, "OK", Vector3(0, 0, .018), 11, Color("452969"))
	_key(&"confirm", Vector2(0, NAV_Y), Vector2(.205, .205), _centre_mesh)
	_key(&"up", Vector2(0, NAV_Y + .231), Vector2(.22, .148), _ring_mesh)
	_key(&"down", Vector2(0, NAV_Y - .231), Vector2(.22, .148), _ring_mesh)
	_key(&"left", Vector2(-.231, NAV_Y), Vector2(.148, .22), _ring_mesh)
	_key(&"right", Vector2(.231, NAV_Y), Vector2(.148, .22), _ring_mesh)

	var menu := _soft_key("MenuKey", -1, true, pale, gasket, &"home")
	menu.set_meta(&"key_clearance_role", &"soft_moving")
	_mark(menu, [PackedVector2Array([Vector2(-.059, .024), Vector2(.059, .024)]),
		PackedVector2Array([Vector2(-.059, -.025), Vector2(.038, -.025)])], ink, .020, .014)
	var back := _soft_key("BackKey", 1, true, pale, gasket, &"back")
	back.set_meta(&"key_clearance_role", &"soft_moving")
	_mark(back, [PackedVector2Array([Vector2(.061, .040), Vector2(.061, -.008), Vector2(-.054, -.008)]),
		PackedVector2Array([Vector2(-.015, .029), Vector2(-.059, -.008), Vector2(-.015, -.045)])], ink, .020, .014)
	var mail := _soft_key("MailKey", -1, false, pale, gasket)
	_mark(mail, [PackedVector2Array([
		Vector2(-.071, .047), Vector2(.071, .047), Vector2(.071, -.047),
		Vector2(-.071, -.047), Vector2(-.071, .047), Vector2(0, -.007), Vector2(.071, .047),
	])], ink, .020)
	var camera := _soft_key("CameraKey", 1, false, pale, gasket)
	_mark(camera, [
		PackedVector2Array([
			Vector2(-.074, .026), Vector2(-.042, .026), Vector2(-.028, .051),
			Vector2(.028, .051), Vector2(.042, .026), Vector2(.074, .026),
			Vector2(.074, -.048), Vector2(-.074, -.048), Vector2(-.074, .026),
		]),
		PackedVector2Array([Vector2(-.025, -.009), Vector2(0, .012), Vector2(.025, -.009), Vector2(0, -.029), Vector2(-.025, -.009)]),
	], ink, .020)


func _soft_key(label: String, side: int, upper: bool, material: Material, gasket: Material,
		action: StringName = &"") -> MeshInstance3D:
	var outline := PackedVector2Array()
	if upper:
		outline = PackedVector2Array([
			Vector2(.658, .049), Vector2(.675, .066), Vector2(.669, .107),
			Vector2(.653, .166), Vector2(.627, .216), Vector2(.591, .238),
			Vector2(.522, .245), Vector2(.322, .266), Vector2(.272, .269),
		])
		for index in 8:
			outline.append(Vector2.from_angle(lerpf(.805, .054, float(index) / 7)) * .361)
	else:
		for index in 8:
			outline.append(Vector2.from_angle(lerpf(-.046, -.796, float(index) / 7)) * .361)
		outline.append_array(PackedVector2Array([
			Vector2(.276, -.284), Vector2(.318, -.292), Vector2(.407, -.286),
			Vector2(.508, -.260), Vector2(.591, -.225), Vector2(.634, -.188),
			Vector2(.663, -.136), Vector2(.677, -.076), Vector2(.681, -.011),
			Vector2(.663, .016),
		]))
	var centre := Vector2(.501, .146 if upper else -.130)
	for index in outline.size():
		outline[index] -= centre
	outline = _mirror_outline(outline, side)
	var at := Vector2(centre.x * side, NAV_Y + centre.y)
	_moulded_plate(_key_plane, label + "Seat", Vector3(at.x, at.y, .001),
		_inset_outline(outline, -.011), .012, .004, gasket)
	var cap := _moulded_plate(_key_plane, label, Vector3(at.x, at.y, .017), outline, .033, .012, material)
	if action != &"":
		_key(action, at, Vector2.ZERO, cap)
		_keys[action].outline = outline
	return cap


func _key_at(point: Vector2) -> StringName:
	for action in [&"home", &"back"]:
		var key: Dictionary = _keys[action]
		var hit := _plane_hit(point, key.mesh)
		if hit.is_finite() and Geometry2D.is_point_in_polygon(Vector2(hit.x, hit.y), key.outline):
			return action
	var action := super._key_at(point)
	return &"" if action == &"home" or action == &"back" else action


func _mirror_outline(outline: PackedVector2Array, side: int) -> PackedVector2Array:
	if side > 0:
		return outline
	var mirrored := PackedVector2Array()
	for index in range(outline.size() - 1, -1, -1):
		mirrored.append(outline[index] * Vector2(-1, 1))
	return mirrored


func _inset_outline(outline: PackedVector2Array, distance: float) -> PackedVector2Array:
	var inset := PackedVector2Array()
	for index in outline.size():
		var before := outline[(index - 1 + outline.size()) % outline.size()]
		var point := outline[index]
		var after := outline[(index + 1) % outline.size()]
		var inward_first := (point - before).normalized().rotated(PI * .5)
		var inward_next := (after - point).normalized().rotated(PI * .5)
		var bisector := (inward_first + inward_next).normalized()
		inset.append(point + bisector * distance / maxf(.30, bisector.dot(inward_first)))
	return inset


func _moulded_plate(parent: Node3D, label: String, at: Vector3, outline: PackedVector2Array,
		depth: float, bevel: float, material: Material) -> MeshInstance3D:
	var face := _inset_outline(outline, bevel)
	var z := depth * .5
	var side_z := z - minf(bevel * .7, z * .8)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_color(Color.WHITE)
	surface.set_smooth_group(0)
	SHAPE.cap(surface, face, z)
	surface.set_smooth_group(1)
	SHAPE.band(surface, face, z, outline, side_z)
	SHAPE.band(surface, outline, side_z, outline, -side_z)
	SHAPE.band(surface, outline, -side_z, face, -z)
	surface.set_smooth_group(2)
	SHAPE.cap(surface, face, -z, true)
	return SHAPE.finish(parent, label, at, surface, material)


func _round_rocker(material: Material) -> MeshInstance3D:
	# Turned profile from the inner top across the bevel and back through the bore.
	var sections := PackedVector2Array([
		Vector2(.143, .014), Vector2(.277, .014), Vector2(.294, .008),
		Vector2(.294, -.010), Vector2(.135, -.010), Vector2(.135, .006),
	])
	var rings: Array[PackedVector2Array] = []
	for section in sections:
		var circle := PackedVector2Array()
		for index in 32:
			circle.append(Vector2.from_angle(TAU * float(index) / 32.0) * section.x)
		rings.append(circle)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_color(Color.WHITE)
	for index in sections.size():
		var next := (index + 1) % sections.size()
		surface.set_smooth_group(index)
		SHAPE.band(surface, rings[index], sections[index].y, rings[next], sections[next].y)
	return SHAPE.finish(_key_plane, "RoundDirectionPad", Vector3(0, NAV_Y, .018), surface, material)


func _mark(parent: MeshInstance3D, strokes: Array, material: Material, z := .027, width := .012) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for path: PackedVector2Array in strokes:
		for i in range(1,path.size()):
			var a := Vector3(path[i-1].x,path[i-1].y,z)
			var b := Vector3(path[i].x,path[i].y,z)
			var edge := (b-a).normalized()
			var n := Vector3(-edge.y,edge.x,0) * width * .5
			_triangle(surface,a-n,b-n,b+n)
			_triangle(surface,a-n,b+n,a+n)
	surface.generate_normals()
	var print_mesh := MeshInstance3D.new()
	print_mesh.mesh = surface.commit()
	print_mesh.material_override = material
	print_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(print_mesh)


func _build_dial_keys(keycap: Material, gasket: Material) -> void:
	const DIGITS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#"]
	const LETTERS := ["", "ABC", "DEF", "GHI", "JKL", "MNO", "PQRS", "TUV", "WXYZ", "", "+", ""]
	SHAPE.panel(_key_plane, "DialKeyWell", Vector3(0, -1.974, .005), Vector3(1.387, 1.573, .023), .165, .011, gasket)
	for index in DIGITS.size():
		var x := (index % 3 - 1) * .442
		var y := -1.393 - floori(float(index) / 3.0) * .387
		var key := SHAPE.panel(_key_plane, "DialKey" + DIGITS[index], Vector3(x, y, .023), Vector3(.417, .360, .028), .047, .010, keycap)
		_legend(key, DIGITS[index], Vector3(0, .022, .016), 20, Color("f0dfff"))
		if not LETTERS[index].is_empty():
			_legend(key, LETTERS[index], Vector3(0, -.101, .016), 7, Color("d5bce9"))


func _legend(parent:Node3D, text:String, at:Vector3, font_size:int, colour:Color) -> Label3D:
	var legend := _label(parent,text,at,font_size,colour)
	legend.font = DIAL_FONT
	legend.double_sided = false
	legend.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return legend
