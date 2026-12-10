extends Node
## Non-blocking 3-state enemy overhead combat barks (0-1 / 0-2 / 0-4 / 0-5).
## - Mounted via per-enemy BarkAnchor (Marker3D), strictly frustum-culled (never edge-clamped).
## - Instant full-sentence pop (0.08s light fade-in, zero typewriter), 1.4s~1.6s lifetime.
## - Clean pure-white high-contrast text on subtle halftone backdrop (no colored word clutter).
## - State-driven pools: spot (发现/警觉), engage (交火/围堵), panic (慌乱/队友倒地).
## - Rear/ranged enemy priority; mid-bark death freezes world spot and fades smoothly over 0.60s.
## - Max 1 enemy bark on screen, >= 4.0s cooldown, zero input interception.

const SPEECH := preload("res://scripts/ui/dialogue/speech_bubble_host.gd")
const RICH_MARKUP := preload("res://scripts/ui/dialogue/dialogue_rich_markup.gd")
const GRADIENT_SHADER := preload("res://shaders/dialogue_gradient_halftone.gdshader")
const DEFAULT_STYLE := preload("res://resources/themes/speaker_bubble.tres")
const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
const BLIPS := preload("res://scripts/audio/dialogue_blips.gd")
const PIXEL_FONT := preload("res://scripts/ui/pixel_font.gd")

const ENEMY_MIN_INTERVAL := 4.0
const ENEMY_MIN_DURATION := 1.4
const ENEMY_MAX_DURATION := 1.6
const ENEMY_POP_SECONDS := 0.08
const ENEMY_FADE_OUT_SECONDS := 0.16
const ENEMY_DEATH_FADE_SECONDS := 0.60
const ENEMY_FONT_SIZE := 11
const ENEMY_PAD_X := 9.0
const ENEMY_PAD_Y := 4.0
const ENEMY_MAX_WIDTH := 172.0
const ENEMY_HEAD_GAP := 7.0
const MAX_SPEAKER_DISTANCE_M := 18.0
const PANIC_WINDOW_SECONDS := 3.8

const FALLBACK_SPOT := ["在那！", "[shake]她有枪！[/shake]", "站住！", "别动！"]
const FALLBACK_SPOT_01 := ["在那！", "[shake]她有枪！[/shake]", "站住！", "别动！", "她醒了！"]
const FALLBACK_ENGAGE := ["压住她！", "包过去！", "拦住她！", "别让她跑了！", "开火！"]
const FALLBACK_PANIC := ["[shake]有人倒了！[/shake]", "挡不住了！", "退后！", "叫支援！", "别硬冲！"]

var _world: Node3D
var _enemy_layer: CanvasLayer
var _enemy_panel: Control
var _enemy_bg: ColorRect
var _enemy_bg_mat: ShaderMaterial
var _enemy_label: RichTextLabel
var _enemy_bold_font: FontVariation
var _enemy_pop_tween: Tween
var _enemy_voice: BLIPS

var _level_tag: StringName = &""
var _pools: Dictionary = {&"spot": [], &"engage": [], &"panic": []}
var _cursors: Dictionary = {&"spot": 0, &"engage": 0, &"panic": 0}
var _enemy_room_ids: Array[int] = []
var _enemy_auto_enabled := false
var _enemy_cooldown := 0.6
var _active_enemy: Node2D
var _active_enemy_anchor: Marker3D
var _last_enemy_speaker_id := 0
var _active_enemy_line := ""
var _active_enemy_state: StringName = &""
var _active_enemy_left := 0.0
var _enemy_fading_out := false
var _enemy_death_fading := false
var _enemy_death_fade_left := 0.0
var _enemy_death_start_alpha := 1.0
var _last_enemy_world_pos := Vector3.ZERO
var _last_enemy_fired_at := -100.0

var _known_alive_ids: Dictionary = {}
var _seen_alert_ids: Dictionary = {}
var _newly_spotted_ids: Dictionary = {}
var _room_deaths := 0
var _room_barks_fired := 0
var _panic_window_left := 0.0
var _clock := 0.0


func configure(world: Node3D) -> void:
	_world = world
	_ensure_ui()
	set_process(true)


