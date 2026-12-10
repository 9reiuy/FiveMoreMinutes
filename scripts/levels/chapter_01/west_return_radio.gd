extends Node3D
## Landing intercom at the head of the staff stair.
const M := preload("res://scripts/levels/prologue/level_01/maintenance_environment.gd")
const SPEECH := preload("res://scripts/ui/dialogue/speech_bubble_host.gd")
const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
const CALL_CAPTION_SECONDS := 2.171
const REPLY_CAPTION_SECONDS := 4.184
const STATIC := preload("res://sfx/preview/screen_wall_static.res")
const FEET := Vector2(-21.5,-3.70)

var world: Node3D
var voice := AudioStreamPlayer3D.new()
var bubble: SPEECH.BUBBLE
var pilot := StandardMaterial3D.new()
var started := false
var answered := false
var phase := 0
var age := 0.
var caption := ""

func prepare(host: Node3D, deck_height: float) -> void:
	world = host
	name = "StaffStairIntercom"
	position = Vector3(FEET.x,deck_height,FEET.y)
	var casing := M.metal(Color("41494a"))
	M.box(self,"Post",Vector3(.12,1.1,.14),Vector3(0,.55,0),casing)
	M.box(self,"Receiver",Vector3(.44,.35,.27),Vector3(0,1.27,0),casing)
	pilot.albedo_color = Color("51ae99")
	pilot.emission = Color("81f5cb")
	M.box(self,"ReceiveLamp",Vector3(.23,.035,.026),Vector3(0,1.38,.14),pilot)
	voice.bus = &"OHI_Radio"
	voice.volume_db = -18.0
	voice.unit_size = 8.
	voice.max_distance = 28.
	add_child(voice)
	voice.position.y = 1.3
	var layer := CanvasLayer.new()
	layer.custom_viewport = get_tree().root
	layer.layer = 70
	add_child(layer)
	bubble = SPEECH.mount(layer)
	set_process(false)

func approach(feet: Vector2, scientist_alive: bool) -> void:
	if started or FEET.distance_squared_to(feet)>100.: return
	started = true
	answered = scientist_alive
	caption = YARN.get_line_text(YARN.CHAPTER_ONE, &"Chapter1_02_WestWing", &"radio_call", "机库呼叫 206。")
	pilot.emission_enabled = true
	set_process(true)

func _process(delta: float) -> void:
	bubble.get_parent().visible = not world.player.phone_input_locked
	age += delta
	if phase==0 and age>=CALL_CAPTION_SECONDS:
		phase = 1
		age = 0.
		if not answered:
			voice.stream = STATIC
			voice.play()
		if answered:
			YARN.set_var("scientist_alive", true)
			caption = YARN.get_line_text(YARN.CHAPTER_ONE, &"Chapter1_02_WestWing", &"radio_reply_alive", "收到。你们三个，\n撤到设备间。")
		else:
			caption = ""
		pilot.emission_enabled = answered
	elif phase==1 and age>=(REPLY_CAPTION_SECONDS if answered else .62):
		silence()
		return
	var camera: Camera3D = world.camera_3d
	var head := to_global(Vector3(0,1.56,0))
	if caption.is_empty() or camera.is_position_behind(head):
		bubble.hide()
		return
	var point := camera.unproject_position(head)
	var viewport := camera.get_viewport().get_visible_rect()
	if not viewport.has_point(point):
		bubble.hide()
		return
	var hud := SPEECH.to_canvas(point, viewport.size, get_tree().root.get_visible_rect().size, world)
	bubble.present_radio_line(hud, caption)

func silence() -> void:
	set_process(false)
	voice.stop()
	pilot.emission_enabled = false
	bubble.dismiss(0.)
