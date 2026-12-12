extends RefCounted
## An incoming load hits the deck, rebounds once, and slides on its roof into the rail.

const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const FREIGHT := preload("res://scripts/levels/chapter_01/freight_art.gd")
const BOX := Vector3(2.4, 2.62, 3.8)
const HALF := BOX * .5
const BOUNDS := AABB(-HALF, BOX)
const LANE_X := PLAN.ARENA_DECK.position.x + 3.85
const LANE_WIDTH := 3.22
const DECK_Y := .018
const ENTRY_TIME := .60
const ENTRY_HEIGHT := 10.45
const ENTRY_TRAVEL := 10.15
const ENTRY_TURN := 4.24
const LAND_Z := PLAN.ARENA_DECK.position.y + 3.60
const LAND_PITCH := PI - .43
const LAND_YAW := .07
const LAND_BANK := -.155
const REBOUND_TIME := .43
const REBOUND_HEIGHT := 1.34
const REBOUND_SPEED := 14.60
const DECK_YIELD_TIME := .095
const SLIDE_START := ENTRY_TIME + REBOUND_TIME
const SLIDE_Z := LAND_Z + REBOUND_SPEED * REBOUND_TIME
const SLIDE_SPEED := 12.80
const SLIDE_DECELERATION := 5.90
const RAIL_WIDTH := 4.7
const RAIL_Z := PLAN.ARENA_DECK.end.y - .28
const RAIL_TOP := 1.061
const RAIL_CONTACT := Vector3(LANE_X - .24, RAIL_TOP, RAIL_Z - .041)
const WARNING := Rect2(LANE_X - LANE_WIDTH * .5, PLAN.ARENA_DECK.position.y + .29,
	LANE_WIDTH, RAIL_Z - PLAN.ARENA_DECK.position.y - .29)
const STOP_Z := RAIL_CONTACT.z - HALF.z
const SLIDE_LENGTH := STOP_Z - SLIDE_Z
const RAIL_SPEED := sqrt(SLIDE_SPEED * SLIDE_SPEED - 2. * SLIDE_DECELERATION * SLIDE_LENGTH)
const CONTACT_TIME := SLIDE_START + 2. * SLIDE_LENGTH / (SLIDE_SPEED + RAIL_SPEED)
const CRUSH_TIME := .25
const RESTORE_TIME := .62
const SLIDE_BASIS := Basis(Vector3.RIGHT, PI)
const TAIL_POSE := Transform3D(SLIDE_BASIS, Vector3(LANE_X, DECK_Y + HALF.y, STOP_Z))
enum ShellShape { DECK_IMPACT, RAIL_IMPACT }


static func arrival_at(seconds: float) -> Transform3D:
	var progress := clampf(seconds / ENTRY_TIME, 0., 1.)
	var remaining := 1. - progress
	var pitch := LAND_PITCH - ENTRY_TURN * remaining
	var twist := sin(PI * progress)
	var yaw := lerpf(-.22, LAND_YAW, progress) + twist * .19
	var bank := lerpf(.26, LAND_BANK, progress) + twist * .17
	var vertical_gap := ENTRY_HEIGHT * (1. - progress * progress)
	return _supported_pose(Basis.from_euler(Vector3(pitch, yaw, bank)), LAND_Z - ENTRY_TRAVEL * remaining, vertical_gap)


static func pose_at(seconds: float) -> Transform3D:
	if seconds < ENTRY_TIME:
		return arrival_at(seconds)
	if seconds < SLIDE_START:
		var rebound := (seconds - ENTRY_TIME) / REBOUND_TIME
		var settle := (1. - rebound) * (1. - rebound)
		var rotation := Basis.from_euler(Vector3(lerpf(PI, LAND_PITCH, settle), LAND_YAW * settle, LAND_BANK * settle))
		var gap := 4. * REBOUND_HEIGHT * rebound * (1. - rebound)
		return _supported_pose(rotation, LAND_Z + REBOUND_SPEED * (seconds - ENTRY_TIME), gap)
	if seconds >= CONTACT_TIME:
		return TAIL_POSE
	var skid := seconds - SLIDE_START
	var z := SLIDE_Z + skid * (SLIDE_SPEED - .5 * SLIDE_DECELERATION * skid)
	return Transform3D(SLIDE_BASIS, Vector3(LANE_X, DECK_Y + HALF.y, z))


static func _supported_pose(rotation: Basis, z: float, gap: float) -> Transform3D:
	var vertical_extent := rotation.transposed().y.abs().dot(HALF)
	return Transform3D(rotation, Vector3(LANE_X, DECK_Y + vertical_extent + gap, z))


static func deck_contact(pose: Transform3D) -> Vector3:
	var down := pose.basis.transposed() * Vector3.DOWN
	return pose * (down.sign() * HALF)


