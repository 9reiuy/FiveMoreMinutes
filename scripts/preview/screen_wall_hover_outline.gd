extends Node3D
## One outline for the currently selected cabinet, in the television wall's camera.

const RIM_SHADER := preload("res://shaders/ui/screen_wall_hover_outline.gdshader")

var _silhouettes: Dictionary[Node3D, ArrayMesh] = {}
var _mask := MeshInstance3D.new()
var _rim := MultiMeshInstance3D.new()
var _rim_material := ShaderMaterial.new()
var _selected: Node3D


func configure(televisions: Node) -> void:
	hide()
	for television: Node3D in televisions.get_children():
		_silhouettes[television] = _build_silhouette(television)

	var mask_material := StandardMaterial3D.new()
	mask_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mask_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mask_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mask_material.albedo_color = Color.BLACK
	mask_material.disable_fog = true
	mask_material.no_depth_test = true
	mask_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mask_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mask_material.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	mask_material.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	mask_material.stencil_reference = 1
	mask_material.render_priority = -2
	_mask.material_override = mask_material
	_mask.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mask.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_mask)

	_rim_material.shader = RIM_SHADER
	# Depth clips against opaque objects. Translucent hair can still draw over the rim.
	_rim_material.render_priority = -1
	_rim.material_override = _rim_material
	_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rim.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.instance_count = 8
	for index in copies.instance_count:
		copies.set_instance_transform(index, Transform3D.IDENTITY)
	_rim.multimesh = copies
	add_child(_rim)
	if DisplayServer.get_name() != "headless" and not _silhouettes.is_empty():
		# Compile the transparent stencil passes during the first menu frame.
		_assign_shape(televisions.get_child(0))
		show()
		RenderingServer.frame_post_draw.connect(_finish_warmup, CONNECT_ONE_SHOT)


func show_for(television: Node3D) -> void:
	_selected = television
	_rim_material.set_shader_parameter("show_line", television != null)
	if television == null:
		hide()
		return
	_assign_shape(television)
	show()


func _finish_warmup() -> void:
	if _selected == null:
		hide()


func _assign_shape(television: Node3D) -> void:
	var shape := _silhouettes[television]
	_mask.mesh = shape
	_rim.multimesh.mesh = shape
	global_transform = television.global_transform


func _build_silhouette(television: Node3D) -> ArrayMesh:
	# Stencil the housing and glass together so the stroke follows their exterior.
	var vertices := PackedVector3Array()
	for path in [^"CC0_CRT_Chassis", ^"Screen"]:
		var part := television.get_node(path) as MeshInstance3D
		for vertex in part.mesh.get_faces():
			vertices.append(part.transform * vertex)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var silhouette := ArrayMesh.new()
	silhouette.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return silhouette
