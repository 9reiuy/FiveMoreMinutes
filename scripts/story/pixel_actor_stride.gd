extends RefCounted
## Distance-driven Spine gait and contact projection for the live, mirrored
## employee cards and both players. All offsets are presentation-only pixels.
const RIG := preload("res://scripts/story/humanoid_spine.gd")
const LEG := preload("res://scripts/story/humanoid_spine_leg.gd")
const GAIT := preload("res://scripts/story/pixel_actor_gait.gd")
const HANDS := preload("res://scripts/story/pixel_actor_hands.gd")
const REST_AXES := Vector4(1, 0, 0, 1)
const SETTLE_SECONDS := 0.14

var hand_style := 0
var action: StringName = &""
var cycles := 0.0
var travel_lean := Vector2.ZERO
var flight_pixels := 0.0
var card_pose := Transform2D.IDENTITY
var _left_knee := Vector2.ZERO
var _right_knee := Vector2.ZERO
var screen_move := Vector2.LEFT
var _travel := Vector2.LEFT
var _blend_time := 0.0
var _left := REST_AXES
var _right := REST_AXES
var _from_left := REST_AXES
var _from_right := REST_AXES
var _from_flight := 0.0
var _hands := Vector4.ZERO
var _from_hands := Vector4.ZERO
var _planted_left := Transform2D.IDENTITY
var _planted_right := Transform2D.IDENTITY
var body_depth := 0.0
var sole_depth := Vector2.ZERO
var _screen_side := 1.0
var _lean := 0.0
var _run_weight := 0.0
var _walk_weight := 0.0
var _from_walk_weight := 0.0
var _reach := Vector2.ZERO
var _from_reach := Vector2.ZERO
var _from_knee_l := Vector2.ZERO
var _from_knee_r := Vector2.ZERO

func reset() -> void:
	action = &""
	cycles = 0.0
	_reach = Vector2.ZERO
	_left_knee = Vector2.ZERO
	_right_knee = Vector2.ZERO
	_run_weight = 0.0
	_walk_weight = 0.0
	_left = REST_AXES
	_right = REST_AXES
	_hands = Vector4.ZERO
	travel_lean = Vector2.ZERO
	flight_pixels = 0.0
	card_pose = Transform2D.IDENTITY
	body_depth = 0.0
	sole_depth = Vector2.ZERO

func advance_stride(motion: Vector2, running: bool, speed_ratio: float, delta: float, planted_walk := false) -> void:
	var speed := motion.length()
	var moving := speed > 2.0
	var next := (&"run" if running else &"walk") if moving else &"stand"
	if not moving and action.is_empty():
		return
	if action != next and not (moving and action in [&"walk", &"run"]):
		if moving:
			_run_weight = float(running)
			_travel = motion / speed
		_from_reach = _reach
		_from_walk_weight = _walk_weight
		_from_knee_l = _left_knee
		_from_knee_r = _right_knee
		_from_left = _left
		_from_right = _right
		_from_flight = flight_pixels
		_from_hands = _hands
		_blend_time = 0.0
	_blend_time = minf(_blend_time + delta, SETTLE_SECONDS)
	action = next
	var blend := smoothstep(0.0, SETTLE_SECONDS if not moving else .09, _blend_time)
	if moving:
		# The actor supplies post-collision velocity. Never move the body here.
		_run_weight = move_toward(_run_weight, float(running), delta / .12)
		# Lengthen the step as soon as speed rises. The pose crossfade lags
		# acceleration and would briefly play the walk at running speed.
		var distance := GAIT.stride_distance(speed_ratio, planted_walk)
		cycles += speed * delta / distance
		var t := fposmod(cycles, 1.0)
		_travel = _travel.lerp(motion / speed, 1.0 - exp(-delta * 32.0))
		_reach = GAIT.stride_reach(t, distance, _run_weight)
		if _run_weight < 1.0:
			_sample_gait(t, false, 1.0)
		if _run_weight > 0.0:
			_sample_gait(t, true, _run_weight)
	elif _blend_time >= SETTLE_SECONDS:
		reset()
		return
	else:
		_left = REST_AXES
		_right = REST_AXES
		_left_knee = Vector2.ZERO
		_right_knee = Vector2.ZERO
		_hands = Vector4.ZERO
		_reach = Vector2.ZERO
		flight_pixels = 0.0
	# Finish changing tracks before the first running support.
	var walk := 1.0 - smoothstep(0.0, .75, _run_weight) if moving else 0.0
	_walk_weight = lerpf(_from_walk_weight, walk, blend)
	if blend < 1.0:
		_left = _from_left.lerp(_left, blend)
		_right = _from_right.lerp(_right, blend)
		_hands = _from_hands.lerp(_hands, blend)
		_reach = _from_reach.lerp(_reach, blend)
		_left_knee = _from_knee_l.lerp(_left_knee, blend)
		_right_knee = _from_knee_r.lerp(_right_knee, blend)
		flight_pixels = lerpf(_from_flight, flight_pixels, blend)
	var lead := _travel * _lean if moving else Vector2.ZERO
	travel_lean = travel_lean.lerp(lead, 1.0 - exp(-delta * GAIT.FOLLOW_RATE))

