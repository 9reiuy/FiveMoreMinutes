extends CanvasLayer
## The exit gunman's exchange uses the real corridor, actor, and equipped weapon.

const SPEECH := preload("res://scripts/ui/dialogue/speech_bubble_host.gd")
const CHOICE_LIST := preload("res://scripts/ui/dialogue/cinematic_choice_list.gd")
const CONTROL_LOCK := preload("res://scripts/story/story_player_control_lock.gd")
const MELEE := preload("res://scripts/dream/lucille_weapon.gd")
const SFX := preload("res://scripts/audio/sfx_manager.gd")
const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
const RICH_MARKUP := preload("res://scripts/ui/dialogue/dialogue_rich_markup.gd")
const YARN_PATH := YARN.REI_PROLOGUE
const YARN_NODE := &"Prologue_01_Maintenance"
const YARN_IDS := [&"wg_1", &"wg_2", &"wg_3", &"wg_4"]
const LINES := [
	{"text": "别...别杀我，我只是想要药", "shake": true, "choices": ["什么药"]},
	{"text": "就是公司统一发的 OHI-MED", "highlight": "OHI-MED", "choices": ["我为什么在这里"]},
	{"text": "公司安排的优化指标，我只是按命令行事"},
	{"text": "明明一切进展顺利...结果你突然醒来了", "choices": ["杀死", "不杀死"]},
]
const MED_COLOR := Color("#9EDCFF")
const LETTERS_PER_SECOND := 30.0
const BLIPS := preload("res://scripts/audio/dialogue_blips.gd")
var _voice := BLIPS.new()
const SPARE_LINGER := 1.25
const APPROACH_SPEED := 132.0
const CONVERSATION_RANGE := 68.0
const WALK_RETRY_SECONDS := .35
const WALK_STALL_SECONDS := .85

enum Beat { IDLE, FALL, WALK_IN, WAIT_FOR_ROUTE, TALK, APPROACH, ATTACK }

class WalkNavigation extends "res://scripts/dream/employee_navigation.gd":
	func _graph_point_clear(id: int) -> bool:
		# Use the actual player's feet and floor graph without enemy room limits.
		if not point_clear.has(id):
			var point := graph.get_point_position(id)
			query.transform = _transform_at(point)
			query.motion = Vector2.ZERO
			point_clear[id] = _floor_clear(point) and space.intersect_shape(query, 1).is_empty()
		return point_clear[id]

var world: Node3D
var guard: EmployeeEnemy
var beat := Beat.IDLE
var spared := false
var line := 0
var bubble: SPEECH.BUBBLE
var choices: CHOICE_LIST
var navigation: PixelOptionGroup
var buttons: Array[Button] = []
var _age := 0.0
var _revealed := false
var _attack := &""
var _swing: MELEE
var _attempts := 0
var _attack_retry_at := 0.0
var _control_lock: CONTROL_LOCK
var _crosshair_before := false
var _had_aim_override := false
var _aim_before: Variant
var _walk_navigation := WalkNavigation.new()
var _walk_cache: Dictionary = {}
var _walk_last_position := Vector2.ZERO
var _walk_stalled := 0.0
var _live_lines: Array[Dictionary] = []
var _line_parsed: Dictionary = {}
var _line_plain := ""
var _line_typing_duration := 0.0


func _reload_live_lines() -> void:
	_live_lines.clear()
	for i in LINES.size():
		var base := (LINES[i] as Dictionary).duplicate(true)
		var lid: StringName = YARN_IDS[i]
		base["text"] = YARN.get_line_text(YARN_PATH, YARN_NODE, lid, str(base["text"]))
		if base.has("choices"):
			base["choices"] = YARN.get_line_choice_texts(YARN_PATH, YARN_NODE, lid, base["choices"] as Array)
		_live_lines.append(base)


func _current_entry(index: int = -1) -> Dictionary:
	if _live_lines.is_empty():
		_reload_live_lines()
	var idx := line if index < 0 else index
	return _live_lines[clampi(idx, 0, _live_lines.size() - 1)]


