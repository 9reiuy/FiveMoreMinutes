extends "res://scripts/ui/melatonin_interaction.gd"
## Retired with the illustrated bedroom on 2026-12-05. The scene and art stay in the project and are not a formal entry.
## Use the original grab/shake/dispense/consume state machine, with a second camera at the desk.
const OPEN_HAND := preload("res://art/preview/portrait_bedroom/right_open.scn")
const GRIP_HAND := preload("res://art/preview/portrait_bedroom/right_grip.scn")
const PALM := preload("res://art/preview/portrait_bedroom/left_palm.scn")
@export var show_instructions := true
var stage := Node3D.new()
var lens := Camera3D.new()
var open_hand: Node3D
var grip_hand: Node3D
var palm: Node3D
var vial := Node3D.new()
var cap := MeshInstance3D.new()
var cap_departure := Transform3D.IDENTITY
var cap_released := false
var tablet := MeshInstance3D.new()
var table_vial: MeshInstance3D
var home_camera: Camera3D
var tabletop_center: Vector3
var grip_basis := Basis(Vector3.BACK, .46)*Basis(Vector3.RIGHT, 1.18)*Basis(Vector3.FORWARD, .72)
var palm_basis := Basis(Vector3.BACK, -.27)*Basis(Vector3.RIGHT, 1.13)*Basis(Vector3.FORWARD, PI)


func bind_room(room: Node3D) -> void:
	right_hand.hide()
	table_bottle_sprite.hide()
	pill_sprite.hide()
	home_camera = room.get_node("PortraitCamera")
	table_vial = room.get_node("Room/Medicine")
	tabletop_center = table_vial.to_global(table_vial.mesh.get_aabb().get_center())
	stage.name = "MedicineCloseup"
	room.add_child(stage)
	lens.name = "DeskCamera"
	lens.fov = 47
	lens.near = .025
	stage.add_child(lens)
	lens.position = Vector3(-2.77, 1.276, 1.31)
	lens.look_at(Vector3(-2.455, .794, .60))
	var closeup := room.get_node_or_null(^"MedicineView") as Marker3D
	if closeup:
		lens.global_transform = closeup.global_transform
	open_hand = OPEN_HAND.instantiate()
	grip_hand = GRIP_HAND.instantiate()
	palm = PALM.instantiate()
	for hand: Node3D in [open_hand, grip_hand, palm]:
		stage.add_child(hand)
	stage.add_child(vial)
	var body_mesh := ArrayMesh.new()
	var lid_mesh := ArrayMesh.new()
	for i in table_vial.mesh.get_surface_count():
		var finish := table_vial.get_active_material(i)
		var target := lid_mesh if finish.resource_name == "Blue lacquer joinery" else body_mesh
		target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, table_vial.mesh.surface_get_arrays(i))
		target.surface_set_material(target.get_surface_count()-1, finish)
	var copy := MeshInstance3D.new()
	copy.mesh = body_mesh
	vial.add_child(copy)
	copy.position = -table_vial.mesh.get_aabb().get_center()
	cap.mesh = lid_mesh
	stage.add_child(cap)
	var mouth := MeshInstance3D.new()
	var throat := CylinderMesh.new()
	throat.top_radius = .021
	throat.bottom_radius = .021
	throat.height = .001
	throat.radial_segments = 20
	var inside := StandardMaterial3D.new()
	inside.albedo_color = Color("#30231d")
	throat.material = inside
	mouth.mesh = throat
	mouth.position = Vector3(0, .057, 0)
	vial.add_child(mouth)
	var shape := CapsuleMesh.new()
	shape.radius = .0055
	shape.height = .016
	shape.radial_segments = 12
	shape.rings = 3
	var coat := StandardMaterial3D.new()
	coat.albedo_color = Color("#efe7d8")
	coat.roughness = .80
	shape.material = coat
	tablet.mesh = shape
	stage.add_child(tablet)
	stage.hide()
	visibility_changed.connect(_restore_room)


func open(state: Dictionary) -> void:
	cap_released = false
	stage.show()
	lens.make_current()
	bottle_grab_marker.position = lens.unproject_position(tabletop_center)
	super.open(state)


func force_cancel() -> void:
	# After the swallow has debited stock, closing the hand exit must also finish the night's count.
	var already_swallowed := visible and consumed
	super.force_cancel()
	if already_swallowed:
		completed.emit()


func _restore_room() -> void:
	if visible or not is_instance_valid(home_camera) or not home_camera.is_inside_tree(): return
	home_camera.make_current()
	stage.hide()
	table_vial.show()


