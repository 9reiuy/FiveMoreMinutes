extends RefCounted

const PLAYER := preload("res://scripts/entities/dream_player.gd")

static func capture(player: PLAYER, with_ammo := false) -> Dictionary:
	var active := player.selected_weapon_id
	var reserve := player.melee_weapon_id if active == player.ranged_weapon_id else player.ranged_weapon_id
	var loadout := {"active": active, "reserve": reserve, "active_skin": player.get_weapon_skin_index(active),
		"reserve_skin": player.get_weapon_skin_index(reserve)}
	if with_ammo: loadout["ammo"] = player.ammo_states.duplicate(true)
	return loadout

static func restore(player: PLAYER, config: DemoConfig, upgrades: Dictionary, loadout: Dictionary) -> void:
	if loadout.is_empty():
		return
	player.configure_weapon("", config, upgrades)
	for slot: String in ["reserve", "active"]:
		var weapon := str(loadout.get(slot, ""))
		if not weapon.is_empty():
			player.equip_weapon(weapon, config, upgrades, int(loadout.get(slot + "_skin", -1)))
	if loadout.get("ammo") is Dictionary:
		player.ammo_states = loadout.ammo.duplicate(true)
		player._emit_ammo_state()
