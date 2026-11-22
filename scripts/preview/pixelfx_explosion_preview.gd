extends Control

const LAB := preload("res://scenes/testing/LabWorld.tscn")
const DISPLAY := preload("res://scenes/dream/preview/SelectivePixelPreview.tscn")
const EXPLOSION := preload("res://scripts/preview/pixelfx_explosion_3d.gd")
const SEED := 41021
const BLAST_CELL := Vector2(11.0, 6.95)
const CAMERA_FOCUS := Vector3(10.95, 0.82, 6.95)
const PLAYER_CELL := Vector2(8.8, 7.38)

var world
var display
var effect: EXPLOSION
var title: Label
var _flash: ColorRect
var _camera_rest: Vector3
var ready_to_burst := false
var _side_view := false


func _ready() -> void:
	get_node("/root/SettingsManager").suppress_music(self)
	preload("res://scripts/audio/sfx_manager.gd").stop_music(0.0)
	var clock := get_node("/root/DreamTimeController")
	clock.end_tactical_planning()
	clock.clear_reaction_time()
	clock.set_slow_time_enabled(false)
	Engine.time_scale = 1.0
	_build_labels()
	_prepare.call_deferred()


func _prepare() -> void:
	world = LAB.instantiate()
	world.lab_enemy_count = 0
	world.lab_ai = false
	world.lab_whitebox = false
	world.persist_profile = false
	world.lab_special_units = false
	var pause_bridge: Node = world.get_node_or_null("Dream3DPauseBridge")
	if pause_bridge != null:
		pause_bridge.free()

	display = DISPLAY.instantiate()
	display.world = world
	display.preview_mode = false
	add_child(display)
	move_child(display, 0)
	get_node("/root/DreamDisplayBootstrap")._ensure_dither(world)
	if not world.regenerate(SEED):
		title.text = "测试场加载失败"
		push_error("PixelFX explosion preview could not build the test room.")
		return
	world.populate_lab()
	world.activate_room(1)
	world.set_current_room_id(1)
	world.player.global_position = PLAYER_CELL * world.CELL_PIXELS
	world.player.velocity = Vector2.ZERO
	world.player.set_attacking_enabled(false)
	world.player.set_dash_enabled(false)
	world.player.movement_enabled = false
	world.player.set_meta(&"aim_direction_override", Vector2.RIGHT)
	world.player._update_held_weapon_aim()
	world.ui_layer.hide()
	if is_instance_valid(world.night_lighting):
		world.night_lighting.set_flashlight_enabled(false)
	set_side_view(false)

	effect = EXPLOSION.new()
	effect.name = "PixelFXExplosion"
	world.floor_root.add_child(effect)
	effect.presentation_advanced.connect(_present_camera_impact)
	effect.global_position = world.get_gameplay_world_position(BLAST_CELL * world.CELL_PIXELS, 0.035)
	_update_style_label()
	ready_to_burst = true


func set_side_view(side: bool) -> void:
	_side_view = side
	var camera: Camera3D = world.camera_3d
	camera.top_level = true
	var focus: Vector3 = world.to_global(CAMERA_FOCUS)
	var offset := Vector3(-6.4, 4.85, 8.4) if side else Vector3(-1.35, 9.25, 8.0)
	camera.global_position = focus + world.global_basis * offset
	camera.look_at(focus, Vector3.UP)
	_camera_rest = camera.global_position
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	world.authoritative_camera_size = 5.9 / world.GAMEPLAY_CAMERA_SIZE_MULTIPLIER
	world._update_camera_and_actor_projection(0.0)


func play_burst() -> void:
	if ready_to_burst:
		effect.play()


func _present_camera_impact(seconds: float) -> void:
	var camera: Camera3D = world.camera_3d
	# This preview's camera is independent of the player-follow rig in both views.
	if seconds >= 0.30 and not _flash.visible and camera.global_position == _camera_rest:
		return
	var kick := Vector2.ZERO
	var sample := preload("res://scripts/dream/explosion_airwave.gd").impact_at(seconds)
	if world._screen_shake_enabled():
		kick = Vector2(sample.x, sample.y)
	var position_with_kick := _camera_rest + camera.global_basis.x * kick.x + camera.global_basis.y * kick.y
	if camera.global_position != position_with_kick:
		camera.global_position = position_with_kick
		world._update_camera_and_actor_projection(0.0)
	# A single warm exposure pulse clears before the fireball reaches full size.
	var exposure := sample.z
	_flash.color.a = exposure
	_flash.visible = exposure > 0.001


func _update_style_label() -> void:
	match effect.style:
		EXPLOSION.FireStyle.PIXEL_CEL: title.text = "像素火烟"
		EXPLOSION.FireStyle.SMOOTH: title.text = "非像素 · 体积火烟"
		EXPLOSION.FireStyle.VOXEL: title.text = "原版 · 体素火烟"


func _build_labels() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 128
	add_child(overlay)
	_flash = ColorRect.new()
	_flash.name = "BlastExposure"
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1.0, 0.974, 0.93, 0.0)
	_flash.hide()
	overlay.add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title = Label.new()
	title.position = Vector2(14.0, 12.0)
	title.text = "正在准备 3D 爆炸小样"
	_style_text(title, 14)
	overlay.add_child(title)

	var controls := Label.new()
	controls.text = "空格 / 左键  重放     F  像素 / 非像素     Tab  体素对比     V  切换视角     Esc  退出"
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_text(controls, 10)
	overlay.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	controls.offset_top = -25.0
	controls.offset_bottom = -7.0


func _style_text(label: Label, size: int) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", Color("#edf1f7"))
	label.add_theme_color_override(&"font_outline_color", Color("#10141d"))
	label.add_theme_constant_override(&"outline_size", 4)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				get_tree().quit()
			KEY_SPACE:
				play_burst()
			KEY_TAB:
				if ready_to_burst:
					effect.set_flat_style(effect.style == EXPLOSION.FireStyle.VOXEL)
					_update_style_label()
					play_burst()
					get_viewport().set_input_as_handled()
			KEY_F:
				if ready_to_burst:
					var smooth := effect.style != EXPLOSION.FireStyle.SMOOTH
					effect.set_style(EXPLOSION.FireStyle.SMOOTH if smooth else EXPLOSION.FireStyle.PIXEL_CEL)
					_update_style_label()
					play_burst()
					get_viewport().set_input_as_handled()
			KEY_V:
				if ready_to_burst:
					set_side_view(not _side_view)
					play_burst()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		play_burst()
