extends RefCounted

const SCREEN_SHADER := preload("res://scripts/levels/operating_room/operating_room_screen.gdshader")
const LEFT_BENCH := Vector3(-3.08, 0.0, -2.25)
const LEFT_CABINET := Vector3(-4.62, 0.0, -3.73)
const RIGHT_BENCH := Vector3(3.78, 0.0, -2.75)
const CART_POSITION := Vector3(2.88, 0.0, 0.02)
const IV_POSITION := Vector3(-0.94, 0.0, -1.57)
const PUMP_POSITION := Vector3(-1.55, 0.0, -2.04)


static func build(parent: Node3D, kit: RefCounted) -> void:
	var stations: Node3D = kit.group(parent, "MedicalStations", Vector3.ZERO)
	_build_left_workbench(stations, kit)
	_build_storage_cabinet(stations, kit)
	_build_diagnostic_rack(stations, kit)
	_build_instrument_cart(stations, kit)
	_build_infusion_equipment(stations, kit)


static func _build_left_workbench(parent: Node3D, kit: RefCounted) -> void:
	var bench: Node3D = kit.group(parent, "PreparationWorkbench", LEFT_BENCH)
	kit.box(bench, "WornSteelCounter", Vector3(2.28, 0.11, 0.86), Vector3(0.0, 1.02, 0.03), "dark_metal", 0.023)
	kit.box(bench, "CounterApron", Vector3(2.22, 0.105, 0.06), Vector3(0.0, 0.925, 0.425), "metal", 0.01)
	kit.box(bench, "BackBrace", Vector3(2.05, 0.16, 0.06), Vector3(0.0, 0.415, -0.348), "metal", 0.008)
	for x: float in [-1.03, 1.03]:
		for z: float in [-0.325, 0.34]:
			kit.box(bench, "SquarePost", Vector3(0.073, 0.94, 0.075), Vector3(x, 0.512, z), "metal", 0.008)
			kit.box(bench, "PostPad", Vector3(0.105, 0.061, 0.11), Vector3(x, 0.031, z), "rubber", 0.007)
		kit.box(bench, "LowerSideBrace", Vector3(0.051, 0.047, 0.679), Vector3(x, 0.253, 0.009), "steel", 0.004)

	kit.box(bench, "UnderbenchDrawerBody", Vector3(0.62, 0.79, 0.68), Vector3(0.716, 0.562, 0.03), "metal", 0.022)
	for index in 3:
		var handle_y := 0.364 + float(index) * 0.234
		kit.box(bench, "Face%d" % (index + 1), Vector3(0.566, 0.215, 0.024), Vector3(0.716, handle_y, 0.376), "paint", 0.009)
		kit.box(bench, "DrawerPull%d" % (index + 1), Vector3(0.161, 0.022, 0.035), Vector3(0.721, handle_y + 0.036, 0.400), "steel", 0.004)
	kit.box(bench, "ServiceSkirt", Vector3(0.64, 0.07, 0.64), Vector3(0.704, 0.162, 0.015), "dark_metal", 0.009)
	kit.box(bench, "LowerPowerRail", Vector3(0.57, 0.115, 0.078), Vector3(-0.41, 0.75, -0.343), "plastic", 0.01)

	kit.box(bench, "UpperShelf", Vector3(2.17, 0.077, 0.46), Vector3(0.0, 1.435, -0.16), "dark_metal", 0.012)
	for x: float in [-0.995, 0.99]:
		kit.box(bench, "ShelfRiser", Vector3(0.08, 0.36, 0.345), Vector3(x, 1.25, -0.186), "metal", 0.008)
	kit.box(bench, "SampleBox", Vector3(0.39, 0.24, 0.303), Vector3(-0.738, 1.196, -0.072), "off_white", 0.014)
	kit.box(bench, "SampleBoxLid", Vector3(0.410, 0.041, 0.317), Vector3(-0.738, 1.321, -0.072), "paint", 0.006)
	kit.box(bench, "SampleBoxRecess", Vector3(0.122, 0.025, 0.010), Vector3(-0.738, 1.232, 0.083), "black", 0.003)

	kit.box(bench, "ImagingFoot", Vector3(0.29, 0.027, 0.23), Vector3(-0.688, 1.483, -0.132), "plastic", 0.008)
	kit.box(bench, "ImagingStem", Vector3(0.091, 0.188, 0.084), Vector3(-0.682, 1.585, -0.190), "metal", 0.009)
	_build_monitor(bench, kit, "ImagingMonitor", Vector3(-0.646, 1.918, -0.176), Vector3(-7, 13, 0), Vector2(0.99, 0.64), 0, 0.09, 0.30)
	kit.box(bench, "TelemetryRadio", Vector3(0.41, 0.142, 0.25), Vector3(0.267, 1.544, -0.178), "paint", 0.012)
	kit.box(bench, "TelemetryBand", Vector3(0.391, 0.061, 0.013), Vector3(0.267, 1.557, -0.049), "black", 0.003)
	for index in 3:
		var indicator_x := 0.180 + float(index) * 0.056
		kit.cylinder(bench, "TelemetryDial%d" % index, 0.018, 0.021, Vector3(indicator_x, 1.555, -0.033), "steel", 8, Vector3(90, 0, 0))
	_build_monitor(bench, kit, "AuxiliaryScope", Vector3(0.058, 1.594, 0.008), Vector3(-11, 10, 0), Vector2(0.31, 0.235), 2, 0.06, 0.67)

	for index in 3:
		var spine_x := 0.635 + float(index) * 0.141
		var binder_height: float = [0.356, 0.443, 0.401][index]
		kit.box(bench, "ArchiveBinder%d" % index, Vector3(0.124, binder_height, 0.262), Vector3(spine_x, 1.473 + binder_height * 0.5, -0.187), "paint", 0.008)
		kit.box(bench, "BinderTab%d" % index, Vector3(0.071, 0.037, 0.007), Vector3(spine_x, 1.68 + float(index) * 0.025, -0.052), "paper")
		kit.box(bench, "BinderSpine%d" % index, Vector3(0.119, 0.080, 0.007), Vector3(spine_x, 1.531, -0.052), "dark_metal", 0.003)

	_build_keys(bench, kit, "ImagingKeyboard", Vector3(-0.47, 1.091, 0.246), 0.56, "plastic")
	var controller: Node3D = kit.group(bench, "BedsideController", Vector3(0.29, 1.177, 0.16), Vector3(-17, 13, 0))
	kit.box(controller, "ControllerCase", Vector3(0.30, 0.15, 0.235), Vector3.ZERO, "plastic", 0.021)
	kit.box(controller, "IndicatorSocket", Vector3(0.121, 0.016, 0.102), Vector3(0.043, 0.079, 0.001), "black", 0.008)
	kit.box(controller, "AmberIndicator", Vector3(0.060, 0.010, 0.049), Vector3(0.046, 0.091, 0.002), "amber", 0.006)
	kit.cylinder(controller, "Dial", 0.041, 0.038, Vector3(-0.080, 0.078, 0.010), "rubber", 10)
	_add_document(bench, kit, "IntakeCard", Vector3(0.76, 1.077, 0.212), -17.0)
	_add_document(bench, kit, "BenchNotes", Vector3(-0.023, 1.077, 0.331), -8.0)
	kit.box(bench, "RearJunction", Vector3(0.158, 0.21, 0.08), Vector3(-0.64, 1.303, -0.345), "plastic", 0.009)
	_cable(bench, kit, "ImagingCable", [Vector3(-0.72, 1.75, -0.281), Vector3(-0.86, 1.64, -0.414), Vector3(-0.87, 1.45, -0.435), Vector3(-0.69, 1.308, -0.384)], "cable", 0.010)


