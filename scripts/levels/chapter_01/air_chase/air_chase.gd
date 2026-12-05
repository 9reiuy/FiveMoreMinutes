extends Node3D

const CITY := preload("res://scripts/levels/chapter_01/air_chase/chase_city.gd")
const RUN := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const FLEET := preload("res://scripts/levels/chapter_01/air_chase/chase_fleet.gd")
const UPPER_TRAFFIC := preload("res://scripts/levels/chapter_01/air_chase/chase_upper_traffic.gd")
const CAB := preload("res://art/h06_upper_dock/rescue_taxi.res")
const TAXI_CARGO := preload("res://scripts/levels/chapter_01/rescue_taxi_cargo.gd")
const FONT := preload("res://scripts/ui/crisp_interaction_font.gd")
const OPTICS := preload("res://scripts/dream/office_light_optics.gd")
const CRASH := preload("res://sfx/parking/van_crash.wav")
const SOUNDS := preload("res://scripts/levels/chapter_01/air_chase/chase_soundscape.gd")
# Center of the right red tail lamp, just beyond the lens surface.
const TAIL_LAMP := Vector3(.3041,.6581,-1.577)
const CONTROLS := "W 加速   S 刹车   A / D 变道   空格 冲刺"
const RECENTER_DISTANCE := RUN.LOOP_LENGTH*8.0
const DISTRICT_FOLLOW := 35.0
const DISTRICT_FOLLOW_RATE := 7.5
const DISTRICT_EYE_HEIGHT := 4.2
const DISTRICT_PITCH := -9.4
const DISTRICT_LENS := 57.5
const DISTRICT_RAIL_START := -96.0
const DISTRICT_RAIL_RISE := 204.0
const DISTRICT_RAIL_FALL_START := 248.0
const DISTRICT_RAIL_FALL := 266.0
const DISTRICT_RAIL_X := -2.60
const DISTRICT_RAIL_SWEEP := 22.85
const DISTRICT_RAIL_EASE := .30

@export var district_study := false

@onready var camera: Camera3D = $Camera3D
@onready var taxi: Node3D = $Taxi
@onready var motor: AudioStreamPlayer = $Motor
@onready var ambience: AudioStreamPlayer = $StreetNoise
@onready var scrape: AudioStreamPlayer = $Collision
@onready var prompt: Label = $ChaseHUD/Prompt
@onready var boost_fill: ColorRect = $ChaseHUD/BoostTrack/Charge
@onready var boost_track: ColorRect = $ChaseHUD/BoostTrack
@onready var settings := get_node_or_null("/root/SettingsManager")

var run := RUN.new()
var fleet := FLEET.new()
var started := false
var _city := CITY.new()
var _upper_traffic: UPPER_TRAFFIC
var _soundscape: SOUNDS
var _render_origin := 0.0
var _air_time := 0.0
var _camera_eye := Vector3.ZERO
var _camera_look := Vector3.ZERO
var _district_camera_target := 0.0
var _district_camera_distance := 0.0
var _boost_trail: MeshInstance3D
var _tailgate: TAXI_CARGO.Tailgate
var _boost_rebound_at := -INF
var _impact_rebound_at := -INF
var _jets: OmniLight3D
var _optics: OPTICS
var _last_impacts := 0

func _ready() -> void:
	preload("res://scripts/app/game_input_actions.gd").configure()
	get_window().title = "1-8 · 浮港追逐 · 街区小样" if district_study else "1-8 · 浮港追逐"
	if settings != null and get_viewport() == get_tree().root:
		settings.set_root_scene_msaa(self, Viewport.MSAA_4X)
	_city.include_tourists = true
	camera.environment = _city.build($City,district_study)
	fleet.build($Traffic,district_study)
	if district_study:
		camera.far = CITY.DISTRICT_VIEW_DISTANCE
		camera.fov = DISTRICT_LENS
		_upper_traffic = UPPER_TRAFFIC.new()
		_upper_traffic.build($Traffic)
	_build_taxi()
	_optics = OPTICS.install(self,true,false,camera) as OPTICS
	if _optics != null:
		_optics.source_distance_limit = 60.0
	prompt.add_theme_font_override(&"font",FONT.get_font())
	_soundscape = SOUNDS.new()
	_soundscape.name = "HarborSoundscape"
	add_child(_soundscape)
	var market_height := CITY.HIGHRISES.STREET_LEVEL if district_study else CITY.MARKET
	_soundscape.configure(camera, ambience, motor, fleet, _upper_traffic, _city.rail_services(), district_study, market_height)
	scrape.stream = CRASH
	_restart()

