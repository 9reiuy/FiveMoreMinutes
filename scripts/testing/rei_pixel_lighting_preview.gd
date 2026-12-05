extends Control
## The lab owns the fixtures and the opt-in material. Rei and her Camera use
## the same pose, capture and projection paths as the rest of the test lab.
const LAB_WORLD := preload("res://scenes/testing/LabWorld.tscn")
const DISPLAY := preload("res://scenes/dream/preview/SelectivePixelPreview.tscn")
const ATLAS := preload("res://scripts/data/player_character_atlas.gd")
const FONT := preload("res://scripts/ui/crisp_interaction_font.gd")
const COVERAGE := preload("res://scripts/dream/character_coverage_material.gd")
const ROOM := preload("res://scripts/testing/rei_pixel_light_room.gd")
const SURFACE := preload("res://scripts/testing/rei_pixel_light_surface.gd")
const MARK := Vector2(6, 7) * 32.0
const DETAIL_FOV := 22.0
const DEMO_LENGTH := 16.0
const SHADOW_CARD_HEIGHT_SCALE := 0.71
const MAX_SHADOW_YAW := PI / 6.0
const COOL_SHADOW_LAYER := 1 << 14
const WARM_START := Vector3(-3.72, 1.42, 0.68)
const WARM_END := Vector3(-2.82, 2.35, 2.48)
const COOL_START := Vector3(2.99, 2.34, 2.40)
const COOL_END := Vector3(3.71, 1.52, 0.62)

var world: Node3D
var display: Control
var room: Node3D
var warm_lamp: SpotLight3D
var cool_lamp: SpotLight3D
var ready_world := false

var _surface := SURFACE.new()
var _hud: CanvasLayer
var _status: Label
var _sweep := 0.0
var _facing := ATLAS.Facing.DOWN
var _door := 0.0
var _door_target := 0.0
var _elapsed := 0.0
var _demo := true
var _enabled := true
var _pixel_shadow_enabled := true
var _static_pose := false
var _detail_view := false
var _normal_fov := 35.0
var _warm_carriage: Node3D
var _cool_carriage: Node3D
var _cool_shadow: Sprite3D


func _ready() -> void:
	# The candidate's normal capture reads the pose after the native bridge.
	process_priority = 10
	_build_hud()
	call_deferred("rebuild")


