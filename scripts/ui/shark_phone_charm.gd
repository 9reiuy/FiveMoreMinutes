extends "res://scripts/ui/phone_charm.gd"
## The lift point is the seam above the shark's cheek.

const SHARK := preload("res://art/ui/shark_phone_charm.res")


func _init() -> void:
	super()
	rim_section = PackedVector2Array([
		Vector2(-.171,.055), Vector2(-.158,.0175), Vector2(-.143,.0175),
		Vector2(-.132,0), Vector2(-.028,0), Vector2(-.017,.0155),
		Vector2(.018,.0155), Vector2(.031,.0525)])
	pendant.name = "PaintedShark"
	pendant.mesh = SHARK
	pendant.position = Vector3(0, -.018, 0)
	pendant.basis = Basis(Vector3.UP, deg_to_rad(169)) * Basis(Vector3.BACK, deg_to_rad(67))
	pendant.scale = Vector3.ONE * .47
