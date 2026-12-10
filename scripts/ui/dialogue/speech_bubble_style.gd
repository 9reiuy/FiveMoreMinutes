extends Resource
## Shared appearance of speaker-anchored captions, dialogue, and reception hints.

@export_group("Text")
@export_range(6, 40, 1) var font_size := 14
@export var text_color := Color.WHITE
@export var outline_color := Color(0, 0, 0, 0.9)
@export_range(0, 8, 1) var outline_size := 1

@export_group("Panel")
@export var panel_color := Color(0.012, 0.015, 0.020, 0.84)
@export var halftone_color := Color(0.72, 0.76, 0.80, 0.34)
@export var minimum_size := Vector2(72, 32)
@export_range(32, 640, 1) var maximum_width := 220.0
@export_range(0, 48, 1) var horizontal_padding := 16.0
@export_range(0, 48, 1) var top_padding := 7.0
@export_range(0, 48, 1) var bottom_padding := 8.0
@export var timer_color := Color(0.72, 0.77, 0.82, 0.34)

@export_group("Speaker placement")
@export_range(0, 64, 1) var space_above := 14.0
@export_range(0, 64, 1) var space_below := 24.0

@export_group("Fade")
@export_range(0.0, 2.0, 0.01) var fade_in_seconds := 0.18
@export_range(0.0, 2.0, 0.01) var fade_out_seconds := 0.18
