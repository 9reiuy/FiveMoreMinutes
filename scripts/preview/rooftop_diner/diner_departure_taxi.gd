extends "res://scripts/levels/prologue/rescue_taxi.gd"
## The occupied bay in 0-7 uses the same gullwing and driver position as the flying cab.

const BOOST := preload("res://scripts/levels/taxi_boost_exhaust.gd")
const DRIVER_HIP := Vector3(0.318, -0.121, -0.132)
const MODEL_DOOR_SILL := Vector3(1.02, 0.38, 0.22)
const DOOR_OPEN_TIME := 1.60
const DOOR_CLIP := &"berth/DriverDoor"

var berth_blocker: CollisionShape3D
var _door: AnimationPlayer
var _door_fraction := -1.0
var _exhaust: TaxiBoostExhaust
var _parked: Transform3D
var _airborne := false


func driver_sill_world() -> Vector3:
	return model.to_global(MODEL_DOOR_SILL)


func driver_stand_world() -> Vector3:
	var sill := to_local(driver_sill_world())
	# The hull rests 14 cm above the deck on the parking shoes.
	return to_global(Vector3(sill.x + 0.48, hull_bounds.position.y - 0.14 + 0.018, sill.z + 0.06))


func driver_seat_world() -> Vector3:
	return to_global(DRIVER_HIP)


func begin_departure() -> void:
	if _door != null:
		return
	_parked = transform
	_door = model.find_children("*", "AnimationPlayer", true, false).front() as AnimationPlayer
	var driver_clip := _door.get_animation(&"Gullwing").duplicate() as Animation
	# Preserve the passenger door and the already posed cargo hatch.
	for i in range(driver_clip.get_track_count() - 1, -1, -1):
		if not String(driver_clip.track_get_path(i)).contains("Left"):
			driver_clip.remove_track(i)
	var library := AnimationLibrary.new()
	library.add_animation(&"DriverDoor", driver_clip)
	_door.add_animation_library(&"berth", library)
	_door.play(DOOR_CLIP)
	_door.seek(0.0, true)
	_door.pause()
	_door_fraction = 0.0
	_exhaust = BOOST.mount(self, BOOST.DEFAULT_REAR_OUTLET, BOOST.FLIGHT_SPILL_RANGE)


func set_driver_door(fraction: float) -> void:
	begin_departure()
	var t := clampf(fraction, 0.0, 1.0)
	if not is_equal_approx(_door_fraction, t):
		_door.seek(DOOR_OPEN_TIME * t, true)
		_door_fraction = t


func set_takeoff(fraction: float) -> void:
	begin_departure()
	var t := clampf(fraction, 0.0, 1.0)
	# Rise over the neighboring cab before the nose crosses the end of this bay.
	var lift := 2.60 * smoothstep(0.0, 0.35, t) - 0.12 * smoothstep(0.32, 0.47, t)
	var run := clampf((t - 0.32) / 0.68, 0.0, 1.0)
	# Hand off on the open part of the turn, before the next tower's overhang.
	var u := 0.54 * run * run
	# Tangent of a quadratic arc from the nose (+Z) into the street (+X).
	var offset := Vector3(14.0 * u * u, lift + 1.62 * u, 13.0 * u * (2.0 - u))
	var yaw := atan2(14.0 * u, 13.0 * (1.0 - u))
	var lean := sin(PI * u)
	var attitude := Vector3(-deg_to_rad(4.0) * lean, yaw, -deg_to_rad(6.0) * lean)
	transform = _parked * Transform3D(Basis.from_euler(attitude), offset)
	var airborne := t > 0.13
	if airborne != _airborne:
		_airborne = airborne
		if is_instance_valid(berth_blocker):
			berth_blocker.set_deferred(&"disabled", airborne)
	_exhaust.set_power(0.17 * smoothstep(0.04, 0.30, t) + 0.52 * smoothstep(0.36, 0.83, t))
