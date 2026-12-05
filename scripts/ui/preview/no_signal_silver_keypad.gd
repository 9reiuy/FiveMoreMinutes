extends RefCounted
## Lower casting and mechanical keys of the silver handset.

const SHAPE := preload("res://scripts/ui/preview/no_signal_handset_mesh.gd")
const LEGENDS := preload("res://assets/ui/preview/no_signal_handset/square_key_legends.svg")
const PAD_CENTRE := Vector2(0, -0.473)
const DIRECTION_OFFSET := 0.235
const INK := Color("#414950")
const DIGITS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#"]
const LETTERS := ["", "ABC", "DEF", "GHI", "JKL", "MNO", "PQRS", "TUV", "WXYZ", "", "+", ""]


static func build(shell: FlipPhoneShell, frame: Material, deck: Material, metal: Material, trim: Material, seam: Material) -> void:
	var plane := Node3D.new()
	plane.name = "PhysicalKeyPlane"
	plane.position = Vector3(0, -0.72, 0.118)
	shell._pointer_pose.add_child(plane)
	shell._key_plane = plane
	var length := 3.28
	var centre_y := plane.position.y - length * 0.5
	SHAPE.panel(shell._pointer_pose, "LowerCase", Vector3(0, centre_y, -0.044), Vector3(1.78, length, 0.185), 0.30, 0.045, frame)
	SHAPE.panel(shell._pointer_pose, "LowerPolishedRim", Vector3(0, centre_y, 0.046), Vector3(1.732, length - 0.047, 0.034), 0.277, 0.013, trim)
	SHAPE.panel(shell._pointer_pose, "BatteryCoverSeam", Vector3(0, centre_y - 0.05, -0.134), Vector3(1.61, length - 0.246, 0.020), 0.245, 0.008, seam)
	SHAPE.panel(shell._pointer_pose, "BatteryCover", Vector3(0, centre_y - 0.05, -0.143), Vector3(1.575, length - 0.281, 0.024), 0.227, 0.009, frame)
	SHAPE.panel(plane, "KeybedSeam", Vector3(0, -length * 0.5, -0.055), Vector3(1.666, length - 0.12, 0.018), 0.242, 0.006, seam)
	SHAPE.panel(plane, "SilverKeyFace", Vector3(0, -length * 0.5, -0.043), Vector3(1.629, length - 0.16, 0.040), 0.224, 0.015, deck)

	_build_rocker(shell, metal, trim, seam)
	_build_controls(shell, metal, trim, seam)
	_build_number_sheet(shell, deck, seam)
	SHAPE.panel(plane, "MicrophonePort", Vector3(0.305, -2.905, -0.022), Vector3(0.050, 0.028, 0.007), 0.013, 0.002, seam)
	SHAPE.panel(plane, "AccessoryNotch", Vector3(0, -3.072, -0.022), Vector3(0.748, 0.090, 0.010), 0.027, 0.004, seam)
	SHAPE.panel(plane, "AccessoryPlug", Vector3(0, -3.072, -0.020), Vector3(0.701, 0.047, 0.011), 0.019, 0.004, frame)