static func build_tail_rail(parent: Node3D, handrail: Material, post: Material, bolts: Material) -> MeshInstance3D:
	var mesh := FREIGHT.SegmentedSteel.new()
	mesh.box(handrail, Vector3(0., 1.02, 0.), Vector3(RAIL_WIDTH, .082, .082))
	mesh.box(post, Vector3(0., .52, 0.), Vector3(RAIL_WIDTH, .041, .041))
	for x in [0.0, RAIL_WIDTH * .5]:
		mesh.box(post, Vector3(x, .50, 0.), Vector3(.084, 1., .084))
		mesh.box(bolts, Vector3(x, .033, 0.), Vector3(.24, .065, .24))
	var rail := MeshInstance3D.new()
	rail.name = "CargoImpactGuardrail"
	rail.position = Vector3(LANE_X, 0., RAIL_Z)
	rail.mesh = deformed_mesh(mesh.bake(), {&"ImpactYield": _bent_rail})
	parent.add_child(rail)
	return rail


static func _bent_rail(point: Vector3) -> Vector3:
	var band := 1. - smoothstep(.08, RAIL_WIDTH * .5, absf(point.x))
	var height := clampf((point.y - .08) / .98, 0., 1.)
	return point + Vector3(.09, -.29, .77) * band * height


static func dented_landing(point: Vector3, corner: Vector3) -> Vector3:
	var signs := corner.sign()
	var from_corner := (corner - point) * signs
	var end := 1. - smoothstep(.08, 1.48, from_corner.z)
	var struck_side := 1. - smoothstep(.18, 2.65, from_corner.x)
	var rim := 1. - smoothstep(.06, 1.32, from_corner.y)
	var crease := 1. - smoothstep(.045, .44, absf(from_corner.z + .26 * from_corner.x - .57))
	# Rack the entire end frame and tuck the struck piece of roof into it.
	var buckle := Vector3(.36 + .15 * struck_side * rim * crease,
		(.10 + .23 * struck_side) * (.55 + .45 * rim),
		.10 + .20 * struck_side * rim + .09 * crease)
	return point - signs * buckle * end


static func dented_both_ends(point: Vector3, corner: Vector3, strike: Vector3) -> Vector3:
	return dented_shell(dented_landing(point, corner), strike)


static func dented_shell(point: Vector3, strike: Vector3) -> Vector3:
	var across := point.x - strike.x
	var along := point.y - strike.y
	# The overturned box hits on its original rear panel. Fold the leading skin
	# back into the box and crease the adjacent ribs while the far end stays straight.
	var depth := clampf(1. - (point.z + HALF.z) / 1.76, 0., 1.)
	var crease := 1. - smoothstep(.02, .46, absf(along + .42 * across))
	var vicinity := (1. - smoothstep(.10, 1.62, absf(along))) * (1. - smoothstep(.13, 1.38, absf(across)))
	var end_fold := smoothstep(-.12, 1.06, point.x) * smoothstep(.18, 1.30, -point.y)
	var inward := .40 + .62 * vicinity + .28 * crease + .43 * end_fold
	var buckle := Vector3(-.20 * vicinity + .15 * crease + .29 * end_fold,
		.45 * end_fold - .23 * crease + .14 * vicinity, inward)
	return point + buckle * depth


static func deformed_mesh(source: ArrayMesh, deformations: Dictionary) -> ArrayMesh:
	var result := ArrayMesh.new()
	for shape_name: StringName in deformations:
		result.add_blend_shape(shape_name)
	result.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for surface in source.get_surface_count():
		var original := source.surface_get_arrays(surface)
		var shapes: Array[Array] = []
		for deform: Callable in deformations.values():
			shapes.append(_deformed_surface(original, deform))
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, original, shapes)
		result.surface_set_material(surface, source.surface_get_material(surface))
	return result


static func _deformed_surface(original: Array, deform: Callable) -> Array:
	var vertices: PackedVector3Array = original[Mesh.ARRAY_VERTEX].duplicate()
	var normals: PackedVector3Array = original[Mesh.ARRAY_NORMAL].duplicate()
	var tangents: PackedFloat32Array = original[Mesh.ARRAY_TANGENT].duplicate()
	# Derive the steel normal map's tangent frame from the deformed surface.
	for index in vertices.size():
		var point := vertices[index]
		var bent: Vector3 = deform.call(point)
		var offset := index * 4
		var old_tangent := Vector3(tangents[offset], tangents[offset + 1], tangents[offset + 2])
		var old_bitangent := normals[index].cross(old_tangent)
		var tangent: Vector3 = (deform.call(point + old_tangent * .012) - bent).normalized()
		var bitangent: Vector3 = (deform.call(point + old_bitangent * .012) - bent).normalized()
		vertices[index] = bent
		normals[index] = tangent.cross(bitangent).normalized()
		tangents[offset] = tangent.x
		tangents[offset + 1] = tangent.y
		tangents[offset + 2] = tangent.z
	var shape: Array = []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = vertices
	shape[Mesh.ARRAY_NORMAL] = normals
	shape[Mesh.ARRAY_TANGENT] = tangents
	return shape
