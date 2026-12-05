extends Node2D
## Style 5A diegetic status module: brutalist chamfered hazard twin-blade.
## Left crimson blade = HP (always unobstructed + damage trail + low-HP pulse);
## Right 8 skewed cells = Time-Stop & Roll reserve; above HP = animated hazard
## warning stripes that freeze dead-still while Time-Stop is active.
## The local origin is the middle of the bar. The HUD supplies an unscaled clock.

const TIME_RESERVE := preload("res://scripts/dream/player_time_reserve.gd")
const METER_SHADER := preload("res://shaders/ui/player_time_reserve_meter.gdshader")
const HALF_HEIGHT := 16.5
const SURFACE_SIZE := Vector2(26.0, 44.0)
const GAIN_HOLD := 0.10
const GAIN_RISE := 0.32
const TRAIL_HOLD := 0.08
const TRAIL_DECAY_RATE := 1.15
const HEALTH_HOLD := 1.80
const RESERVE_HOLD := TIME_RESERVE.QUIET_HOLD
const FADE_SECONDS := TIME_RESERVE.FADE_SECONDS

var _capacity := 1.0
var _hp_trail := 1.0
var _trail_hold_left := 0.0
var _reserve := 1.0
var _filled := 1.0
var _gain_start := 1.0
var _gain_age := 0.0
var _blue_alpha := 0.0
var _meter_alpha := 0.0
var _hold_left := 0.0
var _fade_age := 0.0
var _draining := false
var _pulse_time := 0.0
var _hazard_phase := 0.0

var _surface: ColorRect
var _material: ShaderMaterial


func _init() -> void:
	hide()


func _ready() -> void:
	_ensure_surface()
	_sync_material()


func is_revealed() -> bool:
	return _draining or _meter_alpha > 0.0


func _ensure_surface() -> void:
	if _surface != null:
		return
	_material = ShaderMaterial.new()
	_material.shader = METER_SHADER
	_material.set_shader_parameter(&"canvas_size", SURFACE_SIZE)
	_surface = ColorRect.new()
	_surface.name = "ReserveArcSurface"
	_surface.size = SURFACE_SIZE
	_surface.position = -SURFACE_SIZE * 0.5
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.material = _material
	add_child(_surface)


func set_capacity_silently(fraction: float) -> void:
	var next := clampf(fraction, 0.0, 1.0)
	_capacity = next
	_hp_trail = next
	_trail_hold_left = 0.0
	_sync_material()


func set_capacity(fraction: float) -> void:
	var next := clampf(fraction, 0.0, 1.0)
	if is_equal_approx(next, _capacity):
		return
	if next < _capacity:
		_hp_trail = maxf(_hp_trail, _capacity)
		_trail_hold_left = TRAIL_HOLD
	else:
		_hp_trail = maxf(_hp_trail, next)
		_trail_hold_left = 0.0
	_capacity = next
	_reveal(HEALTH_HOLD, false)


func set_reserve_silently(fraction: float) -> void:
	_reserve = clampf(fraction, 0.0, 1.0)
	_filled = _reserve
	_gain_start = _reserve
	_gain_age = 0.0
	_sync_material()


func sync_draining(active: bool) -> void:
	if _draining == active:
		return
	_draining = active
	if _draining:
		_reveal(RESERVE_HOLD, true)
	else:
		_sync_material()


func reset_meter(value: float) -> void:
	_draining = false
	_hp_trail = _capacity
	_trail_hold_left = 0.0
	_hold_left = 0.0
	_fade_age = 0.0
	_meter_alpha = 0.0
	_blue_alpha = 0.0
	set_reserve_silently(value)
	hide()


func show_toggle(value: float, draining: bool) -> void:
	_draining = draining
	set_reserve(value)
	_reveal(RESERVE_HOLD, true)


func set_reserve(value: float) -> void:
	var next := clampf(value, 0.0, 1.0)
	if is_equal_approx(next, _reserve):
		_sync_material()
		return
	if next > _reserve:
		_gain_start = _filled
		_gain_age = 0.0
	else:
		_filled = minf(_filled, next)
	_reserve = next
	_reveal(RESERVE_HOLD, true)


