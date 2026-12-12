extends Node3D

signal completed

const ART := preload("res://scripts/levels/chapter_01/upper_dock/upper_dock_art.gd")
const CROWD := preload("res://scripts/levels/chapter_01/upper_dock/upper_dock_crowd.gd")
const CONTACTS := preload("res://scripts/audio/contact_audio.gd")
const ESCAPE := preload("res://scripts/levels/chapter_01/upper_dock/upper_dock_escape.gd")
const LIFT := preload("res://scripts/levels/chapter_01/inclined_lift.gd")
const RIDER := preload("res://scripts/story/pixel_actor_performance.gd")
const FITTINGS := preload("res://scripts/levels/chapter_01/facility_fittings.gd")
const KIT := preload("res://scripts/levels/chapter_01/h06_materials.gd")
const PLAYER := preload("res://scripts/entities/dream_player.gd")
const DISPLAY := preload("res://scripts/dream/dream_3d_actor_depth_bridge.gd")
const BANGS := preload("res://scripts/entities/player_side_bangs.gd")
const LATCH := preload("res://sfx/h06/girder_gate.res")
const MECHANICS := preload("res://scripts/audio/mechanical_audio.gd")
const RELAY := preload("res://sfx/action_foley/power_switch_on.res")

const DOCK_START := 8.95
const STOP_SHAKE_SECONDS := .50
const DOCK_LOCK := DOCK_START + .66
const WALK_START := DOCK_START + 1.16
const SPOT_START := DOCK_START + 3.15
const FLOOD_START := DOCK_START + 4.48
const AIM_START := DOCK_START + 5.40
const HOLD_START := DOCK_START + 6.60
const END_TIME := 34.65
const PLAYER_ON_CAR := Vector3(-.63,.020,3.85)

var standalone := true

@onready var carriage: Node3D = $Carriage
@onready var camera: Camera3D = $Camera3D
@onready var crowd: CROWD = $Crowd
@onready var actor: PLAYER = $ActorSource/DreamPlayer
@onready var display: DISPLAY = $PlayerVisual
@onready var bangs: BANGS = actor.head_part.get_node("SideBangs")
@onready var foley: AudioStreamPlayer3D = $Foley
@onready var _settings := get_node("/root/SettingsManager")

var hall := ART.new()
var lift: LIFT
var riders: Array[RIDER] = []
var escape: ESCAPE
var environment: Environment
var elapsed := 0.0
var player_position := Vector3.ZERO
var _deck_steps: AudioStreamPlayer3D
var _optics: Node3D
var _last_walk := Vector3.ZERO
var _entry_speed := LIFT.EXTERIOR_SPEED

func _ready() -> void:
	foley.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	foley.max_distance = 60.0
	foley.panning_strength = 1.22
	if standalone:
		get_window().title = "1-7 · 上层卸载区"
	set_physics_process(standalone)
	set_process_unhandled_key_input(standalone)
	var fittings := FITTINGS.new(KIT.new(null,Transform3D.IDENTITY,true))
	hall.build($Architecture)
	lift = LIFT.new()
	carriage.add_child(lift)
	lift.build_car(fittings,true)
	hall.finish_carriage(lift)
	var deck := LIFT.PLAN.ARENA_DECK
	lift.position = Vector3(-deck.get_center().x,0,-deck.position.y)
	hall.add_carriage_aprons(carriage)
	hall.add_safety_gates(carriage)
	crowd.build()
	escape = ESCAPE.new()
	escape.name = "TaxiRescue"
	add_child(escape)
	escape.build(hall)
	environment = _room_environment()
	camera.environment = environment
	const ATMO := preload("res://scripts/dream/scene_atmosphere_fx.gd")
	ATMO.apply_far_dof(camera, 44.0, 56.0, 0.045)
	# Hydraulic exhaust steam rising directly from the moving carriage's side grate banks.
	var vent_x := deck.size.x * 0.5 - 0.90
	ATMO.add_steam_plume(carriage, &"CarriageVentSteamWest", Vector3(-vent_x, 0.08, deck.size.y * 0.25),
		Vector2(0.85, 3.2), 2.35, 16, Color(0.92, 0.90, 0.85, 0.24), 0.24, 0.72, 0.24, 3401)
	ATMO.add_steam_plume(carriage, &"CarriageVentSteamEast", Vector3(vent_x, 0.08, deck.size.y * 0.75),
		Vector2(0.85, 3.2), 2.35, 16, Color(0.92, 0.90, 0.85, 0.24), 0.22, 0.72, 0.24, 3413)
	var motion_fx := Node3D.new()
	motion_fx.name = "UpperDockMotionFX"
	add_child(motion_fx)
	# Upper transfer hall louvered vent steam & purely lit industrial air dust.
	ATMO.add_steam_plume(motion_fx, &"DockVentSteamWest", Vector3(-17.4, 0.85, -4.2),
		Vector2(1.2, 2.2), 2.6, 14, Color(0.90, 0.92, 0.94, 0.18), 0.22, 0.78, 0.26, 3407)
	ATMO.add_steam_plume(motion_fx, &"DockVentSteamEast", Vector3(17.4, 0.85, -4.2),
		Vector2(1.2, 2.2), 2.6, 14, Color(0.90, 0.92, 0.94, 0.18), 0.20, 0.78, 0.26, 3421)
	ATMO.add_lit_dust_volume(motion_fx, &"UpperDockAirDust", Vector3(0.0, 2.5, 12.0),
		Vector3(30.0, 14.0, 58.0), 80, Color(0.90, 0.92, 0.94), 3433, 1.05, 0.18)
	_optics = ART.OPTICS.install(self, true, false, camera)
	_deck_steps = CONTACTS.steps(self, &"DockSteps", -19.0, 68.0, CONTACTS.STEEL)
	actor.staged_footstep = _deck_contact
	actor.set_attacking_enabled(false)
	actor.set_dash_enabled(false)
	display.character_pixel_shadow_enabled = true
	display.office_linear_lighting = true
	display.configure(actor,$ActorViewport,$ActorViewport/PoseRoot,$ActorSource)
	display.set_world_camera(camera)
	actor.set_meta(&"depth_visual_bridge",weakref(display))
	# The visual proxy keeps the player's bridge setup without registering a
	# second gameplay player or hurtbox in the still-active chapter.
	actor.remove_from_group(&"dream_player")
	actor.get_node("ProjectileHurtbox").remove_from_group(&"damage_hurtboxes")
	_restart()

