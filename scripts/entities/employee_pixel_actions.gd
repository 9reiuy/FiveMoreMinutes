extends RefCounted
## Retarget the action library onto an employee's existing capture sprites. Timings
## belong to the live actor. Camera changes and muzzle queries only sample them.
const LIBRARY := preload("res://resources/animation/pixel_actor_actions.tres")
const STRIDE := preload("res://scripts/story/pixel_actor_stride.gd")
const HANDS := preload("res://scripts/story/pixel_actor_hands.gd")
const RIG := preload("res://scripts/story/humanoid_spine.gd")
const STAGE := preload("res://scripts/story/pixel_actor_stage_motion.gd")
const BREATH := preload("res://scripts/story/humanoid_breath.gd")
const BLEND_SECONDS := 0.14

var action: StringName = &""
var phase := 0.0
var screen_move := Vector2.LEFT
var screen_look := Vector2.LEFT
var unarmed_heading := Vector2.ZERO
var root_delta := Vector2.ZERO
var chest_delta := Vector2.ZERO
var chest_at_rest_offset := Vector2.ZERO
var idle_breath := Vector3.ZERO
var _from_breath := Vector3.ZERO
# The completed texture rotates as one card. Its local coordinates are source
# pixels (right/down), before the capture viewport adds its centering offset.
var card_pose := Transform2D.IDENTITY
var card_roll := 0.0
var armed_cue_active := false
var muzzle_lift := 0.0
var wave_weight := 0.0
var wave_offset := Vector2.ZERO
var _style: int
var _stage := STAGE.new()
var _jump_wave: STAGE
var _boot_lift := Vector2.ZERO
var _age := 0.0
var _clock := 0.0
var _blend_age := 0.0
var _entry_phase: float
var _rest_hands: Vector4
var _hand_base := Vector4.ZERO
var _hands := Vector4.ZERO
var travel_lean := Vector2.ZERO
# Vertical chest motion and flight above the planted sole, in source pixels.
var _body := Vector2.ZERO
var _from_body := Vector2.ZERO
var _from_hands := Vector4.ZERO
var _stride := STRIDE.new()
var sole_depth := Vector2.ZERO
var presenting_stride: bool:
	get: return not action.is_empty() and not _stride.action.is_empty()
var _upper_y := 0.0
var _breath_phase := 0.0
var _story_stride_only := false
var _last_breath_frame := -1
var _copy: Node2D
var _pivot: Node2D
var _head_copy: Sprite2D
var _body_copy: Sprite2D
var _feet: Array[Sprite2D] = []
var _gloves: Array[Sprite2D] = []

func _init(spawn_position: Vector2) -> void:
	var seed_value := hash(Vector2i(spawn_position.round()))
	_style = posmod(seed_value, 6)
	_breath_phase = .31 + float(posmod(seed_value, 203)) * .01
	_entry_phase = [0.0, 0.63, 0.28, 0.82, 0.43, 0.14][_style]
	_clock = _entry_phase
	_stride.hand_style = _style
	_stride.cycles = _entry_phase
	_rest_hands = _registered_hands(LIBRARY.get_animation(&"stand"))

func _registered_hands(clip: Animation) -> Vector4:
	var track := clip.find_track(^":registered_hands", Animation.TYPE_VALUE)
	return clip.track_get_key_value(track, 0)[_style]

# The director owns the path, timing, gaze and gestures. Only sample legs
# and the rigid card here. Crew gestures read the same rig immediately after.
func sample_story_stride(direction: Vector2, cycle: float, running: bool, weight := 1.0) -> void:
	_story_stride_only = true
	_stride.hand_style = 0
	_stride.sample_route(direction, cycle, running, weight)
	action = _stride.action
	travel_lean = _stride.travel_lean
	phase = fposmod(cycle, 1.0)

func _rest_pose() -> Vector3:
	var carrying := action in [&"gun_breathe", &"gun_ready_up"]
	return BREATH.pose(_clock + _breath_phase) * (.83 if carrying else 1.15)

