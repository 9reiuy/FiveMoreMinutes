extends Node3D

signal story_completed
signal taxi_boarding_started

const Set := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const Harbor := preload("res://scripts/preview/prologue_harbor_city.gd")
const Terrace := preload("res://scripts/preview/rooftop_diner/terrace.gd")
const Block := preload("res://scripts/preview/rooftop_diner/diner_block.gd")
const Saloon := preload("res://scripts/preview/rooftop_diner/saloon.gd")
const CONTACTS := preload("res://scripts/audio/contact_audio.gd")
const DreamPlayer := preload("res://scripts/entities/dream_player.gd")
const ActorDisplay := preload("res://scripts/dream/dream_3d_actor_depth_bridge.gd")
const SideBangs := preload("res://scripts/entities/player_side_bangs.gd")
const FloorReflection := preload("res://scripts/preview/rooftop_diner/diner_floor_reflection.gd")
const DepartureTaxi := preload("res://scripts/preview/rooftop_diner/diner_departure_taxi.gd")
const TaxiDeparture := preload("res://scripts/preview/rooftop_diner/diner_taxi_departure.gd")
const InteractionKeyHint := preload("res://scripts/ui/interaction_key_hint.gd")
const TERRACE_FOCUS := preload("res://resources/preview/rooftop_diner/terrace_focus.tres")
const EXTERIOR_CUT := preload("res://shaders/preview/rooftop_diner_top_black.gdshader")
const OUTDOOR_AMBIENT := Color("89949e")
const INDOOR_AMBIENT := Color("c3b2a5")

@export var story_mode := false

@onready var terrace: Node3D = $Terrace
@onready var saloon: Node3D = $Saloon
@onready var player: CharacterBody3D = $Player
@onready var _base_margin := player.safe_margin
@onready var camera_rig: Node3D = $CameraRig
@onready var camera: Camera3D = $CameraRig/Camera
@onready var actor: DreamPlayer = $ActorSource/DreamPlayer
@onready var display: ActorDisplay = $PlayerDepthVisual3D
@onready var _listener: AudioListener3D = $Player/Ears
@onready var _room_tone: AudioStreamPlayer3D = $RoomTone
@onready var _rooftop_traffic: AudioStreamPlayer3D = $RooftopTraffic
var hair_springs: Array[SideBangs] = []
var inside := false
var view_environment: Environment
var focus_profile: CameraAttributesPractical
var roof: Node3D
var roof_parts: Array[GeometryInstance3D] = []
var roof_reveal := 0.0
var indoor_grade := 0.0
var exterior_cut := 0.0
var top_black: MeshInstance3D
var top_black_finish: ShaderMaterial
var front_lights: Array[Light3D] = []
var front_light_energies: Array[float] = []
var fan: Node3D
var arrival_cursor := Vector2.ZERO
var facing_entry_direction := false
var harbor := Harbor.new()
var city_time := 0.0
var overlook_view := 0.0
var floor_reflection: FloorReflection
var _taxi_access := Rect2()
var _boarding_hint: InteractionKeyHint
var _boarding_objective: Label
var _boarding_started := false
var _room_steps: AudioStreamPlayer3D
var _departure: TaxiDeparture
var _audio_indoor_mix := 0.0
var story_focus_offset := Vector3.ZERO
var story_fov_override := -1.0

