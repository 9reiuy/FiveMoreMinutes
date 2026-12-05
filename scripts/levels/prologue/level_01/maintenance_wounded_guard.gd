extends CanvasLayer
## The exit gunman's exchange uses the real corridor, actor, and equipped weapon.

const BUBBLE := preload("res://scenes/ui/dialogue/growing_dialogue_bubble.tscn")
const CHOICE_LIST := preload("res://scripts/ui/dialogue/cinematic_choice_list.gd")
const MELEE := preload("res://scripts/dream/lucille_weapon.gd")
const FONT := preload("res://scripts/ui/crisp_interaction_font.gd")
const SFX := preload("res://scripts/audio/sfx_manager.gd")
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
const CENTER_LANE_Y := 176.0

enum Beat { IDLE, FALL, TALK, APPROACH, ATTACK }

var world: Node3D
var guard: EmployeeEnemy
var beat := Beat.IDLE
var spared := false
var line := 0
var bubble: DreamDialogueBubble
var choices: CHOICE_LIST
var navigation: PixelOptionGroup
var buttons: Array[Button] = []
var _age := 0.0
var _revealed := false
var _attack := &""
var _swing: MELEE
var _attempts := 0
var _movement_before := false
var _attack_before := false
var _dash_before := false
var _crosshair_before := false
var _had_aim_override := false
var _aim_before: Variant


func _ready() -> void:
	layer = 64
	add_child(_voice)
	bubble = BUBBLE.instantiate()
	add_child(bubble)
	choices = CHOICE_LIST.new()
	choices.name = "WoundedGuardChoices"
	choices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var interrupt := Button.new()
	interrupt.name = "InterruptChoice"
	interrupt.hide()
	choices.add_child(interrupt)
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
		button.add_theme_font_override(&"font", FONT.get_font())
		button.add_theme_font_size_override(&"font_size", 12)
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
	_movement_before = player.movement_enabled
	_attack_before = player.attacking_enabled
	_dash_before = player.dash_enabled
	_had_aim_override = player.has_meta(&"aim_direction_override")
	_aim_before = player.get_meta(&"aim_direction_override") if _had_aim_override else null
	player.combat_dialogue_active = true
	player.movement_enabled = false
	player.clear_scripted_locomotion()
	player.set_attacking_enabled(false, true)
	player.set_dash_enabled(false)
	var crosshair := _crosshair()
	_crosshair_before = crosshair != null and crosshair.visible
	if crosshair != null:
		crosshair.hide()
	beat = Beat.FALL
	_age = 0.0
	var far_away := player.global_position.distance_to(guard.global_position) > 292.0
	world.begin_dialogue_focus(guard, Dream3DDialogueCamera.FocusMode.SPEAKER_FOCUS if far_away
		else Dream3DDialogueCamera.FocusMode.CONVERSATION)


func advance(delta: float) -> void:
	if not is_active():
		return
	var player: CharacterBody2D = world.player
	if not is_instance_valid(guard) or player.dead:
		_finish()
		return
	_age += delta
	var target := guard.hurtbox_collision.global_position
	var direction := player.global_position.direction_to(target)
	if not direction.is_zero_approx() and beat != Beat.ATTACK:
		player.set_meta(&"aim_direction_override", direction)
	match beat:
		Beat.FALL:
			if guard.wounded_crawl.fall_fraction >= 0.85:
				_show_line(0)
		Beat.TALK:
			_advance_line()
		Beat.APPROACH:
			_prepare_attack(player, target, direction)
		Beat.ATTACK:
			_advance_attack(player, target)


func _get_speech_anchor() -> Vector2:
	var ground := guard.wounded_crawl.ground_contact(guard)
	var head: Vector3 = world.get_gameplay_world_position(ground, 0.43)
	return world.player.get_presentation_hud_position(world.camera_3d.unproject_position(head))


func _show_line(index: int) -> void:
	beat = Beat.TALK
	line = index
	_age = 0.0
	_revealed = false
	choices.conceal()
	var entry: Dictionary = LINES[line]
	bubble.show_dialogue(entry.text, _get_speech_anchor(), [])
	_voice.begin_line(BLIPS.EMPLOYEE, entry.text)
	bubble.call(&"set_line_emphasis", entry.get("shake", false), entry.get("highlight", ""), MED_COLOR)
	bubble.progress_bar_container.hide()


