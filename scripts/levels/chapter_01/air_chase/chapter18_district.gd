extends Node3D

signal chapter_completed

const CITY := preload("res://scripts/levels/chapter_01/air_chase/chase_city.gd")
const RUN := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const FLEET := preload("res://scripts/levels/chapter_01/air_chase/chase_fleet.gd")
const UPPER_TRAFFIC := preload("res://scripts/levels/chapter_01/air_chase/chase_upper_traffic.gd")
const CAB := preload("res://art/h06_upper_dock/rescue_taxi.res")
const TAXI_CARGO := preload("res://scripts/levels/chapter_01/rescue_taxi_cargo.gd")
const CAB_DRIVER := preload("res://scenes/story/pixel_actor.tscn")
const CAB_PASSENGER := preload("res://scenes/entities/dream_player.tscn")
const REI := preload("res://scripts/entities/dream_player.gd")
const BANGS := preload("res://scripts/entities/player_side_bangs.gd")
const REI_DISPLAY := preload("res://scripts/dream/dream_3d_actor_depth_bridge.gd")
const FONT := preload("res://scripts/ui/crisp_interaction_font.gd")
const OPTICS := preload("res://scripts/dream/office_light_optics.gd")
const CRASH := preload("res://sfx/parking/van_crash.wav")
const SOUNDS := preload("res://scripts/levels/chapter_01/air_chase/chase_soundscape.gd")
const EXHAUST := preload("res://scripts/levels/taxi_boost_exhaust.gd")
# Center of the right red tail lamp, just beyond the lens surface.
const TAIL_LAMP := Vector3(.3041,.6581,-1.577)
# The district mounts the original cab without the garage's hull recentering.
const CAB_REAR_OUTLET := Vector3(.25, .396, -1.570)
const CONTROLS := "W 加速   S 刹车   A / D 变道   空格 冲刺"
# The final district's passenger interchange is the campaign's exit.
const STORY_EXIT_DISTANCE := RUN.LOOP_LENGTH - 14.0
const STORY_EXIT_CUE := 0.85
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

@onready var camera: Camera3D = $Camera3D
@onready var taxi: Node3D = $Taxi
@onready var scrape: AudioStreamPlayer3D = $Taxi/Collision
@onready var prompt: Label = $DriveHUD/Prompt
@onready var boost_fill: ColorRect = $DriveHUD/BoostTrack/Charge
@onready var boost_track: ColorRect = $DriveHUD/BoostTrack
@onready var settings := get_node_or_null("/root/SettingsManager")

var run := RUN.new()
var fleet := FLEET.new()
var started := false
var story_mode := false
var _exit_cue_remaining := 0.0
var _completion_sent := false
var _city := CITY.new()
var _upper_traffic: UPPER_TRAFFIC
var _soundscape: SOUNDS
var _render_origin := 0.0
var _air_time := 0.0
var _district_camera_target := 0.0
var _district_camera_distance := 0.0
var _boost_trail: MeshInstance3D
var _boost_exhaust: EXHAUST
var _tailgate: TAXI_CARGO.Tailgate
var _boost_rebound_at := -INF
var _impact_rebound_at := -INF
var _jets: OmniLight3D
var _optics: OPTICS
var _last_impacts := 0
var _driver: PixelActorPerformance
var _passenger: REI
var _passenger_foot: Node3D
var _passenger_display: REI_DISPLAY
var _passenger_bangs: BANGS

func _ready() -> void:
	preload("res://scripts/app/game_input_actions.gd").configure()
	if not story_mode:
		get_window().title = "1-8 · 街区"
	if settings != null and get_viewport() == get_tree().root:
		settings.set_root_scene_msaa(self, Viewport.MSAA_4X)
	_city.include_tourists = true
	camera.environment = _city.build($City)
	const ATMO := preload("res://scripts/dream/scene_atmosphere_fx.gd")
	ATMO.apply_far_dof(camera, 84.0, 96.0, 0.044)
	_city.add_airway_rain()
	fleet.build($Traffic)
	camera.far = CITY.DISTRICT_VIEW_DISTANCE
	camera.fov = DISTRICT_LENS
	_upper_traffic = UPPER_TRAFFIC.new()
	_upper_traffic.build($Traffic)
	var cab := _build_taxi()
	_optics = OPTICS.install(self,true,false,camera) as OPTICS
	if _optics != null:
		_optics.source_distance_limit = 60.0
	prompt.add_theme_font_override(&"font",FONT.get_font())
	_soundscape = SOUNDS.new()
	_soundscape.name = "HarborSoundscape"
	add_child(_soundscape)
	_soundscape.configure(camera, cab, CAB_REAR_OUTLET, fleet, _upper_traffic, _city.rail_services(), CITY.HIGHRISES.STREET_LEVEL)
	_soundscape.attach_cargo(_tailgate)
	scrape.stream = CRASH
	_restart()

