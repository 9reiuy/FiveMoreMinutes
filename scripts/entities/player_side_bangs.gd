extends Node2D
## Fixed-root visual spring shared by the player's fringe and pigtails.
const CELL := Rect2(32,32,32,32)
const STRAND := Rect2(46,43,4,11)
const CHARACTER_ATLAS = preload("res://scripts/data/player_character_atlas.gd")
const DYNAMICS := preload("res://scripts/entities/player_hair_dynamics.gd")
const MAX_ANGLE := DYNAMICS.MAX_ANGLE
# The authored stationary strike has a smaller vertical head stroke. Give the
# hop its own response so it can also reach the tip in the frontal view.
const MELEE_VISUAL_MOTION_GAIN := Vector2(12.0, 18.0)
var _spring := DYNAMICS.new()
var bend: float:
	get: return _spring.bend
	set(value): _spring.bend = value
var bend_velocity: float:
	get: return _spring.bend_velocity
	set(value): _spring.bend_velocity = value
var segment_angles: Vector3:
	get: return _spring.segment_angles
	set(value): _spring.segment_angles = value
var segment_velocities: Vector3:
	get: return _spring.segment_velocities
	set(value): _spring.segment_velocities = value
var initialized: bool:
	get: return _spring.initialized
	set(value): _spring.initialized = value
var previous_melee_head_offset := Vector2.ZERO
var actor: Node2D
var overlay: Node2D
## Approved continuous curve, shared by all instances of the player scene.
var segmented_enabled := true

var curve: Polygon2D
var overlay_curve: Polygon2D
var centerline: PackedVector2Array:
	get: return _spring.centerline
var render_centerline: PackedVector2Array:
	get: return _spring.render_centerline
const SECTION_LENGTHS := DYNAMICS.SECTION_LENGTHS
const RENDER_STEPS := DYNAMICS.RENDER_STEPS
var _twintail := false
var _replaced := false
var _twintail_mirrored := false
var _ribbon_size := STRAND.size
var _ribbon_root := Vector2(1, 0)
var _drawn_angles := Vector3.INF


func bind_twintail(player: Node2D, heal_strand: Node2D) -> void:
	actor = player
	overlay = heal_strand
	_twintail = true
	_ribbon_root = Vector2.ZERO


func set_twintail_pose(texture: Texture2D, top_left: Vector2, layer: int, mirrored: bool) -> void:
	var side := -1.0 if mirrored else 1.0
	var size := texture.get_size()
	if size != _ribbon_size:
		_ribbon_size = size
		_drawn_angles = Vector3.INF
	_twintail_mirrored = mirrored
	position = top_left + Vector2(size.x * 0.5, 0.0)
	z_index = layer
	scale = Vector2(side, 1.0)
	for root in [self, overlay]:
		var sprite := root.get_node(^"Strand") as Sprite2D
		sprite.position = Vector2(-size.x * 0.5, 0.0)
		sprite.texture = texture
	if is_instance_valid(curve):
		if curve.texture != texture:
			_set_curve_texture(curve, texture)
			_set_curve_texture(overlay_curve, texture)
		_update_strand_pose(side)
	overlay.transform = transform
	overlay.z_index = z_index


func step_roll(delta: float, follow_angle: float) -> void:
	_spring.roll_follow_through = clampf(follow_angle, -MAX_ANGLE, MAX_ANGLE)
	_spring.integrate(clampf(delta, 0.0, 0.05), _spring.roll_follow_through, 0.0, segmented_enabled, _twintail)
	_update_strand_pose(-1.0 if _twintail_mirrored else 1.0)


func resume_after_roll() -> void:
	_spring.previous_velocity = Vector2.ZERO
	_spring.previous_aim = actor.get_aim_direction().angle()
	previous_melee_head_offset = Vector2.ZERO
	set_physics_process(true)

func set_segmented_enabled(enabled: bool) -> void:
	if _replaced:
		return
	segmented_enabled = enabled
	if enabled:
		if not is_instance_valid(curve):
			curve = _make_curve(self)
			if is_instance_valid(overlay): overlay_curve = _make_curve(overlay)
		segment_angles = Vector3(bend*0.24,bend*0.65,bend)
		segment_velocities = Vector3.ZERO
	_update_strand_pose(-1.0 if (_twintail_mirrored if _twintail else scale.x < 0.0) else 1.0)
	if is_instance_valid(overlay): overlay.transform = transform

func _make_curve(parent: Node2D) -> Polygon2D:
	var sprite: Sprite2D = parent.get_node("Strand")
	var polygon := Polygon2D.new()
	polygon.name = "CurvedStrand"
	# Isolate the source pixels so a curved edge cannot sample a neighbouring cell.
	var atlas := sprite.texture as AtlasTexture
	var texture := sprite.texture
	if atlas != null and atlas.atlas != null:
		var strand_image := atlas.atlas.get_image()
		if strand_image.is_compressed(): strand_image.decompress()
		texture = ImageTexture.create_from_image(strand_image.get_region(Rect2i(atlas.region)))
	polygon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	polygon.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	_set_curve_texture(polygon, texture)
	var triangles: Array[PackedInt32Array] = []
	for row in RENDER_STEPS:
		var i := row*2
		triangles.append(PackedInt32Array([i,i+1,i+2]))
		triangles.append(PackedInt32Array([i+1,i+3,i+2]))
	polygon.polygons = triangles
	parent.add_child(polygon)
	return polygon

