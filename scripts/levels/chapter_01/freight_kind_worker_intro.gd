extends Node3D
## The guide holds the service gate until Rei clears the jammed cargo doors.
## Once clear, his regular evacuation slot takes over at the same position.
const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const ACTOR := preload("res://scripts/levels/chapter_01/hangar_crew_actor.gd")
const ACTOR_SCENE := preload("res://scenes/entities/employee_enemy.tscn")
const ENGINEER_SHEET := preload("res://art/Dream/enemy/Engineer.png")
const GAIT := preload("res://scripts/story/pixel_actor_gait.gd")
const RIG := preload("res://scripts/story/humanoid_spine.gd")
const CONTROL_LOCK := preload("res://scripts/story/story_player_control_lock.gd")
const SPEECH := preload("res://scripts/ui/dialogue/speech_bubble_host.gd")
const BLIPS := preload("res://scripts/audio/dialogue_blips.gd")
const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
const RICH_MARKUP := preload("res://scripts/ui/dialogue/dialogue_rich_markup.gd")

const TORCH := preload("res://scripts/levels/chapter_01/evacuation_flashlight.gd")
const WAIT_SPOT := Vector2(39.15,32.55)
const LINE_IDS := [&"evac_intro_1", &"evac_intro_2", &"evac_intro_3", &"evac_intro_4", &"evac_intro_5"]
const LINE_FALLBACKS := [
	"医务室还有人！",
	"我俩撑着！你先钻过去！",
	"电闸在门外！用叉车撞门！",
	"门开了！都去[color=#8ed0b1]上行电梯[/color]！",
	"你撑住！我去拉闸！",
]
const LINE_CPS := [21.,22.,23.,23.,23.]
const UNLOCK_AT := .72

signal controls_unlocked
signal finished

enum Phase { SPEAKING, HOLDING, DONE }

var active := false
var phase := Phase.SPEAKING
var elapsed := 0.0
var _guide_cycle := 0.0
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
var torch := TORCH.new()
var _belt_clip: Marker2D
var brace := preload("res://scripts/levels/chapter_01/guide_shutter_pose.gd").new()

func is_locking_controls() -> bool:
	return active and phase == Phase.SPEAKING


