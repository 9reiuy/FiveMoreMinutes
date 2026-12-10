extends RefCounted

const PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
const TARP := preload("res://scripts/levels/operating_room/operating_room_tarp.gd")
const MARKING_FONT := preload("res://assets/fonts/signage/ChakraPetch-Bold.ttf")


static func build(parent: Node3D, kit: RefCounted) -> void:
	_build_structure(parent, kit)
	var utilities: Node3D = kit.group(parent, "WallServices", Vector3.ZERO)
	_build_wall_services(utilities, kit)
	var approach: Node3D = kit.group(parent, "EntryAndFloor", Vector3.ZERO)
	_build_entry_equipment(approach, kit)
	_build_preparation_props(approach, kit)
	_build_floor_details(approach, kit)


static func _build_structure(parent: Node3D, kit: RefCounted) -> void:
	var floor: MeshInstance3D = kit.box(parent, "ConcreteSlab", Vector3(11.46, 0.32, 12.23), Vector3(0, -0.16, 1.58), &"wet_floor")
	floor.set_instance_shader_parameter(&"drain_center", Vector2(1.94, 2.98))
	kit.box(parent, "RearConcreteWall", Vector3(11.56, 4.20, 0.27), Vector3(0, 2.09, -4.51), &"concrete", 0.017)
	kit.box(parent, "LeftConcreteWall", Vector3(0.27, 4.40, 12.56), Vector3(-5.70, 2.19, 1.85), &"wall_dark", 0.018)
	kit.box(parent, "RightConcreteWall", Vector3(0.27, 4.20, 7.84), Vector3(5.70, 2.09, -0.48), &"concrete", 0.018)
	kit.box(parent, "RightVestibuleReturn", Vector3(0.27, 4.40, 5.34), Vector3(5.70, 2.19, 6.11), &"wall_dark", 0.018)
	kit.box(parent, "LeftEntryReturn", Vector3(6.26, 0.72, 0.18), Vector3(-2.44, 0.36, 5.02), &"wall_dark", 0.016)
	kit.box(parent, "RightEntryReturn", Vector3(1.70, 1.08, 0.18), Vector3(4.76, 0.54, 5.02), &"wall_dark", 0.016)
	var ceiling: Node3D = kit.group(parent, "Ceiling", Vector3.ZERO)
	kit.box(ceiling, "CeilingSlab", Vector3(11.58, 0.20, 13.62), Vector3(0, 4.32, 2.26), &"wall_dark", 0.025)
	kit.box(ceiling, "RearUtilitySoffit", Vector3(11.58, 0.15, 2.34), Vector3(0, 4.15, -3.35), &"dark_metal", 0.023)
	for z: float in [-2.52, 0.60, 3.45]:
		kit.box(ceiling, "CeilingJoist", Vector3(11.27, 0.12, 0.14), Vector3(0, 4.18, z), &"dark_metal", 0.010)
	kit.box(parent, "RearCeilingHeader", Vector3(11.54, 0.36, 0.50), Vector3(0, 3.97, -4.06), &"dark_metal", 0.031)
	kit.box(parent, "RearBaseboard", Vector3(11.04, 0.22, 0.082), Vector3(0.0, 0.12, -4.32), &"dark_metal", 0.013)
	for side: float in [-1.0, 1.0]:
		kit.box(parent, "SideBaseboard", Vector3(0.084, 0.22, 7.63), Vector3(side * 5.53, 0.12, -0.44), &"dark_metal", 0.012)
		kit.box(parent, "SideCableBeam", Vector3(0.34, 0.27, 6.96), Vector3(side * 5.39, 3.98, -0.79), &"dark_metal", 0.026)
		kit.box(parent, "StructuralPier", Vector3(0.45, 3.74, 0.35), Vector3(side * 5.41, 1.88, -4.15), &"dark_metal", 0.022)
		var curb_height := 0.77 if side < 0.0 else 1.13
		kit.box(parent, "EntranceCurbEnd", Vector3(0.15, curb_height, 0.27), Vector3(2.30 + side * 1.60, curb_height * 0.5, 5.03), &"dark_metal", 0.018)
	for index in 6:
		var x := -2.69 + float(index) * 1.43
		var skin := &"wall" if index % 3 != 0 else &"concrete"
		kit.box(parent, "RearServicePanel", Vector3(1.40, 2.68, 0.092), Vector3(x, 1.61, -4.30), skin, 0.014)
		kit.box(parent, "RearUpperPanel", Vector3(1.40, 0.72, 0.083), Vector3(x, 3.34, -4.30), &"wall_dark", 0.014)
		for side: float in [-1.0, 1.0]:
			kit.cylinder(parent, "PanelFastener", 0.023, 0.012, Vector3(x + side * 0.61, 2.83, -4.245), &"dark_metal", 6, Vector3(90, 0, 0))
	for index in 5:
		var z := -3.71 + float(index) * 1.40
		kit.box(parent, "RightWallPanel", Vector3(0.078, 2.56, 1.36), Vector3(5.54, 1.58, z), &"wall_dark" if index == 4 else &"wall", 0.014)
		kit.box(parent, "WallBumper", Vector3(0.14, 0.094, 1.38), Vector3(5.48, 0.82, z), &"metal", 0.010)
	kit.box(parent, "ThresholdSteel", Vector3(3.02, 0.019, 0.34), Vector3(2.30, 0.006, 5.06), &"steel", 0.006)


