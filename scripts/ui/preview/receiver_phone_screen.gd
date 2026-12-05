extends "res://scripts/ui/phone_settings_screen.gd"

const NEWS := preload("res://scripts/ui/preview/receiver_news.gd")
const TELETYPE := preload("res://scripts/ui/preview/receiver_chat.gd")
const NUMERALS := preload("res://assets/fonts/signage/ChakraPetch-Bold.ttf")
const PALETTE := preload("res://scripts/ui/preview/receiver_palette.gd")
const MENU := [[&"news", "新闻"], [&"call", "电话"], [&"music", "音乐"], [&"comms", "通讯"], [&"settings", "设置"]]
const HEADINGS := {&"menu": "功能菜单", &"call": "电话", &"music": "音乐", &"settings": "设置",
		&"sounds": "声音", &"graphics": "画面", &"assistance": "游戏辅助功能"}
const ALERT_RECT := Rect2(6, 178, 136, 25)

var palette := PALETTE.new()
var _news: NEWS
var _wallpaper: Control

func _create_chat_ui() -> CHAT_UI:
	var chat := TELETYPE.new()
	chat.palette = palette
	return chat

func _ready() -> void:
	_wallpaper = _create_wallpaper()
	_news = _create_news_ui()
	_news.palette = palette
	super()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_wallpaper.position = Vector2(0, 27)
	_wallpaper.size = Vector2(148, 179)
	_wallpaper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wallpaper.show_behind_parent = true
	add_child(_wallpaper)
	var news_rect := get_page_content_rect()
	_news.position = news_rect.position
	_news.size = news_rect.size
	add_child(_news)
	_news.bind_model(apps_model)
	_news.view_changed.connect(queue_redraw)
	_refresh_content()

func _create_news_ui() -> NEWS:
	return NEWS.new()

func _create_wallpaper() -> Control:
	if palette.wallpaper:
		var image := TextureRect.new()
		image.texture = palette.wallpaper
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		return image
	var animated := ColorRect.new()
	var ink := ShaderMaterial.new()
	ink.shader = load("res://scripts/ui/preview/receiver_medusa.gdshader")
	animated.material = ink
	return animated

func _refresh_content() -> void:
	if not is_instance_valid(_chat_ui):
		return
	_scroll.hide()
	_chat_ui.visible = _page == &"comms"
	if _chat_ui.visible:
		_chat_ui.refresh()
	_news.visible = _page == &"news"
	_wallpaper.visible = _page == &"home"

func _push_page(page: StringName) -> void:
	super(page)
	if page == &"news":
		_news.open_index()

func _on_profile_changed() -> void:
	super()
	if _page == &"news":
		_news.refresh_index()

func _rows() -> Array:
	return MENU if _page == &"menu" else super()

func _row_rect(index: int) -> Rect2:
	if _page == &"menu":
		return Rect2(5, 34 + index * 34, 138, 33)
	return super(index)

func _standby_notice_rect() -> Rect2:
	return ALERT_RECT

func get_control_point(id: StringName) -> Vector2:
	if _page == &"home":
		if id in [&"menu", &"soft_left", &"confirm"]:
			return get_softkey_rect(&"home").get_center()
		if id == &"notification" and _alert_app() != &"":
			return _standby_notice_rect().get_center()
		if id in HOME_APPS or id == &"settings":
			return Vector2(-1, -1)
	return super(id)

func _activate_selection() -> void:
	if _page == &"home":
		_push_page(&"menu")
	elif _page == &"menu":
		_push_page(MENU[get_selected_index()][0])
	else:
		super()

func _activate_softkey(action: StringName) -> void:
	if action == &"home" and _page in [&"home", &"menu"]:
		_activate_selection()
	elif action == &"home" and _page == &"news":
		_focus_region = &"content"
		_news.navigate(&"confirm")
	else:
		super(action)

func navigate(action: StringName) -> void:
	if action == &"back" and is_editing_message():
		message_editor().release_focus()
		_focus_region = &"content"
		queue_redraw()
		return
	if _page == &"home" and action in [&"up", &"down", &"left", &"right"]:
		if action == &"down":
			_push_page(&"menu")
		elif action in [&"left", &"right"]:
			_enter_footer(&"home" if action == &"left" else &"back")
		else:
			_focus_region = &"content"
		queue_redraw()
		return
	if _page == &"news" and (_focus_region == &"content" or action == &"back"):
		if _news.navigate(action):
			queue_redraw()
			return
	super(action)

func _gui_input(event: InputEvent) -> void:
	if _page == &"home" and event is InputEventMouse and event.position.y < get_lcd_layout_size().y - FOOTER_HEIGHT:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_pointer_down = true
			_set_locked(true)
			_press_feedback(&"confirm")
			var target := _alert_app() if _standby_notice_rect().has_point(event.position) else &""
			_push_page(&"menu" if target.is_empty() else target)
			accept_event()
		elif event is InputEventMouseMotion and event.relative.length_squared() > 0.01:
			_focus_region = &"content"
			queue_redraw()
		return
	super(event)

