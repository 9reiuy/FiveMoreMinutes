extends Node3D
## Landing intercom at the head of the staff stair.
const LAMP_KIT := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const M := preload("res://scripts/levels/prologue/level_01/maintenance_environment.gd")
const SPEECH := preload("res://scripts/ui/dialogue/speech_bubble_host.gd")
const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
const CALL_CAPTION_SECONDS := 2.171
const REPLY_CAPTION_SECONDS := 4.184
const STATIC := preload("res://sfx/preview/screen_wall_static.res")
const FREIGHT := preload("res://scripts/levels/chapter_01/freight_art.gd")
const MECH := preload("res://scripts/audio/mechanical_audio.gd")
const THUD := preload("res://sfx/h06/freight_steel_step_1.res")
const FEET := Vector2(-21.5,-3.70)

var world: Node3D
var voice := AudioStreamPlayer3D.new()
var bubble: SPEECH.BUBBLE
var pilot := LAMP_KIT.SIGNAL.lens(LAMP_KIT.SIGNAL.READY,.68).duplicate() as StandardMaterial3D
var started := false
var answered := false
var phase := 0
var age := 0.
var caption := ""
var hangers: Array[Node3D] = []
var landing_light := OmniLight3D.new()
var shaken := false

func prepare(host: Node3D, deck_height: float) -> void:
	world = host
	name = "StaffStairIntercom"
	position = Vector3(FEET.x,deck_height,FEET.y)
	var casing := M.metal(Color("41494a"))
	M.box(self,"Post",Vector3(.12,1.1,.14),Vector3(0,.55,0),casing)
	M.box(self,"Receiver",Vector3(.44,.35,.27),Vector3(0,1.27,0),casing)
	pilot.emission_enabled = false
	LAMP_KIT.indicator(self,"ReceiveLamp",Vector3(.26,.076,.045),Vector3(0,1.38,.15),pilot,Vector3.BACK)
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
	_build_receiving_rail()
	set_process(false)

func approach(feet: Vector2, scientist_alive: bool) -> void:
	if started and not shaken and feet.y>4.9:
		shaken = true
		MECH.cue(self,&"BehindWall",THUD,Vector3(1.,.1,8.),-11.,28.,.81)
		world.request_camera_impulse(&"heavy",Vector2.RIGHT)
		create_tween().tween_method(_rattle,0.,2.4,2.4)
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

# The left end sits above the optional route into receiving. Its light also reaches
# the foot of the stairs so a player returning directly to the hangar sees the dip.
func _build_receiving_rail() -> void:
	var fm := FREIGHT.materials()
	var beam := Vector3(-24.25,4.45,8.26)-position
	M.box(self,"ReceivingRail",Vector3(7.2,.22,.31),beam,fm.trench_steel)
	for x in [-2.9,-1.9,-.5,.5,1.9,2.9]:
		M.box(self,"Paint",Vector3(.37,.034,.32),beam+Vector3(x,.121,0.),fm.safety_yellow)
	for i in 3:
		var pendant := Node3D.new()
		add_child(pendant)
		pendant.position = beam+Vector3(-2.4+i*2.4,0.,0.)
		hangers.append(pendant)
		for j in 9:
			var link := M.box(pendant,"Link",Vector3(.132,.275,.073),Vector3(0.,-.15-j*.25,0.),fm.steel_mid)
			link.rotation.y = PI*.5*(j%2)
		M.box(pendant,"Hoist",Vector3(.33,.38,.23),Vector3(0.,-2.27,0.),fm.safety_yellow)
		M.box(pendant,"Toe",Vector3(.21,.12,.15),Vector3(.06,-2.47,0.),fm.trench_steel)
	add_child(landing_light)
	landing_light.position = Vector3(-21.1,3.4,8.75)-position
	landing_light.light_color = Color("ffd595")
	landing_light.light_energy = 4.2
	landing_light.omni_range = 9.
	landing_light.shadow_enabled = true

func _rattle(t: float) -> void:
	landing_light.light_energy = .08 if t<.35 or (t>.43 and t<.52) else 4.2
	for i in hangers.size():
		var u := maxf(0.,t-.115*i)
		hangers[i].rotation.z = .56*sin(u*7.7)*exp(-1.62*u)*(1.-smoothstep(1.5,2.13,u))

func silence() -> void:
	set_process(false)
	voice.stop()
	pilot.emission_enabled = false
	bubble.dismiss(0.)
