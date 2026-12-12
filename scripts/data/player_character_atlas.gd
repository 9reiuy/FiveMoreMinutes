extends RefCounted
## Artist-authored upper-body, limb and hair crops for the player.
const ART: Texture2D = preload("res://art/Dream/dream_chr_32x32.png")
enum Facing { RIGHT, DOWN_RIGHT, DOWN, DOWN_LEFT, LEFT, UP_LEFT, UP, UP_RIGHT }
const UPPER_CELLS: Array[Vector2i] = [Vector2i(6,0),Vector2i(5,0),Vector2i(4,0),Vector2i(3,0),Vector2i(2,0),Vector2i(3,4),Vector2i(4,4),Vector2i(5,4)]
const BANGS_REGION := Rect2(46,43,4,11)
const LEFT_HAND_REGION := Rect2(37,16,5,4)
const RIGHT_HAND_REGION := Rect2(52,16,5,4)
const UPPER_ORIGIN := Vector2(-16,-17)
# Match the assembled reference at column 1: one-pixel upper/foot offset.
const FRINGE_LEFT_ROOT := Vector2(20,14)
const FRINGE_RIGHT_ROOT := Vector2(12,14) # Legacy whole-card fallback only.
const TORSO_CENTER := Vector2(16,25)
# Top-left pixel of the two 5 x 4 palms on the corresponding 32 px upper cell.
# Down-left is the assembled sprite in column zero. At the side, the nearer
# palm hangs lower and the far palm overlaps the torso.
const RESTING_HANDS := [
	Vector4(15,24,17,26), Vector4(8,25,23,25), Vector4(6,25,20,25), Vector4(4,25,19,25),
	Vector4(10,26,12,24), Vector4(10,25,21,26), Vector4(8,25,20,25), Vector4(6,26,17,25),
]
const TWIN_RESTING_HANDS := [
	Vector4(8,24,23,24), Vector4(8,24,23,24), Vector4(6,24,21,24), Vector4(4,24,19,24),
	Vector4(4,24,19,24), Vector4(6,25,20,26), Vector4(7,25,20,25), Vector4(7,26,21,25),
]

## Second atlas: [source rect, top-left on the upper body, relative draw order].
const TWINTAIL_DOWN_LEFT := [
	[Rect2(36, 44, 3, 19), Vector2(4, 14), -1],
	[Rect2(57, 42, 4, 22), Vector2(25, 12), 1],
]
const TWINTAIL_DOWN := [
	[Rect2(37, 70, 3, 15), Vector2(5, 15), -1],
	[Rect2(56, 70, 3, 16), Vector2(24, 15), -1],
]
const TWINTAIL_UP_LEFT := [
	[Rect2(34, 106, 5, 20), Vector2(2, 10), 1],
	[Rect2(57, 106, 5, 21), Vector2(25, 10), -1],
]
const TWINTAIL_UP := [
	[Rect2(34, 138, 5, 20), Vector2(2, 10), 1],
	[Rect2(57, 138, 5, 21), Vector2(25, 10), 1],
]

static func resting_hands(index: int, twintails: bool) -> Vector4:
	return TWIN_RESTING_HANDS[index] if twintails else RESTING_HANDS[index]

static func palm_behind_coat(index: int, left: bool) -> bool:
	if index == Facing.UP: return true
	if index in [Facing.RIGHT, Facing.UP_RIGHT]: return left
	if index in [Facing.LEFT, Facing.UP_LEFT]: return not left
	return false

static func facing(direction: Vector2) -> int:
	return posmod(roundi(direction.angle()/(PI*.25)),8)
static func is_back(index: int) -> bool: return index in [Facing.UP_LEFT,Facing.UP,Facing.UP_RIGHT]
static func has_bangs(index: int) -> bool:
	return index>=Facing.RIGHT and index<=Facing.UP_RIGHT
