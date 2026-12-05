extends "res://scripts/ui/phone_chat_ui.gd"

const PHOSPHOR := Color("f7cc78")
const SOFT := Color("c49a5d")
const LIT := Color("ffe8a6")
const GLASS := Color("191711")
const PANEL := Color("322b1e")
const LINE := Color("665035")


class AmberContactRow extends ContactRow:
	func _draw() -> void:
		var active := selected or is_hovered()
		var w := size.x
		var text_colour := LIT if active else PHOSPHOR
		draw_rect(Rect2(Vector2.ZERO, size), PANEL if active else GLASS)
		draw_rect(Rect2(0, size.y - 1, w, 1), LINE)
		if selected:
			draw_rect(Rect2(0, 1, 2, size.y - 2), PHOSPHOR)
		draw_rect(Rect2(6, 6, 20, 22), GLASS)
		draw_rect(Rect2(6.5, 6.5, 19, 21), LINE, false, 1)
		if str(contact.id) == "mother":
			draw_polyline(PackedVector2Array([Vector2(9, 17), Vector2(16, 11), Vector2(23, 17)]), text_colour)
			draw_rect(Rect2(11.5, 16.5, 9, 6), text_colour, false, 1)
			draw_rect(Rect2(15, 19, 3, 4), text_colour)
		else:
			draw_rect(Rect2(12.5, 11.5, 7, 4), text_colour, false, 1)
			draw_rect(Rect2(9.5, 14.5, 13, 8), text_colour, false, 1)
			draw_rect(Rect2(10, 17, 12, 1), text_colour)
			draw_rect(Rect2(15, 17, 3, 2), text_colour)
		var stamp := str(contact.get("time", ""))
		var stamp_width := 33 if not stamp.is_empty() else 0
		draw_string(FONT, Vector2(30, 14), str(contact.name), HORIZONTAL_ALIGNMENT_LEFT, w - 33 - stamp_width, 12, text_colour)
		if stamp_width:
			draw_string(FONT, Vector2(w - 35, 14), stamp, HORIZONTAL_ALIGNMENT_RIGHT, 31, 10, SOFT)
		var unread := int(contact.get("unread_count", 0))
		var preview_width := w - 34
		if unread > 0:
			var badge_width := 14 if unread > 9 else 10
			draw_rect(Rect2(w - badge_width - 3, 19, badge_width, 12), PHOSPHOR)
			draw_string(FONT, Vector2(w - badge_width - 3, 29), "9+" if unread > 9 else str(unread), HORIZONTAL_ALIGNMENT_CENTER, badge_width, 10, GLASS)
			preview_width -= badge_width + 2
		var preview := str(contact.get("preview", "")).replace("\n", " ").replace("\r", " ")
		var line := TextLine.new()
		line.add_string("开始聊天" if preview.is_empty() else preview, FONT, 12)
		line.width = maxf(1, preview_width)
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.draw(get_canvas_item(), Vector2(30, 29 - line.get_line_ascent()), SOFT)


func _ready() -> void:
	super()
	_rows.add_theme_constant_override("separation", 2)
	_list_heading.add_theme_color_override("font_color", PHOSPHOR)
	var field := _box(PANEL, 4, 3)
	field.border_width_bottom = 1
	field.border_color = SOFT
	composer.add_theme_stylebox_override("normal", field)
	var focus_field := _box(Color.TRANSPARENT, 4, 3)
	focus_field.draw_center = false
	focus_field.set_border_width_all(1)
	focus_field.border_color = LIT
	composer.add_theme_stylebox_override("focus", focus_field)
	composer.add_theme_color_override("font_placeholder_color", SOFT)
	composer.add_theme_color_override("caret_color", LIT)
	composer.add_theme_color_override("selection_color", PHOSPHOR)
	composer.add_theme_color_override("font_selected_color", GLASS)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var key_colour := PHOSPHOR
		if state == "disabled":
			key_colour = PANEL
		elif state == "hover":
			key_colour = LIT
		elif state == "pressed":
			key_colour = SOFT
		var key := _box(key_colour, 3, 2)
		key.border_width_bottom = 1
		key.border_color = LINE
		send_button.add_theme_stylebox_override(state, key)
	for colour_name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		send_button.add_theme_color_override(colour_name, GLASS)
	send_button.add_theme_color_override("font_disabled_color", SOFT)
	for scroll in [_contact_scroll, _message_scroll]:
		var bar: VScrollBar = scroll.get_v_scroll_bar()
		bar.add_theme_stylebox_override("scroll", _box(PANEL, 2, 0))
		bar.add_theme_stylebox_override("scroll_focus", _box(PANEL, 2, 0))
		bar.add_theme_stylebox_override("grabber", _box(SOFT, 2, 1))
		bar.add_theme_stylebox_override("grabber_highlight", _box(PHOSPHOR, 2, 1))
		bar.add_theme_stylebox_override("grabber_pressed", _box(LIT, 2, 1))


func _style_text(control: Control, colour: Color) -> void:
	super(control, SOFT if colour == MUTED else PHOSPHOR)


func _new_contact_row() -> ContactRow:
	return AmberContactRow.new()


func _style_message(bubble: PanelContainer, body: Label, outgoing: bool) -> void:
	var style := _box(Color("dcb06c") if outgoing else PANEL, 5, 3)
	if outgoing:
		style.border_width_right = 2
		style.border_color = LIT
	else:
		style.border_width_left = 2
		style.border_color = SOFT
	bubble.add_theme_stylebox_override("panel", style)
	body.add_theme_color_override("font_color", GLASS if outgoing else PHOSPHOR)
