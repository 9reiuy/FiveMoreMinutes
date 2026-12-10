extends Sprite2D
## The portrait lives in the character atlas. The first 48 columns of the
## effects sheet are placement references; the playable cells start at x=48.
signal playback_finished

const CHARACTER_ATLAS := preload("res://scripts/data/player_character_atlas.gd")
const DEFAULT_EFFECTS := preload("res://art/Dream/效果.png")
const MAIN_ATLAS := preload("res://art/Dream/dream_chr_32x32.png")
const TWINTAIL_ATLAS := preload("res://art/Dream/dream_chr2_32x32.png")
const NAMES: Array[String] = ["开心", "无语", "惊吓", "生气", "闪亮", "激动", "委屈"]
const MAIN_NAMES: Array[String] = ["无语", "惊吓", "闭眼", "生气"]
enum MainExpression { SPEECHLESS, STARTLED, EYES_CLOSED, ANGRY }
enum TwintailExpression { HAPPY, SPEECHLESS, SHOCKED, ANGRY, SPARKLE, FIERCE, TEARY }
enum FxRow { HAPPY = 0, GLOOM = 1, NONE = -1, ANGRY = 3, SPARKLE = 4, FIERCE = 5, SIGH = 6 }
const MAIN_EFFECT_ROWS: Array[int] = [1, -1, 6, 3]
const TWINTAIL_EFFECT_ROWS: Array[int] = [0, 1, -1, 3, 4, 5, 6]
const MAIN_FACE_X := 256
const TWINTAIL_FACE_X := 224
const EFFECT_X := 48
const CELL := 32
const FRAME_ORDER: Array[int] = [0, 1, 2, 3, 2, 1]
# Cumulative end times keep each cel's hold the same in both directions.
const FRAME_END_TIMES: Array[float] = [0.10, 0.20, 0.36, 0.52, 0.68, 0.78]
const EFFECT_ANCHORS: Array[Vector2] = [
	Vector2(-15, -10), Vector2(9, -5), Vector2.ZERO, Vector2(12, -10),
	Vector2(0, -7), Vector2(-19, -9), Vector2(-14, -9),
]

var expression_row := -1
var _effect_row := -1
var _frame := -1
var _elapsed := 0.0
var _loops := true
var _effect_rows: Array[int] = []
var _faces: Array[Texture2D] = []


static func names_for(twintails: bool) -> Array[String]:
	return NAMES if twintails else MAIN_NAMES


static func resolve_row(key: Variant, twintails: bool) -> int:
	if key is int:
		var count := TWINTAIL_EFFECT_ROWS.size() if twintails else MAIN_EFFECT_ROWS.size()
		var idx := int(key)
		return idx if idx >= 0 and idx < count else -1
	var normalized := str(key).strip_edges().to_lower()
	if normalized.is_empty() or normalized in ["neutral", "normal", "none", "clear", "reset", "-1"]:
		return -1
	if normalized.is_valid_int():
		return resolve_row(normalized.to_int(), twintails)
	if twintails:
		match normalized:
			"happy", "smile", "grin", "cheer": return TwintailExpression.HAPPY
			"speechless", "gloom", "awkward", "sweat": return TwintailExpression.SPEECHLESS
			"shocked", "startled", "surprised", "panic": return TwintailExpression.SHOCKED
			"angry", "annoyed", "glare": return TwintailExpression.ANGRY
			"sparkle", "excited", "shine", "star": return TwintailExpression.SPARKLE
			"fierce", "smirk", "intense", "bold", "fired_up": return TwintailExpression.FIERCE
			"teary", "sad", "sigh", "plea", "worried": return TwintailExpression.TEARY
			"eyes_closed", "closed": return TwintailExpression.HAPPY
	else:
		match normalized:
			"speechless", "gloom", "awkward", "sweat": return MainExpression.SPEECHLESS
			"shocked", "startled", "surprised", "panic": return MainExpression.STARTLED
			"eyes_closed", "closed", "sigh", "tired", "sad", "teary": return MainExpression.EYES_CLOSED
			"angry", "annoyed", "glare", "fierce": return MainExpression.ANGRY
			"happy", "sparkle", "excited": return MainExpression.EYES_CLOSED
	return -1


