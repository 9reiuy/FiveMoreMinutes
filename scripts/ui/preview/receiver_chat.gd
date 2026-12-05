extends "res://scripts/ui/phone_chat_ui.gd"

const PALETTE := preload("res://scripts/ui/preview/receiver_palette.gd")


var palette := PALETTE.new()


class DirectoryTab extends ContactRow:
	var palette: PALETTE

	func _draw() -> void:
		var w := floorf(size.x)
		var active := selected
		var stock := palette.paper if active else palette.slot
		var ink := palette.ink if active else palette.paper
		var tab := palette.marker if active else palette.accent
		# The thumb tab grows with the selected file. Each hit target stays a real button.
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, 0), Vector2(24, 0), Vector2(29, 5), Vector2(w, 5),
			Vector2(w, size.y), Vector2(0, size.y)]), stock)
		draw_rect(Rect2(2, 2, 18, 3), tab)
		var display_name := str(contact.name)
		draw_string(FONT, Vector2(8, 22), display_name, HORIZONTAL_ALIGNMENT_LEFT, w - 54, 12, ink)
		var unread := int(contact.get("unread_count", 0))
		if unread > 0:
			var count_text := "9+" if unread > 9 else str(unread)
			draw_rect(Rect2(w - 22, 8, 17, 15), palette.marker)
			draw_string(FONT, Vector2(w - 22, 20), count_text, HORIZONTAL_ALIGNMENT_CENTER, 17, 12, palette.ink)
		elif not active:
			draw_polyline(PackedVector2Array([Vector2(w - 11, 12), Vector2(w - 7, 15), Vector2(w - 11, 18)]), palette.accent, 1)
		if not active:
			if is_hovered():
				draw_rect(Rect2(0, 5, 2, size.y - 5), palette.accent)
			return
		draw_rect(Rect2(8, 29, w - 16, 1), palette.on_paper)
		var preview := str(contact.get("preview", "")).replace("\n", " ").replace("\r", " ")
		var line := TextLine.new()
		line.add_string("暂无消息" if preview.is_empty() else preview, FONT, 12)
		line.width = maxf(1, w - 16)
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.draw(get_canvas_item(), Vector2(8, 49 - line.get_line_ascent()), palette.ink)
		var stamp := str(contact.get("time", ""))
		draw_string(FONT, Vector2(8, 68), stamp, HORIZONTAL_ALIGNMENT_LEFT, w - 16, 12, palette.on_paper)


func _ready() -> void:
	super()
	_rows.add_theme_constant_override("separation", 4)
	_list_heading.add_theme_color_override("font_color", palette.accent)
	_list_heading.text = "地址簿"
	_list.add_theme_constant_override("separation", 5)
	_messages.add_theme_constant_override("separation", 7)
	_thread.add_theme_constant_override("separation", 4)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_theme_constant_override("margin_left", 13)
	margin.add_theme_constant_override("margin_right", 5)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 6)
	_message_scroll.add_child(margin)
	_messages.reparent(margin, false)
	_message_scroll.draw.connect(_draw_paper)
	_message_scroll.get_v_scroll_bar().value_changed.connect(func(_value: float): _message_scroll.queue_redraw())
	for scroll in [_contact_scroll, _message_scroll]:
		var bar: VScrollBar = scroll.get_v_scroll_bar()
		for key in ["scroll", "scroll_focus"]:
			bar.add_theme_stylebox_override(key, _box(palette.slot, 2, 0))
		for key in ["grabber", "grabber_highlight", "grabber_pressed"]:
			bar.add_theme_stylebox_override(key, _box(palette.marker, 2, 1))

	var field := _box(palette.slot, 5, 3)
	field.border_width_bottom = 1
	field.border_color = palette.accent
	composer.add_theme_stylebox_override("normal", field)
	var focus_field := _box(Color.TRANSPARENT, 5, 3)
	focus_field.set_border_width_all(1)
	focus_field.border_color = palette.accent
	composer.add_theme_stylebox_override("focus", focus_field)
	composer.placeholder_text = "写回信…"
	composer.add_theme_color_override("font_color", palette.paper)
	composer.add_theme_color_override("font_placeholder_color", palette.accent)
	composer.add_theme_color_override("caret_color", palette.accent)
	composer.add_theme_color_override("selection_color", palette.accent)
	composer.add_theme_color_override("font_selected_color", palette.ink)
	send_button.custom_minimum_size.x = 34
	for state in ["normal", "hover", "pressed", "disabled"]:
		var fill := palette.marker
		if state == "disabled":
			fill = palette.slot
		elif state == "hover":
			fill = palette.paper
		elif state == "pressed":
			fill = palette.accent
		send_button.add_theme_stylebox_override(state, _box(fill, 3, 2))
	for key in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]:
		send_button.add_theme_color_override(key, palette.ink)
	send_button.add_theme_color_override("font_disabled_color", palette.muted)


func _draw_paper() -> void:
	var area := _message_scroll.size
	_message_scroll.draw_rect(Rect2(Vector2.ZERO, area), palette.paper)
	_message_scroll.draw_rect(Rect2(8, 0, 1, area.y), palette.paper.lerp(palette.on_paper, 0.35))
	# Pin-feed holes move with the receipt when a player scrolls up to older mail.
	var y := 3 - posmod(_message_scroll.scroll_vertical, 12)
	while y < area.y:
		_message_scroll.draw_rect(Rect2(2, y, 3, 3), palette.ink)
		y += 12


func _new_contact_row() -> ContactRow:
	var row := DirectoryTab.new()
	row.palette = palette
	return row


func _mark_selection() -> void:
	super()
	for child in _rows.get_children():
		if child is DirectoryTab:
			child.custom_minimum_size.y = 75 if child.selected else 30


func _build_messages() -> void:
	_clear_children(_messages)
	var history := _model.get_chat_history(_active_id)
	if history.is_empty():
		_messages.add_child(_label("还没有来往记录", palette.on_paper))
		return
	var previous_day := -1
	for message: Dictionary in history:
		var day := int(message.get("day", 0))
		var timestamp := str(message.get("time", ""))
		if previous_day >= 0 and day != previous_day and not timestamp.begins_with("第"):
			timestamp = "第%d天 %s" % [day + 1, timestamp]
		previous_day = day
		var outgoing := bool(message.get("outgoing", false))
		var record := VBoxContainer.new()
		record.mouse_filter = Control.MOUSE_FILTER_PASS
		record.add_theme_constant_override("separation", 2)
		_messages.add_child(record)

		var header := HBoxContainer.new()
		header.mouse_filter = Control.MOUSE_FILTER_PASS
		record.add_child(header)
		var stamp := _label("发出" if outgoing else "收到", palette.ink)
		stamp.add_theme_stylebox_override("normal", _box(palette.marker if outgoing else palette.accent, 2, 0))
		header.add_child(stamp)
		var time_label := _label(timestamp, palette.on_paper)
		time_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		time_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		header.add_child(time_label)
		var body := _label(str(message.get("text", "")), palette.ink)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		record.add_child(body)
