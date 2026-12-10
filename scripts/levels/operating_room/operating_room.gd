extends Node3D

const KIT := preload("res://scripts/levels/operating_room/operating_room_kit.gd")
const SHELL := preload("res://scripts/levels/operating_room/operating_room_shell.gd")
const LIGHTING := preload("res://scripts/levels/operating_room/operating_room_lighting.gd")
const CENTERPIECE := preload("res://scripts/levels/operating_room/operating_room_centerpiece.gd")
const STATIONS := preload("res://scripts/levels/operating_room/operating_room_stations.gd")
const ACTOR := preload("res://scenes/story/pixel_actor.tscn")
const FONT := preload("res://scripts/ui/crisp_interaction_font.gd")

const ENTRY_CAMERA := Vector3(4.20, 4.04, 8.79)
const ENTRY_FOCUS := Vector3(-0.34, 1.57, -0.80)
const OVERVIEW_CAMERA := Vector3(5.9, 10.8, 10.6)
const OVERVIEW_FOCUS := Vector3(0.0, 0.45, 0.0)

@export var show_controls := true

@onready var camera: Camera3D = $Camera3D
@onready var entry: Marker3D = $Entry

var explorer: CharacterBody3D
var actor: PixelActorPerformance
var _controls: CanvasLayer
var _camera_target := 0.0
var _camera_mix := 0.0
var _walking := false


func _ready() -> void:
	get_window().title = "Five More Minutes · 手术室"
	var kit := KIT.new()
	SHELL.build(kit.group(self, "Architecture", Vector3.ZERO), kit)
	var equipment: Node3D = kit.group(self, "MedicalEquipment", Vector3.ZERO)
	CENTERPIECE.build(equipment, kit)
	STATIONS.build(equipment, kit)
	LIGHTING.build(kit.group(self, "Lighting", Vector3.ZERO), kit)
	_build_collisions()
	_update_camera()
	_spawn_explorer()
	_build_controls()


func _spawn_explorer() -> void:
	explorer = CharacterBody3D.new()
	explorer.name = "Explorer"
	explorer.floor_snap_length = 0.20
	add_child(explorer)
	explorer.global_position = entry.global_position
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.235
	capsule.height = 0.92
	var capsule_body := CollisionShape3D.new()
	capsule_body.shape = capsule
	capsule_body.position.y = capsule.height * 0.5
	explorer.add_child(capsule_body)
	actor = ACTOR.instantiate()
	actor.skin = PixelActorPerformance.Costume.SCIENTIST_A
	actor.face_away = true
	explorer.add_child(actor)


func _build_collisions() -> void:
	var collision := StaticBody3D.new()
	collision.name = "RoomCollision"
	add_child(collision)
	var obstacle_layout := {
		"Floor": [Vector3(0, -0.14, 1.61), Vector3(11.35, 0.28, 12.03)],
		"BackWall": [Vector3(0, 1.45, -4.38), Vector3(11.6, 2.9, 0.24)],
		"LeftWall": [Vector3(-5.62, 1.45, 1.56), Vector3(0.20, 2.9, 12.05)],
		"RightWall": [Vector3(5.62, 1.45, 1.56), Vector3(0.20, 2.9, 12.05)],
		"Threshold": [Vector3(0, 1.1, 7.48), Vector3(11.6, 2.20, 0.18)],
		"LeftEntryReturn": [Vector3(-2.44, 0.36, 5.02), Vector3(6.26, 0.72, 0.18)],
		"RightEntryReturn": [Vector3(4.76, 0.54, 5.02), Vector3(1.70, 1.08, 0.18)],
		"SurgicalChair": [Vector3(0.50, 0.55, 0.062), Vector3(1.23, 1.10, 2.60)],
		"ScannerFoot": [Vector3(1.54, 0.85, -2.98), Vector3(2.18, 1.7, 1.18)],
		"PreparationBench": [Vector3(-3.07, 0.61, -2.26), Vector3(2.32, 1.22, 0.93)],
		"SupplyCabinet": [Vector3(-4.65, 1.03, -3.74), Vector3(0.94, 2.06, 0.73)],
		"MonitoringBench": [Vector3(3.82, 0.67, -2.73), Vector3(1.69, 1.34, 1.25)],
		"InstrumentCart": [Vector3(2.90, 0.54, 0.02), Vector3(1.06, 1.08, 0.97)],
		"InfusionStand": [Vector3(-0.94, 0.75, -1.57), Vector3(0.36, 1.5, 0.36)],
		"PumpStand": [Vector3(-1.55, 0.75, -2.04), Vector3(0.36, 1.5, 0.36)],
		"AisleBarrier": [Vector3(-3.96, 0.49, 1.30), Vector3(2.04, 0.98, 0.20)],
		"BarrierReturn": [Vector3(-4.96, 0.49, 0.64), Vector3(0.20, 0.98, 1.34)],
		"ParkedStand": [Vector3(4.71, 0.65, 2.00), Vector3(0.68, 1.30, 0.68)],
		"PrepStool": [Vector3(-2.63, 0.30, -0.57), Vector3(0.68, 0.60, 0.68)],
		"CylinderCart": [Vector3(-4.85, 0.77, 2.59), Vector3(1.02, 1.54, 0.68)],
	}
	for obstacle: String in obstacle_layout:
		var size := BoxShape3D.new()
		size.size = obstacle_layout[obstacle][1]
		var shape := CollisionShape3D.new()
		shape.name = obstacle
		shape.shape = size
		shape.position = obstacle_layout[obstacle][0]
		collision.add_child(shape)