func _physics_process(delta: float) -> void:
	var throttle := Input.get_action_strength(&"move_up")
	var brake := Input.get_action_strength(&"move_down")
	var side := Input.get_axis(&"move_left",&"move_right")
	var boost := Input.is_action_pressed(&"roll")
	started = started or throttle>0.0 or brake>0.0 or not is_zero_approx(side) or boost
	if started:
		var was_boosting := run.boosting
		run.advance(delta,throttle,brake,side,boost)
		if run.boosting and not was_boosting:
			_soundscape.play_boost_burst()
			# A second tap during the rebound keeps the lid's motion continuous.
			if run.elapsed - _boost_rebound_at >= TAXI_CARGO.BOUNCE_DURATION:
				_boost_rebound_at = run.elapsed
	if _last_impacts!=run.impacts:
		scrape.play()
		_last_impacts = run.impacts
		_impact_rebound_at = run.elapsed

func _process(delta: float) -> void:
	_air_time += delta
	_present(delta)

func _present(delta: float) -> void:
	# The street, taxi, traffic and camera all see the same instant between simulation ticks.
	var weight := Engine.get_physics_interpolation_fraction() if district_study and delta>0.0 else 1.0
	var distance := lerpf(run.previous_distance,run.distance,weight)
	var lane := lerpf(run.previous_lane,run.lane,weight)
	var side_speed := lerpf(run.previous_side_speed,run.side_speed,weight)
	# The normal circuit seam has no teleport. Recenter only to bound long-session render precision.
	var origin_at := floorf(distance/RECENTER_DISTANCE)*RECENTER_DISTANCE
	var origin_shift := origin_at-_render_origin
	_render_origin = origin_at
	_city.place_sections(distance,origin_at)
	_city.present_street_activity(_air_time,distance)
	var flying := run.outcome==RUN.Outcome.RUNNING
	var speed_gain := inverse_lerp(7.0,RUN.BOOST_SPEED,run.speed)
	var lift := sin(_air_time*4.1)*.07
	var steering := side_speed*.033
	var course := RUN.heading(distance,district_study)
	var forward := (course+Vector3(steering,0,0)).normalized()
	var roll := -side_speed*.016
	taxi.transform = Transform3D(Basis.looking_at(forward,Vector3.UP,true).rotated(forward,roll),
		RUN.point(distance,lane,lift,origin_at,district_study))
	if flying:
		var turn_angle := Vector3(course.x,0.0,course.z).signed_angle_to(
			Vector3(forward.x,0.0,forward.z),Vector3.UP)
		_tailgate.slide_case(turn_angle,delta)
	var motion_time := lerpf(run.previous_elapsed, run.elapsed, weight)
	var boost_lift := .55 * TAXI_CARGO.bounce_lift(motion_time - _boost_rebound_at)
	var impact_lift := TAXI_CARGO.bounce_lift(motion_time - _impact_rebound_at)
	_tailgate.set_lift(maxf(boost_lift, impact_lift))
	fleet.present(run,_air_time,origin_at,weight)
	if _upper_traffic != null:
		_upper_traffic.present(distance,_air_time,origin_at)
	_boost_trail.visible = flying and started
	FLEET.set_trail_length(_boost_trail,TAIL_LAMP,3.4 if not run.boosting else 8.4)
	_jets.light_energy = lerpf(1.5,5.6,speed_gain) if flying else .7
	if district_study:
		# Ease dolly speed changes on the same interpolated distance used by the taxi.
		var blend := 1.0-exp(-delta*DISTRICT_FOLLOW_RATE) if delta>0.0 else 1.0
		_district_camera_target = lerpf(_district_camera_target,distance,blend)
		_district_camera_distance = lerpf(_district_camera_distance,_district_camera_target,blend)
		_present_district_camera(_district_camera_distance,origin_at)
	else:
		_camera_eye.z += origin_shift
		_camera_look.z += origin_shift
		_present_default_camera(delta,speed_gain)
	if origin_shift!=0.0:
		taxi.reset_physics_interpolation()
		camera.reset_physics_interpolation()
		$Traffic.reset_physics_interpolation()
	_soundscape.present(delta, origin_at, started, run, Input.get_action_strength(&"move_up"))
	_update_hud()