static func _build_wall_services(parent: Node3D, kit: RefCounted) -> void:
	var hatch: Node3D = kit.group(parent, "PersonnelHatch", Vector3(-4.26, 0, -4.26))
	kit.box(hatch, "DoorFrame", Vector3(1.62, 2.77, 0.20), Vector3(0, 1.39, 0.0), &"dark_metal", 0.031)
	kit.box(hatch, "Recess", Vector3(1.38, 2.52, 0.14), Vector3(0, 1.34, 0.056), &"black", 0.019)
	kit.box(hatch, "SlidingSteelDoor", Vector3(1.21, 2.40, 0.12), Vector3(-0.014, 1.33, 0.107), &"wall_dark", 0.017)
	kit.box(hatch, "LowerKickPlate", Vector3(1.12, 0.28, 0.029), Vector3(-0.01, 0.34, 0.193), &"steel", 0.010)
	kit.box(hatch, "InspectionGlassGasket", Vector3(0.71, 0.48, 0.043), Vector3(0, 1.75, 0.185), &"rubber", 0.019)
	kit.box(hatch, "InspectionGlass", Vector3(0.64, 0.403, 0.021), Vector3(0, 1.75, 0.212), &"glass", 0.014)
	kit.box(hatch, "DoorHandle", Vector3(0.045, 0.26, 0.125), Vector3(0.42, 1.03, 0.225), &"steel", 0.014)
	kit.box(hatch, "LatchReader", Vector3(0.16, 0.31, 0.093), Vector3(0.74, 1.21, 0.101), &"dark_metal", 0.015)
	kit.box(hatch, "LatchStatus", Vector3(0.041, 0.024, 0.009), Vector3(0.74, 1.29, 0.156), &"amber", 0.004)
	kit.box(hatch, "StaffDoorPlate", Vector3(0.44, 0.17, 0.022), Vector3(-0.05, 2.30, 0.189), &"metal", 0.007)
	_stamp(hatch, "DoorMarking", "OHI   03", Vector3(-0.05, 2.30, 0.203), 0.0046)
	kit.box(parent, "UpperServiceRaceway", Vector3(9.84, 0.17, 0.19), Vector3(0.34, 3.38, -4.11), &"dark_metal", 0.012)
	for x: float in [-4.30, -2.57, -0.58, 1.60, 3.65, 4.87]:
		kit.box(parent, "RacewayClip", Vector3(0.11, 0.23, 0.26), Vector3(x, 3.38, -4.105), &"metal", 0.008)
	var vent: Node3D = kit.group(parent, "ReturnAirGrille", Vector3(3.14, 3.02, -4.20))
	kit.box(vent, "RecessedGrilleFrame", Vector3(1.43, 0.37, 0.087), Vector3.ZERO, &"metal", 0.024)
	kit.box(vent, "GrilleInterior", Vector3(1.31, 0.27, 0.019), Vector3(0, 0, 0.051), &"black", 0.012)
	for index in 6:
		kit.box(vent, "AngledLouver", Vector3(1.29, 0.022, 0.045), Vector3(0, -0.102 + index * 0.039, 0.071), &"wall_dark", 0.004, Vector3(-21, 0, 0))
	for index in 3:
		var height := 0.71 + index * 0.82
		kit.box(parent, "LeftUtilityPanel", Vector3(0.20, 0.68, 1.14), Vector3(-5.43, height, -0.78), &"metal", 0.028)
		kit.box(parent, "UtilityPanelSeam", Vector3(0.021, 0.47, 0.87), Vector3(-5.32, height, -0.78), &"wall_dark", 0.008)
		kit.box(parent, "UtilityLatch", Vector3(0.040, 0.20, 0.052), Vector3(-5.30, height, -0.40), &"steel", 0.009)
	var manifold: Node3D = kit.group(parent, "MedicalGasManifold", Vector3(-5.45, 1.46, -2.33), Vector3(0, 90, 0))
	kit.box(manifold, "WallMount", Vector3(0.78, 0.36, 0.12), Vector3.ZERO, &"metal", 0.023)
	kit.beam(manifold, "SupplyHeader", Vector3(-0.32, -0.11, 0.10), Vector3(0.32, -0.11, 0.10), 0.034, &"steel")
	for x: float in [-0.226, 0.0, 0.226]:
		kit.cylinder(manifold, "GaugeBezel", 0.073, 0.063, Vector3(x, 0.052, 0.09), &"dark_metal", 10, Vector3(90, 0, 0))
		kit.cylinder(manifold, "GaugeFace", 0.060, 0.014, Vector3(x, 0.052, 0.131), &"paper", 10, Vector3(90, 0, 0))
		kit.box(manifold, "GaugeNeedle", Vector3(0.008, 0.045, 0.008), Vector3(x, 0.064, 0.144), &"dark_metal", 0.002, Vector3(0, 0, 37))
		kit.cylinder(manifold, "PressureValve", 0.045, 0.081, Vector3(x, -0.11, 0.122), &"rubber", 8, Vector3(90, 0, 0))
	var pipes := PIPES.for_section(parent)
	pipes.add_pipe(PackedVector3Array([Vector3(-5.37, 3.68, 2.39), Vector3(-5.37, 3.68, -3.87), Vector3(-4.96, 3.68, -4.09), Vector3(4.94, 3.68, -4.09)]), Transform3D.IDENTITY, kit.material(&"dark_metal"), 0.100)
	pipes.add_pipe(PackedVector3Array([Vector3(-5.33, 1.22, -1.54), Vector3(-5.33, 3.36, -1.54), Vector3(-5.33, 3.57, -1.77), Vector3(-5.33, 3.64, -3.91)]), Transform3D.IDENTITY, kit.material(&"steel"), 0.055)
	pipes.add_pipe(_cable_curve(PackedVector3Array([Vector3(-5.33, 3.78, 2.04), Vector3(-5.33, 3.12, 1.75), Vector3(-5.26, 2.70, 1.12), Vector3(-5.24, 2.85, 0.88), Vector3(-5.24, 3.36, 1.14), Vector3(-5.30, 3.61, 0.66), Vector3(-5.30, 3.65, -1.42)])), Transform3D.IDENTITY, kit.material(&"cable"), 0.052)
	pipes.add_pipe(_cable_curve(PackedVector3Array([Vector3(-5.28, 3.69, 1.13), Vector3(-5.24, 3.07, 0.71), Vector3(-5.20, 2.75, 0.14), Vector3(-5.19, 2.91, -0.10), Vector3(-5.22, 3.37, -0.32), Vector3(-5.27, 3.58, -1.09), Vector3(-5.30, 3.63, -1.65)])), Transform3D.IDENTITY, kit.material(&"dark_metal"), 0.036)
	pipes.add_pipe(PackedVector3Array([Vector3(4.61, 3.30, -4.14), Vector3(4.61, 2.67, -4.14), Vector3(4.89, 2.45, -4.14), Vector3(4.89, 1.14, -4.14)]), Transform3D.IDENTITY, kit.material(&"cable"), 0.042)
	pipes.bake()


