extends RefCounted
## Laboratory-only companion to the formal player's color capture.

const COVERAGE := preload("res://scripts/dream/character_coverage_material.gd")
const NORMALS := preload("res://scripts/testing/rei_pixel_light_normals.gd")
const CAPTURE_SHADER := preload("res://shaders/testing/rei_pixel_light_capture.gdshader")
const RESPONSE := preload("res://shaders/testing/rei_pixel_light_response.gdshaderinc")
const CARRIER := preload("res://shaders/dream3d/character_pixel_carrier.gdshaderinc")
const FORMAL_RESPONSE := "max(abs(dot(NORMAL, LIGHT)), 0.45)"
const FORMAL_LIGHT_POSITION := "if (reference_depth_enabled) { LIGHT_VERTEX = spatial_position; }"
const FRAGMENT_INCLUDE := '#include "res://shaders/dream3d/character_pixel_fragment.gdshaderinc"'
const CARRIER_INCLUDE := '#include "res://shaders/dream3d/character_pixel_carrier.gdshaderinc"'
const LAB_LIGHT_POSITION := """
	if (reference_depth_enabled) {
		// Both workshop lamps are in front of the character. Take their
		// light sample outside the volume that casts Rei's floor shadow.
		// Keep the actual sprite depth on the formal reference plane.
		LIGHT_VERTEX = spatial_position + mat3(VIEW_MATRIX) * reference_plane_normal * rei_receiver_clearance;
	}
"""
const NORMAL_READ := """
	if (rei_pixel_normals_enabled) {
		rei_normal_00 = rei_normal_texel(lo, texture_size, weights.x);
		rei_normal_10 = rei_normal_texel(vec2(hi.x, lo.y), texture_size, weights.y);
		rei_normal_01 = rei_normal_texel(vec2(lo.x, hi.y), texture_size, weights.z);
		rei_normal_11 = rei_normal_texel(hi, texture_size, weights.w);
	}
"""
const BODY_PARTS := [
	&"LeftFoot", &"RightFoot", &"BodyPivot", &"Head", &"SideBangs",
	&"Strand", &"CurvedStrand", &"LeftHand", &"RightHand",
]

static var _variants: Dictionary = {}

var band_threshold := 0.38
var shadow_level := 0.08
var key_level := 1.05
var receiver_clearance := 0.42

var _enabled := true
var _active := false
var _profile := Vector4(INF, INF, INF, INF)
var _bridge: Node
var _source_body: Node2D
var _viewport: SubViewport
var _normal_root: Node2D
var _head: Sprite2D
var _pairs: Array[Array] = []
var _materials: Dictionary = {}
var _draw_material := ShaderMaterial.new()
var _maps := NORMALS.new()


func bind(bridge: Node) -> void:
	if _bridge == bridge:
		return
	clear()
	_bridge = bridge
	update()


func set_enabled(value: bool) -> void:
	_enabled = value
	update()


func get_normal_capture() -> Texture2D:
	return _viewport.get_texture() if is_instance_valid(_viewport) else null


func update() -> void:
	if not is_instance_valid(_bridge):
		return
	if _viewport == null and not _prepare():
		return

	var profile := Vector4(band_threshold, shadow_level, key_level, receiver_clearance)
	if _profile != profile:
		_profile = profile
		for material: ShaderMaterial in _materials:
			material.set_shader_parameter(&"rei_band_threshold", profile.x)
			material.set_shader_parameter(&"rei_shadow_level", profile.y)
			material.set_shader_parameter(&"rei_key_level", profile.z)
			material.set_shader_parameter(&"rei_receiver_clearance", profile.w)

	if not _enabled or not is_instance_valid(_source_body) or not _source_body.visible:
		_set_active(false)
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return

	var color_view: SubViewport = _bridge.render_viewport
	var dirty := not _active
	if _viewport.size != color_view.size:
		_viewport.size = color_view.size
		dirty = true
	if _viewport.canvas_transform != color_view.canvas_transform:
		_viewport.canvas_transform = color_view.canvas_transform
		dirty = true
	var root_transform: Transform2D = _bridge.render_root.transform
	if _normal_root.transform != root_transform:
		_normal_root.transform = root_transform
		dirty = true
	for pair in _pairs:
		if _sync_part(pair[0], pair[1]):
			dirty = true
	_set_active(_head.texture != null and _head.visible)
	if dirty and _active:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func clear() -> void:
	_set_active(false)
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(&"rei_normal_capture", null)
		_assign_shader(material, _materials[material])
	_materials.clear()
	_pairs.clear()
	if is_instance_valid(_viewport):
		_viewport.free()
	_bridge = null
	_viewport = null
	_source_body = null
	_normal_root = null
	_head = null
	_profile = Vector4(INF, INF, INF, INF)