static func _build_storage_cabinet(parent: Node3D, kit: RefCounted) -> void:
	var cabinet: Node3D = kit.group(parent, "SpecimenSupplyCabinet", LEFT_CABINET)
	kit.box(cabinet, "CabinetBody", Vector3(0.94, 2.16, 0.66), Vector3(0.0, 1.163, 0.0), "paint", 0.028)
	kit.box(cabinet, "InsetToePlinth", Vector3(0.84, 0.169, 0.56), Vector3(0.0, 0.085, 0.0), "dark_metal", 0.011)
	kit.box(cabinet, "FoldedTopCap", Vector3(0.96, 0.060, 0.68), Vector3(0.0, 2.253, 0.0), "steel", 0.012)
	for index in 2:
		var door_y := 0.646 + float(index) * 1.019
		kit.box(cabinet, "Recess%d" % index, Vector3(0.873, 0.969, 0.030), Vector3(0.0, door_y, 0.331), "dark_metal", 0.011)
		kit.box(cabinet, "ServiceDoor%d" % index, Vector3(0.83, 0.937, 0.037), Vector3(0.0, door_y, 0.35), "metal", 0.016)
		kit.box(cabinet, "Pull%d" % index, Vector3(0.039, 0.172, 0.047), Vector3(0.296, door_y + 0.086, 0.385), "rubber", 0.008)
		kit.box(cabinet, "TagBacking%d" % index, Vector3(0.25, 0.084, 0.011), Vector3(-0.161, door_y + 0.239, 0.371), "dark_metal", 0.003)
		kit.box(cabinet, "Tag%d" % index, Vector3(0.222, 0.058, 0.006), Vector3(-0.166, door_y + 0.241, 0.379), "off_white", 0.002)
	for index in 4:
		var slot_y := 0.294 + float(index) * 0.037
		kit.box(cabinet, "VentRecess%d" % index, Vector3(0.36, 0.017, 0.008), Vector3(-0.04, slot_y, 0.371), "black", 0.002)
		kit.box(cabinet, "PressedLouver%d" % index, Vector3(0.37, 0.011, 0.017), Vector3(-0.04, slot_y + 0.009, 0.38), "steel", 0.002)


