extends Node
var _cached_dream_world: Node

const SFX := preload("res://scripts/audio/sfx_manager.gd")
const PROJECTILE_SCENE := preload("res://scenes/entities/basic_projectile.tscn")
const FIREARM_RULES := preload("res://scripts/dream/dream_firearm_rules.gd")

signal weapon_fired(recoil_multiplier: float)
@export_enum("assault_rifle", "mp5", "m24") var weapon_id: String = "assault_rifle"

var damage := 3.0
var attack_interval := 0.15
var attack_range := 270.0
var projectile_speed := 180.0
var active := false:
	set(value):
		active = value
		if not active:
			_reset_spread()
var cooldown_left := 0.0
var recoil_multiplier := 1.5
var extra_attack_chance := 0.0
var extra_attack_delay := 0.08
## Total cone angle, in degrees. Sustained fire adds one degree per real shot.
@export_range(0.0, 30.0, 0.1) var base_spread_degrees := 2.0
@export_range(0.0, 30.0, 0.1) var max_spread_degrees := 6.0
@export_range(0.0, 5.0, 0.1) var spread_growth_per_shot := 1.0
@export_range(0.01, 2.0, 0.01) var spread_recovery_seconds := 0.25
var current_spread_degrees := 2.0
var _trigger_was_held := false


func configure_weapon(config: DemoConfig, permanent_upgrades: Dictionary = {}) -> void:
	var parameters: Dictionary = FIREARM_RULES.parameters(config, StringName(weapon_id))
	damage = float(parameters.damage)
	var attack_speed := 1.0 + int(permanent_upgrades.get("prefrontal", 0)) * config.prefrontal_attack_speed_per_level
	attack_interval = config.weapon_interval_for_rate(float(parameters.interval)) / maxf(attack_speed, 0.01)
	attack_range = float(parameters.range) + int(permanent_upgrades.get("visual_cortex", 0)) * config.visual_cortex_range_per_level * FIREARM_RULES.range_multiplier(StringName(weapon_id))
	projectile_speed = float(parameters.speed)
	recoil_multiplier = config.assault_rifle_recoil_multiplier
	if weapon_id == DreamGunAtlas.M24_ID:
		recoil_multiplier *= 2.0
	_reset_spread()


func _process(delta: float) -> void:
	if not active:
		if weapon_id == DreamGunAtlas.M24_ID:
			cooldown_left = maxf(0.0, cooldown_left - delta)
			_trigger_was_held = false
		return
	cooldown_left -= delta
	var trigger_held: bool = get_parent().should_trigger_weapon_attack()
	if weapon_id == DreamGunAtlas.M24_ID:
		var raw_trigger: bool = get_parent()._has_weapon_attack_input()
		trigger_held = trigger_held and not _trigger_was_held
		_trigger_was_held = raw_trigger
	var spread_scale := FIREARM_RULES.spread_multiplier(StringName(weapon_id))
	if not trigger_held:
		var recovery_rate := (maxf(max_spread_degrees, base_spread_degrees) - base_spread_degrees) * spread_scale / maxf(spread_recovery_seconds, 0.001)
		current_spread_degrees = move_toward(current_spread_degrees, base_spread_degrees * spread_scale, recovery_rate * maxf(delta, 0.0))
	if cooldown_left > 0.0 or not trigger_held:
		return
	if not get_parent().try_consume_ammo_for_attack():
		return
	cooldown_left = attack_interval
	if weapon_id == DreamGunAtlas.M24_ID:
		get_parent()._update_held_weapon_aim()
	_fire(get_parent().get_aim_direction(), true)
	weapon_fired.emit(recoil_multiplier)



func _dream_world() -> Node:
	if is_instance_valid(_cached_dream_world):
		return _cached_dream_world
	if not is_inside_tree():
		return null
	if weapon_id == DreamGunAtlas.M24_ID:
		_cached_dream_world = get_parent()._dream_world()
		return _cached_dream_world
	_cached_dream_world = get_tree().get_first_node_in_group(&"dream_world")
	return _cached_dream_world


func _fire(direction: Vector2, allow_extra: bool, centered := false) -> void:
	if weapon_id == DreamGunAtlas.M24_ID and not get_parent().is_m24_scope_active():
		return
	var world := _dream_world()
	var origin: Vector2 = get_parent().get_projectile_origin()
	var projectile := PROJECTILE_SCENE.instantiate()
	var projectile_spawned := false
	var spread := 0.0 if centered or weapon_id == DreamGunAtlas.M24_ID else current_spread_degrees
	var shot_direction: Vector2 = FIREARM_RULES.player_directions(get_parent(), StringName(weapon_id), direction, 1, spread)[0]
	FIREARM_RULES.setup_projectile(projectile, shot_direction, damage, attack_range, projectile_speed, &"player", get_parent() as Node2D, StringName(weapon_id))
	# Register the bridge only after the real 2D projectile has its muzzle origin;
	# the projectile itself remains the authoritative moving gameplay object.
	projectile.global_position = origin
	if world != null:
		world.add_projectile(projectile, get_parent() as Node2D)
		projectile_spawned = projectile.is_inside_tree()
		var muzzle_direction := shot_direction if FIREARM_RULES.has_player_spread_penalty(get_parent(), StringName(weapon_id)) else direction
		world.spawn_weapon_muzzle(origin, muzzle_direction, StringName(weapon_id), get_parent() as Node2D)
		world.spawn_shell_ejection(origin, direction, StringName(weapon_id))
	else:
		var fallback_parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
		fallback_parent.add_child(projectile)
		projectile.global_position = origin
		projectile_spawned = projectile.is_inside_tree()
	if projectile_spawned:
		var spread_scale := FIREARM_RULES.spread_multiplier(StringName(weapon_id))
		current_spread_degrees = clampf(current_spread_degrees + spread_growth_per_shot * spread_scale, base_spread_degrees * spread_scale, maxf(max_spread_degrees, base_spread_degrees) * spread_scale)
		if get_parent().has_method("on_firearm_volley_spawned"):
			get_parent().on_firearm_volley_spawned(StringName(weapon_id), direction, recoil_multiplier)
		SFX.play_at_contact(world, &"gunshot", origin, .65, 42.0)
	if allow_extra and randf() < extra_attack_chance:
		await get_tree().create_timer(extra_attack_delay, false).timeout
		if active and is_instance_valid(get_parent()) and not get_parent().dead:
			_fire(direction, false)


func _reset_spread() -> void:
	current_spread_degrees = base_spread_degrees * FIREARM_RULES.spread_multiplier(StringName(weapon_id))


func set_extra_attack(chance: float, delay: float) -> void:
	extra_attack_chance = clampf(chance, 0.0, 1.0)
	extra_attack_delay = maxf(delay, 0.0)


func get_cooldown_progress() -> float:
	return clampf(1.0 - cooldown_left / maxf(attack_interval, 0.001), 0.0, 1.0)


func apply_damage_upgrade(multiplier: float) -> void:
	damage *= multiplier


func apply_attack_speed_upgrade(multiplier: float) -> void:
	attack_interval /= maxf(multiplier, 0.01)


func apply_range_upgrade(pixels: float) -> void:
	attack_range += pixels * FIREARM_RULES.range_multiplier(StringName(weapon_id))
