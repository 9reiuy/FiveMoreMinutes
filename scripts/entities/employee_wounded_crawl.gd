extends RefCounted
## The reviewed one-handed crawl. Source poses use the same floor line for all outfits.
const REGISTRATION := preload("res://scripts/story/wounded_crawl_registration.gd")
const TEXTURE_PATH := "res://art/characters/workers/wounded_crawl.png"
const PREVIEW_CHANCE := 0.15
const FALL_SECONDS := 0.58
const STRIDE_SECONDS := 1.68
const REST_SECONDS := 0.38
const CRAWL_SECONDS := STRIDE_SECONDS * 2.0
const DURATION := FALL_SECONDS + CRAWL_SECONDS + REST_SECONDS
const DEATH_SETTLE_SECONDS := 0.24
const SURFACE_MASK := 4 | 8 # Walls, doors and furniture.
const TRAIL_SPACING := 4.5

static var _atlas: Texture2D
var sprite: Sprite2D
var heading: Vector2
var age := 0.0
var fall_fraction := 0.0
var sole_y := 0.0
var hold_at_end := false
var _linger_left := 0.0
var _breath_age := 0.0
var _track := 0
var _rear := false
var _phase := 0.0
var _rest := 0.0
var _trail_start := Vector2.ZERO
var _trail_end := Vector2.ZERO
var _finishing := false
var _settle_age := 0.0
var _end_pose := Vector3.ZERO

static func prewarm() -> void:
	if _atlas == null:
		_atlas = load(TEXTURE_PATH) as Texture2D

func _init(actor: CharacterBody2D, direction: Vector2, world: Node3D) -> void:
	prewarm()
	heading = direction.normalized() if not direction.is_zero_approx() else Vector2.LEFT
	var camera: Camera3D = world.camera_3d
	var contact := ground_contact(actor)
	var screen_heading := heading
	if is_instance_valid(camera):
		var at: Vector3 = world.get_gameplay_world_position(contact, 0.0)
		var next: Vector3 = world.get_gameplay_world_position(contact + heading * 32.0, 0.0)
		screen_heading = (camera.unproject_position(next) - camera.unproject_position(at)).normalized()
	_rear = screen_heading.y < -0.13
	var face_right := screen_heading.x > 0.0
	if absf(screen_heading.x) < 0.035:
		face_right = actor.character_visual.scale.x < 0.0
	match actor.enemy_archetype:
		&"engineer": _track = 4
		&"waitress": _track = 8
		&"scientist":
			_track = 16 if actor._character_atlas().resource_path.ends_with("Scientist2.png") else 12
	sole_y = maxf(actor.left_leg_base_position.y + actor.left_leg.get_rect().end.y,
			actor.right_leg_base_position.y + actor.right_leg.get_rect().end.y)
	sprite = Sprite2D.new()
	sprite.name = "WoundedCrawlPose"
	sprite.texture = _atlas
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.region_enabled = true
	sprite.offset = Vector2(REGISTRATION.CELL) * 0.5 - REGISTRATION.ORIGIN
	sprite.position.y = sole_y
	sprite.flip_h = face_right
	actor.character_visual.add_child(sprite)
	_trail_start = _trailing_contact(actor)
	_trail_end = _trail_start
	_sample_lower(0.0, actor.enemy_head_frame_index)

func ground_contact(actor: CharacterBody2D) -> Vector2:
	# The collider is the bridge's floor anchor. The garment trails just behind it.
	return actor.body_collision.global_position - heading * 2.0

func _trailing_contact(actor: CharacterBody2D) -> Vector2:
	return ground_contact(actor) - heading * (6.0 * absf(actor.base_visual_scale.x))

