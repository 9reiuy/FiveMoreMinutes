class_name GarageDriftFX
extends Node3D
## Grounded, cinematic hover-taxi drift VFX for 0-9:
## - Authoritative 0-2 smoke shader (firearm_smoke_fx.gdshader) billowing lateral dust clouds
## - Single centered subtle floor hover-scorch / vapor wash (zero dual-track self-overlap)
## - Delicate photographic red tail-light shutter streaks during fast lateral whip
## - Subtle warm metallic hover sparks skittering across the concrete
## - Depth-clipped rear thruster exhaust and short-range light spill

const SMOKE_SHADER := preload("res://shaders/dream3d/firearm_smoke_fx.gdshader")
const BOOST_EXHAUST := preload("res://scripts/levels/taxi_boost_exhaust.gd")

const MAX_DUST := 52
const MAX_SPARKS := 32
const MAX_TRAIL_PTS := 28

var _dust_mm: MultiMeshInstance3D
var _dust_pool: Array[Dictionary] = []

var _spark_mm: MultiMeshInstance3D
var _spark_pool: Array[Dictionary] = []

var _scorch_mesh_inst: MeshInstance3D
var _scorch_mesh: ImmediateMesh
var _tail_mesh_inst: MeshInstance3D
var _tail_mesh: ImmediateMesh
var _scorch_samples: Array[Dictionary] = []
var _tail_samples: Array[Dictionary] = []
var _trail_emit_timer := 0.0
var _dust_emit_timer := 0.0
var _spark_emit_timer := 0.0

var _cab_art: Node3D
var _exhaust: BOOST_EXHAUST


func setup(cab_art: Node3D) -> void:
	_cab_art = cab_art
	_build_dust()
	_build_sparks()
	_build_trails()
	if is_instance_valid(_cab_art):
		_exhaust = BOOST_EXHAUST.mount(_cab_art)


func reset() -> void:
	_trail_emit_timer = 0.0
	_dust_emit_timer = 0.0
	_spark_emit_timer = 0.0
	_dust_pool.clear()
	_spark_pool.clear()
	_scorch_samples.clear()
	_tail_samples.clear()
	if is_instance_valid(_dust_mm):
		_dust_mm.multimesh.visible_instance_count = 0
	if is_instance_valid(_spark_mm):
		_spark_mm.multimesh.visible_instance_count = 0
	if is_instance_valid(_scorch_mesh):
		_scorch_mesh.clear_surfaces()
	if is_instance_valid(_tail_mesh):
		_tail_mesh.clear_surfaces()
	if is_instance_valid(_exhaust):
		_exhaust.reset()


func set_thrusters(rear_power: float, _side_brake_power: float = 0.0) -> void:
	if is_instance_valid(_exhaust):
		_exhaust.set_power(rear_power)


func emit_drift_frame(delta: float, slip_world: Vector3, intensity: float, emit_tail_lights: bool = true) -> void:
	if not is_instance_valid(_cab_art) or intensity <= 0.03:
		return
	var slip_dir := Vector3(slip_world.x, 0.0, slip_world.z)
	if slip_dir.length_squared() < 0.0001:
		slip_dir = -_cab_art.global_basis.z
	slip_dir = slip_dir.normalized()

	_trail_emit_timer += delta
	if _trail_emit_timer >= 0.028:
		_trail_emit_timer = 0.0
		# Single centered floor heat-scorch wash under the rear chassis (never crosses/overlaps!).
		var center_wash := _cab_art.to_global(Vector3(0.0, -0.45, -0.85))
		center_wash.y = 0.020
		_scorch_samples.append({"p": center_wash, "age": 0.0, "life": 2.4, "alpha": clampf(intensity, 0.2, 1.0)})
		if _scorch_samples.size() > MAX_TRAIL_PTS:
			_scorch_samples.pop_front()
		if emit_tail_lights and intensity >= 0.35:
			# Subtle photographic red taillight blur strictly from the outer whipping corner.
			var outer_tail := _cab_art.to_global(Vector3(-0.68, -0.02, -1.96))
			_tail_samples.append({"p": outer_tail, "age": 0.0, "life": 0.28, "alpha": clampf(intensity, 0.25, 1.0)})
			if _tail_samples.size() > MAX_TRAIL_PTS:
				_tail_samples.pop_front()

	_dust_emit_timer += delta
	if _dust_emit_timer >= 0.038:
		_dust_emit_timer = 0.0
		var rear_l := _cab_art.to_global(Vector3(0.58, -0.42, -1.30))
		var rear_r := _cab_art.to_global(Vector3(-0.58, -0.42, -1.30))
		rear_l.y = 0.14
		rear_r.y = 0.14
		_spawn_dust(rear_l, slip_dir * lerpf(1.3, 3.2, intensity) + Vector3(0, 0.45, 0), lerpf(0.65, 1.05, intensity))
		_spawn_dust(rear_r, slip_dir * lerpf(1.3, 3.2, intensity) + Vector3(0, 0.45, 0), lerpf(0.65, 1.05, intensity))

	_spark_emit_timer += delta
	if _spark_emit_timer >= 0.045 and intensity > 0.45:
		_spark_emit_timer = 0.0
		var origin := _cab_art.to_global(Vector3(-0.66, -0.44, -1.20))
		origin.y = 0.10
		var spread := Vector3(randf_range(-1.1, 1.1), randf_range(0.6, 1.9), randf_range(-1.1, 1.1))
		var vel := slip_dir * randf_range(3.2, 6.2) * intensity + spread
		_spawn_spark(origin, vel)