func _advance_line() -> void:
	var entry: Dictionary = LINES[line]
	var text: String = entry.text
	bubble.set_speaker_hud_position(_get_speech_anchor())
	var count := mini(int(_age * LETTERS_PER_SECOND), text.length())
	bubble.set_typing_progress(1.0, count)
	_voice.reveal(count)
	var options: Array = entry.get("choices", [])
	if _age < float(text.length()) / LETTERS_PER_SECOND:
		return
	if options.is_empty():
		if _age > float(text.length()) / LETTERS_PER_SECOND + 1.25:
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
		choices.reveal(1 if line == LINES.size() - 1 else 0)


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_active() or not event.is_pressed() or event.is_echo():
		return
	var accept := event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"pickup_weapon")
	var up := event.is_action_pressed(&"ui_up")
	var down := event.is_action_pressed(&"ui_down")
	if beat != Beat.TALK or not (accept or up or down):
		return
	if choices.interactive:
		if accept:
			var selected := navigation.get_active_index()
			_choose(selected if selected >= 0 else (1 if line == LINES.size() - 1 else 0))
		else:
			navigation.activate_delta(-1 if up else 1)
	elif accept and line == 2 and _age >= float(String(LINES[line].text).length()) / LETTERS_PER_SECOND:
		_show_line(line + 1)
	get_viewport().set_input_as_handled()


func _choose(index: int) -> void:
	if beat != Beat.TALK or not choices.interactive:
		return
	var options: Array = LINES[line].get("choices", [])
	if index < 0 or index >= options.size():
		return
	SFX.play_event(&"confirm")
	if line < LINES.size() - 1:
		_show_line(line + 1)
	elif index == 1:
		spared = true
		_finish()
	else:
		beat = Beat.APPROACH
		_age = 0.0
		_attempts = 0
		choices.conceal()
		bubble.dismiss(0.12)
		_voice.clear_line()


func _prepare_attack(player: CharacterBody2D, target: Vector2, direction: Vector2) -> void:
	var weapon: Node = player.get_active_weapon()
	var melee := weapon as MELEE
	var firearm := DreamGunAtlas.has_firearm(player.selected_weapon_id)
	if firearm:
		var ammo: Dictionary = player.get_ammo_status()
		if bool(ammo.reloading) or (int(ammo.current) <= 0 and int(ammo.reserve) > 0 and player.request_reload()):
			player.clear_scripted_locomotion()
			return
		firearm = int(ammo.current) > 0
	var reach: float = weapon.attack_range * 0.84 if firearm or melee != null else world.config.kick_range * 0.72
	var distance := player.global_position.distance_to(target)
	var clear: bool = world.is_room_projectile_path_clear(player.global_position, target)
	player._update_held_weapon_aim()
	var muzzle: Vector2 = player.get_projectile_origin()
	var too_close := firearm and (target - muzzle).dot(direction) < 8.0
	if too_close or distance > reach or not clear:
		if _age > 5.0:
			_offer_choice_again()
		else:
			var motion := -direction if too_close else direction
			if not clear:
				var lane := Vector2(player.global_position.x, CENTER_LANE_Y)
				motion = player.global_position.direction_to(lane if absf(player.global_position.y - CENTER_LANE_Y) > 8.0
					else Vector2(target.x, CENTER_LANE_Y))
			player.set_scripted_locomotion(motion, APPROACH_SPEED)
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
	_voice.clear_line()
	beat = Beat.IDLE
	choices.conceal()
	bubble.dismiss(0.0 if immediate else 0.12)
	if is_instance_valid(guard) and guard.is_wounded_crawling():
		guard.wounded_crawl_damage_locked = false
		guard.wounded_crawl.release_hold(SPARE_LINGER if spared else 0.0)
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	var player: CharacterBody2D = world.player
	if is_instance_valid(_swing) and _swing.melee_action_active:
		_swing.cancel_swing()
	_swing = null
	player.combat_dialogue_active = false
	player.clear_scripted_locomotion()
	if _had_aim_override:
		player.set_meta(&"aim_direction_override", _aim_before)
	else:
		player.remove_meta(&"aim_direction_override")
	if not player.dead:
		player.movement_enabled = _movement_before
		player.set_attacking_enabled(_attack_before)
		player.set_dash_enabled(_dash_before)
		player._empty_throw_wait_for_release = true
		var crosshair := _crosshair()
		if crosshair != null:
			crosshair.visible = _crosshair_before
	if immediate:
		world.clear_dialogue_focus()
	else:
		world.end_dialogue_focus()


func _crosshair() -> Control:
	if is_instance_valid(world.run_interface):
		return world.run_interface.crosshair
	return null
