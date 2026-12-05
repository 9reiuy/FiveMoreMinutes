extends Node3D
## A presentation room for the independent character lighting lab.
## X runs across the view and positive Z is on the camera side of the room.

const SURFACE := preload("res://shaders/testing/rei_pixel_light_room.gdshader")
const DOOR_PLANE_X := -1.75
const DOOR_CLOSED_Z := 1.02
const DOOR_TRAVEL := 2.27

var _door_amount := 0.0
var _door_leaf: Node3D
var _slab: ShaderMaterial
var _concrete: ShaderMaterial
var _wall_panel: ShaderMaterial
var _wall_trim: ShaderMaterial
var _painted_green: ShaderMaterial
var _painted_green_dark: ShaderMaterial
var _door_paint: ShaderMaterial
var _steel: ShaderMaterial
var _rubber: ShaderMaterial
var _caution: ShaderMaterial
var _warm_ink: ShaderMaterial
var _pale_ink: ShaderMaterial


func _ready() -> void:
	_make_materials()
	_build_enclosure()
	_build_electrical_cabinet()
	_build_sliding_door()
	set_door_amount(_door_amount)


func set_door_amount(amount: float) -> void:
	_door_amount = clampf(amount, 0.0, 1.0)
	if _door_leaf != null:
		_door_leaf.position.z = DOOR_CLOSED_Z - (1.0 - _door_amount) * DOOR_TRAVEL


func _make_materials() -> void:
	_slab = _surface("Steel-trowelled floor", "505659", "282d2e", 0, Vector2(10, 23), 1.36)
	_concrete = _surface("Cast concrete", "596268", "40464a", 0, Vector2(35, 3), 2.1)
	_wall_panel = _surface("Slate wall enamel", "586366", "818482", 1, Vector2(49, 70))
	_wall_trim = _surface("Charcoal wall trim", "323b40", "4f5658", 2, Vector2(53, 22))
	_painted_green = _surface("Cabinet green-grey enamel", "61786d", "8c9180", 1, Vector2(33, 8))
	_painted_green_dark = _surface("Inset cabinet enamel", "53675f", "7e8679", 1, Vector2(3, 27))
	_door_paint = _surface("Sliding door blue-grey enamel", "59666e", "7b8284", 1, Vector2(15, 7))
	_steel = _surface("Brushed fasteners", "777f7e", "a0a197", 2, Vector2(20, 11))
	_rubber = _surface("Black gaskets and vents", "252d30", "454b4a", 2, Vector2(9, 54))
	_caution = _surface("Worn door safety paint", "363832", "b4a062", 3, Vector2(5, 3))
	_warm_ink = _surface("Ochre maintenance bands", "9e8353", "b3a17a", 1, Vector2(22, 4))
	_pale_ink = _surface("Identification plate", "b3ab92", "beb9a0", 1, Vector2(8, 3))


func _build_enclosure() -> void:
	var shell := _group(self, &"ServiceRoom")
	_box(shell, &"ConcreteFloor", Vector3(18.0, 0.20, 12.0), Vector3(0, -0.10, 2.01), _slab)
	_box(shell, &"RearConcrete", Vector3(18.0, 2.74, 0.24), Vector3(0, 1.37, -3.88), _concrete)
	_box(shell, &"RearToeKick", Vector3(17.98, 0.22, 0.065), Vector3(0, 0.11, -3.73), _wall_trim)
	_box(shell, &"RearCap", Vector3(18.0, 0.08, 0.32), Vector3(0, 2.75, -3.89), _wall_trim)
	for bay in [-7.50, -4.50, -1.50, 1.50, 4.50, 7.50]:
		_box(shell, &"LowerCladding", Vector3(2.95, 0.66, 0.040), Vector3(bay, 0.55, -3.744), _wall_panel)
		_box(shell, &"UpperCladding", Vector3(2.94, 1.39, 0.032), Vector3(bay, 1.66, -3.748), _wall_panel)
	_box(shell, &"RearServiceRail", Vector3(17.98, 0.102, 0.12), Vector3(0, 0.92, -3.75), _wall_trim)
	_box(shell, &"CableDuct", Vector3(17.9, 0.095, 0.105), Vector3(0, 2.48, -3.74), _wall_trim)
	_box(shell, &"CableDuctCover", Vector3(17.90, 0.033, 0.062), Vector3(0, 2.508, -3.68), _steel)
	for x in [-8.90, 8.90]:
		_box(shell, &"SideReturn", Vector3(0.20, 1.94, 5.60), Vector3(x, 0.97, -0.995), _concrete)
		_box(shell, &"SideWallCap", Vector3(0.27, 0.08, 5.60), Vector3(x, 1.98, -0.995), _wall_trim)
		_box(shell, &"EdgeCurb", Vector3(0.26, 0.14, 6.17), Vector3(x, 0.07, 4.89), _wall_trim)
	for x in [-6.0, -3.0, 0.0, 3.0, 6.0]:
		_box(shell, &"WallPost", Vector3(0.14, 2.68, 0.20), Vector3(x, 1.34, -3.68), _wall_trim)
		_box(shell, &"PostShoe", Vector3(0.23, 0.22, 0.29), Vector3(x, 0.11, -3.66), _rubber)
	# Shallow cable covers read as inlays at the normal gameplay angle.
	_box(shell, &"RearTrench", Vector3(10.2, 0.026, 0.32), Vector3(0, 0.014, -1.95), _wall_trim)
	for i in 8:
		_box(shell, &"TrenchLid", Vector3(1.23, 0.015, 0.278), Vector3(-4.48 + i * 1.28, 0.030, -1.95), _wall_panel)
	for x in [-5.2, 5.2]:
		_box(shell, &"ServiceLine", Vector3(0.049, 0.004, 6.40), Vector3(x, 0.003, 0.55), _warm_ink, false)


