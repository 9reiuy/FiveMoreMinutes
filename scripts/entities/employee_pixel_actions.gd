extends RefCounted
## Retarget the action library onto an employee's existing capture sprites. Timings
## belong to the live actor. Camera changes and muzzle queries only sample them.
const LIBRARY := preload("res://resources/animation/pixel_actor_actions.tres")
const GAIT := preload("res://scripts/story/pixel_actor_gait.gd")
const HANDS := preload("res://scripts/story/pixel_actor_hands.gd")
const EMOTIONS := preload("res://scripts/story/pixel_actor_emotions.gd")
const STAGE := preload("res://scripts/story/pixel_actor_stage_motion.gd")
const BREATH := preload("res://scripts/story/humanoid_breath.gd")
const REST_AXES := Vector4(1, 0, 0, 1)
const BLEND_SECONDS := 0.14

var action: StringName = &""
var phase := 0.0
var screen_move := Vector2.LEFT
var screen_look := Vector2.LEFT
var unarmed_heading := Vector2.ZERO
var root_delta := Vector2.ZERO
var chest_delta := Vector2.ZERO
var chest_at_rest_offset := Vector2.ZERO
var idle_breath_lift := 0.0
var _from_breath := 0.0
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
var _clip: Animation
var _phase_track := -1
var _age := 0.0
var _clock := 0.0
var _blend_age := 0.0
var _entry_phase: float
var _travel := Vector2.LEFT
var _rest_hands: Vector4
var _hand_base := Vector4.ZERO
var _hands := Vector4.ZERO
var _left := REST_AXES
var _right := REST_AXES
var travel_lean := Vector2.ZERO
# Vertical chest motion and flight above the planted sole, in source pixels.
var _body := Vector2.ZERO
var _from_body := Vector2.ZERO
var _from_hands := Vector4.ZERO
var _from_left := REST_AXES
var _from_right := REST_AXES
var _projected_left := REST_AXES
var _projected_right := REST_AXES
var _upper_y := 0.0
var _copy: Node2D
var _pivot: Node2D
var _head_copy: Sprite2D
var _body_copy: Sprite2D
var _feet: Array[Sprite2D] = []
var _gloves: Array[Sprite2D] = []

func _init(spawn_position: Vector2) -> void:
	_style = posmod(hash(Vector2i(spawn_position.round())), 6)
	_entry_phase = [0.0, 0.63, 0.28, 0.82, 0.43, 0.14][_style]
	_clock = _entry_phase
	_rest_hands = _registered_hands(LIBRARY.get_animation(&"stand"))

func _registered_hands(clip: Animation) -> Vector4:
	var track := clip.find_track(^":registered_hands", Animation.TYPE_VALUE)
	return clip.track_get_key_value(track, 0)[_style]

func advance(next: StringName, velocity: Vector2, speed_ratio: float, delta: float) -> void:
	armed_cue_active = false
	muzzle_lift = 0.0
	wave_weight = 0.0
	wave_offset = Vector2.ZERO
	_boot_lift = Vector2.ZERO
	if next.is_empty():
		action = &""
		idle_breath_lift = 0.0
		_left = REST_AXES
		_right = REST_AXES
		_body = Vector2.ZERO
		travel_lean = Vector2.ZERO
		card_pose = Transform2D.IDENTITY
		card_roll = 0.0
		_hands = Vector4.ZERO
		_stage.clear()
		return
	var moving := next == &"walk" or next == &"run"
	if next != action:
		var was_moving := action == &"walk" or action == &"run"
		_from_left = _left
		_from_right = _right
		_from_hands = _hands
		_from_body = _body
		_from_breath = idle_breath_lift
		_blend_age = 0.0
		_clip = LIBRARY.get_animation(next)
		_phase_track = _clip.find_track(^":cycle_phase", Animation.TYPE_VALUE)
		_hand_base = _registered_hands(_clip) - _rest_hands
		_age = (phase if was_moving else _entry_phase) * _clip.length if moving else 0.0
		if action in [&"gun_breathe", &"gun_ready_up"] and next not in [&"gun_breathe", &"gun_ready_up"]:
			_stage.clear()
		action = next
	_clock += delta
	_age += delta * (speed_ratio if moving else 1.0)
	_blend_age = minf(_blend_age + delta, BLEND_SECONDS)
	var blend := smoothstep(0.0, BLEND_SECONDS, _blend_age)
	var left := REST_AXES
	var right := REST_AXES
	var body := Vector2.ZERO
	var breath := 0.0
	var lean := Vector2.ZERO
	var hands := _hand_base
	if moving:
		_travel = velocity.normalized()
		var running := action == &"run"
		phase = _clip.value_track_interpolate(_phase_track, fposmod(_age, _clip.length))
		left = GAIT.step_axes(phase, running)
		right = GAIT.step_axes(phase + 0.5, running)
		lean = _travel * GAIT.lean(phase, running)
		body.y = GAIT.flight(phase) if running else 0.0
		hands += HANDS.gait(phase, running, _style)
	elif action in [&"gun_breathe", &"gun_ready_up"]:
		_stage.sample(action, _age, _clock, _style, false, delta)
		breath = -_stage.posture.x
	elif action == &"shiver":
		var twitch := EMOTIONS.fearful_shake(_age, _style)
		hands += EMOTIONS.fearful_hands(_age, twitch)
		body.x = smoothstep(0.02, 0.26, _age) + twitch
	elif action in [&"idle", &"stand"]:
		breath = 1.15 * BREATH.sample(_clock + 0.19 * _style)
		if action == &"idle":
			hands += HANDS.idle(_clock, _style)
	_left = _from_left.lerp(left, blend)
	_right = _from_right.lerp(right, blend)
	_body = _from_body.lerp(body, blend)
	idle_breath_lift = lerpf(_from_breath, breath, blend)
	travel_lean = travel_lean.lerp(lean, 1.0 - exp(-delta * GAIT.FOLLOW_RATE))
	_hands = _from_hands.lerp(hands, blend)

