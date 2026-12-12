extends Node2D
## Project the shared roll bones through the eight painted camera facings.
## Each part keeps its original texels; no whole-body animation frames are generated.
const ATLAS := preload("res://scripts/data/player_character_atlas.gd")
const RIG := preload("res://scripts/story/humanoid_spine.gd")
const UPPER_CENTER := Vector2(16,16)
const HIP := Vector2(2,1)
const KNEE := Vector2(2,4)
const LEG_ORIGINS := [Vector2(10,24), Vector2(15,24)]
const TWINTAIL_ORIGINS := [Vector2(10,28), Vector2(16,28)]

enum Cel { LOAD, PUSH, REACH, DIVE, LOWER, PALMS, TRANSFER, TUCK, BACK, HIP, FEET, RISE, GUARD, READY }
const FRAME_COUNT := Cel.READY + 1
const TOWARD_VIEWS := [
	ATLAS.Facing.DOWN, ATLAS.Facing.DOWN, ATLAS.Facing.DOWN_RIGHT, ATLAS.Facing.DOWN_RIGHT,
	ATLAS.Facing.DOWN_RIGHT, ATLAS.Facing.DOWN_RIGHT, ATLAS.Facing.UP_RIGHT, ATLAS.Facing.UP,
	ATLAS.Facing.UP, ATLAS.Facing.UP, ATLAS.Facing.UP_LEFT, ATLAS.Facing.DOWN_LEFT,
	ATLAS.Facing.DOWN, ATLAS.Facing.DOWN,
]
const AWAY_VIEWS := [
	ATLAS.Facing.UP, ATLAS.Facing.UP, ATLAS.Facing.UP_LEFT, ATLAS.Facing.UP_LEFT,
	ATLAS.Facing.UP_LEFT, ATLAS.Facing.UP_LEFT, ATLAS.Facing.DOWN_LEFT, ATLAS.Facing.DOWN,
	ATLAS.Facing.DOWN, ATLAS.Facing.DOWN, ATLAS.Facing.DOWN_RIGHT, ATLAS.Facing.UP_RIGHT,
	ATLAS.Facing.UP, ATLAS.Facing.UP,
]

static func source_facing(facing: int, index: int) -> int:
	if facing == ATLAS.Facing.DOWN:
		return TOWARD_VIEWS[index]
	if facing == ATLAS.Facing.UP:
		return AWAY_VIEWS[index]
	if index >= Cel.TUCK and index <= Cel.HIP:
		return ATLAS.Facing.UP_RIGHT if facing <= ATLAS.Facing.DOWN_RIGHT or facing == ATLAS.Facing.UP_RIGHT else ATLAS.Facing.UP_LEFT
	return facing

var head_pose := Transform2D.IDENTITY
var palms := PackedVector2Array([Vector2.ZERO,Vector2.ZERO])
var _outfit: Texture2D
var _twintails := false
var _body: Node2D
var _chest: Sprite2D
var _fringe: Sprite2D
var _thigh: Array[Sprite2D] = []
var _shin: Array[Sprite2D] = []
var _hulls: Dictionary[Rect2, PackedVector2Array] = {}
var _views: Dictionary[int, Array] = {}
var _facing := -1

func _part(sprite: Sprite2D, slot: StringName, depth: int) -> void:
	sprite.name = slot
	sprite.texture = _outfit
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	sprite.region_enabled = true
	sprite.region_filter_clip_enabled = true
	sprite.z_index = depth
	_body.add_child(sprite)

func bind(atlas: Texture2D) -> void:
	# The 3D capture matches children by name. Godot regenerates anonymous
	# @Node names when copying them, so each roll attachment needs a stable slot.
	_body = Node2D.new()
	_body.name = "Body"
	_chest = Sprite2D.new()
	_fringe = Sprite2D.new()
	_outfit = atlas
	_twintails = atlas != ATLAS.ART
	add_child(_body)
	_part(_chest, &"Chest", 0)
	_part(_fringe, &"Fringe", 1)
	_fringe.visible = not _twintails
	for i in 2:
		_thigh.append(Sprite2D.new())
		_shin.append(Sprite2D.new())
		_part(_thigh[i], &"LeftThigh" if i == 0 else &"RightThigh", -1)
		_part(_shin[i], &"LeftShin" if i == 0 else &"RightShin", -2)
	# Only the small original attachment outlines are measured on first use.
	var source := atlas.get_image()
	for view in 8:
		var rects: Array[Rect2] = [ATLAS.upper_region(view,0,_twintails),ATLAS.BANGS_REGION]
		for side in 2:
			var foot := ATLAS.foot_region(ATLAS.is_back(view),side==0,_twintails)
			rects.append(Rect2(foot.position,Vector2(foot.size.x,6)))
			rects.append(Rect2(foot.position+Vector2(0,3),foot.size-Vector2(0,3)))
		_views[view] = rects
		for rect in rects:
			if _hulls.has(rect): continue
			var points := PackedVector2Array()
			for y in int(rect.size.y):
				var first := int(rect.size.x)
				var last := -1
				for x in int(rect.size.x):
					if source.get_pixelv(Vector2i(rect.position)+Vector2i(x,y)).a > 0.05:
						first = mini(first,x)
						last = x
				if last >= first:
					points.append(Vector2(first,y))
					points.append(Vector2(last+1,y))
					points.append(Vector2(first,y+1))
					points.append(Vector2(last+1,y+1))
			_hulls[rect] = Geometry2D.convex_hull(points) if not points.is_empty() else points

