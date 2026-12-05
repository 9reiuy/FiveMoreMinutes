extends RefCounted

const DOOR_INSTIGATOR_META := &"door_combat_instigator_id"


static func player_for_damage(world: Node, source: StringName,
		victim: Node = null, hit_origin: Vector2 = Vector2.INF) -> Node:
	if not is_instance_valid(world):
		return null
	var player := world.get(&"player") as Node2D
	if not is_instance_valid(player) or not player.is_in_group(&"dream_player"):
		return null
	if source == &"door_impact" and is_instance_valid(victim):
		return player if victim.get_meta(DOOR_INSTIGATOR_META, 0) == player.get_instance_id() else null
	# Units without a knockdown method get the kick marker and hit origin,
	# while EmployeeEnemy receives the explicit damage source.
	if is_instance_valid(victim) and victim.get_meta(&"last_damage_source", &"") == &"kick":
		victim.remove_meta(&"last_damage_source")
		if source == &"" and hit_origin.is_equal_approx(player.global_position):
			return player
	if source in [&"kick", &"lucille", &"books", &"throw", &"player_punch", &"player_melee",
			&"player_projectile", &"player_vehicle_impact", &"player_burning"]:
		return player
	var source_name := String(source)
	if (source_name.begins_with("player_projectile_") or source_name.begins_with("player_throw_")
			or source_name.begins_with("player_punch_") or source_name.begins_with("player_melee_")):
		return player
	return null


static func award(killer: Node) -> void:
	if not is_instance_valid(killer) or not killer.is_inside_tree():
		return
	var controller := killer.get_tree().get_first_node_in_group(&"dream_time_controller")
	if is_instance_valid(controller) and controller.has_method(&"award_manual_time_kill"):
		controller.call(&"award_manual_time_kill", killer)