func _sample_gait(cycle: float, running: bool, weight: float) -> void:
	var phase := GAIT.stride_phase(cycle, running)
	GAIT.sample_stride(phase, running)
	var la := RIG.foot_axes(&"foot_l")
	var ra := RIG.foot_axes(&"foot_r")
	if not running:
		la = GAIT.walking_axes(la, cycle)
		ra = GAIT.walking_axes(ra, cycle + .5)
	_left = _left.lerp(la, weight)
	_right = _right.lerp(ra, weight)
	_left_knee = _left_knee.lerp(GAIT.knee_bend(&"thigh_l", &"shin_l", &"foot_l"), weight)
	_right_knee = _right_knee.lerp(GAIT.knee_bend(&"thigh_r", &"shin_r", &"foot_r"), weight)
	flight_pixels = GAIT.stride_lift(cycle, running) * weight
	_lean = lerpf(_lean, RIG.joint(&"root").z * (1.0 if running else .5), weight)
	var hands := HANDS.gait(phase, running, hand_style)
	_hands = _hands.lerp(GAIT.stride_hands(cycle, running, hands), weight)

# Story paths already supply distance in complete cycles. Preserve their
# own timing and keep the sampled rig available for scripted gestures.
func sample_route(direction: Vector2, cycle: float, running: bool, weight: float) -> void:
	action = &"run" if running else &"walk"
	_walk_weight = 0.0 if running else weight
	cycles = cycle
	_travel = direction.normalized()
	var distance := GAIT.route_distance(running)
	_reach = GAIT.stride_reach(cycle, distance, float(running)) * weight
	_sample_gait(cycle, running, 1.0)
	_left = REST_AXES.lerp(_left, weight)
	_right = REST_AXES.lerp(_right, weight)
	_left_knee *= weight
	_right_knee *= weight
	flight_pixels *= weight
	travel_lean = _travel * _lean * weight

