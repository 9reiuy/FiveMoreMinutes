extends Node3D
## 3D adaptation of PixelFX Godot's explosions/small-explosion (MIT).
## https://github.com/winkidney/pixelfx-godot/blob/main/godot/addons/pixelfx/fx/explosions/small-explosion.gd
## Source blob 681c374038d74b541c44c84c5669f3016f73b440; notice in res://data/pixelfx_firearm_mit.txt.

signal presentation_advanced(seconds: float)

const VOXEL_SHADER := preload("res://shaders/dream3d/pixelfx_explosion_voxels.gdshader")
const CEL_SHADER := preload("res://shaders/dream3d/pixelfx_explosion_cels.gdshader")
const RING_SHADER := preload("res://shaders/dream3d/pixelfx_explosion_ring.gdshader")
const ARC_SHADER := preload("res://shaders/dream3d/pixelfx_explosion_arcs.gdshader")
const PRESSURE_SMOKE_SHADER := preload("res://shaders/dream3d/pixelfx_explosion_pressure_smoke.gdshader")
const SMOKE_PUFFS := preload("res://art/Dream/VFX/CC0/Kenney/SmokePuffs.png")
const FIRE_BILLOW := preload("res://art/Dream/VFX/FireBillow.tres")
const CAMERA_GLOW := preload("res://scripts/dream/explosion_camera_glow.gd")
const RADIUS := 0.75
const ARC_START := 0.055
const ARC_END := 0.245
const PRESSURE_SMOKE_START := 0.045
const PRESSURE_SMOKE_END := 0.55
const DURATION := 3.65
const PUFF_LIMIT := 64
const SPARK_LIMIT := 108
const TRAIL_PARTS := 5
const GROUND_Y := 0.025

enum CelShape { BODY, CROWN, BASE, DUST, FLASH }


class Puff:
	var origin: Vector3
	var velocity: Vector3
	var radius: float
	var fire_time: float
	var smoke_time: float
	var delay: float
	var seed: float
	var cel_scale: float
	var cel_shape: CelShape


class Spark:
	var origin: Vector3
	var velocity: Vector3
	var delay: float
	var lifetime: float
	var width: float
	var seed: float
	var drag := 1.8
	var gravity := 9.2
	var landing_time := 0.0
	var trail_time := 0.034


var age := DURATION
var _puffs: Array[Puff] = []
var _sparks: Array[Spark] = []
var _fire: MultiMesh
var _bits: MultiMesh
var pooled := true
var _cel_layout := true
var _ground_marks := true
var _surface_height := 0.0
var _ground_anchor := Vector3.ZERO
var _landing_y := GROUND_Y
var _rendered_age := -1.0
var _puff_material: ShaderMaterial
var _spark_material: ShaderMaterial
var _spark_cube: BoxMesh
var _cel_mesh: QuadMesh
var _ring: MeshInstance3D
var _ring_material: ShaderMaterial
var _arcs: MeshInstance3D
var _arc_material: ShaderMaterial
var _pressure_smoke: MeshInstance3D
var _smoke_material: ShaderMaterial
var _glow_camera: Camera3D
var _light: OmniLight3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_cel_mesh = QuadMesh.new()
	_cel_mesh.size = Vector2(2.20, 2.20)
	_puff_material = ShaderMaterial.new()
	_puff_material.set_meta(&"runtime_uniform_owner", true)
	_fire = _make_batch("FireAndSmoke", _cel_mesh, _puff_material, PUFF_LIMIT)
	_spark_material = ShaderMaterial.new()
	_spark_material.set_meta(&"runtime_uniform_owner", true)
	_spark_cube = BoxMesh.new()
	_spark_cube.size = Vector3.ONE
	_bits = _make_batch("FlyingSparks", _spark_cube, _spark_material, SPARK_LIMIT)

	_ring_material = ShaderMaterial.new()
	_ring_material.shader = RING_SHADER
	_ring_material.set_meta(&"runtime_uniform_owner", true)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (RADIUS * 5.8)
	_ring = MeshInstance3D.new()
	_ring.name = "GroundShockwave"
	_ring.mesh = plane
	_ring.position.y = 0.036
	_ring.material_override = _ring_material
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.set_meta(&"surface_blood_excluded", true)
	_ring_material.set_shader_parameter(&"radius", RADIUS)
	add_child(_ring)

	_arc_material = ShaderMaterial.new()
	_arc_material.shader = ARC_SHADER
	_arc_material.set_meta(&"runtime_uniform_owner", true)
	_arcs = MeshInstance3D.new()
	_arcs.name = "RisingFlashArcs"
	_arcs.mesh = _build_arcs()
	_arcs.material_override = _arc_material
	_arcs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arcs.custom_aabb = AABB(Vector3(-2.6, -0.1, -2.6), Vector3(5.2, 2.8, 5.2))
	_arcs.set_meta(&"surface_blood_excluded", true)
	add_child(_arcs)

	_smoke_material = ShaderMaterial.new()
	_smoke_material.shader = PRESSURE_SMOKE_SHADER
	_smoke_material.set_shader_parameter(&"smoke_sheet", SMOKE_PUFFS)
	_smoke_material.set_shader_parameter(&"billow_noise", FIRE_BILLOW)
	_smoke_material.set_meta(&"runtime_uniform_owner", true)
	var skirt := PlaneMesh.new()
	skirt.subdivide_width = 127
	skirt.subdivide_depth = 9
	_pressure_smoke = MeshInstance3D.new()
	_pressure_smoke.name = "PressureSmoke"
	_pressure_smoke.mesh = skirt
	_pressure_smoke.material_override = _smoke_material
	_pressure_smoke.custom_aabb = AABB(Vector3(-2.8, 0.0, -2.8), Vector3(5.6, 0.6, 5.6))
	_pressure_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pressure_smoke.set_meta(&"surface_blood_excluded", true)
	add_child(_pressure_smoke)

	_puff_material.shader = CEL_SHADER
	_spark_material.shader = VOXEL_SHADER
	if not pooled:
		_build_standalone_light()
	stop()


