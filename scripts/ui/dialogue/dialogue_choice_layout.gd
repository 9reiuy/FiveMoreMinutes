extends Resource
## Measurements are in the 640×360 story canvas. Insets are relative to the supplied safe frame.

const DEFAULT_SLIDE_SECONDS := 0.25

@export var min_width := 168.0
@export var max_width := 268.0
@export var row_height := 23.0
@export var row_gap := 4
@export var right_inset := 12.0
@export var top_inset := 58.0
@export var bottom_inset := 76.0
@export var framed_bottom_inset := 76.0
@export var label_left := 22.0
@export var label_right := 55.0
@export var extra_text_padding := 0.0
@export var font_size := 12
@export var slide_seconds := DEFAULT_SLIDE_SECONDS
@export var fade_ratio := 0.78
@export var slide_overshoot := 10.0
@export var accent := Color(0.91, 0.97, 0.95)
@export var selected_text := Color("d9f6ec")
@export var idle_text := Color("d6dde0")
@export var number_choices := false
@export var play_navigation_sound := true
@export var manage_mouse_visibility := true
@export var ignore_time_scale := true
