extends "res://scripts/dream/surface_blood_system.gd"
## One floor-owned host. Rollback stashes it with the original receiver meshes.
## Gameplay collision/damage and the separate corpse pool/drag lifetime stay intact.
var world: Node3D
var accepted_blood_events := 0
var _added_meshes: Dictionary[int, WeakRef] = {}
var _sync_pending := false

func ground_blood_sources() -> Array:
	if not is_instance_valid(world) or get_parent() != world.office_art_root: return []
	return world._owned_black_blood_stains

static func install(target: Node3D, restore_layers := false) -> Node3D:
	if not target.surface_blood_enabled or not is_instance_valid(target.office_art_root): return null
	var existing := target.office_art_root.get_node_or_null("SurfaceBlood") as Node3D
	if is_instance_valid(existing):
		if restore_layers: existing.restore_receiver_layers()
		return existing
	var system: Node3D = load("res://scripts/dream/floor_surface_blood.gd").new()
	system.name = "SurfaceBlood"; system.world = target; system.camera = target.camera_3d
	target.office_art_root.add_child(system)
	system.enable_wall_flow()
	system.enable_actor_splashes(target.actor_depth_bridges_root, target.player_depth_bridge)
	system.sync_scene()
	return system

func _mesh_added(node: Node) -> void:
	if not node is MeshInstance3D or not is_instance_valid(world) or get_parent() != world.office_art_root: return
	var id := node.get_instance_id()
	if _receiver_ids.has(id): return
	_added_meshes[id] = weakref(node)
	if not drops.is_empty(): _queue_flush()

func _mesh_removed(node: Node) -> void:
	if node is MeshInstance3D: _added_meshes.erase(node.get_instance_id())

func _branch_added(child: Node, source: Node) -> void:
	if not is_instance_valid(world) or get_parent() != world.office_art_root: return
	if source == world.actor_depth_bridges_root and not child is Furniture3DVisual: return
	_queue_flush()

func _queue_flush() -> void:
	if not _sync_pending:
		_sync_pending = true
		call_deferred("_flush_added_meshes")

func _flush_added_meshes() -> void:
	_sync_pending = false
	var additions := _added_meshes.values()
	_added_meshes.clear()
	if not is_instance_valid(world) or not is_inside_tree() or get_parent() != world.office_art_root: return
	var shared_shapes := {}
	for reference: WeakRef in additions:
		var mesh := reference.get_ref() as MeshInstance3D
		if not is_instance_valid(mesh) or not mesh.is_inside_tree() or _receiver_ids.has(mesh.get_instance_id()): continue
		var label := _surface_label(mesh)
		if not label.is_empty() and _eligible(mesh, mesh): register_receiver(mesh, label, true, shared_shapes)

func _surface_label(mesh: MeshInstance3D) -> String:
	var node: Node = mesh
	while node != null:
		if bool(node.get_meta(&"surface_blood_excluded", false)): break
		var parent := node.get_parent()
		if parent == world.floor_root: return "地面"
		if parent == world.wall_root: return "墙壁"
		if parent == world.door_root: return "门"
		if parent == world.actor_depth_bridges_root: return "家具" if node is Furniture3DVisual else ""
		if node == world: break
		node = parent
	return ""

func sync_scene() -> void:
	if not is_instance_valid(world) or not is_inside_tree(): return
	# Do not accidentally bind a staged floor to geometry in the rollback stash.
	if get_parent() != world.office_art_root: return
	if not get_tree().node_added.is_connected(_mesh_added):
		get_tree().node_added.connect(_mesh_added)
		get_tree().node_removed.connect(_mesh_removed)
	var shared_shapes := {}
	for source in [world.floor_root,world.wall_root,world.door_root,world.actor_depth_bridges_root]:
		if not is_instance_valid(source): continue
		var observe: Callable = _branch_added.bind(source)
		if not source.child_entered_tree.is_connected(observe): source.child_entered_tree.connect(observe)
		for child in source.get_children():
			if child == self: continue
			var label := "地面" if source==world.floor_root else "墙壁"
			if source==world.door_root: label = "门"
			if source==world.actor_depth_bridges_root:
				if not child is Furniture3DVisual: continue
				label = "家具"
			# Each actual mesh is an owner: hinged door leaves, chair seats and
			# movable furniture carry the stain without a frozen combined shape.
			var meshes: Array[Node] = child.find_children("*","MeshInstance3D",true,false)
			if child is MeshInstance3D: meshes.push_front(child)
			for mesh in meshes:
				if _receiver_ids.has(mesh.get_instance_id()) or not _eligible(mesh, source): continue
				register_receiver(mesh,label,true,shared_shapes)
	_added_meshes.clear()

func _eligible(mesh: MeshInstance3D, root: Node = null) -> bool:
	if _blood_excluded(mesh, root): return false
	if mesh.mesh == null: return false
	var n := String(mesh.name).to_lower()
	if "shadow" in n or "reflection" in n or "glow" in n or "glass" in n or "window" in n or "exterior" in n: return false
	if mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return false
	return true

func emit_at(at_position: Vector2, direction: Vector2, lethal: bool, strength: float) -> bool:
	if not is_inside_tree() or get_parent()!=world.office_art_root: return false
	var wound: Vector3 = world.get_gameplay_world_position(at_position,.88)
	var nearest := 28.0
	for bridge in world.actor_depth_bridges_root.get_children():
		if not bridge.has_method("get_hit_feedback_world_position"): continue
		var actor: Variant = bridge.get("source_actor")
		if not actor is EmployeeEnemy: continue
		var distance: float = actor.global_position.distance_to(at_position)
		if distance <= nearest:
			nearest = distance; wound = bridge.get_hit_feedback_world_position()
	emit_spray(wound,world.global_basis*Vector3(direction.x,0,direction.y),lethal,maxf(strength,.85))
	accepted_blood_events += 1
	return true

# A spray needs exact collision even on a just-torn sheet. While there are
# no droplets, moving short-lived pieces need no individual physics bodies.
func emit_spray(origin: Vector3, direction: Vector3, lethal := false, strength := 1.0, seed_value := -1) -> void:
	if not _added_meshes.is_empty(): _flush_added_meshes()
	super.emit_spray(origin, direction, lethal, strength, seed_value)

func emit_wound_spray(origin: Vector3, direction: Vector3) -> void:
	if not _added_meshes.is_empty(): _flush_added_meshes()
	super.emit_wound_spray(origin, direction)

func emit_death_spray(origin: Vector3, direction: Vector3, floor_trace: Callable = Callable()) -> void:
	if not _added_meshes.is_empty(): _flush_added_meshes()
	super.emit_death_spray(origin, direction, floor_trace)

func trace(from: Vector3, to: Vector3) -> Dictionary:
	if not _added_meshes.is_empty(): _flush_added_meshes()
	return super.trace(from, to)