func burst_launch_wave(world_center: Vector3, push_dir: Vector3) -> void:
	var base := Vector3(world_center.x, 0.14, world_center.z)
	for i in range(12):
		var ang := float(i) / 12.0 * TAU + randf_range(-0.2, 0.2)
		var out := Vector3(cos(ang), 0.0, sin(ang)) * randf_range(1.4, 3.0) + push_dir * 2.0
		_spawn_dust(base + Vector3(cos(ang) * 0.60, 0.0, sin(ang) * 0.60), out + Vector3(0, 0.50, 0), randf_range(0.82, 1.20))
	for i in range(8):
		var ang2 := randf_range(-0.55, 0.55)
		var v := push_dir.rotated(Vector3.UP, ang2) * randf_range(3.8, 7.4) + Vector3(0, randf_range(0.8, 2.1), 0)
		_spawn_spark(base + Vector3(randf_range(-0.4, 0.4), 0.05, randf_range(-0.4, 0.4)), v)


func break_trails() -> void:
	if not _scorch_samples.is_empty():
		_scorch_samples.back()["gap"] = true
	if not _tail_samples.is_empty():
		_tail_samples.back()["gap"] = true


func _process(delta: float) -> void:
	_step_dust(delta)
	_step_sparks(delta)
	_step_trails(delta)


func _spawn_dust(pos: Vector3, vel: Vector3, scale_mul: float) -> void:
	if _dust_pool.size() >= MAX_DUST:
		_dust_pool.pop_front()
	_dust_pool.append({
		"pos": pos,
		"vel": vel,
		"age": 0.0,
		"life": randf_range(1.05, 1.65),
		"seed": randf(),
		"scale": scale_mul,
	})


func _spawn_spark(pos: Vector3, vel: Vector3) -> void:
	if _spark_pool.size() >= MAX_SPARKS:
		_spark_pool.pop_front()
	_spark_pool.append({
		"pos": pos,
		"vel": vel,
		"age": 0.0,
		"life": randf_range(0.22, 0.42),
	})


func _step_dust(delta: float) -> void:
	if not is_instance_valid(_dust_mm):
		return
	var mm := _dust_mm.multimesh
	var kept: Array[Dictionary] = []
	var vis := 0
	for p in _dust_pool:
		var age := float(p["age"]) + delta
		var life := float(p["life"])
		if age >= life:
			continue
		p["age"] = age
		var vel: Vector3 = p["vel"]
		vel *= exp(-2.7 * delta)
		p["vel"] = vel
		var pos: Vector3 = p["pos"] + vel * delta
		p["pos"] = pos
		var phase := age / life
		var size := lerpf(0.55, 2.05, sqrt(phase)) * float(p["scale"])
		mm.set_instance_transform(vis, Transform3D(Basis.from_scale(Vector3.ONE * size), pos))
		mm.set_instance_custom_data(vis, Color(phase, float(p["seed"]), 0.56, 0.68 * (1.0 - phase * 0.45)))
		vis += 1
		kept.append(p)
	_dust_pool = kept
	mm.visible_instance_count = vis


func _step_sparks(delta: float) -> void:
	if not is_instance_valid(_spark_mm):
		return
	var mm := _spark_mm.multimesh
	var kept: Array[Dictionary] = []
	var vis := 0
	for s in _spark_pool:
		var age := float(s["age"]) + delta
		var life := float(s["life"])
		if age >= life:
			continue
		s["age"] = age
		var vel: Vector3 = s["vel"]
		vel.y -= 10.5 * delta
		var pos: Vector3 = s["pos"] + vel * delta
		if pos.y < 0.04:
			pos.y = 0.04
			vel.y = absf(vel.y) * 0.32
			vel.x *= 0.72
			vel.z *= 0.72
		s["pos"] = pos
		s["vel"] = vel
		var fade := 1.0 - age / life
		var spd := vel.length()
		var dir := vel / maxf(0.05, spd)
		var up := Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
		var basis := Basis.looking_at(dir, up, true)
		basis = basis.scaled_local(Vector3(0.032 * fade + 0.010, 0.032 * fade + 0.010, clampf(spd * 0.072, 0.11, 0.42) * fade))
		mm.set_instance_transform(vis, Transform3D(basis, pos))
		mm.set_instance_color(vis, Color(1.0, 0.78, 0.38, fade * 0.85))
		vis += 1
		kept.append(s)
	_spark_pool = kept
	mm.visible_instance_count = vis