static func _build_diagnostic_rack(parent: Node3D, kit: RefCounted) -> void:
	var rack: Node3D = kit.group(parent, "DiagnosticStation", RIGHT_BENCH, Vector3(0, -17, 0))
	kit.box(rack, "CastorPlinth", Vector3(1.07, 0.15, 0.71), Vector3(0, 0.10, 0), "dark_metal", 0.021)
	kit.box(rack, "EquipmentChassis", Vector3(1.28, 0.87, 0.85), Vector3(0, 0.558, 0), "metal", 0.030)
	kit.box(rack, "RoundedTop", Vector3(1.42, 0.094, 0.965), Vector3(0, 1.019, 0.025), "dark_metal", 0.022)
	for x: float in [-0.53, 0.53]:
		for z: float in [-0.314, 0.32]:
			_caster(rack, kit, Vector2(x, z), 0.066, 0.0)
	for index in 2:
		var shelf_y := 0.38 + float(index) * 0.30
		kit.box(rack, "ElectronicsBay%d" % index, Vector3(1.09, 0.243, 0.028), Vector3(0, shelf_y, 0.428), "paint", 0.012)
		kit.box(rack, "RackHandle%d" % index, Vector3(0.17, 0.039, 0.042), Vector3(-0.393, shelf_y + 0.039, 0.449), "plastic", 0.007)
		kit.box(rack, "RackVent%d" % index, Vector3(0.364, 0.077, 0.011), Vector3(0.205, shelf_y, 0.446), "black", 0.006)
		for slot in 3:
			kit.box(rack, "Slot%d" % slot, Vector3(0.337, 0.008, 0.008), Vector3(0.205, shelf_y - 0.022 + float(slot) * 0.020, 0.455), "steel", 0.002)
	kit.box(rack, "MonitorFoot", Vector3(0.53, 0.04, 0.32), Vector3(0.0, 1.082, -0.185), "metal", 0.011)
	kit.box(rack, "MonitorMast", Vector3(0.105, 1.47, 0.12), Vector3(0.0, 1.800, -0.237), "dark_metal", 0.014)
	for index in 2:
		var screen_y := 1.73 + float(index) * 0.59
		kit.box(rack, "ScreenBracket%d" % index, Vector3(0.22, 0.147, 0.23), Vector3(0.0, screen_y, -0.184), "steel", 0.012)
		_build_monitor(rack, kit, "DiagnosticMonitor%d" % index, Vector3(0, screen_y, -0.053), Vector3(-8, -2, 0), Vector2(1.02, 0.52), index, 0.10, 0.52 + float(index) * 0.23)
	_build_keys(rack, kit, "RackKeyboard", Vector3(0.0, 1.080, 0.300), 0.67, "off_white")
	_cable(rack, kit, "RackHarness", [Vector3(0.15, 2.30, -0.184), Vector3(0.27, 2.05, -0.365), Vector3(0.252, 1.552, -0.427), Vector3(0.17, 1.309, -0.398), Vector3(0.14, 1.063, -0.339)], "cable", 0.015)