func _physics_process(delta: float) -> void:
	if _completion_sent:
		return
	var throttle := Input.get_action_strength(&"move_up")
	var brake := Input.get_action_strength(&"move_down")
	var side := Input.get_axis(&"move_left",&"move_right")
	var boost := Input.is_action_pressed(&"roll")
	var previous_speed := run.speed
	started = started or throttle>0.0 or brake>0.0 or not is_zero_approx(side) or boost
	if started:
		var was_boosting := run.boosting
		run.advance(delta,throttle,brake,side,boost)
		_soundscape.update_brake(brake, previous_speed, run)
		if run.boosting and not was_boosting:
			_soundscape.play_boost_burst()
			# A second tap during the rebound keeps the lid's motion continuous.
			if run.elapsed - _boost_rebound_at >= TAXI_CARGO.BOUNCE_DURATION:
				_boost_rebound_at = run.elapsed
	if _last_impacts!=run.impacts:
		# Lateral recoil is directed away from the point of contact.
		var side_hit := -signf(run.side_speed)
		scrape.position = taxi.global_basis.inverse() * Vector3(side_hit * 1.04, .38, -1.4 if is_zero_approx(side_hit) else 0.0)
		scrape.volume_db = lerpf(-22.0, -15.0, smoothstep(7.0, RUN.BOOST_SPEED, previous_speed))
		scrape.play()
		_last_impacts = run.impacts
		_impact_rebound_at = run.elapsed
	if story_mode and run.outcome == RUN.Outcome.RUNNING and run.previous_distance < STORY_EXIT_DISTANCE and run.distance >= STORY_EXIT_DISTANCE:
		run.escape()
		_exit_cue_remaining = STORY_EXIT_CUE
	elif run.outcome == RUN.Outcome.ESCAPED:
		_exit_cue_remaining -= delta
		if _exit_cue_remaining <= 0.0:
			_completion_sent = true
			_boost_exhaust.reset()
			_soundscape.stop()
			chapter_completed.emit()
			return
	var thrust := 0.0
	if started and run.outcome == RUN.Outcome.RUNNING and run.impact_time <= .45 and is_zero_approx(brake):
		if run.boosting:
			thrust = 2.0
		elif run.speed > previous_speed:
			thrust = throttle
	_boost_exhaust.set_power(thrust)

func _process(delta: float) -> void:
	_air_time += delta
	_present(delta)

