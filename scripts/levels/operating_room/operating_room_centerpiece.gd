extends RefCounted

const PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
const CHAIR_ORIGIN := Vector3(0.50, 0.0, -0.25)
const SCANNER_ORIGIN := Vector3(1.35, 0.0, -2.95)
const ARC_CENTER := Vector3(0.0, 1.71, 0.0)
const SEAT_PROFILE := [
	Vector2(-0.42, -0.27), Vector2(-0.32, -0.38), Vector2(0.32, -0.38),
	Vector2(0.42, -0.27), Vector2(0.40, 0.28), Vector2(0.29, 0.35),
	Vector2(-0.29, 0.35), Vector2(-0.40, 0.28),
]
const BACK_PROFILE := [
	Vector2(-0.32, -0.39), Vector2(0.30, -0.39), Vector2(0.37, -0.28),
	Vector2(0.40, 0.22), Vector2(0.29, 0.38), Vector2(0.16, 0.43),
	Vector2(-0.16, 0.43), Vector2(-0.29, 0.38), Vector2(-0.40, 0.22),
	Vector2(-0.37, -0.28),
]
const HEAD_PROFILE := [
	Vector2(-0.15, -0.14), Vector2(0.15, -0.14), Vector2(0.20, -0.09),
	Vector2(0.19, 0.10), Vector2(0.14, 0.15), Vector2(-0.14, 0.15),
	Vector2(-0.19, 0.10), Vector2(-0.20, -0.09),
]
const PEDESTAL_PROFILE := [
	Vector2(-0.53, -0.35), Vector2(-0.39, -0.70), Vector2(0.37, -0.70),
	Vector2(0.53, -0.39), Vector2(0.53, 0.46), Vector2(0.39, 0.67),
	Vector2(-0.40, 0.67), Vector2(-0.53, 0.46),
]
const SCANNER_HEAD_PROFILE := [
	Vector2(-0.62, -0.52), Vector2(-0.33, -0.52), Vector2(-0.28, -0.23),
	Vector2(-0.20, -0.16), Vector2(0.20, -0.16), Vector2(0.29, -0.23),
	Vector2(0.34, -0.52), Vector2(0.61, -0.52), Vector2(0.65, -0.41),
	Vector2(0.65, 0.37), Vector2(0.50, 0.50), Vector2(-0.50, 0.50),
	Vector2(-0.64, 0.36), Vector2(-0.67, -0.40),
]


class MeshData:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()

	func triangle(a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
		# Godot culls faces with counterclockwise winding when seen from outside.
		var normal := (c - a).cross(b - a).normalized()
		if normal.dot(outward) < 0.0:
			var swap := b
			b = c
			c = swap
			normal = -normal
		var tex_a := _uv(a, normal)
		var tex_b := _uv(b, normal)
		var tex_c := _uv(c, normal)
		var uv_ab := tex_b - tex_a
		var uv_ac := tex_c - tex_a
		var handedness := signf(uv_ab.cross(uv_ac))
		var tangent := ((b - a) * uv_ac.y - (c - a) * uv_ab.y).normalized() * handedness
		var bitangent := ((c - a) * uv_ab.x - (b - a) * uv_ac.x).normalized() * handedness
		var tangent_sign := signf(normal.cross(tangent).dot(bitangent))
		vertices.append_array(PackedVector3Array([a, b, c]))
		uvs.append_array(PackedVector2Array([tex_a, tex_b, tex_c]))
		for vertex in 3:
			normals.append(normal)
			tangents.append_array(PackedFloat32Array([tangent.x, tangent.y, tangent.z, tangent_sign]))

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3) -> void:
		triangle(a, b, c, outward)
		triangle(a, c, d, outward)

	func bake() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = tangents
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh

	static func _uv(point: Vector3, normal: Vector3) -> Vector2:
		var direction := normal.abs()
		if direction.y >= maxf(direction.x, direction.z):
			return Vector2(point.x, point.z)
		if direction.z >= direction.x:
			return Vector2(point.x, -point.y)
		return Vector2(point.z, -point.y)


static func build(parent: Node3D, kit: RefCounted) -> void:
	_build_chair(parent, kit)
	_build_scanner(parent, kit)


