class_name PixelActorAppearance
extends Resource
## A registered 48-pixel character sheet, its lower-body frames, and their contact contours.
@export var body_atlas: Texture2D
@export var step_atlas: Texture2D
@export var contours: Script
@export var emotion_atlas: Texture2D
@export var emotion_contours: Script
@export_range(0, 255) var atlas_row := 0
## Source-pixel offsets from the common left/right glove sockets.
@export var left_glove_offset := Vector2.ZERO
@export var right_glove_offset := Vector2.ZERO

func is_registered() -> bool:
	if not body_atlas or not step_atlas or not contours:
		return false
	var tables := contours.get_script_constant_map()
	return (body_atlas.get_width() >= 288 and body_atlas.get_height() >= 48 * (atlas_row + 1)
			and step_atlas.get_width() >= 1872 and step_atlas.get_height() >= 34 * (atlas_row + 1)
			and tables.has("CONTOURS") and tables.CONTOURS.size() > atlas_row
			and tables.has("STEP_CONTOURS") and tables.STEP_CONTOURS.size() > atlas_row * 2 + 1)