func set_enemy_pools(yarn_path: String, node_title: StringName, level_tag: StringName, room_ids: Array = [], initial_delay := 0.55) -> void:
	_level_tag = level_tag
	_pools = {&"spot": [], &"engage": [], &"panic": []}
	_cursors = {&"spot": 0, &"engage": 0, &"panic": 0}
	var loaded := YARN.load_flat_lines(yarn_path, node_title)
	for entry in loaded:
		var speaker := String(entry.get("speaker", ""))
		if speaker != "guard" and speaker != "staff" and speaker != "enemy":
			continue
		var only_tag: StringName = entry.get("only", &"")
		if not String(only_tag).is_empty() and only_tag != level_tag:
			continue
		var txt := str(entry.get("text", "")).strip_edges()
		if txt.is_empty():
			continue
		var state_key: StringName = entry.get("state", &"engage")
		if not _pools.has(state_key):
			state_key = &"engage"
		(_pools[state_key] as Array).append(txt)

	if (_pools[&"spot"] as Array).is_empty():
		_pools[&"spot"] = (FALLBACK_SPOT_01 if level_tag == &"0-1" else FALLBACK_SPOT).duplicate()
	if (_pools[&"engage"] as Array).is_empty():
		_pools[&"engage"] = FALLBACK_ENGAGE.duplicate()
	if (_pools[&"panic"] as Array).is_empty():
		_pools[&"panic"] = FALLBACK_PANIC.duplicate()

	_enemy_room_ids.clear()
	for r in room_ids:
		_enemy_room_ids.append(int(r))
	_known_alive_ids.clear()
	_seen_alert_ids.clear()
	_newly_spotted_ids.clear()
	_room_deaths = 0
	_room_barks_fired = 0
	_panic_window_left = 0.0
	_enemy_auto_enabled = true
	_enemy_cooldown = maxf(0.25, initial_delay)


func disable_auto() -> void:
	_enemy_auto_enabled = false


func clear_all() -> void:
	disable_auto()
	_known_alive_ids.clear()
	_seen_alert_ids.clear()
	_newly_spotted_ids.clear()
	_room_deaths = 0
	_room_barks_fired = 0
	_panic_window_left = 0.0
	_dismiss_enemy_bark(0.0)


func is_enemy_bark_visible() -> bool:
	return is_instance_valid(_enemy_panel) and _enemy_panel.visible and _enemy_panel.modulate.a > 0.02


func is_enemy_bark_death_fading() -> bool:
	return _enemy_death_fading


func get_enemy_bark_control() -> Control:
	return _enemy_panel


func get_active_enemy_anchor() -> Marker3D:
	return _active_enemy_anchor


func get_active_enemy_state() -> StringName:
	return _active_enemy_state


func get_state_pool(state_key: StringName) -> Array:
	return (_pools.get(state_key, []) as Array).duplicate()


func ensure_enemy_bark_anchor(enemy: Node2D) -> Marker3D:
	if not is_instance_valid(enemy) or not is_instance_valid(_world):
		return null
	var bridge: Node3D = _world.call(&"_actor_bridge", enemy) as Node3D if _world.has_method(&"_actor_bridge") else null
	if is_instance_valid(bridge):
		var existing := bridge.get_node_or_null("BarkAnchor") as Marker3D
		if existing == null:
			existing = Marker3D.new()
			existing.name = "BarkAnchor"
			bridge.add_child(existing)
		existing.global_position = _compute_enemy_head_world(enemy, bridge)
		return existing
	return null


