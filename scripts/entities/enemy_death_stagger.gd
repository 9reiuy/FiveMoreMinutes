extends RefCounted
## Ground, flight and articulated bodies use the same three impulses in gameplay pixels.
## Only the damage owner holds this state. Hit proxies forward to that owner.
const STEPS := [Vector3(0.08, 0.38, 14), Vector3(0.46, 0.82, 10), Vector3(0.94, 1.32, 6)]
const DURATION := 1.48
const DEFAULT_CHANCE := 0.05
# A death reaction must not advance encounter, AI or loot randomness.
static var _chance_rng := RandomNumberGenerator.new()

var heading: Vector2
var age := 0.0
var _step := 0
var _phase := 0.0
var _travel := 0.0
var _credit: WeakRef


func _init(facing: Vector2, impact: Vector2, instigator: Node = null) -> void:
	var forward := facing.normalized() if not facing.is_zero_approx() else Vector2.RIGHT
	var away := impact.normalized() if impact.is_finite() else Vector2.ZERO
	var along := forward if away.dot(forward) >= 0.0 else -forward
	heading = (along * 0.70 + away * 0.30).normalized()
	if is_instance_valid(instigator):
		_credit = weakref(instigator)


func advance(delta: float) -> Vector2:
	age = minf(age + maxf(0.0, delta), DURATION)
	var distance := 0.0
	for i in STEPS.size():
		var step: Vector3 = STEPS[i]
		if age < step.x:
			break
		_step = i
		_phase = clampf(inverse_lerp(step.x, step.y, age), 0.0, 1.0)
		distance += step.z * smoothstep(0.0, 1.0, _phase)
	var motion := heading * (distance - _travel)
	_travel = distance
	return motion


func sway() -> float:
	return sin(PI * _phase) * (1.0 if _step % 2 == 0 else -1.0)


func sag() -> float:
	return smoothstep(0.60, DURATION, age)


static func is_residual_damage(source: StringName) -> bool:
	return source in [&"burning", &"player_burning", &"scientist_poison"]


static func roll_on_lethal(world: Node) -> bool:
	var chance := DEFAULT_CHANCE
	if is_instance_valid(world) and &"enemy_death_stagger_chance" in world:
		chance = world.enemy_death_stagger_chance
	return chance >= 1.0 or (chance > 0.0 and _chance_rng.randf() < chance)


## A mechanical actor supplies a disarm pose, physical movement and its usual defeat.
## Its ordinary damage code only runs when this returns false.
static func intercept_machine_hit(unit: Node, health: float, damage: float, facing: Vector2,
		impact: Vector2, instigator: Node, source: StringName) -> bool:
	if unit.death_stagger != null:
		if damage > 0.0 and not is_residual_damage(source):
			unit._die(instigator)
		return true
	if damage < health or damage <= 0.0:
		return false
	if source == &"player_projectile_parry" or is_residual_damage(source) or not roll_on_lethal(unit.world):
		unit._die(instigator)
		return true
	unit.death_stagger = new(facing, impact, instigator)
	unit._disarm_for_stagger(minf(health, 1.0))
	return true


func advance_machine(delta: float, apply_motion: Callable, defeat: Callable) -> void:
	var displacement := advance(delta)
	apply_motion.call(displacement, delta)
	if age >= DURATION:
		var instigator: Node = _credit.get_ref() if _credit != null else null
		defeat.call(instigator)
