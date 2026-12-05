extends RefCounted

const SCATTER := preload("res://scripts/levels/chapter_01/air_chase/chase_light_scatter.gdshader")

static func add(light: SpotLight3D, label: StringName, receiver: Vector3, footprint: Vector2,
		concentration: float, scattering: Color, source_radius := Vector2(.12,.10)) -> void:
	var distance := minf(light.position.distance_to(receiver),light.spot_range)
	var direction := -light.basis.z
	var fog := FogVolume.new()
	fog.name = label
	fog.transform = Transform3D(Basis(-light.basis.x,light.basis.y,direction),
		light.position+direction*distance*.50)
	fog.size = Vector3(footprint.x,footprint.y,distance)
	fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	var air := ShaderMaterial.new()
	air.shader = SCATTER
	air.set_shader_parameter(&"concentration",concentration)
	air.set_shader_parameter(&"scattering",scattering)
	air.set_shader_parameter(&"source_radius",source_radius)
	fog.material = air
	light.get_parent().add_child(fog,true)
