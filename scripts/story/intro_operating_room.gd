extends Node3D

signal finished

const ROOMTONE := preload("res://sfx/story/operating_room/induction_roomtone.res")
const RELAY := preload("res://sfx/story/operating_room/induction_relay.res")
const SNAP := preload("res://sfx/story/operating_room/restraint_snap.res")
const FIXTURES := preload("res://scripts/dream/ceiling_fixture_visibility.gd")
const SHOT_LAYER := 1 << 17
const IRIS_RADIUS := 0.32
const SPOT_ENERGY := 4.6
const OPEN_TIME := 1.5
const CLOSE_TIME := 1.5
const RIP_TIME := 0.35
const STANDING_TIME := 1.96

@export var reversal := false
@onready var room := $Room
@onready var patient := $Rei
@onready var shot: Camera3D = $Room/Camera3D
@onready var spotlight: SpotLight3D = $Room/Lighting/SurgicalKey
@onready var iris: ColorRect = $Induction/Iris
@onready var dialogue := $DarkVoices

var _elapsed := 0.0
var _closing_at := -1.0
var _done := false
var _camera_origin: Vector3
var _lens_energies: Dictionary[StandardMaterial3D, float] = {}
var _lamp_power := -1.0
var _roomtone := AudioStreamPlayer.new()
var _foley := AudioStreamPlayer3D.new()
var _lamp_position: Vector3
var _chair_position: Vector3
var _previous_title: String


func _enter_tree() -> void:
	_previous_title = get_window().title


func _ready() -> void:
	# Keep the room's actual entry camera; disable its walkaround and TAB camera controls.
	room.process_mode = Node.PROCESS_MODE_DISABLED
	room.explorer.hide()
	get_window().title = _previous_title
	var chair: Node3D = room.get_node("MedicalEquipment/SurgicalChair")
	patient.configure_chair(chair)
	patient.pose(-1.0)
	_include_in_shot(chair)
	_include_in_shot(patient)
	var lamp: Node3D = room.get_node("Lighting/OverheadSurgicalBoom/LampOptics")
	_lamp_position = lamp.global_position
	_chair_position = chair.global_position + Vector3.UP * .85
	_include_in_shot(lamp)
	for part: GeometryInstance3D in lamp.find_children("*", "GeometryInstance3D", true, false):
		if part.is_in_group(FIXTURES.GROUP):
			# The six lenses are the on-camera source during this scene.
			part.remove_from_group(FIXTURES.GROUP)
			part.transparency = float(part.get_meta(FIXTURES.ORIGINAL_TRANSPARENCY, 0.0))
		var lens := part.material_override as StandardMaterial3D
		if lens != null and lens.emission_enabled:
			_lens_energies[lens] = lens.emission_energy_multiplier
	var mist := room.get_node("Lighting/SurgicalLightMist") as FogVolume
	mist.layers |= SHOT_LAYER
	var tarp := room.get_node("Architecture/EntryAndFloor/WaterproofFloorTarp") as MeshInstance3D
	tarp.layers |= SHOT_LAYER
	var floor_surface: MeshInstance3D = room.get_node("Architecture/ConcreteSlab")
	floor_surface.layers = SHOT_LAYER
	# Keep a dark, textured receiver for the body's contact shadow as it leaves the chair.
	var floor_finish := floor_surface.get_active_material(0).duplicate() as ShaderMaterial
	floor_finish.set_shader_parameter(&"base_tint", Color("393d42"))
	floor_finish.set_shader_parameter(&"finish_specular", 0.14)
	floor_finish.set_shader_parameter(&"damp_strength", 0.12)
	floor_surface.material_override = floor_finish
	shot.cull_mask = SHOT_LAYER
	spotlight.layers = SHOT_LAYER
	spotlight.light_cull_mask = SHOT_LAYER
	spotlight.shadow_caster_mask = SHOT_LAYER
	var room_env := room.get_node("Lighting/OperatingRoomEnvironment") as WorldEnvironment
	var dark := room_env.environment.duplicate() as Environment
	dark.background_color = Color.BLACK
	dark.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	dark.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	shot.environment = dark
	_camera_origin = shot.global_position
	shot.make_current()
	spotlight.global_position = Vector3(chair.global_position.x, spotlight.global_position.y, chair.global_position.z)
	spotlight.global_rotation = Vector3(-PI * 0.5, 0, 0)
	var across := shot.global_basis.x
	$DarkLeft.global_position = chair.global_position + Vector3.UP * 1.48 - across * 3.8
	$DarkRight.global_position = chair.global_position + Vector3.UP * 1.48 + across * 3.8
	_roomtone.stream = ROOMTONE
	_roomtone.bus = &"SFX"
	_roomtone.volume_db = -12.0
	add_child(_roomtone)
	# The room model is disabled. The active shot owns the two point contacts.
	_foley.bus = &"SFX"
	_foley.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_foley.max_distance = 36.0
	_foley.panning_strength = 1.25
	add_child(_foley)
	dialogue.setup(shot, $DarkLeft, $DarkRight, reversal, _stage_command)
	dialogue.run_cue(dialogue.first_line, &"on_start")
	_sample_picture()


