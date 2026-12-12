extends Node3D

const ART := preload("res://scripts/levels/chapter_01/upper_dock/upper_dock_art.gd")
const BREACH_FX := preload("res://scripts/levels/chapter_01/upper_dock/upper_dock_breach.gd")
const TAXI := preload("res://art/h06_upper_dock/rescue_taxi.res")
const TAXI_CARGO := preload("res://scripts/levels/chapter_01/rescue_taxi_cargo.gd")
const TAXI_DRIVER := preload("res://scripts/preview/prologue_08_taxi/taxi_driver.gd")
const FONT := preload("res://scripts/ui/pixel_font.gd")
const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
const RICH_MARKUP := preload("res://scripts/ui/dialogue/dialogue_rich_markup.gd")
const BLIPS := preload("res://scripts/audio/dialogue_blips.gd")
const BANG := preload("res://sfx/combat_machinery/explosion.res")
const METAL := preload("res://sfx/h06/freight_gate_breach.res")
const TAXI_AUDIO := preload("res://scripts/audio/hover_taxi_audio.gd")
const LASER_LOCK := preload("res://sfx/h06/laser_sweep.res")
const CONTACTS := preload("res://scripts/audio/contact_audio.gd")
const DOOR_OPEN := preload("res://sfx/metro/door_air_open.wav")
const DOOR_CLOSE := preload("res://sfx/metro/door_air_close.wav")

const IDENTIFY := .20
const OPTIMIZE := 2.38
const OPTIMIZE_END := 3.92
# Explicit 0.60s muzzle-locked suffocating tension hold after "准备执行优化。" before breach!
const BREACH := OPTIMIZE_END + 0.62
const APPROACH := BREACH+.12
const PARK := APPROACH+1.46
const INVITE := PARK+.48
const WALK := INVITE+.19
const CLIMB := WALK+.53
const SEATED := CLIMB+.57
const SILL_POINT := Vector3(-1.00,.45,.30)
const SILL_CONTACT := CLIMB + .57 * .55
const SEAT_CONTACT := SEATED - .065
const DOOR_SHUT := SEATED+.44
const CLEAR := SEATED+1.86
const FINISH := CLEAR+.48
const PICKUP := Vector3(1.27,.29,-3.94)
const START := Vector3(0,.48,-39.0)
const DOOR_OPEN_POSE := 1.6
const BRAKE_REBOUND := PARK - .12
const TAKEOFF_REBOUND := SEATED + .28
const CAPTION_CUES := [
	{"start": IDENTIFY, "end": OPTIMIZE - 0.08, "line": &"dock_1", "fallback": "发现编号 [color=#7ed2f2]4092[/color]。", "speaker": &"guard"},
	{"start": OPTIMIZE, "end": OPTIMIZE_END, "line": &"dock_2", "fallback": "准备执行[color=#ff6464][b]优化[/b][/color]。", "speaker": &"guard"},
	{"start": INVITE, "end": INVITE + 1.24, "line": &"dock_rescue", "fallback": "[size=18][shake]快上车！[/shake][/size]", "speaker": &"p2"},
]

var taxi: Node3D
var boarding := false
var seated := false
var player_mark := ART.LOCK_MARK
var player_look := Vector3(0,.70,ART.DOOR_PLANE)
var _breach: BREACH_FX
var _door_animation: AnimationPlayer
var _tailgate: TAXI_CARGO.Tailgate
var _passenger_foot: Node3D
var _driver_mount: Node3D
var _driver: TAXI_DRIVER
var _driver_fierce_active := false
var _headlights: SpotLight3D
var _headlight_glare: OmniLight3D
var _exhaust: OmniLight3D
var _voice: BLIPS
var _impact: AudioStreamPlayer3D
var _metal: AudioStreamPlayer3D
var _door_sound: AudioStreamPlayer3D
var _sill_contact: AudioStreamPlayer3D
var _seat_contact: AudioStreamPlayer3D
var _engine: AudioStreamPlayer3D
var _thrust: AudioStreamPlayer3D
var _brake: AudioStreamPlayer3D
var _launch: AudioStreamPlayer3D
var _laser_sound: AudioStreamPlayer3D
var _caption: RichTextLabel
var _caption_bold_font: FontVariation
var _caption_index := -1
var _caption_plain := ""
var _caption_raw := ""
var _caption_base_size := 14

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
	var hull_center := _measure_taxi_hull_center()
	_tailgate = TAXI_CARGO.load_trunk(taxi, _door_animation)
	_hold_animation(&"Gullwing")
	_hold_animation(&"PassengerDoor")
	_build_driver(hull_center)
	_headlights = ART._spot(taxi,"TaxiHeadlights",Vector3(0,.48,1.51),Vector3(0,.12,10.0),Color("eef4d6"),34.0,22.0)
	_headlights.light_volumetric_fog_energy = 2.6
	_headlight_glare = ART._omni(taxi,"TaxiHeadlightBurst",Vector3(0,.58,1.62),Color("fff7dc"),0.0,14.5)
	_headlight_glare.light_volumetric_fog_energy = 2.2
	_exhaust = ART._omni(taxi,"TaxiExhaust",Vector3(0,.02,-1.46),Color("ff8d4b"),1.0,3.45)
	_build_audio()
	_build_captions()
	reset()


