extends Node3D
## The parked and drivable taxis share the Chapter One rescue cab and cargo.
const CAB := preload("res://art/h06_upper_dock/rescue_taxi.res")
const CARGO := preload("res://scripts/levels/chapter_01/rescue_taxi_cargo.gd")

var model: Node3D
var hull_bounds: AABB


func _ready() -> void:
	model = CAB.instantiate() as Node3D
	model.name = "RescueTaxi"
	add_child(model)
	var animation := model.find_children("*", "AnimationPlayer", true, false).front() as AnimationPlayer
	for door in [&"Gullwing", &"PassengerDoor"]:
		animation.play(door)
		animation.seek(0.0, true)
		animation.pause()

	# Measure in the model's axes before the gun case raises the rear hatch.
	var model_inverse := model.global_transform.affine_inverse()
	var first := true
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var piece := (model_inverse * part.global_transform) * part.get_aabb()
		hull_bounds = piece if first else hull_bounds.merge(piece)
		first = false
	var center := hull_bounds.get_center()
	model.position = -center
	hull_bounds.position -= center
	CARGO.load_trunk(model, animation)
