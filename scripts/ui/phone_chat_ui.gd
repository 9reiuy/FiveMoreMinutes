class_name PhoneChatUI
extends Control

signal view_changed
signal content_pressed

const FONT := preload("res://assets/fonts/fusion_pixel/fusion-pixel-12px-proportional-zh_hans.ttf")
const DRAG_SCROLL := preload("res://scripts/ui/phone_drag_scroll.gd")
const INK := Color("22394b")
const MUTED := Color("506d7f")
const PAPER := Color("edf4f6")
const TEAL := Color("386b74")

var composer := LineEdit.new()
var send_button := Button.new()
var _model: PhoneAppsModel
var _contacts: Array[Dictionary] = []
var _selected := 0
var _active_id := ""
var _active_name := ""
var _drafts: Dictionary = {}
var _list := VBoxContainer.new()
var _list_heading := Label.new()
var _contact_scroll := DRAG_SCROLL.new()
var _rows := VBoxContainer.new()
var _thread := VBoxContainer.new()
var _message_scroll := DRAG_SCROLL.new()
var _messages := VBoxContainer.new()


class ContactRow extends Button:
	var contact: Dictionary
	var selected := false

	func _draw_preview(value: String, width: float) -> void:
		value = value.replace("\n", " ").replace("\r", " ")
		var line := TextLine.new()
		line.add_string(value, FONT, 12)
		line.width = width
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		# TextLine owns grapheme-aware trimming and keeps a long preview clear of the badge.
		line.draw(get_canvas_item(), Vector2(30, 29 - line.get_line_ascent()), MUTED)

	func _draw() -> void:
		var width := size.x
		var fill := Color("b9d3dc") if selected or is_hovered() else Color("e9f1f4")
		draw_rect(Rect2(Vector2.ZERO, size), fill)
		draw_rect(Rect2(0, size.y - 1, width, 1), Color("cadbe3"))
		var display_name := str(contact.name)
		draw_rect(Rect2(4, 6, 22, 22), Color("63808c") if not selected else TEAL)
		draw_string(FONT, Vector2(4, 22), display_name.left(1), HORIZONTAL_ALIGNMENT_CENTER, 22, 12, Color.WHITE)
		var time := str(contact.get("time", ""))
		var stamp_width := 32 if not time.is_empty() else 0
		draw_string(FONT, Vector2(30, 14), display_name, HORIZONTAL_ALIGNMENT_LEFT, width - 33 - stamp_width, 12, INK)
		if stamp_width:
			draw_string(FONT, Vector2(width - 35, 13), time, HORIZONTAL_ALIGNMENT_RIGHT, 31, 10, MUTED)
		var unread := int(contact.get("unread_count", 0))
		var preview := str(contact.get("preview", ""))
		if preview.is_empty():
			preview = "开始聊天"
		var preview_width := width - 34
		if unread > 0:
			var count := str(unread) if unread < 10 else "9+"
			var badge_width := 16 if unread > 9 else 12
			draw_rect(Rect2(width - badge_width - 3, 18, badge_width, 13), TEAL)
			draw_string(FONT, Vector2(width - badge_width - 3, 29), count, HORIZONTAL_ALIGNMENT_CENTER, badge_width, 10, Color.WHITE)
			preview_width -= badge_width + 2
		_draw_preview(preview, preview_width)