static func _build_monitor(parent: Node3D, kit: RefCounted, node_name: String, center: Vector3, turn: Vector3, face_size: Vector2, layout: int, glow: float, phase: float) -> void:
	var monitor: Node3D = kit.group(parent, node_name, center, turn)
	var width := face_size.x
	var height := face_size.y
	var compact := width < 0.5
	var body_depth := 0.132 if compact else 0.255
	var rim_size := 0.019 if compact else 0.039
	kit.box(monitor, "VentilatedHousing", Vector3(width * 0.947, height * 0.926, body_depth), Vector3(0, 0, -body_depth * 0.44), "plastic", 0.023 if compact else 0.047)
	kit.box(monitor, "RearPanel", Vector3(width * 0.64, height * 0.64, 0.022), Vector3(0, 0, -body_depth * 0.934), "metal", 0.012)
	kit.box(monitor, "RaisedBezel", Vector3(width, height, 0.053), Vector3(0, 0, 0.032), "paint", 0.014 if compact else 0.025)
	kit.box(monitor, "BlackGasket", Vector3(width - rim_size, height - 1.36 * rim_size, 0.013), Vector3(0, 0.009, 0.059), "black", 0.012)
	_screen_surface(monitor, "DiagnosticPhosphor", Vector3(0, 0.010, 0.067), Vector2(width - rim_size * 1.75, height - rim_size * 2.04), layout, glow, phase)
	kit.box(monitor, "PowerPin", Vector3(rim_size * 0.49, rim_size * 0.209, 0.006), Vector3(width * 0.436, -height * 0.480, 0.053), "cyan", 0.002)
	for index in 4:
		var vent_x := width * (-0.235 + float(index) * 0.13)
		kit.box(monitor, "BackVent%d" % index, Vector3(width * 0.075, 0.015, body_depth * 0.346), Vector3(vent_x, height * 0.467, -body_depth * 0.53), "dark_metal", 0.003)


static func _screen_surface(parent: Node3D, node_name: String, at: Vector3, size: Vector2, layout: int, glow: float, phase: float) -> void:
	var quad := QuadMesh.new()
	quad.orientation = PlaneMesh.FACE_Z
	quad.size = size
	var finish := ShaderMaterial.new()
	finish.shader = SCREEN_SHADER
	finish.set_shader_parameter("diagnostic_layout", layout)
	finish.set_shader_parameter("glow_strength", glow)
	finish.set_shader_parameter("aspect_ratio", size.x / size.y)
	finish.set_shader_parameter("scan_phase", phase)
	var surface := MeshInstance3D.new()
	surface.name = node_name
	surface.position = at
	surface.mesh = quad
	surface.material_override = finish
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(surface)


static func _build_keys(parent: Node3D, kit: RefCounted, node_name: String, at: Vector3, width: float, key_finish: String) -> void:
	var keyboard: Node3D = kit.group(parent, node_name, at, Vector3(5, 0, 0))
	kit.box(keyboard, "Case", Vector3(width, 0.033, 0.189), Vector3.ZERO, "plastic", 0.009)
	kit.box(keyboard, "KeyBed", Vector3(width - 0.04, 0.013, 0.138), Vector3(0, 0.023, -0.011), "rubber", 0.004)
	var key_mesh := BoxMesh.new()
	key_mesh.size = Vector3((width - 0.085) / 7.0, 0.011, 0.024)
	var keys := MultiMesh.new()
	keys.transform_format = MultiMesh.TRANSFORM_3D
	keys.mesh = key_mesh
	keys.instance_count = 21
	for row in 3:
		for column in 7:
			var key_x := (float(column) - 3.0) * (width - 0.048) / 7.0
			var key_z := -0.062 + float(row) * 0.033
			keys.set_instance_transform(row * 7 + column, Transform3D(Basis.IDENTITY, Vector3(key_x, 0.034, key_z)))
	var keycaps := MultiMeshInstance3D.new()
	keycaps.name = "Keycaps"
	keycaps.multimesh = keys
	keycaps.material_override = kit.material(key_finish)
	keyboard.add_child(keycaps)
	kit.box(keyboard, "SpaceBar", Vector3(width * 0.37, 0.012, 0.024), Vector3(-0.036, 0.033, 0.039), key_finish, 0.003)


