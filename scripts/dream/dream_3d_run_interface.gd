extends Node
## Runtime adapter for the 3D Dream HUD, save state and combat flow.
const PLAYER_CUE = preload("res://scenes/ui/fullscreen_player_cue.tscn")
const PRINT_STYLE := preload("res://scripts/ui/fullscreen_cue_print_style.gd")
const SAVE = preload("res://scripts/app/game_save_store.gd")
const CONFIG = preload("res://resources/demo_config.tres")
const SFX = preload("res://scripts/audio/sfx_manager.gd")
const PERF=preload("res://scripts/app/performance_markers.gd")
const DEATH_CRT := preload("res://scenes/ui/death_crt_effect.tscn")
const FLOOR_BLOOD := preload("res://scripts/dream/floor_surface_blood.gd")
var world: Node3D
var player: Node
var hud: Control
var crosshair: Control
var profile: Dictionary = {}
var kills := 0
const KILL_STREAK_WINDOW := 3.0
var seconds := 0.0
var host: Node
var death_label: Label
var death_effect: DeathCrtEffect
var _death_frame_bridge: Node
var _death_pose: Array[Dictionary] = []
var _death_spray_origin := Vector3.INF
var _death_blood: Node3D
## Kept as a null compatibility endpoint for older test harnesses.  The
## official Dream runtime no longer instantiates the slot-machine panel.
var upgrade_panel: Control = null
var skill_levels: Dictionary = {}
var auto_open_upgrades := false
var damage_flash: ColorRect
var damage_flash_left := 0.0
var rapid_eye_left := 0.0
var death_transition_finished := false
var restart_in_progress := false
var ui_layer: CanvasLayer
## Created only on an explicit request; no automatic message triggers.
var player_cue: CanvasLayer
var _phone_hud_hidden := false
var _gameplay_hud_visible := true
var _phone_cue_was_visible := true
var _phone_guidance_was_visible := true

func configure(owner_world: Node3D, ui: CanvasLayer, cursor: Control) -> void:
	preload("res://scripts/app/game_input_actions.gd").configure()
	world = owner_world
	player = world.player
	crosshair = cursor
	ui_layer = ui
	process_mode = Node.PROCESS_MODE_ALWAYS
	var ancestor := world.get_parent()
	while ancestor != null:
		if ancestor.get("persistent_day_state") is Dictionary:
			host = ancestor
			profile = ancestor.get("persistent_day_state")
			break
		ancestor = ancestor.get_parent()
	if profile.is_empty() and world.persist_profile:
		profile = SAVE.load_game()
	if profile.is_empty():
		# Same save keys; Main merges missing story/day defaults on Continue.
		profile = {"save_version": CONFIG.game_version_text, "balance": CONFIG.initial_balance,
			"ram": 0, "melatonin_inventory": 0, "weekday_index": 0, "permanent_upgrades": {},
			"current_dream_layer": 1, "dream_layer_reached": 1, "defeated_boss_ids": []}
	if not profile.has("character_hp_cells"):
		profile.character_hp_cells = CONFIG.character_card_default_hp_cells
	if not profile.has("current_dream_layer"):
		profile.current_dream_layer = 1
	if not profile.has("dream_layer_reached"):
		profile.dream_layer_reached = 1
	if not profile.get("defeated_boss_ids", []) is Array:
		profile.defeated_boss_ids = []
	player.configure_weapon(player.selected_weapon_id, world.config, world.permanent_upgrades)
	player.configure_profile_stats(int(profile.character_hp_cells), false)
	hud = preload("res://scenes/ui/dream_hud.tscn").instantiate()
	ui.add_child(hud)
	hud.set_health_motion_source(player)
	player.health_changed.connect(hud.set_health)
	player.dash_state_changed.connect(hud.set_dash_state)
	player.skill_state_changed.connect(hud.set_skill_state)
	player.active_weapon_changed.connect(_on_player_active_weapon_changed)
	if player.has_signal("weapon_inventory_changed"):
		player.weapon_inventory_changed.connect(_on_player_weapon_inventory_changed)
	hud.set_health(player.current_health, player.maximum_health)
	hud.set_dash_state(
		float(player.get("dash_cooldown_left")),
		float(player.get("dash_cooldown")),
		bool(player.get("dashing")),
		int(player.get("dash_charges")),
		int(player.get("max_dash_charges"))
	)
	hud.set_weapon_state(
		str(player.get("ranged_weapon_id")),
		str(player.get("melee_weapon_id")),
		str(player.get("selected_weapon_id")),
		StringName(str(player.get("active_weapon_category")))
	)
	# The 3D run uses NightLighting's single toggleable SpotLight3D as its
	# flashlight.  The HUD mirrors availability only; it does not add a second
	# flashlight or toggle state.
	hud.set_flashlight_available(not bool(player.get("dead")))
	player.crt_death_presentation = true
	player.dying.connect(_capture_death_pose)
	player.died.connect(_on_death)
	player.effective_damage_taken.connect(_on_damage)
	player.healed.connect(_on_healed)
	damage_flash = ColorRect.new()
	damage_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage_flash.color = Color(0.72,0.08,0.11,0)
	damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(damage_flash)
	ui.move_child(damage_flash,0)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func is_gameplay_hud_visible() -> bool:
	if _phone_hud_hidden:
		return _gameplay_hud_visible
	return is_instance_valid(ui_layer) and ui_layer.visible


