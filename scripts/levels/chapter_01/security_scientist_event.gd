extends Node3D
## Room-owned actor and chair; run-owned consequences. The automatic entrance bark does not take player input.
const PLAN:=preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const ACTOR:=preload("res://scripts/levels/chapter_01/security_scientist_actor.gd")
const TEMPLATE:=preload("res://scenes/entities/employee_enemy.tscn")
const SPEECH:=preload("res://scripts/ui/dialogue/speech_bubble_host.gd")
const YARN:=preload("res://scripts/story/yarn_script_runtime.gd")
const RICH_MARKUP:=preload("res://scripts/ui/dialogue/dialogue_rich_markup.gd")
const YARN_IDS:=[&"sci_1",&"sci_1b",&"sci_2"]
const LINES:=[
	"卷帘门我已经打开了，[size=18][shake]不要开枪！[/shake][/size]",
	"等等[pause=0.4/]……你是 [color=#7ed2f2]4092[/color]？！你档案明明今早已经移交顶层了……",
	"我只是看监控的！不按表单放行，下个季度[color=#ff6464]优化[/color]就轮到我！",
]
const LINE_STARTS:=[0.95, 3.55, 7.25]
const SEQUENCE_END:=10.65
const TURN_SECONDS:=.95
const KEY_HINT:=preload("res://scripts/ui/interaction_key_hint.gd")
const QUESTION_NODE:=&"Chapter1_01_ScientistQuestions"
const QUESTION_REACH:=2.55

