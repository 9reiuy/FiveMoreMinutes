extends Node3D
## 1-4 Freight Work Entry Kind-Worker Evacuation Intro (~5.2s).
## A high-vis safety-helmet worker (matching the 1-5 lift engineer) spots Rei at the
## 1-4 entry doorway, halts and waves urgently through 4 fast rich-text lines directing
## her toward the "上行电梯", then unlocks controls and sprints toward the 1-5 lift.

const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const ACTOR := preload("res://scripts/levels/chapter_01/hangar_crew_actor.gd")
const ACTOR_SCENE := preload("res://scenes/entities/employee_enemy.tscn")
const ENGINEER_SHEET := preload("res://art/Dream/enemy/Engineer.png")
const CONTROL_LOCK := preload("res://scripts/story/story_player_control_lock.gd")
const SPEECH := preload("res://scripts/ui/dialogue/speech_bubble_host.gd")
const BLIPS := preload("res://scripts/audio/dialogue_blips.gd")
const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
const RICH_MARKUP := preload("res://scripts/ui/dialogue/dialogue_rich_markup.gd")

const WAIT_SPOT := Vector2(42.45, 33.45)
const RUN_PATH := [
	Vector2(42.45, 33.45),
	Vector2(39.40, 30.20),
	Vector2(38.05, 22.00),
	Vector2(38.05, 14.50),
	Vector2(38.05, 8.95),
]
const RUN_SPEED := 6.15

const LINE_IDS := [&"evac_intro_1", &"evac_intro_2", &"evac_intro_3", &"evac_intro_4"]
const LINE_FALLBACKS := [
	"喂！你怎么还没走？！",
	"[color=#7ed2f2]H06[/color] 已经把后面货运线全砸穿了，安保根本拦不住！",
	"别管工位了——大伙都往前面[color=#8ed0b1][b]上行电梯[/b][/color]撤了，[pause=0.3/]那是唯一能回地面的口！",
	"[size=18][shake]快跟上！晚了闸门一关谁都出不去！[/shake][/size]",
]
const LINE_STARTS := [0.10, 0.95, 2.15, 4.05]
const LINE_CPS := [28.0, 28.0, 26.0, 28.0]
const UNLOCK_AT := 5.25

signal controls_unlocked
signal finished

enum Phase { SPEAKING, SPRINTING, DONE }

var active := false
var phase := Phase.SPEAKING
var elapsed := 0.0
var _world: Node3D
var _sources: Node2D
var actor: ACTOR
var bridge: Node3D
var _control_lock: CONTROL_LOCK
var _bubble_layer: CanvasLayer
var _bubble: SPEECH.BUBBLE
var _voice: BLIPS
var _line_index := -1
var _line_parsed: Dictionary = {}
var _line_started_at := 0.0
var _line_cps := 26.0
var _curve: Curve2D
var _run_dist := 0.0


func is_locking_controls() -> bool:
	return active and phase == Phase.SPEAKING


func start(world: Node3D) -> void:
	if active or not is_instance_valid(world) or world.blockout == null or not is_instance_valid(world.player):
		return
	_world = world
	active = true
	phase = Phase.SPEAKING
	elapsed = 0.0
	_line_index = -1
	_run_dist = 0.0

	var player: Node2D = _world.player
	player.clear_scripted_locomotion()
	player.velocity = Vector2.ZERO
	if player.has_method(&"_apply_facing_direction"):
		player.call(&"_apply_facing_direction", Vector2.LEFT)
	_control_lock = CONTROL_LOCK.new(player)
	_control_lock.hold(true)

	_sources = Node2D.new()
	_sources.name = "KindWorkerPoseSource"
	_sources.process_mode = Node.PROCESS_MODE_DISABLED
	_world.blockout.physics_root.add_child(_sources)

	var inst := ACTOR_SCENE.instantiate()
	inst.set_script(ACTOR)
	actor = inst as ACTOR
	actor.name = "KindWorkerGuide"
	actor.portrait_atlas = ENGINEER_SHEET
	actor.engineer = true
	actor._cached_dream_world = _world
	actor.position = WAIT_SPOT * float(_world.CELL_PIXELS)
	_sources.add_child(actor)
	# High-vis safety vest tint + yellow helmet (matching Evacuee1 engineer on 1-5 lift)
	actor.body.modulate = Color(1.0, 0.94, 0.48)
	actor.face(Vector2.RIGHT)
	actor._sync_enemy_hands_visibility()

	bridge = _world._spawn_depth_bridge(actor, [^"CharacterVisual"])
	bridge.name = "KindWorkerDepthBridge"
	bridge.ground_surface_height = 0.022
	bridge.reparent(self, true)
	if bridge.has_method(&"set_room_presentation_active"):
		bridge.set_room_presentation_active(true)

	_curve = Curve2D.new()
	for pt: Vector2 in RUN_PATH:
		_curve.add_point(pt)
	_curve.get_baked_length()

	_bubble_layer = CanvasLayer.new()
	_bubble_layer.name = "KindWorkerIntroSpeech"
	_bubble_layer.layer = 70
	if get_tree() != null:
		_bubble_layer.custom_viewport = get_tree().root
	add_child(_bubble_layer)
	_bubble = SPEECH.mount(_bubble_layer, &"KindWorkerIntroBubble")

	_voice = BLIPS.new()
	add_child(_voice)