func project_stride(camera: Camera3D, map_basis: Basis, floor_world: Vector3,
		upper: Transform2D, floor_y: float, left_hip: Vector2, right_hip: Vector2,
		left_rect: Rect2, right_rect: Rect2, mirror := 1.0) -> void:
	var screen_floor := camera.unproject_position(floor_world)
	var travel := map_basis * Vector3(_travel.x, 0.0, _travel.y)
	screen_move = (camera.unproject_position(floor_world + travel) - screen_floor).normalized()
	_screen_side = clampf(-screen_move.x * 1.6, -1.0, 1.0)
	var lean_world := map_basis * Vector3(travel_lean.x, 0.0, travel_lean.y)
	var screen_lean := (camera.unproject_position(floor_world + lean_world) - screen_floor).normalized() * travel_lean.length()
	# Project the ankle sweep from map space. The hips stay on the painted
	# eight-view registration even if the actor runs backwards.
	var lateral: float = camera.global_basis.x.dot(travel) / upper.x.length()
	var la := GAIT.screen_axes(_left, screen_move)
	var ra := GAIT.screen_axes(_right, screen_move)
	# Depth is applied below in camera pixels, separately from knee flexion.
	la.w = _left.w
	ra.w = _right.w
	if _walk_weight > 0.0:
		var tuck := GAIT.passing_lift(cycles, screen_move.x) * _walk_weight
		la.w -= tuck.x / left_rect.size.y
		ra.w -= tuck.y / right_rect.size.y
	# Project the stance width across the path. In profile the two shoes
	# track the same line instead of adding the standing gap to every other step.
	var spread := right_hip.x + right_rect.get_center().x - left_hip.x - left_rect.get_center().x
	var inset := spread * .5 * screen_move.x * screen_move.x * _walk_weight
	la.z = (_reach.x * lateral + inset * mirror) / left_rect.size.y
	ra.z = (_reach.y * lateral - inset * mirror) / right_rect.size.y
	_planted_left = GAIT.foot_transform(left_rect, left_hip, la, mirror)
	_planted_right = GAIT.foot_transform(right_rect, right_hip, ra, mirror)

	var contact := Vector2(0.0, floor_y)
	var roll := screen_lean.x
	card_pose = Transform2D(roll, contact - contact.rotated(roll))
	var left_sole := _floor_edge(card_pose * upper * _planted_left, left_rect)
	var right_sole := _floor_edge(card_pose * upper * _planted_right, right_rect)
	# Take up most of the change in leg length below the hip. Switching the
	# supporting shoe should not jerk the head and hands up and down.
	var correction := floor_y - maxf(left_sole, right_sole)
	var leg_adjustment := correction * GAIT.LEG_ABSORPTION
	card_pose.origin.y += correction - leg_adjustment - flight_pixels * upper.y.length()

	# The supporting shoe lies ahead of or behind the floor anchor. Move
	# only the ankle down the projected floor, never the whole character.
	var depth := -camera.global_basis.y.dot(travel)
	sole_depth = Vector2(_depth_reach(_reach.x * depth, la.w, left_rect.size.y),
			_depth_reach(_reach.y * depth, ra.w, right_rect.size.y))
	if _walk_weight > 0.0:
		# In the front and back views use opposing arcs instead of sending
		# both shoes through the depth clamp during the same transfer.
		var advance := cos(cycles * TAU) * screen_move.y * 1.4
		sole_depth = sole_depth.lerp(Vector2(advance, -advance), _walk_weight)
	var to_local := (card_pose * upper).affine_inverse()
	_planted_left.y += _ankle_adjustment(_planted_left, left_rect, upper, to_local, sole_depth.x + leg_adjustment)
	_planted_right.y += _ankle_adjustment(_planted_right, right_rect, upper, to_local, sole_depth.y + leg_adjustment)

	# Toward/away motion is foreshortened on the eight-view card.
	body_depth = screen_lean.y * 7.0

func _ankle_adjustment(foot: Transform2D, rect: Rect2, upper: Transform2D, to_local: Transform2D, dy: float) -> Vector2:
	# Preserve the sole's map-driven horizontal reach even as the torso leans.
	var sole := upper * (foot * Vector2(rect.get_center().x, rect.end.y))
	var shift := Vector2(sole.x - (card_pose * sole).x, dy)
	return to_local.basis_xform(shift) / rect.size.y

func hand_sway(mirror: float) -> Vector4:
	var depth := _walk_weight * screen_move.y * .65
	return Vector4(_hands.x * _screen_side * mirror, _hands.y - _hands.x * depth,
			_hands.z * _screen_side * mirror, _hands.w - _hands.z * depth)

func apply_feet(left_foot: Sprite2D, right_foot: Sprite2D, mirror: float) -> void:
	left_foot.transform = _planted_left
	right_foot.transform = _planted_right
	var profile := screen_move.x * screen_move.x * _walk_weight
	var left := GAIT.project_knee(_left_knee, screen_move, mirror)
	var right := GAIT.project_knee(_right_knee, screen_move, mirror)
	left.x *= 1.0 + profile
	right.x *= 1.0 + profile
	LEG.apply(left_foot, left, profile)
	LEG.apply(right_foot, right, profile)

static func _depth_reach(pixels: float, down: float, height: float) -> float:
	# Keep a 1:1 contact through mid-stance, then roll off so a short
	# trouser strip cannot disappear under the coat or stretch to full stride.
	var limit := minf(2.4, maxf(0.0, (down - .75) * height)) if pixels < 0.0 else 2.4
	if limit < .001:
		return 0.0
	var t := clampf(absf(pixels) / limit - .75, 0.0, .5)
	return signf(pixels) * (minf(absf(pixels), .75 * limit) + t * (1.0 - t) * limit)

static func _floor_edge(transform: Transform2D, rect: Rect2) -> float:
	return maxf((transform * Vector2(rect.position.x, rect.end.y)).y, (transform * rect.end).y)
