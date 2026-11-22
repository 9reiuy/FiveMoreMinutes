extends RefCounted
## X/Z bounds in the room's gameplay coordinates, including an asset's own pivot and rotation.
static func footprint(room: Node3D, surface: MeshInstance3D) -> Rect2:
	var local_pose := room.global_transform.affine_inverse() * surface.global_transform
	var bounds: AABB = local_pose * surface.get_aabb()
	return Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)
