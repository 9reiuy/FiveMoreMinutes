extends StaticBody3D
## The calibration room's original glass is the target. The HUD only hints at a
## shot which can reach that glass from the player's real muzzle.

signal shattered
signal shatter_presented

const IMPACT := preload("res://scripts/dream/firearm_impact_visual_3d.gd")
const MEMORY_FRAME: Texture2D = preload("res://art/story/tutorial/operating_room_memory.res")
const GLASS_LAYER := 1 << 27
const SHOT_MASK := 1 | 4 | 8 | 16
const MEMORY_PERIOD := 3.5

var broken := false
var aim_active := false
var _armed := false
var _second_run := false
var _world: Node3D
var _station: Node3D
var _glass: MeshInstance3D
var _clock := 0.0
var _jitter_frames := 0
var _memory_frames := 0
var _break_frames := 0
var _whine: AudioStreamPlayer3D
var _ping: AudioStreamPlayer3D
var _pick := PhysicsRayQueryParameters3D.new()
var _path := PhysicsRayQueryParameters2D.new()


func configure(world: Node3D, station: Node3D) -> void:
	_world = world
	_station = station
	_glass = station.screen_mesh
	name = "TutorialMonitorTarget"
	collision_layer = GLASS_LAYER
	collision_mask = 0
	var collision := CollisionShape3D.new()
	collision.shape = _glass.mesh.create_trimesh_shape()
	add_child(collision)
	_glass.add_child(self)
	_pick.collision_mask = GLASS_LAYER | 1
	_path.collision_mask = SHOT_MASK
	_path.collide_with_areas = true
	_path.hit_from_inside = true
	_ping = _voice("GlassPing", false, -15.0)
	_whine = _voice("TubeWhine", true, -27.0)
	set_process(false)


func _voice(voice_name: String, sustained: bool, level: float) -> AudioStreamPlayer3D:
	# A short, inharmonic glass ping and the quiet horizontal oscillator of a CRT.
	var voice := AudioStreamPlayer3D.new()
	voice.name = voice_name
	voice.bus = &"SFX"
	voice.volume_db = level
	voice.max_db = level
	voice.max_distance = 21.0
	voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	voice.panning_strength = 1.15
	var wav := AudioStreamWAV.new()
	wav.mix_rate = 24000
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	var samples := 6000 if sustained else 3648
	var bytes := PackedByteArray()
	bytes.resize(samples * 2)
	for i in samples:
		var t := float(i) / wav.mix_rate
		var level_at_t: float
		if sustained:
			level_at_t = (0.46 + 0.12 * sin(TAU * 52.0 * t)) * sin(TAU * 2492.0 * t) + 0.09 * sin(TAU * 4984.0 * t)
		else:
			level_at_t = (0.59 * sin(TAU * 1816.0 * t) + 0.31 * sin(TAU * 3038.0 * t)) * exp(-40.0 * t)
		bytes.encode_s16(i * 2, roundi(level_at_t * 25000.0))
	wav.data = bytes
	if sustained:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples
	voice.stream = wav
	add_child(voice)
	return voice


func arm(second_run: bool) -> void:
	if _armed and _second_run == second_run:
		return
	disarm()
	_armed = true
	_second_run = second_run
	_clock = 0.0
	set_process(second_run)


func disarm() -> void:
	_armed = false
	set_process(false)
	_set_aim_hint(false)
	if _memory_frames > 0:
		_set_memory(false)
	_memory_frames = 0


func _process(delta: float) -> void:
	if not _world.player.is_inside_tree() or _world.player.dead or not _station.screen_active or not _glass.is_visible_in_tree():
		_set_aim_hint(false)
		return
	_clock += delta / maxf(Engine.time_scale, 0.001)
	if _clock >= MEMORY_PERIOD:
		_clock = fmod(_clock, MEMORY_PERIOD)
		_set_memory(true)
		_memory_frames = 2
		_count_rendered_frames()
	var point := _camera_contact()
	_set_aim_hint(_world.player.selected_weapon_id == "basic" and point.is_finite()
			and _clear_shot(_world.player.get_projectile_origin(), point))


func _camera_contact() -> Vector3:
	var camera: Camera3D = _world.camera_3d
	var pointer: Vector2 = _world.player.get_presentation_pointer_position()
	_pick.from = camera.project_ray_origin(pointer)
	_pick.to = _pick.from + camera.project_ray_normal(pointer) * camera.far
	var hit := get_world_3d().direct_space_state.intersect_ray(_pick)
	if hit.get("collider") != self:
		return Vector3.INF
	var point: Vector3 = hit.position
	var local := _glass.to_local(point)
	var glass_size: Vector2 = _station.display_arm.GLASS_SIZE
	if absf(local.x) + absf(local.y) > (glass_size.x + glass_size.y) * 0.5 - 0.06:
		return Vector3.INF # Bevelled corner of the bezel.
	return point


func _clear_shot(origin: Vector2, contact: Vector3) -> bool:
	var actor: CharacterBody2D = _world.player
	var local := _world.to_local(contact)
	_path.from = origin
	_path.to = Vector2(local.x, local.z) * _world.CELL_PIXELS
	var excluded: Array[RID] = [actor.get_rid()]
	var space := actor.get_world_2d().direct_space_state
	for _attempt in 12:
		_path.exclude = excluded
		var hit := space.intersect_ray(_path)
		if hit.is_empty() or hit.collider == _station.collision_body:
			return true
		var collider := hit.collider as CollisionObject2D
		var receiver: Node = collider.get_damage_owner() if collider.has_method("get_damage_owner") else collider
		if receiver != actor and not receiver.is_in_group(&"world_weapon_pickups"):
			return false
		excluded.append(collider.get_rid())
	return false