static func _build_rocker(shell: FlipPhoneShell, metal: Material, trim: Material, seam: Material) -> void:
	var plane := shell._key_plane
	var centre := Vector3(PAD_CENTRE.x, PAD_CENTRE.y, 0.006)
	var bearing := _round_cap(plane, "DpadSupportSeat", centre - Vector3(0, 0, 0.027), 0.359, 0.019, 0.007, seam)
	bearing.set_meta(&"key_clearance_role", &"dpad_fixed")
	var rim := _turned_ring(plane, "DpadTrim", centre - Vector3(0, 0, 0.015), PackedVector2Array([
		Vector2(0.339, 0.007), Vector2(0.351, 0.007), Vector2(0.360, 0.001),
		Vector2(0.360, -0.012), Vector2(0.339, -0.012),
	]), trim)
	rim.set_meta(&"key_clearance_role", &"dpad_fixed")
	var rocker := _turned_ring(plane, "DpadMovingRing", centre, PackedVector2Array([
		Vector2(0.131, 0.011), Vector2(0.319, 0.011), Vector2(0.331, 0.004),
		Vector2(0.331, -0.015), Vector2(0.124, -0.015), Vector2(0.124, 0.005),
	]), metal)
	rocker.set_instance_shader_parameter(&"circular_finish", true)
	rocker.set_meta(&"key_clearance_role", &"dpad_moving")
	shell._ring_mesh = rocker
	shell._ring_rest_rotation = rocker.rotation
	shell._ring_rest_z = rocker.position.z

	var socket := _turned_ring(plane, "ConfirmSocket", centre - Vector3(0, 0, 0.012), PackedVector2Array([
		Vector2(0.113, 0.003), Vector2(0.121, 0.003), Vector2(0.121, -0.017), Vector2(0.113, -0.017),
	]), seam)
	socket.set_meta(&"key_clearance_role", &"centre_fixed")
	var confirm := _round_cap(plane, "ConfirmMovingKey", centre + Vector3(0, 0, 0.007), 0.108, 0.027, 0.012, trim)
	confirm.set_meta(&"key_clearance_role", &"centre_moving")
	shell._centre_mesh = confirm
	shell._centre_rest_z = confirm.position.z
	shell._key(&"confirm", PAD_CENTRE, Vector2.ONE * 0.178, confirm)

	var directions: Array[StringName] = [&"up", &"left", &"down", &"right"]
	for index in directions.size():
		var angle := index * PI * 0.5
		var offset := Vector2(0, DIRECTION_OFFSET).rotated(angle)
		var extent := Vector2(0.387, 0.146) if index % 2 == 0 else Vector2(0.146, 0.387)
		shell._key(directions[index], PAD_CENTRE + offset, extent, rocker)
		var marker := _print_icon(rocker, 0, Vector3(offset.x, offset.y, 0.012), 0.106, INK)
		marker.rotation.z = angle


static func _build_controls(shell: FlipPhoneShell, metal: Material, trim: Material, seam: Material) -> void:
	var plane := shell._key_plane
	var red := shell._material("silver_key_end_ink", Color("#951f24"), 0.62)
	var green := shell._material("silver_key_call_ink", Color("#14764c"), 0.62)
	for paint in [red, green]:
		paint.set_meta(&"finish_texture", seam.get_meta(&"finish_texture"))
		paint.set_meta(&"finish_strength", 0.08)
	for column in 2:
		var side := -1.0 if column == 0 else 1.0
		var x := side * 0.570
		SHAPE.panel(plane, "TrimWing", Vector3(side * 0.517, PAD_CENTRE.y, -0.022), Vector3(0.315, 0.043, 0.022), 0.018, 0.006, trim)
		var soft_position := Vector2(x, -0.273)
		var soft_action := &"home" if column == 0 else &"back"
		var soft_name := "HomeMovingKey" if column == 0 else "BackMovingKey"
		_round_cap(plane, "SoftkeySeat", Vector3(x, soft_position.y, -0.020), 0.140, 0.018, 0.008, seam)
		var soft := _round_cap(plane, soft_name, Vector3(x, soft_position.y, 0), 0.126, 0.030, 0.012, metal)
		soft.set_meta(&"key_clearance_role", &"soft_moving")
		_print_icon(soft, column + 1, Vector3(0, 0, 0.016), 0.139, INK)
		shell._key(soft_action, soft_position, Vector2.ONE * 0.212, soft)

		var call_y := -0.683
		_round_cap(plane, "CallControlSeat", Vector3(x, call_y, -0.019), 0.135, 0.018, 0.007, seam)
		var call := _round_cap(plane, "CallEndCap" if column == 0 else "CallStartCap", Vector3(x, call_y, -0.004), 0.121, 0.030, 0.012, metal)
		var mark := _stamp_receiver(call, red if column == 0 else green)
		mark.rotation.z = side * 0.23

	for column in 3:
		var position := Vector3((column - 1) * 0.462, -0.98, -0.004)
		_round_cap(plane, "ShortcutSeat", position - Vector3(0, 0, 0.020), 0.093, 0.021, 0.006, seam)
		var shortcut := _round_cap(plane, "ShortcutCap", position, 0.081, 0.022, 0.008, trim)
		shell._label(shortcut, ["+", "C", "="][column], Vector3(0, 0, 0.012), 10, INK)


