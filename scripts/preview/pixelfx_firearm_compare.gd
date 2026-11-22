extends Control
## Controlled shot in the independent lab with its normal materials and collision.
const LAB := preload("res://scenes/testing/LabWorld.tscn")
const DISPLAY := preload("res://scenes/dream/preview/SelectivePixelPreview.tscn")
const SEED := 41021
const FIRE_AXIS := Vector2.RIGHT
const STAND := Vector2(9.1, 6.72)
const CAMERA_FOCUS := Vector3(11.0, 0.64, 6.90)

var world
var display
var flash_fx
var title: Label
var controls: Label
var ready_to_fire := false
var _cooldown := 0.0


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
	display.muted = false
	add_child(display)
	move_child(display, 0)
	get_node("/root/DreamDisplayBootstrap")._ensure_dither(world)
	if not world.regenerate(SEED):
		title.text = "测试场加载失败"
		push_error("PixelFX test lab could not build its layout.")
		return
	world.populate_lab()
	world.activate_room(1)
	world.set_current_room_id(1)
	world.player.global_position = STAND * world.CELL_PIXELS
	world.player.velocity = Vector2.ZERO
	world.player.equip_weapon("basic", world.config)
	world.player.set_attacking_enabled(false)
	world.player.set_dash_enabled(false)
	world.player.movement_enabled = false
	world.player.set_meta(&"aim_direction_override", FIRE_AXIS)
	world.player._update_held_weapon_aim()
	if is_instance_valid(world.night_lighting):
		world.night_lighting.set_flashlight_enabled(false)
	var camera: Camera3D = world.camera_3d
	camera.top_level = true
	var focus: Vector3 = world.to_global(CAMERA_FOCUS)
	camera.global_position = focus + world.global_basis * Vector3(-1.6, 9.3, 7.8)
	camera.look_at(focus, Vector3.UP)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	world.authoritative_camera_size = 4.65 / world.GAMEPLAY_CAMERA_SIZE_MULTIPLIER
	world._update_camera_and_actor_projection(0.0)
	world.ui_layer.hide()

	flash_fx = world._firearm_fx()
	ready_to_fire = true
	select_take(false)


func _build_labels() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 128
	add_child(overlay)
	controls = Label.new()
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.add_theme_font_size_override(&"font_size", 10)
	controls.add_theme_color_override(&"font_color", Color("#d0d7df"))
	controls.add_theme_color_override(&"font_outline_color", Color("#0d1119"))
	controls.add_theme_constant_override(&"outline_size", 4)
	overlay.add_child(controls)
	controls.text = "1  旧版    2  PixelFX    空格 / 左键  重放    Esc  退出"
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	controls.offset_top = -25.0
	controls.offset_bottom = -7.0

	title = Label.new()
	title.position = Vector2(14.0, 12.0)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override(&"font_size", 14)
	title.add_theme_color_override(&"font_outline_color", Color("#0d1119"))
	title.add_theme_constant_override(&"outline_size", 5)
	title.text = "准备射击对照"
	overlay.add_child(title)


func select_take(pixelfx: bool) -> void:
	for projectile in get_tree().get_nodes_in_group(&"active_basic_projectiles"):
		if world.is_ancestor_of(projectile):
			projectile._despawn(false)
	flash_fx.clear()
	flash_fx.set_pixel_flashes_enabled(pixelfx)
	_cooldown = 0.0
	title.text = "B  PixelFX 枪口与弹着" if pixelfx else "A  旧版枪口与弹着"


func fire_once() -> void:
	if not ready_to_fire or _cooldown > 0.0:
		return
	_cooldown = .8
	flash_fx._rng.seed = SEED
	world.player.auto_weapon._fire(FIRE_AXIS, false)


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown-delta, 0.0)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_tree().quit()
		if not ready_to_fire:
			return
		match event.keycode:
			KEY_1:
				select_take(false)
				fire_once()
			KEY_2:
				select_take(true)
				fire_once()
			KEY_SPACE:
				fire_once()
	elif ready_to_fire and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		fire_once()