func rebuild() -> void:
	if is_instance_valid(display) and not ready_world:
		return
	ready_world = false
	_status.text = "正在加载受光样板…"
	_surface.clear()
	if is_instance_valid(display):
		display.free()
		await get_tree().process_frame

	world = LAB_WORLD.instantiate()
	world.character_pixel_shadows_enabled = false
	world.spawn_content = false
	world.lab_furniture = false
	world.set_lab_cutout(false)
	world.lab_special_units = false
	world.disable_player_combat = true
	world.set_meta(&"test_floor_reflections_disabled", true)
	world.get_node("Dream3DPauseBridge").free()
	display = DISPLAY.instantiate()
	display.world = world
	display.preview_mode = false
	display.tonal_enhancement_enabled = false
	add_child(display)
	move_child(display, 0)

	_configure_native_stage()
	_build_fixtures()
	_install_cool_shadow_caster()
	_surface.bind(world.player_depth_bridge)
	_surface.set_enabled(_enabled)
	ready_world = true
	set_pixel_shadow_enabled(_pixel_shadow_enabled)
	set_detail_view(_detail_view)
	set_static_pose(_static_pose)
	_elapsed = 0.0
	_demo = true
	_set_facing(ATLAS.Facing.DOWN)
	_move_lamps(0.0)
	_apply_state(ATLAS.Facing.DOWN, 0.0, 0.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_hud()


func _configure_native_stage() -> void:
	# This stationary inspection scene boots the native player and Camera
	# without generating a playable dungeon behind the test room.
	world.sparse_lighting.set_enabled(false)
	world.night_lighting.set_flashlight_enabled(false)
	for light in world.find_children("*", "Light3D", true, false):
		light.light_cull_mask = 0
		light.shadow_enabled = false
	world.set_process(false)
	world.set_physics_process(false)
	world.ui_layer.hide()
	world.run_interface.set_process(false)
	world.run_interface.auto_open_upgrades = false
	world.target_highlight.set_physics_process(false)
	world.player_has_left_elevator_cab = true
	world.player.equip_weapon("", world.config, {})
	world.player.set_attacking_enabled(false)
	world.player.movement_enabled = false
	world.player.global_position = MARK
	world.player.velocity = Vector2.ZERO
	world.camera_aim_offset = Vector3.ZERO
	world._update_camera_and_actor_projection(0.0)
	world.player_depth_bridge._process(0.0)
	# Give both A/B states the same restrained rim so that the movement of
	# light inside the sprite is easy to compare.
	COVERAGE.set_parameter(world.player_depth_bridge.lit_material, &"actor_pixel_rim_strength", 0.61)
	COVERAGE.set_parameter(world.player_depth_bridge.weapon_material, &"actor_pixel_rim_strength", 0.61)
	_normal_fov = world.authoritative_camera_fov

	var world_environment: WorldEnvironment = world.get_node("Lighting/WorldEnvironment")
	var environment := world_environment.environment.duplicate() as Environment
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("10161e")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("b3c1d3")
	environment.ambient_light_energy = 0.31
	environment.ambient_light_sky_contribution = 0.0
	world_environment.environment = environment


func _build_fixtures() -> void:
	room = ROOM.new()
	room.name = "InspectionRoom"
	world.add_child(room)
	var camera: Camera3D = world.camera_3d
	var right := camera.global_basis.x.normalized()
	var toward_camera := Vector3(camera.global_basis.z.x, 0, camera.global_basis.z.z).normalized()
	var frame := Basis(right, Vector3.UP, toward_camera).orthonormalized()
	room.global_transform = Transform3D(frame, world.get_gameplay_world_position(MARK, 0.0))
	warm_lamp = _make_spot("WarmInspectionLamp", Color("ffb67a"), 3.65)
	cool_lamp = _make_spot("CoolInspectionLamp", Color("84c9ff"), 3.15)
	_warm_carriage = _make_fixture(warm_lamp, WARM_START, WARM_END)
	_cool_carriage = _make_fixture(cool_lamp, COOL_START, COOL_END)


func _make_spot(name_label: String, tint: Color, energy: float) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.name = name_label
	light.light_color = tint
	light.light_energy = energy
	light.light_specular = 0.16
	light.light_cull_mask = 1 | 2 | 4
	light.shadow_caster_mask = 1 | 4
	light.spot_range = 8.5
	light.spot_attenuation = 0.65
	light.spot_angle = 42.0
	light.spot_angle_attenuation = 0.72
	light.shadow_enabled = true
	light.shadow_bias = 0.035
	light.shadow_normal_bias = 0.08
	light.light_size = 0.032
	room.add_child(light)
	return light


func _make_fixture(light: SpotLight3D, start: Vector3, end: Vector3) -> Node3D:
	var enamel := OfficePixelMaterials.make(Color("576570"), "metal", true)
	var steel := OfficePixelMaterials.make(Color("333d48"), "metal", true)
	var rail_end := Vector3(end.x, 2.94, end.z)
	var rail_start := Vector3(start.x, 2.94, start.z)
	var rail_length := rail_start.distance_to(rail_end) + 0.72
	var rail := _fixture_box(room, rail_start.lerp(rail_end, 0.5), Vector3(0.13, 0.14, rail_length), steel)
	rail.look_at(room.to_global(rail_end), Vector3.UP)
	var carriage := Node3D.new()
	room.add_child(carriage)
	carriage.rotation.y = rail.rotation.y
	_fixture_box(carriage, Vector3(0, 2.86, 0), Vector3(0.28, 0.16, 0.36), enamel)
	var slide := _fixture_box(carriage, Vector3.ZERO, Vector3(0.075, 1, 0.075), steel)
	slide.name = "MountSlide"
	_fixture_box(light, Vector3(0, 0, 0.14), Vector3(0.38, 0.25, 0.31), enamel)
	var lens := StandardMaterial3D.new()
	lens.albedo_color = light.light_color
	lens.roughness = 0.6
	lens.emission_enabled = true
	lens.emission = light.light_color
	lens.emission_energy_multiplier = 0.75
	_fixture_box(light, Vector3.ZERO, Vector3(0.28, 0.15, 0.025), lens)
	return carriage


func _fixture_box(parent: Node3D, center: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var block := BoxMesh.new()
	block.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = block
	instance.material_override = material
	instance.position = center
	# Fixtures are part of the emitter, beyond the shadow frustum's aperture.
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func _move_lamps(amount: float) -> void:
	_aim_lamp(warm_lamp, _warm_carriage, WARM_START.lerp(WARM_END, amount), Vector3(0.55, 0.68, -0.22))
	_aim_lamp(cool_lamp, _cool_carriage, COOL_START.lerp(COOL_END, amount), Vector3(-0.38, 0.73, -0.48))


func _aim_lamp(light: SpotLight3D, carriage: Node3D, at: Vector3, target: Vector3) -> void:
	light.position = at
	light.look_at(room.to_global(target), Vector3.UP)
	carriage.position = Vector3(at.x, 0, at.z)
	var slide: MeshInstance3D = carriage.get_node("MountSlide")
	slide.position.y = (2.78 + at.y) / 2.0
	slide.scale.y = 2.78 - at.y


func _set_facing(facing: int) -> void:
	_facing = facing
	var direction := Vector2.RIGHT.rotated(facing * PI / 4.0)
	var player: CharacterBody2D = world.player
	var map_direction: Vector2 = player._camera_relative_movement_input(direction)
	player.set_meta(&"aim_direction_override", map_direction)
	player._update_direction_animation(Vector2.ZERO, 0.0)
	player._set_player_head_frame(0)


func _apply_state(facing: int, sweep: float, door: float) -> void:
	if _facing != facing or world.player.character_facing_index != facing:
		_set_facing(facing)
	if not is_equal_approx(_sweep, sweep):
		_sweep = sweep
		_move_lamps(sweep)
	if not is_equal_approx(_door, door):
		_door = door
		room.set_door_amount(door)


func set_review_state(facing: int, sweep: float, door: float, enabled := true) -> void:
	_demo = false
	_door_target = clampf(door, 0, 1)
	_set_enabled(enabled)
	if ready_world:
		_apply_state(facing, clampf(sweep, 0, 1), _door_target)
	_update_hud()


func set_detail_view(value: bool) -> void:
	_detail_view = value
	if not ready_world:
		return
	world.authoritative_camera_fov = DETAIL_FOV if value else _normal_fov
	world._update_camera_and_actor_projection(0.0)
	world.player_depth_bridge._process(0.0)
	_update_hud()


func set_static_pose(value: bool) -> void:
	_static_pose = value
	if not ready_world:
		return
	world.player.set_physics_process(not value)
	if value:
		world.player._set_player_head_frame(0)


func set_pixel_shadow_enabled(value: bool) -> void:
	_pixel_shadow_enabled = value
	if not ready_world:
		return
	var bridge: Node3D = world.player_depth_bridge
	# The native shadow carrier receives the same live alpha and transform as
	# Rei's sprite. Disable the child volume so the two silhouettes never stack.
	bridge.volume_shadow.body.visible = not value
	bridge.shadow_proxy_enabled = value
	bridge.shadow_proxy.visible = value and bridge.actor_sprite.visible
	cool_lamp.shadow_caster_mask = 1 | (COOL_SHADOW_LAYER if value else bridge.shadow_proxy.layers)
	_cool_shadow.visible = bridge.shadow_proxy.visible
	if value:
		_sync_pixel_shadow()


func _install_cool_shadow_caster() -> void:
	var bridge: Node3D = world.player_depth_bridge
	_cool_shadow = bridge.shadow_proxy.duplicate(0) as Sprite3D
	_cool_shadow.name = "CoolLampPixelShadow"
	_cool_shadow.layers = COOL_SHADOW_LAYER
	bridge.add_child(_cool_shadow)
	cool_lamp.light_cull_mask |= COOL_SHADOW_LAYER


func _sync_pixel_shadow() -> void:
	var bridge: Node3D = world.player_depth_bridge
	var sprite: Sprite3D = bridge.actor_sprite
	var caster: Sprite3D = bridge.shadow_proxy
	_cool_shadow.visible = caster.visible
	if not caster.visible:
		return
	var camera: Camera3D = world.camera_3d
	var camera_basis := camera.global_basis.orthonormalized()
	# Unpitch the shadow card. Keep the live pose and use the same foot point,
	# so an overhead gameplay camera does not collapse the silhouette.
	var upright := Basis(camera_basis.x, Vector3.UP * SHADOW_CARD_HEIGHT_SCALE, bridge.body_reference_normal)
	var cast_basis := upright * camera_basis.transposed() * sprite.global_basis
	var contact: Vector2 = bridge.body_contact_local + bridge.viewport_offset - Vector2(bridge.render_viewport.size) * 0.5
	var local_foot := Vector3(contact.x, -contact.y, 0) * sprite.pixel_size
	var world_foot := sprite.to_global(local_foot)
	var front: Vector3 = bridge.body_reference_normal
	_place_shadow_caster(caster, warm_lamp, cast_basis, front, local_foot, world_foot)
	_place_shadow_caster(_cool_shadow, cool_lamp, cast_basis, front, local_foot, world_foot)


func _place_shadow_caster(caster: Sprite3D, lamp: Light3D, upright: Basis, front: Vector3,
		local_foot: Vector3, world_foot: Vector3) -> void:
	# Allow each side light a modest turn of its own caster so the art remains
	# legible at grazing angles. Limit yaw to keep the caster behind lit faces.
	var to_lamp := lamp.global_position - world_foot
	var right := Vector3.UP.cross(front)
	var yaw := clampf(atan2(right.dot(to_lamp), front.dot(to_lamp)), -MAX_SHADOW_YAW, MAX_SHADOW_YAW)
	var cast_basis := Basis(Vector3.UP, yaw) * upright
	caster.global_transform = Transform3D(cast_basis, world_foot - cast_basis * local_foot)


func _set_enabled(value: bool) -> void:
	if value == _enabled:
		return
	_enabled = value
	_surface.set_enabled(value)


func _process(delta: float) -> void:
	if not ready_world:
		return
	if _demo:
		_elapsed = fposmod(_elapsed + delta, DEMO_LENGTH)
		_update_demo()
	else:
		var direction := float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT))
		var amount := clampf(_sweep + direction * delta * 0.58, 0.0, 1.0)
		_apply_state(_facing, amount, move_toward(_door, _door_target, delta / 0.92))
	_surface.update()
	if _pixel_shadow_enabled:
		_sync_pixel_shadow()
	_update_hud()