static func bangs_root(index: int) -> Vector2:
	match index:
		Facing.LEFT: return Vector2(14,14)
		Facing.DOWN: return Vector2(23,14)
		Facing.RIGHT: return Vector2(10,14)
		Facing.DOWN_RIGHT: return Vector2(26,14)
		Facing.UP_LEFT: return Vector2(25,15)
		Facing.UP: return Vector2(24,15)
		Facing.UP_RIGHT: return Vector2(22,15)
		_: return FRINGE_LEFT_ROOT
static func bangs_mirrored(index: int) -> bool:
	return index==Facing.RIGHT
static func bangs_layer(index: int) -> int:
	return -1 if index in [Facing.RIGHT,Facing.UP_LEFT,Facing.UP,Facing.UP_RIGHT] else 1
static func art_facing(index: int, twintails: bool) -> int:
	index = posmod(index, 8)
	if twintails:
		if index == Facing.LEFT:
			return Facing.DOWN_LEFT
		if index == Facing.RIGHT:
			return Facing.DOWN_RIGHT
	return index

static func twintail_parts(index: int) -> Array[Dictionary]:
	index = art_facing(index, true)
	var authored: Array
	match index:
		Facing.DOWN_LEFT, Facing.DOWN_RIGHT: authored = TWINTAIL_DOWN_LEFT
		Facing.UP_LEFT, Facing.UP_RIGHT: authored = TWINTAIL_UP_LEFT
		Facing.UP: authored = TWINTAIL_UP
		_: authored = TWINTAIL_DOWN
	var mirrored := index == Facing.DOWN_RIGHT or index == Facing.UP_RIGHT
	var result: Array[Dictionary] = []
	for strand in authored:
		var region: Rect2 = strand[0]
		var offset: Vector2 = strand[1]
		if mirrored:
			offset.x = 32.0 - offset.x - region.size.x
		result.append({"region": region, "offset": offset, "layer": strand[2], "mirrored": mirrored})
	return result

static func upper_region(index: int,blink: int=0, twintails := false) -> Rect2:
	index = art_facing(index, twintails)
	var cell := UPPER_CELLS[index]
	return Rect2(cell.x*32,(cell.y+(0 if is_back(index) else clampi(blink,0,2)))*32,32,32)

static func speech_region(index: int) -> Rect2:
	var cell := UPPER_CELLS[art_facing(index, true)]
	return Rect2(cell.x * 32, 3 * 32, 32, 32)

# Per-view painted hem centres differ; never move the actor/collision to compensate.
static func foot_offset(index: int, twintails := false) -> Vector2:
	if twintails:
		match art_facing(index, true):
			Facing.DOWN_LEFT, Facing.UP_LEFT: return Vector2(-1, 0)
			Facing.DOWN_RIGHT: return Vector2(2, 0)
			Facing.UP_RIGHT: return Vector2(1, 0)
			_: return Vector2.ZERO
	match index:
		Facing.RIGHT, Facing.DOWN_RIGHT, Facing.UP_LEFT: return Vector2(3,0)
		Facing.UP: return Vector2(2,0)
		Facing.DOWN: return Vector2.RIGHT
		_: return Vector2.ZERO

# The side-view coat is narrower. Tuck the trailing shoe beneath its hem.
static func standing_foot_adjustment(index: int, left: bool, twintails := false) -> Vector2:
	if twintails:
		return Vector2.ZERO
	if index == Facing.RIGHT and left:
		return Vector2(2, 0)
	if index == Facing.LEFT and not left:
		return Vector2(-2, 0)
	return Vector2.ZERO

static func foot_region(back: bool,left: bool, twintails := false) -> Rect2:
	if twintails:
		return Rect2(74 if left else 80, 140 if back else 107, 5, 9)
	return Rect2(43 if left else 48,140 if back else 76,4,9)

static func texture(region: Rect2, art: Texture2D = ART) -> AtlasTexture:
	var result := AtlasTexture.new()
	result.atlas = art
	result.region = region
	return result

static func frames(index: int, art: Texture2D = ART) -> Array[Texture2D]:
	var result: Array[Texture2D] = []
	for blink in (1 if is_back(index) else 3):
		result.append(texture(upper_region(index, blink, art != ART), art))
	return result
