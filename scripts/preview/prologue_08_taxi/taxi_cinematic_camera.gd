extends RefCounted
## Looks into the windshield from the cab's own centerline throughout the ride.

const FLIGHT_EYE := Vector3(0.0, 2.04, 4.95)
const FLIGHT_TARGET := Vector3(0.0, 0.10, 0.13)
const FLIGHT_FOV := 18.75
const STOP_EYE := Vector3(0.0, 2.16, 5.80)
const STOP_TARGET := Vector3(0.0, 0.00, 0.13)
const STOP_FOV := 33.0

var _stop_weight := 0.0


func update(rig: Node3D, camera: Camera3D, art: Node3D, delta: float, at_stop: bool) -> void:
	var target_weight := 1.0 if at_stop else 0.0
	var blend := 1.0 - exp(-3.8 * delta) if delta > 0.0 else 1.0
	_stop_weight = lerpf(_stop_weight, target_weight, blend)

	# Ease the framing, but inherit the cab's pose immediately through each turn.
	var eye := art.to_global(FLIGHT_EYE.lerp(STOP_EYE, _stop_weight))
	var aim := art.to_global(FLIGHT_TARGET.lerp(STOP_TARGET, _stop_weight))
	rig.global_transform = Transform3D(Basis.looking_at(aim - eye, Vector3.UP), eye)
	camera.fov = lerpf(FLIGHT_FOV, STOP_FOV, _stop_weight)