func _update_demo() -> void:
	var sweep := 0.5 - 0.5 * cos(clampf(_elapsed / 4.0, 0.0, 1.0) * PI)
	var door := smoothstep(4.6, 5.6, _elapsed) * (1.0 - smoothstep(7.1, 8.15, _elapsed))
	_door_target = door
	var facing := ATLAS.Facing.DOWN
	if _elapsed >= 8.45 and _elapsed < 11.65:
		facing = ATLAS.Facing.LEFT
	elif _elapsed >= 11.65 and _elapsed < 15.15:
		facing = ATLAS.Facing.RIGHT
	if _elapsed >= 8.45:
		sweep = 0.5 + 0.5 * cos((_elapsed - 8.45) / (DEMO_LENGTH - 8.45) * PI)
	_apply_state(facing, sweep, door)


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 245
	add_child(_hud)
	var panel := PanelContainer.new()
	panel.position = Vector2(11, 11)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color(0.025, 0.045, 0.066, 0.88)
	backing.border_color = Color("65778a")
	backing.border_width_left = 2
	backing.content_margin_left = 8.0
	backing.content_margin_right = 9.0
	backing.content_margin_top = 6.0
	backing.content_margin_bottom = 6.0
	panel.add_theme_stylebox_override("panel", backing)
	_hud.add_child(panel)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 3)
	panel.add_child(stack)
	_label(stack, "Rei · 动态像素受光", 13, Color("eff5fa"))
	_status = _label(stack, "正在加载受光样板…", 11, Color("eac49e"))
	_label(stack, "1 正面   2 左侧   3 右侧   E 开关门   ←/→ 移灯", 10, Color("d7e2e9"))
	_label(stack, "空格 演示   T 明暗对照   C 近看   F1 隐藏提示   F5 重置", 10, Color("aabfcd"))