func advance(actor: CharacterBody2D, world: Node3D, delta: float) -> bool:
	var previous := age
	age = minf(age + delta, DURATION)
	fall_fraction = clampf(age / FALL_SECONDS, 0.0, 1.0)
	var progress := clampf(age - FALL_SECONDS, 0.0, CRAWL_SECONDS)
	var stride := _distance(progress) - _distance(clampf(previous - FALL_SECONDS, 0.0, CRAWL_SECONDS))
	var motion := heading * stride * absf(actor.base_visual_scale.x)
	var start := _trailing_contact(actor)
	if not motion.is_zero_approx() and is_instance_valid(world) and world._is_blood_ground_allowed(ground_contact(actor) + motion):
		actor.move_and_collide(motion)
	var end := _trailing_contact(actor)
	if not _trail_end.is_equal_approx(start):
		_deposit_trail(actor, world)
		_trail_start = start
	_trail_end = end
	if _trail_start.distance_to(end) >= TRAIL_SPACING or start.is_equal_approx(end):
		_deposit_trail(actor, world)
	if age < FALL_SECONDS:
		_sample_lower(fall_fraction, 1 if fall_fraction > 0.45 else 0)
	elif age < FALL_SECONDS + CRAWL_SECONDS:
		_phase = fposmod(progress / STRIDE_SECONDS, 1.0)
		var effort := fposmod(_phase * 2.0, 1.0)
		_sample_pull(_phase, 2 if effort > 0.80 or effort < 0.08 else (1 if effort < 0.38 or effort > 0.69 else 0))
	else:
		_phase = 0.0
		_rest = (age - FALL_SECONDS - CRAWL_SECONDS) / REST_SECONDS
		if hold_at_end or _linger_left > 0.0:
			_breath_age += delta
			var breath := 0.38 + 0.14 * sin(_breath_age * 3.8)
			_rest = minf(breath, _rest)
			_sample_rest(_rest, 1 if fposmod(_breath_age, 1.65) < 0.12 else 0)
		else:
			_sample_rest(_rest, 2 if _rest >= 0.45 else 1)
	if age < DURATION or hold_at_end:
		return false
	_linger_left = maxf(_linger_left - delta, 0.0)
	return _linger_left <= 0.0

func release_hold(linger_seconds: float = 0.0) -> void:
	hold_at_end = false
	_linger_left = maxf(linger_seconds, 0.0)

func begin_finish(actor: CharacterBody2D, world: Node3D) -> void:
	_deposit_trail(actor, world)
	# A small terminal stain lets the visible drag marks remain legible.
	if is_instance_valid(world) and not actor.get_meta(&"pit_death", false):
		world.spawn_blood_trail(ground_contact(actor), int(actor.get_meta(&"dream_room_id", -1)), heading, 0.7)
	_finishing = true
	_end_pose = Vector3(fall_fraction, _phase, _rest)
	advance_finish(0.0)

func advance_finish(delta: float) -> void:
	if not _finishing:
		return
	_settle_age += delta
	var weight := smoothstep(0.0, DEATH_SETTLE_SECONDS, _settle_age)
	fall_fraction = lerpf(_end_pose.x, 1.0, weight)
	if fall_fraction < 1.0:
		_sample_lower(fall_fraction, 2)
	elif _end_pose.x >= 1.0 and not is_zero_approx(fposmod(_end_pose.y, 0.5)):
		var terminal_phase := roundf(2.0 * _end_pose.y) * 0.5
		_sample_pull(lerpf(_end_pose.y, terminal_phase, weight), 2)
	else:
		_sample_rest(lerpf(_end_pose.z, 1.0, weight), 2)
	if weight >= 1.0:
		_finishing = false

static func _distance(seconds: float) -> float:
	var laps := seconds / STRIDE_SECONDS
	var phase := fposmod(laps, 1.0)
	# The same 7 px and 3 px strokes baked into the support-hand track.
	var pull := 7.0 * smoothstep(0.42, 0.73, 2.0 * phase)
	pull += 3.0 * smoothstep(0.54, 0.79, 2.0 * phase - 1.0)
	return 10.0 * floorf(laps) + pull

func _deposit_trail(actor: CharacterBody2D, world: Node3D) -> void:
	if _trail_start.distance_squared_to(_trail_end) < 0.25:
		return
	if is_instance_valid(world):
		var taper := clampf((age - FALL_SECONDS) / CRAWL_SECONDS, 0.0, 1.0)
		var room := int(actor.get_meta(&"dream_room_id", -1))
		world.spawn_corpse_drag_trail(_trail_start, _trail_end, room,
			lerpf(0.94, 0.78, taper), lerpf(9.5, 7.5, taper))
	_trail_start = _trail_end

func _sample_lower(t: float, eyes: int) -> void:
	_show_cel(roundi(t * REGISTRATION.DOWN_TICKS), eyes)

func _sample_pull(t: float, eyes: int) -> void:
	_show_cel(REGISTRATION.DOWN_TICKS + 1 + roundi(t * REGISTRATION.PULL_TICKS), eyes)

func _sample_rest(t: float, eyes: int) -> void:
	_show_cel(REGISTRATION.DOWN_TICKS + REGISTRATION.PULL_TICKS + 2
		+ roundi(clampf(t, 0.0, 1.0) * REGISTRATION.REST_TICKS), eyes)

func _show_cel(sample: int, eyes: int) -> void:
	var index: int = REGISTRATION.FRAMES[_track + (3 if _rear else eyes)][sample]
	sprite.region_rect = Rect2(Vector2i(index % REGISTRATION.COLUMNS, floori(float(index) / REGISTRATION.COLUMNS))
		* REGISTRATION.CELL, REGISTRATION.CELL)
