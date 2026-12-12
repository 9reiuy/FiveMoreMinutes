extends SceneTree
const SYSTEM := preload("res://scripts/dream/surface_blood_system.gd")
const FLOOR := preload("res://scripts/dream/floor_surface_blood.gd")
class FloorHost extends Node3D:
	var surface_blood_enabled := true
	var office_art_root := Node3D.new()
	var floor_root := Node3D.new()
	var wall_root := Node3D.new()
	var door_root := Node3D.new()
	var actor_depth_bridges_root := Node3D.new()
	var player_depth_bridge := Node3D.new()
	var _owned_black_blood_stains: Array = []
	var camera_3d := Camera3D.new()

	func _ready() -> void:
		for node in [office_art_root, floor_root, wall_root, door_root, actor_depth_bridges_root, player_depth_bridge, camera_3d]: add_child(node)
var failures := 0
var checks := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func run() -> void:
	AudioServer.set_bus_mute(0, true)
	var scene := Node3D.new()
	root.add_child(scene)
	var system := SYSTEM.new()
	scene.add_child(system)
	var floor_filter := FLOOR.new()
	var solid := MeshInstance3D.new()
	solid.mesh = BoxMesh.new()
	scene.add_child(solid)
	check(floor_filter._eligible(solid), "Ordinary solid remains a floor blood receiver")
	check(system.register_receiver(solid, "solid", true) == 0, "Ordinary geometry retains its surface query")
	var transient := MeshInstance3D.new()
	transient.mesh = SphereMesh.new()
	transient.set_meta(&"surface_blood_excluded", true)
	scene.add_child(transient)
	check(not floor_filter._eligible(transient), "Transient visual is rejected before floor registration")
	check(system.register_receiver(transient, "effect", true) == -1, "Direct registration also rejects transient geometry")
	check(transient.find_children("*", "CollisionObject3D", true, false).is_empty(), "Excluded effect creates no surface-query collision")
	var mixed := Node3D.new()
	scene.add_child(mixed)
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	mixed.add_child(part)
	var flame := MeshInstance3D.new()
	flame.mesh = SphereMesh.new()
	flame.set_meta(&"surface_blood_excluded", true)
	mixed.add_child(flame)
	var skyline := Node3D.new()
	skyline.set_meta(&"surface_blood_excluded", true)
	mixed.add_child(skyline)
	var tower := MeshInstance3D.new()
	tower.mesh = BoxMesh.new()
	skyline.add_child(tower)
	check(not floor_filter._eligible(tower), "An ordinary mesh inside the unreachable skyline is excluded")
	var index := system.register_receiver(mixed, "mixed", true)
	check(index == 1 and system.receivers[index].originals.size() == 1, "Mixed owner registers only actual solid triangles")
	check((flame.layers & SYSTEM.RECEIVER_LAYER) == 0, "Excluded mesh never gains the blood receiver render layer")
	check((part.layers & SYSTEM.RECEIVER_LAYER) != 0, "Solid child keeps its blood receiver render layer")
	transient.set_meta(&"surface_blood_excluded", false)
	check(system.register_receiver(transient, "restored", true) >= 0, "Exclusion does not poison later normal registration")
	var shapes := {}
	var copies: Array[Dictionary] = []
	for i in 2:
		var copy := MeshInstance3D.new()
		copy.mesh = solid.mesh
		copy.position.x = i * 4.0
		scene.add_child(copy)
		copies.append(system.receivers[system.register_receiver(copy, "copy", true, shapes)])
	var first: StaticBody3D = copies[0].body.get_ref()
	var second: StaticBody3D = copies[1].body.get_ref()
	check(first != second and first.get_meta(&"blood_receiver") != second.get_meta(&"blood_receiver") and first.get_child(0).shape == second.get_child(0).shape, "Identical triangles share their shape but keep independent paint owners")
	second.get_parent_node_3d().hide()
	check(first.collision_layer == SYSTEM.QUERY_LAYER and second.collision_layer == 0, "Hiding one instance does not disable the other instance's surface")
	var host := FloorHost.new()
	host.position.x = 25.0
	scene.add_child(host)
	var late_room := Node3D.new()
	host.floor_root.add_child(late_room)
	host.surface_blood_enabled = false
	check(FLOOR.install(host) == null and host.office_art_root.get_child_count() == 0, "Disabled floors do not install blood effects")
	host.surface_blood_enabled = true
	var installed := FLOOR.install(host)
	var transfer: Node = installed._transfer
	check(installed._wall_flow != null and is_instance_valid(transfer), "Gameplay floors enable wall runs and character splashes on creation")
	if is_instance_valid(transfer):
		check(transfer.actors == host.actor_depth_bridges_root and transfer.player == host.player_depth_bridge and transfer.footprints.host == installed, "NPCs and player share this floor's blood and tracks")
		check(FLOOR.install(host) == installed and FLOOR.install(host, true)._transfer == transfer, "Subsequent hits and rollback reuse the same transfer and footprint system")
	var new_floor := MeshInstance3D.new()
	new_floor.mesh = BoxMesh.new()
	late_room.add_child(new_floor)
	var actor_art := MeshInstance3D.new()
	actor_art.mesh = new_floor.mesh
	host.actor_depth_bridges_root.add_child(actor_art)
	await process_frame
	await process_frame
	check(not installed._receiver_ids.has(new_floor.get_instance_id()), "A nested fragment has no physics cost while no blood is flying")
	installed.emit_spray(host.to_global(Vector3.UP), Vector3.RIGHT, false, 1.0, 17)
	check(installed._receiver_ids.has(new_floor.get_instance_id()) and not installed._receiver_ids.has(actor_art.get_instance_id()), "Late geometry inside an existing room accepts blood, while actor sprites stay outside the furniture receivers")
	await physics_frame
	await physics_frame
	var contact: Dictionary = installed.trace(host.to_global(Vector3.UP), host.to_global(Vector3.DOWN))
	check(not contact.is_empty() and contact.collider.get_parent()==new_floor, "The new fragment participates in the original triangle ray query")
	if not contact.is_empty():
		installed.deposit(contact, 3.0)
		check(installed.faces.any(func(face: Dictionary) -> bool: return face.ref.get_ref().get_parent()==new_floor), "The blood patch belongs to the moving fragment itself")
	new_floor.reparent(host.floor_root, true)
	await process_frame
	check(installed.receivers.size()==1, "Reparenting a live mesh keeps one owner and one query")
	floor_filter.free()
	scene.free()
	await process_frame
	print("BLOOD_RECEIVER_FILTER checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
