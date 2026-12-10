extends RefCounted

const COATED_FABRIC := preload("res://scripts/levels/operating_room/operating_room_tarp.gdshader")
const SHEET_CENTER := Vector2(0.32, 0.18)
const SHEET_SIZE := Vector2(2.70, 2.96)
const SHEET_ANGLE := -0.052
const THICKNESS := 0.003
const SMOOTH_FOLD_COSINE := 0.945
const HEM_SEGMENTS := 12
const SUPPORT_CELLS := 8
const CABLE_DIRECTIONS := [
	Vector2(1, 0), Vector2(0.707, 0.707), Vector2(0, 1), Vector2(-0.707, 0.707),
	Vector2(-1, 0), Vector2(-0.707, -0.707), Vector2(0, -1), Vector2(0.707, -0.707),
]
const FOLDS := [
	# The y values are actual raised ridge vertices. The surrounding zero-height points
	# define the broad and narrow faces on each side without rounding their shared edge.
	[Vector3(-0.93, 0, 0.54), Vector3(-0.72, 0.084, 0.76), Vector3(-0.55, 0.138, 0.97),
		Vector3(-0.34, 0.061, 1.07), Vector3(0.04, 0, 1.28), Vector3(-0.83, 0, 1.11),
		Vector3(-0.59, 0, 1.31), Vector3(-0.41, 0, 0.62), Vector3(-0.18, 0, 0.87),
		Vector3(-0.80, 0, 1.46), Vector3(-0.46, 0.049, 1.36), Vector3(-0.08, 0, 1.58)],
	[Vector3(0.35, 0, 1.42), Vector3(0.74, 0.064, 1.22), Vector3(1.01, 0.103, 1.07),
		Vector3(1.226, 0.144, 0.91), Vector3(1.407, 0.071, 0.66), Vector3(1.55, 0, 0.48),
		Vector3(0.67, 0, 0.91), Vector3(0.98, 0, 0.68), Vector3(1.24, 0, 0.49),
		Vector3(0.83, 0, 1.52), Vector3(1.02, 0.028, 1.29), Vector3(1.30, 0.055, 1.15),
		Vector3(1.18, 0, 1.37), Vector3(1.56, 0, 1.19),
		Vector3(1.59, 0, 0.83)],
	[Vector3(1.50, 0, -0.84), Vector3(1.42, 0.035, -0.55), Vector3(1.36, 0.092, -0.29),
		Vector3(1.28, 0.059, -0.02), Vector3(1.21, 0, 0.31),
		Vector3(1.57, 0, -0.45), Vector3(1.56, 0, 0.10), Vector3(1.08, 0, -0.44),
		Vector3(1.09, 0, -0.11)],
	[Vector3(-0.74, 0, -0.65), Vector3(-0.68, 0.041, -0.31), Vector3(-0.57, 0.055, 0.03),
		Vector3(-0.44, 0, 0.43), Vector3(-0.42, 0, -0.31), Vector3(-0.85, 0, 0.05)],
]

var _top := PackedVector3Array()
var _uvs := PackedVector2Array()
var _finish := PackedColorArray()
var _triangles := PackedInt32Array()
var _support_faces: Array[Array] = []


func build(parent: Node3D) -> void:
	var perimeter := _sample_sheet()
	_triangles = Geometry2D.triangulate_delaunay(_uvs)
	_prepare_support()

	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_sheet_faces(geometry)
	for step in perimeter.size():
		var a := perimeter[step]
		var b := perimeter[(step + 1) % perimeter.size()]
		var u0 := float(step) / perimeter.size()
		var u1 := float(step + 1) / perimeter.size()
		geometry.set_color(Color(0, 1, 0))
		geometry.set_normal(Vector3.UP.cross(_top[b] - _top[a]).normalized())
		_add_hem_vertex(geometry, a, u0, 0.0)
		_add_hem_vertex(geometry, b, u1, THICKNESS)
		_add_hem_vertex(geometry, b, u1, 0.0)
		_add_hem_vertex(geometry, a, u0, 0.0)
		_add_hem_vertex(geometry, a, u0, THICKNESS)
		_add_hem_vertex(geometry, b, u1, THICKNESS)
	geometry.index()

	var fabric := ShaderMaterial.new()
	fabric.shader = COATED_FABRIC
	fabric.set_shader_parameter(&"metre_span", SHEET_SIZE)
	var tarp := MeshInstance3D.new()
	tarp.name = "WaterproofFloorTarp"
	tarp.mesh = geometry.commit()
	tarp.material_override = fabric
	parent.add_child(tarp)


