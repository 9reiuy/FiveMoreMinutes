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
		if part.mesh == null:
			continue
		for surf_i in part.mesh.get_surface_count():
			var s := part.get_active_material(surf_i) as StandardMaterial3D
			if s == null or s.emission_enabled or s.has_meta(&"_taxi_pbr_calibrated"):
				continue
			s.set_meta(&"_taxi_pbr_calibrated", true)
			var label := s.resource_name.to_lower()
			if label.contains("glazing") or label.contains("glass"):
				s.metallic = 0.14
				s.roughness = 0.11
				s.metallic_specular = 0.72
				s.clearcoat_enabled = true
				s.clearcoat = 0.86
				s.clearcoat_roughness = 0.05
			elif label.contains("yellow") or label.contains("livery") or label.contains("edge paint"):
				s.metallic = maxf(s.metallic, 0.28)
				s.roughness = minf(s.roughness, 0.50)
				s.metallic_specular = 0.54
				s.clearcoat_enabled = true
				s.clearcoat = 0.60
				s.clearcoat_roughness = 0.18
			elif label.contains("alloy") or label.contains("machined") or label.contains("skirt") or label.contains("bumper") or label.contains("headrest"):
				s.metallic = maxf(s.metallic, 0.56)
				s.roughness = minf(s.roughness, 0.44)
				s.metallic_specular = 0.56
			elif label.contains("rubber") or label.contains("webbing") or label.contains("leather"):
				s.metallic = 0.0
				s.roughness = maxf(s.roughness, 0.85)
				s.metallic_specular = 0.12
	var center := hull_bounds.get_center()
	model.position = -center
	hull_bounds.position -= center
	CARGO.load_trunk(model, animation)


func lower_front_seats(distance: float) -> void:
	var seats := model.find_child("UpholsteredSeats", true, false) as MeshInstance3D
	if seats != null:
		seats.position.y -= distance
