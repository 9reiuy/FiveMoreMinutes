extends "res://scripts/ui/preview/no_signal_phone_shell.gd"
## Rounded silver handset for the No Signal preview.

const SILVER_KEYPAD := preload("res://scripts/ui/preview/no_signal_silver_keypad.gd")
const COVER_SETBACK := 0.123

class LiveFinishBridge extends FinishBridge:
	const REFLECTION_REFRESH_USEC := 650_000
	var _refresh_due := 0

	func _process(delta: float) -> void:
		var now := Time.get_ticks_usec()
		if _source_is_3d and now >= _refresh_due:
			_refresh_due = now + REFLECTION_REFRESH_USEC
			request_capture()
		super._process(delta)

	func _sync_environment_and_lights() -> void:
		super._sync_environment_and_lights()
		for camera in _face_cameras:
			if camera.environment != _source_environment:
				camera.environment = _source_environment

func create_environment_bridge() -> PhoneEnvironmentBridge:
	var bridge := LiveFinishBridge.new()
	bridge.compensate_light_distance = true
	return bridge

func _build_handset() -> void:
	var frame := _surface("silver_case", "c7cbd0", PEBBLE, 0.22, 0.40, 0.29)
	var face := _surface("silver_face", "d4d6d9", PEBBLE, 0.16, 0.45, 0.26)
	var deck := _surface("silver_keybed", "bdc1c6", PEBBLE, 0.22, 0.48, 0.27)
	var metal := _surface("satin_nickel", "c6cbd1", BRUSH, 0.31, 0.37, 0.56)
	var trim := _surface("bright_nickel", "dde1e5", BRUSH, 0.20, 0.27, 0.53)
	var seam := _surface("case_seam", "666c75", PEBBLE, 0.17, 0.51, 0.18)
	var seal := _surface("recessed_glass_seal", "171b23", PEBBLE, 0.16, 0.53, 0.06)

	_lid.position = Vector3(0, -.648, .17)
	_closed_angle = PI - .030
	_build_silver_cover(frame, face, trim, seam, seal)
	# The front glass rests behind the hinge axis when the handset folds.
	for part: Node3D in _lid.get_children():
		part.position.z -= COVER_SETBACK
	_build_silver_hinge(frame, metal, trim, seal)
	SILVER_KEYPAD.build(self, frame, deck, metal, trim, seam)
	_finish_assembly(.89, trim)

func _build_silver_cover(frame: Material, face: Material, trim: Material, seam: Material, seal: Material) -> void:
	var centre := Vector3(0, 1.661, 0)
	SHAPE.panel(_lid, "UpperCase", centre, Vector3(1.76, 3.29, .178), .346, .045, frame)
	SHAPE.panel(_lid, "FrontTrim", centre + Vector3(0, 0, .077), Vector3(1.716, 3.242, .030), .326, .012, trim)
	SHAPE.panel(_lid, "FrontGasket", centre + Vector3(0, 0, .090), Vector3(1.674, 3.200, .016), .305, .006, seam)
	SHAPE.panel(_lid, "ReceiverFace", centre + Vector3(0, 0, .102), Vector3(1.643, 3.170, .027), .288, .009, face, true)
	SHAPE.panel(_lid, "RearSeal", centre - Vector3(0, 0, .078), Vector3(1.710, 3.244, .030), .322, .011, seam)
	SHAPE.panel(_lid, "RearCover", centre - Vector3(0, 0, .093), Vector3(1.680, 3.214, .027), .308, .014, frame)

	var lcd := Vector3(0, 1.66, .133)
	SHAPE.panel(_lid, "WindowSeal", lcd - Vector3(0, 0, .011), Vector3(GLASS_SIZE.x + .062, GLASS_SIZE.y + .059, .018), .027, .007, seal)
	_add_display(lcd, GLASS_SIZE)

	for y in [.355, 2.976]:
		SHAPE.panel(_lid, "BezelJoint", Vector3(0, y, .116), Vector3(1.550, .011, .004), .004, .001, seam)
	_disc(_lid, Vector3(.274, 3.056, .117), .055, .008, trim, 20).name = "SensorRim"
	_disc(_lid, Vector3(.274, 3.056, .122), .044, .006, seal, 20).name = "SensorGlass"
	_disc(_lid, Vector3(.483, 3.041, .116), .031, .005, seam, 16).name = "AmbientSensor"
	SHAPE.panel(_lid, "VolumeRocker", Vector3(-.884, 1.76, -.015), Vector3(.037, .29, .056), .016, .007, trim)

func _build_silver_hinge(frame: Material, metal: Material, trim: Material, seal: Material) -> void:
	SHAPE.panel(_pointer_pose, "HingeSocket", _lid.position + Vector3(0, -.017, -.050), Vector3(.824, .196, .161), .046, .021, seal)
	_cylinder(_pointer_pose, _lid.position, 1.515, .052, seal, true, 20).name = "PivotAxle"
	_cylinder(_lid, Vector3.ZERO, .763, .102, metal, true, 32).name = "LidBarrel"
	for side in [-1, 1]:
		var centre := _lid.position + Vector3(side * .602, -.024, -.023)
		SHAPE.panel(_pointer_pose, "HingeCheek", centre, Vector3(.429, .196, .181), .074, .032, frame)
		_cylinder(_pointer_pose, _lid.position + Vector3(side * .401, 0, 0), .026, .078, trim, true, 24).name = "PivotCollar"
	SHAPE.panel(_pointer_pose, "LanyardMount", Vector3(.823, -.685, .051), Vector3(.138, .108, .090), .037, .017, frame)
