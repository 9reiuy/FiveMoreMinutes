extends Node
## One mirrored view of the dining room, sampled only by the checker tiles.
const RENDER_LAYERS := preload("res://scripts/dream/render_layer_mask.gd")
const CAPTURE_LAYER := 1 << 18
const REFLECTION_STRENGTH := 0.54
const CAPTURE_SCALE := 0.60

var capture_viewport: SubViewport
var capture_camera: Camera3D
var render_count := 0

var _main_camera: Camera3D
var _floor: ShaderMaterial
var _plane_height := 0.0
var _main_layers := 0
var _room_visibility := 0.0
var _active_strength := 0.0
var _enabled := true
var _player_capture_enabled := true
var _player_source: Sprite3D
var _sprites: Dictionary[Sprite3D, Sprite3D] = {}


func configure(main: Camera3D, saloon: Node3D, player_pose: Sprite3D) -> void:
	_main_camera = main
	_player_source = player_pose
	_plane_height = saloon.global_position.y
	var tiles := saloon.get_node(^"Checker") as GeometryInstance3D
	var floor_base := saloon.get_node(^"FloorBase") as GeometryInstance3D
	_floor = tiles.material_override as ShaderMaterial
	_main_layers = main.cull_mask
	main.cull_mask &= ~CAPTURE_LAYER

	capture_viewport = SubViewport.new()
	capture_viewport.name = "MirrorViewport"
	capture_viewport.world_3d = main.get_world_3d()
	capture_viewport.transparent_bg = true
	capture_viewport.positional_shadow_atlas_size = 0
	capture_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(capture_viewport)
	capture_camera = Camera3D.new()
	capture_camera.name = "MirrorCamera"
	capture_camera.cull_mask = CAPTURE_LAYER
	capture_camera.environment = _make_environment(main.environment)
	capture_viewport.add_child(capture_camera)
	capture_camera.make_current()

	# Keep the opaque base, receiver and camera-only effects out of the mirror.
	for part: GeometryInstance3D in saloon.find_children("*", "GeometryInstance3D", true, false):
		if part == tiles or part == floor_base or (part.layers & RENDER_LAYERS.MAIN_CAMERA_OPTICS) != 0:
			continue
		if part is Sprite3D:
			if part.has_meta(&"character_pixel_shadow_caster"):
				_add_sprite(part)
		elif part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			RENDER_LAYERS.apply(part, part.layers | CAPTURE_LAYER)
	for light: Light3D in saloon.find_children("*", "Light3D", true, false):
		RENDER_LAYERS.apply(light, light.layers | CAPTURE_LAYER)
	_add_sprite(player_pose)
	_floor.set_shader_parameter(&"sample_reflection_texture", capture_viewport.get_texture())
	_floor.set_shader_parameter(&"sample_reflection_blur", 0.82)
	RenderingServer.frame_pre_draw.connect(_render_reflection)


func _make_environment(source: Environment) -> Environment:
	var environment := source.duplicate() as Environment
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.tonemap_exposure = 1.0
	environment.adjustment_enabled = false
	environment.ssr_enabled = false
	environment.ssao_enabled = false
	environment.ssil_enabled = false
	environment.glow_enabled = false
	environment.fog_enabled = false
	environment.volumetric_fog_enabled = false
	return environment


func _add_sprite(source: Sprite3D) -> void:
	# Reuse the upright pose and live alpha that already drive the pixel shadow.
	var reflection := source.duplicate(0) as Sprite3D
	reflection.name = "PlayerReflection" if source == _player_source else "NpcReflection"
	reflection.layers = CAPTURE_LAYER
	reflection.shaded = true
	reflection.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reflection.hide()
	add_child(reflection, true)
	_sprites[source] = reflection


func set_enabled(value: bool) -> void:
	_enabled = value


func set_room_visibility(value: float) -> void:
	_room_visibility = value


func set_player_capture_enabled(value: bool) -> void:
	_player_capture_enabled = value


func _render_reflection() -> void:
	var strength := REFLECTION_STRENGTH * _room_visibility if _enabled else 0.0
	if strength != _active_strength:
		_active_strength = strength
		_floor.set_shader_parameter(&"sample_reflection_strength", strength)
	if strength <= 0.0:
		return
	var wanted := Vector2i(_main_camera.get_viewport().get_visible_rect().size * CAPTURE_SCALE).max(Vector2i(2, 2))
	if capture_viewport.size != wanted:
		capture_viewport.size = wanted
		_floor.set_shader_parameter(&"sample_reflection_size", Vector2(wanted))

	var source := _main_camera.get_camera_transform()
	var eye := source.origin
	eye.y = 2.0 * _plane_height - eye.y
	var forward := -source.basis.z
	forward.y = -forward.y
	var up := source.basis.y
	up.y = -up.y
	capture_camera.global_transform = Transform3D(Basis.looking_at(forward, up), eye)
	capture_camera.keep_aspect = _main_camera.keep_aspect
	capture_camera.fov = _main_camera.fov
	capture_camera.near = _main_camera.near
	capture_camera.far = 55.0
	capture_camera.force_update_transform()
	var environment := capture_camera.environment
	environment.ambient_light_color = _main_camera.environment.ambient_light_color
	environment.ambient_light_energy = _main_camera.environment.ambient_light_energy

	for sprite: Sprite3D in _sprites:
		var reflection: Sprite3D = _sprites[sprite]
		reflection.visible = sprite.is_visible_in_tree() and (sprite != _player_source or _player_capture_enabled)
		if reflection.visible:
			reflection.global_transform = sprite.global_transform
			if reflection.texture != sprite.texture:
				reflection.texture = sprite.texture
			reflection.flip_h = sprite.flip_h
	_floor.set_shader_parameter(&"sample_reflection_view", capture_camera.global_transform.affine_inverse())
	_floor.set_shader_parameter(&"sample_reflection_projection", capture_camera.get_camera_projection())
	capture_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	render_count += 1


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_render_reflection):
		RenderingServer.frame_pre_draw.disconnect(_render_reflection)
	if is_instance_valid(_main_camera):
		_main_camera.cull_mask = _main_layers
	if is_instance_valid(_floor):
		_floor.set_shader_parameter(&"sample_reflection_strength", 0.0)
		_floor.set_shader_parameter(&"sample_reflection_texture", null)