func _ready() -> void:
	set_process(false)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	for panel in [_list, _thread]:
		add_child(panel)
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		panel.add_theme_constant_override("separation", 3)
	_list_heading.text = "联系人"
	_style_text(_list_heading, MUTED)
	_list.add_child(_list_heading)
	_build_scroller(_list, _contact_scroll, _rows)
	_build_scroller(_thread, _message_scroll, _messages)
	_rows.add_theme_constant_override("separation", 0)
	_messages.add_theme_constant_override("separation", 3)
	var compose_row := HBoxContainer.new()
	compose_row.add_theme_constant_override("separation", 3)
	_thread.add_child(compose_row)
	composer.name = "Composer"
	composer.placeholder_text = "输入消息…"
	composer.keep_editing_on_text_submit = true
	composer.expand_to_text_length = false
	composer.max_length = PhoneAppsModel.CHAT_TEXT_LIMIT
	composer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	composer.custom_minimum_size.y = 24
	composer.add_theme_constant_override("minimum_character_width", 1)
	composer.add_theme_stylebox_override("normal", _box(Color("f7fafb"), 4, 3))
	var outline := _box(Color.TRANSPARENT, 4, 3)
	outline.set_border_width_all(1)
	outline.border_color = TEAL
	composer.add_theme_stylebox_override("focus", outline)
	composer.add_theme_color_override("font_placeholder_color", MUTED)
	composer.add_theme_color_override("caret_color", INK)
	composer.add_theme_color_override("selection_color", Color("80a8b7"))
	_style_text(composer, INK)
	composer.text_changed.connect(_draft_changed)
	composer.text_submitted.connect(func(_text: String): _send())
	composer.focus_entered.connect(func(): set_process(true))
	composer.focus_exited.connect(func(): _sync_composer(); set_process(false))
	compose_row.add_child(composer)
	send_button.name = "Send"
	send_button.text = "发送"
	send_button.focus_mode = Control.FOCUS_NONE
	send_button.custom_minimum_size.x = 34
	_style_text(send_button, Color.WHITE)
	for state in ["normal", "hover", "pressed"]:
		send_button.add_theme_stylebox_override(state, _box(TEAL if state == "normal" else Color("2d5964"), 3, 2))
	send_button.add_theme_stylebox_override("disabled", _box(Color("c3d4dc"), 3, 2))
	send_button.add_theme_color_override("font_disabled_color", MUTED)
	send_button.pressed.connect(_send)
	compose_row.add_child(send_button)
	_thread.hide()
	refresh()


func _build_scroller(parent: VBoxContainer, scroll: ScrollContainer, column: VBoxContainer) -> void:
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.get_v_scroll_bar().custom_minimum_size.x = 3
	parent.add_child(scroll)
	column.mouse_filter = Control.MOUSE_FILTER_PASS
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)


func _style_text(control: Control, colour: Color) -> void:
	control.add_theme_font_override("font", FONT)
	control.add_theme_font_size_override("font_size", 12)
	control.add_theme_color_override("font_color", colour)


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if get_global_rect().has_point(event.position):
			_sync_composer()
			content_pressed.emit()