func _ready() -> void:
	get_window().title = "0-7 · " + Terrace.DINER_NAME
	global_transform = Harbor.diner_placement()
	harbor.name = "HarborCity"
	harbor.top_level = true
	add_child(harbor)
	harbor.global_transform = Transform3D.IDENTITY
	view_environment = harbor.build(true)
	harbor.present(-global_position.z,0.0)
	camera.far = Harbor.City.DISTRICT_VIEW_DISTANCE
	var palette := Set.finishes()
	roof = Terrace.build(terrace,Set.exterior_finishes(palette))
	for part in roof.find_children("*","GeometryInstance3D",true,false):
		roof_parts.append(part as GeometryInstance3D)
	for node in terrace.find_children("Storefront*Light","Light3D",false,false):
		var light := node as Light3D
		front_lights.append(light)
		front_light_energies.append(light.light_energy)
	saloon.position = Block.DINING_ORIGIN
	fan = Saloon.build(saloon,palette)
	var manager := saloon.get_node("BarArea/BarManager") as Saloon.Manager
	manager.listener_feet = player
	camera.environment = view_environment
	Set.OPTICS.install(self, true, false, camera)
	focus_profile = TERRACE_FOCUS.duplicate() as CameraAttributesPractical
	focus_profile.dof_blur_far_distance = 35.0
	focus_profile.dof_blur_far_transition = 52.0
	camera.attributes = focus_profile
	_make_top_black()
	_room_steps = CONTACTS.steps(self, &"DinerSteps", -18.0, 28.0)
	actor.staged_footstep = _diner_step
	actor.set_attacking_enabled(false)
	actor.set_dash_enabled(false)
	actor.equip_weapon("", actor.runtime_config)
	if actor.expression_effect != null:
		actor.expression_effect.process_mode = Node.PROCESS_MODE_PAUSABLE
	for strand in actor.head_part.get_children():
		if strand is SideBangs:
			hair_springs.append(strand)
	actor.set_meta(&"aim_direction_override",Vector2.DOWN)
	display.character_pixel_shadow_enabled = true
	display.office_linear_lighting = RenderingServer.get_current_rendering_method()=="forward_plus"
	display.configure(actor,$ActorDepthViewport,$ActorDepthViewport/ActorDepthRenderRoot,$ActorSource)
	display.set_world_camera(camera)
	actor.set_meta(&"depth_visual_bridge",weakref(display))
	floor_reflection = FloorReflection.new()
	floor_reflection.name = "DinerFloorReflection"
	add_child(floor_reflection)
	floor_reflection.configure(camera, saloon, display.shadow_proxy)
	_place_at(Terrace.SPAWN)
	if story_mode:
		_setup_story_boarding()
		_story_cutscene = preload("res://scripts/preview/rooftop_diner/diner_story_cutscene.gd").new()
		_story_cutscene.name = "DinerStoryCutscene"
		add_child(_story_cutscene)
		_story_cutscene.setup(self)
	_start_spatial_ambience()


func _start_spatial_ambience() -> void:
	_room_tone.global_position = fan.global_position
	# Place the distant traffic on the air lane below the diner side of the harbor.
	var street_distance := -global_position.z
	var lane: Vector3 = Harbor.Fleet.DISTRICT_STREAMS[0]
	_rooftop_traffic.global_position = Vector3(Harbor.Route.axis(street_distance) + lane.x, lane.y, -street_distance)
	get_viewport().audio_listener_enable_3d = true
	_listener.global_basis = Basis(Vector3.UP, camera.global_rotation.y)
	_listener.make_current()
	_audio_indoor_mix = indoor_grade
	_apply_acoustic_mix()
	_room_tone.play()
	_rooftop_traffic.play()


var _story_cutscene: Node


func _is_story_cutscene_blocking() -> bool:
	return is_instance_valid(_story_cutscene) and _story_cutscene.is_blocking_controls()


func get_story_cutscene() -> Node:
	return _story_cutscene

func _setup_story_boarding() -> void:
	var taxi := terrace.get_node("HoverParking/ParkedTaxi") as DepartureTaxi
	var bounds := taxi.transform * taxi.hull_bounds
	_taxi_access = Rect2(Vector2(bounds.position.x, bounds.position.z),
		Vector2(bounds.size.x, bounds.size.z)).grow(0.85)
	var layer := CanvasLayer.new()
	layer.name = "StoryBoardingHUD"
	layer.layer = 5
	add_child(layer)
	_boarding_objective = Label.new()
	_boarding_objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boarding_objective.add_theme_font_size_override(&"font_size", 13)
	_boarding_objective.add_theme_color_override(&"font_shadow_color", Color("101416"))
	_boarding_objective.add_theme_constant_override(&"shadow_offset_y", 1)
	layer.add_child(_boarding_objective)
	_boarding_objective.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_boarding_objective.offset_left = 17.0
	_boarding_objective.offset_top = -29.0
	_boarding_hint = InteractionKeyHint.new()
	layer.add_child(_boarding_hint)
	_update_boarding_hint()

func set_floor_reflection_enabled(value: bool) -> void:
	floor_reflection.set_enabled(value)