func _include_in_shot(assembly: Node3D) -> void:
	for surface: GeometryInstance3D in assembly.find_children("*", "GeometryInstance3D", true, false):
		surface.layers |= SHOT_LAYER


func _process(delta: float) -> void:
	if _done:
		return
	var previous := _elapsed
	_elapsed += delta / maxf(0.001, Engine.time_scale)
	if reversal:
		if previous < 0.17 and _elapsed >= 0.17:
			_sound(SNAP, -6.0, 1.04)
		if previous < 0.33 and _elapsed >= 0.33:
			_sound(SNAP, -8.0, 0.87)
	var opening := RIP_TIME if reversal else OPEN_TIME
	if previous < opening and _elapsed >= opening:
		dialogue.show_line(dialogue.first_line)
	if not reversal or previous < STANDING_TIME:
		_sample_picture()
	# Even a fast reader sees Rei finish stepping down from the chair.
	if _closing_at >= 0.0 and _elapsed >= (STANDING_TIME if reversal else _closing_at + CLOSE_TIME):
		_finish_shot()


func _sample_picture() -> void:
	var radius: float
	if reversal:
		var rip := smoothstep(0.0, RIP_TIME, _elapsed)
		radius = lerpf(IRIS_RADIUS, 1.5, rip)
		iris.visible = _elapsed < RIP_TIME
		_set_lamp_power(1.0)
		# The recoil stays parallel to the table; its first frame shares the sleeping pose.
		var recoil := sin(PI * clampf(_elapsed / RIP_TIME, 0.0, 1.0)) * (1.0 - rip)
		shot.global_position = _camera_origin + Vector3(sin(_elapsed * 76.0), 0.0, sin(_elapsed * 58.0)) * (recoil * 0.026)
		patient.pose(_elapsed)
	else:
		var opened := smoothstep(0.0, OPEN_TIME, _elapsed)
		var closed := smoothstep(0.0, CLOSE_TIME, _elapsed - _closing_at) if _closing_at >= 0.0 else 0.0
		var breathing := sin((_elapsed - OPEN_TIME) * 1.4) * 0.003 * opened
		radius = (IRIS_RADIUS + breathing) * opened * (1.0 - closed)
		_set_lamp_power(opened * (1.0 - closed))
		_roomtone.volume_db = lerpf(-12.0, -60.0, closed)
	(iris.material as ShaderMaterial).set_shader_parameter(&"radius", radius)


func _set_lamp_power(fraction: float) -> void:
	if is_equal_approx(_lamp_power, fraction):
		return
	_lamp_power = fraction
	spotlight.light_energy = SPOT_ENERGY * fraction
	for lens in _lens_energies:
		lens.emission_energy_multiplier = _lens_energies[lens] * fraction


func _stage_command(command: String, args: PackedStringArray) -> void:
	if command != "beat" or args.is_empty():
		return
	match args[0]:
		"or_intro_topdown_spotlight_open", "or_ngplus_topdown_mask_rip_rei_stand":
			_roomtone.play()
		"or_intro_spotlight_close":
			_closing_at = _elapsed
			_sound(RELAY, -13.0)
		"route_to_chapter4_revenge_entry":
			_closing_at = _elapsed


func _sound(stream: AudioStream, db: float, pitch := 1.0) -> void:
	_foley.global_position = _lamp_position if stream == RELAY else _chair_position
	_foley.stream = stream
	_foley.pitch_scale = pitch
	_foley.volume_db = db
	_foley.play()


func _finish_shot() -> void:
	if _done:
		return
	_done = true
	set_process(false)
	dialogue.clear()
	_roomtone.stop()
	finished.emit()
