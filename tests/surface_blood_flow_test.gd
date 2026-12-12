extends SceneTree
## Run in a private, pre-muted profile. Uses the same fitted surface mesh,
## physics mask, deposit calls and upload cadence as the office.
const SYSTEM := preload("res://scripts/dream/surface_blood_system.gd")
var host: SYSTEM
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _muted() -> bool:
	var config := ConfigFile.new()
	if config.load("user://game_settings.cfg") == OK and float(config.get_value("audio", "master_volume", -1)) == 0.0 \
			and root.get_node("SettingsManager").get_volume(&"master_volume") == 0 and AudioServer.is_bus_mute(0):
		return true
	AudioServer.set_bus_mute(0, true)
	quit(2)
	return false


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ", label)


func _box(center: Vector3, size: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var receiver := MeshInstance3D.new()
	receiver.mesh = mesh
	receiver.position = center
	host.add_child(receiver)
	host.register_receiver(receiver, "test")
	return receiver


func _impact(x: float, y: float, wound := false) -> Dictionary:
	var hit := host.trace(Vector3(x, y, 1), Vector3(x, y, -1))
	hit.large_drop = true
	hit.wound_spray = wound
	host.deposit(hit, 2.6)
	return host.faces.back()


func _advance(ticks: int) -> void:
	for i in ticks: host.step(1.0 / 60.0)


func _painted_texels(floor_only: bool) -> int:
	var count := 0
	for face in host.faces:
		var upward := Vector3(face.v).cross(face.u).y > 0.85
		if upward != floor_only: continue
		var image: Image = face.image
		var rect := image.get_used_rect()
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var colour := image.get_pixel(x, y)
				if colour.a < 0.5: continue
				if colour.to_rgba32() != SYSTEM.ORANGE.to_rgba32(): return -1
				count += 1
	return count


func _check_landings() -> void:
	host.record_diagnostics = true
	var material := host.batch.material_override as ShaderMaterial
	_check(material.get_shader_parameter(&"blood_albedo") == SYSTEM.ORANGE, "airborne material matches the surface pigment")
	host.clear_blood()
	_impact(0.45, 0.35)
	_advance(4)
	_check(_painted_texels(true) == 0, "no floor mark before runoff reaches the base")
	_advance(220)
	_check(_painted_texels(true) > 5 and host.impacts.size() == 2 and host.impacts.back().runoff,
		"one descending wall run deposits on the real floor once")
	_check(host.impacts.back().point.z > 0.06, "runoff stays on the exposed side of the wall")
	host.clear_blood()
	_impact(0.4, 2.4)
	_advance(240)
	_check(_painted_texels(true) == 0, "drying above the base cannot paint a remote floor")
	for distance: float in [0.23, 1.0]:
		var both := true
		for seed_value in range(8):
			host.clear_blood()
			host.emit_spray(Vector3(0, 0.84, distance), Vector3.FORWARD, seed_value % 2 == 0, 1.0, 653 + seed_value)
			_advance(75)
			both = both and _painted_texels(true) >= 12 and _painted_texels(false) >= 12
			both = both and host.impacts.any(func(hit: Dictionary) -> bool: return hit.normal.y > 0.85 and not hit.runoff)
		_check(both, "eight ordinary and lethal sprays paint both surfaces with a single colour, z=%.2f" % distance)
	host.clear_blood()
	host.emit_spray(Vector3(0, 0.7, 0.35), Vector3.BACK, false, 1.0, 291)
	_advance(135)
	_check(_painted_texels(true) > 32, "spray into open space leaves real ground spatter")
	host.clear_blood()
	host.record_diagnostics = false


func _run() -> void:
	if not _muted(): return
	root.get_node("SettingsManager").settings_loaded.connect(_muted)
	print("SURFACE_FLOW_PID ", OS.get_process_id())
	host = SYSTEM.new()
	root.add_child(host)
	host.set_physics_process(false)
	host.enable_wall_flow()
	host._wall_flow._run_rng.seed = 1234
	var wall := _box(Vector3(0, 1.5, 0), Vector3(4, 3, 0.12))
	_box(Vector3(0, -0.1, 0), Vector3(6, 0.2, 6))
	await physics_frame
	await physics_frame
	var face := _impact(0.4, 2.0)
	var original: Rect2i = face.image.get_used_rect()
	var texture: Texture2D = face.texture
	var rng_state := host.rng.state
	var first: Dictionary = face.runs[0]
	_advance(4)
	_check(face.image.get_used_rect() == original, "no pre-drawn streak in the first uploaded stamp")
	_advance(54)
	var mid: Rect2i = face.image.get_used_rect()
	_check(mid.end.y > original.end.y and mid.position.y == original.position.y, "gravity lengthens only the lower edge")
	_advance(210)
	var final_rect: Rect2i = face.image.get_used_rect()
	_check(final_rect.end.y > mid.end.y and face.get("runs", []).is_empty(), "run grows over multiple uploads and finishes")
	_check(face.dimensions.x < 256 and face.dimensions.y < 256, "uploads fit the panel without losing the texel grid")
	_check(host.rng.state == rng_state and face.texture == texture, "no change to spray RNG or mesh texture identity")
	var uploads := host.atlas_uploads
	_advance(120)
	_check(host.atlas_uploads == uploads and face.image.get_used_rect() == final_rect, "dry marks persist without uploads")
	var floor_hit := host.trace(Vector3(0.4, 2, 2), Vector3(0.4, -1, 2))
	host.deposit(floor_hit, 3.0)
	var floor_face: Dictionary = host.faces.back()
	_check(not floor_face.has("runs"), "no gravity streak on flat ground")
	host.clear_blood()
	face = _impact(0.4, 2.0, true)
	var next: Dictionary = face.runs[0]
	_check(first.begin != next.begin and first.duration != next.duration, "hits stagger independently")
	_check(next.pigment.to_rgba32() == SYSTEM.ORANGE.to_rgba32(), "wound trails use the same pigment as ordinary impacts")
	host.clear_blood()
	_advance(90)
	_check(host.faces.is_empty() and host.atlas_uploads == 0, "clear cancels in-flight runs")
	_check_landings()
	wall.rotation.z = PI / 2.0
	wall.scale = Vector3(1.15, 0.9, 1)
	await physics_frame
	await physics_frame
	face = _impact(0.4, 2.0)
	original = face.image.get_used_rect()
	_advance(240)
	var rotated: Rect2i = face.image.get_used_rect()
	_check(rotated.position.x < original.position.x and rotated.end.x == original.end.x,
		"world down survives a rotated, scaled wall UV frame")
	host.clear_blood()
	wall.rotation.z = 0.0
	wall.scale = Vector3.ONE
	_box(Vector3(0, 1.62, 0.14), Vector3(3.9, 0.15, 0.15))
	await physics_frame
	await physics_frame
	face = _impact(0.4, 2.0)
	_advance(240)
	var bottom: Vector2i = face.image.get_used_rect().end - Vector2i.ONE
	var uv := (Vector2(bottom) - Vector2(face.dimensions) * 0.5) / SYSTEM.DENSITY
	var lowest: Vector3 = wall.to_global(face.origin + face.u * uv.x + face.v * uv.y)
	_check(lowest.y >= 1.69 and lowest.y < 1.85 and face.get("runs", []).is_empty(), "a raised rail stops paint, no restart below it")
	host.clear_blood()
	for i in 24: face = _impact(0.08 + i * 0.075, 2.0)
	_check(face.runs.size() <= SYSTEM.WALL_FLOW.MAX_RUNS_PER_TILE and face.runs.size() > 1, "dense hits have bounded, separated streams")
	host.clear_blood()
	host.emit_spray(Vector3(0, 1, 1), Vector3.FORWARD, true, 1.0, 786)
	_check(host.drops.size() == 56 and host.drops.any(func(d: Dictionary) -> bool: return d.v.y > 5.0), "high spray uses the existing particle budget")
	var spray_state := host.rng.state
	host.emit_death_spray(Vector3(0, 1, 1), Vector3.FORWARD)
	_check(host._death_drops.size() == 40 and host.rng.state == spray_state and not host._death_drops.any(
		func(d: Dictionary) -> bool: return d.has("streak")), "separate player death pass is unchanged")
	host.clear_blood()
	host.free()
	print("SURFACE_FLOW_RESULT checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