func set_gameplay_hud_visible(wanted: bool) -> void:
	_gameplay_hud_visible = wanted
	if is_instance_valid(ui_layer):
		ui_layer.visible = wanted and not _phone_hud_hidden


func set_phone_hud_hidden(hidden: bool) -> void:
	if _phone_hud_hidden == hidden:
		return
	# Preserve the floor's own visibility requests while the phone is over it.
	var wanted := is_gameplay_hud_visible()
	_phone_hud_hidden = hidden
	set_gameplay_hud_visible(wanted)
	if is_instance_valid(player_cue):
		if hidden:
			_phone_cue_was_visible = player_cue.visible
		player_cue.visible = _phone_cue_was_visible and not hidden
	var guidance := world.get(&"objective_guidance") as CanvasLayer if is_instance_valid(world) else null
	if is_instance_valid(guidance):
		if hidden:
			_phone_guidance_was_visible = guidance.visible
		guidance.visible = _phone_guidance_was_visible and not hidden


func configure_dungeon_minimap(
	rooms: Array,
	connections: Array,
	corridors: Array,
	cell_pixels: float = 32.0
) -> void:
	if hud != null and hud.has_method("set_dungeon_minimap_data"):
		hud.call("set_dungeon_minimap_data", rooms, connections, corridors, cell_pixels)


func set_dungeon_minimap_room_state(room_id: int, state: StringName) -> void:
	if hud != null and hud.has_method("set_dungeon_minimap_room_state"):
		hud.call("set_dungeon_minimap_room_state", room_id, state)


func set_dungeon_minimap_corridor_state(corridor_id: int, state: StringName) -> void:
	if hud != null and hud.has_method("set_dungeon_minimap_corridor_state"):
		hud.call("set_dungeon_minimap_corridor_state", corridor_id, state)


func set_dungeon_minimap_player(position: Vector2, room_id: int) -> void:
	if hud != null and hud.has_method("set_dungeon_minimap_player"):
		hud.call("set_dungeon_minimap_player", position, room_id)

func _process(delta: float) -> void:
	if is_instance_valid(player_cue) and player_cue.active and not _player_cue_allowed():
		cancel_player_cue()
	if not is_instance_valid(world) or get_tree().paused or player.dead:
		return
	seconds += delta
	hud.set_clock("%02d:%02d" % [int(seconds)/60, int(seconds)%60])
	damage_flash_left = maxf(0,damage_flash_left-delta)
	damage_flash.color.a = CONFIG.player_hurt_screen_flash_alpha * damage_flash_left / maxf(CONFIG.player_hurt_screen_flash_seconds,0.001)
	if rapid_eye_left > 0.0:
		rapid_eye_left = maxf(0,rapid_eye_left-delta)
		if rapid_eye_left <= 0:
			_set_enemy_slow(1.0)

func _unhandled_input(event: InputEvent) -> void:
	if restart_in_progress:
		get_viewport().set_input_as_handled()
		return
	if player.dead and event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_R or event.physical_keycode == KEY_R):
		_restart_after_death()
		get_viewport().set_input_as_handled()

func record_kill() -> void:
	kills += 1

func _save() -> void:
	if not world.persist_profile:
		return
	if is_instance_valid(host):
		host.call("_on_dream_profile_changed", profile)
	else:
		SAVE.save_game(profile)


func complete_boss_layer(layer_id: int) -> void:
	var safe_layer := maxi(1, layer_id)
	var defeated: Array = profile.get("defeated_boss_ids", [])
	var boss_id := "employee_boss_layer_%d" % safe_layer
	if not defeated.has(boss_id):
		defeated.append(boss_id)
	profile.defeated_boss_ids = defeated
	profile.dream_layer_reached = maxi(int(profile.get("dream_layer_reached", 1)), safe_layer + 1)
	profile.current_dream_layer = safe_layer + 1
	_save()

