extends AudioStreamPlayer3D

const SFX := preload("res://scripts/audio/sfx_manager.gd")
const ROLL := preload("res://sfx/action_foley/office_chair_roll.res")
const MAX_ROLL_DB := -9.5
const MIN_ROLL_SPEED := 3.0

@onready var chair := get_parent() as RigidBody2D
var world: Node
var gain := 0.0
var last_push_frame := -1


func _ready() -> void:
	world = chair.get_parent()
	while world != null and not world.has_method(&"get_gameplay_world_position"):
		world = world.get_parent()
	stream = ROLL
	bus = &"Environment"
	attenuation_model = ATTENUATION_DISABLED
	panning_strength = SFX.PLAYER_FOLEY_PANNING
	max_distance = SFX.ACTION_FOLEY_DISTANCE
	set_physics_process(false)


func on_player_push() -> void:
	if is_instance_valid(world):
		last_push_frame = Engine.get_physics_frames()
		set_physics_process(true)


func stop_rolling() -> void:
	stop()
	gain = 0.0
	last_push_frame = -1
	set_physics_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED or what == NOTIFICATION_EXIT_TREE:
		stop_rolling()


func _physics_process(delta: float) -> void:
	# The gameplay canvas can be hidden while its 3D furniture is visible.
	if chair.freeze or not chair.visible:
		stop_rolling()
		return
	var speed := chair.linear_velocity.length()
	var recent_push := Engine.get_physics_frames() - last_push_frame <= 2
	if not playing:
		if not recent_push:
			stop_rolling()
			return
		if speed <= MIN_ROLL_SPEED:
			return
		gain = 0.05
	var target := clampf(pow(minf(speed / 72.0, 1.25), 0.60), 0.0, 1.0)
	gain = move_toward(gain, target, delta * (9.0 if target > gain else 6.0))
	if speed < MIN_ROLL_SPEED and gain < 0.24:
		stop_rolling()
		return
	global_position = world.get_gameplay_world_position(chair.global_position, 0.12)
	volume_db = MAX_ROLL_DB + linear_to_db(maxf(0.001, gain))
	pitch_scale = 0.86 + 0.23 * minf(1.0, speed / 90.0)
	if not playing:
		play()
