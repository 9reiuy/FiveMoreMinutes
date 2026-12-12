extends RefCounted

const DreamPlayer := preload("res://scripts/entities/dream_player.gd")
const ActorDisplay := preload("res://scripts/dream/dream_3d_actor_depth_bridge.gd")
const TaxiDriver := preload("res://scripts/preview/prologue_08_taxi/taxi_driver.gd")
const DepartureTaxi := preload("res://scripts/preview/rooftop_diner/diner_departure_taxi.gd")
const HANDOFF := 0.64

var _room: Node3D
var _taxi: DepartureTaxi
var _camera: Camera3D
var _player: CharacterBody3D
var _actor: DreamPlayer
var _display: ActorDisplay
var _driver: TaxiDriver
var _seat: Vector3
var _entry_hip: Vector3
var _entry_hands: Array[Vector3] = []
var _entry_feet: Array[Vector3] = []
var _seated := false


func setup(room: Node3D, taxi: DepartureTaxi) -> void:
	if is_instance_valid(_driver):
		return
	_room = room
	_taxi = taxi
	_camera = room.camera
	_player = room.player
	_actor = room.actor
	_display = room.display
	_seat = taxi.to_local(taxi.driver_seat_world())
	# Match the lowered upholstery and hip registration used inside the 0-8 cab.
	taxi.lower_front_seats(0.126)
	_driver = TaxiDriver.new()
	_driver.name = "DepartureDriver"
	_driver.hide()
	taxi.add_child(_driver)
	_driver.configure_story_seat(_seat)


func walk_to(world_feet: Vector3, world_facing: Vector3, delta: float) -> void:
	var previous := _player.position
	_player.global_position = world_feet
	var displacement := _player.position - previous
	var gait := Vector2.ZERO
	if delta > 0.0:
		gait = Vector2(displacement.x, displacement.z) * ActorDisplay.PIXELS_PER_WORLD_CELL / delta
	_room._present_actor(gait, delta, _screen_facing(world_feet, world_facing))


func board(progress: float, doorway_feet_world: Vector3, delta: float) -> void:
	var t := clampf(progress, 0.0, 1.0)
	if not _seated:
		_step_over_sill(minf(t, HANDOFF), doorway_feet_world, delta)
		if t < HANDOFF:
			return
		_handoff()

	var settle := smoothstep(HANDOFF, 1.0, t)
	_driver.seat_hip = _entry_hip.lerp(_seat, settle)
	_driver.seat_hip.y += 0.07 * sin(settle * PI)
	_driver.present(_camera, delta, 0.0, Vector2.ZERO, Vector2.ZERO)
	for i in 2:
		var reach := smoothstep(HANDOFF, 0.90 + 0.05 * i, t)
		var tuck := smoothstep(HANDOFF + 0.05 * i, 0.95 + 0.05 * i, t)
		_driver.hands[i].position = _entry_hands[i].lerp(_driver.hands[i].position, reach)
		_driver.feet[i].position = _entry_feet[i].lerp(_driver.feet[i].position, tuck)
	_sync_player_to_footwell()
	if t >= 0.96:
		_driver.constrain_to_cabin(_taxi.global_transform.affine_inverse())


func ride(delta: float, lift_power := 0.0) -> void:
	if not _seated:
		board(1.0, _taxi.driver_stand_world(), 0.0)
	var power := clampf(lift_power, 0.0, 1.0)
	_driver.seat_hip = _seat
	_driver.present(_camera, delta, 0.0, Vector2(0.0, power * 0.65), Vector2(0.0, power))
	_driver.constrain_to_cabin(_taxi.global_transform.affine_inverse())
	_sync_player_to_footwell()


const RIG := preload("res://scripts/story/humanoid_spine.gd")

func _step_over_sill(t: float, stand: Vector3, delta: float) -> void:
	var sill: Vector3 = _taxi.driver_sill_world()
	var seat_world := _taxi.to_global(_seat)
	var step := smoothstep(0.05, 0.48, t)
	var feet := stand.lerp(sill, step) + Vector3.UP * 0.055 * sin(step * PI)
	feet = feet.lerp(seat_world - Vector3.UP * 0.14, 0.74 * smoothstep(0.34, HANDOFF, t))
	var inward := sill - stand
	inward.y = 0.0
	var forward := _taxi.global_basis.z.normalized()
	var facing := inward.normalized().lerp(forward, smoothstep(0.30, HANDOFF, t))
	_player.global_position = feet
	_room._present_actor(Vector2.ZERO, delta, _screen_facing(feet, facing))

	RIG.sample(&"board_vehicle",t)
	var side := _screen_facing(feet,inward).x
	var chest := RIG.joint(&"chest")
	var leading := RIG.joint(&"foot_l")
	var trailing := RIG.joint(&"foot_r")
	_actor.body_pivot.position += Vector2(side*chest.x,chest.y)
	_actor.body_pivot.rotation += side*chest.z
	_actor.left_leg.position += Vector2(side*leading.x,leading.y)
	_actor.right_leg.position += Vector2(side*trailing.x,trailing.y)

func _handoff() -> void:
	# Match the same painted hip pixel on both sprites before the hands reach the wheel.
	_entry_hip = _taxi.to_local(_sprite_pixel_world(_actor.head_part, TaxiDriver.HIP_PIXEL))
	for hand in [_actor.left_hand_part, _actor.right_hand_part]:
		_entry_hands.append(_taxi.to_local(_sprite_pixel_world(hand, hand.get_rect().get_center())))
	for foot in [_actor.left_leg, _actor.right_leg]:
		_entry_feet.append(_taxi.to_local(_sprite_pixel_world(foot, foot.get_rect().get_center())))
	_player.velocity = Vector3.ZERO
	_player.collision_layer = 0
	_player.collision_mask = 0
	_player.get_node(^"Feet").set_deferred(&"disabled", true)
	_actor.hide()
	_display.set_room_presentation_active(false)
	_display.hide()
	_driver.show()
	_seated = true


func _sync_player_to_footwell() -> void:
	_player.global_position = (_driver.feet[0].global_position + _driver.feet[1].global_position) * 0.5


func _sprite_pixel_world(part: Sprite2D, pixel: Vector2) -> Vector3:
	var actor_pixel := _actor.to_local(part.to_global(pixel))
	return _display._actor_pixel_world_position(_camera, actor_pixel)


func _screen_facing(feet: Vector3, facing: Vector3) -> Vector2:
	var chest := feet + Vector3.UP * 0.55
	return _camera.unproject_position(chest).direction_to(_camera.unproject_position(chest + facing))
