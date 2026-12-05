extends Node2D
## The LCD is a texture on a 3D mesh. During typing, place its real LineEdit
## in the window at the same projected position so the OS can target the caret.

var editor: LineEdit
var project_point: Callable
var _slot: Control
var _moving := false

func bind(field: LineEdit, projection: Callable) -> void:
	editor = field
	project_point = projection
	editor.editing_toggled.connect(_on_editing_toggled)

func active() -> bool:
	return is_instance_valid(_slot)

func _on_editing_toggled(editing: bool) -> void:
	if _moving: return
	if editing and not active(): _lift_editor.call_deferred()
	elif not editing and active(): finish.call_deferred()

func _lift_editor() -> void:
	if active() or not is_instance_valid(editor) or not editor.is_editing() or not editor.is_visible_in_tree(): return
	var row := editor.get_parent()
	var slot_index := editor.get_index()
	var caret := editor.caret_column
	_slot = Control.new()
	_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot.size_flags_horizontal = editor.size_flags_horizontal
	_slot.custom_minimum_size = editor.get_combined_minimum_size()
	_slot.position = editor.position
	_slot.size = editor.size
	row.add_child(_slot)
	row.move_child(_slot, slot_index)
	_moving = true
	editor.reparent(self, false)
	editor.position = Vector2.ZERO
	align_with_screen()
	editor.grab_focus()
	editor.edit()
	editor.caret_column = caret
	_moving = false

func align_with_screen() -> void:
	if not active(): return
	if not _slot.is_visible_in_tree():
		finish()
		return
	var rect := _slot.get_global_rect()
	if not rect.has_area(): return
	var origin: Vector2 = project_point.call(rect.position)
	var across: Vector2 = project_point.call(rect.position + Vector2(rect.size.x, 0))
	var down: Vector2 = project_point.call(rect.position + Vector2(0, rect.size.y))
	global_transform = Transform2D((across - origin) / rect.size.x, (down - origin) / rect.size.y, origin)
	editor.size = rect.size

func contains_screen_point(point: Vector2) -> bool:
	return active() and Rect2(Vector2.ZERO, editor.size).has_point(editor.get_global_transform_with_canvas().affine_inverse() * point)

func finish() -> void:
	if not active(): return
	_moving = true
	var row := _slot.get_parent()
	var slot_index := _slot.get_index()
	editor.release_focus()
	editor.reparent(row, false)
	row.move_child(editor, slot_index)
	row.remove_child(_slot)
	_slot.queue_free()
	_slot = null
	_moving = false
