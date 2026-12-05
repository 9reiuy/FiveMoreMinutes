extends Control
## A paged bulletin index and a typeset, scrollable single dispatch on the LCD.

signal view_changed

const MODEL := preload("res://scripts/ui/phone_apps_model.gd")
const FONT := preload("res://assets/fonts/fusion_pixel/fusion-pixel-12px-proportional-zh_hans.ttf")
const DRAG_SCROLL := preload("res://scripts/ui/phone_drag_scroll.gd")
const PALETTE := preload("res://scripts/ui/preview/receiver_palette.gd")
const ROW_TOP := 37
const ROW_HEIGHT := 58
const PAGE_SIZE := 2

var palette := PALETTE.new()
var _model: MODEL
var _stories: Array = []
var _selected := 0
var _reading := false
var _held_index := -1
var _scroll := DRAG_SCROLL.new()
var _body := VBoxContainer.new()

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_scroll.name = "ArticleScroll"
	_scroll.position = Vector2(7, 34)
	_scroll.size = Vector2(125, 131)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_scroll)
	var bar := _scroll.get_v_scroll_bar()
	for key in ["scroll", "scroll_focus", "grabber", "grabber_pressed", "grabber_highlight"]:
		var track := StyleBoxFlat.new()
		track.bg_color = palette.paper.darkened(0.11) if key.begins_with("scroll") else palette.on_paper
		track.content_margin_left = 2
		track.content_margin_right = 1
		bar.add_theme_stylebox_override(key, track)
	bar.value_changed.connect(func(_value: float): view_changed.emit())
	bar.changed.connect(func(): view_changed.emit())
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_theme_constant_override("separation", 5)
	_scroll.add_child(_body)
	_scroll.visible = _reading

func bind_model(model: MODEL) -> void:
	if _model != model:
		_model = model
		_selected = 0
	open_index()

func open_index() -> void:
	_reading = false
	_held_index = -1
	_scroll.hide()
	refresh_index()

func refresh_index() -> void:
	if _reading:
		return
	_stories = _model.get_messages() if _model else []
	_selected = clampi(_selected, 0, maxi(0, _stories.size() - 1))
	queue_redraw()
	view_changed.emit()

func heading() -> String:
	return "新闻正文" if _reading else "新闻"

func softkey() -> String:
	if not _reading:
		return "阅读" if not _stories.is_empty() else ""
	return "下页" if _has_more_text() else "目录"

func _has_more_text() -> bool:
	var bar := _scroll.get_v_scroll_bar()
	return bar.value < bar.max_value - bar.page - 0.5

func navigate(action: StringName) -> bool:
	if _reading:
		match action:
			&"back", &"left": open_index()
			&"up": _scroll.scroll_vertical -= 32
			&"down": _scroll.scroll_vertical += 32
			&"right": _scroll.scroll_vertical += 100
			&"confirm":
				if _has_more_text(): _scroll.scroll_vertical += 100
				else: open_index()
			_: return false
		return true
	if action == &"back" or _stories.is_empty():
		return false
	match action:
		&"confirm": _open_article(_selected)
		&"up": _select(_selected - 1)
		&"down": _select(_selected + 1)
		&"left": _select(_selected - PAGE_SIZE)
		&"right": _select(_selected + PAGE_SIZE)
		_: return false
	return true

func _select(index: int) -> void:
	var next := clampi(index, 0, _stories.size() - 1)
	if _selected != next:
		_selected = next
		queue_redraw()
		view_changed.emit()