func _build_electrical_cabinet() -> void:
	var cabinet := _group(self, &"ElectricalCabinet", Vector3(2.10, 0, -2.57))
	_box(cabinet, &"Plinth", Vector3(1.52, 0.17, 0.93), Vector3(0, 0.085, 0), _rubber)
	_box(cabinet, &"Housing", Vector3(1.66, 1.65, 0.90), Vector3(0, 0.99, 0), _painted_green_dark)
	_box(cabinet, &"TopCap", Vector3(1.73, 0.09, 0.98), Vector3(0, 1.85, 0), _painted_green)
	_box(cabinet, &"TopPanel", Vector3(1.40, 0.034, 0.77), Vector3(0, 1.909, -0.025), _painted_green_dark)
	_box(cabinet, &"BackServiceCover", Vector3(1.36, 1.31, 0.042), Vector3(0, 0.98, -0.466), _wall_trim)
	_box(cabinet, &"NumberBand", Vector3(1.52, 0.185, 0.042), Vector3(0, 1.685, 0.466), _wall_trim)
	_box(cabinet, &"LowerRail", Vector3(1.52, 0.112, 0.050), Vector3(0, 0.235, 0.465), _painted_green)
	_box(cabinet, &"LatchRail", Vector3(0.043, 1.28, 0.030), Vector3(0, 0.945, 0.463), _rubber)
	for side in [-1, 1]:
		var sash := _group(cabinet, &"DoorPanel", Vector3(side * 0.393, 0.945, 0.482))
		_box(sash, &"FoldedDoor", Vector3(0.73, 1.27, 0.072), Vector3.ZERO, _painted_green)
		_box(sash, &"InsetSkin", Vector3(0.62, 1.14, 0.028), Vector3(0, 0, 0.044), _painted_green_dark)
		for y in [-0.48, 0.46]:
			_box(sash, &"Knuckle", Vector3(0.083, 0.12, 0.096), Vector3(side * 0.376, y, 0.015), _steel)
		for y in [-0.15, 0.06]:
			_box(sash, &"HandleFoot", Vector3(0.063, 0.062, 0.085), Vector3(-side * 0.205, y, 0.088), _wall_trim)
		_box(sash, &"PullHandle", Vector3(0.056, 0.25, 0.047), Vector3(-side * 0.205, -0.045, 0.128), _steel)
		_box(cabinet, &"FlangedSide", Vector3(0.038, 1.35, 0.68), Vector3(side * 0.842, 0.98, -0.03), _painted_green)
	_box(cabinet, &"DocumentPlate", Vector3(0.31, 0.157, 0.019), Vector3(-0.460, 1.347, 0.548), _pale_ink, false)
	for y in [1.319, 1.350, 1.380]:
		_box(cabinet, &"PlateRule", Vector3(0.20, 0.014, 0.006), Vector3(-0.465, y, 0.559), _wall_trim, false)
	_box(cabinet, &"FuseLabel", Vector3(0.22, 0.086, 0.019), Vector3(0.49, 1.69, 0.495), _warm_ink, false)
	_box(cabinet, &"TopVentTray", Vector3(0.69, 0.029, 0.43), Vector3(-0.34, 1.937, -0.06), _rubber)
	for i in 5:
		_box(cabinet, &"TopVentLouvre", Vector3(0.59, 0.042, 0.046), Vector3(-0.34, 1.958, -0.21 + i * 0.075), _wall_panel)
	for x in [-0.61, 0.61]:
		for z in [-0.335, 0.315]:
			_box(cabinet, &"CapFastener", Vector3(0.064, 0.023, 0.064), Vector3(x, 1.932, z), _steel)
	_box(cabinet, &"TopCableShoe", Vector3(0.29, 0.083, 0.26), Vector3(0.42, 1.961, -0.18), _wall_trim)
	_box(cabinet, &"SideVentTray", Vector3(0.024, 0.36, 0.53), Vector3(0.868, 0.45, -0.025), _rubber)
	for y in [0.32, 0.40, 0.48, 0.56]:
		_box(cabinet, &"SideVentLouvre", Vector3(0.034, 0.034, 0.46), Vector3(0.881, y, -0.025), _wall_trim)


