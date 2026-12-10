extends RefCounted

## Print the outline of each figure with fixed-pitch punctuation from the
## employee terminal's Fusion Pixel font. Coordinates are in character cells.
const Style := preload("res://scripts/ui/ohi_terminal_style.gd")
const FONT_SIZE := 12
const CELL := Vector2i(8, 12)
const GRID := Vector2i(20, 24)
const MARKS := "#+=-|/:\\"
const CONTOURS := [
	# Zero has the thin diagonal of the employee terminal's slashed zero.
	"M3 0H14L17 3V21L14 24H3L0 21V3Z M4 4.8L4.9 3.7H12.2L13.1 4.8V19.3L12.1 20.3H4.9L4 19.3Z M4 16L13.1 6.8V9.1L4 18.3Z",
	"M3 5.2L8.4 0H11.9V20.5H16V24H3.2V20.5H7.9V5.6L3 9.4Z",
	"M0 3.2L3.1 0H13.8L17 3.1V10L4.6 20.4H17V24H0V20.3L13 8.9V4.8L12 3.7H4.8L3.8 4.7V7H0Z",
	"M0 0H13.7L17 3.2V9.8L14.7 12L17 14.3V20.8L13.7 24H0V20.4H12.1L13.2 19.3V15.7L11.6 14H4.7V10.4H11.6L13.2 8.9V4.7L12.2 3.6H0Z",
	"M10.5 0H14.2V14.2H17.4V17.8H14.2V24H10.4V17.8H0V14.4Z M3.9 14.2H10.4V5.4Z",
	"M0 0H16.8V3.6H3.8V9.6H13.5L17 13.1V20.6L13.6 24H0V20.4H12L13.2 19.2V14.8L11.7 13.3H0Z",
	"M3.4 0H15.9V3.6H5L3.9 4.7V9.4H13.6L17 12.8V20.7L13.7 24H3.2L0 20.8V3.4Z M3.9 13V19.3L5 20.4H12.1L13.2 19.3V14.3L12 13Z",
	"M0 0H17V3.8L7.2 24H2.8L12.7 3.7H0Z",
	"M3.2 0H13.8L17 3.2V9.8L14.8 12L17 14.2V20.8L13.8 24H3.2L0 20.8V14.2L2.2 12L0 9.8V3.2Z M4 4.6V8.7L5.4 10.3H11.6L13 8.8V4.6L12 3.6H5Z M5.4 13.8L4 15.2V19.4L5 20.4H12L13 19.4V15.2L11.6 13.8Z",
	"M3.3 0H13.7L17 3.3V20.6L13.6 24H1V20.4H12L13.1 19.3V14.5H3.4L0 11.1V3.3Z M3.8 4.7V9.8L5 10.9H13.1V4.7L12 3.6H4.9Z",
	# Two open counters and one continuous slash share the digits' type pitch.
	"M1.1 0H4.3L5.4 1.1V4.3L4.3 5.4H1.1L0 4.3V1.1Z M1.65 1.6V3.8H3.8V1.6Z M10.7 0H13.2L3.4 14H1Z M9.7 8.6H12.9L14 9.7V12.9L12.9 14H9.7L8.6 12.9V9.7Z M10.25 10.2V12.4H12.4V10.2Z",
]

static var _atlas: ImageTexture


static func get_atlas() -> ImageTexture:
	if _atlas != null:
		return _atlas
	var font := Style.pixel_font()
	var stamps := {}
	for character in MARKS:
		stamps[character] = _print_cell(font, character)

	var tile := GRID * CELL
	var sheet := Image.create_empty(tile.x * CONTOURS.size(), tile.y, false, Image.FORMAT_LA8)
	for index in CONTOURS.size():
		var mask := Image.new()
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d"><path fill="white" fill-rule="evenodd" d="%s"/></svg>' % [GRID.x, GRID.y, CONTOURS[index]]
		if mask.load_svg_from_string(svg, 4.0) != OK:
			push_error("Could not rasterize percent figure %d" % index)
			return null
		mask.resize(GRID.x, GRID.y, Image.INTERPOLATE_LANCZOS)
		for y in GRID.y:
			for x in GRID.x:
				var mark := _mark_at(mask, x, y)
				if not mark.is_empty():
					var pos := Vector2i(index * tile.x + x * CELL.x, y * CELL.y)
					sheet.blit_rect(stamps[mark], Rect2i(Vector2i.ZERO, CELL), pos)
	sheet.generate_mipmaps()
	_atlas = ImageTexture.create_from_image(sheet)
	return _atlas


static func _print_cell(font: FontFile, character: String) -> Image:
	var size := Vector2i(FONT_SIZE, 0)
	var glyph := font.get_glyph_index(FONT_SIZE, character.unicode_at(0), 0)
	font.render_glyph(0, size, glyph)
	var texture := font.get_texture_image(0, size, font.get_glyph_texture_idx(0, size, glyph))
	var region := Rect2i(font.get_glyph_uv_rect(0, size, glyph))
	var advance := font.get_glyph_advance(0, FONT_SIZE, glyph)
	var origin := Vector2i(floori((CELL.x - advance.x) * 0.5), 10)
	var offset := Vector2i(font.get_glyph_offset(0, size, glyph))
	var cell := Image.create_empty(CELL.x, CELL.y, false, Image.FORMAT_LA8)
	cell.blit_rect(texture, region, origin + offset)
	return cell


static func _mark_at(mask: Image, x: int, y: int) -> String:
	var ink := mask.get_pixel(x, y).a
	if ink < 0.25:
		return ""
	if ink >= 0.78:
		return "#"
	var dx := _coverage(mask, x + 1, y) - _coverage(mask, x - 1, y)
	var dy := _coverage(mask, x, y + 1) - _coverage(mask, x, y - 1)
	if absf(dx) > 0.23 and absf(dy) > 0.23:
		return "/" if dx * dy > 0.0 else "\\"
	if absf(dy) > 0.36:
		return "-" if ink < 0.57 else "="
	if absf(dx) > 0.36:
		return ":" if ink < 0.54 else "|"
	return "+"


static func _coverage(mask: Image, x: int, y: int) -> float:
	if x < 0 or y < 0 or x >= mask.get_width() or y >= mask.get_height():
		return 0.0
	return mask.get_pixel(x, y).a