static func _build_entry_equipment(parent: Node3D, kit: RefCounted) -> void:
	var posts := [Vector3(-4.96, 0, 1.25), Vector3(-2.98, 0, 1.35), Vector3(-4.96, 0, -0.07)]
	for post: Vector3 in posts:
		kit.cylinder(parent, "StanchionFoot", 0.18, 0.065, post + Vector3(0, 0.035, 0), &"rubber", 10)
		kit.cylinder(parent, "Stanchion", 0.041, 0.83, post + Vector3(0, 0.46, 0), &"dark_metal", 8)
		kit.cylinder(parent, "BeltCartridge", 0.057, 0.115, post + Vector3(0, 0.870, 0), &"metal", 10)
	_barrier_belt(parent, kit, posts[0] + Vector3(0, 0.86, 0), posts[1] + Vector3(0, 0.86, 0))
	_barrier_belt(parent, kit, posts[2] + Vector3(0, 0.86, 0), posts[0] + Vector3(0, 0.86, 0))
	var stand: Node3D = kit.group(parent, "ParkedExaminationLamp", Vector3(4.71, 0, 2.00), Vector3(0, -16, 0))
	kit.cylinder(stand, "LowerUpright", 0.037, 1.42, Vector3(0, 0.76, 0), &"dark_metal", 8)
	kit.cylinder(stand, "TelescopicSteel", 0.024, 1.14, Vector3(0, 1.97, 0), &"metal", 8)
	kit.cylinder(stand, "HeightLock", 0.055, 0.105, Vector3(0, 1.41, 0), &"rubber", 8)
	kit.beam(stand, "TiltKnuckle", Vector3(0, 2.45, 0), Vector3(0, 2.61, -0.14), 0.037, &"dark_metal")
	kit.box(stand, "LampVisor", Vector3(0.58, 0.24, 0.29), Vector3(0, 2.62, -0.23), &"dark_metal", 0.045, Vector3(-22, 0, 0))
	kit.box(stand, "UnlitReflector", Vector3(0.47, 0.112, 0.014), Vector3(0, 2.57, -0.087), &"metal", 0.020, Vector3(-22, 0, 0))
	for index in 3:
		var angle := TAU * float(index) / 3.0 + 0.3
		var toe := Vector3(cos(angle) * 0.39, 0.052, sin(angle) * 0.39)
		kit.beam(stand, "TripodLeg", Vector3(0, 0.36, 0), toe, 0.025, &"dark_metal")
		kit.box(stand, "TripodRubberFoot", Vector3(0.109, 0.046, 0.080), Vector3(toe.x, 0.024, toe.z), &"rubber", 0.012)


