extends SubViewport
## Transparent capture for lit Sprite3D actors. Source pixels remain in the
## original scale, including the art extending beyond the normal 48px cell.
const DISPLAY := preload("res://scripts/story/humanoid_spine_display.gd")
const SIZE := Vector2i(96, 96)
const ORIGIN := Vector2(48, 69)
var rig := DISPLAY.new()

func _ready() -> void:
	size = SIZE
	disable_3d = true
	transparent_bg = true
	world_2d = World2D.new()
	canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(rig)

func present(skin: StringName, clip: StringName, seconds: float, view: StringName,
		eyes: StringName, seat: float, cancel_root_roll: bool, grip := Vector4.INF,
		delta := 0.0, motion := Vector2.ZERO) -> void:
	var previous := rig.get_capture_content_version()
	rig.pose(skin, clip, seconds, view, eyes, false, grip, Vector3.ZERO, delta, motion, rig.hair_snapshot(skin))
	var before := rig.transform
	rig.rotation = -rig.socket(&"root").get_rotation() if cancel_root_roll else 0.0
	var bounds := rig.ink_bounds_rotated(rig.rotation)
	var hip := rig.socket(&"hips").origin.rotated(rig.rotation)
	rig.position = ORIGIN + Vector2(0, -bounds.end.y)
	if seat > 0.0:
		# The chair bears weight at the hip instead of at the hanging soles.
		rig.position = rig.position.lerp(ORIGIN + Vector2(1, -6) - hip, seat)
	if previous != rig.get_capture_content_version() or before != rig.transform:
		render_target_update_mode = SubViewport.UPDATE_ONCE

func cell_socket(name: StringName) -> Vector2:
	return rig.transform * rig.socket(name).origin - Vector2(24, 24)