func _measure_taxi_hull_center() -> Vector3:
	var model_inverse := taxi.global_transform.affine_inverse()
	var hull_bounds := AABB()
	var first := true
	for part: MeshInstance3D in taxi.find_children("*", "MeshInstance3D", true, false):
		var piece := (model_inverse * part.global_transform) * part.get_aabb()
		hull_bounds = piece if first else hull_bounds.merge(piece)
		first = false
	return hull_bounds.get_center() if not first else Vector3.ZERO


func reset() -> void:
	_voice.clear_line()
	for cue in [_impact, _metal, _door_sound, _engine, _thrust, _brake, _launch, _laser_sound, _sill_contact, _seat_contact]:
		cue.stop()
	_driver_fierce_active = false
	present(-1.0)
	_door_animation.seek(0.0,true)
	taxi.reset_physics_interpolation()


func present_driver(camera: Camera3D, delta: float, age: float) -> void:
	if not taxi.visible or not is_instance_valid(_driver) or not is_instance_valid(_driver_mount):
		return
	var leaning_shout := age >= INVITE - 0.10 and age < SEATED + 0.15
	var fierce_mode := age >= APPROACH and age < CLEAR
	if fierce_mode and not _driver_fierce_active:
		_driver_fierce_active = true
		_driver.apply_story_expression(&"fierce", &"fierce", true)
	elif not fierce_mode and _driver_fierce_active:
		_driver_fierce_active = false
		_driver.apply_story_expression(&"neutral", -1, false)
	# Lean toward open passenger gullwing as P2 shouts "快上车！"
	var lean_t := smoothstep(INVITE - 0.14, INVITE + 0.12, age) * (1.0 - smoothstep(WALK + 0.35, SEATED, age))
	var base_hip := Vector3(0.24, -0.195, -0.075)
	var lean_hip := Vector3(0.03, -0.168, 0.035)
	_driver.configure_story_seat(base_hip.lerp(lean_hip, lean_t))
	_driver.set_dialogue_speech_time((age - INVITE) if (age >= INVITE and age < INVITE + 1.15) else -1.0)
	var approach := clampf((age - APPROACH) / maxf(0.01, PARK - APPROACH), 0.0, 1.0)
	var steering := 0.0
	var motion := Vector2.ZERO
	var pedals := Vector2.ZERO
	if age < PARK:
		var drift_wave := sin(PI * smoothstep(0.42, 0.98, approach))
		steering = -0.82 * drift_wave
		motion = Vector2(drift_wave * 0.78, -smoothstep(0.55, 0.96, approach) * 0.85)
		pedals = Vector2(smoothstep(0.55, 0.95, approach), 0.2)
	elif age >= SEATED:
		var dep := clampf((age - SEATED) / maxf(0.01, CLEAR - SEATED), 0.0, 1.0)
		steering = 0.92 * sin(PI * smoothstep(0.0, 0.45, dep))
		motion = Vector2(-steering * 0.72, smoothstep(0.0, 0.35, dep) * 0.85)
		pedals = Vector2(0.0, smoothstep(0.0, 0.35, dep))
	elif leaning_shout:
		motion = Vector2(-0.32 * lean_t, 0.12 * lean_t)
	_driver.constrain_to_cabin(_driver_mount.global_transform.affine_inverse())
	_driver.present(camera, delta, steering, motion, pedals)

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
		var advance := 1.0-pow(1.0-approach,2.35)
		# High-speed breach swooping into a hard drift-brake stop beside Rei
		var drift_phase := smoothstep(0.46, 0.96, approach)
		var drift_arc := sin(PI * drift_phase)
		var drift_yaw := 0.34 * drift_arc - 0.10 * smoothstep(0.82, 1.0, approach)
		var lateral_whip := 0.72 * drift_arc
		taxi.position = START.lerp(PICKUP,advance) + Vector3(lateral_whip, .17*sin(PI*approach), 0.0)
		taxi.rotation = Vector3(-.058*sin(PI*approach), drift_yaw, .095*drift_arc + .035*sin(TAU*approach))
		_tailgate.set_case_shift(0.0)
		var coast := smoothstep(.44, 1.0, approach)
		_engine.pitch_scale = lerpf(1.15, .91, coast)
		_engine.volume_db = lerpf(-16.0, -26.0, coast)
		_thrust.pitch_scale = lerpf(1.18, .88, coast)
		_thrust.volume_db = lerpf(-18.0, -55.0, coast)
		# Blinding headlights pierce the breached darkness on entry, then settle to strong pickup beam
		var glare_fade := 1.0 - smoothstep(0.0, 0.62, approach)
		_headlights.light_energy = lerpf(36.0, 10.2, smoothstep(0.15, 0.95, approach))
		if is_instance_valid(_headlight_glare):
			_headlight_glare.light_energy = 11.5 * glare_fade
		_exhaust.light_energy = lerpf(5.4,1.6,smoothstep(.47,1.0,approach))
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
	var fade := 28.0 * smoothstep(.75, 1.0, departure)
	_engine.pitch_scale = lerpf(.91, 1.16, throttle)
	_engine.volume_db = lerpf(-26.0, -16.0, throttle) - fade
	_thrust.pitch_scale = lerpf(.88, 1.26, throttle)
	_thrust.volume_db = lerpf(-55.0, -17.0, throttle) - fade
	var tunnel_dark := 1.0-smoothstep(.80,.99,departure)
	_headlights.light_energy = lerpf(10.2,15.5,throttle)*tunnel_dark
	if is_instance_valid(_headlight_glare):
		_headlight_glare.light_energy = 0.0
	_exhaust.light_energy = lerpf(1.6,8.7,smoothstep(0.0,.25,departure_age))*tunnel_dark