static func _add_document(parent: Node3D, kit: RefCounted, node_name: String, at: Vector3, yaw: float) -> void:
	var document: Node3D = kit.group(parent, node_name, at, Vector3(0, yaw, 0))
	kit.box(document, "Sheets", Vector3(0.215, 0.014, 0.297), Vector3.ZERO, "paper", 0.004)
	kit.box(document, "CreasedCorner", Vector3(0.046, 0.005, 0.059), Vector3(0.077, 0.009, -0.109), "off_white", 0.001, Vector3(0, 8, 0))
	kit.box(document, "Heading", Vector3(0.092, 0.002, 0.013), Vector3(-0.031, 0.009, -0.105), "steel")
	for index in 3:
		kit.box(document, "Print%d" % index, Vector3(0.143 - float(index) * 0.021, 0.002, 0.005), Vector3(-0.008 - float(index) * 0.010, 0.009, -0.051 + float(index) * 0.030), "paint")


static func _build_instrument_cart(parent: Node3D, kit: RefCounted) -> void:
	var cart: Node3D = kit.group(parent, "InstrumentCart", CART_POSITION, Vector3(0, -11, 0))
	for x: float in [-0.386, 0.386]:
		for z: float in [-0.242, 0.242]:
			kit.box(cart, "CartUpright", Vector3(0.04, 0.865, 0.044), Vector3(x, 0.582, z), "metal", 0.005)
			_caster(cart, kit, Vector2(x, z), 0.080, 0.0)
		kit.box(cart, "LowerBrace", Vector3(0.038, 0.047, 0.528), Vector3(x, 0.38, 0), "dark_metal", 0.004)
	kit.box(cart, "LowerTray", Vector3(0.811, 0.042, 0.530), Vector3(0, 0.419, 0), "dark_metal", 0.010)
	kit.box(cart, "InstrumentDeck", Vector3(0.88, 0.055, 0.60), Vector3(0, 1.025, 0), "steel", 0.011)
	for x: float in [-0.426, 0.426]:
		kit.box(cart, "LippedSide", Vector3(0.027, 0.035, 0.576), Vector3(x, 1.059, 0), "metal", 0.004)
	for z: float in [-0.287, 0.287]:
		kit.box(cart, "LippedEnd", Vector3(0.857, 0.035, 0.024), Vector3(0, 1.059, z), "metal", 0.003)
	for x: float in [-0.316, 0.316]:
		kit.beam(cart, "HandleReturn", Vector3(x, 1.001, 0.265), Vector3(x, 1.001, 0.414), 0.026, "steel", 8)
	kit.beam(cart, "HandleGrip", Vector3(-0.32, 1.001, 0.414), Vector3(0.32, 1.001, 0.414), 0.027, "rubber", 8)
	kit.box(cart, "SterileKit", Vector3(0.31, 0.11, 0.324), Vector3(0.204, 0.496, -0.045), "cloth", 0.021)
	kit.box(cart, "KitSeal", Vector3(0.077, 0.008, 0.321), Vector3(0.233, 0.551, -0.04), "off_white", 0.007)
	kit.box(cart, "TapedSpecimenCase", Vector3(0.214, 0.143, 0.196), Vector3(-0.234, 0.509, 0.077), "paint", 0.012)
	kit.box(cart, "SpecimenClosure", Vector3(0.089, 0.032, 0.013), Vector3(-0.234, 0.53, 0.179), "steel", 0.005)
	_add_document(cart, kit, "OpenChart", Vector3(0.010, 1.060, 0.104), -19.0)
	var board: Node3D = kit.group(cart, "ProppedClipboard", Vector3(0.181, 1.121, -0.153), Vector3(-23, 13, 0))
	kit.box(cart, "ClipboardRest", Vector3(0.217, 0.124, 0.106), Vector3(0.186, 1.099, -0.209), "plastic", 0.011)
	kit.box(board, "Backing", Vector3(0.293, 0.026, 0.185), Vector3.ZERO, "plastic", 0.005)
	kit.box(board, "Form", Vector3(0.263, 0.007, 0.156), Vector3(0, 0.015, 0.006), "paper", 0.003)
	kit.box(board, "SpringClip", Vector3(0.095, 0.015, 0.035), Vector3(0, 0.020, -0.067), "steel", 0.006)
	kit.box(cart, "InstrumentPan", Vector3(0.228, 0.028, 0.268), Vector3(-0.27, 1.077, -0.064), "dark_metal", 0.012)
	kit.beam(cart, "ProbeWithHandle", Vector3(-0.276, 1.104, -0.127), Vector3(-0.205, 1.104, 0.044), 0.009, "steel", 6)
	kit.beam(cart, "ProbeGrip", Vector3(-0.287, 1.105, -0.146), Vector3(-0.266, 1.105, -0.099), 0.014, "rubber", 6)
	kit.beam(cart, "Forceps", Vector3(-0.342, 1.104, 0.008), Vector3(-0.273, 1.104, 0.049), 0.006, "steel", 6)