func _label(value: String, pixels: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", palette.ink)
	label.add_theme_constant_override("line_spacing", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _headline(story: Dictionary) -> String:
	var text := _model.get_message_text(story).strip_edges()
	if not str(story.get("title", "")).is_empty(): return str(story.title)
	# This dispatch opens with a byline. Its actual subject follows “分析了”.
	var lead := text.find("，分析了")
	if lead >= 0: text = text.substr(lead + 4)
	for delimiter in ["\n", "。", "！", "？", "，", "；"]:
		text = text.get_slice(delimiter, 0)
	return text

func _date(story: Dictionary) -> String:
	var time := str(story.get("time", "")).strip_edges()
	if not time.is_empty(): return time
	return "第%d天" % (int(story.get("received_day_id", 0)) + 1)

func _open_article(index: int) -> void:
	if index < 0 or index >= _stories.size(): return
	_select(index)
	var story: Dictionary = _stories[index]
	_model.hover_message(story)
	_reading = true
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var headline := _label(_headline(story), 14)
	headline.name = "Headline"
	_body.add_child(headline)
	var rule := ColorRect.new()
	rule.color = palette.ink
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(rule)
	var body := _label(_model.get_message_text(story), 12)
	body.name = "ArticleText"
	_body.add_child(body)
	_scroll.show()
	_scroll.scroll_vertical = 0
	queue_redraw()
	view_changed.emit()

func _index_start() -> int:
	return _selected - _selected % PAGE_SIZE

func article_point(index: int) -> Vector2:
	var slot := index - _index_start()
	if _reading or slot < 0 or slot >= PAGE_SIZE or index >= _stories.size(): return Vector2(-1, -1)
	return Vector2(size.x / 2, ROW_TOP + (slot + 0.5) * ROW_HEIGHT)

func _gui_input(event: InputEvent) -> void:
	if _reading: return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		navigate(&"down" if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else &"up")
		accept_event()
		return
	if not (event is InputEventMouseMotion or event is InputEventMouseButton): return
	var slot := floori((event.position.y - ROW_TOP) / ROW_HEIGHT)
	var index := _index_start() + slot
	if slot < 0 or slot >= PAGE_SIZE or index >= _stories.size():
		_held_index = -1
		return
	if event is InputEventMouseMotion and event.relative.length_squared() > 0.001 and event.button_mask == 0:
		_select(index)
		_model.hover_message(_stories[index])
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_select(index)
			_held_index = index
		elif _held_index == index:
			_open_article(index)
		if not event.pressed: _held_index = -1
		accept_event()

func _print(text: String, at: Vector2, pixels: int, color: Color, width: float = -1, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(FONT, at, text, align, width, pixels, color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), palette.paper)
	if _reading:
		var story: Dictionary = _stories[_selected]
		draw_rect(Rect2(0, 0, size.x, 24), palette.header)
		_print(_model.get_message_category(story), Vector2(6, 16), 12, palette.paper, 88)
		_print(_date(story), Vector2(94, 16), 10, palette.marker, 38, HORIZONTAL_ALIGNMENT_RIGHT)
		draw_rect(Rect2(6, 27, size.x - 12, 1), palette.ink)
	else:
		_print("电讯目录", Vector2(7, 24), 22, palette.ink)
		var pages := ceili(float(_stories.size()) / PAGE_SIZE)
		if pages > 0:
			_print("%d/%d" % [1 + floori(float(_selected) / PAGE_SIZE), pages], Vector2(100, 23), 12, palette.on_paper, 31, HORIZONTAL_ALIGNMENT_RIGHT)
		draw_rect(Rect2(6, 30, size.x - 12, 2), palette.ink)
		draw_rect(Rect2(6, 34, size.x - 12, 1), palette.ink)
		if _stories.is_empty():
			_print("暂无新闻", Vector2(9, 72), 12, palette.on_paper)
		for slot in PAGE_SIZE:
			var index := _index_start() + slot
			if index < _stories.size(): _draw_entry(index, ROW_TOP + slot * ROW_HEIGHT)
	# Small perforations give the page a paper edge without touching any text.
	for x in range(3, int(size.x) - 1, 7):
		draw_rect(Rect2(x, size.y - 2, 3, 2), palette.ink)

func _draw_entry(index: int, top: int) -> void:
	var selected := index == _selected
	var foreground := palette.paper if selected else palette.ink
	var secondary := palette.marker if selected else palette.on_paper
	var story: Dictionary = _stories[index]
	if selected: draw_rect(Rect2(3, top, size.x - 6, ROW_HEIGHT - 1), palette.header)
	_print(_model.get_message_category(story), Vector2(8, top + 13), 11, secondary, 87)
	_print(_date(story), Vector2(93, top + 13), 10, secondary, 36, HORIZONTAL_ALIGNMENT_RIGHT)
	var title := _headline(story)
	# Keep the two-line excerpt inside the row; the reader always gets the full text.
	if title.length() > 20: title = title.left(19) + "…"
	draw_multiline_string(FONT, Vector2(8, top + 33), title, HORIZONTAL_ALIGNMENT_LEFT,
			size.x - 16, 12, 2, foreground, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
	draw_rect(Rect2(6, top + ROW_HEIGHT - 1, size.x - 12, 1), palette.on_paper)