func _player_at_pickup(age: float) -> void:
	var sill := taxi.to_global(SILL_POINT)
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

func _build_driver(hull_center: Vector3) -> void:
	_driver_mount = Node3D.new()
	_driver_mount.name = "DriverMount"
	_driver_mount.position = hull_center
	taxi.add_child(_driver_mount)
	_driver = TAXI_DRIVER.new()
	_driver.name = "Protagonist2Driver"
	_driver_mount.add_child(_driver)
	_driver.configure_story_seat(Vector3(0.24, -0.195, -0.075))

func play_crossed(previous: float, age: float) -> void:
	# Only the live timeline plays the caption. Warmup also calls present().
	if _caption_index < 0:
		if _voice.has_line():
			_voice.clear_line()
	elif previous < float(CAPTION_CUES[_caption_index].start):
		var speaker_id: StringName = CAPTION_CUES[_caption_index].get("speaker", &"guard")
		var bank := BLIPS.PROTAGONIST_2 if speaker_id == &"p2" else BLIPS.EMPLOYEE
		_voice.begin_line(bank, _caption_plain, true)
	# Subtle laser lock audio cue when targeting beams tighten before the 0.6s hold
	if previous < OPTIMIZE_END and age >= OPTIMIZE_END and is_instance_valid(_laser_sound):
		_laser_sound.play()
	if previous < BREACH and age >= BREACH:
		if is_instance_valid(_laser_sound):
			_laser_sound.stop()
		_impact.play()
		_metal.play()
	if previous < APPROACH and age >= APPROACH:
		_engine.play()
		_thrust.play()
	var braking := lerpf(APPROACH, PARK, .48)
	if previous < braking and age >= braking:
		_brake.play()
	if previous < PARK and age >= PARK:
		_door_sound.stream = DOOR_OPEN
		_door_sound.play()
	if previous < SILL_CONTACT and age >= SILL_CONTACT and age < SEAT_CONTACT:
		_sill_contact.play()
	if previous < SEAT_CONTACT and age >= SEAT_CONTACT and age < DOOR_SHUT:
		_seat_contact.play()
	if previous < SEATED and age >= SEATED:
		_door_sound.stream = DOOR_CLOSE
		_door_sound.play()
		_launch.play()
	if previous < CLEAR and age >= CLEAR:
		for cue in [_engine, _thrust, _brake, _launch, _impact, _metal]:
			cue.stop()


func _present_caption(age: float) -> void:
	var index := -1
	for i in CAPTION_CUES.size():
		if age >= CAPTION_CUES[i].start and age < CAPTION_CUES[i].end:
			index = i
			break
	if index == _caption_index:
		return
	_caption_index = index
	_caption.visible = index >= 0
	if index >= 0:
		var cue: Dictionary = CAPTION_CUES[index]
		_caption_raw = YARN.get_line_text(YARN.CHAPTER_ONE, &"Chapter1_07_UpperDock", cue.line, cue.fallback)
		_refresh_caption_bbcode()