static func _build_number_sheet(shell: FlipPhoneShell, metal: Material, seam: Material) -> void:
	var plane := shell._key_plane
	SHAPE.panel(plane, "NumberKeyWell", Vector3(0, -1.970, -0.027), Vector3(1.377, 1.479, 0.017), 0.107, 0.006, seam)
	for index in 12:
		var x := (index % 3 - 1) * 0.441
		var y := -1.416 - floori(float(index) / 3.0) * 0.368
		var cap := SHAPE.panel(plane, "NumberKey" + DIGITS[index], Vector3(x, y, -0.011), Vector3(0.425, 0.337, 0.026), 0.042, 0.010, metal)
		shell._label(cap, DIGITS[index], Vector3(-0.083, 0.006, 0.015), 15, INK)
		if not LETTERS[index].is_empty():
			shell._label(cap, LETTERS[index], Vector3(0.079, -0.005, 0.015), 6, INK)


static func _stamp_receiver(parent: Node3D, material: Material) -> MeshInstance3D:
	var path := PackedVector2Array([
		Vector2(-0.041, -0.023), Vector2(-0.039, -0.005), Vector2(-0.015, 0.003), Vector2(0.020, 0.001),
		Vector2(0.038, -0.007), Vector2(0.044, -0.023), Vector2(0.068, -0.026), Vector2(0.078, -0.011),
		Vector2(0.073, 0.008), Vector2(0.050, 0.026), Vector2(0.018, 0.036), Vector2(-0.012, 0.036),
		Vector2(-0.043, 0.029), Vector2(-0.068, 0.011), Vector2(-0.075, -0.013), Vector2(-0.064, -0.026),
	])
	return SHAPE.stamp(parent, "ReceiverLegend", Vector3(0, 0, 0.016), path, 0.0018, material)


static func _print_icon(parent: Node3D, cell: int, at: Vector3, width: float, ink: Color) -> Sprite3D:
	var marker := Sprite3D.new()
	marker.name = "KeyLegend"
	marker.texture = LEGENDS
	marker.region_enabled = true
	marker.region_rect = Rect2(cell * 64, 0, 64, 64)
	marker.pixel_size = width / 64.0
	marker.modulate = ink
	marker.shaded = true
	marker.double_sided = false
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	marker.position = at
	parent.add_child(marker)
	return marker


static func _circle(radius: float, segments: int) -> PackedVector2Array:
	var contour := PackedVector2Array()
	for index in segments:
		contour.append(Vector2.from_angle(TAU * index / segments) * radius)
	return contour


static func _turned_ring(parent: Node3D, label: String, at: Vector3, profile: PackedVector2Array, material: Material) -> MeshInstance3D:
	var contour: Array[PackedVector2Array] = []
	for point in profile:
		contour.append(_circle(point.x, 36))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	for index in profile.size():
		var next := (index + 1) % profile.size()
		st.set_smooth_group(index)
		SHAPE.band(st, contour[index], profile[index].y, contour[next], profile[next].y)
	return SHAPE.finish(parent, label, at, st, material)


static func _round_cap(parent: Node3D, label: String, at: Vector3, radius: float, depth: float, bevel: float, material: Material) -> MeshInstance3D:
	var rim := _circle(radius, 24)
	var face := _circle(radius - bevel, 24)
	var z := depth * 0.5
	var bevel_z := minf(bevel * 0.63, z * 0.8)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	st.set_smooth_group(0)
	SHAPE.cap(st, face, z)
	st.set_smooth_group(1)
	SHAPE.band(st, face, z, rim, z - bevel_z)
	SHAPE.band(st, rim, z - bevel_z, rim, -z + bevel_z)
	SHAPE.band(st, rim, -z + bevel_z, face, -z)
	st.set_smooth_group(2)
	SHAPE.cap(st, face, -z, true)
	return SHAPE.finish(parent, label, at, st, material)