func _label(parent: Node, content: String, size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = content
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT.get_font())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label


func _update_hud() -> void:
	if not ready_world:
		return
	var pose_name := "正面"
	if _facing == ATLAS.Facing.LEFT:
		pose_name = "左侧"
	elif _facing == ATLAS.Facing.RIGHT:
		pose_name = "右侧"
	var door_name := "门开"
	if _door >= 0.999:
		door_name = "门关"
	elif _door > 0.001:
		door_name = "门移动中"
	_status.text = "%s  ·  %s  ·  %s  ·  %s" % ["两档受光" if _enabled else "平面受光", pose_name, door_name, "演示" if _demo else "手动"]


func _input(event: InputEvent) -> void:
	if not ready_world or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_1: _demo = false; _set_facing(ATLAS.Facing.DOWN)
		KEY_2: _demo = false; _set_facing(ATLAS.Facing.LEFT)
		KEY_3: _demo = false; _set_facing(ATLAS.Facing.RIGHT)
		KEY_E: _demo = false; _door_target = 1.0 if _door_target < 0.5 else 0.0
		KEY_LEFT, KEY_RIGHT: _demo = false
		KEY_SPACE: _demo = not _demo
		KEY_T: _demo = false; _set_enabled(not _enabled)
		KEY_C: set_detail_view(not _detail_view)
		KEY_F1: _hud.visible = not _hud.visible
		KEY_F5: rebuild()
		KEY_ESCAPE: get_tree().quit()
		_: return
	get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	_surface.clear()
