extends "res://scripts/ui/preview/receiver_phone_screen.gd"

const SMALL := preload("res://assets/fonts/boutique_bitmap/BoutiqueBitmap9x9_1.9.ttf")
const FACE := Color("#f4fbff")
const SHADOW := Color("#123556")
const LCD_SIZE := Vector2(148, 263)
const ICON_COLOURS := [Color("#457eb2"), Color("#367652"), Color("#80568f"), Color("#9a642d"), Color("#506c83")]
const BLUE_CHROME := {
	"title": [Color("#163f77"), Color("#377dae"), Color("#205487")],
	"selection": [Color("#164a83"), Color("#2973a9"), Color("#206399")],
	"footer": [Color("#174f9b"), Color("#30a3cb"), Color("#175091")],
	"footer_rim": Color("#92d8ee"),
	"footer_focus": Color("#c4cedb"),
	"menu_count": Color("#bdd9f2"),
	"menu_chevron": Color("#a5bed9"),
	"menu_rule": Color("#456a90", 0.6),
}

var _chrome := BLUE_CHROME

class HandsetChat extends "res://scripts/ui/phone_chat_ui.gd":
	func _ready() -> void:
		super()
		_list_heading.add_theme_color_override("font_color", Color("#315982"))
		for state in ["normal", "hover", "pressed"]:
			var colour := Color("#286393") if state != "pressed" else Color("#19466b")
			send_button.add_theme_stylebox_override(state, _box(colour, 3, 2))

	func _style_message(bubble: PanelContainer, body: Label, outgoing: bool) -> void:
		var style := _box(Color("#d7ebf6") if outgoing else Color("#ffffff"), 5, 3)
		style.border_width_bottom = 1
		style.border_color = Color("#9fbac9")
		bubble.add_theme_stylebox_override("panel", style)
		body.add_theme_color_override("font_color", Color("#192f45"))