func advance_armed_cue(raise_muzzle: bool, jump_time: float, wave_time: float, delta: float) -> void:
	advance(&"gun_ready_up" if raise_muzzle else &"gun_breathe", Vector2.ZERO, 1.0, delta)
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
	var travel := map_basis * Vector3(_travel.x, 0, _travel.y)
	screen_move = (camera.unproject_position(feet_world + travel) - origin).normalized()
	screen_look = Vector2.ZERO
	if unarmed_heading != Vector2.ZERO:
		var aim := map_basis * Vector3(unarmed_heading.x, 0, unarmed_heading.y)
		screen_look = (camera.unproject_position(feet_world + aim) - origin).normalized()
	_projected_left = GAIT.screen_axes(_left, screen_move)
	_projected_right = GAIT.screen_axes(_right, screen_move)
	var l: Vector2 = actor.left_leg.get_rect().size
	var r: Vector2 = actor.right_leg.get_rect().size
	if armed_cue_active:
		_projected_left.w -= _boot_lift.x / maxf(l.y, 1.0)
		_projected_right.w -= _boot_lift.y / maxf(r.y, 1.0)
	var ly: float = actor.left_leg_base_position.y
	var ry: float = actor.right_leg_base_position.y
	var rest := maxf(ly + l.y, ry + r.y)
	var support := maxf(ly + absf(_projected_left.y) * l.x * 0.5 + _projected_left.w * l.y,
			ry + absf(_projected_right.y) * r.x * 0.5 + _projected_right.w * r.y)
	var scale: Vector2 = actor.base_visual_scale.abs()
	var bounce: Vector2 = actor.character_visual.position - actor.character_visual_base_position
	root_delta = Vector2(0, (rest - support - _body.y) * scale.y) - bounce
	_upper_y = _body.x
	card_roll = 0.0
	card_pose = Transform2D.IDENTITY
	var lean := travel_lean.length()
	if lean > 0.0001:
		var heading := travel_lean / lean
		var lead := map_basis * Vector3(heading.x, 0, heading.y)
		var axis := (camera.unproject_position(feet_world + lead) - origin).normalized()
		card_roll = axis.x * lean
		# Seen end-on, the shoulders lead slightly in depth. Keep the face intact.
		_upper_y += axis.y * sin(lean) * (ly - float(actor.body_pivot_base_position.y))
		var look := armed_look if armed_look != Vector2.ZERO else screen_look
		var side := float(actor.get_meta(&"character_authored_facing_x",1.0))
		var mirror := signf(actor.character_visual.global_transform.determinant())
		if side != 0.0 and absf(look.x)>0.001:
			mirror = signf(side*look.x)
		var down := Vector2(sin(card_roll),cos(card_roll))
		var toe := maxf(_rolled_sole(actor.left_leg_base_position,l,_projected_left,mirror,scale,support,down),
				_rolled_sole(actor.right_leg_base_position,r,_projected_right,mirror,scale,support,down))
		var contact: Vector2 = actor.character_visual_base_position + Vector2(0,(rest-_body.y)*scale.y)
		card_pose = Transform2D(card_roll,contact-contact.rotated(card_roll)-Vector2(0,toe))
	chest_delta = root_delta + Vector2(0, _upper_y * scale.y)
	chest_at_rest_offset = chest_delta + bounce

# Lowest point of the two bottom corners after a whole-card rotation. The
# strips are opaque to their edges. Compensate at the shoe which bears weight.
func _rolled_sole(base: Vector2, size: Vector2, axes: Vector4, mirror: float, scale: Vector2, support: float, down: Vector2) -> float:
	var half_width := size.x * 0.5
	var hip := Vector2(mirror*(base.x+half_width), base.y-support) * scale
	var sole_centre := hip + Vector2(axes.z,axes.w)*scale*size.y
	return sole_centre.dot(down) + half_width*absf((Vector2(axes.x,axes.y)*scale).dot(down))

func apply_body(actor: Node2D, copy: Node2D, mirror: float) -> void:
	if not is_instance_valid(_copy) or _copy != copy:
		_copy = copy
		_pivot = copy.get_node(^"BodyPivot")
		_head_copy = _pivot.get_node(^"Head")
		_body_copy = _pivot.get_node(^"Body")
		_feet.assign([copy.get_node(^"LeftFoot"), copy.get_node(^"RightFoot")])
		_gloves.assign([_pivot.get_node(^"LeftHand"), _pivot.get_node(^"RightHand")])
	_feet[0].transform = GAIT.foot_transform(_feet[0].get_rect(), actor.left_leg_base_position, _projected_left, mirror)
	_feet[1].transform = GAIT.foot_transform(_feet[1].get_rect(), actor.right_leg_base_position, _projected_right, mirror)
	_pivot.position = actor.body_pivot_base_position + Vector2(0, _upper_y)
	_head_copy.position = actor.head_base_position
	_body_copy.position = actor.body_base_position
	# Leave attached weapon grips, a throw, and damage materials to their owners.
	if _gloves[0].visible:
		_gloves[0].position = actor.left_hand_base_position + Vector2(_hands.x, _hands.y)
	if _gloves[1].visible:
		_gloves[1].position = actor.right_hand_base_position + Vector2(_hands.z, _hands.w)
