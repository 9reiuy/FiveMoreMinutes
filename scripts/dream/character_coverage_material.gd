extends RefCounted
## Both passes are owned by the same actor, including live pose and lighting state.
const CORE := preload("res://shaders/dream3d/character_lit_pixel_carrier.gdshader")
const EDGE := preload("res://shaders/dream3d/character_lit_pixel_edge.gdshader")


static func create() -> ShaderMaterial:
	var body := ShaderMaterial.new()
	var edge := ShaderMaterial.new()
	body.shader = CORE
	edge.shader = EDGE
	edge.set_meta(&"character_coverage_edge", true)
	body.next_pass = edge
	return body


static func get_edge(material: ShaderMaterial) -> ShaderMaterial:
	var edge := material.next_pass as ShaderMaterial
	return edge if edge != null and edge.has_meta(&"character_coverage_edge") else null


static func duplicate_material(material: ShaderMaterial) -> ShaderMaterial:
	var copy := material.duplicate() as ShaderMaterial
	var edge := get_edge(material)
	if edge != null:
		copy.next_pass = edge.duplicate() as ShaderMaterial
	return copy


static func set_parameter(material: ShaderMaterial, key: StringName, value: Variant) -> void:
	material.set_shader_parameter(key, value)
	var edge := get_edge(material)
	if edge != null:
		edge.set_shader_parameter(key, value)