func _ready() -> void:
	layer = 64
	add_child(_voice)
	bubble = SPEECH.mount(self)
	choices = CHOICE_LIST.new()
	choices.name = "WoundedGuardChoices"
	choices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(choices)
	navigation = PixelOptionGroup.new()
	navigation.show_selection_frame = false
	navigation.enable_hover_scale = false
	choices.add_child(navigation)
	var rows := VBoxContainer.new()
	add_child(rows)
	choices.attach(rows, navigation)
	for i in 2:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_choose.bind(i))
		rows.add_child(button)
		buttons.append(button)
	choices.conceal()


func is_active() -> bool:
	return beat != Beat.IDLE


func bind_guard(actor: EmployeeEnemy) -> void:
	guard = actor
	guard.force_wounded_crawl_on_lethal = true
	guard.wounded_crawl_started.connect(_on_guard_downed, CONNECT_ONE_SHOT)


func _on_guard_downed() -> void:
	var player: CharacterBody2D = world.player
	if player.dead or spared or is_active():
		return
	guard.wounded_crawl.hold_at_end = true
	guard.wounded_crawl_damage_locked = true
	_control_lock = CONTROL_LOCK.new(player, CONTROL_LOCK.Mode.COMBAT_DIALOGUE)
	_had_aim_override = player.has_meta(&"aim_direction_override")
	_aim_before = player.get_meta(&"aim_direction_override") if _had_aim_override else null
	var crosshair := _crosshair()
	_crosshair_before = crosshair != null and crosshair.visible
	_take_player_controls(player)
	_reload_live_lines()
	_walk_cache.clear()
	beat = Beat.FALL
	_age = 0.0


func _take_player_controls(player: CharacterBody2D) -> void:
	player.clear_scripted_locomotion()
	_control_lock.hold(true)
	var crosshair := _crosshair()
	if crosshair != null:
		crosshair.hide()


func advance(delta: float) -> void:
	if not is_active():
		return
	var player: CharacterBody2D = world.player
	if not is_instance_valid(guard) or not is_instance_valid(player) or _control_lock.actor != player or player.dead:
		_finish()
		return
	_age += delta
	var target := guard.hurtbox_collision.global_position
	var direction := player.global_position.direction_to(target)
	if not direction.is_zero_approx() and beat not in [Beat.ATTACK, Beat.WAIT_FOR_ROUTE]:
		player.set_meta(&"aim_direction_override", direction)
	match beat:
		Beat.FALL:
			if guard.wounded_crawl.fall_fraction >= 0.85:
				beat = Beat.WALK_IN
				_walk_last_position = player.global_position
				_walk_stalled = 0.0
				_walk_in(player, target, 0.0)
		Beat.WALK_IN, Beat.WAIT_FOR_ROUTE:
			_walk_in(player, target, delta)
		Beat.TALK:
			_advance_line()
		Beat.APPROACH:
			_prepare_attack(player, target, direction)
		Beat.ATTACK:
			_advance_attack(player, target)


func _walk_in(player: CharacterBody2D, target: Vector2, delta: float) -> void:
	if player.dashing or player.vault_active or player.airborne_knockback or player.kick_active:
		return
	var retry := beat == Beat.WAIT_FOR_ROUTE
	if retry and _age < WALK_RETRY_SECONDS:
		return
	var weapon: Node = player.get_active_weapon()
	var firearm := DreamGunAtlas.has_firearm(player.selected_weapon_id)
	if firearm:
		var ammo: Dictionary = player.get_ammo_status()
		firearm = int(ammo.current) > 0 or int(ammo.reserve) > 0
	var reach := minf(CONVERSATION_RANGE, _attack_reach(weapon, firearm) * .90)
	var origin := player.global_position
	if origin.distance_to(target) > reach or not world.is_room_projectile_path_clear(origin, target):
		var waypoint := _approach_waypoint(player, target, reach * .88)
		if retry:
			_age = 0.0
			if not waypoint.is_finite():
				return
			_take_player_controls(player)
			beat = Beat.WALK_IN
			_walk_last_position = origin
			_walk_stalled = 0.0
		if origin.distance_squared_to(_walk_last_position) >= 9.0:
			_walk_last_position = origin
			_walk_stalled = 0.0
		else:
			_walk_stalled += delta
		if not waypoint.is_finite() or _walk_stalled >= WALK_STALL_SECONDS:
			# Let Rei move or clear an obstruction. Keep the living guard and his
			# pending choice until a route opens, even after the original hit.
			_control_lock.release()
			_restore_player_presentation(player)
			_walk_cache.clear()
			beat = Beat.WAIT_FOR_ROUTE
			_age = 0.0
		else:
			_walk_toward_waypoint(player, waypoint)
		return
	player.clear_scripted_locomotion()
	if retry:
		_take_player_controls(player)
	# While Rei crosses the corridor the gameplay camera stays with her. Tighten
	# to a two-shot once the wounded guard and player can share the conversation.
	world.begin_dialogue_focus(guard, Dream3DDialogueCamera.FocusMode.CONVERSATION)
	_show_line(0)


