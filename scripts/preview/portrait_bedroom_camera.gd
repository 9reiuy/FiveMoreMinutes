extends Camera3D
## Retired with the illustrated bedroom on 2026-12-05. The scene and art stay in the project and are not a formal entry.
## Orbit the reference framing without altering the saved portrait lens or furniture.
const PIVOT := Vector3(-1.55, 0.78, 1.75)

@onready var portrait: Transform3D = transform
var orbit := Vector2.ZERO
var distance_ratio := 1.0

func _unhandled_input(event: InputEvent) -> void:
	if not is_current():
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		orbit.x = clampf(orbit.x - event.relative.x * 0.006, -0.20, 0.20)
		orbit.y = clampf(orbit.y - event.relative.y * 0.004, -0.12, 0.20)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				distance_ratio = maxf(0.53, distance_ratio / 1.10)
			MOUSE_BUTTON_WHEEL_DOWN:
				distance_ratio = minf(1.0, distance_ratio * 1.10)
			_:
				return
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		orbit = Vector2.ZERO
		distance_ratio = 1.0
	else:
		return
	var turn := Basis(Vector3.UP, orbit.x) * Basis(portrait.basis.x, orbit.y)
	transform = Transform3D(turn * portrait.basis, PIVOT + turn * (portrait.origin - PIVOT) * distance_ratio)
	get_viewport().set_input_as_handled()