func _process(delta: float) -> void:
	_listener.global_basis = Basis(Vector3.UP, camera.global_rotation.y)
	var acoustic_mix := move_toward(_audio_indoor_mix, indoor_grade, 3.0 * delta)
	if not is_equal_approx(acoustic_mix, _audio_indoor_mix):
		_audio_indoor_mix = acoustic_mix
		_apply_acoustic_mix()
	if harbor.visible:
		city_time += delta
		harbor.present(-global_position.z,city_time)


func _apply_acoustic_mix() -> void:
	_room_tone.volume_db = -26.5 + linear_to_db(maxf(0.0021, sqrt(_audio_indoor_mix)))
	_room_tone.max_db = _room_tone.volume_db
	_rooftop_traffic.volume_db = -25.0 + linear_to_db(sqrt(lerpf(1.0, 0.010, _audio_indoor_mix)))
	_rooftop_traffic.max_db = _rooftop_traffic.volume_db
	_rooftop_traffic.attenuation_filter_cutoff_hz = lerpf(4700.0, 1600.0, _audio_indoor_mix)


func _physics_process(delta: float) -> void:
	fan.rotate_y(delta*0.72)
	if _boarding_started:
		if _departure.advance(delta):
			story_completed.emit()
		return
	var input := Input.get_vector(&"move_left",&"move_right",&"move_up",&"move_down")
	var right := camera.global_basis.x
	right.y = 0
	right = right.normalized()
	var down := right.cross(Vector3.UP)
	var heading := right*input.x+down*input.y
	var pixels_per_unit := ActorDisplay.PIXELS_PER_WORLD_CELL
	var walking := Input.is_action_pressed(&"walk_modifier") or Input.is_action_pressed(&"block")
	var speed := actor.movement_speed * (DreamPlayer.WALK_RUN.WALK_SPEED_RATIO if walking else 1.0)
	var desired_velocity := Vector2.ZERO
	if input.length_squared() > 0.0001:
		desired_velocity = Vector2(heading.x, heading.z).normalized() * speed
	var current_velocity := Vector2(player.velocity.x, player.velocity.z) * pixels_per_unit
	var next_velocity := actor.approach_ground_velocity(current_velocity, desired_velocity, delta)
	if desired_velocity == Vector2.ZERO and next_velocity.length_squared() < 1.0:
		next_velocity = Vector2.ZERO
	var previous := player.position
	player.velocity.x = next_velocity.x / pixels_per_unit
	player.velocity.z = next_velocity.y / pixels_per_unit
	player.velocity.y = -1.0 if player.is_on_floor() else player.velocity.y-18.0*delta
	# At slow walking speed the capsule can otherwise stick on the planter's corner.
	player.safe_margin = 0.004 if walking else _base_margin
	player.move_and_slide()
	var motion := player.position-previous
	var world_motion := global_basis * motion
	var measured_velocity := Vector2(world_motion.x, world_motion.z) * pixels_per_unit / delta
	var ground_velocity := actor.resolve_ground_velocity(measured_velocity, desired_velocity, actor.movement_speed)
	player.velocity.x = ground_velocity.x / pixels_per_unit
	player.velocity.z = ground_velocity.y / pixels_per_unit
	_update_entry_view()
	_position_camera(delta)
	_present_actor(Vector2(motion.x,motion.z)*pixels_per_unit/delta,delta,Vector2.ZERO,walking)
	if story_mode:
		_update_boarding_hint()

func _diner_step() -> void:
	if not _boarding_started:
		CONTACTS.plant(_room_steps, player.global_position)