func _input(event: InputEvent) -> void:
	super(event)
	if _page == &"news" and event is InputEventMouseButton and event.pressed:
		if _news.get_global_rect().has_point(event.position):
			_focus_region = &"content"
			queue_redraw()

func _alert_app() -> StringName:
	if apps_model.get_chat_unread_count() > 0:
		return &"comms"
	if apps_model.get_unread_count() > 0:
		return &"news"
	return &""

func _draw() -> void:
	if not is_instance_valid(_chat_ui):
		return
	var status := apps_model.get_status()
	if _page == &"home":
		_draw_standby(status)
	else:
		draw_rect(Rect2(Vector2.ZERO, SCREEN_SIZE), palette.ink)
		var title := String(HEADINGS.get(_page, "手机"))
		if _page == &"news":
			title = _news.heading()
		elif _page == &"comms":
			title = _chat_ui.title_text()
		_draw_header(title, status)
		if _page == &"menu":
			_draw_directory()
		else:
			_draw_app_summary()
			_draw_controls()
	_draw_footer()

func _draw_app_summary() -> void:
	match _page:
		&"call":
			_draw_symbol(1, Vector2(13, 48), palette.accent)
			_text(Vector2(12, 94), "暂无通话记录", palette.paper)
		&"music":
			var music := apps_model.get_music_info(get_tree())
			_text(Vector2(9, 46), "当前背景音乐", palette.muted)
			_text(Vector2(9, 66), str(music.title), palette.paper, 132)

func _draw_header(title: String, status: Dictionary) -> void:
	draw_rect(Rect2(0, 0, 148, 27), palette.header)
	draw_rect(Rect2(6, 8, 3, 11), palette.marker)
	_text(Vector2(13, 19), title, palette.paper, 81)
	draw_string(NUMERALS, Vector2(93, 18), str(status.time), HORIZONTAL_ALIGNMENT_RIGHT, 32, 12, palette.accent)
	_battery(float(status.battery))
	draw_rect(Rect2(5, 25, 138, 1), palette.rule)

func _battery(fraction: float) -> void:
	draw_rect(Rect2(129, 8, 13, 8), palette.muted, false, 1)
	draw_rect(Rect2(142, 10, 2, 4), palette.muted)
	var energy := roundi(9.0 * clampf(fraction, 0.0, 1.0))
	if energy > 0:
		draw_rect(Rect2(131, 10, energy, 4), palette.accent)

func _draw_standby(status: Dictionary) -> void:
	draw_rect(Rect2(0, 0, 148, 27), palette.header)
	for i in 4:
		draw_rect(Rect2(6 + i * 3, 16 - i * 2, 2, 2 + i * 2), palette.accent)
	_text(Vector2(23, 19), "卧室" if _context == &"bedroom" else "待机", palette.paper)
	_battery(float(status.battery))
	draw_rect(Rect2(5, 25, 138, 1), palette.rule)
	draw_string(NUMERALS, Vector2(7, 57), str(status.time), HORIZONTAL_ALIGNMENT_LEFT, 130, 32, palette.paper)
	if apps_model.profile.has("calendar_day_id"):
		_text(Vector2(9, 75), "第 %d 天" % (int(apps_model.profile.calendar_day_id) + 1), palette.accent)
	var target := _alert_app()
	if target != &"":
		draw_rect(ALERT_RECT, palette.notice)
		draw_rect(Rect2(ALERT_RECT.position, Vector2(3, ALERT_RECT.size.y)), palette.marker)
		var count := apps_model.get_chat_unread_count() if target == &"comms" else apps_model.get_unread_count()
		var label := "条未读消息" if target == &"comms" else "条未读新闻"
		_text(Vector2(14, 195), "%d %s" % [count, label], palette.paper)
		_chevron(Vector2(130, 187), palette.accent)

func _draw_directory() -> void:
	for index in MENU.size():
		var rect := _row_rect(index)
		var selected := _focus_region == &"content" and index == get_selected_index()
		var ink := palette.ink if selected else palette.paper
		draw_rect(rect, palette.accent if selected else palette.panel)
		if selected:
			draw_rect(Rect2(rect.position, Vector2(3, rect.size.y)), palette.marker)
		_draw_symbol(index, rect.position + Vector2(9, 7), palette.ink if selected else palette.accent)
		_text(rect.position + Vector2(37, 21), MENU[index][1], ink)
		var unread := _app_unread(index)
		if unread:
			draw_rect(Rect2(rect.position + Vector2(107, 8), Vector2(17, 16)), palette.ink)
			_text(rect.position + Vector2(107, 20), str(mini(99, unread)), palette.accent, 17, HORIZONTAL_ALIGNMENT_CENTER)
		_chevron(rect.position + Vector2(130, 13), ink if selected else palette.muted)

func _chevron(at: Vector2, ink: Color) -> void:
	draw_polyline(PackedVector2Array([at, at + Vector2(3, 3), at + Vector2(0, 6)]), ink, 1, true)

