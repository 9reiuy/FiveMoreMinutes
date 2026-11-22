extends RefCounted
## Visible surfaces share a stencil so only the vehicle's silhouette gets a border.
const RIM_SHADER := preload("res://shaders/dream3d/forklift_boarding_outline.gdshader")
const MODEL := preload("res://scripts/dream/props/mini_forklift_3d.gd")
const CAMERA_LAYER := preload("res://scripts/dream/render_layer_mask.gd").MAIN_CAMERA_OPTICS

static var _geometry: Dictionary[Mesh, Array] = {}
static var _mask_material: StandardMaterial3D
static var _rim_material: ShaderMaterial
var _parts: Array[MultiMeshInstance3D] = []
var highlighted := false


func _init(model: MODEL) -> void:
	if _mask_material == null:
		_mask_material = StandardMaterial3D.new()
		_mask_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mask_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# Add black without changing the scene colour. Write the whole mask even
		# when coplanar with the painted body; the visible rim still depth-tests.
		_mask_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mask_material.albedo_color = Color.BLACK
		_mask_material.disable_fog = true
		_mask_material.no_depth_test = true
		_mask_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mask_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_mask_material.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
		_mask_material.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
		_mask_material.stencil_reference = 1
		_rim_material = ShaderMaterial.new()
		_rim_material.shader = RIM_SHADER
		_rim_material.render_priority = 1
	_attach(model.body_mesh_instance)
	_attach(model.windshield_mesh_instance)
	for axle in model.drive_wheels:
		_attach(axle.get_child(0) as MeshInstance3D)


func set_highlighted(value: bool) -> void:
	if highlighted == value:
		return
	highlighted = value
	for part in _parts:
		if is_instance_valid(part):
			part.visible = value


func _attach(source: MeshInstance3D) -> void:
	if not _geometry.has(source.mesh):
		# Colour and UVs are immaterial to the mask. Merge the many paint
		# surfaces once and reuse the geometry for every forklift.
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = source.mesh.get_faces()
		var silhouette := ArrayMesh.new()
		silhouette.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_geometry[source.mesh] = [_instances(silhouette, 1), _instances(silhouette, 8)]
	var geometry: Array = _geometry[source.mesh]
	var mask := _make_part(&"BoardingMask", geometry[0], _mask_material)
	mask.hide()
	source.add_child(mask)
	mask.add_child(_make_part(&"BoardingRim", geometry[1], _rim_material))
	_parts.append(mask)


static func _make_part(node_name: StringName, batch: MultiMesh, material: Material) -> MultiMeshInstance3D:
	var part := MultiMeshInstance3D.new()
	part.name = node_name
	part.multimesh = batch
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	part.layers = CAMERA_LAYER
	return part


static func _instances(mesh: Mesh, count: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = count
	for index in count:
		batch.set_instance_transform(index, Transform3D.IDENTITY)
	return batch