func _present_actor(map_velocity: Vector2, delta: float, screen_facing := Vector2.ZERO, manual_walk := false) -> void:
	# The 3D capsule owns navigation. Drive the original player pose with displacement after collision.
	actor.position = Vector2(player.position.x,player.position.z)*ActorDisplay.PIXELS_PER_WORLD_CELL-actor.body_collision.position
	display.ground_surface_height = player.position.y
	actor.velocity = map_velocity
	if map_velocity.length_squared()>0.01:
		actor.last_move_direction = map_velocity.normalized()
	if screen_facing.length_squared() > 0.0001:
		actor.set_meta(&"aim_direction_override", screen_facing.normalized())
	elif _is_story_cutscene_blocking():
		facing_entry_direction = true
		actor.set_meta(&"aim_direction_override", Vector2.DOWN)
	else:
		var cursor := actor.get_presentation_pointer_position()
		var chest := camera.unproject_position(player.global_position+Vector3.UP*0.72)
		if facing_entry_direction and (cursor.distance_squared_to(arrival_cursor)>4.0 or map_velocity.length_squared()>0.01):
			facing_entry_direction = false
		if not facing_entry_direction and get_viewport().get_visible_rect().has_point(cursor) and cursor.distance_squared_to(chest)>4.0:
			actor.set_meta(&"aim_direction_override",chest.direction_to(cursor))
	actor._update_direction_animation(map_velocity,delta,map_velocity,manual_walk)
	actor._update_player_blink(delta,delta)
	actor._update_visual_feedback()
	for strand in hair_springs:
		strand.step_actor(delta)

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_F5:
		get_viewport().set_input_as_handled()
		if story_mode:
			if not _boarding_started:
				_place_at(Terrace.SPAWN)
				_update_boarding_hint()
		else:
			get_tree().reload_current_scene()
	elif story_mode and not _is_story_cutscene_blocking() and event.is_action_pressed(&"pickup_weapon") and _can_board_taxi():
		get_viewport().set_input_as_handled()
		_boarding_started = true
		taxi_boarding_started.emit()
		player.velocity = Vector3.ZERO
		_boarding_hint.hide()
		_boarding_objective.hide()
		_departure = TaxiDeparture.new()
		_departure.begin(self, terrace.get_node("HoverParking/ParkedTaxi") as DepartureTaxi)

func _can_board_taxi() -> bool:
	return not _boarding_started and player.is_on_floor() and absf(player.position.y) < 0.20 \
		and _taxi_access.has_point(Vector2(player.position.x, player.position.z))

func _update_boarding_hint() -> void:
	if _can_board_taxi():
		_boarding_objective.text = "搭乘出租车"
		_boarding_hint.present_above(display.get_player_head_hud_position())
	else:
		_boarding_objective.text = "前往右侧泊位"
		_boarding_hint.hide()

func _place_at(at: Vector3, facing := Vector2.DOWN) -> void:
	player.position = at+Vector3.UP*0.025
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	actor.walk_run_pose.reset()
	actor.last_move_direction = facing
	actor.set_meta(&"aim_direction_override",facing)
	facing_entry_direction = true
	arrival_cursor = actor.get_presentation_pointer_position()
	_update_entry_view()
	_position_camera()
	camera_rig.reset_physics_interpolation()
	camera.reset_physics_interpolation()
	_present_actor(Vector2.ZERO,0.0)
	display._process(0.0)

func _make_top_black() -> void:
	top_black_finish = ShaderMaterial.new()
	top_black_finish.shader = EXTERIOR_CUT
	top_black_finish.render_priority = 127
	var origin := Block.DINING_ORIGIN
	top_black_finish.set_shader_parameter("room_bounds",_world_bounds(Vector4(
		origin.x+Saloon.WEST_WALL_X-0.18,origin.z-5.57,
		origin.x+Saloon.EAST_WALL_X+0.20,Block.FRONT_Z+0.13)))
	var half_door := Saloon.HALF_OPENING+0.17
	top_black_finish.set_shader_parameter("doorway_bounds",_world_bounds(Vector4(
		Terrace.DOOR.x-half_door,Block.FRONT_Z-0.13,
		Terrace.DOOR.x+half_door,Block.FRONT_Z+0.95)))
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0,2.0)
	top_black = MeshInstance3D.new()
	top_black.name = "ExteriorTopBlack"
	top_black.mesh = quad
	top_black.material_override = top_black_finish
	top_black.position.z = -1.0
	top_black.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_black.visible = false
	camera.add_child(top_black)

func _world_bounds(rect: Vector4) -> Vector4:
	var a := to_global(Vector3(rect.x,0,rect.y))
	var b := to_global(Vector3(rect.z,0,rect.w))
	return Vector4(minf(a.x,b.x),minf(a.z,b.z),maxf(a.x,b.x),maxf(a.z,b.z))