func start(world: Node3D) -> void:
	if active or not is_instance_valid(world) or world.blockout == null or not is_instance_valid(world.player):
		return
	_world = world
	active = true
	phase = Phase.SPEAKING
	elapsed = 0.0
	_guide_cycle = 0.0
	_line_index = -1
	var rejoining: bool = world.blockout.transfer.crossed

	var player: Node2D = _world.player
	if not rejoining:
		player.clear_scripted_locomotion()
		player.velocity = Vector2.ZERO
		if player.has_method(&"_apply_facing_direction"): player.call(&"_apply_facing_direction", Vector2.LEFT)
		_control_lock = CONTROL_LOCK.new(player)
		_control_lock.hold(true)
	else:
		phase = Phase.HOLDING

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
	# High-vis safety vest tint + yellow helmet (matching Evacuee3 engineer on 1-5 lift)
	actor.body.modulate = Color(1.0, 0.94, 0.48)
	actor.face(Vector2.RIGHT)
	actor._sync_enemy_hands_visibility()
	# The live Head cell also contains the jacket. Follow its side seam.
	_belt_clip = Marker2D.new()
	_belt_clip.position = Vector2(20.5,24.)
	actor.head.add_child(_belt_clip)

	bridge = _world._spawn_depth_bridge(actor, [^"CharacterVisual"])
	bridge.name = "KindWorkerDepthBridge"
	bridge.ground_surface_height = 0.022
	bridge.reparent(self, true)
	if bridge.has_method(&"set_room_presentation_active"):
		bridge.set_room_presentation_active(true)

	add_child(torch)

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
	var transfer = _world.blockout.transfer
	var feet: Vector2 = _world._feet()
	if phase==Phase.SPEAKING and elapsed>=UNLOCK_AT:
		phase = Phase.HOLDING
		_control_lock.release()
		_control_lock = null
	if transfer.cleared:
		controls_unlocked.emit()
		_complete()
		return
	var here: Vector2 = transfer.guide
	var goal := WAIT_SPOT
	if transfer.moving:
		# Clear the helper and the swung-open left leaf in both directions.
		if transfer.returning:
			if here.y>transfer.PASS_JAMB.y+.04: goal = transfer.PASS_JAMB
			elif here.y>transfer.PASS_HELPER.y+.04: goal = transfer.PASS_HELPER
		else:
			if here.y<transfer.PASS_HELPER.y-.04: goal = transfer.PASS_HELPER
			elif here.y<transfer.PASS_JAMB.y-.04: goal = transfer.PASS_JAMB
			else: goal = transfer.RELEASE_POINT
	elif transfer.crossed or elapsed>=.48:
		goal = transfer.BRACE
	transfer.guide = here.move_toward(goal,delta*(4.8 if transfer.moving else GAIT.WORLD_WALK_SPEED))
	actor.position = transfer.guide*float(_world.CELL_PIXELS)
	var running := goal.distance_to(here)>.04
	var catching: bool = not transfer.moving and transfer.guide.distance_to(transfer.BRACE)<.17
	transfer.grip_weight = move_toward(transfer.grip_weight,1. if catching else 0.,delta*5.3)
	var facing := here.direction_to(goal if running else feet)
	var pulling: bool = transfer.moving and not transfer.returning and here.distance_to(transfer.RELEASE_POINT)<.04
	if not catching: brace.release(actor)
	if catching or pulling: facing = Vector2.LEFT
	if facing.is_zero_approx(): facing = Vector2.LEFT
	actor.rest_clock += delta
	if running:
		var step := here.distance_to(transfer.guide) * float(_world.CELL_PIXELS)
		_guide_cycle += step / GAIT.route_distance(transfer.moving)
	actor.pose_escape_run(facing, _guide_cycle * TAU, running, Vector2.ZERO, transfer.moving)
	if catching:
		brace.sample(actor,bridge,_world.camera_3d,transfer,transfer.grip_weight,transfer.hand_grips)
	elif pulling:
		brace.pin_hand(actor,bridge,_world.camera_3d,actor.left_hand,transfer.release_handle,smoothstep(0.,.18,transfer.pull))
	elif transfer.returning:
		actor.left_hand.rotation = 0.
		actor.left_hand.z_index = 0
	elif not running and elapsed<.48:
		actor.left_hand.position += _beckon(elapsed/.48)
	actor._update_enemy_blink(delta)
	var grip: Vector3 = bridge.get_attached_part_world_position(_belt_clip if catching else actor.right_hand)
	if catching:
		facing = Vector2.DOWN
	torch.carry(grip,facing,.02)
	var index := 3 if transfer.returning else (4 if transfer.moving else (2 if transfer.crossed else (1 if elapsed>1.05 else 0)))
	if index!=_line_index:
		_begin_line(index)
	var age := elapsed - _line_started_at
	if age>2.6 or feet.distance_to(here)>10.:
		if _bubble.visible: _bubble.dismiss(.12)
		_voice.clear_line()
	elif _bubble.visible:
		var vis := RICH_MARKUP.revealed_chars_at_time(_line_parsed,age,_line_cps)
		_bubble.set_speaker_hud_position(_worker_hud_anchor())
		_bubble.set_typing_progress(1.,vis)
		_voice.reveal(vis)


# One outward sweep from the shared wave, then the return of the same
# clip. Keep the hand clear of the helmet on this short, broad silhouette.
func _beckon(progress: float) -> Vector2:
	if progress <= 0.0 or progress >= 1.0:
		return Vector2.ZERO
	var time := progress * .76 / .64 if progress < .64 else lerpf(1.54, 1.98, (progress - .64) / .36)
	RIG.sample(&"wave", time)
	var hand := RIG.hands()
	return Vector2(hand.z * .67 - hand.w * .15, hand.w * .73)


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
	var was_locked := phase != Phase.DONE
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
