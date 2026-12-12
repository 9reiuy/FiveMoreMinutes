extends RefCounted

const GUN_CASE := preload("res://scenes/dream/props/M24GunCase.tscn")
const REBOUND := preload("res://resources/animation/taxi_tailgate_bounce.tres")
const LOADED_TRUNK_POSE := .425
const BOUNCE_DURATION := .83


class Tailgate extends RefCounted:
	const MAX_LIFT := deg_to_rad(17.0)
	const CASE_TRAVEL := .105
	const CASE_SLIDE_RATE := .78
	const SLIDE_START_ANGLE := deg_to_rad(1.4)
	const FULL_SLIDE_ANGLE := deg_to_rad(22.0)
	var _hinge: Node3D
	var _rest: float
	var _case: Node3D
	var _case_center_x: float

	func _init(hinge: Node3D, gun_case: Node3D) -> void:
		_hinge = hinge
		_rest = hinge.rotation.x
		_case = gun_case
		_case_center_x = gun_case.position.x

	# Signed fraction of travel, relative to the two physical end stops.
	func slide_fraction() -> float:
		return clampf((_case.position.x - _case_center_x) / CASE_TRAVEL, -1.0, 1.0)

	func case_anchor() -> Node3D:
		return _case

	func lid_anchor() -> Node3D:
		return _hinge

	func set_lift(amount: float) -> void:
		# The loaded hatch can lift clear of the case and return to this stop.
		var angle := _rest + MAX_LIFT * clampf(amount, 0.0, 1.0)
		if not is_equal_approx(_hinge.rotation.x, angle):
			_hinge.rotation.x = angle

	func set_case_shift(weight: float) -> void:
		_case.position.x = _case_center_x + CASE_TRAVEL * clampf(weight, -1.0, 1.0)

	func slide_case(steering_angle: float, delta: float) -> void:
		var amount := absf(steering_angle)
		if delta <= 0.0 or amount <= SLIDE_START_ANGLE:
			return
		var speed := CASE_SLIDE_RATE * smoothstep(SLIDE_START_ANGLE, FULL_SLIDE_ANGLE, amount)
		var outside_edge := _case_center_x - signf(steering_angle) * CASE_TRAVEL
		_case.position.x = move_toward(_case.position.x, outside_edge, speed * delta)


static func bounce_lift(age: float) -> float:
	return REBOUND.sample_baked(clampf(age / BOUNCE_DURATION, 0.0, 1.0))


static func load_trunk(taxi: Node3D, animation: AnimationPlayer) -> Tailgate:
	var gun_case := GUN_CASE.instantiate() as Node3D
	# Turn the long side along the car. The fitted angle follows the inner shelf and rear sill.
	var orientation := Basis(Vector3.RIGHT, deg_to_rad(14.0)) * Basis(Vector3.UP, PI * .5)
	gun_case.transform = Transform3D(orientation, Vector3(0.0, .710, -1.1783))
	taxi.add_child(gun_case)

	# The rear end of the case blocks the last part of the hatch travel.
	animation.play(&"Trunk")
	animation.seek(LOADED_TRUNK_POSE, true)
	animation.pause()
	var hinge := taxi.find_child("Trunk_Hinge", true, false) as Node3D
	return Tailgate.new(hinge, gun_case)