func _prepare() -> bool:
	var material: ShaderMaterial = _bridge.lit_material
	var edge := COVERAGE.get_edge(material) if material != null else null
	var view: SubViewport = _bridge.render_viewport
	if edge == null or view == null:
		return false
	var body: Node2D = _bridge.render_root.get_node_or_null(^"CharacterVisual")
	if body == null or not body.has_node(^"BodyPivot/Head/SideBangs/CurvedStrand"):
		return false

	var core_shader := _variant(material.shader)
	var edge_shader := _variant(edge.shader)
	if core_shader == null or edge_shader == null:
		return false
	_source_body = body
	_viewport = SubViewport.new()
	_viewport.name = "ReiSurfaceNormals"
	_viewport.size = view.size
	_viewport.disable_3d = true
	_viewport.transparent_bg = true
	_viewport.handle_input_locally = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_bridge.add_child(_viewport)
	_normal_root = Node2D.new()
	_normal_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_viewport.add_child(_normal_root)
	_draw_material.shader = CAPTURE_SHADER
	_copy_branch(body, _normal_root)

	_materials[material] = material.shader
	_materials[edge] = edge.shader
	_assign_shader(material, core_shader)
	_assign_shader(edge, edge_shader)
	COVERAGE.set_parameter(material, &"rei_normal_capture", _viewport.get_texture())
	return true


func _copy_branch(source: Node2D, parent: Node2D) -> void:
	var copy: Node2D
	if source is Sprite2D:
		var sprite := Sprite2D.new()
		sprite.material = _draw_material
		if source.name == &"Head":
			_head = sprite
		copy = sprite
	elif source is Polygon2D:
		var strip := Polygon2D.new()
		strip.material = _draw_material
		strip.polygons = source.polygons
		copy = strip
	else:
		copy = Node2D.new()
	copy.name = source.name
	copy.show_behind_parent = source.show_behind_parent
	parent.add_child(copy)
	_pairs.append([source, copy])
	for child in source.get_children():
		if child is Node2D and child.name in BODY_PARTS:
			_copy_branch(child, copy)


func _sync_part(source: Node2D, copy: Node2D) -> bool:
	if not is_instance_valid(source):
		copy.hide()
		return true
	var dirty := copy.transform != source.transform or copy.visible != source.visible \
		or copy.z_index != source.z_index or copy.z_as_relative != source.z_as_relative
	if dirty:
		copy.transform = source.transform
		copy.visible = source.visible
		copy.z_index = source.z_index
		copy.z_as_relative = source.z_as_relative
	if source is Sprite2D and copy is Sprite2D:
		var baked := _maps.map_for(source.name, source.texture)
		if copy.texture != baked or copy.offset != source.offset or copy.centered != source.centered \
			or copy.flip_h != source.flip_h or copy.flip_v != source.flip_v:
			copy.texture = baked
			copy.offset = source.offset
			copy.centered = source.centered
			copy.flip_h = source.flip_h
			copy.flip_v = source.flip_v
			dirty = true
	elif source is Polygon2D and copy is Polygon2D:
		var baked := _maps.map_for(source.name, source.texture)
		if copy.texture != baked or copy.polygon != source.polygon or copy.uv != source.uv:
			copy.texture = baked
			copy.polygon = source.polygon
			copy.uv = source.uv
			dirty = true
	return dirty


func _set_active(value: bool) -> void:
	if _active == value:
		return
	_active = value
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(&"rei_pixel_normals_enabled", _active)


static func _assign_shader(material: ShaderMaterial, shader: Shader) -> void:
	var values := {}
	for uniform in material.shader.get_shader_uniform_list():
		var key: StringName = uniform.name
		if not String(key).begins_with("rei_"):
			var value: Variant = material.get_shader_parameter(key)
			if value != null:
				values[key] = value
	material.shader = shader
	for key in values:
		material.set_shader_parameter(key, values[key])


static func _variant(original: Shader) -> Shader:
	if _variants.has(original):
		return _variants[original]
	if original == null or not original.code.contains(CARRIER_INCLUDE) \
		or not original.code.contains(FORMAL_LIGHT_POSITION) \
		or not CARRIER.code.contains(FORMAL_RESPONSE):
		push_error("Rei light lab could not attach to the formal character carrier")
		return null
	# Reuse the current coverage, alpha cutoff, depth and per-light rim paths.
	# Both shaders are specialized once, independent of the render loop.
	var shared := CARRIER.code.replace("void light() {", RESPONSE.code + "\nvoid light() {")
	shared = shared.replace(FORMAL_RESPONSE + " * character_light_scale",
		"rei_light_response(NORMAL, LIGHT, VIEW_MATRIX) * character_light_scale")
	var source := original.code.replace(CARRIER_INCLUDE, shared)
	source = source.replace(FRAGMENT_INCLUDE, FRAGMENT_INCLUDE + NORMAL_READ)
	var variant := Shader.new()
	variant.code = source.replace(FORMAL_LIGHT_POSITION, LAB_LIGHT_POSITION)
	_variants[original] = variant
	return variant