func _build_standalone_light() -> void:
	_light = OmniLight3D.new()
	_light.name = "BlastLight"
	_light.position.y = 0.64
	_light.omni_range = 3.8
	configure_light(_light)
	_light.set_meta(&"transient_explosion_light", true)
	add_child(_light)


static func configure_light(light: OmniLight3D) -> void:
	light.light_color = Color("#ffb060")
	light.omni_attenuation = 1.25
	light.light_specular = 0.0
	light.shadow_enabled = true
	light.shadow_bias = 0.045
	light.shadow_normal_bias = 0.6


func set_surface_context(height: float, marks: bool) -> void:
	_surface_height = height
	_ground_marks = marks


func activate(at: Vector3, strength: float, seed_value: int) -> void:
	position = at
	scale = Vector3.ONE * (strength * 0.75)
	_ground_anchor = Vector3(at.x, _surface_height, at.z)
	_landing_y = (_surface_height - at.y) / scale.y + GROUND_Y
	play(seed_value)


func set_age(seconds: float) -> void:
	# Only upload once after all simulation substeps for this frame.
	age = seconds


func sync_transform() -> void:
	if not visible:
		return
	var floor_offset := transform.affine_inverse() * _ground_anchor
	_ring.position = floor_offset + Vector3.UP * (0.035 / scale.y)
	_pressure_smoke.position = floor_offset + Vector3.UP * (0.035 / scale.y)
	if _rendered_age != age:
		_present()


func retire() -> void:
	stop()


func _draw_puff(puff: Puff) -> bool:
	return puff.cel_scale > 0.0


