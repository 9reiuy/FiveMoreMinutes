extends "res://scripts/ui/phone_charm.gd"

const COW := preload("res://art/ui/polish_cow_charm.res")


func _init() -> void:
	super()
	cord_length = .245
	# Depth and bevel of the silver handset's right keypad rail.
	rim_section = PackedVector2Array([
		Vector2(-.105,.020), Vector2(-.093,0),
		Vector2(.063,0), Vector2(.075,.020)])
	pendant.name = "PaintedCow"
	pendant.mesh = COW
	pendant.set_instance_shader_parameter(&"lcd_bounce", .22)
	pendant.position = Vector3(0, -.018, 0)
	pendant.basis = Basis(Vector3.BACK, deg_to_rad(-5)) * Basis(Vector3.UP, deg_to_rad(-20))
	pendant.scale = Vector3.ONE * .49