func lay_cable(points: PackedVector3Array, radius: float) -> PackedVector3Array:
	var route := PackedVector3Array([_rest_cable(points[0], radius)])
	for segment in points.size() - 1:
		var start := points[segment]
		var end := points[segment + 1]
		var direction := end - start
		var steps := maxi(1, ceili(direction.length() / 0.032))
		for step in range(1, steps + 1):
			var point := start.lerp(end, float(step) / steps)
			route.append(_rest_cable(point, radius))
	return route


func _rest_cable(point: Vector3, radius: float) -> Vector3:
	if point.y >= 0.20:
		return point
	var at := Vector2(point.x, point.z)
	var fabric_height := _floor_height(at)
	var support := fabric_height + radius
	# A round cable contacts the uphill side of a fold before its centre reaches it.
	for direction: Vector2 in CABLE_DIRECTIONS:
		var nearby := _floor_height(at + direction * radius * 0.72)
		support = maxf(support, nearby + radius * 0.694)
	point.y = maxf(point.y, support + 0.002)
	return point


func _floor_height(at: Vector2) -> float:
	var uv := _floor_uv(at)
	if not Rect2(Vector2.ZERO, Vector2.ONE).has_point(uv):
		return 0.0
	var cell := _support_cell(uv)
	# Use the rendered triangles so cables conform to the same creases.
	for face: int in _support_faces[cell.y * SUPPORT_CELLS + cell.x]:
		var a := _triangles[face]
		var b := _triangles[face + 1]
		var c := _triangles[face + 2]
		var along := _uvs[b] - _uvs[a]
		var across := _uvs[c] - _uvs[a]
		var relative := uv - _uvs[a]
		var area := along.cross(across)
		var u := relative.cross(across) / area
		var v := along.cross(relative) / area
		if u >= -0.00001 and v >= -0.00001 and u + v <= 1.00001:
			return _top[a].y * (1.0 - u - v) + _top[b].y * u + _top[c].y * v
	return 0.0


func _add_sheet_faces(geometry: SurfaceTool) -> void:
	var neighbors: Array[Array] = []
	for point in _top.size():
		neighbors.append([])
	var face_normals := PackedVector3Array()
	for first in range(0, _triangles.size(), 3):
		var a := _triangles[first]
		var b := _triangles[first + 1]
		var c := _triangles[first + 2]
		var normal := (_top[c] - _top[a]).cross(_top[b] - _top[a]).normalized()
		face_normals.append(normal)
		neighbors[a].append(normal)
		neighbors[b].append(normal)
		neighbors[c].append(normal)

	# Keep smooth lighting within a panel, but break the normals across steep creases.
	var corner_normals := PackedVector3Array()
	for corner in _triangles.size():
		var face_normal := face_normals[corner / 3]
		var normal := Vector3.ZERO
		for adjacent: Vector3 in neighbors[_triangles[corner]]:
			if face_normal.dot(adjacent) >= SMOOTH_FOLD_COSINE:
				normal += adjacent
		corner_normals.append(normal.normalized())

	for first in range(0, _triangles.size(), 3):
		for corner in [first, first + 1, first + 2]:
			geometry.set_normal(corner_normals[corner])
			_add_layer_vertex(geometry, _triangles[corner], 0.0)
		for corner in [first, first + 2, first + 1]:
			geometry.set_normal(-corner_normals[corner])
			_add_layer_vertex(geometry, _triangles[corner], THICKNESS)


func _add_layer_vertex(geometry: SurfaceTool, index: int, depth: float) -> void:
	geometry.set_uv(_uvs[index])
	geometry.set_color(_finish[index])
	geometry.add_vertex(_top[index] - Vector3.UP * depth)


