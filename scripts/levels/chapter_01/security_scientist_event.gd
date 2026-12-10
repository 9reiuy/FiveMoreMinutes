extends Node3D
## Room-owned actor and chair; run-owned consequences. Dialogue never takes player input.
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
var seat_height:=0.0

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
	seat_height=room.to_global(Vector3(seat.x,.47,seat.y)).y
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
	bridge.ground_surface_height=PLAN.upper_height(PLAN.UPPER.observation.get_center())+.18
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
	if not value:_dismiss()

func _process(delta:float)->void:
	if is_instance_valid(bubble_layer):
		bubble_layer.visible=not world.player.phone_input_locked
	if not active or not is_instance_valid(actor) or actor.dead:return
	actor.advance_seated_pose(delta)
	_align_seat()
	if not started:
		if world.on_lower_floor or not PLAN.UPPER.observation.has_point(world._feet()):return
		started=true
		actor.seating.request(&"sit")
		world.staff_story.monitoring_shutter_open=true
		world.queue_story_checkpoint()
	if elapsed>=SEQUENCE_END + 0.5:return
	elapsed+=delta
	var turn:=smoothstep(0,TURN_SECONDS,elapsed)
	chair.rotation.y=chair_start+PI*turn
	actor.set_seated_facing(turn>=.5)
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

func _align_seat()->void:
	# Follow the registered contact inside the jacket as the actual camera tilts.
	var hips:Vector3=bridge.get_attached_part_world_position(actor.seat_contact)
	bridge.ground_surface_height+=seat_height-hips.y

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
	world.staff_story.scientist_killed=true
	world.staff_story.crew_escaped=false
	YARN.set_var("scientist_alive", false)
	world.queue_story_checkpoint()
	_dismiss()

func _dismiss()->void:
	if is_instance_valid(bubble):bubble.dismiss(0)

func _exit_tree()->void:
	if is_instance_valid(bubble_layer):bubble_layer.queue_free()
