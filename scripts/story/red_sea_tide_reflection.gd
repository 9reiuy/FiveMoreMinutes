extends SubViewport
## Mirrored view of the actual harbor, including the gallery signs, wreck and sky.
const TIDE_LAYER := 1 << 4
var mirror := Camera3D.new()
var interval := 0.0
var previous := Transform3D.IDENTITY
var previous_flash := false
var target_material: ShaderMaterial

func configure(world: World3D, tide: MeshInstance3D, source: Camera3D, environment: Environment, camera_only_layers := 0) -> void:
	world_3d = world
	tide.layers = TIDE_LAYER
	target_material = tide.material_override
	msaa_3d = Viewport.MSAA_DISABLED
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	mirror.cull_mask = source.cull_mask & ~(TIDE_LAYER | camera_only_layers)
	# The half-size reflection needs the same atmosphere. The fine fog voxels
	# and lens glow belong to the main camera and are not integrated twice.
	var reflected_air := environment.duplicate() as Environment
	reflected_air.volumetric_fog_enabled = false
	reflected_air.glow_enabled = false
	# Keep reflected pass linear so the main camera's ACES Filmic tonemaps reflections once cleanly.
	reflected_air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	reflected_air.tonemap_exposure = 1.12
	reflected_air.adjustment_enabled = false
	mirror.environment = reflected_air
	add_child(mirror)
	mirror.current = true
	target_material.set_shader_parameter("reflected_harbor", get_texture())
	update_view(source,0.0,false)
	RenderingServer.frame_post_draw.connect(_enable_reflection, CONNECT_ONE_SHOT)

func _enable_reflection() -> void:
	if is_instance_valid(target_material):
		target_material.set_shader_parameter("planar_reflection", true)

func update_view(source: Camera3D, delta: float, lamp_on: bool) -> void:
	var wanted := Vector2i(source.get_viewport().get_visible_rect().size * 0.5).max(Vector2i(2,2))
	var resized_view := wanted != size
	if resized_view: size = wanted
	interval -= delta
	if not resized_view and interval > 0.0 and previous.is_equal_approx(source.global_transform) and previous_flash == lamp_on:
		return
	interval = 0.12
	previous = source.global_transform
	previous_flash = lamp_on
	mirror.fov = source.fov
	mirror.near = source.near
	mirror.far = source.far
	var position_above := source.global_position
	var direction := -source.global_basis.z
	var position_below := Vector3(position_above.x, -position_above.y, position_above.z)
	direction.y = -direction.y
	mirror.look_at_from_position(position_below, position_below + direction, Vector3.UP)
	render_target_update_mode = SubViewport.UPDATE_ONCE

func _exit_tree() -> void:
	if is_instance_valid(target_material):
		target_material.set_shader_parameter("planar_reflection",false)
		target_material.set_shader_parameter("reflected_harbor",null)