static func _build_chair(parent: Node3D, kit: RefCounted) -> void:
	var chair: Node3D = kit.group(parent, "SurgicalChair", CHAIR_ORIGIN)
	var plinth: Node3D = kit.group(chair, "BevelCastPlinth", Vector3(0, 0.14, 0.09), Vector3(-90, 0, 0))
	_profile(plinth, kit, "CastBaseShell", PEDESTAL_PROFILE, 0.21, 0.10, &"dark_metal")
	kit.box(chair, "ScissorBed", Vector3(0.70, 0.20, 0.79), Vector3(0, 0.28, -0.02), &"black", 0.048)
	kit.box(chair, "SeatSupportTray", Vector3(0.82, 0.15, 0.74), Vector3(0, 0.804, 0.015), &"dark_metal", 0.037)
	for side: float in [-1.0, 1.0]:
		for depth: float in [-0.36, 0.53]:
			kit.box(chair, "GripFoot", Vector3(0.21, 0.068, 0.23),
				Vector3(side * 0.34, 0.034, depth), &"rubber", 0.022)
		kit.beam(chair, "ScissorLink", Vector3(side * 0.26, 0.31, -0.31),
			Vector3(side * 0.26, 0.77, 0.25), 0.061, &"metal", 5)
		kit.beam(chair, "ScissorReturn", Vector3(side * 0.20, 0.32, 0.24),
			Vector3(side * 0.20, 0.78, -0.28), 0.054, &"dark_metal", 5)
		for joint in [Vector2(0.32, -0.31), Vector2(0.55, -0.02), Vector2(0.76, 0.25), Vector2(0.78, -0.28)]:
			kit.cylinder(chair, "ScissorPivot", 0.081, 0.075,
				Vector3(side * 0.29, joint.x, joint.y), &"steel", 10, Vector3(0, 0, 90))
		_build_armrest(chair, kit, side)
	kit.beam(chair, "LiftCylinder", Vector3(0, 0.29, 0.28), Vector3(0, 0.57, -0.06),
		0.105, &"dark_metal", 10)
	kit.beam(chair, "HydraulicPiston", Vector3(0, 0.54, -0.03), Vector3(0, 0.78, -0.30),
		0.050, &"steel", 8)
	kit.box(chair, "HydraulicReservoir", Vector3(0.31, 0.14, 0.37), Vector3(0, 0.22, -0.37), &"dark_metal", 0.035)
	kit.beam(chair, "BackPivotAxle", Vector3(-0.44, 0.91, -0.31), Vector3(0.44, 0.91, -0.31),
		0.063, &"steel", 10)
	var seat: Node3D = kit.group(chair, "Seat", Vector3(0, 0.936, -0.012), Vector3(-86, 0, 0))
	_cushion(seat, kit, SEAT_PROFILE, 0.156)
	var back: Node3D = kit.group(chair, "Backrest", Vector3(0, 1.39, -0.52), Vector3(-18, 0, 0))
	_cushion(back, kit, BACK_PROFILE, 0.151)
	for side: float in [-1.0, 1.0]:
		kit.beam(chair, "BackLink", Vector3(side * 0.29, 0.91, -0.31),
			Vector3(side * 0.26, 1.37, -0.67), 0.041, &"steel", 8)
		kit.beam(chair, "HeadrestPost", Vector3(side * 0.10, 1.72, -0.67),
			Vector3(side * 0.10, 1.99, -0.83), 0.031, &"steel", 8)
	var head: Node3D = kit.group(chair, "Headrest", Vector3(0, 1.99, -0.85), Vector3(-15, 0, 0))
	_cushion(head, kit, HEAD_PROFILE, 0.14)
	_build_leg_rest(chair, kit)


static func _cushion(parent: Node3D, kit: RefCounted, profile: Array, depth: float) -> void:
	var backing: Node3D = kit.group(parent, "MoldedBacking", Vector3(0, 0, -0.070))
	_profile(backing, kit, "VinylEdge", profile, 0.070, 0.07, &"rubber")
	_profile(parent, kit, "Upholstery", profile, depth, 0.115, &"upholstery")
	var seam := PackedVector3Array()
	for point: Vector2 in profile:
		seam.append(Vector3(point.x * 0.856, point.y * 0.856, depth * 0.5 + 0.002))
	seam.append(seam[0].move_toward(seam[-1], 0.017))
	var bead := PIPES.for_section(parent)
	bead.name = "CushionPiping"
	bead.add_pipe(seam, Transform3D.IDENTITY, kit.material(&"paint"), 0.015)
	bead.bake()


