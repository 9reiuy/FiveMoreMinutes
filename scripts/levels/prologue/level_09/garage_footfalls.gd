extends AudioStreamPlayer3D

const SFX := preload("res://scripts/audio/sfx_manager.gd")
const METAL_STEP := preload("res://sfx/footsteps/footstep_steel.res")
const GAIT := preload("res://scripts/story/pixel_actor_gait.gd")
const STEP_SPACING := GAIT.PLANTED_WALK_DISTANCE / (DemoConfig.GAMEPLAY_PIXELS_PER_WORLD_UNIT * 2.0)
const MIN_STEP_GAP_USEC := 170000

var step_volume_db := -20.0
var _concrete := AudioStreamRandomizer.new()
var _distance_to_step := STEP_SPACING * .5
var _last_step_usec := -MIN_STEP_GAP_USEC


func _ready() -> void:
	bus = &"Characters"
	attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	max_distance = 36.0
	panning_strength = 0.65
	max_polyphony = 2
	_concrete.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	_concrete.random_pitch = 1.05
	for step in SFX.FOOTSTEP_STREAMS:
		_concrete.add_stream(_concrete.streams_count, step)


func begin_walk() -> void:
	_distance_to_step = STEP_SPACING * .5


func reset() -> void:
	stop()
	begin_walk()
	_last_step_usec = -MIN_STEP_GAP_USEC


func advance_walk(from: Vector3, to: Vector3) -> void:
	var movement := Vector2(to.x - from.x, to.z - from.z).length()
	if movement <= 0.0001:
		return
	_distance_to_step -= movement
	if _distance_to_step <= 0.0 and Time.get_ticks_usec() - _last_step_usec >= MIN_STEP_GAP_USEC:
		plant(to)
		_distance_to_step += STEP_SPACING


func plant(world_point: Vector3, on_sill := false, gain_db := 0.0) -> void:
	var contact: AudioStream = METAL_STEP if on_sill else _concrete
	if stream != contact:
		stream = contact
	global_position = world_point
	volume_db = step_volume_db + gain_db
	_last_step_usec = Time.get_ticks_usec()
	play()