static func _build_preparation_props(parent: Node3D, kit: RefCounted) -> void:
	var cart: Node3D = kit.group(parent, "CylinderTrolley", Vector3(-4.85, 0, 2.59), Vector3(0, 14, 0))
	kit.box(cart, "WeightBearingFootplate", Vector3(0.92, 0.084, 0.47), Vector3(0, 0.17, 0.026), &"metal", 0.018)
	kit.beam(cart, "WheelAxle", Vector3(-0.48, 0.12, -0.12), Vector3(0.48, 0.12, -0.12), 0.028, &"steel")
	for x: float in [-0.43, 0.43]:
		kit.cylinder(cart, "TrolleyRubberTyre", 0.125, 0.067, Vector3(x, 0.128, -0.12), &"rubber", 12, Vector3(0, 0, 90))
		kit.cylinder(cart, "WheelBearing", 0.061, 0.072, Vector3(x, 0.128, -0.12), &"metal", 10, Vector3(0, 0, 90))
		kit.beam(cart, "TrolleyUpright", Vector3(x * 0.82, 0.18, -0.13), Vector3(x * 0.82, 1.48, -0.26), 0.023, &"dark_metal")
		kit.box(cart, "TrolleyHeel", Vector3(0.10, 0.16, 0.10), Vector3(x * 0.76, 0.08, 0.21), &"rubber", 0.010)
	kit.beam(cart, "TrolleyHandle", Vector3(-0.35, 1.48, -0.26), Vector3(0.35, 1.48, -0.26), 0.036, &"rubber")
	for x: float in [-0.195, 0.195]:
		var outer := &"metal" if x > 0.0 else &"paint"
		kit.cylinder(cart, "SteelCylinder", 0.175, 1.02, Vector3(x, 0.72, 0.028), outer, 14)
		kit.cylinder(cart, "CylinderShoulder", 0.147, 0.105, Vector3(x, 1.258, 0.028), &"metal", 12)
		kit.cylinder(cart, "ValveGuard", 0.098, 0.132, Vector3(x, 1.37, 0.028), &"dark_metal", 10)
		kit.cylinder(cart, "RetentionBand", 0.181, 0.117, Vector3(x, 0.83, 0.028), &"rubber", 14)
		kit.box(cart, "HandlingPlate", Vector3(0.138, 0.076, 0.014), Vector3(x, 0.95, 0.204), &"off_white", 0.003)
	kit.beam(cart, "BottleRetentionBar", Vector3(-0.35, 0.84, 0.183), Vector3(0.35, 0.84, 0.183), 0.024, &"metal")

	var stool: Node3D = kit.group(parent, "PreparationStool", Vector3(-2.63, 0, -0.57))
	kit.cylinder(stool, "SeatBacking", 0.255, 0.067, Vector3(0, 0.525, 0), &"dark_metal", 12)
	kit.cylinder(stool, "VinylSeat", 0.247, 0.079, Vector3(0, 0.583, 0), &"upholstery", 12)
	kit.cylinder(stool, "HeightPiston", 0.036, 0.22, Vector3(0, 0.42, 0), &"steel", 10)
	kit.cylinder(stool, "HeightSleeve", 0.058, 0.30, Vector3(0, 0.247, 0), &"metal", 10)
	for index in 5:
		var angle := index * TAU / 5.0 + 0.47
		var edge := Vector3(cos(angle) * 0.30, 0.076, sin(angle) * 0.30)
		kit.beam(stool, "CasterArm", Vector3(0, 0.156, 0), edge, 0.025, &"dark_metal")
		kit.cylinder(stool, "CasterWheel", 0.036, 0.031, Vector3(edge.x, 0.036, edge.z), &"rubber", 9, Vector3(0, rad_to_deg(angle), 90))