func _capture_death_pose() -> void:
	_clear_death_presentation()
	var bridge: Node = world.get(&"player_depth_bridge")
	if is_instance_valid(bridge) and bridge.has_method(&"freeze_death_frame"):
		_death_pose = bridge.freeze_death_frame()
		if not _death_pose.is_empty():
			_death_frame_bridge = bridge
			if not Vector2(player.death_hit_direction).is_zero_approx():
				_death_spray_origin = bridge.get_hit_feedback_world_position()


func _on_death() -> void:
	if is_instance_valid(death_effect):
		return
	cancel_player_cue()
	var diagnostic_started := PERF.begin(self)
	SFX.finish_player_death_music()
	PERF.end(self,"death_audio_ctrl",diagnostic_started)
	diagnostic_started=PERF.begin(self)
	world.reset_hit_stop()
	var time_controller := get_node_or_null("/root/DreamTimeController")
	if time_controller != null:
		time_controller.set("slow_time_enabled", false)
		time_controller.set("tactical_planning_active", false)
		time_controller.set("dive_bullet_time_active", false)
		time_controller.set("hitstop_active", false)
	Engine.time_scale = 1.0
	if is_instance_valid(crosshair):
		crosshair.hide()
	PERF.end(self,"death_actor_cleanup",diagnostic_started)
	diagnostic_started=PERF.begin(self)
	_save()
	PERF.end(self,"death_save_io",diagnostic_started)
	diagnostic_started=PERF.begin(self)
	if hud != null:
		hud.set_flashlight_available(false)
	player.set_attacking_enabled(false)
	player.set_dash_enabled(false)
	damage_flash_left = 0.0
	if is_instance_valid(damage_flash):
		damage_flash.color.a = 0.0
	PERF.end(self,"death_actor_cleanup",diagnostic_started)
	diagnostic_started=PERF.begin(self)
	var crt := _mount_death_effect()
	crt.finished.connect(_finish_death_transition, CONNECT_ONE_SHOT)
	crt.motion_started.connect(_resume_death_motion, CONNECT_ONE_SHOT)
	crt.play(CONFIG.death_crt_effect_seconds, _death_pose, _project_death_frame)
	PERF.end(self,"death_crt_init",diagnostic_started)


func _resume_death_motion() -> void:
	if is_instance_valid(_death_frame_bridge):
		_death_frame_bridge.release_death_frame()
	player.resume_crt_death_motion()
	if _death_spray_origin.is_finite():
		_death_blood = FLOOR_BLOOD.install(world)
		if is_instance_valid(_death_blood):
			var direction: Vector2 = player.death_hit_direction
			var floor_trace := Callable()
			if world.has_method(&"get_death_blood_floor_trace"):
				floor_trace = world.get_death_blood_floor_trace()
			_death_blood.emit_death_spray(_death_spray_origin, world.global_basis * Vector3(direction.x, 0.0, direction.y), floor_trace)


func _project_death_frame() -> Array[Dictionary]:
	var planes: Array[Dictionary] = []
	if is_instance_valid(_death_frame_bridge):
		planes = _death_frame_bridge.get_death_frame_planes()
	if is_instance_valid(_death_blood):
		planes.append_array(_death_blood.get_death_spray_planes(player.get_presentation_hud_position, get_tree().root.get_visible_rect().size))
	return planes


func _mount_death_effect() -> DeathCrtEffect:
	death_effect = DEATH_CRT.instantiate() as DeathCrtEffect
	# The presentation wrapper puts the normal HUD on the root canvas.
	var parent := ui_layer.get_parent() if is_instance_valid(ui_layer) else world
	parent.add_child(death_effect)
	return death_effect


func _finish_death_transition() -> void:
	death_transition_finished = true
	death_label = death_effect.retry_prompt


func _clear_death_presentation() -> void:
	if is_instance_valid(death_effect):
		death_effect.set_process(false)
		death_effect.hide()
		death_effect.queue_free()
	death_effect = null
	death_label = null
	death_transition_finished = false
	if is_instance_valid(_death_frame_bridge):
		_death_frame_bridge.release_death_frame()
	if is_instance_valid(_death_blood):
		_death_blood.clear_death_spray()
	_death_blood = null
	_death_spray_origin = Vector3.INF
	_death_frame_bridge = null
	_death_pose = []