func _refresh_caption_bbcode() -> void:
	if _caption == null or _caption_raw.is_empty():
		return
	var parsed := RICH_MARKUP.parse(_caption_raw, 14, false)
	_caption_plain = str(parsed.get("plain", _caption_raw))
	var scale_factor := float(_caption_base_size) / 14.0
	for run in parsed.get("runs", []):
		var rsize := int(run.get("size", 14))
		run["size"] = _caption_base_size if rsize == 14 else maxi(10, roundi(float(rsize) * scale_factor))
	_caption.text = "[center]%s[/center]" % RICH_MARKUP.build_bbcode_prefix(parsed, _caption_plain.length(), _caption_base_size)

func _build_audio() -> void:
	_voice = BLIPS.new()
	add_child(_voice)
	_voice.name = "DockDialogue"
	var opening := Vector3(0, 2.08, ART.DOOR_PLANE + .25)
	# Preserve the existing impact balance at the wide shot, 45 m from the door.
	_impact = TAXI_AUDIO.mount(self, &"BreachImpact", BANG, opening, -5.0, 120.0, 68.0)
	_impact.pitch_scale = .88
	_metal = TAXI_AUDIO.mount(self, &"BreachMetal", METAL, opening, -7.5, 120.0, 68.0)
	_metal.pitch_scale = .96
	_laser_sound = TAXI_AUDIO.mount(self, &"LaserLockHum", LASER_LOCK,
		ART.LOCK_MARK + Vector3.UP, -18.5, 48.0, 15.0)
	_laser_sound.pitch_scale = 1.48
	_engine = TAXI_AUDIO.mount(taxi, &"TaxiEngine", TAXI_AUDIO.LIFT, Vector3(0,.23,0), -16.0, 66.0, 13.0)
	_thrust = TAXI_AUDIO.mount(taxi, &"TaxiThrust", TAXI_AUDIO.THRUST, _exhaust.position, -17.0, 66.0, 13.0)
	_brake = TAXI_AUDIO.brake(taxi, &"CounterThrust", 54.0, 13.0)
	_launch = TAXI_AUDIO.mount(taxi, &"DepartureJet", TAXI_AUDIO.BURST, _exhaust.position, -11.0, 54.0, 13.0)
	_sill_contact = TAXI_AUDIO.mount(taxi, &"BoardSill", CONTACTS.SILL, SILL_POINT, -16.5, 54.0, 18.0)
	_seat_contact = TAXI_AUDIO.mount(_passenger_foot, &"SeatSettle", CONTACTS.SEAT, Vector3.UP*.39, -17.5, 54.0, 18.0)
	_door_sound = TAXI_AUDIO.mount(taxi, &"GullwingHydraulics", DOOR_OPEN,
		Vector3(-.86,.87,.12), -13.0, 45.0, 12.0)


func _build_captions() -> void:
	var layer := CanvasLayer.new()
	layer.name = "DockCaptions"
	layer.layer = 80
	layer.set_meta(&"world_post_effect",true)
	add_child(layer)
	_caption = RichTextLabel.new()
	_caption.name = "Dialogue"
	_caption.hide()
	_caption.bbcode_enabled = true
	_caption.fit_content = true
	_caption.scroll_active = false
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base_font := FONT.get_font()
	_caption_bold_font = FontVariation.new()
	_caption_bold_font.base_font = base_font
	_caption_bold_font.variation_embolden = 0.50
	_caption_bold_font.spacing_glyph = 1
	_caption.add_theme_font_override(&"normal_font", base_font)
	_caption.add_theme_font_override(&"bold_font", _caption_bold_font)
	_caption.add_theme_color_override(&"default_color", Color("fff5dd"))
	_caption.add_theme_color_override(&"font_outline_color", Color("0b0b10"))
	_caption.install_effect(RICH_MARKUP.BlinkEffect.new())
	layer.add_child(_caption)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	get_viewport().size_changed.connect(_resize_captions)
	_resize_captions()

func _resize_captions() -> void:
	var scale := maxf(get_viewport().get_visible_rect().size.y/360.0,1.0)
	_caption_base_size = 13 * maxi(roundi(scale), 1)
	_caption.add_theme_font_size_override(&"normal_font_size", _caption_base_size)
	_caption.add_theme_font_size_override(&"bold_font_size", _caption_base_size)
	_caption.add_theme_constant_override(&"outline_size", roundi(3.0 * scale))
	_caption.offset_top = -54.0 * scale
	_caption.offset_bottom = -18.0 * scale
	if _caption_index >= 0:
		_refresh_caption_bbcode()