static func _barrier_belt(parent: Node3D, kit: RefCounted, start: Vector3, end: Vector3) -> void:
	var axis := end - start
	var length := axis.length()
	var belt: Node3D = kit.group(parent, "RetractableBelt", (start + end) * 0.5, Vector3(0, rad_to_deg(atan2(-axis.z, axis.x)), 0))
	kit.box(belt, "WovenBelt", Vector3(length - 0.06, 0.06, 0.016), Vector3.ZERO, &"rubber", 0.004)
	var stripe := StandardMaterial3D.new()
	stripe.albedo_color = Color("244c68")
	stripe.roughness = 0.92
	stripe.metallic_specular = 0.12
	var mark := SurfaceTool.new()
	mark.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(1, int(length / 0.093)):
		var x := -length * 0.5 + 0.093 * index
		for side: float in [-1.0, 1.0]:
			var a := Vector3(x - 0.026, -0.025, side * 0.009)
			var b := Vector3(x - 0.002, -0.025, side * 0.009)
			var c := Vector3(x + 0.029, 0.025, side * 0.009)
			var d := Vector3(x + 0.005, 0.025, side * 0.009)
			var order := [a, d, c, a, c, b] if side > 0 else [a, b, c, a, c, d]
			for vertex: Vector3 in order:
				mark.set_normal(Vector3(0, 0, side))
				mark.add_vertex(vertex)
	var strip := MeshInstance3D.new()
	strip.name = "BlueSafetyChevrons"
	strip.mesh = mark.commit()
	strip.material_override = stripe
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	belt.add_child(strip)


