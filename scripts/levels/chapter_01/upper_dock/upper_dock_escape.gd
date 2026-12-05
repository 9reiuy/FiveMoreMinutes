extends Node3D

const ART := preload("res://scripts/levels/chapter_01/upper_dock/upper_dock_art.gd")
const BREACH_FX := preload("res://scripts/levels/chapter_01/upper_dock/upper_dock_breach.gd")
const TAXI := preload("res://art/h06_upper_dock/rescue_taxi.res")
const TAXI_CARGO := preload("res://scripts/levels/chapter_01/rescue_taxi_cargo.gd")
const CAB_DRIVER := preload("res://scenes/story/pixel_actor.tscn")
const FONT := preload("res://scripts/ui/crisp_interaction_font.gd")
const CALL_4092 := preload("res://sfx/h06/dock_4092.res")
const CALL_OPTIMIZE := preload("res://sfx/h06/dock_optimize.res")
const CALL_BOARD := preload("res://sfx/h06/dock_board.res")
const BANG := preload("res://sfx/combat_machinery/explosion.res")
const METAL := preload("res://sfx/h06/freight_gate_breach.res")
const MOTOR := preload("res://sfx/parking/van_engine.wav")
const DOOR_OPEN := preload("res://sfx/metro/door_air_open.wav")
const DOOR_CLOSE := preload("res://sfx/metro/door_air_close.wav")

const IDENTIFY := .20
const OPTIMIZE := 2.48
const BREACH := 4.14
const APPROACH := BREACH+.12
const PARK := APPROACH+1.46
const INVITE := PARK+.52
const WALK := INVITE+.19
const CLIMB := WALK+.53
const SEATED := CLIMB+.57
const DOOR_SHUT := SEATED+.44
const CLEAR := SEATED+1.86
const FINISH := CLEAR+.48
const PICKUP := Vector3(1.27,.29,-3.94)
const START := Vector3(0,.48,-39.0)
const DOOR_OPEN_POSE := 1.6
const BRAKE_REBOUND := PARK - .12
const TAKEOFF_REBOUND := SEATED + .28

var taxi: Node3D
var boarding := false
var seated := false
var player_mark := ART.LOCK_MARK
var player_look := Vector3(0,.70,ART.DOOR_PLANE)
var _breach: BREACH_FX
var _door_animation: AnimationPlayer
var _tailgate: TAXI_CARGO.Tailgate
var _passenger_foot: Node3D
var _driver: PixelActorPerformance
var _headlights: SpotLight3D
var _exhaust: OmniLight3D
var _voice: AudioStreamPlayer
var _impact: AudioStreamPlayer
var _door_sound: AudioStreamPlayer3D
var _engine: AudioStreamPlayer3D
var _caption: Label

func build(hall: ART) -> void:
	_breach = BREACH_FX.new()
	_breach.name = "TransferDoorBreach"
	add_child(_breach)
	_breach.build(hall)
	taxi = TAXI.instantiate() as Node3D
	taxi.name = "RescueTaxi"
	add_child(taxi)
	_passenger_foot = taxi.find_child("Passenger_Foot_Anchor", true, false) as Node3D
	_door_animation = taxi.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
	_tailgate = TAXI_CARGO.load_trunk(taxi, _door_animation)
	_hold_animation(&"Gullwing")
	_hold_animation(&"PassengerDoor")
	_build_driver()
	_headlights = ART._spot(taxi,"TaxiHeadlights",Vector3(0,.48,1.51),Vector3(0,.12,10.0),Color("dedbba"),23.0,17.5)
	_headlights.light_volumetric_fog_energy = 1.44
	_exhaust = ART._omni(taxi,"TaxiExhaust",Vector3(0,.02,-1.46),Color("ff8d4b"),1.0,3.45)
	_build_audio()
	_build_captions()
	reset()

func reset() -> void:
	_voice.stop()
	_impact.stop()
	_door_sound.stop()
	_engine.stop()
	present(-1.0)
	_door_animation.seek(0.0,true)
	taxi.reset_physics_interpolation()

func present_driver(camera: Camera3D, delta: float, age: float) -> void:
	if not taxi.visible:
		return
	var turn_to_passenger := age >= PARK and age < SEATED
	var direction := -taxi.global_basis.x if turn_to_passenger else taxi.global_basis.z
	_driver.face_right = camera.global_basis.x.dot(direction) > 0.0
	_driver.face_away = camera.global_basis.z.dot(direction) < -.45
	_driver.advance(delta)
	_driver.align_to_camera(camera)
	# The cab frame and glazing supply the seating occlusion.
	_driver.material.set_shader_parameter(&"reference_depth_enabled",false)

