extends RefCounted
## Physical keypad of the ice-blue sample. Keys pivot and travel independently of the LCD.

const SHAPE := preload("res://scripts/ui/preview/no_signal_handset_mesh.gd")
const LEGENDS := preload("res://assets/ui/preview/no_signal_handset/square_key_legends.svg")
const PAD_CENTRE := Vector2(0.0, -0.49)
const DIRECTION_OFFSET := 0.229
const INK := Color("#344752")
const DIGITS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#"]
const LETTERS := ["", "ABC", "DEF", "GHI", "JKL", "MNO", "PQRS", "TUV", "WXYZ", "", "+", ""]

static func build(shell: FlipPhoneShell, frame: Material, sheet: Material, backing: Material, key_blue: Material, highlight: Material) -> void:
	var deck := Node3D.new()
	deck.name = "PhysicalKeyPlane"
	deck.position = Vector3(0, -0.72, 0.118)
	shell._pointer_pose.add_child(deck)
	shell._key_plane = deck

	var length := 3.19
	var centre_y := -0.72 - length * 0.5
	SHAPE.panel(shell._pointer_pose, "LowerCase", Vector3(0, centre_y, -0.034), Vector3(1.60, length, 0.18), 0.043, 0.013, frame)
	SHAPE.panel(shell._pointer_pose, "BatteryCover", Vector3(0, centre_y - 0.08, -0.126), Vector3(1.51, length - 0.37, 0.017), 0.036, 0.007, sheet)
	SHAPE.panel(deck, "KeybedSeam", Vector3(0, -length * 0.5 - 0.03, -0.062), Vector3(1.555, length - 0.19, 0.015), 0.034, 0.004, backing)
	SHAPE.panel(deck, "PaleKeyFace", Vector3(0, -length * 0.5 - 0.03, -0.048), Vector3(1.542, length - 0.204, 0.025), 0.031, 0.006, sheet)

	_build_rocker(shell, deck, backing, key_blue, highlight)
	_build_side_keys(shell, deck, key_blue)
	_build_dialling_keys(shell, deck, sheet)
	SHAPE.panel(deck, "MicrophonePort", Vector3(0.61, -length + 0.24, -0.034), Vector3(0.041, 0.024, 0.005), 0.010, 0.002, backing)

static func _build_rocker(shell: FlipPhoneShell, deck: Node3D, backing: Material, key_blue: Material, highlight: Material) -> void:
	var seat := SHAPE.panel(deck, "DpadSupportSeat", Vector3(PAD_CENTRE.x, PAD_CENTRE.y, -0.032), Vector3(0.66, 0.66, 0.014), 0.026, 0.005, backing)
	seat.set_meta(&"key_clearance_role", &"dpad_fixed")
	var rocker := _square_rim(deck, "DpadMovingRing", Vector3(PAD_CENTRE.x, PAD_CENTRE.y, 0.002), 0.644, 0.308, 0.018, key_blue)
	rocker.set_meta(&"key_clearance_role", &"dpad_moving")
	shell._ring_mesh = rocker
	shell._ring_rest_rotation = rocker.rotation
	shell._ring_rest_z = rocker.position.z

	var rim := _square_rim(deck, "ConfirmSocket", Vector3(PAD_CENTRE.x, PAD_CENTRE.y, -0.001), 0.298, 0.223, 0.029, highlight)
	rim.set_meta(&"key_clearance_role", &"centre_fixed")
	var confirm := SHAPE.panel(deck, "ConfirmMovingKey", Vector3(PAD_CENTRE.x, PAD_CENTRE.y, 0.012), Vector3(0.212, 0.212, 0.023), 0.010, 0.005, key_blue)
	confirm.set_meta(&"key_clearance_role", &"centre_moving")
	shell._centre_mesh = confirm
	shell._centre_rest_z = confirm.position.z
	shell._key(&"confirm", PAD_CENTRE, Vector2(0.212, 0.212), confirm)

	var directions: Array[StringName] = [&"up", &"left", &"down", &"right"]
	for index in directions.size():
		# Local +Y points toward the display.
		var offset := Vector2(0.0, DIRECTION_OFFSET).rotated(index * PI / 2.0)
		var extent := Vector2(0.60, 0.157) if index % 2 == 0 else Vector2(0.157, 0.60)
		shell._key(directions[index], PAD_CENTRE + offset, extent, rocker)
		var mark := _print_icon(rocker, 0, Vector3(offset.x, offset.y, 0.010), 0.122)
		mark.rotation.z = index * PI / 2.0