func play(seed_value := 7) -> void:
	_rng.seed = seed_value
	_puffs.clear()
	_sparks.clear()
	var center := Vector3.UP * 0.17
	_add_puff(center, Vector3.UP * 0.3, 0.32, 0.105, 0.0, 0.0, 1.0, CelShape.FLASH)
	_add_puff(center, Vector3.UP, 0.36, 0.25, 0.0, 0.10, 1.65)

	# Overlapping tiers rise in order, so the base reads as a single rolling fireball.
	for i in 11:
		var angle := TAU * float(i) / 11.0 + _rng.randf_range(-0.14, 0.14)
		var axis := Vector3(cos(angle), 0.0, sin(angle))
		_add_puff(center + axis * _rng.randf_range(0.33, 0.57),
			axis * _rng.randf_range(1.20, 2.05) + Vector3.UP * _rng.randf_range(0.55, 1.42),
			_rng.randf_range(0.50, 0.69), _rng.randf_range(0.48, 0.66),
			_rng.randf_range(1.13, 1.56), _rng.randf_range(0.16, 0.205),
			1.38 if i in [0, 3, 5, 8] else 0.0, CelShape.BASE)
	for i in 9:
		var axis := _horizontal_axis()
		_add_puff(axis * _rng.randf_range(0.12, 0.41) + Vector3.UP * _rng.randf_range(0.27, 0.48),
			axis * _rng.randf_range(0.55, 1.35) + Vector3.UP * _rng.randf_range(1.65, 2.65),
			_rng.randf_range(0.49, 0.70), _rng.randf_range(0.47, 0.67),
			_rng.randf_range(1.22, 1.65), _rng.randf_range(0.20, 0.29),
			1.37 if i % 3 == 0 else 0.0)
	for i in 5:
		var axis := _horizontal_axis()
		_add_puff(axis * 0.20 + Vector3(-0.10, 0.62, 0.0),
			axis * 0.64 + Vector3(-0.25, _rng.randf_range(2.5, 3.45), 0.0),
			_rng.randf_range(0.42, 0.58), _rng.randf_range(0.49, 0.65),
			_rng.randf_range(1.30, 1.62), _rng.randf_range(0.27, 0.36),
			1.32 if i in [0, 3] else 0.0, CelShape.CROWN)
	for i in 8:
		var axis := _horizontal_axis()
		_add_puff(axis * _rng.randf_range(0.27, 0.55) + Vector3.UP * 0.15,
			axis * _rng.randf_range(1.8, 2.75), _rng.randf_range(0.32, 0.54),
			0.0, _rng.randf_range(1.08, 1.72), _rng.randf_range(0.33, 0.52),
			1.25 if i % 3 == 0 else 0.0, CelShape.DUST)
	_emit_sparks(center)

	if not pooled:
		var camera := get_viewport().get_camera_3d()
		if camera != _glow_camera:
			_release_glow()
			_glow_camera = camera
			CAMERA_GLOW.request(camera, self, true)
	age = 0.0
	show()
	set_process(not pooled)
	if pooled:
		_rendered_age = -1.0
		sync_transform()
	else:
		_present()


func stop() -> void:
	age = DURATION
	_fire.visible_instance_count = 0
	_bits.visible_instance_count = 0
	if _light != null:
		_light.light_energy = 0.0
	_ring.hide()
	_arcs.hide()
	_pressure_smoke.hide()
	_release_glow()
	hide()
	set_process(false)
	if not pooled:
		presentation_advanced.emit(age)


func _release_glow() -> void:
	if is_instance_valid(_glow_camera):
		CAMERA_GLOW.request(_glow_camera, self, false)
	_glow_camera = null


func _exit_tree() -> void:
	_release_glow()


func _process(delta: float) -> void:
	age = minf(age + delta, DURATION)
	if age == DURATION:
		stop()
	else:
		_present()


func _present() -> void:
	_rendered_age = age
	var count := 0
	for puff in _puffs:
		if not _draw_puff(puff):
			continue
		var t := age - puff.delay
		if t < 0.0 or t >= puff.fire_time + puff.smoke_time:
			continue
		var hot := t < puff.fire_time
		var phase := t / puff.fire_time if hot else (t - puff.fire_time) / puff.smoke_time
		var growth := lerpf(0.36, 1.0, smoothstep(0.0, 0.16, t)) if puff.delay > 0.0 else 1.0
		var spread := growth * (1.0 + 0.10 * phase) if hot else lerpf(1.10, 1.52, phase)
		if puff.fire_time == 0.0:
			spread *= growth
		var travel := (1.0 - exp(-2.6 * t)) / 2.6
		var point := puff.origin + puff.velocity * travel
		point.y += t * (0.24 if puff.velocity.y > 0.01 else 0.045)
		var radius := puff.radius * spread
		var yaw := floorf(puff.seed * 4.0) * PI * 0.5
		if _cel_layout:
			radius *= puff.cel_scale
			var expansion := lerpf(0.42, 1.0, smoothstep(0.0, 0.17, t))
			point.x *= expansion
			point.z *= expansion
			yaw = -atan2(puff.velocity.z, puff.velocity.x)
		var height_scale := 0.53 if puff.velocity.y < 0.01 else 1.0
		var basis := Basis(Vector3.UP, yaw)
		basis = basis.scaled(Vector3(radius, radius * height_scale, radius))
		var erosion := smoothstep(0.46, 1.0, phase) if not hot else 0.0
		var cooling := phase if hot else 1.0 + phase
		if puff.smoke_time == 0.0:
			cooling *= 0.28
		_fire.set_instance_transform(count, Transform3D(basis, point))
		var shape := float(puff.cel_shape) * 0.25 if _cel_layout else 0.0
		_fire.set_instance_custom_data(count, Color(cooling, puff.seed, erosion, shape))
		count += 1
	_fire.visible_instance_count = count

	_present_sparks()

	_ring.visible = _ground_marks and age < 0.34
	_ring_material.set_shader_parameter(&"age", age)
	_arcs.visible = age >= ARC_START and age < ARC_END
	if _arcs.visible:
		_arc_material.set_shader_parameter(&"phase", inverse_lerp(ARC_START, ARC_END, age))
	_pressure_smoke.visible = _ground_marks and age >= PRESSURE_SMOKE_START and age < PRESSURE_SMOKE_END
	if _pressure_smoke.visible:
		_smoke_material.set_shader_parameter(&"phase", inverse_lerp(PRESSURE_SMOKE_START, PRESSURE_SMOKE_END, age))
	if _light != null:
		_light.visible = age < 0.85
		_light.light_energy = fire_energy(age)
	if not pooled:
		presentation_advanced.emit(age)


