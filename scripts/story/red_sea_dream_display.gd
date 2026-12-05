extends "res://scripts/preview/night_coast_display.gd"

signal fragment_observed
signal completed

const PANORAMA_ASPECT := 1200.0 / 410.0
const RETURN_HINT := preload("res://scripts/story/context_hint.gd")

var already_observed := false
var readable_seconds := 0.0
var leaving := false
var return_hint: Control


func _ready() -> void:
	super._ready()
	process_priority = 20
	return_hint = RETURN_HINT.new()
	add_child(return_hint)
	if get_parent() == get_tree().root:
		get_window().title = "红海梦境"
		completed.connect(func(): get_tree().quit(), CONNECT_ONE_SHOT)


func _render_size() -> Vector2i:
	var available := super._render_size()
	var width := mini(available.x, roundi(available.y * PANORAMA_ASPECT))
	return Vector2i(maxi(1, width), maxi(1, roundi(width / PANORAMA_ASPECT)))


func _process(delta: float) -> void:
	if get_tree().paused or leaving:
		return_hint.hide()
		return
	if not already_observed:
		var can_read: bool = coast.camera_reveal > 0.8 and coast.moon_visibility < 0.025 and coast.can_see_roof_signals()
		readable_seconds = readable_seconds + delta if can_read else 0.0
		if readable_seconds >= 1.5 and coast.signal_complete:
			already_observed = true
			fragment_observed.emit()
	if already_observed:
		return_hint.present_above("已记下楼顶短闪 · E 结束这一天", _get_player_head_hud_position())
	else:
		return_hint.hide()


func _get_player_head_hud_position() -> Vector2:
	var head: Sprite2D = coast.walker.head
	var bounds: Rect2 = head.global_transform * head.get_rect()
	var character: Sprite3D = coast.character
	var head_pixel := Vector2(bounds.get_center().x, bounds.position.y)
	var offset := head_pixel - character.texture.get_size() * 0.5 + character.offset
	var camera: Camera3D = coast.camera
	var world_head := character.global_position + camera.global_basis.orthonormalized() * Vector3(offset.x, -offset.y, 0.0) * character.pixel_size
	if not camera.is_position_in_frustum(world_head):
		return Vector2.INF
	var draw_scale := minf(image.size.x / view.size.x, image.size.y / view.size.y)
	var margin := (image.size - Vector2(view.size) * draw_scale) * 0.5
	return image.get_global_transform() * (margin + camera.unproject_position(world_head) * draw_scale)


func _unhandled_input(event: InputEvent) -> void:
	if already_observed and not leaving and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		leaving = true
		get_viewport().set_input_as_handled()
		completed.emit()
		return
	super._unhandled_input(event)