func receive_rider(rider: RIDER, deck_position: Vector3) -> void:
	# Both cars use the same deck coordinates, in different viewports.
	rider.reparent(lift, false)
	rider.position = deck_position
	riders.append(rider)

func continue_ride(incoming_speed: float, motor_position: float) -> void:
	_entry_speed = incoming_speed
	_apply_cue(0.0)
	lift.update_travel_audio(motor_position)
	set_physics_process(true)

func pose_for_warmup(seconds: float) -> void:
	if is_zero_approx(seconds):
		_restart()
	else:
		elapsed = seconds
		_apply_cue(0.0)
		carriage.reset_physics_interpolation()
		camera.reset_physics_interpolation()
		display._process(0.0)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F5:
		get_viewport().set_input_as_handled()
		_restart()

func _restart() -> void:
	elapsed = 0.0
	lift.stop_travel_audio()
	foley.stop()
	_deck_steps.stop()
	for part: Node3D in [hall.bridge] + hall.gates:
		var slide := part.get_node_or_null("DoorRail") as AudioStreamPlayer3D
		if slide != null:
			slide.stop()
	crowd.reset()
	escape.reset()
	if _optics != null:
		_optics.snap_clear_slots()
	_last_walk = PLAYER_ON_CAR
	actor.walk_run_pose.reset()
	_apply_cue(0.0)
	if standalone:
		lift.update_travel_audio()
	carriage.reset_physics_interpolation()
	camera.reset_physics_interpolation()
	display._process(0.0)

func _physics_process(delta: float) -> void:
	if not standalone and Engine.time_scale > 0.0:
		delta /= Engine.time_scale
	var previous := elapsed
	elapsed += delta
	if previous < DOCK_LOCK - .16 and elapsed >= DOCK_LOCK - .16:
		MECHANICS.cue(hall.bridge, &"DoorRail", MECHANICS.RAIL_OPEN, Vector3.ZERO, -18.0, 48.0, .8)
	if previous<DOCK_LOCK and elapsed>=DOCK_LOCK:
		_play(LATCH,-12.0,.91,hall.bridge)
	if previous < DOCK_LOCK + .14 and elapsed >= DOCK_LOCK + .14:
		for gate in hall.gates:
			MECHANICS.rail(gate, true, Vector3.UP * .7, WALK_START - DOCK_LOCK - .14, -21.5)
	if previous<SPOT_START and elapsed>=SPOT_START:
		_play(RELAY,-13.0,.86,hall.wall_spots[0])
	if previous<FLOOD_START and elapsed>=FLOOD_START:
		_play(RELAY,-10.5,1.10,hall.floods[0])
	_apply_cue(delta)
	if previous < HOLD_START + ESCAPE.CLIMB and elapsed >= HOLD_START + ESCAPE.CLIMB:
		_deck_steps.stop()
	escape.play_crossed(previous-HOLD_START,elapsed-HOLD_START)
	if lift.speed > .01 or lift.travel_audio.playing:
		lift.update_travel_audio(0.0, 6.5 * smoothstep(0.0, 1.4, elapsed))
	if previous < END_TIME and elapsed >= END_TIME:
		completed.emit()