func trigger_enemy_bark(explicit_enemy: Node2D = null, explicit_line: String = "", force := false, explicit_state: StringName = &"") -> bool:
	if not is_instance_valid(_world) or not is_instance_valid(_world.camera_3d):
		return false
	if not force:
		if _active_enemy_left > 0.0 or _enemy_death_fading:
			return false
		if (_clock - _last_enemy_fired_at) < ENEMY_MIN_INTERVAL:
			return false

	var chosen_state: StringName = explicit_state if not String(explicit_state).is_empty() else _resolve_combat_state()
	var speaker: Node2D = explicit_enemy if _is_valid_enemy_speaker(explicit_enemy) else _pick_combat_enemy(chosen_state)
	if not is_instance_valid(speaker):
		return false

	var line := explicit_line
	if line.is_empty():
		line = _next_line_for_state(chosen_state)
		if line.is_empty():
			return false

	_ensure_ui()
	var anchor := ensure_enemy_bark_anchor(speaker)
	var head: Vector3 = anchor.global_position if is_instance_valid(anchor) else _compute_enemy_head_world(speaker, null)
	if not _is_world_point_in_view(head, 8.0):
		return false

	_active_enemy = speaker
	_active_enemy_anchor = anchor
	_last_enemy_speaker_id = speaker.get_instance_id()
	_active_enemy_line = line
	_active_enemy_state = chosen_state
	_last_enemy_world_pos = head
	_enemy_fading_out = false
	_enemy_death_fading = false
	_enemy_death_fade_left = 0.0
	_room_barks_fired += 1
	_newly_spotted_ids.erase(speaker.get_instance_id())
	if chosen_state == &"panic":
		_panic_window_left = 0.0

	var parsed: Dictionary = RICH_MARKUP.parse(line, ENEMY_FONT_SIZE, false)
	var plain := str(parsed.get("plain", line))
	_active_enemy_left = clampf(ENEMY_MIN_DURATION + float(plain.length()) * 0.035, ENEMY_MIN_DURATION, ENEMY_MAX_DURATION)
	_last_enemy_fired_at = _clock
	_enemy_cooldown = ENEMY_MIN_INTERVAL
	_apply_enemy_bark_text(parsed, plain)
	if not _position_enemy_bark(head):
		_active_enemy = null
		_active_enemy_left = 0.0
		return false

	if _enemy_pop_tween != null and _enemy_pop_tween.is_valid():
		_enemy_pop_tween.kill()
	_enemy_panel.show()
	_enemy_panel.scale = Vector2(0.90, 0.90)
	_enemy_panel.modulate.a = 0.0
	_enemy_pop_tween = create_tween().set_ignore_time_scale(true).set_parallel(true)
	_enemy_pop_tween.tween_property(_enemy_panel, "scale", Vector2.ONE, ENEMY_POP_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_enemy_pop_tween.tween_property(_enemy_panel, "modulate:a", 1.0, ENEMY_POP_SECONDS).set_trans(Tween.TRANS_SINE)
	if is_instance_valid(_enemy_voice):
		_enemy_voice.line_gain_db = -5.5
		_enemy_voice.begin_line(BLIPS.EMPLOYEE, plain, true)
	return true


func _process(delta: float) -> void:
	if not is_instance_valid(_world):
		return
	var unscaled_dt := delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
	_clock += unscaled_dt
	if _panic_window_left > 0.0:
		_panic_window_left = maxf(0.0, _panic_window_left - unscaled_dt)

	var suppressed := _is_world_dialogue_or_phone_active()
	if is_instance_valid(_enemy_layer):
		_enemy_layer.visible = not suppressed

	_update_enemy_bark(unscaled_dt)

	if suppressed:
		return

	if _enemy_auto_enabled:
		_sample_room_combat_events()
		if _active_enemy_left <= 0.0 and not _enemy_death_fading:
			_enemy_cooldown -= unscaled_dt
			if _enemy_cooldown <= 0.0:
				if not trigger_enemy_bark():
					_enemy_cooldown = 0.35


func _sample_room_combat_events() -> void:
	var root_node: Node = _world.get("enemy_root")
	if not is_instance_valid(root_node):
		return
	var current_alive: Dictionary = {}
	for child in root_node.get_children():
		var enemy := child as EmployeeEnemy
		if enemy == null:
			continue
		if not _enemy_room_ids.is_empty():
			var rid := int(enemy.get_meta(&"dream_room_id", -1))
			if rid not in _enemy_room_ids:
				continue
		var id := enemy.get_instance_id()
		if _is_valid_enemy_speaker(enemy):
			current_alive[id] = true
			var spotted := enemy.can_see_target or enemy.state in [EmployeeEnemy.State.ALERT, EmployeeEnemy.State.ATTACK_PLAYER]
			if spotted and not _seen_alert_ids.has(id):
				_seen_alert_ids[id] = true
				_newly_spotted_ids[id] = true
				if (_clock - _last_enemy_fired_at) >= ENEMY_MIN_INTERVAL and _active_enemy_left <= 0.0 and not _enemy_death_fading:
					_enemy_cooldown = minf(_enemy_cooldown, 0.05)

	var died_now := false
	for prev_id in _known_alive_ids.keys():
		if not current_alive.has(prev_id):
			_room_deaths += 1
			_panic_window_left = PANIC_WINDOW_SECONDS
			died_now = true
	_known_alive_ids = current_alive
	if died_now and (_clock - _last_enemy_fired_at) >= ENEMY_MIN_INTERVAL and _active_enemy_left <= 0.0 and not _enemy_death_fading:
		_enemy_cooldown = minf(_enemy_cooldown, 0.12)


func _resolve_combat_state() -> StringName:
	if _panic_window_left > 0.0:
		return &"panic"
	if _room_deaths >= 1 and _known_alive_ids.size() <= 2:
		return &"panic"
	if not _newly_spotted_ids.is_empty() or _room_barks_fired == 0:
		return &"spot"
	return &"engage"


func _next_line_for_state(state_key: StringName) -> String:
	var pool: Array = _pools.get(state_key, [])
	if pool.is_empty():
		pool = _pools.get(&"engage", [])
	if pool.is_empty():
		return ""
	var idx: int = int(_cursors.get(state_key, 0))
	var txt := str(pool[idx % pool.size()])
	_cursors[state_key] = idx + 1
	return txt


func _update_enemy_bark(unscaled_dt: float) -> void:
	if _enemy_death_fading:
		_enemy_death_fade_left -= unscaled_dt
		if _enemy_death_fade_left <= 0.0:
			_finish_enemy_bark_immediate()
			return
		var frac := clampf(_enemy_death_fade_left / ENEMY_DEATH_FADE_SECONDS, 0.0, 1.0)
		if _position_enemy_bark(_last_enemy_world_pos):
			_enemy_panel.modulate.a = _enemy_death_start_alpha * frac
		return

	if _active_enemy_left <= 0.0:
		return

	if not _is_valid_enemy_speaker(_active_enemy):
		_begin_enemy_death_fade()
		return

	var anchor := ensure_enemy_bark_anchor(_active_enemy)
	_active_enemy_anchor = anchor
	var head: Vector3 = anchor.global_position if is_instance_valid(anchor) else _compute_enemy_head_world(_active_enemy, null)
	_last_enemy_world_pos = head
	_active_enemy_left -= unscaled_dt
	if _active_enemy_left <= 0.0:
		_dismiss_enemy_bark(ENEMY_FADE_OUT_SECONDS)
		return
	_position_enemy_bark(head)


func _begin_enemy_death_fade() -> void:
	if _enemy_pop_tween != null and _enemy_pop_tween.is_valid():
		_enemy_pop_tween.kill()
		_enemy_pop_tween = null
	if is_instance_valid(_enemy_voice):
		_enemy_voice.clear_line()
	_active_enemy = null
	_active_enemy_anchor = null
	_active_enemy_left = 0.0
	_enemy_fading_out = false
	_enemy_death_fading = true
	_enemy_death_fade_left = ENEMY_DEATH_FADE_SECONDS
	_enemy_death_start_alpha = maxf(_enemy_panel.modulate.a if is_instance_valid(_enemy_panel) else 1.0, 0.78)
	if is_instance_valid(_enemy_panel):
		_enemy_panel.scale = Vector2.ONE
		_position_enemy_bark(_last_enemy_world_pos)


func _is_world_dialogue_or_phone_active() -> bool:
	if not is_instance_valid(_world):
		return true
	var p: Node = _world.get("player")
	if is_instance_valid(p) and (bool(p.get("dead")) or bool(p.get("phone_input_locked"))):
		return true
	if _world.has_method(&"is_intro_input_locked") and bool(_world.call(&"is_intro_input_locked")):
		return true
	if _world.has_method(&"is_wounded_guard_dialogue_active") and bool(_world.call(&"is_wounded_guard_dialogue_active")):
		return true
	return false


func _is_valid_enemy_speaker(node: Node2D) -> bool:
	if not is_instance_valid(node) or node.is_queued_for_deletion():
		return false
	if bool(node.get("dead")):
		return false
	if not node.visible:
		return false
	var emp := node as EmployeeEnemy
	if emp != null and emp.state in [EmployeeEnemy.State.KNOCKED_DOWN, EmployeeEnemy.State.GETTING_UP]:
		return false
	return true


func _pick_combat_enemy(chosen_state: StringName) -> Node2D:
	var root_node: Node = _world.get("enemy_root")
	var player: Node2D = _world.get("player")
	if not is_instance_valid(root_node) or not is_instance_valid(player) or not is_instance_valid(_world.camera_3d):
		return null
	var cam: Camera3D = _world.camera_3d
	var cell_px: float = float(_world.get("CELL_PIXELS")) if _world.get("CELL_PIXELS") != null else 32.0
	var best: Node2D = null
	var best_score := -INF
	var vp_rect: Rect2 = cam.get_viewport().get_visible_rect().grow(-18.0)
	for child in root_node.get_children():
		var enemy := child as EmployeeEnemy
		if enemy == null or not _is_valid_enemy_speaker(enemy):
			continue
		if not enemy.is_physics_processing() and not enemy.room_runtime_active:
			continue
		if not _enemy_room_ids.is_empty():
			var rid := int(enemy.get_meta(&"dream_room_id", -1))
			if rid not in _enemy_room_ids:
				continue
		var alert_ready := enemy.hostile or enemy.can_see_target or enemy.state in [EmployeeEnemy.State.ALERT, EmployeeEnemy.State.ATTACK_PLAYER]
		if not alert_ready:
			continue
		var dist_m := enemy.global_position.distance_to(player.global_position) / cell_px
		if dist_m > MAX_SPEAKER_DISTANCE_M:
			continue
		var anchor := ensure_enemy_bark_anchor(enemy)
		var head: Vector3 = anchor.global_position if is_instance_valid(anchor) else _compute_enemy_head_world(enemy, null)
		if cam.is_position_behind(head):
			continue
		var screen_pt: Vector2 = cam.unproject_position(head)
		if not vp_rect.has_point(screen_pt):
			continue

		var score := 0.0
		var eid := enemy.get_instance_id()
		if chosen_state == &"spot" and _newly_spotted_ids.has(eid):
			score += 42.0
		if not enemy._weapon_is_melee():
			score += 34.0
		if dist_m >= 3.8 and dist_m <= 13.5:
			score += 24.0 - absf(dist_m - 7.5) * 1.4
		elif dist_m < 3.0:
			score -= 22.0
		else:
			score += maxf(0.0, 12.0 - (dist_m - 13.5) * 2.5)
		if enemy.can_see_target:
			score += 12.0
		if eid == _last_enemy_speaker_id:
			score -= 18.0
		if score > best_score:
			best_score = score
			best = enemy
	return best


func _compute_enemy_head_world(enemy: Node2D, bridge: Node3D) -> Vector3:
	if is_instance_valid(bridge) and bridge.has_method(&"get_status_mark_world_position"):
		return bridge.call(&"get_status_mark_world_position")
	if _world.has_method(&"get_gameplay_world_position"):
		return _world.call(&"get_gameplay_world_position", enemy.global_position, 1.90)
	var cell_px: float = float(_world.get("CELL_PIXELS")) if _world.get("CELL_PIXELS") != null else 32.0
	return Vector3(enemy.global_position.x / cell_px, 1.90, enemy.global_position.y / cell_px)


func _is_world_point_in_view(world_pos: Vector3, inset := 6.0) -> bool:
	if not is_instance_valid(_world) or not is_instance_valid(_world.camera_3d):
		return false
	var cam: Camera3D = _world.camera_3d
	if cam.is_position_behind(world_pos):
		return false
	var vp_rect: Rect2 = cam.get_viewport().get_visible_rect().grow(-inset)
	var pt := cam.unproject_position(world_pos)
	return vp_rect.has_point(pt)


func _world_to_hud(screen_pt: Vector2) -> Vector2:
	var camera: Camera3D = _world.camera_3d
	var vp := camera.get_viewport().get_visible_rect().size
	var canvas_size := get_tree().root.get_visible_rect().size if get_tree() != null else DreamDialogueBubble.SCREEN_SIZE
	return SPEECH.to_canvas(screen_pt, vp, canvas_size, _world)


func _position_enemy_bark(world_pos: Vector3) -> bool:
	if not is_instance_valid(_enemy_panel) or not is_instance_valid(_world) or not is_instance_valid(_world.camera_3d):
		return false
	var cam: Camera3D = _world.camera_3d
	if cam.is_position_behind(world_pos):
		_enemy_panel.hide()
		return false
	var vp_rect: Rect2 = cam.get_viewport().get_visible_rect()
	var screen_pt := cam.unproject_position(world_pos)
	if not vp_rect.grow(-4.0).has_point(screen_pt):
		_enemy_panel.hide()
		return false
	var hud := _world_to_hud(screen_pt)
	var canvas_size := get_tree().root.get_visible_rect().size if get_tree() != null else DreamDialogueBubble.SCREEN_SIZE
	if not Rect2(Vector2.ZERO, canvas_size).grow(-2.0).has_point(hud):
		_enemy_panel.hide()
		return false
	var sz := _enemy_panel.size
	_enemy_panel.pivot_offset = Vector2(sz.x * 0.5, sz.y)
	# Strictly overhead above enemy head — NEVER clamped to screen edges!
	_enemy_panel.position = Vector2(roundf(hud.x - sz.x * 0.5), roundf(hud.y - sz.y - ENEMY_HEAD_GAP))
	_enemy_panel.show()
	return true


func _apply_enemy_bark_text(parsed: Dictionary, plain: String) -> void:
	var base_font: Font = PIXEL_FONT.get_font()
	var text_w := _measure_rich_width(parsed, base_font, _enemy_bold_font, ENEMY_FONT_SIZE)
	var width := clampf(ceilf(text_w + ENEMY_PAD_X * 2.0), 42.0, ENEMY_MAX_WIDTH)
	var inner_w := maxf(16.0, width - ENEMY_PAD_X * 2.0)
	_enemy_label.text = RICH_MARKUP.build_bbcode_prefix(parsed, plain.length(), ENEMY_FONT_SIZE)
	_enemy_label.size = Vector2(inner_w + 8.0, 0.0)
	var content_h := maxf(15.0, float(_enemy_label.get_content_height()))
	var height := ceilf(content_h + ENEMY_PAD_Y * 2.0)
	_enemy_panel.size = Vector2(width, height)
	_enemy_bg.size = _enemy_panel.size
	if _enemy_bg_mat != null:
		_enemy_bg_mat.set_shader_parameter(&"panel_size", _enemy_panel.size)
	_enemy_label.position = Vector2(ENEMY_PAD_X - 4.0, ENEMY_PAD_Y)
	_enemy_label.size = Vector2(inner_w + 8.0, content_h + 2.0)


func _measure_rich_width(parsed: Dictionary, base_font: Font, bold_font: Font, base_size: int) -> float:
	var runs: Array = parsed.get("runs", [])
	var cur := 0.0
	var max_w := 0.0
	var has_bold := false
	for run in runs:
		var rtext := str(run.get("text", ""))
		if rtext.is_empty():
			continue
		var is_bold := bool(run.get("bold", false))
		if is_bold:
			has_bold = true
		var rfont: Font = bold_font if (is_bold and bold_font != null) else base_font
		var rsize := int(run.get("size", base_size))
		var parts := rtext.split("\n")
		for idx in range(parts.size()):
			if idx > 0:
				max_w = maxf(max_w, cur)
				cur = 0.0
			if not parts[idx].is_empty():
				cur += rfont.get_string_size(parts[idx], HORIZONTAL_ALIGNMENT_LEFT, -1, rsize).x
	max_w = maxf(max_w, cur)
	return max_w + (3.0 if has_bold else 0.0)


func _dismiss_enemy_bark(fade := ENEMY_FADE_OUT_SECONDS) -> void:
	_active_enemy = null
	_active_enemy_anchor = null
	_active_enemy_line = ""
	_active_enemy_state = &""
	_active_enemy_left = 0.0
	_enemy_death_fading = false
	_enemy_death_fade_left = 0.0
	if is_instance_valid(_enemy_voice):
		_enemy_voice.clear_line()
	if not is_instance_valid(_enemy_panel):
		return
	if _enemy_pop_tween != null and _enemy_pop_tween.is_valid():
		_enemy_pop_tween.kill()
		_enemy_pop_tween = null
	if fade <= 0.0 or not _enemy_panel.visible:
		_finish_enemy_bark_immediate()
		return
	_enemy_fading_out = true
	_enemy_pop_tween = create_tween().set_ignore_time_scale(true)
	_enemy_pop_tween.tween_property(_enemy_panel, "modulate:a", 0.0, fade).set_trans(Tween.TRANS_SINE)
	_enemy_pop_tween.tween_callback(_finish_enemy_bark_immediate)


func _finish_enemy_bark_immediate() -> void:
	_enemy_fading_out = false
	_enemy_death_fading = false
	_enemy_death_fade_left = 0.0
	if is_instance_valid(_enemy_panel):
		_enemy_panel.hide()
		_enemy_panel.modulate.a = 0.0
		_enemy_panel.scale = Vector2.ONE


func _ensure_ui() -> void:
	if is_instance_valid(_enemy_layer):
		return
	var base_font: Font = PIXEL_FONT.get_font()
	_enemy_layer = CanvasLayer.new()
	_enemy_layer.name = "CombatBarkLayer"
	_enemy_layer.layer = 66
	if get_tree() != null:
		_enemy_layer.custom_viewport = get_tree().root
	add_child(_enemy_layer)

	_enemy_bold_font = FontVariation.new()
	_enemy_bold_font.base_font = base_font
	_enemy_bold_font.variation_embolden = 0.50
	_enemy_bold_font.spacing_glyph = 1

	_enemy_panel = Control.new()
	_enemy_panel.name = "CombatBarkOverhead"
	_enemy_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemy_panel.size = Vector2(72.0, 22.0)
	_enemy_layer.add_child(_enemy_panel)

	_enemy_bg = ColorRect.new()
	_enemy_bg.name = "Backdrop"
	_enemy_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemy_bg_mat = ShaderMaterial.new()
	_enemy_bg_mat.shader = GRADIENT_SHADER
	_enemy_bg_mat.set_shader_parameter(&"panel_tint", DEFAULT_STYLE.panel_color)
	_enemy_bg_mat.set_shader_parameter(&"halftone_tint", DEFAULT_STYLE.halftone_color)
	_enemy_bg.material = _enemy_bg_mat
	_enemy_panel.add_child(_enemy_bg)

	_enemy_label = RichTextLabel.new()
	_enemy_label.name = "BarkText"
	_enemy_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemy_label.bbcode_enabled = true
	_enemy_label.fit_content = true
	_enemy_label.scroll_active = false
	_enemy_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_enemy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_enemy_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_enemy_label.add_theme_font_override(&"normal_font", base_font)
	_enemy_label.add_theme_font_override(&"bold_font", _enemy_bold_font)
	_enemy_label.add_theme_font_size_override(&"normal_font_size", ENEMY_FONT_SIZE)
	_enemy_label.add_theme_font_size_override(&"bold_font_size", ENEMY_FONT_SIZE)
	_enemy_label.add_theme_color_override(&"default_color", Color("f4f6fa"))
	_enemy_label.add_theme_color_override(&"font_outline_color", Color(0.02, 0.03, 0.05, 0.96))
	_enemy_label.add_theme_constant_override(&"outline_size", 2)
	_enemy_label.install_effect(RICH_MARKUP.BlinkEffect.new())
	_enemy_panel.add_child(_enemy_label)
	_enemy_panel.hide()

	_enemy_voice = BLIPS.new()
	add_child(_enemy_voice)


func _exit_tree() -> void:
	clear_all()
	if is_instance_valid(_enemy_layer):
		_enemy_layer.queue_free()