static func _build_floor_details(parent: Node3D, kit: RefCounted) -> void:
	var drain: Node3D = kit.group(parent, "FloorDrain", Vector3(1.94, 0, 2.98))
	kit.box(drain, "DrainFlange", Vector3(0.44, 0.021, 0.88), Vector3(0, 0.008, 0), &"metal", 0.008)
	kit.box(drain, "DrainRecess", Vector3(0.34, 0.013, 0.78), Vector3(0, 0.020, 0), &"black", 0.005)
	for index in 12:
		kit.box(drain, "DrainCrossbar", Vector3(0.36, 0.010, 0.024), Vector3(0, 0.026, -0.354 + index * 0.064), &"steel", 0.002)
	var tarp := TARP.new()
	tarp.build(parent)
	var cables := PIPES.for_section(parent)
	var cable_diameter := 0.041
	for path: Array in [
		[Vector3(-2.56, 0.74, -1.78), Vector3(-2.51, 0.28, -1.66), Vector3(-2.31, 0.024, -1.39), Vector3(-2.18, 0.024, -0.64), Vector3(-2.49, 0.024, 0.18), Vector3(-2.04, 0.025, 0.95), Vector3(-1.32, 0.025, 1.26), Vector3(-0.42, 0.025, 1.45), Vector3(0.31, 0.032, 0.96)],
		[Vector3(3.68, 0.64, -2.37), Vector3(3.48, 0.19, -2.12), Vector3(3.34, 0.023, -1.50), Vector3(3.19, 0.023, -1.17), Vector3(2.61, 0.023, -0.86), Vector3(1.99, 0.023, -0.20), Vector3(1.87, 0.023, 0.83), Vector3(1.24, 0.029, 1.41), Vector3(0.80, 0.047, 1.18)],
		[Vector3(-5.36, 0.055, 3.72), Vector3(-3.88, 0.026, 3.55), Vector3(-2.83, 0.026, 3.27), Vector3(-1.88, 0.026, 3.05), Vector3(-1.35, 0.026, 2.63), Vector3(-1.14, 0.027, 1.99), Vector3(-0.68, 0.029, 1.65)],
	]:
		var curve := _cable_curve(PackedVector3Array(path))
		cables.add_pipe(tarp.lay_cable(curve, cable_diameter * 0.5), Transform3D.IDENTITY, kit.material(&"cable"), cable_diameter)
	var roll := PackedVector3Array()
	for index in 24:
		var t := index / 23.0
		var angle := TAU * 1.78 * t
		var radius := lerpf(0.31, 0.185, t)
		roll.append(Vector3(2.10 + cos(angle) * radius, 0.021 + 0.024 * t, 1.40 + sin(angle) * radius))
	cables.add_pipe(roll, Transform3D.IDENTITY, kit.material(&"cable"), 0.038)
	cables.bake()


static func _cable_curve(knots: PackedVector3Array) -> PackedVector3Array:
	var points := PackedVector3Array([knots[0]])
	for index in knots.size() - 1:
		var start := knots[index]
		var finish := knots[index + 1]
		var previous := knots[maxi(index - 1, 0)]
		var next := knots[mini(index + 2, knots.size() - 1)]
		var divisions := maxi(3, ceili(start.distance_to(finish) / 0.14))
		for step in range(1, divisions + 1):
			var point := start.cubic_interpolate(finish, previous, next, float(step) / float(divisions))
			point.y = maxf(0.023, point.y)
			points.append(point)
	return points


static func _stamp(parent: Node3D, node_name: String, text: String, at: Vector3, scale_px: float) -> void:
	var stamp := Label3D.new()
	stamp.name = node_name
	stamp.text = text
	stamp.font = MARKING_FONT
	stamp.font_size = 29
	stamp.outline_size = 0
	stamp.pixel_size = scale_px
	stamp.position = at
	stamp.modulate = Color(0.35, 0.46, 0.46)
	stamp.shaded = true
	stamp.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	parent.add_child(stamp)
