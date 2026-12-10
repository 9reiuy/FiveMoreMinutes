extends SceneTree

const Hold := preload("res://scripts/story/story_player_control_lock.gd")

class Actor extends CharacterBody2D:
	var movement_enabled := true
	var attacking_enabled := false
	var dash_enabled := true
	var combat_dialogue_active := false
	var _keep_weapon_pose := true
	var dead := false
	var attack_observer: Callable

	func set_attacking_enabled(value: bool, keep_pose := false) -> void:
		attacking_enabled = value
		_keep_weapon_pose = not value and keep_pose
		if attack_observer.is_valid():
			var callback := attack_observer
			attack_observer = Callable()
			callback.call()

	func set_dash_enabled(value: bool) -> void:
		dash_enabled = value and not dead

class SceneOwner extends Node:
	var control_lock: RefCounted

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error(label)


func _run() -> void:
	var player := Actor.new()
	root.add_child(player)
	var story := Hold.new(player)
	var dialogue := Hold.new(player, Hold.Mode.COMBAT_DIALOGUE)
	story.hold(true)
	dialogue.hold()
	dialogue.hold()
	_check(not player.movement_enabled and not player.attacking_enabled and not player.dash_enabled, "all actions held")
	_check(player.combat_dialogue_active and not player._keep_weapon_pose, "dialogue requests hidden weapon")
	story.release()
	_check(not player.movement_enabled and not player.dash_enabled, "out-of-order release retains the later lock")
	story.release()
	dialogue.release()
	_check(player.movement_enabled and not player.attacking_enabled and player.dash_enabled, "restore previous partial permissions")
	_check(not player.combat_dialogue_active and player._keep_weapon_pose, "restore the previous pose and combat state")
	_check(not player.has_meta(Hold.STATE_META), "last release detaches state")
	player.combat_dialogue_active = true
	var second := Hold.new(player, Hold.Mode.COMBAT_DIALOGUE)
	dialogue.hold(true)
	second.hold()
	second.release()
	_check(player.combat_dialogue_active and player._keep_weapon_pose and not player.movement_enabled, "LIFO release retains original hold and pose")
	dialogue.release()
	_check(player.combat_dialogue_active, "previously active combat dialogue remains active")

	player.attack_observer = story.release
	story.hold()
	_check(player.movement_enabled and player.dash_enabled, "synchronous cancellation during acquisition restores all actions")
	story.hold()
	player.attack_observer = second.hold
	story.release()
	_check(not player.movement_enabled and not player.dash_enabled, "new hold during restoration keeps all actions disabled")
	second.release()
	_check(player.movement_enabled and player.dash_enabled, "reentrant hold retains the first baseline")

	var director := SceneOwner.new()
	root.add_child(director)
	director.control_lock = Hold.new(player)
	director.control_lock.hold()
	director.queue_free()
	await process_frame
	await process_frame
	_check(player.movement_enabled and player.dash_enabled, "freeing the scene owner releases the last lock")
	var replacement := Actor.new()
	root.add_child(replacement)
	replacement.dash_enabled = false
	var replacement_hold := Hold.new(replacement)
	replacement_hold.hold()
	story.hold()
	player.free()
	story.release()
	_check(story.actor == null and not replacement.movement_enabled, "destroyed actor cannot restore a replacement")
	replacement_hold.release()
	_check(replacement.movement_enabled and not replacement.dash_enabled, "replacement owns a separate baseline")
	replacement_hold.hold()
	replacement.dead = true
	replacement_hold.release()
	_check(not replacement.movement_enabled and not replacement.attacking_enabled and not replacement.dash_enabled, "death keeps gameplay disabled")
	replacement.free()
	print("STORY_CONTROL_LOCK checks=", _checks, " failures=", _failures)
	quit(1 if _failures else 0)