func _box(colour: Color, horizontal: int, vertical: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_content_margin(SIDE_LEFT, horizontal)
	style.set_content_margin(SIDE_RIGHT, horizontal)
	style.set_content_margin(SIDE_TOP, vertical)
	style.set_content_margin(SIDE_BOTTOM, vertical)
	return style


func setup(model: PhoneAppsModel) -> void:
	_model = model
	open_list()


func open_list() -> void:
	_drafts.clear()
	_selected = 0
	_show_contacts()


func _show_contacts() -> void:
	_active_id = ""
	_active_name = ""
	if composer.is_inside_tree():
		composer.release_focus()
	_thread.hide()
	_list.show()
	refresh()
	view_changed.emit()


func refresh() -> void:
	if _model == null or not composer.is_inside_tree():
		return
	if _active_id.is_empty():
		_contacts = _model.get_chat_contacts()
		_selected = clampi(_selected, 0, maxi(_contacts.size() - 1, 0))
		_clear_children(_rows)
		for i in _contacts.size():
			var row := _new_contact_row()
			row.name = "contact_" + str(_contacts[i].id)
			row.contact = _contacts[i]
			row.custom_minimum_size.y = 35
			row.flat = true
			row.focus_mode = Control.FOCUS_NONE
			row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			row.pressed.connect(_open_thread.bind(i))
			_rows.add_child(row)
		_mark_selection()
		if _contacts.is_empty():
			_rows.add_child(_label("暂无联系人", MUTED))
	else:
		_model.mark_chat_read(_active_id)
		_build_messages()


func _new_contact_row() -> ContactRow:
	return ContactRow.new()


func _style_message(bubble: PanelContainer, _body: Label, outgoing: bool) -> void:
	bubble.add_theme_stylebox_override("panel", _box(Color("b1d6cb") if outgoing else PAPER, 5, 3))


func _mark_selection() -> void:
	for i in _rows.get_child_count():
		var row := _rows.get_child(i) as ContactRow
		if row:
			row.selected = i == _selected
			row.queue_redraw()


func _open_thread(index: int) -> void:
	if _contact_scroll.should_suppress_click() or index < 0 or index >= _contacts.size():
		return
	_selected = index
	_active_id = str(_contacts[index].id)
	_active_name = str(_contacts[index].name)
	_list.hide()
	_thread.show()
	composer.text = str(_drafts.get(_active_id, ""))
	_draft_changed(composer.text)
	_model.mark_chat_read(_active_id)
	_build_messages()
	_scroll_to_latest()
	view_changed.emit()


func _clear_children(container: Control) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _label(text: String, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_text(label, colour)
	return label


func _build_messages() -> void:
	_clear_children(_messages)
	var history := _model.get_chat_history(_active_id)
	if history.is_empty():
		var empty := _label("还没有消息", MUTED)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.custom_minimum_size.y = 42
		_messages.add_child(empty)
		return
	var last_time := ""
	var last_day := -1
	for message in history:
		var time := str(message.get("time", ""))
		var day := int(message.get("day", 0))
		if (time != last_time or day != last_day) and not time.is_empty():
			var text_time := time
			if last_day >= 0 and day != last_day and not time.begins_with("第"):
				text_time = "第%d天  %s" % [day + 1, time]
			var stamp := _label(text_time, MUTED)
			stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_messages.add_child(stamp)
		last_time = time
		last_day = day
		var outgoing := bool(message.outgoing)
		var text := str(message.text)
		var bubble := PanelContainer.new()
		bubble.mouse_filter = Control.MOUSE_FILTER_PASS
		bubble.size_flags_horizontal = Control.SIZE_SHRINK_END if outgoing else Control.SIZE_SHRINK_BEGIN
		var max_width := maxf(64, size.x - 25)
		bubble.custom_minimum_size.x = minf(ceilf(FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x) + 10, max_width)
		var body := _label(text, INK)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_message(bubble, body, outgoing)
		bubble.add_child(body)
		_messages.add_child(bubble)
	if history.back().outgoing:
		var receipt := _label("已发送", MUTED)
		receipt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_messages.add_child(receipt)


func _scroll_to_latest() -> void:
	var thread_id := _active_id
	await get_tree().process_frame
	if _active_id == thread_id and not thread_id.is_empty():
		_message_scroll.scroll_vertical = ceili(_message_scroll.get_v_scroll_bar().max_value)


func _draft_changed(text: String) -> void:
	if _active_id.is_empty():
		return
	_drafts[_active_id] = text
	send_button.disabled = text.strip_edges().is_empty()
	view_changed.emit()


func _sync_composer() -> void:
	if not _active_id.is_empty() and composer.text != str(_drafts.get(_active_id, "")):
		_draft_changed(composer.text)


func _process(_delta: float) -> void:
	# Some IME commits replace the editor text without emitting text_changed.
	_sync_composer()


func _send() -> void:
	if _active_id.is_empty() or not _model.send_chat_message(_active_id, composer.text):
		return
	composer.clear()
	_draft_changed("")
	_build_messages()
	_scroll_to_latest()


func title_text() -> String:
	return "通讯" if _active_id.is_empty() else _active_name


func softkey_text() -> String:
	if _active_id.is_empty():
		return "打开"
	return "编写" if composer.text.strip_edges().is_empty() else "发送"


func is_editing() -> bool:
	return is_visible_in_tree() and not _active_id.is_empty() and composer.has_focus() and composer.is_editing()


func navigate(action: StringName) -> bool:
	_sync_composer()
	if action == &"back":
		if _active_id.is_empty():
			return false
		_show_contacts()
	elif action in [&"confirm", &"home", &"soft_left"]:
		if _active_id.is_empty():
			_open_thread(_selected)
		elif send_button.disabled:
			composer.grab_focus()
			composer.edit()
		else:
			_send()
	elif action in [&"up", &"down"]:
		var step := -1 if action == &"up" else 1
		if _active_id.is_empty():
			if step > 0 and _selected >= _contacts.size() - 1:
				return false
			if not _contacts.is_empty():
				_selected = clampi(_selected + step, 0, _contacts.size() - 1)
				_mark_selection()
				_contact_scroll.ensure_control_visible(_rows.get_child(_selected))
		else:
			var bar := _message_scroll.get_v_scroll_bar()
			if step > 0 and bar.value >= bar.max_value - bar.page - 1:
				return false
			_message_scroll.scroll_vertical += 28 * step
	return true
