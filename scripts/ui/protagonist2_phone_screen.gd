extends "res://scripts/ui/preview/no_signal_silver_phone_screen.gd"
## Violet handset menus and the player-two standby cover.

const VIOLET_CHROME := {
	"title": [Color("#291556"), Color("#6233a4"), Color("#3d1e70")],
	"selection": [Color("#432479"), Color("#784bb0"), Color("#512b86")],
	"footer": [Color("#2b1858"), Color("#653a9b"), Color("#36195f")],
	"footer_rim": Color("#b597dd"),
	"footer_focus": Color("#dac7f2"),
	"menu_count": Color("#dec6f8"),
	"menu_chevron": Color("#c3addf"),
	"menu_rule": Color("#654585", 0.65),
}

class VioletChat extends "res://scripts/ui/preview/receiver_chat.gd":
	func _ready() -> void:
		super()
		composer.add_theme_color_override("font_placeholder_color", Color("#c0a6d6"))

func _init() -> void:
	super()
	apps_model.chat_owner = "p2"
	palette = preload("res://scripts/ui/protagonist2_phone_palette.tres")
	_chrome = VIOLET_CHROME
	_cover_artwork = palette.wallpaper
	_cover_rect = Rect2(8, 69, 132, 132)
	_cover_clock_fill = PackedColorArray([Color("#251333"), Color("#352057"), Color.BLACK, Color.BLACK])
	_cover_ring = Color("#684588")
	_cover_small_text = Color("#dfc2ec")

func get_lcd_layout_size() -> Vector2:
	return SCREEN_SIZE

func _standby_notice_rect() -> Rect2:
	return Rect2(26, 3, 96, 17)

func _create_chat_ui() -> CHAT_UI:
	var chat := VioletChat.new()
	chat.palette = palette
	return chat