func _present(delta: float) -> void:
	# The street, taxi, traffic and camera all see the same instant between simulation ticks.
	var weight := Engine.get_physics_interpolation_fraction() if delta>0.0 else 1.0
	var distance := lerpf(run.previous_distance,run.distance,weight)
	var lane := lerpf(run.previous_lane,run.lane,weight)
	var side_speed := lerpf(run.previous_side_speed,run.side_speed,weight)
	# The normal circuit seam has no teleport. Recenter only to bound long-session render precision.
	var origin_at := floorf(distance/RECENTER_DISTANCE)*RECENTER_DISTANCE
	var origin_shift := origin_at-_render_origin
	_render_origin = origin_at
	_city.place_sections(distance,origin_at)
	_city.present_street_activity(_air_time,distance)
	var flying := run.outcome!=RUN.Outcome.CAUGHT
	var speed_gain := inverse_lerp(7.0,RUN.BOOST_SPEED,run.speed)
	var lift := sin(_air_time*4.1)*.07
	var steering := side_speed*.033
	var course := RUN.heading(distance)
	var forward := (course+Vector3(steering,0,0)).normalized()
	var roll := -side_speed*.016
	taxi.transform = Transform3D(Basis.looking_at(forward,Vector3.UP,true).rotated(forward,roll),
		RUN.point(distance,lane,lift,origin_at))
	if flying:
		var turn_angle := Vector3(course.x,0.0,course.z).signed_angle_to(
			Vector3(forward.x,0.0,forward.z),Vector3.UP)
		_tailgate.slide_case(turn_angle,delta)
	var motion_time := lerpf(run.previous_elapsed, run.elapsed, weight)
	var boost_lift := .55 * TAXI_CARGO.bounce_lift(motion_time - _boost_rebound_at)
	var impact_lift := TAXI_CARGO.bounce_lift(motion_time - _impact_rebound_at)
	var lid_lift := maxf(boost_lift, impact_lift)
	_tailgate.set_lift(lid_lift)
	if flying and started and not _completion_sent:
		_soundscape.update_cargo(lid_lift, _tailgate.slide_fraction(), motion_time)
	fleet.present(run,_air_time,origin_at,weight)
	_upper_traffic.present(distance,_air_time,origin_at)
	_boost_trail.visible = flying and started
	FLEET.set_trail_length(_boost_trail,TAIL_LAMP,3.4 if not run.boosting else 8.4)
	var drive_glow := lerpf(1.5,5.6,speed_gain) if flying else .7
	_jets.light_energy = lerpf(drive_glow, .7, minf(_boost_exhaust.current_power(), 1.0))
	# Ease dolly speed changes on the same interpolated distance used by the taxi.
	var blend := 1.0-exp(-delta*DISTRICT_FOLLOW_RATE) if delta>0.0 else 1.0
	_district_camera_target = lerpf(_district_camera_target,distance,blend)
	_district_camera_distance = lerpf(_district_camera_distance,_district_camera_target,blend)
	_present_district_camera(_district_camera_distance,origin_at)
	if story_mode:
		_present_occupants(delta)
	if origin_shift!=0.0:
		taxi.reset_physics_interpolation()
		camera.reset_physics_interpolation()
		$Traffic.reset_physics_interpolation()
	if not _completion_sent:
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

func _update_hud() -> void:
	boost_track.visible = started and run.outcome==RUN.Outcome.RUNNING
	boost_fill.size.x = boost_track.size.x*run.charge
	prompt.modulate = Color("f4e8d5")
	if run.outcome==RUN.Outcome.CAUGHT:
		prompt.text = "被巡逻车截停   ·   F5 重试"
		prompt.modulate = Color("ffac91")
	elif run.outcome==RUN.Outcome.ESCAPED:
		prompt.text = "已脱离追踪"
	elif not started:
		prompt.text = CONTROLS
	elif run.impact_time>.48:
		prompt.text = "车身受撞   ·   避开前车"
		prompt.modulate = Color("ffc296")
	elif run.nearest_pursuer()<9.3:
		prompt.text = "追兵逼近   ·   空格 冲刺"
		prompt.modulate = Color("ffb195")
	elif run.elapsed<5.4:
		prompt.text = CONTROLS
	elif story_mode:
		prompt.text = "穿过换乘桥   ·   距出口 %d 米" % ceili(STORY_EXIT_DISTANCE - run.distance)
	else:
		prompt.text = ""

func _build_taxi() -> Node3D:
	var body := CAB.instantiate() as Node3D
	taxi.add_child(body)
	var animation := body.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
	_tailgate = TAXI_CARGO.load_trunk(body, animation)
	if story_mode:
		animation.play(&"PassengerDoor")
		animation.seek(0.0, true)
	animation.play(&"Gullwing")
	animation.seek(0.0, true)
	animation.pause()
	if story_mode:
		_build_occupants(body)
	_boost_trail = fleet.add_trail(taxi,TAIL_LAMP)
	_boost_exhaust = EXHAUST.mount(body, CAB_REAR_OUTLET, EXHAUST.FLIGHT_SPILL_RANGE)
	_jets = OmniLight3D.new()
	_jets.name = "TaxiDriveGlow"
	_jets.position = Vector3(0,.07,-1.45)
	_jets.light_color = Color("ffae6b")
	_jets.omni_range = 4.2
	_jets.light_volumetric_fog_energy = .38
	taxi.add_child(_jets)
	return body