func present(age: float) -> void:
	_breach.present(age-BREACH)
	_present_caption(age)
	var arriving := age >= APPROACH
	taxi.visible = arriving and age < CLEAR
	boarding = age >= WALK
	seated = age >= SEATED
	if not arriving:
		_tailgate.set_lift(0.0)
		_tailgate.set_case_shift(0.0)
		player_mark = ART.LOCK_MARK
		player_look = Vector3(0,.70,ART.DOOR_PLANE)
		return
	_place_taxi(age)
	_player_at_pickup(age)
	var door_time := _door_time(age)
	if not is_equal_approx(_door_animation.current_animation_position,door_time):
		_door_animation.seek(door_time,true)
	var brake_lift := .70 * TAXI_CARGO.bounce_lift(age - BRAKE_REBOUND)
	var takeoff_lift := .92 * TAXI_CARGO.bounce_lift(age - TAKEOFF_REBOUND)
	_tailgate.set_lift(maxf(brake_lift, takeoff_lift))

func _place_taxi(age: float) -> void:
	if age < SEATED:
		var approach := clampf((age-APPROACH)/(PARK-APPROACH),0.0,1.0)
		var advance := 1.0-pow(1.0-approach,2.23)
		taxi.position = START.lerp(PICKUP,advance)
		taxi.position.y += .17*sin(PI*approach)
		taxi.rotation = Vector3(-.045*sin(PI*approach),0,.043*sin(TAU*approach))
		_tailgate.set_case_shift(0.0)
		_engine.pitch_scale = lerpf(1.22,.76,smoothstep(.45,1.0,approach))
		_engine.volume_db = lerpf(-4.5,-16.0,smoothstep(.44,1.0,approach))
		_headlights.light_energy = lerpf(15.5,7.4,smoothstep(.70,1.0,approach))
		_exhaust.light_energy = lerpf(4.6,1.4,smoothstep(.47,1.0,approach))
		return
	var departure_age := age-SEATED
	var departure := clampf(departure_age/(CLEAR-SEATED),0.0,1.0)
	# The launch has forward speed on the first frame and builds speed through the turn.
	var distance := 41.0*departure*lerpf(.28,1.0,departure)
	var turn := smoothstep(0.0,.41,departure_age)
	var bank := sin(PI*turn)
	var center_lane := smoothstep(.18,.66,departure_age)
	taxi.position = Vector3(lerpf(PICKUP.x,0.0,center_lane)+bank*1.02,
		PICKUP.y+.37*departure+.30*sin(PI*departure),PICKUP.z-distance)
	taxi.rotation = Vector3(bank*.065,PI*turn,-bank*.19)
	_tailgate.set_case_shift(-.92*smoothstep(.06,.78,turn))
	var throttle := smoothstep(0.0,.42,departure_age)
	_engine.pitch_scale = lerpf(.76,1.39,throttle)
	_engine.volume_db = lerpf(-16.0,-3.5,throttle)-28.0*smoothstep(.75,1.0,departure)
	var tunnel_dark := 1.0-smoothstep(.80,.99,departure)
	_headlights.light_energy = lerpf(7.4,13.3,throttle)*tunnel_dark
	_exhaust.light_energy = lerpf(1.4,8.7,smoothstep(0.0,.25,departure_age))*tunnel_dark

func _player_at_pickup(age: float) -> void:
	var sill := taxi.to_global(Vector3(-1.00,.45,.30))
	var stand := Vector3(sill.x-.56,ART.LOCK_MARK.y,sill.z+.06)
	var foot := _passenger_foot.global_position
	player_look = taxi.global_position+Vector3(.1,.65,.38)
	if seated:
		player_mark = foot
		player_look = foot+taxi.global_basis.z*2.0+Vector3.UP*.70
	elif age >= CLIMB:
		var progress := clampf((age-CLIMB)/(SEATED-CLIMB),0.0,1.0)
		player_mark = stand.lerp(sill,smoothstep(0.0,.63,progress))
		player_mark = player_mark.lerp(foot,smoothstep(.49,1.0,progress))
		player_mark.y += sin(PI*progress)*.095
	else:
		player_mark = ART.LOCK_MARK.lerp(stand,smoothstep(WALK,CLIMB,age))

func _door_time(age: float) -> float:
	if age < SEATED:
		return DOOR_OPEN_POSE*clampf((age-PARK)/(INVITE-PARK),0.0,1.0)
	return DOOR_OPEN_POSE*(1.0-clampf((age-SEATED)/(DOOR_SHUT-SEATED),0.0,1.0))