static func _build_armrest(chair: Node3D, kit: RefCounted, side: float) -> void:
	var arm: Node3D = kit.group(chair, "LeftArmrest" if side < 0.0 else "RightArmrest", Vector3.ZERO)
	var points := PackedVector3Array([
		Vector3(side * 0.39, 0.81, -0.31), Vector3(side * 0.507, 1.03, -0.31),
		Vector3(side * 0.54, 1.12, -0.23), Vector3(side * 0.56, 1.145, -0.063),
		Vector3(side * 0.56, 1.139, 0.16), Vector3(side * 0.54, 1.10, 0.32),
		Vector3(side * 0.50, 1.04, 0.41),
	])
	_tube(arm, kit, points, 0.029)
	kit.beam(arm, "ForwardBracket", Vector3(side * 0.40, 0.80, 0.24), points[5],
		0.024, &"dark_metal", 7)
	kit.box(arm, "ArmPad", Vector3(0.114, 0.064, 0.27), Vector3(side * 0.56, 1.155, 0.042),
		&"rubber", 0.025, Vector3(3, 0, 0))


static func _build_leg_rest(chair: Node3D, kit: RefCounted) -> void:
	var footrest: Node3D = kit.group(chair, "HingedLegRest", Vector3.ZERO)
	var webbing := (kit.material(&"cloth") as ShaderMaterial).duplicate() as ShaderMaterial
	webbing.resource_name = "Operating room / leg webbing"
	webbing.set_shader_parameter(&"base_tint", Color("8e8170"))
	for pair in [Vector3(0.788, 0.36, 0.44), Vector3(0.611, 1.10, 0.42)]:
		kit.beam(footrest, "HingeAxle", Vector3(-pair.z, pair.x, pair.y),
			Vector3(pair.z, pair.x, pair.y), 0.039, &"steel", 8)
	for guide in [Vector2(0.663, 0.71), Vector2(0.509, 1.32)]:
		kit.box(footrest, "Crossmember", Vector3(0.828, 0.052, 0.080),
			Vector3(0, guide.x, guide.y), &"dark_metal", 0.013, Vector3(16, 0, 0))
	for side: float in [-1.0, 1.0]:
		kit.beam(footrest, "Brace", Vector3(side * 0.29, 0.71, 0.13),
			Vector3(side * 0.32, 0.611, 1.10), 0.047, &"dark_metal", 6)
		kit.beam(footrest, "UpperRail", Vector3(side * 0.42, 0.788, 0.36),
			Vector3(side * 0.41, 0.611, 1.10), 0.032, &"steel", 8)
		kit.beam(footrest, "LowerRail", Vector3(side * 0.41, 0.611, 1.10),
			Vector3(side * 0.35, 0.47, 1.55), 0.030, &"steel", 8)
		for at in [Vector2(0.788, 0.36), Vector2(0.611, 1.10)]:
			kit.cylinder(footrest, "RestPivot", 0.061, 0.060,
				Vector3(side * 0.43, at.x, at.y), &"dark_metal", 8, Vector3(0, 0, 90))
		for stage in [Vector3(0.701, 0.72, 0.67), Vector3(0.541, 1.34, 0.42)]:
			var tilt := Vector3(16, 0, 0)
			kit.box(footrest, "LegPlate", Vector3(0.365, 0.092, stage.z),
				Vector3(side * 0.193, stage.x, stage.y), &"metal", 0.032, tilt)
			kit.box(footrest, "LegPad", Vector3(0.328, 0.051, stage.z - 0.080),
				Vector3(side * 0.193, stage.x + 0.066, stage.y + 0.018), webbing, 0.020, tilt)
		kit.box(footrest, "HeelStop", Vector3(0.32, 0.095, 0.143),
			Vector3(side * 0.186, 0.512, 1.55), &"rubber", 0.026, Vector3(22, 0, 0))