func advance(delta: float) -> void:
	if not active:
		return
	if not is_instance_valid(_world) or not is_instance_valid(_world.player) or _world.player.dead:
		cancel()
		return
	elapsed += delta
	match phase:
		Phase.SPEAKING:
			_advance_speaking(delta)
		Phase.SPRINTING:
			_advance_sprinting(delta)


func _advance_speaking(delta: float) -> void:
	# Urgent arm-waving pose facing Rei
	if is_instance_valid(actor):
		var toward_rei: Vector2 = (_world._feet() - WAIT_SPOT).normalized()
		if toward_rei.length_squared() < 0.01:
			toward_rei = Vector2.RIGHT
		actor.pose_escape_run(toward_rei, 0.0, false)
		var wave := sin(elapsed * 14.5)
		actor.right_hand.position = actor.right_hand_base_position + Vector2(2.8, -7.8 + wave * 2.2)
		actor.right_hand.rotation = -0.55 + wave * 0.42
		actor.left_hand.position = actor.left_hand_base_position + Vector2(-0.5, -1.6 - wave * 0.6)
		actor.body_pivot.position.y = actor.body_pivot_base_position.y - absf(wave) * 0.45
		actor._update_enemy_blink(delta)

	var target_line := -1
	for i in range(LINE_STARTS.size() - 1, -1, -1):
		if elapsed >= float(LINE_STARTS[i]):
			target_line = i
			break
	if target_line >= 0 and target_line != _line_index:
		_begin_line(target_line)

	if _line_index >= 0 and is_instance_valid(_bubble) and _bubble.visible:
		var age := maxf(0.0, elapsed - _line_started_at)
		var vis := RICH_MARKUP.revealed_chars_at_time(_line_parsed, age, _line_cps)
		_bubble.set_speaker_hud_position(_worker_hud_anchor())
		_bubble.set_typing_progress(1.0, vis)
		if is_instance_valid(_voice):
			_voice.reveal(vis)

	if elapsed >= UNLOCK_AT:
		_unlock_and_sprint()


func _unlock_and_sprint() -> void:
	phase = Phase.SPRINTING
	if _control_lock != null:
		_control_lock.release()
		_control_lock = null
	if is_instance_valid(_voice):
		_voice.clear_line()
	if is_instance_valid(_bubble):
		_bubble.dismiss(0.18)
	controls_unlocked.emit()


func _advance_sprinting(delta: float) -> void:
	if not is_instance_valid(actor) or _curve == null:
		_complete()
		return
	_run_dist += RUN_SPEED * delta
	var total := _curve.get_baked_length()
	if _run_dist >= total:
		_complete()
		return
	var feet := _curve.sample_baked(_run_dist)
	var next_pt := _curve.sample_baked(minf(_run_dist + 0.35, total))
	var dir := feet.direction_to(next_pt)
	actor.position = feet * float(_world.CELL_PIXELS)
	var stride_phase := _run_dist * 3.85
	actor.pose_escape_run(dir, stride_phase, true)
	actor._update_enemy_blink(delta)


func _begin_line(idx: int) -> void:
	_line_index = idx
	_line_started_at = elapsed
	_line_cps = float(LINE_CPS[idx])
	var raw := YARN.get_line_text(YARN.CHAPTER_ONE, &"Chapter1_04_FreightWork", LINE_IDS[idx], LINE_FALLBACKS[idx])
	_line_parsed = RICH_MARKUP.parse(raw, 13, false)
	if is_instance_valid(_bubble):
		_bubble.begin_caption(raw, _worker_hud_anchor())
	if is_instance_valid(_voice):
		_voice.begin_line(BLIPS.EMPLOYEE, str(_line_parsed.get("plain", raw)))


func _worker_hud_anchor() -> Vector2:
	if not is_instance_valid(_world) or not is_instance_valid(_world.camera_3d):
		return Vector2(320.0, 180.0)
	var cam: Camera3D = _world.camera_3d
	var head: Vector3 = bridge.get_status_mark_world_position() if is_instance_valid(bridge) else Vector3(WAIT_SPOT.x, 1.4, WAIT_SPOT.y)
	var vp: Vector2 = cam.get_viewport().get_visible_rect().size
	var canvas_sz: Vector2 = get_tree().root.get_visible_rect().size if get_tree() != null else DreamDialogueBubble.SCREEN_SIZE
	return SPEECH.to_canvas(cam.unproject_position(head), vp, canvas_sz, _world)


func _complete() -> void:
	phase = Phase.DONE
	_cleanup()
	finished.emit()


func cancel() -> void:
	if not active:
		return
	var was_locked := phase == Phase.SPEAKING
	phase = Phase.DONE
	_cleanup()
	if was_locked:
		controls_unlocked.emit()


func _cleanup() -> void:
	active = false
	if _control_lock != null:
		_control_lock.release()
		_control_lock = null
	if is_instance_valid(_voice):
		_voice.clear_line()
	if is_instance_valid(_bubble_layer):
		_bubble_layer.queue_free()
		_bubble_layer = null
		_bubble = null
	if is_instance_valid(bridge):
		bridge.hide()
		if bridge.has_method(&"set_room_presentation_active"):
			bridge.set_room_presentation_active(false)
		bridge.queue_free()
		bridge = null
	if is_instance_valid(_sources):
		_sources.queue_free()
		_sources = null
		actor = null


func _exit_tree() -> void:
	_cleanup()