static func fire_energy(seconds: float) -> float:
	var firelight := smoothstep(0.15, 0.25, seconds) * (1.0 - smoothstep(0.31, 0.85, seconds))
	return 8.0 * exp(-seconds * 20.0) + 3.4 * firelight


func _add_puff(origin: Vector3, velocity: Vector3, radius: float, fire_time: float,
		smoke_time: float, delay: float, cel_scale := 1.0, cel_shape := CelShape.BODY) -> void:
	var puff := Puff.new()
	puff.origin = origin
	puff.velocity = velocity
	puff.radius = radius
	puff.fire_time = fire_time
	puff.smoke_time = smoke_time
	puff.delay = delay
	puff.seed = _rng.randf()
	puff.cel_scale = cel_scale
	puff.cel_shape = cel_shape
	_puffs.append(puff)


func _emit_sparks(center: Vector3) -> void:
	for i in 16:
		var angle := TAU * float(i) / 16.0 + _rng.randf_range(-0.09, 0.09)
		var axis := Vector3(cos(angle), 0.0, sin(angle))
		var velocity := axis * _rng.randf_range(9.0, 17.0)
		velocity.y = _rng.randf_range(6.0, 11.0) if i % 4 == 0 else _rng.randf_range(0.8, 5.5)
		var ray := _add_spark(center, velocity, _rng.randf_range(0.023, 0.045), 0.0, _rng.randf_range(0.12, 0.23))
		ray.trail_time = 0.095
	for i in 28:
		var axis := _horizontal_axis()
		var spark := _add_spark(center + axis * 0.24, axis * _rng.randf_range(4.0, 8.0) + Vector3.UP * _rng.randf_range(1.3, 4.2),
			_rng.randf_range(0.021, 0.038), _rng.randf_range(0.18, 0.42), _rng.randf_range(0.22, 0.53))
		if i % 4 == 0:
			spark.velocity *= 1.75
			spark.delay = lerpf(0.16, 0.25, spark.seed)
			spark.trail_time = 0.12

	# Burning fragments keep a tapered trail through the apex and down to the floor.
	for i in 9:
		var angle := TAU * float(i) / 9.0 + _rng.randf_range(-0.18, 0.18)
		var axis := Vector3(cos(angle), 0.0, sin(angle))
		var flight_time := _rng.randf_range(1.45, 2.68) if i < 8 else 3.06
		var launch_time := _rng.randf_range(0.35, 0.54) if i < 8 else 0.39
		var apex := _rng.randf_range(1.15, 2.30) if i < 8 else 2.7
		var gravity := 8.0 * apex / (flight_time * flight_time)
		var start := axis * 0.32 + Vector3.UP * _rng.randf_range(0.40, 0.64)
		var throw_distance := _rng.randf_range(1.48, 2.66) if i < 8 else 1.64
		var velocity := axis * (throw_distance * 0.8 / (1.0 - exp(-0.8 * flight_time)))
		velocity.y = 0.5 * gravity * flight_time + (_landing_y - start.y) / flight_time
		var spark := _add_spark(start, velocity, _rng.randf_range(0.054, 0.080), launch_time, flight_time + 0.15)
		spark.drag = 0.8
		spark.gravity = gravity
		spark.landing_time = flight_time
		spark.trail_time = lerpf(0.29, 0.43, spark.seed)


func _add_spark(origin: Vector3, velocity: Vector3, width: float, delay: float, lifetime: float) -> Spark:
	var spark := Spark.new()
	spark.origin = origin
	spark.velocity = velocity
	spark.width = width
	spark.delay = delay
	spark.lifetime = lifetime
	spark.seed = _rng.randf()
	_sparks.append(spark)
	return spark