func _present_district_camera(distance: float, origin_at: float) -> void:
	var station := distance-DISTRICT_FOLLOW
	# Hold a straight shot where there is room. Change track only around the wide bend.
	var advance := fposmod(station-DISTRICT_RAIL_START,RUN.LOOP_LENGTH)
	var sweep := _rail_progress(advance/DISTRICT_RAIL_RISE) \
		- _rail_progress((advance-DISTRICT_RAIL_FALL_START)/DISTRICT_RAIL_FALL)
	var center := DISTRICT_RAIL_X+DISTRICT_RAIL_SWEEP*sweep
	camera.position = Vector3(center,DISTRICT_EYE_HEIGHT,origin_at-station)
	camera.rotation = Vector3(deg_to_rad(DISTRICT_PITCH),0.0,0.0)

static func _rail_progress(normalized_distance: float) -> float:
	# Integrate a smooth speed ramp into a constant-speed middle, with zero acceleration at each join.
	var progress := clampf(normalized_distance,0.0,1.0)
	var edge := minf(progress,1.0-progress)
	var ramp := minf(edge/DISTRICT_RAIL_EASE,1.0)
	var distance := DISTRICT_RAIL_EASE*ramp*ramp*ramp*(1.0-.50*ramp) \
		+ maxf(edge-DISTRICT_RAIL_EASE,0.0)
	var half_progress := distance/(1.0-DISTRICT_RAIL_EASE)
	return half_progress if progress<.5 else 1.0-half_progress

func _present_default_camera(delta: float, speed_gain: float) -> void:
	var eye := Vector3(RUN.axis(run.distance-15.0)+run.lane*.41+.9,
		taxi.position.y+14.5,taxi.position.z+21.7+speed_gain*1.7)
	var focus := Vector3(RUN.axis(run.distance+15.0)+run.lane*.31,taxi.position.y-7.8,taxi.position.z-15.0)
	var blend := 1.0-exp(-delta*12.0) if delta>0.0 else 1.0
	_camera_eye = _camera_eye.lerp(eye,blend)
	_camera_look = _camera_look.lerp(focus,blend)
	var bump := 0.0
	if settings!=null and bool(settings.get_setting(&"screen_shake_enabled",true)):
		bump = .15*sin(run.impact_time*79.0)*smoothstep(.59,.94,run.impact_time)
	camera.look_at_from_position(_camera_eye+Vector3(bump,.53*bump,0),_camera_look)
	camera.fov = lerpf(56.5,61.0,speed_gain)

func _update_hud() -> void:
	boost_track.visible = started and run.outcome==RUN.Outcome.RUNNING
	boost_fill.size.x = boost_track.size.x*run.charge
	prompt.modulate = Color("f4e8d5")
	if run.outcome==RUN.Outcome.CAUGHT:
		prompt.text = "被巡逻车截停   ·   F5 重试"
		prompt.modulate = Color("ffac91")
	elif not started:
		prompt.text = CONTROLS
	elif run.impact_time>.48:
		prompt.text = "车身受撞   ·   避开前车"
		prompt.modulate = Color("ffc296")
	elif run.nearest_pursuer()<9.3:
		prompt.text = "追兵逼近   ·   空格 冲刺"
		prompt.modulate = Color("ffb195")
	else:
		prompt.text = CONTROLS if run.elapsed<5.4 else ""

func _build_taxi() -> void:
	var body := CAB.instantiate() as Node3D
	taxi.add_child(body)
	var animation := body.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
	_tailgate = TAXI_CARGO.load_trunk(body, animation)
	animation.play(&"Gullwing")
	animation.seek(0.0, true)
	animation.pause()
	_boost_trail = fleet.add_trail(taxi,TAIL_LAMP)
	_jets = OmniLight3D.new()
	_jets.name = "TaxiDriveGlow"
	_jets.position = Vector3(0,.07,-1.45)
	_jets.light_color = Color("ffae6b")
	_jets.omni_range = 4.2
	_jets.light_volumetric_fog_energy = .38
	taxi.add_child(_jets)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F5:
		get_viewport().set_input_as_handled()
		_restart()

func _restart() -> void:
	run.reset()
	started = false
	_air_time = 0.0
	_last_impacts = 0
	_boost_rebound_at = -INF
	_impact_rebound_at = -INF
	_tailgate.set_case_shift(0.0)
	scrape.stop()
	_soundscape.reset()
	if _optics != null:
		_optics.snap_clear_slots()
	_present(0.0)
	taxi.reset_physics_interpolation()
	camera.reset_physics_interpolation()
