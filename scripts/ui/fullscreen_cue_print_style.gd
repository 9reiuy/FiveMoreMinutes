extends ShaderMaterial
## Type and layout controls for a printable full-screen cue.

@export var red_font: Font
@export var white_font: Font
@export_range(0.30, 0.96, 0.01) var red_width := 0.86
@export_range(0.30, 0.96, 0.01) var red_height := 0.90
