extends RefCounted

## The handset occupies the left of the view. Centre the complete pose in the
## remaining space, using its painted bounds to size it across camera types.
const SUBJECT_CENTER := Vector2(0.64, 0.50)
const SUBJECT_HEIGHT := 0.27


## Apply after the scene has updated its ordinary camera and any local offsets.
static func frame_player(camera: Camera3D, bridge: Node3D, weight: float) -> bool:
	if weight <= 0.0 or not is_instance_valid(camera) or not is_instance_valid(bridge):
		return false
	var pose: Dictionary = bridge.get_phone_pose_world_frame(camera)
	if pose.is_empty():
		return false
	var center: Vector3 = pose.center
	if camera.is_position_behind(center):
		return false
	var bounds := camera.get_viewport().get_visible_rect()
	var camera_basis := camera.global_basis.orthonormalized()
	var half_height := camera_basis.y * float(pose.height) * 0.5
	var top := camera.unproject_position(center + half_height)
	var bottom := camera.unproject_position(center - half_height)
	var height := bottom.y - top.y
	if height <= 0.001 or bounds.size.y <= 0.0:
		return false
	var adjusted_height := lerpf(height, bounds.size.y * SUBJECT_HEIGHT, weight)
	var lens_scale := height / adjusted_height
	if camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
		var half_fov := tan(deg_to_rad(camera.fov) * 0.5)
		camera.fov = rad_to_deg(2.0 * atan(half_fov * lens_scale))
	else:
		camera.size *= lens_scale

	var target := camera.unproject_position(center).lerp(bounds.position + bounds.size * SUBJECT_CENTER, weight)
	var depth := -(camera.get_camera_transform().affine_inverse() * center).z
	var offset := center - camera.project_position(target, depth)
	camera.h_offset += offset.dot(camera_basis.x)
	camera.v_offset += offset.dot(camera_basis.y)
	return true
