extends "res://scripts/ui/phone_settings_screen.gd"

const DARK := Color("#191711")
const PANEL := Color("#322B1E")
const RULE := Color("#665035")
const COPPER := Color("#C49A5D")
const AMBER := Color("#F7CC78")
const PEAK := Color("#FFE8A6")
const TITLES := {&"home": "琥珀电台", &"news": "新闻", &"call": "电话", &"music": "音乐",
	&"settings": "设置", &"sounds": "声音", &"graphics": "画面", &"assistance": "游戏辅助功能"}
const DIGITS := [119, 36, 93, 109, 46, 107, 123, 37, 127, 111]
const SEGMENTS := [Rect2(2,0,6,2), Rect2(0,2,2,6), Rect2(8,2,2,6),
	Rect2(2,8,6,2), Rect2(0,10,2,6), Rect2(8,10,2,6), Rect2(2,16,6,2)]
const DITHER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
var _orbit_texture: ImageTexture

func _create_chat_ui() -> CHAT_UI:
	return preload("res://scripts/ui/preview/amber_phone_chat.gd").new()

func _ready() -> void:
	super()
	_orbit_texture = _make_orbit_texture()
	var bar := _scroll.get_v_scroll_bar()
	for style_name in ["scroll", "scroll_focus", "grabber", "grabber_highlight", "grabber_pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = PANEL if style_name.begins_with("scroll") else COPPER
		style.content_margin_left = 2
		style.content_margin_right = 1
		bar.add_theme_stylebox_override(style_name, style)
	queue_redraw()

static func _make_orbit_texture() -> ImageTexture:
	# Pixel-art wallpaper stays at the LCD's native resolution. The far half
	# of the ring disappears behind the lit sphere and returns in front.
	var atlas := Image.create_empty(148, 76, false, Image.FORMAT_RGBA8)
	atlas.fill(DARK)
	var tones: Array[Color] = [PANEL, Color("50412e"), Color("806143"), COPPER, AMBER, PEAK]
	var lit_direction := Vector3(-0.62, -0.64, 0.48).normalized()
	for y in atlas.get_height():
		for x in atlas.get_width():
			var offset := Vector2(x - 106.0, y - 33.0)
			var u := offset.dot(Vector2(0.94, -0.342))
			var v := offset.dot(Vector2(0.342, 0.94))
			var orbit := sqrt(u * u / 1764.0 + v * v / 100.0)
			var sphere := offset / 23.5
			var disk := sphere.length_squared()
			var colour := DARK
			if disk < 1.0:
				var n := Vector3(sphere.x, sphere.y, sqrt(1.0 - disk))
				var latitude := n.dot(Vector3(0.32, 0.91, 0.26))
				var bands := 0.27 * sin(latitude * 20.0) + 0.12 * sin(latitude * 42.0)
				var light := clampf(0.47 + 3.95 * maxf(-0.12, n.dot(lit_direction)) + bands, 0.0, 4.9)
				var level := floori(light)
				if light - level > (float(DITHER[(y % 4) * 4 + x % 4]) + 0.5) / 16.0:
					level += 1
				colour = tones[level]
				if disk > 0.92 and n.dot(lit_direction) > 0.3: colour = AMBER
			if (disk >= 1.0 or v > 0.0) and orbit >= 0.79 and orbit < 1.08:
				if orbit < 0.83: colour = COPPER
				elif orbit < 0.92: colour = PEAK if v > 0.0 else COPPER
				elif orbit < 1.0: colour = RULE
				elif orbit < 1.04: colour = AMBER
				else: colour = PANEL
			atlas.set_pixel(x, y, colour)
	for star in [Vector2i(11, 11), Vector2i(44, 9), Vector2i(61, 23), Vector2i(71, 8),
			Vector2i(82, 62), Vector2i(126, 60), Vector2i(56, 52), Vector2i(28, 65)]:
		atlas.set_pixelv(star, RULE)
	atlas.set_pixel(129, 8, COPPER)
	atlas.set_pixel(71, 52, COPPER)
	return ImageTexture.create_from_image(atlas)

func _app_rect(index: int) -> Rect2:
	return Rect2(4 + (index % 2) * 71, 104 + (index >> 1) * 51, 69, 48)

func _new_label(value: String, colour: Color = INK) -> Label:
	return super(value, COPPER if colour == MUTED else AMBER)

func _new_card(index: int) -> PanelContainer:
	var card := super(index)
	var style := card.get_theme_stylebox("panel") as StyleBoxFlat
	style.bg_color = PANEL
	style.border_width_left = 2
	style.border_color = RULE
	style.content_margin_left = 7
	return card

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN_SIZE), DARK)
	var status := apps_model.get_status()
	var title := _chat_ui.title_text() if _page == &"comms" and is_instance_valid(_chat_ui) else String(TITLES.get(_page, "手机"))
	if _page == &"home":
		_draw_antenna(Vector2(5, 6))
		_text(Vector2(21, 18), title, AMBER)
	else:
		draw_rect(Rect2(4, 7, 3, 10), AMBER)
		_text(Vector2(12, 18), title if title.length() < 7 else title.left(6) + "…", PEAK, 82)
		_text(Vector2(87, 18), str(status.time), COPPER, 38, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_battery(float(status.battery))
	draw_rect(Rect2(4, 24, 140, 1), RULE)
	if _page == &"home":
		if _orbit_texture: draw_texture(_orbit_texture, Vector2(0, 26))
		_draw_clock(str(status.time), Vector2(7, 49))
		if apps_model.profile.has("calendar_day_id"):
			var day := int(apps_model.profile.calendar_day_id) + 1
			_text(Vector2(7, 84), "第 %d 天" % day, COPPER)
		for index in 4: _draw_tile(index)
	elif _page == &"call":
		_draw_tile_icon(1, Vector2(18, 60), COPPER)
		_text(Vector2(17, 104), "暂无通话", AMBER)
		_text(Vector2(17, 125), "电话尚未开放", COPPER)
	elif _page == &"music":
		var info := apps_model.get_music_info(get_tree())
		_text(Vector2(10, 46), "当前背景音乐", COPPER)
		_text(Vector2(10, 67), str(info.title), PEAK, 128)
	var rows := _rows()
	for index in rows.size(): _draw_setting_row(index, rows[index])
	if _saved and _page in [&"settings", &"sounds", &"graphics", &"assistance"]:
		_text(Vector2(101, 202), "已保存", COPPER)
	_draw_softkeys()

func _draw_antenna(p: Vector2) -> void:
	for i in 4:
		draw_rect(Rect2(p + Vector2(i * 3, 9 - 2 * i), Vector2(2, 2 + 2 * i)), COPPER)

func _draw_battery(fraction: float) -> void:
	draw_rect(Rect2(129, 8, 13, 8), COPPER, false, 1)
	draw_rect(Rect2(142, 10, 2, 4), COPPER)
	var fill := roundi(9.0 * clampf(fraction, 0.0, 1.0))
	if fill > 0: draw_rect(Rect2(131, 10, fill, 4), AMBER)

func _draw_clock(time_text: String, p: Vector2) -> void:
	if time_text.length() != 5 or time_text[2] != ":":
		_text(p + Vector2(0, 15), time_text, PEAK, 66)
		return
	for ch in time_text:
		if ch == ":":
			for y in [5, 12]: draw_rect(Rect2(p + Vector2(1, y), Vector2(2, 2)), COPPER)
			p.x += 6
		else:
			var bits: int = DIGITS[int(ch)] if ch.is_valid_int() else 8
			for i in SEGMENTS.size():
				var segment: Rect2 = SEGMENTS[i]
				draw_rect(Rect2(p + segment.position, segment.size), PEAK if bits & (1 << i) else PANEL)
			p.x += 12

func _draw_tile(index: int) -> void:
	var rect := _app_rect(index)
	var active := _focus_region == &"content" and index == get_selected_index()
	var ink := DARK if active else AMBER
	draw_rect(rect, AMBER if active else PANEL)
	draw_rect(Rect2(rect.position + Vector2(0, rect.size.y - 1), Vector2(rect.size.x, 1)), COPPER if active else RULE)
	_draw_tile_icon(index, rect.position + Vector2(8, 7), ink if active else COPPER)
	_text(rect.position + Vector2(8, 41), APP_NAMES[index], ink)
	if active:
		var p := rect.position + Vector2(54, 33)
		draw_colored_polygon(PackedVector2Array([p, p + Vector2(4, 3), p + Vector2(0, 6)]), DARK)
	var unread := _app_unread(index)
	if unread > 0:
		var label := "9+" if unread > 9 else str(unread)
		var badge := Rect2(rect.end.x - 20, rect.position.y + 4, 16, 13)
		draw_rect(badge, DARK if active else AMBER)
		_text(badge.position + Vector2(0, 11), label, AMBER if active else DARK, badge.size.x, HORIZONTAL_ALIGNMENT_CENTER)

func _draw_tile_icon(index: int, p: Vector2, colour: Color) -> void:
	match index:
		0:
			draw_rect(Rect2(p + Vector2(0, 1), Vector2(19, 14)), colour, false, 1)
			draw_rect(Rect2(p + Vector2(3, 4), Vector2(5, 5)), colour)
			for y in [4, 7]:
				draw_rect(Rect2(p + Vector2(10, y), Vector2(6, 1)), colour)
			draw_rect(Rect2(p + Vector2(3, 11), Vector2(13, 1)), colour)
		1:
			draw_colored_polygon(PackedVector2Array([p + Vector2(3, 0), p + Vector2(7, 4), p + Vector2(5, 7),
				p + Vector2(10, 12), p + Vector2(13, 9), p + Vector2(18, 13), p + Vector2(14, 17),
				p + Vector2(10, 16), p + Vector2(2, 9), p + Vector2(0, 4)]), colour)
		2:
			draw_rect(Rect2(p + Vector2(5, 2), Vector2(12, 3)), colour)
			draw_rect(Rect2(p + Vector2(5, 5), Vector2(2, 9)), colour)
			draw_rect(Rect2(p + Vector2(15, 5), Vector2(2, 7)), colour)
			draw_rect(Rect2(p + Vector2(0, 12), Vector2(7, 4)), colour)
			draw_rect(Rect2(p + Vector2(10, 10), Vector2(7, 4)), colour)
		3:
			draw_rect(Rect2(p, Vector2(15, 11)), colour, false, 1)
			draw_rect(Rect2(p + Vector2(2, 10), Vector2(2, 3)), colour)
			draw_rect(Rect2(p + Vector2(4, 4), Vector2(7, 2)), colour)
			draw_polyline(PackedVector2Array([p + Vector2(17, 4), p + Vector2(19, 4), p + Vector2(19, 14),
				p + Vector2(16, 14), p + Vector2(16, 17), p + Vector2(13, 14), p + Vector2(7, 14)]), colour, 1)

func _draw_setting_row(index: int, entry: Array) -> void:
	var rect := _row_rect(index)
	var key := StringName(entry[0])
	var active := _focus_region == &"content" and get_selected_index() == index
	draw_rect(rect, PANEL)
	draw_rect(Rect2(rect.position, Vector2(2, rect.size.y)), AMBER if active else RULE)
	_text(rect.position + Vector2(8, 16), String(entry[1]), PEAK if active else AMBER)
	if _page == &"sounds" or (_page == &"music" and index == 1):
		var percent := clampi(int(_get_setting(key, 100)), 0, 100)
		_text(rect.position + Vector2(89, 16), "%d%%" % percent, COPPER, 40, HORIZONTAL_ALIGNMENT_RIGHT)
		var slider := _slider_rect(index)
		draw_rect(slider, RULE)
		draw_rect(Rect2(slider.position, Vector2(roundf(slider.size.x * percent / 100.0), slider.size.y)), AMBER)
	elif _page == &"graphics" or _page == &"assistance":
		var value: String
		match key:
			&"shadow_quality": value = QUALITY_LABELS[maxi(0, QUALITIES.find(String(_get_setting(key, "standard"))))]
			&"antialiasing":
				var modes := SETTINGS.ANTIALIASING_MODES
				value = SETTINGS.ANTIALIASING_LABELS[maxi(0, modes.find(String(_get_setting(key, modes[0]))))]
			_: value = "开" if bool(_get_setting(key, true)) else "关"
		_text(rect.position + Vector2(8, 32), value, COPPER, 120, HORIZONTAL_ALIGNMENT_RIGHT)
	elif _page == &"music":
		var info := apps_model.get_music_info(get_tree())
		_text(rect.position + Vector2(8, 34), "播放" if bool(info.paused) else "暂停", COPPER)
	else:
		_text(rect.position + Vector2(120, 23), "›", COPPER)

func _draw_softkeys() -> void:
	draw_rect(Rect2(0, 208, 148, 22), PANEL)
	draw_rect(Rect2(0, 208, 148, 1), RULE)
	var left := "设置" if _page == &"home" else "翻阅" if _page == &"news" else "选择"
	if _page == &"comms" and is_instance_valid(_chat_ui): left = _chat_ui.softkey_text()
	for action: StringName in [&"home", &"back"]:
		var rect := get_softkey_rect(action)
		var active := _focus_region == &"footer" and _focused_softkey == action
		if active: draw_rect(rect, AMBER)
		var left_key := action == &"home"
		_text(Vector2(rect.position.x + 4, 224), left if left_key else "返回", DARK if active else AMBER,
			rect.size.x - 8, HORIZONTAL_ALIGNMENT_LEFT if left_key else HORIZONTAL_ALIGNMENT_RIGHT)
