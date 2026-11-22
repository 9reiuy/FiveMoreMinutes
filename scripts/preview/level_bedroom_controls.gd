extends Node
## Only world objects respond to the pointer. The medicine Control receives hand input.
const PICK_LAYER := 1 << 18
const ACTIONS := {
	"Mattress":"bed","Quilt":"bed","Pillow":"bed","BedMat":"bed","Medicine":"bottle",
	"DeskCRT":"computer","Tower":"computer","Keyboard":"computer",
	"WindowFrame":"sunshade","ShadeRail":"sunshade","Entry":"door"
}
@onready var medicine := $MedicineInput
var room: Node3D
var curtain: MeshInstance3D
var curtain_shape: CollisionShape3D
var screen: StandardMaterial3D
var shade_closed := false
var computer_on := true
var shade_motion: Tween
var state := {"melatonin_inventory":3, "stress":0}


func bind_room(bedroom: Node3D) -> void:
	room = bedroom
	for part: MeshInstance3D in room.get_node("Room").find_children("*","MeshInstance3D",true,false):
		_add_pick_shape(part, ACTIONS.get(String(part.name),""))
		if part.name == &"DeskCRT":
			var crt := part.get_aabb()
			var emitter := Vector3(crt.get_center().x,lerpf(crt.position.y,crt.end.y,.61),crt.end.z+.17)
			room.get_node("ComputerBounce").global_position = part.to_global(emitter)
			for i in part.mesh.get_surface_count():
				var surface := part.get_active_material(i) as StandardMaterial3D
				if surface.resource_name == "CRT phosphor":
					screen = surface.duplicate()
					part.set_surface_override_material(i,screen)
	_add_pick_shape(room.get_node("WindowView"),"sunshade")
	curtain = room.get_node("Shade")
	curtain_shape = _add_pick_shape(curtain,"sunshade")
	_set_drop(0.0)
	_set_computer(true)
	medicine.bind_room(room)


func _add_pick_shape(mesh: MeshInstance3D, action: String) -> CollisionShape3D:
	var body := StaticBody3D.new()
	body.collision_layer = PICK_LAYER
	body.collision_mask = 0
	body.set_meta(&"bedroom_action",action)
	var collider := CollisionShape3D.new()
	collider.shape = mesh.mesh.create_trimesh_shape()
	body.add_child(collider)
	mesh.add_child(body)
	return collider


func pick_action(point: Vector2) -> String:
	var camera: Camera3D = room.camera_3d
	var origin := camera.project_ray_origin(point)
	var query := PhysicsRayQueryParameters3D.create(origin,origin+camera.project_ray_normal(point)*camera.far,PICK_LAYER)
	var hit := room.get_world_3d().direct_space_state.intersect_ray(query)
	return "" if hit.is_empty() else str(hit.collider.get_meta(&"bedroom_action",""))


func _set_drop(amount: float) -> void:
	var drop := maxf(.012,amount)
	curtain.scale.y = drop
	curtain.position.y = 2.408 - .783*drop
	curtain.visible = amount > .012
	curtain_shape.set_deferred("disabled",not curtain.visible)


func _set_shade(closed: bool) -> void:
	shade_closed = closed
	if shade_motion:
		shade_motion.kill()
	shade_motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	shade_motion.tween_method(_set_drop,curtain.scale.y,float(closed),.42)


func _set_computer(on: bool) -> void:
	computer_on = on
	screen.emission_enabled = on
	screen.emission = Color("#9ddffa")
	screen.emission_energy_multiplier = 1.55
	screen.albedo_color = Color("#acced6") if on else Color("#29333b")
	room.get_node("ComputerBounce").visible = on


func _input(event: InputEvent) -> void:
	if medicine.visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		medicine.force_cancel()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if room == null or medicine.visible or not event is InputEventMouseButton:
		return
	if not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	match pick_action(event.position):
		"sunshade": _set_shade(not shade_closed)
		"computer": _set_computer(not computer_on)
		"bottle": medicine.open(state)
		"bed":
			var mat: MeshInstance3D = room.get_node("Room/BedMat")
			var bed := mat.global_transform * mat.get_aabb()
			room.walk_to(Vector2(bed.get_center().x,bed.end.z+.32))
			_set_shade(true)
			_set_computer(false)
		"door": room.walk_to(Vector2(-.32,2.52))
		"bedroom_chr": room.player.set_meta(&"aim_direction_override",Vector2.DOWN)
		_: return
	get_viewport().set_input_as_handled()