func _apply_cue(delta: float) -> void:
	# Cubic distance with the incoming rail speed as its start tangent and
	# zero speed at the landing. The camera cut has no independent stop.
	var approach := clampf(elapsed / DOCK_START, 0.0, 1.0)
	var remaining := 1.0 - approach
	var run := remaining * remaining * (ART.RISE_RUN * (1.0 + 2.0 * approach) - _entry_speed * approach * DOCK_START)
	lift.speed = remaining * (6.0 * ART.RISE_RUN / DOCK_START * approach + _entry_speed * (1.0 - 3.0 * approach))
	var stop_progress := clampf((elapsed - DOCK_START) / STOP_SHAKE_SECONDS, 0.0, 1.0)
	var shudder := LIFT.shudder_offset(stop_progress, 1.0)
	var ride := Vector3(0,-run*LIFT.GUIDE_GRADE,run)
	carriage.position = ride + Vector3.UP * (.17 * shudder)
	var bridge_extension := smoothstep(DOCK_LOCK-.16,DOCK_LOCK+.31,elapsed)
	hall.bridge.position.z = lerpf(-.99,-.186,bridge_extension)
	var gate_open := smoothstep(DOCK_LOCK+.14,WALK_START,elapsed)
	for index in hall.gates.size():
		hall.gates[index].position.x = (2.0*float(index)-1.0)*(1.30+gate_open*2.67)
	var walk := smoothstep(WALK_START,SPOT_START-.15,elapsed)
	var local_player := PLAYER_ON_CAR.lerp(ART.LOCK_MARK,walk)
	var escape_age := elapsed-HOLD_START
	escape.present(escape_age)
	if escape.boarding:
		local_player = escape.player_mark
	player_position = local_player+carriage.position
	_update_camera(ride, shudder)
	for rider in riders:
		rider.align_to_camera(camera)
	_update_lighting()
	display.shadow_proxy_enabled = not escape.seated
	_present_player(local_player,delta)
	display.visible = not escape.seated or escape.taxi.visible
	escape.present_driver(camera,delta,escape_age)
	crowd.visible = elapsed>=FLOOD_START+.13
	if crowd.visible:
		var threat := escape.taxi.position if escape.taxi.visible else player_position
		crowd.present(delta,camera,threat,elapsed-AIM_START,escape_age-ESCAPE.BREACH,player_position)

func _update_camera(ride: Vector3, shudder: float) -> void:
	var dock := smoothstep(DOCK_START-.96,DOCK_START+.99,elapsed)
	var show_sides := smoothstep(SPOT_START-.85,SPOT_START+.10,elapsed)
	var wide := smoothstep(SPOT_START+.32,HOLD_START,elapsed)
	var eye := (ride+Vector3(6.65,12.1,21.7)).lerp(Vector3(4.5,9.45,12.15),dock)
	var look := (ride+Vector3(-.42,.45,5.2)).lerp(Vector3(-.62,1.25,-4.2),dock)
	eye = eye.lerp(Vector3(1.2,9.45,15.5),show_sides)
	eye = eye.lerp(Vector3(5.15,14.45,20.65),wide)
	look = look.lerp(Vector3(-.15,3.3,-11.30),wide)
	var age := elapsed-HOLD_START
	var door_focus := smoothstep(.9,ESCAPE.BREACH-.3,age)
	eye = eye.lerp(Vector3(2.95,11.08,15.8),door_focus)
	look = look.lerp(Vector3(0,2.81,-15.55),door_focus)
	var pickup := smoothstep(ESCAPE.APPROACH+.43,ESCAPE.PARK+.14,age)
	eye = eye.lerp(Vector3(-7.65,3.75,1.98),pickup)
	look = look.lerp(Vector3(.63,1.07,-4.19),pickup)
	var exit_view := smoothstep(ESCAPE.SEATED,ESCAPE.SEATED+.95,age)
	eye = eye.lerp(Vector3(-3.5,6.7,7.35),exit_view)
	look = look.lerp(Vector3(0,2.3,-16.3),exit_view)
	if age>=ESCAPE.BREACH:
		shudder += LIFT.shudder_offset(clampf((age-ESCAPE.BREACH)/.54,0.0,1.0),1.26)
	var camera_shake := not is_zero_approx(shudder) and bool(_settings.get_setting(&"screen_shake_enabled", true))
	if camera_shake:
		eye.y += .15 * shudder
	camera.look_at_from_position(eye,look)
	if camera_shake:
		camera.rotate_object_local(Vector3.RIGHT, deg_to_rad(.96) * shudder)
	camera.fov = lerpf(lerpf(51.0,47.0,dock)+wide*2.9,44.0,pickup)+7.2*exit_view

