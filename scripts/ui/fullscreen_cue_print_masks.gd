extends SubViewport
## Two alpha masks in a single 2D target. Draw only when the text or style changes.

const GLYPHS := preload("res://scripts/ui/fullscreen_cue_glyphs.gd")
const STYLE := preload("res://scripts/ui/fullscreen_cue_print_style.gd")
const PANEL_SIZE := Vector2i(1280, 720)
const RED_FONT_SIZE := 320

var _red := Node2D.new()
var _white := GLYPHS.new()
var _glow := GLYPHS.new()
var _red_lines: Array[TextLine] = []
var _red_origins := PackedVector2Array()
var _message := ""
var _red_message := ""
var _font_layout: Array = []


func _ready() -> void:
	size = Vector2i(PANEL_SIZE.x, PANEL_SIZE.y * 2)
	transparent_bg = true
	disable_3d = true
	gui_disable_input = true
	canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_red)
	_red.draw.connect(_draw_red)
	for glyphs: Control in [_glow, _white]:
		add_child(glyphs)
		glyphs.position = Vector2(0, PANEL_SIZE.y)
		glyphs.size = Vector2(PANEL_SIZE)
		glyphs.mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_lettering(message: String, style: STYLE, red_message: String = "") -> void:
	var effective_red := message if red_message.strip_edges().is_empty() else red_message.strip_edges()
	var layout := [style.red_font.get_rids(), style.white_font.get_rids(), style.red_width, style.red_height]
	if message == _message and effective_red == _red_message and layout == _font_layout:
		return
	_message = message
	_red_message = effective_red
	_font_layout = layout
	var lines := message.split("\n")
	_fit_red(effective_red.split("\n"), style)

	var white_size := clampi(floori(PANEL_SIZE.y * 0.36 / float(lines.size())), 8, 245)
	var widest := 0.0
	for line in lines:
		widest = maxf(widest, style.white_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, white_size).x)
	if widest > PANEL_SIZE.x * 0.64:
		white_size = maxi(8, floori(white_size * PANEL_SIZE.x * 0.64 / widest))
	_white.configure(style.white_font, message, white_size, Color.WHITE, false)
	_glow.configure(style.white_font, message, white_size, Color.WHITE, true)
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _fit_red(lines: PackedStringArray, style: STYLE) -> void:
	_red_lines.clear()
	_red_origins.clear()
	var text_server := TextServerManager.get_primary_interface()
	var bounds := Rect2()
	var advance_y := 0.0
	for text in lines:
		var line := TextLine.new()
		line.add_string(text, style.red_font, RED_FONT_SIZE, "zh_CN")
		var top_left := Vector2(-line.get_line_width() * 0.5, advance_y)
		_red_lines.append(line)
		_red_origins.append(top_left)
		var baseline := top_left + Vector2(0.0, line.get_line_ascent())
		for glyph in text_server.shaped_text_get_glyphs(line.get_rid()):
			var font_rid: RID = glyph.font_rid
			if font_rid.is_valid() and glyph.index > 0:
				var slot := Vector2i(glyph.font_size, 0)
				text_server.font_render_glyph(font_rid, slot, glyph.index)
				var dimensions := text_server.font_get_glyph_size(font_rid, slot, glyph.index)
				if dimensions.x > 0.0 and dimensions.y > 0.0:
					var offset := text_server.font_get_glyph_offset(font_rid, slot, glyph.index)
					var ink := Rect2(baseline + Vector2(glyph.offset) + offset, dimensions)
					bounds = bounds.merge(ink) if bounds.has_area() else ink
			baseline.x += glyph.advance * glyph.repeat
		advance_y += style.red_font.get_height(RED_FONT_SIZE)

	# Fit the actual ink, excluding the typeface's ascender and descender space.
	var target := Vector2(PANEL_SIZE) * Vector2(style.red_width, style.red_height)
	_red.scale = target / bounds.size if bounds.has_area() else Vector2.ONE
	_red.scale.x = minf(_red.scale.x, _red.scale.y * 0.76)
	_red.position = Vector2(PANEL_SIZE) * 0.5 - bounds.get_center() * _red.scale
	_red.queue_redraw()


func _draw_red() -> void:
	for i in _red_lines.size():
		_red_lines[i].draw(_red.get_canvas_item(), _red_origins[i], Color.WHITE)
