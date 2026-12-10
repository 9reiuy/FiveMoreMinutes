class_name CinematicLetterboxStyle
extends Resource

## Dimensions are in logical canvas pixels and durations are in seconds.
@export_range(0, 180, 1, "or_greater", "suffix:px") var bar_height := 72.0
@export var bar_color := Color(0.012, 0.015, 0.02, 1.0)
@export_range(0.0, 5.0, 0.01, "or_greater", "suffix:s") var enter_seconds := 0.60
@export_range(0.0, 5.0, 0.01, "or_greater", "suffix:s") var exit_seconds := 0.80
@export_range(0.0, 5.0, 0.01, "or_greater", "suffix:s") var quick_seconds := 0.28
