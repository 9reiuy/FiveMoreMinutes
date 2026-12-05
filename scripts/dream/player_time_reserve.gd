extends RefCounted
## Owned by the player so a camera or floor transition cannot refill the pool.

signal changed(seconds: float)
signal toggled(seconds: float, active: bool)
signal capacity_changed(seconds_ceiling: float)
signal recovered_passively(seconds: float)
signal reserve_reset

const CAPACITY := 20.0
const SECONDS_PER_KILL := 0.5
const ROLL_COST := 1.0
const QUIET_HOLD := 0.85
const FADE_SECONDS := 0.24
const RECOVERY_RATE := 1.0

var seconds := CAPACITY
var capacity := CAPACITY
var active := false
var quiet_age := QUIET_HOLD + FADE_SECONDS


func toggle() -> void:
	active = not active and seconds > 0.0
	quiet_age = 0.0
	toggled.emit(seconds, active)


func cancel() -> void:
	active = false


func spend(real_seconds: float) -> void:
	if active:
		_consume(real_seconds)


func spend_roll() -> void:
	_consume(ROLL_COST)


func set_health(current: float, maximum: float) -> void:
	var ratio := clampf(current / maximum, 0.0, 1.0) if maximum > 0.0 else 0.0
	var next_capacity := CAPACITY * ratio
	if next_capacity == capacity:
		return
	capacity = next_capacity
	_set_action_seconds(minf(seconds, capacity), true)


func advance_recovery(real_delta: float) -> void:
	if active or real_delta <= 0.0:
		return
	var previous_age := quiet_age
	quiet_age += real_delta
	var time_after_fade := quiet_age - maxf(previous_age, QUIET_HOLD + FADE_SECONDS)
	if time_after_fade <= 0.0 or seconds >= capacity:
		return
	seconds = minf(capacity, seconds + time_after_fade * RECOVERY_RATE)
	recovered_passively.emit(seconds)


func _consume(amount: float) -> void:
	if amount <= 0.0 or seconds <= 0.0:
		return
	_set_action_seconds(maxf(0.0, seconds - amount))


func _set_action_seconds(next_seconds: float, report_capacity: bool = false) -> void:
	var blue_changed := seconds != next_seconds
	var ended_slow_time := active and next_seconds == 0.0
	if blue_changed:
		seconds = next_seconds
		quiet_age = 0.0
		if ended_slow_time:
			active = false
	if report_capacity:
		capacity_changed.emit(capacity)
	if blue_changed:
		changed.emit(seconds)
		if ended_slow_time:
			toggled.emit(seconds, false)


func restore_kill() -> void:
	if seconds >= capacity:
		return
	_set_action_seconds(minf(capacity, seconds + SECONDS_PER_KILL))


func reset(remaining: float = CAPACITY) -> void:
	active = false
	seconds = clampf(remaining, 0.0, capacity)
	quiet_age = QUIET_HOLD + FADE_SECONDS
	reserve_reset.emit()