func _update_entry_view() -> void:
	var at := player.position
	inside = Block.FOOTPRINT.has_point(Vector2(at.x,at.z)) and at.z<Block.DINING_THRESHOLD.z
	var lot := Block.FOOTPRINT
	var frontage := smoothstep(lot.position.x-0.24,lot.position.x+0.10,at.x)
	frontage *= 1.0-smoothstep(lot.end.x-0.10,lot.end.x+0.24,at.x)
	var near_door := 1.0-smoothstep(Terrace.DOOR_HALF_WIDTH,2.15,absf(at.x-Terrace.DOOR.x))
	var behind_facade := 1.0-smoothstep(Block.FRONT_Z-0.40,Block.FRONT_Z+0.06,at.z)
	var entry_view := frontage*lerpf(near_door,1.0,behind_facade)
	var reveal := entry_view*(1.0-smoothstep(Block.FRONT_Z-0.46,Block.FRONT_Z+0.21,at.z))
	if not is_equal_approx(roof_reveal,reveal):
		roof_reveal = reveal
		roof.visible = reveal<0.999
		for part in roof_parts:
			part.transparency = reveal
	_update_exterior_cut(frontage*(1.0-smoothstep(Block.FRONT_Z-1.08,Block.FRONT_Z-0.08,at.z)))
	var grade := entry_view*(1.0-smoothstep(Block.FRONT_Z-1.60,Block.FRONT_Z+0.10,at.z))
	if is_equal_approx(grade,indoor_grade):
		return
	indoor_grade = grade
	floor_reflection.set_room_visibility(grade)
	view_environment.ambient_light_color = OUTDOOR_AMBIENT.lerp(INDOOR_AMBIENT,grade)
	view_environment.ambient_light_energy = lerpf(0.14,0.17,grade)
	view_environment.ssao_radius = lerpf(0.85,0.55,grade)
	view_environment.ssao_intensity = lerpf(1.5,1.85,grade)
	view_environment.ssao_detail = lerpf(0.5,0.75,grade)
	view_environment.ssao_light_affect = 0.24*grade
	view_environment.glow_intensity = lerpf(1.04,0.59,grade)
	view_environment.glow_bloom = lerpf(0.10,0.06,grade)
	view_environment.fog_light_energy = lerpf(0.24,0.07,grade)
	view_environment.volumetric_fog_density = lerpf(0.0025,0.00038,grade)

func _update_exterior_cut(amount: float) -> void:
	if is_equal_approx(exterior_cut,amount):
		return
	exterior_cut = amount
	var enclosed := amount>=0.999
	terrace.visible = not enclosed
	harbor.visible = not enclosed
	top_black.visible = amount>0.0 and not enclosed
	top_black_finish.set_shader_parameter("amount",amount)
	view_environment.background_color = Color("11151e").lerp(Color.BLACK,amount)
	view_environment.fog_sky_affect = 1.0-amount
	view_environment.volumetric_fog_sky_affect = 1.0-amount
	for i in front_lights.size():
		front_lights[i].light_energy = front_light_energies[i]*(1.0-amount)

func _position_camera(delta := 0.0) -> void:
	# Keep the storage level's pitch and turn toward the canyon at the observation rail.
	var focus := Vector3(player.position.x,0.0,player.position.z)
	var local := focus-saloon.position
	var framed := saloon.position+Vector3(clampf(local.x,-0.85,0.85),0,clampf(local.z,-0.90,1.25))
	var room_framing := 1.0-smoothstep(Block.DINING_THRESHOLD.z-3.0,Block.DINING_THRESHOLD.z+0.14,focus.z)
	var overlook := smoothstep(1.4,5.10,player.position.x)
	var open_edge := (1.0-room_framing)*smoothstep(2.7,4.75,player.position.x)*smoothstep(1.0,3.84,player.position.z)
	var turn := 1.0-exp(-2.2*delta) if delta>0.0 else 1.0
	overlook_view = lerpf(overlook_view,open_edge,turn)
	var lead := Vector3(1.95+overlook*1.70,0,1.65+overlook*.92)
	lead = lead.lerp(Vector3(.98,0,3.12),overlook_view)
	focus = (focus+lead).lerp(framed,room_framing)+story_focus_offset
	camera_rig.position = camera_rig.position.lerp(focus,1.0-exp(-10.0*delta)) if delta>0.0 else focus
	var yaw := deg_to_rad(lerpf(-19.5,-118.0,overlook_view))*(1.0-room_framing)
	camera.position = Basis(Vector3.UP,yaw)*Vector3(0,19.5,11.25)
	camera.rotation.y = yaw
	camera.fov = story_fov_override if story_fov_override > 0.0 else lerpf(42.0+3.0*overlook_view,35.0,room_framing)
	focus_profile.dof_blur_amount = lerpf(.035,.017,overlook_view)*(1.0-indoor_grade)