func advance_real(delta: float, quiet_age: float) -> void:
	if not is_revealed():
		if visible:
			hide()
		return
	if delta < 0.0:
		delta = 0.0
	var dirty := false
	var needs_pulse := (_draining and _blue_alpha > 0.01) or _capacity <= 0.25
	if needs_pulse:
		_pulse_time += delta
		dirty = true

	# Lost-HP hazard warning stripes scroll steadily in real time and freeze on Time-Stop.
	if _capacity < 0.994 and not _draining:
		_hazard_phase = fposmod(_hazard_phase + delta * 0.45, 1.0)
		dirty = true

	if _hp_trail > _capacity + 0.001:
		if _trail_hold_left > 0.0:
			_trail_hold_left = maxf(0.0, _trail_hold_left - delta)
		else:
			_hp_trail = maxf(_capacity, _hp_trail - delta * TRAIL_DECAY_RATE)
		dirty = true
	elif _hp_trail < _capacity:
		_hp_trail = _capacity
		dirty = true

	if _blue_alpha > 0.0:
		var blue_fade := 1.0 if _draining else 1.0 - smoothstep(TIME_RESERVE.QUIET_HOLD, TIME_RESERVE.QUIET_HOLD + TIME_RESERVE.FADE_SECONDS, quiet_age)
		if not is_equal_approx(blue_fade, _blue_alpha):
			_blue_alpha = blue_fade
			dirty = true
		if _blue_alpha <= 0.0:
			_blue_alpha = 0.0
			_filled = _reserve
			_gain_start = _reserve
			_gain_age = 0.0
			dirty = true
		elif _filled < _reserve:
			_gain_age += delta
			var rise := smoothstep(GAIN_HOLD, GAIN_HOLD + GAIN_RISE, _gain_age)
			var fill := clampf(lerpf(_gain_start, _reserve, rise), _filled, _reserve)
			if not is_equal_approx(fill, _filled):
				_filled = fill
				dirty = true

	if _draining:
		_hold_left = maxf(_hold_left, RESERVE_HOLD)
		_fade_age = 0.0
		if not is_equal_approx(_meter_alpha, 1.0):
			_meter_alpha = 1.0
			dirty = true
	else:
		var fade_step := 0.0
		if _hold_left > 0.0:
			var overshoot := delta - _hold_left
			_hold_left = maxf(0.0, _hold_left - delta)
			if overshoot > 0.0:
				fade_step = overshoot
		else:
			fade_step = delta
		if fade_step > 0.0:
			_fade_age += fade_step
			var next_alpha := 1.0 - smoothstep(0.0, FADE_SECONDS, _fade_age)
			if not is_equal_approx(next_alpha, _meter_alpha):
				_meter_alpha = next_alpha
				dirty = true
			if _meter_alpha <= 0.0:
				_meter_alpha = 0.0
				_blue_alpha = 0.0
				_hp_trail = _capacity
				_trail_hold_left = 0.0
				set_reserve_silently(_reserve)
				hide()
				return

	if dirty:
		_sync_material()


func hide_immediately() -> void:
	reset_meter(_reserve)


func _reveal(hold_seconds: float, emphasize_reserve: bool) -> void:
	_meter_alpha = 1.0
	_fade_age = 0.0
	_hold_left = maxf(_hold_left, hold_seconds)
	if emphasize_reserve:
		_blue_alpha = 1.0
	show()
	_sync_material()


func _sync_material() -> void:
	_ensure_surface()
	if _material == null:
		return
	_material.set_shader_parameter(&"capacity", _capacity)
	_material.set_shader_parameter(&"hp_trail", _hp_trail)
	_material.set_shader_parameter(&"reserve_filled", _filled)
	_material.set_shader_parameter(&"reserve_target", _reserve)
	_material.set_shader_parameter(&"blue_alpha", _blue_alpha)
	_material.set_shader_parameter(&"meter_alpha", _meter_alpha)
	_material.set_shader_parameter(&"draining", 1.0 if _draining else 0.0)
	_material.set_shader_parameter(&"pulse_time", _pulse_time)
	_material.set_shader_parameter(&"hazard_phase", _hazard_phase)
