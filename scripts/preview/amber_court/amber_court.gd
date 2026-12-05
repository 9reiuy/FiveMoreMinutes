extends Node3D

const Kit := preload("res://scripts/preview/amber_court/court_kit.gd")
const Layout := preload("res://scripts/preview/amber_court/court_architecture.gd")
const Dressing := preload("res://scripts/preview/amber_court/court_dressing.gd")
const DreamPlayer := preload("res://scripts/entities/dream_player.gd")
const ActorDisplay := preload("res://scripts/dream/dream_3d_actor_depth_bridge.gd")
const SideBangs := preload("res://scripts/entities/player_side_bangs.gd")
const ENTRY := Vector3(-1.06, 0.04, 6.90)
const WALK_SPEED := 3.65
const OVERVIEW_FOCUS := Vector3(0.02, 1.44, -0.47)
const OVERVIEW_CAMERA := Vector3(7.37, 30.47, 22.17)
const FOLLOW_OFFSET := Vector3(3.21, 10.74, 7.34)

@onready var camera: Camera3D = $Camera
@onready var player: CharacterBody3D = $Player
@onready var actor: DreamPlayer = $ActorSource/DreamPlayer
@onready var display: ActorDisplay = $PlayerVisual
@onready var bangs: SideBangs = actor.head_part.get_node("SideBangs")
var layout: Layout
var following := false


func _ready() -> void:
	get_window().title = "琥珀回廊"
	var kit := Kit.new($Hall)
	layout = Layout.new($Hall, kit)
	layout.build()
	Dressing.new($Hall, kit).build()
	kit.finish_batches()
	$WorldEnvironment.environment = _atmosphere()
	actor.set_attacking_enabled(false)
	actor.set_dash_enabled(false)
	actor.set_meta(&"aim_direction_override", Vector2.UP)
	display.character_pixel_shadow_enabled = true
	display.office_linear_lighting = RenderingServer.get_current_rendering_method() == "forward_plus"
	display.configure(actor, $ActorViewport, $ActorViewport/ActorRenderRoot, $ActorSource)
	display.set_world_camera(camera)
	actor.set_meta(&"depth_visual_bridge", weakref(display))
	player.position = ENTRY
	player.reset_physics_interpolation()
	_update_camera()
	_present_actor(Vector2.ZERO, 0.0)


func _atmosphere() -> Environment:
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color.BLACK
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color("c3b2a5")
	air.ambient_light_energy = 0.17
	air.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	air.glow_enabled = true
	air.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	air.glow_hdr_threshold = 0.86
	air.glow_bloom = 0.06
	air.glow_intensity = 0.59
	air.ssao_enabled = true
	air.ssao_radius = 0.55
	air.ssao_intensity = 1.85
	air.ssao_detail = 0.75
	air.ssao_light_affect = 0.24
	air.volumetric_fog_enabled = true
	air.volumetric_fog_density = 0.00038
	air.volumetric_fog_albedo = Color("a5b0ba")
	air.volumetric_fog_ambient_inject = 0.16
	air.volumetric_fog_anisotropy = 0.28
	air.volumetric_fog_length = 63.0
	air.volumetric_fog_sky_affect = 0.0
	return air


func _physics_process(delta: float) -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var right := camera.global_basis.x
	right.y = 0
	right = right.normalized()
	var down := right.cross(Vector3.UP)
	var heading := right * input.x + down * input.y
	var start := player.position
	player.velocity.x = heading.x * WALK_SPEED
	player.velocity.z = heading.z * WALK_SPEED
	player.velocity.y = -0.60 if player.is_on_floor() else player.velocity.y - 17.5 * delta
	player.move_and_slide()
	if player.position.y < -1.60:
		player.position = ENTRY
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
		start = ENTRY
	var motion := player.position - start
	_update_camera(delta)
	_present_actor(Vector2(motion.x, motion.z) * ActorDisplay.PIXELS_PER_WORLD_CELL / delta, delta)


func _present_actor(displacement: Vector2, delta: float) -> void:
	var map_position := Vector2(player.position.x, player.position.z) * ActorDisplay.PIXELS_PER_WORLD_CELL
	actor.position = map_position - actor.body_collision.position
	display.ground_surface_height = player.position.y + 0.014
	actor.velocity = displacement
	if displacement.length_squared() > 0.04:
		actor.last_move_direction = displacement.normalized()
		actor.set_meta(&"aim_direction_override", displacement.normalized())
	actor._update_direction_animation(displacement, delta, displacement)
	actor._update_player_blink(delta)
	actor._update_visual_feedback()
	bangs.step_actor(delta)


func _update_camera(delta := 0.0) -> void:
	var under := following and player.position.y < 1.5
	layout.upper_rear.visible = not (under and player.position.z < Layout.GALLERY_EDGE + 0.15)
	layout.upper_west.visible = not (under and player.position.x < -9.56 and player.position.z < -1.22)
	layout.upper_east.visible = not (under and player.position.x > 9.89 and player.position.z < -2.0)
	if following:
		var focus := player.position + Vector3.UP * 0.80
		var desired := focus + FOLLOW_OFFSET
		camera.position = camera.position.lerp(desired, 1.0 - exp(-delta * 8.0)) if delta > 0 else desired
		camera.look_at(focus, Vector3.UP)
	else:
		camera.position = OVERVIEW_CAMERA
		camera.look_at(OVERVIEW_FOCUS, Vector3.UP)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_TAB:
			following = not following
			_update_camera()
		KEY_F5:
			get_tree().reload_current_scene()
		KEY_ESCAPE:
			get_tree().quit()