func _attack_reach(weapon: Node, firearm: bool) -> float:
	return weapon.attack_range * .84 if firearm or weapon is MELEE else world.config.kick_range * .72


func _approach_waypoint(player: CharacterBody2D, target: Vector2, distance: float) -> Vector2:
	var origin := player.global_position
	var marks: Array[Vector2] = []
	for direction: Vector2 in [target.direction_to(origin), Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var mark := target + direction * distance
		if not _walk_navigation.is_position_clear(world, player, mark) or not world.is_room_projectile_path_clear(mark, target):
			continue
		if _walk_segment_clear(player, origin, mark):
			return mark
		marks.append(mark)
	for mark in marks:
		var waypoint := _walk_navigation.next_target(world, player, mark, _walk_cache)
		var route: Dictionary = _walk_cache.get(player.get_instance_id(), {})
		var path: PackedVector2Array = route.get("path", PackedVector2Array())
		# A partial chase route is useful for enemies. A cinematic needs to
		# reach an actual speaking position before taking the player's controls.
		if (path.is_empty() or route.get("finish") != Vector2i((mark / WalkNavigation.STEP).round())
				or not _walk_segment_clear(player, path[-1], mark)):
			continue
		if origin.distance_squared_to(waypoint) > 1.0 and _walk_segment_clear(player, origin, waypoint):
			return waypoint
		# Place Rei on the first nearby grid point before turning a tight corner.
		var index: int = route.get("index", 0)
		if index > 0 and index <= path.size():
			var corner := path[index - 1]
			if origin.distance_squared_to(corner) > .1 and _walk_segment_clear(player, origin, corner):
				return corner
	return Vector2.INF


func _walk_toward_waypoint(player: CharacterBody2D, waypoint: Vector2) -> void:
	var motion := waypoint - player.global_position
	player.set_scripted_locomotion(motion, minf(APPROACH_SPEED, motion.length() * 16.0))


func _walk_segment_clear(player: CharacterBody2D, origin: Vector2, destination: Vector2) -> bool:
	var start := player.global_transform
	start.origin = origin
	return not player.test_move(start, destination - origin)


func _get_speech_anchor() -> Vector2:
	var ground := guard.wounded_crawl.ground_contact(guard)
	# Leave room for the lifted head at the top of each pull. A stable
	# anchor keeps the caption from bobbing with every stroke.
	var head: Vector3 = world.get_gameplay_world_position(ground, 0.74)
	return world.player.get_presentation_hud_position(world.camera_3d.unproject_position(head))


func _show_line(index: int) -> void:
	beat = Beat.TALK
	line = index
	_age = 0.0
	_revealed = false
	choices.conceal()
	var entry: Dictionary = _current_entry(line)
	var raw_text := str(entry.text)
	_line_parsed = RICH_MARKUP.parse(raw_text)
	_line_plain = str(_line_parsed.get("plain", raw_text))
	_line_typing_duration = RICH_MARKUP.total_typing_duration(_line_parsed, LETTERS_PER_SECOND)
	bubble.begin_caption(raw_text, _get_speech_anchor())
	_voice.begin_line(BLIPS.EMPLOYEE, _line_plain)
	if not bool(_line_parsed.get("has_style", false)):
		bubble.set_line_emphasis(entry.get("shake", false), entry.get("highlight", ""), MED_COLOR)


func _advance_line() -> void:
	var entry: Dictionary = _current_entry(line)
	bubble.set_speaker_hud_position(_get_speech_anchor())
	var count := RICH_MARKUP.revealed_chars_at_time(_line_parsed, _age, LETTERS_PER_SECOND)
	bubble.set_typing_progress(1.0, count)
	_voice.reveal(count)
	var options: Array = entry.get("choices", [])
	if _age < _line_typing_duration:
		return
	if options.is_empty():
		if _age > _line_typing_duration + 1.25:
			_show_line(line + 1)
	elif not _revealed:
		_revealed = true
		for i in buttons.size():
			buttons[i].visible = i < options.size()
			if i < options.size():
				buttons[i].text = options[i]
		navigation.register_options(buttons)
		choices.prepare(buttons)
		# Keep the first confirmation on the nonlethal choice unless explicitly changed.
		choices.reveal(1 if line == _live_lines.size() - 1 else 0)


func _unhandled_input(event: InputEvent) -> void:
	if not is_active() or not event.is_pressed() or event.is_echo():
		return
	var accept := event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"pickup_weapon")
	var up := event.is_action_pressed(&"ui_up")
	var down := event.is_action_pressed(&"ui_down")
	if beat != Beat.TALK or not (accept or up or down):
		return
	if choices.interactive:
		choices.handle_navigation(event)
	elif accept and line == 2 and _age >= _line_typing_duration:
		_show_line(line + 1)
	get_viewport().set_input_as_handled()


