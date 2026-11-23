extends "res://scripts/preview/screen_wall_review.gd"

const HOVER_OUTLINE := preload("res://scripts/preview/screen_wall_hover_outline.gd")

@export var floor_material: Material
var hover_outline: HOVER_OUTLINE

func _setup_camera_and_lights() -> void:
	camera = $CompositionCamera16x9
	camera.make_current()
	var floor_mesh: MeshInstance3D = model.get_node("GroundAndBackdrop/Floor")
	floor_mesh.material_override = floor_material
	# The wet concrete continues past the original front edge, beneath the camera.
	floor_mesh.scale.z *= 1.7

func _ready() -> void:
	super._ready()
	hover_outline = HOVER_OUTLINE.new()
	hover_outline.name = "TelevisionHoverOutline"
	add_child(hover_outline)
	hover_outline.configure(model.get_node("Televisions"))
	_warm_selected_screen()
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


func _set_hovered(next: Node3D) -> void:
	if next == hovered:
		return
	super._set_hovered(next)
	hover_outline.show_for(next.chassis if next != null else null)


func _warm_selected_screen() -> void:
	if DisplayServer.get_name() == "headless" or displays.is_empty():
		return
	var screen: MeshInstance3D = displays[0].screen
	var warmup := MeshInstance3D.new()
	var material := ShaderMaterial.new()
	material.shader = DISPLAY.SELECTED_CRT_SHADER
	warmup.mesh = screen.mesh
	warmup.material_override = material
	warmup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	warmup.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	screen.add_child(warmup)
	RenderingServer.frame_post_draw.connect(warmup.queue_free, CONNECT_ONE_SHOT)
