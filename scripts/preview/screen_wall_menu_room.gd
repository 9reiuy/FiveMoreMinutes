extends "res://scripts/preview/screen_wall_review.gd"

@export var floor_material: Material

func _setup_camera_and_lights() -> void:
	camera = $CompositionCamera16x9
	camera.make_current()
	var floor_mesh: MeshInstance3D = model.get_node("GroundAndBackdrop/Floor")
	floor_mesh.material_override = floor_material
	# The wet concrete continues past the original front edge, beneath the camera.
	floor_mesh.scale.z *= 1.7

func _ready() -> void:
	super._ready()
	for display in displays:
		# Allow the lowest CRTs to wash the concrete and the cables at their feet.
		var near_floor := 1.0 - smoothstep(1.9, 3.5, display.screen.global_position.y)
		display.spill_light.omni_range += 2.8 * near_floor
		var housing: MeshInstance3D = display.chassis.get_node("CC0_CRT_Chassis")
		for surface in housing.mesh.get_surface_count():
			var finish := housing.get_surface_override_material(surface).duplicate() as StandardMaterial3D
			finish.roughness = 0.50
			finish.metallic_specular = 0.34
			housing.set_surface_override_material(surface, finish)