func _build_sliding_door() -> void:
	var assembly := _group(self, &"IsolationDoor", Vector3(DOOR_PLANE_X, 0, 0))
	_box(assembly, &"TrackPlinth", Vector3(0.40, 0.045, 4.69), Vector3(0, 0.023, -0.215), _rubber)
	_box(assembly, &"CautionThreshold", Vector3(0.28, 0.013, 2.16), Vector3(0, 0.049, 1.015), _caution, false)
	_box(assembly, &"Header", Vector3(0.34, 0.155, 4.78), Vector3(0, 2.704, -0.21), _wall_trim)
	_box(assembly, &"HeaderServiceCover", Vector3(0.08, 0.086, 4.69), Vector3(0.179, 2.730, -0.21), _steel)
	_box(assembly, &"ClosingJamb", Vector3(0.27, 2.62, 0.16), Vector3(0, 1.34, 2.17), _wall_trim)
	_box(assembly, &"JambShoe", Vector3(0.34, 0.18, 0.25), Vector3(0, 0.09, 2.17), _rubber)
	_box(assembly, &"Bumper", Vector3(0.165, 2.51, 0.040), Vector3(0, 1.32, 2.075), _rubber)
	_box(assembly, &"PocketBack", Vector3(0.43, 2.66, 0.11), Vector3(0, 1.34, -2.53), _wall_trim)
	for side in [-1, 1]:
		_box(assembly, &"PocketCover", Vector3(0.088, 2.48, 2.36), Vector3(side * 0.171, 1.31, -1.31), _wall_panel)
		_box(assembly, &"PocketMouth", Vector3(0.11, 2.565, 0.09), Vector3(side * 0.171, 1.35, -0.13), _wall_trim)
		for y in [0.385, 2.28]:
			_box(assembly, &"PocketStiffener", Vector3(0.035, 0.085, 2.28), Vector3(side * 0.222, y, -1.32), _steel)
	_box(assembly, &"JambControl", Vector3(0.15, 0.34, 0.125), Vector3(0.17, 1.025, 2.18), _wall_panel)
	_box(assembly, &"JambControlPlate", Vector3(0.024, 0.19, 0.095), Vector3(0.25, 1.06, 2.18), _rubber)
	_box(assembly, &"JambSwitch", Vector3(0.024, 0.055, 0.055), Vector3(0.268, 1.10, 2.18), _warm_ink)

	_door_leaf = _group(assembly, &"MovingDoorLeaf")
	# Keep the shadow caster solid from below Rei to above the warm lamp ray.
	_box(_door_leaf, &"DoorPlate", Vector3(0.128, 2.64, 2.20), Vector3(0, 1.345, 0), _door_paint)
	for side in [-1, 1]:
		_box(_door_leaf, &"PressedSkin", Vector3(0.034, 2.35, 1.94), Vector3(side * 0.075, 1.36, -0.035), _door_paint)
		for y in [0.23, 0.85, 1.91, 2.48]:
			_box(_door_leaf, &"Stiffener", Vector3(0.022, 0.067, 1.82), Vector3(side * 0.097, y, -0.04), _wall_trim)
		_box(_door_leaf, &"LeadingEdgeMark", Vector3(0.027, 1.88, 0.13), Vector3(side * 0.076, 1.32, 0.954), _caution)
	_box(_door_leaf, &"DoorSeal", Vector3(0.17, 2.59, 0.052), Vector3(0, 1.343, 1.078), _rubber)


func _surface(label: String, pigment: String, wear: String, kind: int, offset: Vector2, spacing := 1.18) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.resource_name = label
	material.shader = SURFACE
	material.set_shader_parameter("base_colour", Color(pigment))
	material.set_shader_parameter("wear_colour", Color(wear))
	material.set_shader_parameter("surface_kind", kind)
	material.set_shader_parameter("surface_offset", offset)
	material.set_shader_parameter("seam_spacing", spacing)
	return material


func _group(parent: Node3D, label: StringName, at := Vector3.ZERO) -> Node3D:
	var group := Node3D.new()
	group.name = label
	group.position = at
	parent.add_child(group, true)
	return group


func _box(parent: Node3D, label: StringName, dimensions: Vector3, at: Vector3, material: Material, shadow := true) -> void:
	var box := BoxMesh.new()
	box.size = dimensions
	var mesh := MeshInstance3D.new()
	mesh.name = label
	mesh.position = at
	mesh.mesh = box
	mesh.layers = 1
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh, true)
