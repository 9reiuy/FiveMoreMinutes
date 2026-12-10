extends RefCounted
## Meter-scale primitives and finishes for the operating room.

const SURFACE := preload("res://scripts/levels/operating_room/operating_room_surface.gdshader")
const TRANSLUCENT := preload("res://scripts/levels/operating_room/operating_room_translucent.gdshader")
const CONCRETE_MAPS := [
	preload("res://art/Dream/CC0/PolyHavenResearch/concrete_floor_worn_001_Diffuse.res"),
	preload("res://art/Dream/CC0/PolyHavenResearch/concrete_floor_worn_001_nor_gl.res"),
	preload("res://art/Dream/CC0/PolyHavenResearch/concrete_floor_worn_001_Rough.res"),
]
const PLASTER_MAPS := [
	preload("res://art/Dream/CC0/PolyHavenResearch/plastered_wall_05_Diffuse.res"),
	preload("res://art/Dream/CC0/PolyHavenResearch/plastered_wall_05_nor_gl.res"),
	preload("res://art/Dream/CC0/PolyHavenResearch/plastered_wall_05_Rough.res"),
]

enum Detail { STONE, ENAMEL, BRUSHED, LEATHER, CLOTH, RUBBER, PAPER }

const FINISHES := {
	&"floor": {
		"color": "6b7471", "map": Detail.STONE, "roughness": 0.79, "relief": 0.37,
		"base_map": &"concrete", "map_weight": 0.75, "world": true, "slab": true, "damp": 0.39,
	},
	&"wet_floor": {
		"color": "646969", "map": Detail.STONE, "roughness": 0.77, "specular": 0.22, "relief": 0.46,
		"base_map": &"concrete", "map_weight": 0.85, "world": true, "slab": true, "damp": 0.83,
	},
	&"wall": {
		"color": "808484", "map": Detail.ENAMEL, "roughness": 0.74, "relief": 0.26,
		"base_map": &"plaster", "map_weight": 0.42, "world": true, "wear": 0.13,
	},
	&"wall_dark": {
		"color": "575d5e", "map": Detail.ENAMEL, "roughness": 0.80, "relief": 0.26,
		"base_map": &"plaster", "map_weight": 0.50, "world": true, "wear": 0.14,
	},
	&"concrete": {
		"color": "737777", "map": Detail.STONE, "roughness": 0.87, "relief": 0.50,
		"base_map": &"concrete", "map_weight": 0.77, "world": true,
	},
	&"metal": {"color": "747d76", "map": Detail.BRUSHED, "roughness": 0.53, "metallic": 0.33, "specular": 0.41, "wear": 0.22},
	&"steel": {"color": "a2aaa5", "map": Detail.BRUSHED, "roughness": 0.40, "metallic": 0.54, "specular": 0.47, "relief": 0.22},
	&"dark_metal": {"color": "485153", "map": Detail.BRUSHED, "roughness": 0.61, "metallic": 0.25, "wear": 0.19},
	&"black": {"color": "292f2e", "map": Detail.ENAMEL, "roughness": 0.83, "relief": 0.22, "wear": 0.10},
	&"rubber": {"color": "333b39", "map": Detail.RUBBER, "roughness": 0.90, "relief": 0.25},
	&"paint": {"color": "535c5a", "map": Detail.ENAMEL, "roughness": 0.70, "wear": 0.42},
	&"off_white": {"color": "adb8af", "map": Detail.ENAMEL, "roughness": 0.74, "wear": 0.15},
	&"plastic": {"color": "697b74", "map": Detail.RUBBER, "roughness": 0.74, "relief": 0.23},
	&"upholstery": {"color": "747f7e", "map": Detail.LEATHER, "roughness": 0.63, "specular": 0.35, "relief": 0.55},
	&"cloth": {"color": "8c9b90", "map": Detail.CLOTH, "roughness": 0.91, "specular": 0.14, "relief": 0.31},
	&"cable": {"color": "293533", "map": Detail.RUBBER, "roughness": 0.84, "relief": 0.21},
	&"brass": {"color": "9b8967", "map": Detail.BRUSHED, "roughness": 0.55, "metallic": 0.34, "wear": 0.13},
	&"paper": {"color": "c6c5af", "map": Detail.PAPER, "roughness": 0.94, "specular": 0.10, "relief": 0.15},
	&"glass": {"color": "88b4aa", "alpha": 0.32, "roughness": 0.24, "map": Detail.ENAMEL},
	&"iv_bag": {"color": "adc5b5", "alpha": 0.58, "roughness": 0.35, "map": Detail.RUBBER},
	&"amber": {"color": "d49a50", "map": Detail.ENAMEL, "emission": 0.060},
	&"cyan": {"color": "51bfb3", "map": Detail.ENAMEL, "emission": 0.060},
	&"blue": {"color": "577ce2", "map": Detail.ENAMEL, "emission": 0.045},
	&"red": {"color": "b95048", "map": Detail.ENAMEL, "emission": 0.045},
}