static func _caster(parent: Node3D, kit: RefCounted, at: Vector2, radius: float, yaw: float) -> void:
	var swivel := Vector3(at.x, radius * 1.66, at.y)
	var axle := Vector3(at.x, radius, at.y)
	kit.cylinder(parent, "CasterSwivel", radius * 0.47, radius * 1.35, swivel, "steel", 8)
	kit.cylinder(parent, "RubberTread", radius, radius * 0.67, axle, "rubber", 12, Vector3(0, yaw, 90))
	var hub_axis := Vector3(cos(deg_to_rad(yaw)), 0, -sin(deg_to_rad(yaw)))
	kit.cylinder(parent, "WheelHub", radius * 0.43, radius * 0.72, axle + hub_axis * radius * 0.025, "dark_metal", 8, Vector3(0, yaw, 90))


static func _build_infusion_equipment(parent: Node3D, kit: RefCounted) -> void:
	var stand: Node3D = kit.group(parent, "InfusionPole", IV_POSITION)
	_infusion_base(stand, kit, 0.291)
	kit.cylinder(stand, "BasePost", 0.027, 1.24, Vector3(0, 0.726, 0), "steel", 10)
	kit.cylinder(stand, "TelescopingPost", 0.016, 0.965, Vector3(0, 1.701, 0), "steel", 10)
	kit.cylinder(stand, "HeightLock", 0.047, 0.098, Vector3(0, 1.254, 0), "plastic", 10)
	kit.beam(stand, "HookBar", Vector3(-0.238, 2.162, 0), Vector3(0.228, 2.162, 0), 0.013, "steel")
	kit.beam(stand, "LeftHook", Vector3(-0.207, 2.164, 0.015), Vector3(-0.207, 2.067, 0.028), 0.012, "steel")
	kit.beam(stand, "RightHook", Vector3(0.177, 2.164, 0.013), Vector3(0.201, 1.979, 0.060), 0.011, "steel")
	_infusion_bag(stand, kit, "LeftDripBag", Vector3(-0.207, 1.872, 0.028), 10.0)
	_infusion_bag(stand, kit, "RightDripBag", Vector3(0.201, 1.786, 0.060), -17.0)

	var pump: Node3D = kit.group(parent, "InfusionPump", PUMP_POSITION)
	_infusion_base(pump, kit, 0.208)
	kit.cylinder(pump, "MountPost", 0.022, 1.316, Vector3(0, 0.768, 0), "steel", 10)
	kit.box(pump, "RatchetClamp", Vector3(0.126, 0.111, 0.127), Vector3(0, 1.17, 0.003), "dark_metal", 0.013)
	kit.box(pump, "PumpBody", Vector3(0.303, 0.369, 0.175), Vector3(0, 1.218, 0.112), "paint", 0.025)
	kit.box(pump, "PumpFace", Vector3(0.251, 0.301, 0.024), Vector3(0, 1.217, 0.208), "off_white", 0.011)
	kit.box(pump, "PanelSurround", Vector3(0.205, 0.129, 0.014), Vector3(0, 1.29, 0.224), "black", 0.006)
	_screen_surface(pump, "FlowReadout", Vector3(0, 1.289, 0.233), Vector2(0.177, 0.097), 2, 0.06, 0.14)
	kit.box(pump, "RateRocker", Vector3(0.083, 0.045, 0.025), Vector3(-0.045, 1.156, 0.223), "plastic", 0.008)
	kit.cylinder(pump, "PumpStatusLight", 0.012, 0.010, Vector3(0.067, 1.16, 0.221), "amber", 8, Vector3(90, 0, 0))
	kit.box(pump, "IntakeConnector", Vector3(0.045, 0.073, 0.053), Vector3(0.159, 1.226, 0.118), "plastic", 0.006)

	var pump_inlet := PUMP_POSITION - IV_POSITION + Vector3(0.17, 1.238, 0.118)
	_cable(stand, kit, "LeftIVTube", [Vector3(-0.207, 1.638, 0.028), Vector3(-0.226, 1.526, 0.081), Vector3(-0.314, 1.420, 0.028), Vector3(-0.328, 1.359, -0.151), pump_inlet], "iv_bag", 0.008)
	_cable(stand, kit, "ReturnIVTube", [Vector3(0.201, 1.55, 0.06), Vector3(0.229, 1.432, 0.112), Vector3(0.192, 1.291, 0.147), Vector3(0.101, 1.226, 0.114), Vector3(0.022, 1.221, 0.020)], "iv_bag", 0.007)


