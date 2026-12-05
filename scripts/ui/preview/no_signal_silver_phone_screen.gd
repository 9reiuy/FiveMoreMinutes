extends "res://scripts/ui/preview/no_signal_phone_screen.gd"
## Standby art and dimmed directory, with the silver handset's blue defaults.

const COMPUTER := preload("res://assets/ui/wallpapers/no_signal_halftone_computer.png")
const WEEKDAYS := ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]

var _cover_artwork: Texture2D = COMPUTER
var _cover_rect := Rect2(7, 76, 134, 135)
var _cover_clock_fill := PackedColorArray([Color("#10263c"), Color("#18365a"), Color.BLACK, Color.BLACK])
var _cover_ring := Color("#295379")
var _cover_small_text := Color("#bad5ed")

func _ready() -> void:
	super()
	var art := _wallpaper as TextureRect
	art.texture = _cover_artwork
	art.position = _cover_rect.position
	art.size = _cover_rect.size
	art.show_behind_parent = false

func _standby_notice_rect() -> Rect2:
	return Rect2(12, _footer_top() - 27, 124, 19)

func _draw_page_background() -> void:
	if _page != &"menu":
		super()
		return
	draw_rect(Rect2(Vector2.ZERO, get_lcd_layout_size()), Color.BLACK)
	draw_texture_rect(_cover_artwork, _cover_rect, false, Color(0.42, 0.42, 0.42))

func _draw_directory() -> void:
	_draw_directory_rows(true)

func _draw_standby(status: Dictionary) -> void:
	var lcd := get_lcd_layout_size()
	draw_rect(Rect2(Vector2.ZERO, lcd), Color.BLACK)
	draw_polygon(PackedVector2Array([
		Vector2.ZERO, Vector2(lcd.x, 0), Vector2(lcd.x, _cover_rect.position.y), Vector2(0, _cover_rect.position.y),
	]), _cover_clock_fill)
	for radius in [12.0, 18.0, 25.0, 32.0]:
		draw_arc(Vector2(lcd.x - 8, 37), radius, PI * 0.48, PI * 1.59, 36, _cover_ring, 0.8, true)

	_signal(Vector2(7, 4))
	_cell(Vector2(129, 6), float(status.battery))
	var weekday := int(status.get("weekday_index", apps_model.profile.get("weekday_index", -1)))
	if weekday >= 0:
		draw_string(SMALL, Vector2(0, 29), WEEKDAYS[weekday % WEEKDAYS.size()], HORIZONTAL_ALIGNMENT_CENTER, lcd.x, 11, _cover_small_text)
	draw_string(ThemeDB.fallback_font, Vector2(6, 66), str(status.time), HORIZONTAL_ALIGNMENT_CENTER, lcd.x - 12, 42, FACE)

	var alert := _alert_app()
	if not alert.is_empty():
		var count := apps_model.get_chat_unread_count() if alert == &"comms" else apps_model.get_unread_count()
		var label := "%d 条未读%s" % [count, "消息" if alert == &"comms" else "新闻"]
		var notice := _standby_notice_rect()
		var baseline := Vector2(notice.position.x, notice.position.y + 13)
		draw_string(SMALL, baseline, label, HORIZONTAL_ALIGNMENT_CENTER, notice.size.x, 10, _cover_small_text)