static func resolve_fx_row(key: Variant) -> int:
	if key is int:
		var idx := int(key)
		return idx if idx >= 0 and idx < EFFECT_ANCHORS.size() and idx != 2 else -1
	var normalized := str(key).strip_edges().to_lower()
	if normalized.is_empty() or normalized in ["neutral", "normal", "none", "clear", "reset", "-1"]:
		return -1
	if normalized.is_valid_int():
		return resolve_fx_row(normalized.to_int())
	match normalized:
		"happy", "smile", "grin", "cheer": return FxRow.HAPPY
		"gloom", "speechless", "awkward", "lines": return FxRow.GLOOM
		"angry", "annoyed", "vein", "snap": return FxRow.ANGRY
		"sparkle", "excited", "shine", "star": return FxRow.SPARKLE
		"fierce", "alert", "panic", "bolt", "startled", "shocked": return FxRow.FIERCE
		"sigh", "teary", "sleepy", "sweat", "tired", "sad", "plea": return FxRow.SIGH
	return -1


static func face_texture_for(row: int, twintails := true, character_sheet: Texture2D = null) -> Texture2D:
	var count := TWINTAIL_EFFECT_ROWS.size() if twintails else MAIN_EFFECT_ROWS.size()
	if row < 0 or row >= count:
		return null
	var sheet := character_sheet if character_sheet != null else (TWINTAIL_ATLAS if twintails else MAIN_ATLAS)
	var face_x := TWINTAIL_FACE_X if twintails else MAIN_FACE_X
	return CHARACTER_ATLAS.texture(Rect2(face_x, row * CELL, CELL, CELL), sheet)


func configure(character_sheet: Texture2D, effects_sheet: Texture2D, twintails := true) -> void:
	var face_x := TWINTAIL_FACE_X if twintails else MAIN_FACE_X
	_effect_rows = TWINTAIL_EFFECT_ROWS if twintails else MAIN_EFFECT_ROWS
	for row in _effect_rows.size():
		_faces.append(CHARACTER_ATLAS.texture(Rect2(face_x, row * CELL, CELL, CELL), character_sheet))
	texture = effects_sheet
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	centered = false
	region_enabled = true
	region_filter_clip_enabled = true
	z_index = 2
	hide()
	set_process(false)


func select(row: int, loop := true, fx_override: int = -2) -> void:
	expression_row = row if row >= 0 and row < _faces.size() else -1
	if fx_override >= -1:
		_effect_row = fx_override if fx_override >= 0 and fx_override < EFFECT_ANCHORS.size() and fx_override != 2 else -1
	else:
		_effect_row = _effect_rows[expression_row] if expression_row >= 0 else -1
	_loops = loop
	visible = _effect_row >= 0
	set_process(visible or (expression_row >= 0 and not _loops))
	_elapsed = 0.0
	_frame = -1
	if visible:
		position = EFFECT_ANCHORS[_effect_row]
		_show_frame(0)


func face_texture() -> Texture2D:
	return _faces[expression_row] if expression_row >= 0 else null


func _process(delta: float) -> void:
	_elapsed += delta
	var duration: float = FRAME_END_TIMES.back()
	if not _loops and _elapsed >= duration:
		select(-1)
		playback_finished.emit()
		return
	if visible:
		_elapsed = fposmod(_elapsed, duration)
		var playback_step := FRAME_END_TIMES.bsearch(_elapsed, false)
		_show_frame(FRAME_ORDER[playback_step])


func _show_frame(index: int) -> void:
	if _frame != index:
		_frame = index
		region_rect = Rect2(EFFECT_X + index * CELL, _effect_row * CELL, CELL, CELL)