func _set_curve_texture(polygon: Polygon2D, texture: Texture2D) -> void:
	polygon.texture = texture
	var uv := PackedVector2Array()
	for row in RENDER_STEPS + 1:
		var y := _ribbon_size.y * float(row) / RENDER_STEPS
		uv.append(Vector2(0, y))
		uv.append(Vector2(_ribbon_size.x, y))
	polygon.uv = uv



func _update_strand_pose(side: float) -> void:
	var sprite := get_node(^"Strand") as Sprite2D
	if sprite.visible == segmented_enabled:
		sprite.visible = not segmented_enabled
	if is_instance_valid(overlay):
		var heal_sprite := overlay.get_node(^"Strand") as Sprite2D
		if heal_sprite.visible == segmented_enabled:
			heal_sprite.visible = not segmented_enabled
	if is_instance_valid(curve): curve.visible = segmented_enabled
	if is_instance_valid(overlay_curve): overlay_curve.visible = segmented_enabled
	rotation = 0.0 if segmented_enabled else bend*side
	if not segmented_enabled: return
	var angles := segment_angles * side if _twintail else segment_angles
	if _twintail and _drawn_angles == angles:
		return
	_drawn_angles = angles
	var vertices := _spring.ribbon(angles, _ribbon_size, _ribbon_root)
	curve.polygon = vertices
	if is_instance_valid(overlay_curve): overlay_curve.polygon = vertices

func _ready() -> void:
	if not _twintail:
		actor = owner as Node2D
		if actor == null: actor = get_parent().get_parent().get_parent().get_parent() as Node2D
		if actor != null:
			overlay = actor.get_node_or_null("HealOverlay/BodyPivot/Head/SideBangs") as Node2D
			_replaced = actor.get("twintail_atlas") != null
		if _replaced:
			hide()
			if is_instance_valid(overlay): overlay.hide()
			set_physics_process(false)
			return
	set_segmented_enabled(segmented_enabled)
	set_physics_process(actor != null)
	# Child _ready runs before the player's onready muzzle/head references exist.
	call_deferred("apply_pose")

func step(delta: float, motion: Vector2, aim: float, right: bool, back: bool, rolling: bool, disabled: bool, facing_index: int=-1) -> void:
	if _replaced:
		return
	if delta <= 0.0:
		return
	var mirror := _twintail_mirrored if _twintail else (CHARACTER_ATLAS.bangs_mirrored(facing_index) if facing_index>=0 else right)
	var side := -1.0 if mirror else 1.0
	_spring.advance(delta, motion, aim, 1.0 if _twintail else side, rolling or disabled, segmented_enabled, _twintail)
	if not _twintail:
		visible = CHARACTER_ATLAS.has_bangs(facing_index) if facing_index>=0 else not back
		position = CHARACTER_ATLAS.bangs_root(facing_index) if facing_index>=0 else (CHARACTER_ATLAS.FRINGE_RIGHT_ROOT if right else CHARACTER_ATLAS.FRINGE_LEFT_ROOT)
		z_index = CHARACTER_ATLAS.bangs_layer(facing_index) if facing_index>=0 else 1
		scale = Vector2(side, 1.0)
	_update_strand_pose(side)
	if is_instance_valid(overlay) and not _twintail:
		overlay.transform = transform
		overlay.z_index = z_index
		overlay.visible = visible


func apply_pose() -> void:
	if not is_instance_valid(actor) or actor.is_queued_for_deletion() or not actor.is_node_ready(): return
	step(1.0/60.0,actor.velocity,actor.get_aim_direction().angle(),actor.character_facing_right,actor.character_facing_back,actor.dashing,actor.dead,actor.get_head_art_facing())

func _physics_process(delta: float) -> void:
	if not is_instance_valid(actor): return
	step_actor(delta)

func step_actor(delta: float) -> void:
	# Gameplay velocity does not include the stationary attack's visual lean
	# and hop. Sample that head motion once on the physics clock and feed the
	# existing spring, including its stop/recovery inertia. No second simulator.
	if not is_instance_valid(actor) or _replaced or delta <= 0.0: return
	var lean: float = actor.lucille_body_lean_rotation
	var head_offset: Vector2 = actor.lucille_character_offset + Vector2(0,-12).rotated(lean) - Vector2(0,-12)
	var visual_velocity := ((head_offset - previous_melee_head_offset) / maxf(delta,0.001)).limit_length(600.0)
	previous_melee_head_offset = head_offset
	step(delta,actor.velocity + visual_velocity * MELEE_VISUAL_MOTION_GAIN,actor.get_aim_direction().angle(),actor.character_facing_right,actor.character_facing_back,actor.dashing,actor.dead,actor.get_head_art_facing())