static func _build_scanner(parent: Node3D, kit: RefCounted) -> void:
	var gantry: Node3D = kit.group(parent, "ScannerGantry", SCANNER_ORIGIN)
	kit.box(gantry, "AntivibrationSkid", Vector3(2.12, 0.085, 1.02), Vector3(0.19, 0.0425, 0.045),
		&"rubber", 0.031)
	kit.box(gantry, "MechanicalBase", Vector3(2.02, 0.64, 0.94), Vector3(0.19, 0.355, 0.045),
		&"dark_metal", 0.106)
	kit.box(gantry, "MotorDeck", Vector3(1.93, 0.13, 0.89), Vector3(0.20, 0.71, 0.03),
		&"metal", 0.046)
	kit.box(gantry, "RaisedDriveColumn", Vector3(0.48, 1.19, 0.64), Vector3(1.12, 0.92, -0.087),
		&"dark_metal", 0.065)
	kit.box(gantry, "ColumnMaintenanceCover", Vector3(0.32, 0.48, 0.036),
		Vector3(1.145, 0.94, 0.247), &"metal", 0.016)
	kit.box(gantry, "BaseMaintenanceCover", Vector3(1.48, 0.40, 0.037),
		Vector3(-0.02, 0.37, 0.52), &"metal", 0.018)
	kit.box(gantry, "VentRecess", Vector3(0.48, 0.22, 0.026), Vector3(-0.49, 0.36, 0.550),
		&"black", 0.012)
	for slit in 4:
		kit.box(gantry, "VentLouver", Vector3(0.43, 0.022, 0.041),
			Vector3(-0.49, 0.288 + float(slit) * 0.045, 0.563), &"dark_metal", 0.004)
	for side: float in [-1.0, 1.0]:
		kit.cylinder(gantry, "HatchScrew", 0.030, 0.025,
			Vector3(0.12 + side * 0.13, 0.475, 0.550), &"steel", 8, Vector3(90, 0, 0))
	kit.box(gantry, "HatchLatch", Vector3(0.18, 0.045, 0.04), Vector3(0.34, 0.361, 0.557),
		&"black", 0.012)
	kit.box(gantry, "CableGang", Vector3(0.22, 0.24, 0.19), Vector3(0.91, 0.21, 0.478),
		&"dark_metal", 0.036)
	kit.cylinder(gantry, "ServiceCoupling", 0.057, 0.082, Vector3(0.91, 0.21, 0.585),
		&"steel", 10, Vector3(90, 0, 0))
	_arc(gantry, kit, "GantrySpine", ARC_CENTER, Vector2(1.12, 1.46), 0.49, Vector2(-38, 211), 31, &"dark_metal")
	for sweep in [Vector2(-37, 44), Vector2(45.3, 111), Vector2(112.4, 161), Vector2(162.4, 210)]:
		_arc(gantry, kit, "SegmentedCastSkin", ARC_CENTER + Vector3(0, 0, 0.18),
			Vector2(1.15, 1.51), 0.30, sweep, ceili((sweep.y - sweep.x) / 9.0), &"metal")
	_arc(gantry, kit, "GuideRail", ARC_CENTER + Vector3(0, 0, 0.235),
		Vector2(1.08, 1.155), 0.14, Vector2(-31, 204), 29, &"dark_metal")
	for sweep in [Vector2(-19, 29), Vector2(70, 111), Vector2(127, 164), Vector2(169, 199)]:
		var divisions := ceili((sweep.y - sweep.x) / 6.9)
		_arc(gantry, kit, "OpticalInset", ARC_CENTER + Vector3(0, 0, 0.320),
			Vector2(1.219, 1.284), 0.027, sweep, divisions, &"black")
		var strip := _arc(gantry, kit, "BlueIndexLine", ARC_CENTER + Vector3(0, 0, 0.338),
			Vector2(1.239, 1.264), 0.017, sweep - Vector2(-1.5, 1.5), divisions, &"blue")
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_scanner_head(gantry, kit)