func _draw_symbol(index: int, pos: Vector2, ink: Color) -> void:
	match index:
		0:
			draw_rect(Rect2(pos + Vector2(1, 3), Vector2(18, 14)), ink, false, 1)
			draw_rect(Rect2(pos + Vector2(4, 6), Vector2(5, 5)), ink)
			for y in [6, 9, 12]:
				draw_rect(Rect2(pos + Vector2(11, y), Vector2(5, 1)), ink)
		1:
			var handset := PackedVector2Array([Vector2(2, 1), Vector2(6, 0), Vector2(9, 5), Vector2(6, 8), Vector2(11, 13), Vector2(14, 10), Vector2(19, 13), Vector2(17, 18), Vector2(12, 18), Vector2(3, 10), Vector2(0, 5)])
			for i in handset.size(): handset[i] += pos
			draw_colored_polygon(handset, ink)
			handset.append(handset[0])
			draw_polyline(handset, ink, 0.65, true)
		2:
			draw_rect(Rect2(pos + Vector2(1, 4), Vector2(19, 13)), ink, false, 1)
			for x in [7, 14]: draw_circle(pos + Vector2(x, 10), 2.1, ink, true, -1, true)
			draw_rect(Rect2(pos + Vector2(8, 10), Vector2(6, 1)), ink)
		3:
			draw_rect(Rect2(pos + Vector2(1, 5), Vector2(18, 12)), ink, false, 1)
			draw_polyline(PackedVector2Array([pos + Vector2(2, 6), pos + Vector2(10, 12), pos + Vector2(18, 6)]), ink, 1, true)
		4:
			for i in 3:
				draw_rect(Rect2(pos + Vector2(2, 4 + 5 * i), Vector2(16, 1)), ink)
				draw_rect(Rect2(pos + Vector2(5 + (i % 2) * 6, 2 + 5 * i), Vector2(3, 5)), ink)

func _draw_controls() -> void:
	var entries := _rows()
	for index in entries.size():
		var item: Array = entries[index]
		var id := StringName(item[0])
		var rect := _row_rect(index)
		var selected := _focus_region == &"content" and index == get_selected_index()
		draw_rect(rect, palette.panel)
		draw_rect(Rect2(rect.position, Vector2(2, rect.size.y)), palette.marker if selected else palette.rule)
		_text(rect.position + Vector2(7, 15), str(item[1]), palette.paper if selected else palette.muted)
		if _page == &"sounds" or (_page == &"music" and index == 1):
			var value := clampi(int(_get_setting(id, 100)), 0, 100)
			_text(rect.position + Vector2(92, 16), "%d%%" % value, palette.accent, 37, HORIZONTAL_ALIGNMENT_RIGHT)
			var slider := _slider_rect(index)
			draw_rect(slider, palette.rule)
			draw_rect(Rect2(slider.position, Vector2(roundf(slider.size.x * value / 100.0), slider.size.y)), palette.accent)
		elif _page in [&"graphics", &"assistance"]:
			var value: String
			match id:
				&"shadow_quality": value = QUALITY_LABELS[maxi(0, QUALITIES.find(_get_setting(id, "standard")))]
				&"antialiasing": value = SETTINGS.ANTIALIASING_LABELS[maxi(0, SETTINGS.ANTIALIASING_MODES.find(_get_setting(id, SETTINGS.ANTIALIASING_MODES[0])))]
				_: value = "开" if _get_setting(id, true) else "关"
			_text(rect.position + Vector2(8, 31), value, palette.accent, 121, HORIZONTAL_ALIGNMENT_RIGHT)
		elif _page == &"music" and index == 0:
			var music := apps_model.get_music_info(get_tree())
			_text(rect.position + Vector2(8, 33), "已暂停" if music.paused else "播放中", palette.accent)
		else:
			_chevron(rect.position + Vector2(126, 12), palette.accent)
	if _saved and _page in [&"settings", &"sounds", &"graphics", &"assistance"]:
		_text(Vector2(99, 202), "已保存", palette.muted)

func _draw_footer() -> void:
	draw_rect(Rect2(0, 206, 148, 24), palette.header)
	draw_rect(Rect2(6, 207, 136, 1), palette.rule)
	var left := "选择"
	match _page:
		&"home": left = "功能"
		&"news": left = _news.softkey()
		&"comms": left = _chat_ui.softkey_text()
		&"call": left = ""
	for key: StringName in [&"home", &"back"]:
		var rect := get_softkey_rect(key)
		var selected := _focus_region == &"footer" and _focused_softkey == key
		if selected: draw_rect(rect, palette.accent)
		var label := left if key == &"home" else "返回"
		_text(Vector2(rect.position.x + 4, 224), label, palette.ink if selected else palette.paper, rect.size.x - 8,
			HORIZONTAL_ALIGNMENT_LEFT if key == &"home" else HORIZONTAL_ALIGNMENT_RIGHT)
