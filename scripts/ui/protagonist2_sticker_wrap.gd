extends RefCounted
## Unfold a sticker over the actual exposed right edge of the handset lid.

const LAYERS := [&"LidChassis", &"InnerBezel", &"RearCover"]
const ROWS := 12
const COLUMNS := 48
const PAPER_LIFT := 0.0028


class Section:
	var outline: PackedVector2Array
	var distances := PackedFloat32Array()
	var fold := 0.0

	func _init(profile: PackedVector2Array) -> void:
		outline = profile
		if not Geometry2D.is_polygon_clockwise(outline):
			outline.reverse()
		var square_corner := outline[0]
		for point in outline:
			square_corner = square_corner.max(point)

		var nearest := INF
		distances.append(0.0)
		for index in outline.size():
			var start := outline[index]
			var end := outline[(index + 1) % outline.size()]
			var point := Geometry2D.get_closest_point_to_segment(square_corner, start, end)
			var error := point.distance_squared_to(square_corner)
			if error < nearest:
				nearest = error
				fold = distances[index] + start.distance_to(point)
			distances.append(distances[index] + start.distance_to(end))

	func at(distance_from_fold: float) -> Vector2:
		var distance := fposmod(fold + distance_from_fold, distances[-1])
		for index in outline.size():
			if distance < distances[index + 1]:
				var weight := inverse_lerp(distances[index], distances[index + 1], distance)
				return outline[index].lerp(outline[(index + 1) % outline.size()], weight)
		return outline[0]


static func right_edge(lid: Node3D, centre_y: float, size: Vector2, atlas: Rect2) -> ArrayMesh:
	var result := ArrayMesh.new()
	if size.x <= 0.0 or size.y <= 0.0 or atlas.size.x <= 0.0 or atlas.size.y <= 0.0:
		return result

	var layers: Array[PackedVector3Array] = []
	for label in LAYERS:
		var panel := lid.get_node_or_null(NodePath(label)) as MeshInstance3D
		if panel == null or panel.mesh == null:
			continue
		var faces := panel.mesh.get_faces()
		for index in faces.size():
			faces[index] = panel.transform * faces[index]
		layers.append(faces)

	var row_heights := _unfolded_heights(layers, centre_y, size.y)
	var positions := PackedVector3Array()
	var uv := PackedVector2Array()
	for row in row_heights.size():
		var height := row_heights[row]
		var profile := _profile(layers, height)
		if profile.size() < 3:
			return result
		var section := Section.new(profile)
		for column in range(COLUMNS + 1):
			var u := float(column) / COLUMNS
			var point := section.at((u - 0.5) * size.x)
			positions.append(Vector3(point.x, height, point.y))
			uv.append(atlas.position + Vector2(u, float(row) / ROWS) * atlas.size)

	return _sticker_surface(result, positions, uv)


static func _unfolded_heights(layers: Array[PackedVector3Array], centre_y: float, height: float) -> PackedFloat32Array:
	# Measure along the bend so the print is still the requested height on the lower corner.
	var last := Vector3.ZERO
	var lengths := PackedFloat32Array([0.0])
	for index in range(ROWS + 1):
		var y := centre_y + height * (0.5 - float(index) / ROWS)
		var profile := _profile(layers, y)
		if profile.size() < 3:
			return PackedFloat32Array()
		var crossing := Section.new(profile).at(0.0)
		var point := Vector3(crossing.x, y, crossing.y)
		if index > 0:
			lengths.append(lengths[-1] + last.distance_to(point))
		last = point

	var heights := PackedFloat32Array()
	var segment := 0
	for row in range(ROWS + 1):
		var target := lengths[ROWS / 2] + height * (float(row) / ROWS - 0.5)
		while segment < ROWS - 1 and lengths[segment + 1] < target:
			segment += 1
		var within_segment := inverse_lerp(lengths[segment], lengths[segment + 1], target)
		heights.append(centre_y + height * (0.5 - (segment + within_segment) / ROWS))
	return heights


static func _profile(layers: Array[PackedVector3Array], y: float) -> PackedVector2Array:
	var boundary := PackedVector2Array()
	for faces in layers:
		var slice := PackedVector2Array()
		for triangle in range(0, faces.size(), 3):
			for edge in 3:
				var a := faces[triangle + edge]
				var b := faces[triangle + (edge + 1) % 3]
				if (a.y < y) != (b.y < y):
					var point := a.lerp(b, inverse_lerp(a.y, b.y, y))
					slice.append(Vector2(point.x, point.z))
		if slice.size() < 3:
			continue
		var contour := Geometry2D.convex_hull(slice)
		contour.remove_at(contour.size() - 1)
		if boundary.is_empty():
			boundary = contour
			continue
		# The moulded plates overlap. Trace their exposed union, including the seam.
		var merged := Geometry2D.merge_polygons(boundary, contour)
		if merged.size() == 1:
			boundary = merged[0]
	return boundary


static func _sticker_surface(result: ArrayMesh, positions: PackedVector3Array, uv: PackedVector2Array) -> ArrayMesh:
	if positions.is_empty():
		return result
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var indices := PackedInt32Array()
	var vertices := positions.duplicate()
	var stride := COLUMNS + 1
	for row in range(ROWS + 1):
		for column in range(stride):
			var index := row * stride + column
			var across := positions[row * stride + mini(COLUMNS, column + 1)] - positions[row * stride + maxi(0, column - 1)]
			var down := positions[mini(ROWS, row + 1) * stride + column] - positions[maxi(0, row - 1) * stride + column]
			var tangent := across.normalized()
			var normal := down.cross(tangent).normalized()
			vertices[index] += normal * PAPER_LIFT
			normals.append(normal)
			tangents.append_array(PackedFloat32Array([tangent.x, tangent.y, tangent.z, -1.0]))
			if row < ROWS and column < COLUMNS:
				indices.append_array(PackedInt32Array([
					index, index + 1, index + stride,
					index + 1, index + stride + 1, index + stride,
				]))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