func _choose(index: int) -> void:
	if beat != Beat.TALK or not choices.interactive:
		return
	var options: Array = _current_entry(line).get("choices", [])
	if index < 0 or index >= options.size():
		return
	SFX.play_event(&"confirm")
	if line < _live_lines.size() - 1:
		_show_line(line + 1)
	elif index == 1:
		spared = true
		_record_guard_outcome(false)
		_finish()
	else:
		_record_guard_outcome(true)
		beat = Beat.APPROACH
		_age = 0.0
		_attempts = 0
		_attack_retry_at = 0.0
		choices.conceal()
		bubble.dismiss(0.12)
		_voice.clear_line()


func _record_guard_outcome(killed: bool) -> void:
	YARN.set_var("guard_01_killed", killed)
	var tree := world.get_tree() if is_instance_valid(world) else null
	var main_node: Node = tree.root.get_node_or_null("Main") if tree != null else null
	if main_node != null and main_node.get("chapter_one") != null:
		var ch1: Variant = main_node.get("chapter_one")
		if ch1 != null and ch1.has_method(&"remember_story_flag"):
			ch1.call(&"remember_story_flag", "guard_01_killed", killed)


func _prepare_attack(player: CharacterBody2D, target: Vector2, direction: Vector2) -> void:
	if _age < _attack_retry_at:
		return
	var weapon: Node = player.get_active_weapon()
	var melee := weapon as MELEE
	var firearm := DreamGunAtlas.has_firearm(player.selected_weapon_id)
	if firearm:
		var ammo: Dictionary = player.get_ammo_status()
		if bool(ammo.reloading) or (int(ammo.current) <= 0 and int(ammo.reserve) > 0 and player.request_reload()):
			player.clear_scripted_locomotion()
			return
		firearm = int(ammo.current) > 0
	var reach := _attack_reach(weapon, firearm)
	var distance := player.global_position.distance_to(target)
	var clear: bool = world.is_room_projectile_path_clear(player.global_position, target)
	player._update_held_weapon_aim()
	var muzzle: Vector2 = player.get_projectile_origin()
	var too_close := firearm and (target - muzzle).dot(direction) < 8.0
	if too_close or distance > reach or not clear:
		if _age > 5.0:
			_offer_choice_again()
		else:
			var origin := player.global_position
			var stop_distance := origin.distance_to(target) + 24.0 if too_close else reach * .84
			var waypoint := _approach_waypoint(player, target, stop_distance)
			if waypoint.is_finite():
				_walk_toward_waypoint(player, waypoint)
			else:
				player.clear_scripted_locomotion()
				_attack_retry_at = _age + WALK_RETRY_SECONDS
		return
	player.clear_scripted_locomotion()
	if player.dashing or player.vault_active or player.airborne_knockback or player.kick_active:
		return
	guard.wounded_crawl_damage_locked = false
	beat = Beat.ATTACK
	_age = 0.0
	_attempts += 1
	if firearm:
		_attack = &"firearm"
		_fire_at(player, weapon, target)
	elif melee != null and melee.start_scripted_swing(direction):
		_attack = &"melee"
		_swing = melee
	else:
		_attack = &"kick"
		player.last_move_direction = direction
		player.start_kick()