static func _build_scanner_head(gantry: Node3D, kit: RefCounted) -> void:
	var head: Node3D = kit.group(gantry, "SlidingScannerHead", Vector3(0.00, 1.72, 0.23), Vector3(0, -7, -7))
	_profile(head, kit, "ScannerFaceShell", SCANNER_HEAD_PROFILE, 0.54, 0.07, &"off_white")
	var backing: Node3D = kit.group(head, "RailMount", Vector3(0, 0.082, -0.18))
	_profile(backing, kit, "MachineBackShell", SCANNER_HEAD_PROFILE, 0.22, 0.11, &"dark_metal")
	kit.box(head, "TopDustSeal", Vector3(0.93, 0.037, 0.047), Vector3(0, 0.320, 0.266), &"metal", 0.010)
	kit.box(head, "GlassSensor", Vector3(0.44, 0.13, 0.036), Vector3(-0.177, 0.403, 0.256), &"black", 0.021)
	kit.box(head, "SensorStatus", Vector3(0.084, 0.020, 0.024), Vector3(-0.040, 0.406, 0.277), &"cyan", 0.006)
	kit.box(head, "OpticsInThroat", Vector3(0.35, 0.055, 0.27), Vector3(0, -0.169, 0.025), &"dark_metal", 0.016)
	kit.box(head, "GlassEmitter", Vector3(0.23, 0.02, 0.178), Vector3(0, -0.205, 0.068), &"glass", 0.007)
	kit.box(head, "SensorBayDivider", Vector3(0.93, 0.028, 0.039), Vector3(0, 0.071, 0.274), &"metal", 0.008)
	for side: float in [-1.0, 1.0]:
		var from := Vector3(0.16 + side * 0.116, 2.12, 0.072)
		var to := Vector3(0.50 + side * 0.116, 3.12, -0.109)
		kit.beam(gantry, "HeadGuideStem", from, to, 0.072, &"dark_metal", 6)
		kit.beam(gantry, "BrightGuideStem", from.lerp(to, 0.60), to, 0.039, &"steel", 6)
		kit.box(head, "PickupModule", Vector3(0.16, 0.132, 0.125),
			Vector3(side * 0.467, -0.451, 0.03), &"dark_metal", 0.030)
	kit.box(gantry, "StemCrosshead", Vector3(0.38, 0.16, 0.29), Vector3(0.50, 3.087, -0.092),
		&"dark_metal", 0.027, Vector3(-8, 0, -19))
	kit.box(gantry, "PendantBracket", Vector3(0.19, 0.15, 0.20), Vector3(1.018, 1.085, 0.285),
		&"dark_metal", 0.022)
	kit.box(gantry, "OperatorPendant", Vector3(0.36, 0.22, 0.195), Vector3(0.88, 1.10, 0.416),
		&"off_white", 0.033, Vector3(6, -12, -5))
	kit.box(gantry, "PendantControlFace", Vector3(0.284, 0.146, 0.048), Vector3(0.900, 1.102, 0.512),
		&"dark_metal", 0.014, Vector3(6, -12, -5))
	for key in 3:
		var finish: StringName = &"amber" if key == 2 else &"blue"
		kit.cylinder(gantry, "PendantKey", 0.024, 0.038,
			Vector3(0.828 + 0.067 * float(key), 1.106 - 0.007 * float(key), 0.553 + 0.013 * float(key)),
			finish, 8, Vector3(87, -10, 0))


static func _tube(parent: Node3D, kit: RefCounted, points: PackedVector3Array, radius: float) -> void:
	const SIDES := 8
	var mesh := MeshData.new()
	var loops: Array[PackedVector3Array] = []
	for index in points.size():
		var travel := (points[mini(index + 1, points.size() - 1)] - points[maxi(index - 1, 0)]).normalized()
		var axis_x := Vector3.RIGHT.slide(travel).normalized()
		var axis_y := travel.cross(axis_x)
		var loop := PackedVector3Array()
		for side in SIDES:
			var angle := TAU * float(side) / float(SIDES)
			loop.append(points[index] + (axis_x * cos(angle) + axis_y * sin(angle)) * radius)
		loops.append(loop)
	for index in range(1, loops.size()):
		for side in SIDES:
			var next := (side + 1) % SIDES
			var outward := loops[index][side] + loops[index][next] - points[index] * 2.0
			mesh.quad(loops[index - 1][side], loops[index - 1][next],
				loops[index][next], loops[index][side], outward)
	for side in SIDES:
		var next := (side + 1) % SIDES
		mesh.triangle(points[0], loops[0][side], loops[0][next], points[0] - points[1])
		mesh.triangle(points[-1], loops[-1][side], loops[-1][next], points[-1] - points[-2])
	_mount(parent, kit, "CurvedChrome", mesh, &"steel")


