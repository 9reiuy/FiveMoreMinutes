extends RefCounted
## A standing employee braces the torso with the support hand. Only the
## passive render copies are posed, so the attack and muzzle use their usual grip.

const RIG := preload("res://scripts/story/humanoid_spine.gd")
const REACH_SECONDS := 0.17
const WOUND_PULSE_INTERVALS := [0.15, 0.20, 0.14, 0.18]
const CONTACT_RADIUS := 24.0
const TORSO_CENTER := Vector2(15.0, 27.0)
const SUPPORT_GRIP := ^"WeaponMotion/ReloadVisualPivot/EnemyGripHands/LeftGrip"

var hit_direction := Vector2.LEFT
var _age := 0.0
var _wound_side := 0.0
var _next_wound_pulse := REACH_SECONDS
var _wound_pulse_index := 0


func begin(hit_offset: Vector2, away: Vector2) -> void:
	var offset_squared := hit_offset.length_squared()
	if hit_offset.is_finite() and offset_squared > 1.0 and offset_squared <= CONTACT_RADIUS * CONTACT_RADIUS:
		hit_direction = hit_offset.normalized()
	elif away.is_finite() and not away.is_zero_approx():
		hit_direction = -away.normalized()
	else:
		hit_direction = Vector2.LEFT
	_age = 0.0
	_wound_side = 0.0
	_next_wound_pulse = REACH_SECONDS
	_wound_pulse_index = 0


func advance(delta: float) -> void:
	_age += maxf(delta, 0.0)


func brace_weight() -> float:
	return smoothstep(0.0, REACH_SECONDS, _age)


func take_wound_pulse() -> bool:
	if _age < _next_wound_pulse:
		return false
	# Do not catch up missed pulses when the enemy becomes visible again.
	_next_wound_pulse = _age + WOUND_PULSE_INTERVALS[_wound_pulse_index]
	_wound_pulse_index = (_wound_pulse_index + 1) % WOUND_PULSE_INTERVALS.size()
	return true


func wound_side(screen_hit: Vector2, mirror: float) -> float:
	# Fix the side in the painted body so the hand stays on the same spot
	# when facing turns and the billboard is mirrored.
	if _wound_side == 0.0:
		var across := screen_hit.normalized().x
		_wound_side = signf(across * mirror) if absf(across) > 0.18 and mirror != 0.0 else -1.0
	return _wound_side


func apply_body(body_copy: Node2D, mirror: float, screen_hit: Vector2, armed: bool) -> Sprite2D:
	var pivot := body_copy.get_node(^"BodyPivot") as Node2D
	var upper := pivot.get_node(^"Head") as Sprite2D
	var hand := pivot.get_node(^"LeftHand") as Sprite2D
	var side := wound_side(screen_hit, mirror)
	var reach := brace_weight()
	RIG.sample(&"wound_hold", minf(_age, REACH_SECONDS))
	var bend := RIG.joint(&"chest")
	var palm_roll := RIG.joint(&"hand_l").z
	RIG.sample(&"wound_strain", RIG.local_time(&"wound_strain", maxf(0.0, _age-REACH_SECONDS), true))
	var strain := RIG.joint(&"chest")
	pivot.position += Vector2(side * bend.x, bend.y + strain.y * reach)
	pivot.rotation += side * (bend.z + strain.z * reach)
	var chest := upper.position + upper.get_rect().position + TORSO_CENTER
	var palm := chest + Vector2(side * 4.0, -0.25)
	var hand_center := hand.get_rect().get_center()
	var from := Vector2(-7.5, chest.y - 1.0) - hand_center if armed else hand.position
	hand.position = from.lerp(palm - hand_center, reach)
	hand.rotation = side * palm_roll
	hand.z_index = 1
	hand.show()
	return hand


func apply_weapon(weapon_copy: Node2D) -> void:
	var support_hand := weapon_copy.get_node_or_null(SUPPORT_GRIP) as Sprite2D
	if is_instance_valid(support_hand):
		support_hand.hide()