class HandsetNews extends "res://scripts/ui/preview/receiver_news.gd":
	func _ready() -> void:
		super()
		_scroll.set_anchor_and_offset(SIDE_BOTTOM, 1.0, -9.0)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), palette.paper)
		if _reading:
			var current: Dictionary = _stories[_selected]
			_print(_model.get_message_category(current), Vector2(5, 17), 12, palette.accent, 85)
			_print(_date(current), Vector2(85, 17), 10, palette.on_paper, 48, HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			_print("收件箱", Vector2(5, 20), 12, palette.ink, 87)
			if _stories.is_empty():
				_print("暂无新闻", Vector2(6, 58), 12, palette.on_paper)
			else:
				var sections := ceili(float(_stories.size()) / PAGE_SIZE)
				_print("%d/%d" % [1 + floori(float(_selected) / PAGE_SIZE), sections],
						Vector2(91, 20), 10, palette.on_paper, 40, HORIZONTAL_ALIGNMENT_RIGHT)
				for slot in PAGE_SIZE:
					var index := _index_start() + slot
					if index < _stories.size(): _draw_entry(index, ROW_TOP + slot * ROW_HEIGHT)
		draw_rect(Rect2(4, 26, size.x - 8, 1), palette.rule)

	func _draw_entry(index: int, top: int) -> void:
		var story: Dictionary = _stories[index]
		var selected := index == _selected
		if selected:
			draw_rect(Rect2(2, top, size.x - 4, ROW_HEIGHT - 2), palette.panel)
			draw_rect(Rect2(2, top, 2, ROW_HEIGHT - 2), palette.accent)
		_print(_model.get_message_category(story), Vector2(8, top + 13), 10, palette.accent, 83)
		_print(_date(story), Vector2(90, top + 13), 10, palette.on_paper, 40, HORIZONTAL_ALIGNMENT_RIGHT)
		draw_multiline_string(FONT, Vector2(8, top + 32), _headline(story),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 16, 12, 2, palette.ink,
				TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
		draw_rect(Rect2(5, top + ROW_HEIGHT - 1, size.x - 10, 1), palette.rule)

func _init() -> void:
	palette = preload("res://scripts/ui/preview/no_signal_palette.tres")

func get_lcd_layout_size() -> Vector2:
	return LCD_SIZE

func _footer_top() -> float:
	return get_lcd_layout_size().y - FOOTER_HEIGHT

func _ready() -> void:
	super()
	# The 592x920 export is pre-squeezed from a 680x920 photo montage.
	# Crop the original proportions to the tall glass, prioritizing the foreground computer.
	var lcd := get_lcd_layout_size()
	var photo := _wallpaper as TextureRect
	photo.stretch_mode = TextureRect.STRETCH_SCALE
	photo.size = Vector2(lcd.y * 680.0 / 920.0, lcd.y)
	photo.position = Vector2((lcd.x - photo.size.x) * 0.20, 0)

func _create_chat_ui() -> CHAT_UI:
	return HandsetChat.new()

func _create_news_ui() -> NEWS:
	return HandsetNews.new()

func get_cover_glass_shader() -> Shader:
	return preload("res://scripts/ui/preview/no_signal_cover_glass.gdshader")

func _standby_notice_rect() -> Rect2:
	return Rect2(2, 28, 78, 15)

func _outlined(font: Font, at: Vector2, label: String, pixel_size: int, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string_outline(font, at, label, align, width, pixel_size, 1, SHADOW)
	draw_string(font, at, label, align, width, pixel_size, FACE)

func _signal(at: Vector2) -> void:
	# A one-pixel keyline lets small white symbols read over lit tile as well as water.
	for i in 4:
		var height := 2.0 + i * 1.7
		var bar := Rect2(at + Vector2(i * 2.8, 8 - height), Vector2(1.9, height))
		draw_rect(bar.grow(0.5), SHADOW)
		draw_rect(bar, FACE)

func _cell(at: Vector2, fraction: float) -> void:
	var frame := Rect2(at, Vector2(10, 5))
	draw_rect(frame.grow(0.6), SHADOW)
	draw_rect(frame, FACE, false, 0.8)
	draw_rect(Rect2(at + Vector2(10, 1.5), Vector2(1.3, 2)), FACE)
	var charge := roundf(7 * clampf(fraction, 0, 1))
	if charge > 0: draw_rect(Rect2(at + Vector2(1.5, 1.4), Vector2(charge, 2.3)), FACE)

func _draw_standby(status: Dictionary) -> void:
	_signal(Vector2(5, 4))
	_cell(Vector2(131, 6), float(status.battery))
	_outlined(SMALL, Vector2(5, 25), "卧室" if _context == &"bedroom" else "待机", 10)
	var target := _alert_app()
	if not target.is_empty():
		var count := apps_model.get_chat_unread_count() if target == &"comms" else apps_model.get_unread_count()
		var label := "%d条未读%s" % [count, "消息" if target == &"comms" else "新闻"]
		_outlined(SMALL, Vector2(5, 40), label, 10, 75)
	elif apps_model.profile.has("calendar_day_id"):
		_outlined(SMALL, Vector2(5, 40), "第%d天" % (int(apps_model.profile.calendar_day_id) + 1), 10)
	_outlined(NUMERALS, Vector2(86, _footer_top() - 4), str(status.time), 15, 57, HORIZONTAL_ALIGNMENT_RIGHT)

func _band(rect: Rect2, colours: Array, opacity := 1.0) -> void:
	var left := Color(colours[0], opacity)
	var middle := Color(colours[1], opacity)
	var right := Color(colours[2], opacity)
	var x0 := rect.position.x
	var x1 := rect.get_center().x
	var x2 := rect.end.x
	var y0 := rect.position.y
	var y1 := rect.end.y
	draw_polygon(PackedVector2Array([Vector2(x0,y0), Vector2(x1,y0), Vector2(x1,y1), Vector2(x0,y1)]),
			PackedColorArray([left, middle, middle.darkened(0.17), left.darkened(0.17)]))
	draw_polygon(PackedVector2Array([Vector2(x1,y0), Vector2(x2,y0), Vector2(x2,y1), Vector2(x1,y1)]),
			PackedColorArray([middle, right, right.darkened(0.17), middle.darkened(0.17)]))

func _draw_page_background() -> void:
	draw_rect(Rect2(Vector2.ZERO, get_lcd_layout_size()), palette.paper)

func _draw_header(title: String, status: Dictionary) -> void:
	_draw_page_background()
	_band(Rect2(0, 0, 148, 24), _chrome.title)
	draw_rect(Rect2(0, 24, 148, 1), palette.rule)
	_text(Vector2(6, 17), title, FACE, 90)
	draw_string(NUMERALS, Vector2(91, 16), str(status.time), HORIZONTAL_ALIGNMENT_RIGHT, 31, 10, FACE)
	_cell(Vector2(131, 8), float(status.battery))

func _draw_directory() -> void:
	_draw_directory_rows()

func _draw_directory_rows(dark_background := false) -> void:
	var row_text := FACE if dark_background else palette.ink
	var row_count: Color = _chrome.menu_count if dark_background else palette.accent
	var row_chevron: Color = _chrome.menu_chevron if dark_background else palette.muted
	var row_rule: Color = _chrome.menu_rule if dark_background else palette.rule
	var icon_shadow := Color("#0b1628") if dark_background else Color("#bfcbd4")
	var selection_alpha := 0.78 if dark_background else 1.0
	for index in MENU.size():
		var rect := _row_rect(index)
		var selected := _focus_region == &"content" and index == get_selected_index()
		if selected:
			_band(rect, _chrome.selection, selection_alpha)
		else:
			draw_rect(Rect2(rect.position + Vector2(3, rect.size.y - 1), Vector2(rect.size.x - 6, 0.8)), row_rule)
		var icon_at := rect.position + Vector2(8, 7)
		var icon_colour: Color = ICON_COLOURS[index].lerp(FACE, 0.48) if dark_background else ICON_COLOURS[index]
		_draw_symbol(index, icon_at + Vector2(0.6, 0.7), Color("#94b9cb") if selected else icon_shadow)
		_draw_symbol(index, icon_at, FACE if selected else icon_colour)
		_text(rect.position + Vector2(37, 21), MENU[index][1], FACE if selected else row_text)
		var count := _app_unread(index)
		if count > 0:
			draw_string(SMALL, rect.position + Vector2(94, 20), str(mini(99, count)), HORIZONTAL_ALIGNMENT_RIGHT,
					27, 10, FACE if selected else row_count)
		_chevron(rect.position + Vector2(128, 13), FACE if selected else row_chevron)

func _draw_controls() -> void:
	var rows := _rows()
	for index in rows.size():
		var item: Array = rows[index]
		var id: StringName = item[0]
		var rect := _row_rect(index)
		var active := _focus_region == &"content" and index == get_selected_index()
		if active: draw_rect(rect, palette.panel)
		draw_rect(Rect2(rect.position + Vector2(0, rect.size.y - 1), Vector2(rect.size.x, 1)), palette.rule)
		_text(rect.position + Vector2(6, 15), str(item[1]), palette.ink)
		if _page == &"sounds" or (_page == &"music" and index == 1):
			var value := clampi(int(_get_setting(id, 100)), 0, 100)
			_text(rect.position + Vector2(91, 15), "%d%%" % value, palette.accent, 39, HORIZONTAL_ALIGNMENT_RIGHT)
			var slot := _slider_rect(index)
			draw_rect(slot, palette.rule)
			draw_rect(Rect2(slot.position, Vector2(slot.size.x * value / 100.0, slot.size.y)), palette.accent)
		elif _page in [&"graphics", &"assistance"]:
			var value: String
			match id:
				&"shadow_quality": value = QUALITY_LABELS[maxi(0, QUALITIES.find(_get_setting(id, "standard")))]
				&"antialiasing": value = SETTINGS.ANTIALIASING_LABELS[maxi(0, SETTINGS.ANTIALIASING_MODES.find(_get_setting(id, SETTINGS.ANTIALIASING_MODES[0])))]
				_: value = "开" if _get_setting(id, true) else "关"
			_text(rect.position + Vector2(7, 31), value, palette.accent, 123, HORIZONTAL_ALIGNMENT_RIGHT)
		elif _page == &"music":
			_text(rect.position + Vector2(6, 33), "已暂停" if apps_model.get_music_info(get_tree()).paused else "播放中", palette.on_paper)
		else:
			_chevron(rect.position + Vector2(128, 13), palette.accent)
	if _saved and _page in [&"settings", &"sounds", &"graphics", &"assistance"]:
		_text(Vector2(100, _footer_top() - 7), "已保存", palette.on_paper)

func _draw_app_summary() -> void:
	match _page:
		&"call":
			_draw_symbol(1, Vector2(12, 45), palette.accent)
			_text(Vector2(12, 85), "暂无通话记录", palette.ink)
		&"music":
			_text(Vector2(9, 45), "当前背景音乐", palette.on_paper)
			_text(Vector2(9, 66), str(apps_model.get_music_info(get_tree()).title), palette.ink, 132)

func _draw_footer() -> void:
	var footer_y := _footer_top()
	var lcd_width := get_lcd_layout_size().x
	_band(Rect2(0, footer_y, lcd_width, FOOTER_HEIGHT), _chrome.footer)
	draw_rect(Rect2(0, footer_y, lcd_width, 0.75), _chrome.footer_rim)
	for i in 3:
		draw_rect(Rect2(71 + i * 0.7, footer_y + 7 + i * 2.5, 6.5 - i * 0.7, 1.2), FACE)
	var left := "选择"
	match _page:
		&"home": left = "功能"
		&"news": left = _news.softkey()
		&"comms": left = _chat_ui.softkey_text()
		&"call": left = ""
	for side: StringName in [&"home", &"back"]:
		var rect := get_softkey_rect(side)
		var label := left if side == &"home" else "返回"
		var align := HORIZONTAL_ALIGNMENT_LEFT if side == &"home" else HORIZONTAL_ALIGNMENT_RIGHT
		var label_position := Vector2(rect.position.x + 3, footer_y + 16)
		var label_width := rect.size.x - 6
		if _focus_region == &"footer" and side == _focused_softkey:
			var highlight := rect.grow(-0.5)
			var tint: Color = _chrome.footer_focus
			var transparent := Color(tint, 0.0)
			draw_polygon(PackedVector2Array([
				highlight.position,
				Vector2(highlight.end.x, highlight.position.y),
				highlight.end,
				Vector2(highlight.position.x, highlight.end.y),
			]), PackedColorArray([tint, transparent, transparent, tint]))
			draw_rect(highlight, Color(FACE, 0.65), false, 0.75)
			_outlined(FONT, label_position, label, 12, label_width, align)
		else:
			_text(label_position, label, FACE, label_width, align)