func _spark_position(spark: Spark, t: float) -> Vector3:
	var travel := (1.0 - exp(-spark.drag * t)) / spark.drag
	var horizontal := Vector3(spark.velocity.x, 0.0, spark.velocity.z)
	return spark.origin + horizontal * travel + Vector3.UP * (spark.velocity.y * t - 0.5 * spark.gravity * t * t)


func _present_sparks() -> void:
	var count := 0
	for spark in _sparks:
		var t := age - spark.delay
		if t < 0.0 or t >= spark.lifetime:
			continue
		if spark.landing_time == 0.0:
			var flash := spark.delay == 0.0
			var head_time := t + (0.025 if flash else 0.0)
			var head := _spark_position(spark, head_time)
			if _ground_marks and head.y < _landing_y:
				continue
			var tail_time := maxf(0.0, head_time - spark.trail_time)
			var phase := t / spark.lifetime
			count = _streak(count, head, _spark_position(spark, tail_time),
				spark.width * (1.0 - 0.57 * phase), 0.76 * phase, spark.seed)
			continue

		var end_time := spark.landing_time if _ground_marks else spark.lifetime
		var head := _spark_position(spark, minf(t, end_time))
		var cooling := smoothstep(spark.landing_time, spark.lifetime, t)
		var width := spark.width * lerpf(1.0, 0.38, cooling)
		_bits.set_instance_transform(count, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * width), head))
		_bits.set_instance_custom_data(count, Color(0.04 + 0.87 * cooling, spark.seed, 1.0, 1.0))
		count += 1
		var last := head
		for part in TRAIL_PARTS:
			var along := float(part + 1) / TRAIL_PARTS
			var trail_time := clampf(t - along * spark.trail_time, 0.0, end_time)
			var next := _spark_position(spark, trail_time)
			count = _streak(count, last, next, width * (1.0 - 0.78 * along),
				0.12 + 0.62 * along + 0.16 * cooling, spark.seed, true)
			last = next
	_bits.visible_instance_count = count


func _streak(index: int, head: Vector3, tail: Vector3, width: float, cooling: float, seed_value: float,
		joined_trail := false) -> int:
	var length := head.distance_to(tail)
	if length < 0.002:
		return index
	var direction := (head - tail) / length
	var up := Vector3.RIGHT if absf(direction.y) > 0.98 else Vector3.UP
	var basis := Basis.looking_at(direction, up).scaled_local(Vector3(width, width, length))
	_bits.set_instance_transform(index, Transform3D(basis, (head + tail) * 0.5))
	_bits.set_instance_custom_data(index, Color(cooling, seed_value, 0.5 if joined_trail else 0.0, 1.0))
	return index + 1


func _horizontal_axis() -> Vector3:
	var angle := _rng.randf_range(0.0, TAU)
	return Vector3(cos(angle), 0.0, sin(angle))


func _build_arcs() -> ArrayMesh:
	# Separate tilted ribbons leave clear sightlines through to the original ground rings.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sweeps := [Vector4(-0.25, 0.10, 3.04, 1.00), Vector4(0.58, 0.04, 2.68, 0.78),
		Vector4(-0.84, 0.67, 2.80, 1.06)]
	const SEGMENTS := 44
	for lane in sweeps.size():
		var sweep: Vector4 = sweeps[lane]
		var axis := Vector3(cos(sweep.x), 0.0, sin(sweep.x))
		var lift := Vector3.UP + axis.cross(Vector3.UP) * (0.15 if lane == 1 else -0.20)
		for segment in SEGMENTS:
			for corner: Vector2 in [Vector2.ZERO, Vector2.DOWN, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.RIGHT]:
				var u := (float(segment) + corner.x) / SEGMENTS
				var angle := lerpf(sweep.y, sweep.z, u)
				var taper := 0.12 + 0.88 * pow(maxf(0.0, sin(PI * u)), 0.8)
				var width := 0.080 if lane < 2 else 0.045
				var radius := sweep.w + width * taper * (corner.y - 0.5)
				surface.set_uv(Vector2(u, corner.y))
				surface.set_uv2(Vector2(float(lane), 0.0))
				surface.add_vertex((axis * cos(angle) + lift * sin(angle)) * radius)
	return surface.commit()


func _make_batch(label: String, mesh: Mesh, material: Material, limit: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = limit
	batch.visible_instance_count = 0
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = batch
	instance.material_override = material
	instance.custom_aabb = AABB(Vector3(-7.5, -0.6, -7.5), Vector3(15.0, 7.0, 15.0))
	instance.set_meta(&"surface_blood_excluded", true)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return batch