static func _square_rim(parent: Node3D, label: String, position: Vector3, outer_size: float, bore_size: float, depth: float, material: Material) -> MeshInstance3D:
	var outer := SHAPE.rounded(Vector2.ONE * outer_size, 0.017, 2)
	var face := SHAPE.rounded(Vector2.ONE * (outer_size - 0.012), 0.013, 2)
	var bore := SHAPE.rounded(Vector2.ONE * bore_size, 0.009, 2)
	var lip := SHAPE.rounded(Vector2.ONE * (bore_size + 0.008), 0.012, 2)
	var z := depth * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	st.set_smooth_group(0)
	SHAPE.band(st, lip, z, face, z)
	st.set_smooth_group(1)
	SHAPE.band(st, face, z, outer, z - 0.004)
	SHAPE.band(st, outer, z - 0.004, outer, -z)
	st.set_smooth_group(2)
	SHAPE.band(st, outer, -z, bore, -z)
	st.set_smooth_group(3)
	SHAPE.band(st, bore, -z, bore, z - 0.003)
	SHAPE.band(st, bore, z - 0.003, lip, z)
	return SHAPE.finish(parent, label, position, st, material)

static func _build_side_keys(shell: FlipPhoneShell, deck: Node3D, colour: Material) -> void:
	for i in 4:
		var pos := Vector2(-0.550 if i % 2 == 0 else 0.550, -0.302 if i < 2 else -0.686)
		var label: String = ["HomeMovingKey", "BackMovingKey", "MailCap", "CameraCap"][i]
		var button := SHAPE.panel(deck, label, Vector3(pos.x, pos.y, -0.014), Vector3(0.267, 0.282, 0.036), 0.019, 0.007, colour)
		_print_icon(button, i + 1, Vector3(0, 0, 0.020), 0.171)
		if i < 2:
			button.set_meta(&"key_clearance_role", &"soft_moving")
			shell._key(&"home" if i == 0 else &"back", pos, Vector2(0.267, 0.282), button)

static func _print_icon(parent: Node3D, cell: int, position: Vector3, width: float) -> Sprite3D:
	var mark := Sprite3D.new()
	mark.name = "KeyLegend"
	mark.texture = LEGENDS
	mark.region_enabled = true
	mark.region_rect = Rect2(cell * 64, 0, 64, 64)
	mark.pixel_size = width / 64.0
	mark.shaded = true
	mark.double_sided = false
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mark.position = position
	parent.add_child(mark)
	return mark

static func _build_dialling_keys(shell: FlipPhoneShell, deck: Node3D, material: Material) -> void:
	for column in 3:
		var action: String = ["CALL", "CLR", "END"][column]
		var top := Vector3((column - 1) * 0.465, -1.065, -0.026)
		var button := SHAPE.stamp(deck, "CallControl_" + action, top, SHAPE.rounded(Vector2(0.434, 0.216), 0.020, 2), 0.025, material)
		shell._label(button, action, Vector3(0, 0, 0.014), 7, INK)
	var cap := SHAPE.rounded(Vector2(0.434, 0.308), 0.020, 2)
	for index in 12:
		var top := Vector3((index % 3 - 1) * 0.465, -1.43 - floori(index / 3.0) * 0.398, -0.020)
		var button := SHAPE.stamp(deck, "NumericKey_" + str(index), top, cap, 0.034, material)
		shell._label(button, DIGITS[index], Vector3(-0.089, 0, 0.019), 15, INK)
		if not LETTERS[index].is_empty():
			shell._label(button, LETTERS[index], Vector3(0.079, -0.006, 0.019), 6, INK)