func _build_controls() -> void:
	_controls = CanvasLayer.new()
	_controls.name = "Controls"
	add_child(_controls)
	var label := Label.new()
	label.text = "WASD 移动   TAB 切换机位   F5 回到入口"
	label.add_theme_font_override(&"font", FONT.get_font())
	label.add_theme_font_size_override(&"font_size", 10)
	label.add_theme_color_override(&"font_color", Color(0.72, 0.79, 0.77, 0.9))
	label.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override(&"shadow_offset_x", 1)
	label.add_theme_constant_override(&"shadow_offset_y", 1)
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	label.offset_left = 13.0
	label.offset_bottom = -8.0
	label.offset_top = -23.0
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls.add_child(label)
	_controls.visible = show_controls


func _physics_process(delta: float) -> void:
	if explorer == null:
		return
	var keyboard := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var horizontal := camera.global_basis.x
	horizontal.y = 0.0
	horizontal = horizontal.normalized()
	var forward := Vector3.UP.cross(horizontal)
	var motion := (horizontal * keyboard.x - forward * keyboard.y) * 2.85
	explorer.velocity.x = motion.x
	explorer.velocity.z = motion.z
	if not explorer.is_on_floor():
		explorer.velocity.y -= 18.0 * delta
	explorer.move_and_slide()
	if keyboard.length_squared() > 0.02:
		if absf(keyboard.x) > 0.1:
			actor.face_right = keyboard.x > 0.0
		if absf(keyboard.y) > 0.1:
			actor.face_away = keyboard.y < 0.0
	var moves := Vector2(explorer.get_real_velocity().x, explorer.get_real_velocity().z).length_squared() > 0.08
	if moves != _walking:
		actor.play(&"walk" if moves else &"idle")
		_walking = moves


func _process(delta: float) -> void:
	if is_equal_approx(_camera_mix, _camera_target):
		return
	_camera_mix = move_toward(_camera_mix, _camera_target, delta * 1.55)
	_update_camera()


func _update_camera() -> void:
	var weight := smoothstep(0.0, 1.0, _camera_mix)
	camera.position = ENTRY_CAMERA.lerp(OVERVIEW_CAMERA, weight)
	camera.look_at(ENTRY_FOCUS.lerp(OVERVIEW_FOCUS, weight))
	camera.fov = lerpf(42.0, 37.0, weight)
	$Architecture/Ceiling.visible = _camera_mix < 0.055


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_TAB:
			_camera_target = 1.0 - _camera_target
		KEY_F5:
			explorer.global_position = entry.global_position
			explorer.velocity = Vector3.ZERO
			_camera_target = 0.0
		KEY_ESCAPE:
			get_tree().quit()