func _hold_animation(clip: StringName) -> void:
	_door_animation.play(clip)
	_door_animation.seek(0.0,true)
	_door_animation.pause()

func _build_driver() -> void:
	var foot := taxi.find_child("Driver_Foot_Anchor",true,false) as Node3D
	_driver = CAB_DRIVER.instantiate() as PixelActorPerformance
	_driver.name = "CabDriver"
	_driver.skin = PixelActorPerformance.Costume.SCIENTIST_B
	_driver.style = PixelActorPerformance.Style.MEASURED
	_driver.externally_driven = true
	# Cab and glass already supply the vehicle's exterior shadow.
	_driver.pixel_shadow_enabled = false
	_driver.position = Vector3(0,-.09,-.24)
	foot.add_child(_driver)
	_driver.material.set_shader_parameter(&"character_light_scale",.66)
	_driver.play(&"sit")

func play_crossed(previous: float, age: float) -> void:
	if previous < IDENTIFY and age >= IDENTIFY:
		_say(CALL_4092,-8.1)
	if previous < OPTIMIZE and age >= OPTIMIZE:
		_say(CALL_OPTIMIZE,-8.1)
	if previous < BREACH and age >= BREACH:
		_impact.play()
		var mix := _impact.get_stream_playback() as AudioStreamPlaybackPolyphonic
		mix.play_stream(BANG,0.0,-5.5,.88)
		mix.play_stream(METAL,0.0,-8.0,.96)
	if previous < APPROACH and age >= APPROACH:
		_engine.play()
	if previous < PARK and age >= PARK:
		_door_sound.stream = DOOR_OPEN
		_door_sound.play()
	if previous < INVITE and age >= INVITE:
		_say(CALL_BOARD,-5.3)
	if previous < SEATED and age >= SEATED:
		_door_sound.stream = DOOR_CLOSE
		_door_sound.play()
	if previous < CLEAR and age >= CLEAR:
		_engine.stop()
		_impact.stop()

func _say(stream: AudioStream, db: float) -> void:
	_voice.stream = stream
	_voice.volume_db = db
	_voice.play()

func _present_caption(age: float) -> void:
	if age >= IDENTIFY and age < OPTIMIZE-.065:
		_caption.text = "发现编号4092"
	elif age >= OPTIMIZE and age < BREACH-.03:
		_caption.text = "准备执行优化"
	elif age >= INVITE and age < INVITE+1.18:
		_caption.text = "快上车"
	else:
		_caption.hide()
		return
	_caption.show()

func _build_audio() -> void:
	_voice = AudioStreamPlayer.new()
	_voice.name = "DockDialogue"
	_voice.bus = &"SFX"
	add_child(_voice)
	_impact = AudioStreamPlayer.new()
	_impact.name = "BreachImpact"
	_impact.bus = &"SFX"
	var mix := AudioStreamPolyphonic.new()
	mix.polyphony = 2
	_impact.stream = mix
	add_child(_impact)
	_engine = AudioStreamPlayer3D.new()
	_engine.name = "TaxiEngine"
	_engine.bus = &"SFX"
	_engine.unit_size = 11.0
	_engine.max_distance = 66.0
	_engine.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	var loop := MOTOR.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length()*loop.mix_rate)
	_engine.stream = loop
	taxi.add_child(_engine)
	_door_sound = AudioStreamPlayer3D.new()
	_door_sound.name = "GullwingHydraulics"
	_door_sound.position = Vector3(-.86,.87,.12)
	_door_sound.bus = &"SFX"
	_door_sound.volume_db = -9.0
	_door_sound.unit_size = 8.0
	taxi.add_child(_door_sound)

func _build_captions() -> void:
	var layer := CanvasLayer.new()
	layer.name = "DockCaptions"
	layer.layer = 80
	layer.set_meta(&"world_post_effect",true)
	add_child(layer)
	_caption = Label.new()
	_caption.name = "Dialogue"
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.add_theme_font_override(&"font",FONT.get_font())
	_caption.add_theme_color_override(&"font_color",Color("fff5dd"))
	_caption.add_theme_color_override(&"font_outline_color",Color("0b0b10"))
	layer.add_child(_caption)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	get_viewport().size_changed.connect(_resize_captions)
	_resize_captions()

func _resize_captions() -> void:
	var scale := maxf(get_viewport().get_visible_rect().size.y/360.0,1.0)
	_caption.add_theme_font_size_override(&"font_size",12*maxi(roundi(scale),1))
	_caption.add_theme_constant_override(&"outline_size",roundi(3.0*scale))
	_caption.offset_top = -47.0*scale
	_caption.offset_bottom = -24.0*scale
