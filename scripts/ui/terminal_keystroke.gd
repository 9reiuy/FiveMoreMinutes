extends RefCounted
## Measures the phosphor strike for one edit to a terminal line.

const SETTLE_SECONDS := 0.018
const PHOSPHOR_DECAY := 0.15
const BLOCK_SIZE := Vector2(7.0, 12.0)

var glyph_span := Vector2.ZERO
var caret_x := 0.0
var hold_seconds := 0.0
var age := 1.0


func strike(font: Font, font_size: int, previous: String, line: String, hold := SETTLE_SECONDS) -> void:
	var before := font.get_string_size(previous, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var after := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var gap := 0.0 if line.is_empty() else font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	glyph_span = Vector2(minf(before, after), maxf(before, after))
	caret_x = after + gap
	hold_seconds = hold
	age = 0.0


func advance(seconds: float) -> void:
	age = minf(age + seconds, 1.0)


func head_x() -> float:
	return maxf(glyph_span.x, glyph_span.y - 3.0) if age < hold_seconds else caret_x


func pulse() -> float:
	return maxf(1.0 - age / PHOSPHOR_DECAY, 0.0)