func _add_hem_vertex(geometry: SurfaceTool, index: int, u: float, depth: float) -> void:
	geometry.set_uv(Vector2(u, depth / SHEET_SIZE.y))
	geometry.add_vertex(_top[index] - Vector3.UP * depth)


func _sample_sheet() -> PackedInt32Array:
	var corners := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
	var perimeter := PackedInt32Array()
	var inset := Vector2.ONE * 0.048 / SHEET_SIZE
	for side in corners.size():
		for step in HEM_SEGMENTS:
			var start: Vector2 = corners[side]
			var end: Vector2 = corners[(side + 1) % corners.size()]
			var uv := start.lerp(end, float(step) / HEM_SEGMENTS)
			perimeter.append(_top.size())
			_add_control_point(uv, 0.0)
			_add_control_point(inset + uv * (Vector2.ONE - inset * 2.0), 0.0)

	var fold_areas: Array[PackedVector2Array] = []
	for fold: Array in FOLDS:
		var footprint := PackedVector2Array()
		for point: Vector3 in fold:
			var uv := _floor_uv(Vector2(point.x, point.z))
			footprint.append(uv)
			_add_control_point(uv, point.y)
		fold_areas.append(Geometry2D.convex_hull(footprint))

	# Feet and plinth compress the cloth into a flat panel.
	for flat: Vector2 in [Vector2(-0.08, -0.88), Vector2(1.08, -0.88),
		Vector2(-0.08, 0.61), Vector2(1.08, 0.61)]:
		_add_control_point(_floor_uv(flat), 0.0)

	for row in 8:
		for column in 8:
			var uv := Vector2(0.08, 0.08) + Vector2(column, row) * 0.12
			var inside_fold := false
			for area: PackedVector2Array in fold_areas:
				if Geometry2D.is_point_in_polygon(uv, area):
					inside_fold = true
					break
			if not inside_fold:
				_add_control_point(uv, 0.0)
	return perimeter


func _add_control_point(uv: Vector2, lift: float) -> void:
	var point := SHEET_CENTER + ((uv - Vector2(0.5, 0.5)) * SHEET_SIZE).rotated(SHEET_ANGLE)
	var edge := (Vector2(0.5, 0.5) - (uv - Vector2(0.5, 0.5)).abs()) * SHEET_SIZE
	var hem := 1.0 - smoothstep(0.018, 0.052, minf(edge.x, edge.y))
	var hem_kink := 0.021 * maxf(1.0 - absf(uv.x - 0.58) / 0.10 - (1.0 - uv.y) / 0.075, 0.0)
	_top.append(Vector3(point.x, 0.0045 + lift + hem_kink + hem * 0.0018, point.y))
	_uvs.append(uv)
	_finish.append(Color(clampf(lift / 0.11, 0.0, 1.0), hem, 0.0))


func _prepare_support() -> void:
	for cell in SUPPORT_CELLS * SUPPORT_CELLS:
		_support_faces.append([])
	for face in range(0, _triangles.size(), 3):
		var a := _uvs[_triangles[face]]
		var b := _uvs[_triangles[face + 1]]
		var c := _uvs[_triangles[face + 2]]
		if (b - a).cross(c - a) < 0.0:
			var index := _triangles[face + 1]
			_triangles[face + 1] = _triangles[face + 2]
			_triangles[face + 2] = index
		var start := _support_cell(a.min(b).min(c))
		var end := _support_cell(a.max(b).max(c))
		for row in range(start.y, end.y + 1):
			for column in range(start.x, end.x + 1):
				_support_faces[row * SUPPORT_CELLS + column].append(face)


static func _support_cell(uv: Vector2) -> Vector2i:
	return Vector2i(uv * SUPPORT_CELLS).clamp(Vector2i.ZERO, Vector2i.ONE * (SUPPORT_CELLS - 1))


static func _floor_uv(at: Vector2) -> Vector2:
	return Vector2(0.5, 0.5) + (at - SHEET_CENTER).rotated(-SHEET_ANGLE) / SHEET_SIZE