# The next train carriage can already be in view while its AI is asleep.
# Only the presentation clock may run here. A manual story cue takes priority.
func advance_preview_breath(delta: float) -> void:
	if delta <= 0.0 or _last_breath_frame == Engine.get_process_frames():
		return
	if action not in [&"idle", &"stand", &"gun_breathe", &"gun_ready_up"]:
		return
	_last_breath_frame = Engine.get_process_frames()
	_clock += delta
	idle_breath = _rest_pose()

func advance(next: StringName, velocity: Vector2, speed_ratio: float, delta: float) -> void:
	_story_stride_only = false
	_last_breath_frame = Engine.get_process_frames()
	armed_cue_active = false
	muzzle_lift = 0.0
	wave_weight = 0.0
	wave_offset = Vector2.ZERO
	_boot_lift = Vector2.ZERO
	if next.is_empty():
		action = &""
		idle_breath = Vector3.ZERO
		_stride.reset()
		sole_depth = Vector2.ZERO
		_body = Vector2.ZERO
		travel_lean = Vector2.ZERO
		card_pose = Transform2D.IDENTITY
		card_roll = 0.0
		_hands = Vector4.ZERO
		_stage.clear()
		return
	var moving := next == &"walk" or next == &"run"
	if next != action:
		_from_hands = _hands
		_from_body = _body
		_from_breath = idle_breath
		_blend_age = 0.0
		_hand_base = _registered_hands(LIBRARY.get_animation(next)) - _rest_hands
		_age = 0.0
		if action in [&"gun_breathe", &"gun_ready_up"] and next not in [&"gun_breathe", &"gun_ready_up"]:
			_stage.clear()
		action = next
	_clock += delta
	_age += delta
	_blend_age = minf(_blend_age + delta, BLEND_SECONDS)
	var blend := smoothstep(0.0, BLEND_SECONDS, _blend_age)
	var body := Vector2.ZERO
	var breath := Vector3.ZERO
	var hands := _hand_base
	if _stride.action.is_empty():
		_stride.cycles = _entry_phase
		_stride.hand_style = _style
	_stride.advance_stride(velocity if moving else Vector2.ZERO, action == &"run", speed_ratio, delta, action == &"walk")
	travel_lean = _stride.travel_lean
	if moving:
		phase = fposmod(_stride.cycles, 1.0)
	elif action in [&"gun_breathe", &"gun_ready_up"]:
		_stage.sample(action, _age, _clock, _style, false, delta)
		breath = _rest_pose()
	elif action == &"shiver":
		RIG.sample(action, RIG.local_time(action, _age, true))
		hands += RIG.hands()
		body.x = -RIG.joint(&"chest").z * 8.0
	elif action in [&"idle", &"stand"]:
		breath = _rest_pose()
		if action == &"idle":
			hands += HANDS.idle(_clock, _style)
	_body = _from_body.lerp(body, blend)
	idle_breath = _from_breath.lerp(breath, blend)
	_hands = _from_hands.lerp(hands, blend)

func advance_armed_cue(raise_muzzle: bool, jump_time: float, wave_time: float, delta: float) -> void:
	advance(&"gun_ready_up" if raise_muzzle else &"gun_breathe", Vector2.ZERO, 1.0, delta)
	_stride.reset()
	travel_lean = Vector2.ZERO
	armed_cue_active = true
	muzzle_lift = smoothstep(0.0, 1.0, _stage.raised)
	if jump_time < 0.0:
		return
	if _jump_wave == null:
		_jump_wave = STAGE.new()
	_jump_wave.sample_jump_wave(jump_time, wave_time)
	_body += Vector2(_jump_wave.posture.x, _jump_wave.air)
	_boot_lift = Vector2(_jump_wave.posture.y, _jump_wave.posture.z)
	wave_weight = _jump_wave.wave_weight
	wave_offset = Vector2(_jump_wave.hands.z, _jump_wave.hands.w)