func try_hit(projectile: Node2D) -> bool:
	if not _armed or broken or not _station.screen_active or not _glass.is_visible_in_tree():
		return false
	var contact := _camera_contact()
	if not contact.is_finite() or not _clear_shot(projectile.global_position, contact):
		return false
	var muzzle: Vector3 = projectile.get_meta(&"shot_visual_origin", Vector3.INF)
	if not muzzle.is_finite():
		return false
	# The real bullets travel horizontally in gameplay space. Perspective
	# projects the suspended tube onto that plane; a wide/misdirected shot
	# must not hit the tube simply because the mouse is over it.
	var plane := Plane(_world.global_basis.y.normalized(), muzzle)
	var crossing: Variant = plane.intersects_ray(_pick.from, (_pick.to - _pick.from).normalized())
	if not crossing is Vector3:
		return false
	var offset: Vector3 = _world.to_local(crossing) - _world.to_local(muzzle)
	var shot: Vector2 = Vector2(offset.x, offset.z) * _world.CELL_PIXELS
	var heading: Vector2 = projectile.direction
	var along: float = shot.dot(heading)
	if along < 0.0 or along > projectile.max_distance or absf(shot.cross(heading)) > 3.0:
		return false
	_show_impact(contact)
	return true


func _show_impact(contact: Vector3) -> void:
	var normal := _glass.global_basis.z.normalized()
	var spark := IMPACT.new()
	_world.add_child(spark)
	spark.global_position = contact + normal * 0.018
	spark.setup(normal + Vector3.UP * 0.38, &"metal")
	if _second_run:
		broken = true
		disarm()
		var local := _glass.to_local(contact)
		var size: Vector2 = _station.display_arm.GLASS_SIZE
		_station.screen_material.set_shader_parameter(&"fracture_origin", Vector2(0.5 + local.x / size.x, 0.5 - local.y / size.y))
		_station.screen_material.set_shader_parameter(&"shattered", true)
		_spawn_shards(contact, normal)
		_break_frames = 3
		shattered.emit()
	else:
		_jitter_frames = 2
		_station.screen_material.set_shader_parameter(&"impact_jitter", 0.043)
		_ping.play()
	_count_rendered_frames()


func _spawn_shards(contact: Vector3, normal: Vector3) -> void:
	var shards := CPUParticles3D.new()
	shards.name = "TubeGlassChips"
	shards.emitting = false
	shards.amount = 13
	shards.one_shot = true
	shards.explosiveness = 1.0
	shards.lifetime = 0.24
	shards.spread = 72.0
	shards.direction = normal + Vector3.UP * 0.32
	shards.initial_velocity_min = 1.6
	shards.initial_velocity_max = 5.5
	shards.angular_velocity_min = -310.0
	shards.angular_velocity_max = 265.0
	shards.scale_amount_min = 0.4
	shards.scale_amount_max = 1.5
	shards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var chip := PrismMesh.new()
	chip.size = Vector3(0.10, 0.18, 0.026)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("538991")
	glass.roughness = 0.15
	glass.emission_enabled = true
	glass.emission = Color("9cc7cd")
	glass.emission_energy_multiplier = 0.65
	chip.material = glass
	shards.mesh = chip
	_world.add_child(shards)
	shards.global_position = contact + normal * 0.025
	shards.finished.connect(shards.queue_free)
	shards.emitting = true


func _set_aim_hint(enabled: bool) -> void:
	if aim_active == enabled:
		return
	aim_active = enabled
	var cursor: Control = _world.run_interface.crosshair
	if is_instance_valid(cursor):
		cursor.set_target_edge_tint(Color(0.83, 0.34, 0.38, 0.54) if enabled else Color.TRANSPARENT)
	if enabled:
		_whine.play()
	else:
		_whine.stop()


func _set_memory(enabled: bool) -> void:
	_station.screen_material.set_shader_parameter(&"terminal_feed", MEMORY_FRAME if enabled else null)
	_station.screen_material.set_shader_parameter(&"use_terminal_feed", enabled)


func _count_rendered_frames() -> void:
	var drawn := _drawing_signal()
	if not drawn.is_connected(_after_draw):
		drawn.connect(_after_draw)


func _drawing_signal() -> Signal:
	return get_tree().process_frame if DisplayServer.get_name() == "headless" else RenderingServer.frame_post_draw


func _after_draw() -> void:
	if not is_inside_tree() or get_tree().paused:
		return
	if _jitter_frames > 0:
		_jitter_frames -= 1
		_station.screen_material.set_shader_parameter(&"impact_jitter", -0.025 if _jitter_frames else 0.0)
	if _memory_frames > 0:
		_memory_frames -= 1
		if _memory_frames == 0:
			_set_memory(false)
	if _break_frames > 0:
		_break_frames -= 1
		if _break_frames == 0:
			_drawing_signal().disconnect(_after_draw)
			shatter_presented.emit()
			return
	if _jitter_frames + _memory_frames == 0 and _break_frames == 0:
		_drawing_signal().disconnect(_after_draw)