func _bottom(part: Sprite2D) -> float:
	var bottom := -INF
	for point in _hulls[part.region_rect]:
		bottom = maxf(bottom,(part.transform * point).y)
	return bottom

func sample(facing: int, phase: int, seconds: float) -> void:
	var view := source_facing(facing,phase)
	var side := -1.0 if facing in [ATLAS.Facing.LEFT,ATLAS.Facing.UP_LEFT,ATLAS.Facing.UP,ATLAS.Facing.DOWN_LEFT] else 1.0
	var forward := sin(float(facing)*TAU/8.0)
	var end_on := facing == ATLAS.Facing.UP or facing == ATLAS.Facing.DOWN
	if _facing != view:
		var rects: Array = _views[view]
		_chest.region_rect = rects[0]
		_fringe.region_rect = rects[1]
		_fringe.flip_h = ATLAS.bangs_mirrored(view)
		_fringe.z_index = ATLAS.bangs_layer(view)
		for i in 2:
			_thigh[i].region_rect = rects[2+2*i]
			_shin[i].region_rect = rects[3+2*i]
		_facing = view
	RIG.sample(&"dive_roll",seconds)
	var root := RIG.joint(&"root")
	var depth := RIG.joint(&"view_depth")
	var pitch := depth.z if end_on else root.z + deg_to_rad(18.0*forward)*sin(root.z)
	var angle := pitch * side
	var center := Vector2(root.x*side,0)
	_chest.transform = Transform2D(angle,center-UPPER_CENTER.rotated(angle))
	_fringe.transform = _chest.transform * Transform2D(0,ATLAS.bangs_root(view)-Vector2.RIGHT)
	var floor_y := _bottom(_chest)
	if _fringe.visible:
		floor_y = maxf(floor_y,_bottom(_fringe))
	var hem := minf(2,minf(phase,FRAME_COUNT-1-phase))
	var offset := ATLAS.foot_offset(view,_twintails)
	var origins := TWINTAIL_ORIGINS if _twintails else LEG_ORIGINS
	var chest := _chest.transform * Vector2(16+offset.x*.65,23)
	var grip := RIG.hands()
	for i in 2:
		var leg: Vector2 = origins[i]+HIP+Vector2(0,hem)+offset
		if phase==Cel.READY: leg+=ATLAS.standing_foot_adjustment(view,i==0,_twintails)
		var left := (i==0)==(side>0.0)
		var femur := angle + side*RIG.joint(&"thigh_l" if left else &"thigh_r").z
		var tibia := femur + side*RIG.joint(&"shin_l" if left else &"shin_r").z
		var hip := _chest.transform * leg
		var knee := hip+(KNEE-HIP).rotated(femur)
		_thigh[i].transform = Transform2D(femur,hip-HIP.rotated(femur))
		_shin[i].transform = Transform2D(tibia,knee-(KNEE-Vector2(0,3)).rotated(tibia))
		floor_y = maxf(floor_y,maxf(_bottom(_thigh[i]),_bottom(_shin[i])))
		var reach := Vector2(grip.x-9,grip.y+2) if i==0 else Vector2(grip.z+6,grip.w+2)
		if end_on:
			var across := -1.0 if i==0 else 1.0
			reach = Vector2(across*(8 if phase<=Cel.TRANSFER else 7),depth.x*forward+across*2)
		else:
			reach.x *= side
			if phase>=Cel.REACH and phase<=Cel.TRANSFER: reach.y += absf(reach.x)*forward*.52
		palms[i] = chest + reach
	if phase>=Cel.REACH and phase<=Cel.TRANSFER:
		var lane := forward*((7 if phase==Cel.TRANSFER else 13)+(12 if facing==ATLAS.Facing.UP else 0))
		var contact := (palms[0].y+palms[1].y)*.5+2-lane
		floor_y = maxf(floor_y,contact)
		if phase>=Cel.PALMS:
			for i in 2: palms[i].y += floor_y-contact
	_body.position.y = -floor_y+root.y
	head_pose = _body.transform * _chest.transform
	for i in 2: palms[i] += _body.position
