extends Node3D
## One launched round. TrainChapter owns its selected coupling and resolves the hit.

const FREIGHT := preload("res://scripts/levels/chapter_01/freight_art.gd")
const SFX := preload("res://scripts/audio/sfx_manager.gd")
const LAUNCH := preload("res://sfx/combat_machinery/crawler_cannon_fire.res")
const SMOKE_INTERVAL := 0.065

var active := false
var impact := Vector3.ZERO
var _effects: Node3D
var _start := Vector3.ZERO
var _rise := Vector3.ZERO
var _descent := Vector3.ZERO
var _elapsed := 0.0
var _duration := 0.0
var _smoke_left := 0.0


func _ready() -> void:
	var model := FREIGHT.build_missile_projectile(self)
	model.scale = Vector3.ONE * 0.48
	hide()


func launch(origin: Vector3, endpoint: Vector3, effects: Node3D) -> void:
	_start = origin
	impact = endpoint
	_effects = effects
	var toward := endpoint - origin
	var rise := clampf(toward.length() * .12, 3.4, 5.3)
	# Clear the near wall as the rocket climbs, then drop onto the open joint.
	_rise = origin + Vector3(toward.x * .17, rise, toward.z * .78)
	_descent = endpoint + Vector3(-toward.x * .18, rise, -toward.z * .55)
	_duration = clampf(.55 + toward.length() * .019, .83, 1.55)
	_elapsed = 0.0
	_smoke_left = 0.0
	active = true
	show()
	_pose(0.0)
	_effects.emit_muzzle(_effects.to_local(origin), (_rise - origin).normalized())
	SFX.play_world_sfx_3d(&"enemy_fire_cue", origin, -5.0, 48.0, LAUNCH)


func advance(delta: float) -> bool:
	if not active:
		return false
	_elapsed = minf(_elapsed + delta, _duration)
	_pose(_elapsed / _duration)
	if _elapsed >= _duration:
		cancel()
		return true
	_smoke_left -= delta
	if _smoke_left <= 0.0:
		_smoke_left += SMOKE_INTERVAL
		var tail := global_position + global_basis.z * .32
		_effects.emit_smoke(_effects.to_local(tail), 2, .62)
	return false


func cancel() -> void:
	active = false
	hide()


func _pose(t: float) -> void:
	global_position = _start.bezier_interpolate(_rise, _descent, impact, t)
	var direction := _start.bezier_derivative(_rise, _descent, impact, t)
	if direction.length_squared() > .0001 and absf(direction.normalized().y) < .99:
		look_at(global_position + direction, Vector3.UP)