func _fire_at(player: CharacterBody2D, weapon: Node, target: Vector2) -> void:
	# Keep combat ammunition, flash, tracer, recoil, and damage on the real shot.
	var direction: Vector2 = player.get_projectile_origin().direction_to(target)
	player.set_meta(&"aim_direction_override", direction)
	player._update_held_weapon_aim()
	direction = player.get_projectile_origin().direction_to(target)
	if not player.try_consume_ammo_for_attack():
		return
	weapon.cooldown_left = weapon.attack_interval
	match DreamGunAtlas.get_behavior_id(player.selected_weapon_id):
		"shotgun": weapon._fire_full_volley(direction, false, true)
		"basic": weapon._fire(direction, false)
		_: weapon._fire(direction, false, true)
	weapon.weapon_fired.emit(weapon.recoil_multiplier)


func _advance_attack(player: CharacterBody2D, target: Vector2) -> void:
	if _attack == &"kick" and not guard.dead and player.kick_hit_applied:
		# The crawling body has no standing collision layer. Register the
		# choreographed kick at the contact frame against its low hurtbox.
		if player.global_position.distance_to(target) <= world.config.kick_range:
			guard.take_damage(1.0, player.global_position, 1.0, &"kick")
	if guard.dead:
		if _age >= 0.30 and not player.kick_active and (not is_instance_valid(_swing) or not _swing.melee_action_active):
			_finish()
	elif _age >= 1.5:
		guard.wounded_crawl_damage_locked = true
		if _attempts < 2:
			beat = Beat.APPROACH
			_age = 0.0
			_attack_retry_at = 0.0
		else:
			_offer_choice_again()


func _offer_choice_again() -> void:
	world.player.clear_scripted_locomotion()
	guard.wounded_crawl_damage_locked = true
	_show_line(LINES.size() - 1)


func cancel() -> void:
	if is_active():
		_finish(true)
	spared = false
	guard = null


func _finish(immediate := false) -> void:
	var player := _control_lock.actor
	_control_lock.release()
	_control_lock = null
	_voice.clear_line()
	beat = Beat.IDLE
	_walk_cache.clear()
	_walk_navigation = WalkNavigation.new()
	choices.conceal()
	bubble.dismiss(0.0 if immediate else 0.12)
	if is_instance_valid(guard) and guard.is_wounded_crawling():
		guard.wounded_crawl_damage_locked = false
		guard.wounded_crawl.release_hold(SPARE_LINGER if spared else 0.0)
	if not is_instance_valid(world) or not is_instance_valid(player):
		return
	if is_instance_valid(_swing) and _swing.melee_action_active:
		_swing.cancel_swing()
	_swing = null
	_restore_player_presentation(player)
	if immediate:
		world.clear_dialogue_focus()
	else:
		world.end_dialogue_focus()


func _restore_player_presentation(player: CharacterBody2D) -> void:
	player.clear_scripted_locomotion()
	if _had_aim_override:
		player.set_meta(&"aim_direction_override", _aim_before)
	else:
		player.remove_meta(&"aim_direction_override")
	if not player.dead:
		player._empty_throw_wait_for_release = true
		var crosshair := _crosshair()
		if crosshair != null:
			crosshair.visible = _crosshair_before


func _crosshair() -> Control:
	if is_instance_valid(world.run_interface):
		return world.run_interface.crosshair
	return null
