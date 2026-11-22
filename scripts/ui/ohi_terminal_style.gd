extends RefCounted
## The employee terminal and the loading display use the same phosphor, type and company mark.

const SIZE := Vector2i(640, 360)
const CORE := Color("#6BFF9E")
const BRIGHT := Color("#28FF7A")
const FILL := Color("#22E66E")
const DIM := Color("#1A8C47")
const LOGO := """  ██████╗  ██╗    ██╗██╗
██╔═══██╗██║    ██║██║
██║      ██║███████║██║
██║      ██║██╔══██║██║
╚██████╔╝██║    ██║██║
  ╚═════╝  ╚═╝    ╚═╝╚═╝"""
const SOURCE_FONT: FontFile = preload("res://assets/fonts/fusion_pixel/fusion-pixel-12px-proportional-zh_hans.ttf")

static var _font: FontFile


static func pixel_font() -> FontFile:
	if _font == null:
		_font = SOURCE_FONT.duplicate() as FontFile
		_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_font.hinting = TextServer.HINTING_NORMAL
		_font.multichannel_signed_distance_field = false
		_font.keep_rounding_remainders = false
		_font.oversampling = 1.0
	return _font
