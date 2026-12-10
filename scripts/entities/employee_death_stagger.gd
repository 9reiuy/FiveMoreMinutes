extends "res://scripts/entities/enemy_death_stagger.gd"
## The feet and wound pose follow the same physical steps as the collision body.


func apply_body(copy: Node2D, screen_travel: Vector2, mirror: float) -> void:
	var step: Vector3 = STEPS[_step]
	var swing := sin(PI * _phase)
	var side := 1.0 if _step % 2 == 0 else -1.0
	var local := Vector2(screen_travel.x * mirror, screen_travel.y * 0.45)
	var reach := step.z * 0.28
	var stride := (2.0 * smoothstep(0, 1, _phase) - 1.0) * side * reach
	# Ease into the initial split and narrow the stance before the knees fold.
	stride *= smoothstep(0.0, 0.14, age) * (1.0 - smoothstep(1.30, DURATION, age))
	var left := copy.get_node(^"LeftFoot") as Sprite2D
	var right := copy.get_node(^"RightFoot") as Sprite2D
	left.position += local * stride + Vector2.UP * (3.4 * swing if side > 0 else 0.0)
	right.position -= local * stride
	right.position.y -= 3.4 * swing if side < 0 else 0.0
	var slump := sag()
	var pivot := copy.get_node(^"BodyPivot") as Node2D
	pivot.position += Vector2(local.x * (1.5 * swing + slump), 3.5 * slump - 1.4 * swing)
	pivot.rotation += local.x * (0.10 * swing + 0.13 * slump)
	var hand := pivot.get_node(^"RightHand") as Sprite2D
	hand.position += Vector2(-local.x * (2.2 + 2.0 * swing), -3.8 * swing + 2.0 * slump)
	hand.rotation += local.x * (0.24 * swing - 0.15 * slump)