func _restart_after_death() -> void:
	if restart_in_progress: return
	restart_in_progress=true
	_clear_death_presentation()
	if player.has_method("release_death_shot"):
		player.release_death_shot()
	damage_flash_left = 0.0
	if is_instance_valid(damage_flash):
		damage_flash.color.a = 0.0
	if rapid_eye_left > 0.0:
		rapid_eye_left = 0.0
		_set_enemy_slow(1.0)
	if is_instance_valid(world) and world.has_method("restart_current_floor_after_death"):
		var ok: bool=await world.call("restart_current_floor_after_death")
		if not is_inside_tree(): return
		restart_in_progress=false
		if not ok:
			_show_restart_failure()
			return
		if is_instance_valid(hud) and is_instance_valid(player):
			hud.set_health(player.current_health, player.maximum_health)
			hud.set_dash_state(
				float(player.get("dash_cooldown_left")),
				float(player.get("dash_cooldown")),
				bool(player.get("dashing")),
				int(player.get("dash_charges")),
				int(player.get("max_dash_charges"))
			)
			hud.set_weapon_state(
				str(player.get("ranged_weapon_id")),
				str(player.get("melee_weapon_id")),
				str(player.get("selected_weapon_id")),
				StringName(str(player.get("active_weapon_category")))
			)
			hud.set_flashlight_available(true)
		if is_instance_valid(crosshair):
			crosshair.show()
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		return
	get_tree().reload_current_scene()


func _show_restart_failure() -> void:
	if is_instance_valid(death_label):
		return
	_clear_death_presentation()
	_mount_death_effect().show_retry_prompt("楼层准备未完成\n按 R 重试")
	_finish_death_transition()

func _on_damage(_amount: float) -> void:
	damage_flash_left = 0.0 if player.has_meta(&"stylized_player_hurt") else CONFIG.player_hurt_screen_flash_seconds
	if int(skill_levels.get("rapid_eye",0)) > 0:
		rapid_eye_left = CONFIG.rapid_eye_duration_seconds
		_set_enemy_slow(CONFIG.rapid_eye_slow_multiplier)


func _on_player_active_weapon_changed(weapon_id: String) -> void:
	if hud == null or player == null:
		return
	hud.set_weapon_state(
		str(player.get("ranged_weapon_id")),
		str(player.get("melee_weapon_id")),
		weapon_id,
		StringName(str(player.get("active_weapon_category")))
	)


func _on_player_weapon_inventory_changed() -> void:
	# Auto pickup can fill a non-active slot. Refresh the slot indicators without
	# treating the unchanged selected weapon as a selection event.
	if player == null or hud == null:
		return
	hud.set_weapon_state(
		str(player.get("ranged_weapon_id")),
		str(player.get("melee_weapon_id")),
		str(player.get("selected_weapon_id")),
		StringName(str(player.get("active_weapon_category")))
	)

func _set_enemy_slow(multiplier: float) -> void:
	for enemy in world.enemy_root.get_children():
		if enemy.has_method("set_movement_speed_multiplier"):
			enemy.set_movement_speed_multiplier(multiplier)

func _on_healed(amount: float) -> void:
	if amount <= 0:
		return
	var number := preload("res://scenes/ui/damage_number.tscn").instantiate()
	world.world_effects_root.add_child(number)
	number.activate_heal(player.global_position,roundi(amount))
	number.finished.connect(number.queue_free, CONNECT_ONE_SHOT)
	world._spawn_depth_bridge(number,[^"."],Vector2(64,64),BaseMaterial3D.BILLBOARD_ENABLED,0.05,0.0)

func _exit_tree() -> void:
	_clear_death_presentation()
	cancel_player_cue()
	if is_instance_valid(player_cue):
		player_cue.queue_free()
	player_cue = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func play_player_cue(message: String, seconds: float = -1.0, artwork: PRINT_STYLE = null, red_message: String = "") -> bool:
	if message.strip_edges().is_empty() or not _player_cue_allowed() or not is_instance_valid(ui_layer):
		return false
	# The presentation wrapper promotes the existing HUD to the root viewport.
	# Wait for that promotion so it cannot reparent an active time owner later.
	if ui_layer.get_viewport() != get_tree().root:
		return false
	if not is_instance_valid(player_cue):
		player_cue = PLAYER_CUE.instantiate()
		player_cue.custom_viewport = get_tree().root
		ui_layer.get_parent().add_child(player_cue)
		if _phone_hud_hidden:
			_phone_cue_was_visible = player_cue.visible
			player_cue.hide()
	return player_cue.play_cue(message, seconds, artwork, red_message)


func cancel_player_cue() -> void:
	if is_instance_valid(player_cue):
		player_cue.cancel()


func _player_cue_allowed() -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(world) and is_instance_valid(player) and not get_tree().paused and not player.dead and player.movement_enabled and not restart_in_progress and not world.floor_transition_in_progress and String(world.transition_phase) == "IDLE"