const DETAIL_SIZE := 64 # Two metres at 32 texels per metre.
const FACE_LOOP := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
const SIGN := [-1.0, 1.0]
const MIN_DIMENSION := 0.002

var _materials: Dictionary[StringName, ShaderMaterial] = {}
var _detail_maps: Dictionary[int, Texture2D] = {}
var _box_meshes: Dictionary[Vector4, Mesh] = {}
var _round_meshes: Dictionary[Vector3, Mesh] = {}


func group(parent: Node3D, node_name: StringName, at: Vector3,
		rotation_degrees := Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = at
	node.rotation_degrees = rotation_degrees
	parent.add_child(node)
	return node


func box(parent: Node3D, node_name: StringName, size: Vector3, at: Vector3,
		finish: Variant, bevel := 0.0, rotation_degrees := Vector3.ZERO) -> MeshInstance3D:
	size = size.abs().max(Vector3.ONE * MIN_DIMENSION)
	var smallest := minf(minf(size.x, size.y), size.z)
	bevel = clampf(bevel, 0.0, smallest * 0.45)
	var key := Vector4(size.x, size.y, size.z, bevel)
	if not _box_meshes.has(key):
		if bevel > 0.0001:
			_box_meshes[key] = _beveled_box(size, bevel)
		else:
			var mesh := BoxMesh.new()
			mesh.size = size
			_box_meshes[key] = mesh
	var node := _mesh_node(parent, node_name, _box_meshes[key], at, finish)
	node.rotation_degrees = rotation_degrees
	if node.material_override is ShaderMaterial and node.material_override.shader == SURFACE:
		node.set_instance_shader_parameter(&"box_half_extent", size * 0.5)
	return node


func cylinder(parent: Node3D, node_name: StringName, radius: float, height: float,
		at: Vector3, finish: Variant, sides := 12, rotation_degrees := Vector3.ZERO) -> MeshInstance3D:
	radius = maxf(radius, MIN_DIMENSION)
	height = maxf(height, MIN_DIMENSION)
	sides = maxi(sides, 4)
	var key := Vector3(radius, height, sides)
	if not _round_meshes.has(key):
		var mesh := CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius
		mesh.height = height
		mesh.radial_segments = sides
		mesh.rings = 0
		_round_meshes[key] = mesh
	var node := _mesh_node(parent, node_name, _round_meshes[key], at, finish)
	node.rotation_degrees = rotation_degrees
	return node


func beam(parent: Node3D, node_name: StringName, from: Vector3, to: Vector3,
		radius: float, finish: Variant, sides := 8) -> MeshInstance3D:
	var span := to - from
	var node := cylinder(parent, node_name, radius, span.length(), (from + to) * 0.5, finish, sides)
	if span.length_squared() > 0.000001:
		var y_axis := span.normalized()
		var guide := Vector3.FORWARD if absf(y_axis.z) < 0.9 else Vector3.RIGHT
		var x_axis := y_axis.cross(guide).normalized()
		node.basis = Basis(x_axis, y_axis, x_axis.cross(y_axis))
	return node


func material(finish: Variant) -> Material:
	if finish is Material:
		return finish
	var key := StringName(str(finish))
	if not FINISHES.has(key):
		push_warning("Unknown operating-room finish: %s" % key)
		key = &"metal"
	if _materials.has(key):
		return _materials[key]
	var profile: Dictionary = FINISHES[key]
	var result := ShaderMaterial.new()
	result.resource_name = "Operating room / %s" % key
	result.shader = TRANSLUCENT if profile.has("alpha") else SURFACE
	result.set_shader_parameter(&"base_tint", Color(profile.color))
	result.set_shader_parameter(&"finish_roughness", profile.roughness if profile.has("roughness") else 0.75)
	result.set_shader_parameter(&"finish_detail", _detail_map(profile.map))
	if profile.has("alpha"):
		result.set_shader_parameter(&"finish_alpha", profile.alpha)
		result.set_shader_parameter(&"flexible_vinyl", key == &"iv_bag")
	else:
		result.set_shader_parameter(&"finish_metallic", profile.get("metallic", 0.0))
		result.set_shader_parameter(&"finish_specular", profile.get("specular", 0.26))
		result.set_shader_parameter(&"finish_relief", profile.get("relief", 0.30))
		result.set_shader_parameter(&"edge_wear", profile.get("wear", 0.0))
		result.set_shader_parameter(&"stage_mapping", profile.get("world", false))
		result.set_shader_parameter(&"slab_floor", profile.get("slab", false))
		result.set_shader_parameter(&"damp_strength", profile.get("damp", 0.0))
		result.set_shader_parameter(&"lamp_energy", profile.get("emission", 0.0))
		result.set_shader_parameter(&"source_weight", profile.get("map_weight", 0.0))
		if profile.has("base_map"):
			var maps := CONCRETE_MAPS if profile.base_map == &"concrete" else PLASTER_MAPS
			result.set_shader_parameter(&"source_color_map", maps[0])
			result.set_shader_parameter(&"source_normal_map", maps[1])
			result.set_shader_parameter(&"source_roughness_map", maps[2])
	_materials[key] = result
	return result


func _mesh_node(parent: Node3D, node_name: StringName, mesh: Mesh, at: Vector3, finish: Variant) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.position = at
	node.material_override = material(finish)
	parent.add_child(node)
	return node


func _beveled_box(size: Vector3, bevel: float) -> ArrayMesh:
	var half := size * 0.5
	var inset := half - Vector3.ONE * bevel
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for side: float in SIGN:
			var normal := Vector3.ZERO
			normal[axis] = side
			var face: Array[Vector3] = []
			for corner: Vector2 in FACE_LOOP:
				var point := Vector3.ZERO
				point[axis] = side * half[axis]
				point[u] = corner.x * inset[u]
				point[v] = corner.y * inset[v]
				face.append(point)
			_add_face(surface, face, normal)
		for sign_u: float in SIGN:
			for sign_v: float in SIGN:
				var normal := Vector3.ZERO
				normal[u] = sign_u
				normal[v] = sign_v
				var start := Vector3.ZERO
				start[axis] = -inset[axis]
				start[u] = half[u] * sign_u
				start[v] = inset[v] * sign_v
				var across := start
				across[u] = inset[u] * sign_u
				across[v] = half[v] * sign_v
				var span := Vector3.ZERO
				span[axis] = inset[axis] * 2.0
				_add_face(surface, [start, start + span, across + span, across], normal.normalized())
	for x: float in SIGN:
		for y: float in SIGN:
			for z: float in SIGN:
				var sign_xyz := Vector3(x, y, z)
				var corner := inset * sign_xyz
				_add_face(surface, [
					corner + Vector3(x * bevel, 0.0, 0.0),
					corner + Vector3(0.0, y * bevel, 0.0),
					corner + Vector3(0.0, 0.0, z * bevel),
				], sign_xyz.normalized())
	surface.index()
	return surface.commit()


func _add_face(surface: SurfaceTool, points: Array[Vector3], normal: Vector3) -> void:
	# Godot uses clockwise winding. Each face keeps its own normal and metre UVs.
	if (points[1] - points[0]).cross(points[2] - points[0]).dot(normal) > 0.0:
		points.reverse()
	var up := Vector3.UP if absf(normal.y) < 0.95 else Vector3.FORWARD
	var u := up.cross(normal).normalized()
	var v := normal.cross(u)
	for i in range(1, points.size() - 1):
		for index: int in [0, i, i + 1]:
			var point := points[index]
			surface.set_normal(normal)
			surface.set_tangent(Plane(u, 1.0))
			surface.set_uv(Vector2(point.dot(u), point.dot(v)))
			surface.add_vertex(point)


func _detail_map(kind: int) -> Texture2D:
	if _detail_maps.has(kind):
		return _detail_maps[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = 183031 + kind * 7013
	var tone := PackedFloat32Array()
	var height := PackedFloat32Array()
	var wear := PackedFloat32Array()
	var image := Image.create_empty(DETAIL_SIZE, DETAIL_SIZE, false, Image.FORMAT_RGBA8)
	for y in DETAIL_SIZE:
		var brushed_row := rng.randf() - 0.5
		for x in DETAIL_SIZE:
			var grain := rng.randf() - 0.5
			var broad := _periodic_noise(x, y, 5, kind + 41)
			var pores := _periodic_noise(x, y, 19, kind + 71)
			var texel := _pattern(kind, x, y, Vector4(grain, broad, pores, brushed_row))
			tone.append(texel.x)
			height.append(texel.y)
			wear.append(texel.z)
	for y in DETAIL_SIZE:
		var row := y * DETAIL_SIZE
		var below := posmod(y + 1, DETAIL_SIZE) * DETAIL_SIZE
		var above := posmod(y - 1, DETAIL_SIZE) * DETAIL_SIZE
		for x in DETAIL_SIZE:
			var index := x + row
			var gradient_x := height[row + posmod(x - 1, DETAIL_SIZE)] - height[row + posmod(x + 1, DETAIL_SIZE)]
			var gradient_y := height[above + x] - height[below + x]
			image.set_pixel(x, y, Color(tone[index], 0.5 + gradient_x * 0.5, 0.5 + gradient_y * 0.5, wear[index]))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	texture.resource_name = "Operating room detail %d" % kind
	_detail_maps[kind] = texture
	return texture


func _pattern(kind: int, x: int, y: int, fields: Vector4) -> Vector3:
	var grain := fields.x
	var broad := fields.y
	var pores := fields.z
	var row := fields.w
	match kind:
		Detail.STONE:
			return Vector3(0.31 + broad * 0.28 + pores * 0.21 + grain * 0.17, pores * 0.27 + grain * 0.21, broad * 0.76 + pores * 0.24)
		Detail.BRUSHED:
			var scratch := clampf((pores + row - 0.68) * 2.1, 0.0, 1.0)
			return Vector3(0.39 + broad * 0.15 + row * 0.18 + grain * 0.04 + scratch * 0.19,
				row * 0.11 + scratch * 0.08, broad * 0.45 + scratch * 0.55)
		Detail.LEATHER:
			return Vector3(0.32 + broad * 0.30 + pores * 0.29 + grain * 0.12,
				pores * 0.42 + grain * 0.10, pores * 0.70 + broad * 0.30)
		Detail.CLOTH:
			var thread := -0.5 if (x + y) % 2 == 0 else 0.5
			return Vector3(0.32 + broad * 0.26 + pores * 0.15 + thread * 0.14 + grain * 0.10,
				thread * 0.135 + pores * 0.19, broad * 0.60 + pores * 0.40)
		Detail.RUBBER:
			return Vector3(0.37 + broad * 0.22 + grain * 0.16, grain * 0.24, broad * 0.65 + pores * 0.35)
		Detail.PAPER:
			return Vector3(0.40 + broad * 0.16 + grain * 0.09, grain * 0.045, 0.55 + grain * 0.10)
		_:
			return Vector3(0.30 + broad * 0.30 + pores * 0.14 + grain * 0.12,
				pores * 0.16 + grain * 0.075, broad * 0.58 + pores * 0.42)


func _periodic_noise(x: int, y: int, cells: int, salt: int) -> float:
	var p := Vector2(x, y) * (float(cells) / float(DETAIL_SIZE))
	var a := Vector2i(p.floor())
	var t := p - Vector2(a)
	t = t * t * (Vector2(3, 3) - t * 2.0)
	return lerpf(
		lerpf(_cell_hash(a.x, a.y, cells, salt), _cell_hash(a.x + 1, a.y, cells, salt), t.x),
		lerpf(_cell_hash(a.x, a.y + 1, cells, salt), _cell_hash(a.x + 1, a.y + 1, cells, salt), t.x),
		t.y)


func _cell_hash(x: int, y: int, period: int, salt: int) -> float:
	var h := (posmod(x, period) * 374761393 + posmod(y, period) * 668265263 + salt * 2246822519) & 0xffffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
	return float(h & 0xffffff) / 16777215.0