func _update_lighting() -> void:
	var dark := smoothstep(DOCK_START-.78,DOCK_START+.10,elapsed)
	var open := smoothstep(FLOOD_START,FLOOD_START+.96,elapsed)
	environment.ambient_light_energy = lerpf(lerpf(.089,.0035,dark),.088,open)
	environment.volumetric_fog_ambient_inject = lerpf(.013,.071,open)
	var guide_on := 1.0-dark
	for lamp in hall.shaft_lights:
		lamp.light_energy = guide_on*4.8
	var beam := smoothstep(SPOT_START,SPOT_START+.17,elapsed)
	for lamp in hall.wall_spots:
		lamp.light_energy = ART.WALL_SPOT_ENERGY * beam * (1.0-.48*open)
	hall.spot_lens.emission_energy_multiplier = beam * 2.65
	for index in hall.floods.size():
		var delay := float(index%3)*.25+float(index/3)*.105
		var gain := smoothstep(FLOOD_START+delay,FLOOD_START+delay+.21,elapsed)
		hall.floods[index].light_energy = (ART.BAY_FLOOD_ENERGY if index%3!=2 else ART.REAR_FLOOD_ENERGY)*gain
	hall.light_panel.emission_energy_multiplier = open*1.78
	hall.monitor.emission_energy_multiplier = open*.9

func _deck_contact() -> void:
	# The pose still strides while the foot lifts into the taxi. Only the sill should sound.
	if elapsed < HOLD_START + ESCAPE.CLIMB:
		CONTACTS.plant(_deck_steps, to_global(player_position))


func _present_player(local: Vector3, delta: float) -> void:
	var feet := Vector2(player_position.x,player_position.z)*DISPLAY.PIXELS_PER_WORLD_CELL
	var relative_step := Vector2(local.x-_last_walk.x,local.z-_last_walk.z)
	var step := Vector2.ZERO if escape.seated else relative_step*DISPLAY.PIXELS_PER_WORLD_CELL/maxf(delta,.001)
	_last_walk = local
	actor.position = feet-actor.body_collision.position
	display.ground_surface_height = player_position.y
	actor.velocity = step
	actor.last_move_direction = Vector2.UP
	var screen := camera.unproject_position(player_position+Vector3.UP*.70)
	var aim_at := escape.player_look if elapsed>=HOLD_START+ESCAPE.BREACH else player_position+Vector3(.1,.70,-2.0)
	var ahead := camera.unproject_position(aim_at)
	actor.set_meta(&"aim_direction_override",screen.direction_to(ahead))
	actor._update_direction_animation(step,delta,step)
	if escape.seated:
		actor._apply_driving_pose()
		actor.body_pivot.position.y += 3.0
	elif elapsed>=HOLD_START+ESCAPE.CLIMB:
		var boarding_time := elapsed-HOLD_START-ESCAPE.CLIMB
		var bend := smoothstep(0.0,.34,boarding_time)
		actor.body_pivot.position.y += bend*6.0
		actor.body_pivot.rotation += bend*.17
	actor._update_player_blink(delta, delta)
	actor._update_visual_feedback()
	bangs.step_actor(delta)

func _play(stream: AudioStream, db: float, pitch: float, part: Node3D) -> void:
	foley.global_position = part.global_position
	foley.max_db = db
	foley.stream = stream
	foley.volume_db = db
	foley.pitch_scale = pitch
	foley.play()

static func _room_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("080c11")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a1afb9")
	preload("res://scripts/dream/surface_reflection_env.gd").apply(env, "industrial")
	preload("res://scripts/dream/scene_atmosphere_fx.gd").enable_ssil(env, 2.0, 0.60, 0.88)
	env.ssr_enabled = true
	env.ssr_max_steps = 40
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = .75
	env.glow_bloom = .079
	env.glow_hdr_threshold = .94
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.ssao_enabled = true
	env.ssao_radius = 1.26
	env.ssao_intensity = 1.54
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = .008
	env.volumetric_fog_albedo = Color("93a6b0")
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_length = 62.0
	env.volumetric_fog_anisotropy = .24
	env.volumetric_fog_temporal_reprojection_amount = .78
	return env