static func _infusion_base(parent: Node3D, kit: RefCounted, spread: float) -> void:
	kit.cylinder(parent, "PressedBaseHub", 0.091, 0.118, Vector3(0, 0.111, 0), "metal", 10)
	for index in 4:
		var angle := TAU * float(index) / 4.0 + 0.38
		var out := Vector2(cos(angle), sin(angle)) * spread
		kit.beam(parent, "BaseSpoke%d" % index, Vector3(0, 0.125, 0), Vector3(out.x, 0.086, out.y), 0.025, "metal", 8)
		_caster(parent, kit, out, 0.047, rad_to_deg(angle))


static func _infusion_bag(parent: Node3D, kit: RefCounted, node_name: String, at: Vector3, yaw: float) -> void:
	var bag: Node3D = kit.group(parent, node_name, at, Vector3(0, yaw, 0))
	kit.box(bag, "SealedBag", Vector3(0.158, 0.373, 0.072), Vector3.ZERO, "iv_bag", 0.025)
	kit.box(bag, "LiquidChamber", Vector3(0.124, 0.168, 0.052), Vector3(0, -0.071, 0), "glass", 0.014)
	kit.box(bag, "Eyelet", Vector3(0.058, 0.036, 0.034), Vector3(0, 0.180, 0), "off_white", 0.005)
	kit.box(bag, "LotLabel", Vector3(0.091, 0.062, 0.005), Vector3(0.008, 0.041, 0.037), "paper", 0.004)
	kit.box(bag, "FillMark", Vector3(0.045, 0.007, 0.003), Vector3(0.020, -0.055, 0.038), "off_white")
	kit.cylinder(bag, "BagPort", 0.019, 0.050, Vector3(0, -0.194, 0), "off_white", 8)
	kit.cylinder(bag, "DripChamber", 0.013, 0.038, Vector3(0, -0.226, 0), "glass", 8)


static func _cable(parent: Node3D, kit: RefCounted, node_name: String, points: Array[Vector3], finish: String, radius: float) -> void:
	for segment in points.size() - 1:
		kit.beam(parent, "%s%d" % [node_name, segment], points[segment], points[segment + 1], radius, finish, 6)