static func _profile(parent: Node3D, kit: RefCounted, id: String, profile: Array, depth: float,
		inset: float, finish: StringName) -> void:
	var mesh := MeshData.new()
	var points := PackedVector2Array(profile)
	var loops: Array[PackedVector3Array] = []
	var edge_depth := minf(depth * 0.31, 0.035)
	var levels := PackedFloat32Array([-depth * 0.5, -depth * 0.5 + edge_depth,
		depth * 0.5 - edge_depth, depth * 0.5])
	for layer in levels.size():
		var inset_scale := 1.0 - inset if layer == 0 or layer == levels.size() - 1 else 1.0
		var loop := PackedVector3Array()
		for p in points:
			loop.append(Vector3(p.x * inset_scale, p.y * inset_scale, levels[layer]))
		loops.append(loop)
	var caps := Geometry2D.triangulate_polygon(points)
	for index in range(0, caps.size(), 3):
		var a := caps[index]
		var b := caps[index + 1]
		var c := caps[index + 2]
		mesh.triangle(loops[0][a], loops[0][b], loops[0][c], Vector3.FORWARD)
		mesh.triangle(loops[3][a], loops[3][b], loops[3][c], Vector3.BACK)
	for index in points.size():
		var next := (index + 1) % points.size()
		var line := points[next] - points[index]
		var outward := Vector3(line.y, -line.x, 0.0)
		for layer in range(1, loops.size()):
			mesh.quad(loops[layer - 1][index], loops[layer - 1][next],
				loops[layer][next], loops[layer][index], outward)
	_mount(parent, kit, id, mesh, finish)


static func _arc(parent: Node3D, kit: RefCounted, id: String, center: Vector3, radii: Vector2, depth: float,
		degrees: Vector2, divisions: int, finish: StringName) -> MeshInstance3D:
	var mesh := MeshData.new()
	var cut := minf(minf((radii.y - radii.x) * 0.22, depth * 0.25), 0.036)
	var front := depth * 0.5
	var section := PackedVector2Array([
		Vector2(radii.x + cut, front), Vector2(radii.y - cut, front), Vector2(radii.y, front - cut),
		Vector2(radii.y, -front + cut), Vector2(radii.y - cut, -front), Vector2(radii.x + cut, -front),
		Vector2(radii.x, -front + cut), Vector2(radii.x, front - cut),
	])
	var start := deg_to_rad(degrees.x)
	var end := deg_to_rad(degrees.y)
	for span in divisions:
		var a := lerpf(start, end, float(span) / float(divisions))
		var b := lerpf(start, end, float(span + 1) / float(divisions))
		var normal_angle := (a + b) * 0.5
		for side in section.size():
			var p := section[side]
			var q := section[(side + 1) % section.size()]
			var across := q - p
			var outward := Vector3(-cos(normal_angle) * across.y, -sin(normal_angle) * across.y, across.x)
			mesh.quad(_radial_point(center, a, p), _radial_point(center, b, p),
				_radial_point(center, b, q), _radial_point(center, a, q), outward)
	for angle in [start, end]:
		var direction := -1.0 if angle == start else 1.0
		var outward := Vector3(-sin(angle), cos(angle), 0) * direction
		for side in range(1, section.size() - 1):
			mesh.triangle(_radial_point(center, angle, section[0]), _radial_point(center, angle, section[side]),
				_radial_point(center, angle, section[side + 1]), outward)
	return _mount(parent, kit, id, mesh, finish)


static func _radial_point(center: Vector3, angle: float, section: Vector2) -> Vector3:
	return center + Vector3(cos(angle) * section.x, sin(angle) * section.x, section.y)


static func _mount(parent: Node3D, kit: RefCounted, id: String, data: MeshData, finish: StringName) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = id
	piece.mesh = data.bake()
	piece.material_override = kit.material(finish)
	parent.add_child(piece)
	return piece