func _build_occupants(body: Node3D) -> void:
	# Keep the same driver and passenger that boarded in the upper dock.
	_driver = CAB_DRIVER.instantiate() as PixelActorPerformance
	_driver.name = "CabDriver"
	_driver.skin = PixelActorPerformance.Costume.SCIENTIST_B
	_driver.style = PixelActorPerformance.Style.MEASURED
	_driver.externally_driven = true
	_driver.pixel_shadow_enabled = false
	_driver.position = Vector3(0, -.09, -.24)
	body.find_child("Driver_Foot_Anchor", true, false).add_child(_driver)
	_driver.material.set_shader_parameter(&"character_light_scale", .66)
	_driver.play(&"sit")
	_driver.advance(1.0)

	_passenger_foot = body.find_child("Passenger_Foot_Anchor", true, false) as Node3D
	var source := CanvasLayer.new()
	source.name = "PassengerPoseSource"
	source.visible = false
	source.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(source)
	_passenger = CAB_PASSENGER.instantiate() as REI
	source.add_child(_passenger)
	_passenger_bangs = _passenger.head_part.get_node(^"SideBangs")
	_passenger.set_attacking_enabled(false)
	_passenger.set_dash_enabled(false)
	var capture := SubViewport.new()
	capture.name = "PassengerPoseViewport"
	capture.transparent_bg = true
	capture.handle_input_locally = false
	capture.size = Vector2i(128, 128)
	capture.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(capture)
	var pose_root := Node2D.new()
	capture.add_child(pose_root)
	_passenger_display = REI_DISPLAY.new()
	_passenger_display.name = "CabPassenger"
	_passenger_display.office_linear_lighting = true
	add_child(_passenger_display)
	_passenger_display.configure(_passenger, capture, pose_root, source, [^"CharacterVisual"])
	_passenger_display.set_world_camera(camera)
	_passenger_display.shadow_proxy_enabled = false
	_passenger.remove_from_group(&"dream_player")
	_passenger.get_node(^"ProjectileHurtbox").remove_from_group(&"damage_hurtboxes")

func _present_occupants(delta: float) -> void:
	var forward := taxi.global_basis.z
	_driver.face_right = camera.global_basis.x.dot(forward) > 0.0
	_driver.face_away = camera.global_basis.z.dot(forward) < -.45
	_driver.advance(delta)
	_driver.align_to_camera(camera)
	# As on the dock, the cab frame and the glass supply the seating occlusion.
	_driver.material.set_shader_parameter(&"reference_depth_enabled", false)
	var feet := to_local(_passenger_foot.global_position)
	_passenger.position = Vector2(feet.x, feet.z) * REI_DISPLAY.PIXELS_PER_WORLD_CELL - _passenger.body_collision.position
	_passenger_display.ground_surface_height = feet.y
	var eye := _passenger_foot.global_position + Vector3.UP * .70
	_passenger.set_meta(&"aim_direction_override",
		camera.unproject_position(eye).direction_to(camera.unproject_position(eye + forward * 2.0)))
	_passenger._update_direction_animation(Vector2.ZERO, delta, Vector2.ZERO)
	_passenger._apply_driving_pose()
	_passenger.body_pivot.position.y += 3.0
	_passenger._update_player_blink(delta, delta)
	_passenger._update_visual_feedback()
	_passenger_bangs.step_actor(delta)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode==KEY_F5 or event.physical_keycode==KEY_F5):
		get_viewport().set_input_as_handled()
		if not _completion_sent:
			_restart()

func _restart() -> void:
	run.reset()
	started = false
	_exit_cue_remaining = 0.0
	_completion_sent = false
	_air_time = 0.0
	_last_impacts = 0
	_boost_rebound_at = -INF
	_impact_rebound_at = -INF
	_boost_exhaust.reset()
	_tailgate.set_case_shift(0.0)
	scrape.stop()
	_soundscape.reset()
	if _optics != null:
		_optics.snap_clear_slots()
	_present(0.0)
	taxi.reset_physics_interpolation()
	camera.reset_physics_interpolation()