func _step_trails(delta: float) -> void:
	_advance_trail_list(_scorch_samples, delta)
	_advance_trail_list(_tail_samples, delta)
	# Subtle grounded concrete scorch/hover-wash (single centered strip, zero self-overlap).
	_rebuild_single_ribbon(_scorch_mesh, _scorch_samples, 0.78, Color(0.06, 0.09, 0.11, 0.34), true)
	# Subtle photographic red taillight blur strictly on outer whip edge.
	_rebuild_single_ribbon(_tail_mesh, _tail_samples, 0.068, Color(1.0, 0.28, 0.10, 0.44), false)


func _advance_trail_list(arr: Array[Dictionary], delta: float) -> void:
	var idx := 0
	while idx < arr.size():
		arr[idx]["age"] = float(arr[idx]["age"]) + delta
		if float(arr[idx]["age"]) >= float(arr[idx]["life"]):
			arr.remove_at(idx)
		else:
			idx += 1


func _rebuild_single_ribbon(mesh: ImmediateMesh, samples: Array[Dictionary], width: float, base_col: Color, on_floor: bool) -> void:
	if not is_instance_valid(mesh):
		return
	mesh.clear_surfaces()
	var n := samples.size()
	if n < 2:
		return
	var has_seg := false
	for i in range(n - 1):
		if not bool(samples[i].get("gap", false)):
			has_seg = true
			break
	if not has_seg:
		return

	var pts: Array[Vector3] = []
	var sides: Array[Vector3] = []
	var alphas: Array[float] = []
	pts.resize(n)
	sides.resize(n)
	alphas.resize(n)
	for i in range(n):
		var p: Vector3 = samples[i]["p"]
		if on_floor:
			p.y = 0.020
		pts[i] = p
		alphas[i] = (1.0 - float(samples[i]["age"]) / float(samples[i]["life"])) * float(samples[i]["alpha"])
	for i in range(n):
		var prev_ok := i > 0 and not bool(samples[i - 1].get("gap", false))
		var next_ok := i < n - 1 and not bool(samples[i].get("gap", false))
		var tang := Vector3.ZERO
		if prev_ok:
			tang += (pts[i] - pts[i - 1]).normalized()
		if next_ok:
			tang += (pts[i + 1] - pts[i]).normalized()
		if tang.length_squared() < 0.0001:
			tang = Vector3.FORWARD
		var s := tang.normalized().cross(Vector3.UP).normalized()
		if s.length_squared() < 0.0001:
			s = Vector3.RIGHT
		sides[i] = s * (width * 0.5) * (0.40 + 0.60 * alphas[i])

	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n - 1):
		if bool(samples[i].get("gap", false)):
			continue
		if (pts[i + 1] - pts[i]).length_squared() < 0.0002:
			continue
		var c0 := Color(base_col.r, base_col.g, base_col.b, base_col.a * alphas[i])
		var c1 := Color(base_col.r, base_col.g, base_col.b, base_col.a * alphas[i + 1])
		var v0a := pts[i] - sides[i]
		var v0b := pts[i] + sides[i]
		var v1a := pts[i + 1] - sides[i + 1]
		var v1b := pts[i + 1] + sides[i + 1]
		mesh.surface_set_color(c0); mesh.surface_add_vertex(v0a)
		mesh.surface_set_color(c0); mesh.surface_add_vertex(v0b)
		mesh.surface_set_color(c1); mesh.surface_add_vertex(v1b)
		mesh.surface_set_color(c0); mesh.surface_add_vertex(v0a)
		mesh.surface_set_color(c1); mesh.surface_add_vertex(v1b)
		mesh.surface_set_color(c1); mesh.surface_add_vertex(v1a)
	mesh.surface_end()


func _build_dust() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SMOKE_SHADER
	mat.set_shader_parameter("gun_smoke", Color("929ea0"))
	mat.set_shader_parameter("contact_dust", Color("7a8486"))
	mat.set_shader_parameter("glass_dust", Color("9cb0b6"))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = MAX_DUST
	mm.visible_instance_count = 0
	_dust_mm = MultiMeshInstance3D.new()
	_dust_mm.name = "DriftDustPlumes"
	_dust_mm.multimesh = mm
	_dust_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dust_mm)


func _build_sparks() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	box.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = box
	mm.instance_count = MAX_SPARKS
	mm.visible_instance_count = 0
	_spark_mm = MultiMeshInstance3D.new()
	_spark_mm.name = "DriftHoverSparks"
	_spark_mm.multimesh = mm
	_spark_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_spark_mm)


func _build_trails() -> void:
	_scorch_mesh = ImmediateMesh.new()
	_scorch_mesh_inst = MeshInstance3D.new()
	_scorch_mesh_inst.name = "HoverDriftScorchTrack"
	_scorch_mesh_inst.mesh = _scorch_mesh
	_scorch_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.vertex_color_use_as_albedo = true
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_scorch_mesh_inst.material_override = smat
	add_child(_scorch_mesh_inst)

	_tail_mesh = ImmediateMesh.new()
	_tail_mesh_inst = MeshInstance3D.new()
	_tail_mesh_inst.name = "DriftTailLightBlur"
	_tail_mesh_inst.mesh = _tail_mesh
	_tail_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tmat := StandardMaterial3D.new()
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmat.vertex_color_use_as_albedo = true
	tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tail_mesh_inst.material_override = tmat
	add_child(_tail_mesh_inst)
