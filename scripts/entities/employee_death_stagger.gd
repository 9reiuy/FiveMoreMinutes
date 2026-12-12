extends "res://scripts/entities/enemy_death_stagger.gd"
## The feet and wound pose follow the same physical steps as the collision body.


const RIG := preload("res://scripts/story/humanoid_spine.gd")

func apply_body(copy: Node2D, screen_travel: Vector2, mirror: float) -> void:
	RIG.sample(&"stagger_bleed", age)
	var local := Vector2(screen_travel.x * mirror, screen_travel.y * 0.45)
	var left := copy.get_node(^"LeftFoot") as Sprite2D
	var right := copy.get_node(^"RightFoot") as Sprite2D
	var left_step := RIG.joint(&"foot_l")
	var right_step := RIG.joint(&"foot_r")
	left.position += local * left_step.x + Vector2.DOWN * left_step.y
	right.position += local * right_step.x + Vector2.DOWN * right_step.y
	var pivot := copy.get_node(^"BodyPivot") as Node2D
	var chest := RIG.joint(&"chest")
	pivot.position += Vector2(local.x * chest.x, chest.y)
	pivot.rotation += local.x * chest.z
	var hand := pivot.get_node(^"RightHand") as Sprite2D
	var brace := RIG.joint(&"hand_r")
	hand.position += Vector2(local.x * brace.x, brace.y)
	hand.rotation += local.x * brace.z