# Reuse the project's Yarn choices, captions and original employee voice bank.
class QuestionDialogue extends PrologueStoryDialogue:
	const BLIPS:=preload("res://scripts/audio/dialogue_blips.gd")
	# Match the 0-7 diner choice shot without borrowing its framing or speed.
	const QUESTION_ZOOM:=23.6/35.0
	var employee_voice:BLIPS
	var actor_hud_anchor:Callable
	var opening:Tween
	var shot_camera:Dream3DDialogueCamera
	var shot_partner:Node2D
	var shot_zoom_before:=1.0
	var pointer_owned:=false
	var mouse_before:=Input.MOUSE_MODE_VISIBLE
	var dialogue_player:CharacterBody2D
	var combat_crosshair:Control
	var crosshair_before:=false
	var attack_before:=false
	var keep_pose_before:=false

	func is_engaged()->bool:
		return opening!=null or is_active()

	func open_framed(nodes:Dictionary,first:StringName,camera:Dream3DDialogueCamera,partner:Node2D,player:CharacterBody2D,crosshair:Control)->void:
		_take_pointer(player,crosshair)
		var span:=play_letterbox_transition(true)
		if is_instance_valid(camera) and camera.state==Dream3DDialogueCamera.FocusState.INACTIVE:
			_restore_shot_zoom()
			shot_camera=camera
			shot_zoom_before=camera.dialogue_zoom_factor
			camera.dialogue_zoom_factor=QUESTION_ZOOM
			shot_partner=partner
			var previous_enter:=camera.dialogue_enter_duration
			camera.dialogue_enter_duration=span
			camera.begin_dialogue_focus(partner,Dream3DDialogueCamera.FocusMode.CONVERSATION)
			camera.dialogue_enter_duration=previous_enter
		opening=create_tween()
		# Leave one beat for the owning world camera to apply its final projection.
		opening.tween_interval(span+.04)
		opening.tween_callback(func()->void:
			opening=null
			set_letterbox(true,0.)
			_start_nodes(nodes.duplicate(true),first)
		)
	func _take_pointer(player:CharacterBody2D,crosshair:Control)->void:
		dialogue_player=player
		combat_crosshair=crosshair
		crosshair_before=is_instance_valid(crosshair) and crosshair.visible
		mouse_before=Input.mouse_mode
		pointer_owned=true
		if is_instance_valid(crosshair):crosshair.hide()
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		if is_instance_valid(player):
			attack_before=player.attacking_enabled
			keep_pose_before=player._keep_weapon_pose
			# GUI focus alone does not block the weapon's polled mouse input.
			player.set_attacking_enabled(false,true)

	func _restore_pointer()->void:
		if not pointer_owned:return
		pointer_owned=false
		var player_valid:=is_instance_valid(dialogue_player)
		var other_ui:bool=player_valid and (dialogue_player.dead or dialogue_player.phone_input_locked)
		if is_instance_valid(combat_crosshair) and not other_ui:
			combat_crosshair.visible=crosshair_before
		if Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and not other_ui:
			Input.mouse_mode=mouse_before
		if player_valid and not dialogue_player.dead and not dialogue_player.has_meta(&"_story_player_control_lock"):
			dialogue_player._empty_throw_wait_for_release=true
			dialogue_player.set_attacking_enabled(attack_before,keep_pose_before)
		dialogue_player=null
		combat_crosshair=null

	func _ready()->void:
		super._ready()
		employee_voice=BLIPS.new()
		add_child(employee_voice)
		line_started.connect(_voice_line)
	func _voice_line(_id:StringName, line:Dictionary)->void:
		if str(line.get("text","")).is_empty():
			_bubble.hide()
			return
		employee_voice.begin_line(BLIPS.EMPLOYEE,_line_plain_text)
	func _on_chars_revealed(_from_idx:int,to_idx:int,_fast:bool)->void:
		employee_voice.reveal(to_idx)
	func _stop_all_speech()->void:
		super._stop_all_speech()
		if is_instance_valid(employee_voice):employee_voice.stop()
	func stop_sequence()->void:
		var was_engaged:=is_engaged()
		if opening!=null:
			opening.kill()
			opening=null
		if is_instance_valid(employee_voice):employee_voice.clear_line()
		super.stop_sequence()
		_restore_pointer()
		if was_engaged:
			var span:=play_letterbox_transition(false)
			if is_instance_valid(shot_camera) and shot_camera.conversation_partner==shot_partner:
				var previous_exit:=shot_camera.dialogue_exit_duration
				shot_camera.dialogue_exit_duration=span
				shot_camera.end_dialogue_focus()
				shot_camera.dialogue_exit_duration=previous_exit
		shot_partner=null

	func _restore_shot_zoom()->void:
		if is_instance_valid(shot_camera) and is_equal_approx(shot_camera.dialogue_zoom_factor,QUESTION_ZOOM):
			shot_camera.dialogue_zoom_factor=shot_zoom_before
		shot_camera=null

	func _process(delta:float)->void:
		if is_instance_valid(shot_camera) and shot_camera.state==Dream3DDialogueCamera.FocusState.INACTIVE and not is_engaged():
			_restore_shot_zoom()
		super._process(delta)

	func _exit_tree()->void:
		_restore_shot_zoom()
	func _resolve_speaker_hud_pos()->Vector2:
		if actor_hud_anchor.is_valid():
			var p:Vector2=actor_hud_anchor.call()
			return Vector2(clampf(p.x,86.,554.),clampf(p.y,82.,314.))
		return super._resolve_speaker_hud_pos()
	func _input(event:InputEvent)->void:
		if is_engaged() and event.is_action_pressed(&"ui_cancel"):
			get_viewport().set_input_as_handled()
			stop_sequence()
			return
		if opening!=null:
			var key:=event as InputEventKey
			if key!=null and key.pressed:
				var code:=key.physical_keycode if key.physical_keycode!=KEY_NONE else key.keycode
				if code in [KEY_E,KEY_1,KEY_2,KEY_KP_1,KEY_KP_2,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
					get_viewport().set_input_as_handled()
			return
		super._input(event)

var _line_parsed:Dictionary={}
var world:Node3D
var chair:Node3D
var actor:ACTOR
var bridge:Node3D
var source_root:Node2D
var bubble:SPEECH.BUBBLE
var bubble_layer:CanvasLayer
var active:=false
var started:=false
var elapsed:=0.0
var current_line:=-1
var chair_start:=0.0
var seat_anchor := Marker3D.new()
var question_hint:TextureRect
var question_hint_layer:CanvasLayer
var question_dialogue:QuestionDialogue

func build(art,room:Node3D)->void:
	name="MonitoringScientist"
	world=art.world
	var model:Node3D=room.get_node("CameraChair")
	# Fittings.fit offsets the imported model's origin to align its bounds.
	# Rotate a new pivot at the seat centre instead of orbiting that old origin.
	var seat:Vector2=PLAN.WATCH_FIXTURES.CameraChair.get_center()
	chair=Node3D.new()
	chair.name="ScientistChairPivot"
	room.add_child(chair)
	chair.position=Vector3(seat.x,0,seat.y)
	# chairDesk is fitted to 0.94 m. Its upholstered surface is 0.361 m up,
	# below the model origin and slightly forward of the swivel axis.
	seat_anchor.name = "Cushion"
	seat_anchor.position = Vector3(0.0, 0.36124, -0.045)
	chair.add_child(seat_anchor)
	var lip := Marker3D.new()
	lip.name = "CushionFront"
	lip.position = Vector3(0.0, seat_anchor.position.y, -0.39)
	chair.add_child(lip)
	model.reparent(chair,true)
	art.cutout.register_tree(model,true)
	chair_start=chair.rotation.y
	YARN.set_var("scientist_alive", not world.staff_story.scientist_killed)
	if world.staff_story.scientist_killed:return
	source_root=Node2D.new()
	source_root.name="MonitoringScientistSource"
	art.physics_root.add_child(source_root)
	var instance:=TEMPLATE.instantiate()
	instance.set_script(ACTOR)
	actor=instance as ACTOR
	actor.name="SeatedScientist"
	actor._cached_dream_world=world
	actor.position=PLAN.WATCH_FIXTURES.CameraChair.get_center()*32.0
	actor.set_meta(&"dream_room_id",0)
	source_root.add_child(actor)
	var bounds:Rect2=PLAN.UPPER.observation
	actor.set_room_bounds(Rect2(bounds.position*32.0,bounds.size*32.0).grow(-4.0))
	actor.story_killed.connect(_on_killed)
	bridge=world._spawn_depth_bridge(actor,[NodePath("CharacterVisual")])
	bridge.name="MonitoringScientistDepth"
	bridge.bind_seat(seat_anchor,actor.seat_contact,lip)
	bridge.reparent(self,true)
	actor.floor_height=PLAN.upper_height(PLAN.UPPER.observation.get_center())
	actor.story_bridge=bridge
	if world.staff_story.introduction_seen:
		started=true
		elapsed=SEQUENCE_END + 1.0
		chair.rotation.y=chair_start+PI
		actor.seating.request(&"sit")
		actor.set_seated_facing(true)

func set_active(value:bool)->void:
	active=value
	if is_instance_valid(actor):
		actor.set_story_active(value)
	if not value:
		_dismiss()
		_close_questions()

func _process(delta:float)->void:
	if is_instance_valid(bubble_layer):
		bubble_layer.visible=not world.player.phone_input_locked
	_update_questions()
	if not active or not is_instance_valid(actor) or actor.dead:return
	actor.advance_seated_pose(delta)

	if not started:
		if world.on_lower_floor or not PLAN.UPPER.observation.has_point(world._feet()):return
		# The doorway is several metres outside the camera's view of the desk.
		# Open the route immediately, but save the one-shot turn for the player.
		if not world.staff_story.monitoring_shutter_open:
			world.staff_story.monitoring_shutter_open=true
			world.queue_story_checkpoint()
		if not _chair_in_view():return
		started=true
		actor.seating.request(&"sit")
	if elapsed>=SEQUENCE_END + 0.5:return
	elapsed+=delta
	var turn:=smoothstep(0,TURN_SECONDS,elapsed)
	chair.rotation.y=chair_start+PI*turn
	actor.set_seated_facing(turn>=.5,PI*turn)
	if elapsed<TURN_SECONDS:return
	var line:=0
	for i in range(LINE_STARTS.size() - 1, -1, -1):
		if elapsed >= LINE_STARTS[i]:
			line = i
			break
	if line!=current_line:_say(line)
	if is_instance_valid(bubble):
		var age: float = elapsed - float(LINE_STARTS[line])
		bubble.set_speaker_hud_position(_anchor())
		bubble.set_typing_progress(1.0,RICH_MARKUP.revealed_chars_at_time(_line_parsed,age,22.0))
	if elapsed>=SEQUENCE_END:
		world.staff_story.introduction_seen=true
		YARN.set_var("scientist_alive", true)
		world.queue_story_checkpoint()
		elapsed=SEQUENCE_END + 1.0
		_dismiss()

func _chair_in_view() -> bool:
	var camera: Camera3D = world.camera_3d
	if not is_instance_valid(camera) or not chair.is_visible_in_tree():
		return false
	var center := chair.global_position + Vector3.UP * 0.85
	if camera.is_position_behind(center):
		return false
	# Leave room for the seated head, seat back and feet at the frame edge.
	var frame := camera.get_viewport().get_visible_rect()
	return frame.grow(-frame.size.y * 0.10).has_point(camera.unproject_position(center))

func _question_distance()->float:
	return world._feet().distance_to(PLAN.WATCH_FIXTURES.CameraChair.get_center())

func _can_ask()->bool:
	return active and is_instance_valid(actor) and not actor.dead and elapsed>=SEQUENCE_END+.5 \
		and not world.on_lower_floor and world.transition_phase==&"IDLE" \
		and is_instance_valid(world.player) and not world.player.dead \
		and world.player.movement_enabled and not world.player.phone_input_locked \
		and PLAN.UPPER.observation.has_point(world._feet())

func _update_questions()->void:
	if not _can_ask():
		_close_questions()
		return
	var distance:=_question_distance()
	if is_instance_valid(question_dialogue) and question_dialogue.is_engaged():
		if distance>QUESTION_REACH+.55:_close_questions()
		return
	if is_instance_valid(question_dialogue) and question_dialogue.is_letterbox_active():
		return
	if distance>QUESTION_REACH:
		if is_instance_valid(question_hint):question_hint.hide()
		return
	_ensure_question_hint()
	var p:=_anchor()
	if Rect2(Vector2.ZERO,DreamDialogueBubble.SCREEN_SIZE).has_point(p):
		question_hint.present_above(p)
	else:
		question_hint.hide()

func _ensure_question_hint()->void:
	if is_instance_valid(question_hint):return
	question_hint_layer=CanvasLayer.new()
	question_hint_layer.name="ScientistQuestionHintLayer"
	question_hint_layer.layer=70
	get_tree().root.add_child(question_hint_layer)
	question_hint=KEY_HINT.new()
	question_hint.name="ScientistQuestionKeyHint"
	question_hint_layer.add_child(question_hint)

func _input(event:InputEvent)->void:
	if not event.is_action_pressed(&"pickup_weapon") or event.is_echo():
		return
	if not is_instance_valid(question_hint) or not question_hint.visible or not _can_ask() or _question_distance()>QUESTION_REACH:
		return
	var compiled:=YARN.compile_node(YARN.CHAPTER_ONE,QUESTION_NODE)
	var nodes:Dictionary=compiled.nodes
	var first:StringName=compiled.start_id
	if not nodes.has(first):return
	if not is_instance_valid(question_dialogue):
		question_dialogue=QuestionDialogue.new()
		question_dialogue.name="ScientistQuestions"
		get_tree().root.add_child(question_dialogue)
		question_dialogue.process_mode=Node.PROCESS_MODE_PAUSABLE
		question_dialogue.layer=70
		question_dialogue.actor_hud_anchor=_anchor
	nodes[first]["text"]=""
	world.weapon_interaction_consumed_until_release=true
	get_viewport().set_input_as_handled()
	question_hint.hide()
	var crosshair:Control=world.run_interface.crosshair if is_instance_valid(world.run_interface) else null
	question_dialogue.open_framed(nodes,first,world.dialogue_camera,actor,world.player,crosshair)

func _close_questions()->void:
	if is_instance_valid(question_hint):question_hint.hide()
	if is_instance_valid(question_dialogue) and question_dialogue.is_engaged():
		question_dialogue.stop_sequence()


func _anchor()->Vector2:
	var point:Vector2=world.camera_3d.unproject_position(bridge.get_status_mark_world_position())
	return SPEECH.to_canvas(point,world.camera_3d.get_viewport().size,DreamDialogueBubble.SCREEN_SIZE,world)

func _say(index:int)->void:
	current_line=index
	if not is_instance_valid(bubble_layer):
		bubble_layer=CanvasLayer.new()
		bubble_layer.name="ScientistSpeech"
		bubble_layer.layer=70
		bubble_layer.visible=not world.player.phone_input_locked
		get_tree().root.add_child(bubble_layer)
		bubble=SPEECH.mount(bubble_layer,&"ScientistSpeechBubble")
	var live_text:=YARN.get_line_text(YARN.CHAPTER_ONE,&"Chapter1_01_HangarFirst",YARN_IDS[index],LINES[index])
	_line_parsed=RICH_MARKUP.parse(live_text)
	bubble.begin_caption(live_text,_anchor())

func _on_killed()->void:
	_close_questions()
	world.staff_story.scientist_killed=true
	world.staff_story.crew_escaped=false
	YARN.set_var("scientist_alive", false)
	world.queue_story_checkpoint()
	_dismiss()

func _dismiss()->void:
	if is_instance_valid(bubble):bubble.dismiss(0)

func _exit_tree()->void:
	if is_instance_valid(bubble_layer):bubble_layer.queue_free()
	if is_instance_valid(question_hint_layer):question_hint_layer.queue_free()
	if is_instance_valid(question_dialogue):
		question_dialogue.stop_sequence()
		question_dialogue.queue_free()