func _update_right_hand_visual() -> void:
	if not is_instance_valid(open_hand) or not visible: return
	var point := Vector2(size.x+95, size.y+55).lerp(right_hand_position, hand_reach_progress)
	if dispensing:
		point = point.lerp(Vector2(size.x*.68, size.y*.52), left_enter_progress)
		point += Vector2(size.x*.52, 30)*right_exit_progress
	var wrist_basis := lens.global_basis*grip_basis
	var shake := deg_to_rad(config.melatonin_bottle_rotation_degrees)*clampf(bottle_offset.x/34., -1, 1)
	var tilt := shake + .66*bottle_flip_progress
	wrist_basis = wrist_basis.rotated(lens.global_basis.z, tilt)
	var aim := lens.project_position(point, .55)
	var grip_center := Vector3(0, -.018, -.075)
	var hand_transform := Transform3D(wrist_basis, aim-wrist_basis*grip_center)
	open_hand.global_transform = hand_transform
	grip_hand.global_transform = hand_transform
	open_hand.visible = not table_bottle_taken
	grip_hand.visible = table_bottle_taken
	vial.visible = table_bottle_taken
	vial.global_position = aim+lens.global_basis*Vector3(-.014, -.003, -.001)
	vial.global_basis = Basis(lens.global_basis.z, tilt*1.3)
	# The fingertips curl round the scaled bottle, putting the cap just above the thumb.
	vial.scale = Vector3.ONE*.76
	cap.visible = table_bottle_taken
	var center := table_vial.mesh.get_aabb().get_center()
	if not dispensing:
		cap.global_transform = vial.global_transform*Transform3D(Basis.IDENTITY, -center)
	else:
		if not cap_released:
			cap_departure = cap.global_transform
			cap_released = true
		var t := left_enter_progress
		var local_cap := center+Vector3(0, .060, 0)
		var start := cap_departure*local_cap
		var dest := tabletop_center+Vector3(.076, -.060, .040)
		var middle := (start+dest)*.5+Vector3.UP*.10
		var basis3 := cap_departure.basis.orthonormalized().slerp(Basis.IDENTITY, t).scaled(Vector3.ONE*lerpf(.76, 1., t))
		cap.global_transform = Transform3D(basis3, start.bezier_interpolate(middle, middle, dest, t)-basis3*local_cap)


func _update_table_bottle_visual() -> void:
	if is_instance_valid(table_vial) and visible:
		table_vial.visible = not table_bottle_taken


func _update_pill_visual() -> void:
	if not is_instance_valid(palm) or not visible: return
	palm.visible = left_enter_progress>0.
	var point := Vector2(size.x*.20, size.y*1.32).lerp(Vector2(size.x*.40, size.y*.65), left_enter_progress)
	point = point.lerp(Vector2(size.x*.50, size.y*.84), consume_progress)
	point += Vector2(-size.x*.35, size.y*.28)*left_exit_progress
	var hand_depth := lerpf(.50, .12, consume_progress)
	var receiver := lens.project_position(point, hand_depth)
	palm.global_basis = lens.global_basis*palm_basis
	var palm_pad := Vector3(0, -.014, -.061)
	palm.global_position = receiver-palm.global_basis*palm_pad
	tablet.visible = pill_progress>0 and consume_progress<.90 and not consumed
	if tablet.visible:
		var mouth := vial.to_global(Vector3(0, .057, 0))
		var target := palm.to_global(palm_pad)
		var mid := (mouth+target)*.5+Vector3.UP*.135
		tablet.global_position = mouth.bezier_interpolate(mid, mid, target, pill_progress)
		tablet.rotation = Vector3(.4, 1.6*pill_progress, 1.2)


func _gui_input(event: InputEvent) -> void:
	if visible and not dispensing and event is InputEventMouse:
		right_hand_position = _clamp_hand_position(event.position)
	super._gui_input(event)


func _process(_delta: float) -> void:
	if not visible: return
	_update_right_hand_visual()
	_update_table_bottle_visual()
	_update_pill_visual()
	queue_redraw()
	# The input surface and original markers stay active; all visible hands and props are meshes.
	right_hand.hide()
	table_bottle_sprite.hide()
	pill_sprite.hide()


func _draw() -> void:
	if not visible or not show_instructions: return
	var font := PixelFont.get_font()
	if not status_text.is_empty():
		draw_string_outline(font, Vector2(0, 32), status_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, 3, Color("#242530"))
		draw_string(font, Vector2(0, 32), status_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color("#ede9df"))
	draw_string(font, Vector2(0, size.y-12),"Esc 取消",HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, Color("#eaded4"))
