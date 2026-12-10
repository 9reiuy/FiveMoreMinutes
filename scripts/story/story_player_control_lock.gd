class_name StoryPlayerControlLock
extends RefCounted

## A temporary hold on this actor's movement, attacks and rolls. Releasing one
## performance keeps other concurrent holds active, including their weapon pose.
enum Mode { CUTSCENE, COMBAT_DIALOGUE }
const STATE_META := &"_story_player_control_lock"

class HeldActions:
	var movement: bool
	var attack: bool
	var dash: bool
	var keep_pose: bool
	var dialogue_before: bool
	var dialogue_count := 0
	var holders: Dictionary[int, bool] = {}

	func _init(player: CharacterBody2D) -> void:
		movement = player.movement_enabled
		attack = player.attacking_enabled
		dash = player.dash_enabled
		keep_pose = player._keep_weapon_pose

	func remove_holder(player: CharacterBody2D, id: int, mode: Mode) -> void:
		if not holders.erase(id):
			return
		if mode == Mode.COMBAT_DIALOGUE:
			dialogue_count -= 1
			if dialogue_count == 0:
				player.combat_dialogue_active = dialogue_before
		if holders.is_empty():
			if not player.dead:
				player.movement_enabled = movement
				player.set_attacking_enabled(attack, keep_pose)
				if holders.is_empty():
					player.set_dash_enabled(dash)
			if holders.is_empty():
				player.remove_meta(STATE_META)
		elif not player.dead:
			var remaining_pose := not holders.values().has(false)
			if player._keep_weapon_pose != remaining_pose:
				player.set_attacking_enabled(false, remaining_pose)

var _player: CharacterBody2D
var _mode: Mode
var _state: HeldActions
var _id: int
var actor: CharacterBody2D:
	get:
		return _player if is_instance_valid(_player) else null


func _init(player: CharacterBody2D, mode := Mode.CUTSCENE) -> void:
	_player = player
	_mode = mode
	_id = get_instance_id()


func hold(keep_weapon_pose := false) -> void:
	if not is_instance_valid(_player):
		return
	if _state == null:
		if _player.has_meta(STATE_META):
			_state = _player.get_meta(STATE_META)
		else:
			_state = HeldActions.new(_player)
			_player.set_meta(STATE_META, _state)
		if _mode == Mode.COMBAT_DIALOGUE:
			if _state.dialogue_count == 0:
				_state.dialogue_before = _player.combat_dialogue_active
			_state.dialogue_count += 1
			_player.combat_dialogue_active = true
	var state := _state
	state.holders[_id] = keep_weapon_pose
	_player.movement_enabled = false
	_player.set_attacking_enabled(false, not state.holders.values().has(false))
	if not state.holders.is_empty():
		_player.set_dash_enabled(false)


func release() -> void:
	var state := _state
	_state = null
	if state != null and is_instance_valid(_player):
		state.remove_holder(_player, _id, _mode)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _state != null and is_instance_valid(_player):
		_state.remove_holder(_player, _id, _mode)