func project(actor: Node2D, camera: Camera3D, map_basis: Basis, feet_world: Vector3, armed_look: Vector2) -> void:
	var origin := camera.unproject_position(feet_world)
	screen_look = Vector2.ZERO
	if unarmed_heading != Vector2.ZERO:
		var aim := map_basis * Vector3(unarmed_heading.x, 0, unarmed_heading.y)
		screen_look = (camera.unproject_position(feet_world + aim) - origin).normalized()
	var l: Rect2 = actor.left_leg.get_rect()
	var r: Rect2 = actor.right_leg.get_rect()
	var scale: Vector2 = actor.base_visual_scale.abs()
	var home: Vector2 = actor.character_visual_base_position
	var bounce: Vector2 = actor.character_visual.position - home
	var rest: float = maxf(actor.left_leg_base_position.y + l.end.y, actor.right_leg_base_position.y + r.end.y)
	card_pose = Transform2D.IDENTITY
	root_delta = -bounce
	sole_depth = Vector2.ZERO
	_upper_y = _body.x
	if not _stride.action.is_empty():
		# Match the facing and rear uniform registration chosen by the depth
		# bridge. Direction of travel is independent of where the actor looks.
		var look := armed_look if armed_look != Vector2.ZERO else screen_look
		var side := float(actor.get_meta(&"character_authored_facing_x", 1.0))
		var mirror := signf(actor.character_visual.global_transform.determinant())
		if side != 0.0 and absf(look.x) > .001:
			mirror = signf(side * look.x)
		var back: bool = look.y < -.08 if side != 0.0 and look != Vector2.ZERO else actor.facing_back
		l.position.x = actor.leg_registration_x(back)
		r.position.x = l.position.x
		var upper := Transform2D(0.0, Vector2(mirror * scale.x, scale.y), 0.0, home)
		_stride.project_stride(camera, map_basis, feet_world, upper, home.y + rest * scale.y,
				actor.left_leg_base_position, actor.right_leg_base_position, l, r, mirror)
		card_pose = _stride.card_pose
		sole_depth = _stride.sole_depth
		screen_move = _stride.screen_move
		if not _story_stride_only:
			_upper_y += _stride.body_depth
	elif armed_cue_active:
		var support := maxf(actor.left_leg_base_position.y + l.end.y - _boot_lift.x,
				actor.right_leg_base_position.y + r.end.y - _boot_lift.y)
		root_delta.y += (rest - support - _body.y) * scale.y
	card_roll = card_pose.get_rotation()
	chest_delta = root_delta + Vector2(0, _upper_y * scale.y)
	chest_at_rest_offset = chest_delta + bounce

func apply_body(actor: Node2D, copy: Node2D, mirror: float) -> void:
	if not is_instance_valid(_copy) or _copy != copy:
		_copy = copy
		_pivot = copy.get_node(^"BodyPivot")
		_head_copy = _pivot.get_node(^"Head")
		_body_copy = _pivot.get_node(^"Body")
		_feet.assign([copy.get_node(^"LeftFoot"), copy.get_node(^"RightFoot")])
		_gloves.assign([_pivot.get_node(^"LeftHand"), _pivot.get_node(^"RightHand")])
	if not _stride.action.is_empty():
		_stride.apply_feet(_feet[0], _feet[1], mirror)
	else:
		_feet[0].transform = Transform2D(0.0, actor.left_leg_base_position)
		_feet[1].transform = Transform2D(0.0, actor.right_leg_base_position)
		if armed_cue_active:
			_feet[0].scale.y -= _boot_lift.x / maxf(_feet[0].get_rect().size.y, 1.0)
			_feet[1].scale.y -= _boot_lift.y / maxf(_feet[1].get_rect().size.y, 1.0)
	if _story_stride_only:
		return
	_pivot.position = actor.body_pivot_base_position + Vector2(0, _upper_y)
	_head_copy.position = actor.head_base_position
	_body_copy.position = actor.body_base_position
	var sway := _hands
	if not _stride.action.is_empty():
		sway += _stride.hand_sway(mirror)
	# Leave attached weapon grips, a throw, and damage materials to their owners.
	if _gloves[0].visible:
		_gloves[0].position = actor.left_hand_base_position + Vector2(sway.x, sway.y)
	if _gloves[1].visible:
		_gloves[1].position = actor.right_hand_base_position + Vector2(sway.z, sway.w)
