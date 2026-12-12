extends "res://tests/surface_blood_flow_test.gd"
## A real employee and depth capture, isolated from AI decisions and scene RNG.
const BRIDGE := preload("res://scripts/dream/dream_3d_actor_depth_bridge.gd")
const EMPLOYEE := preload("res://scenes/entities/employee_enemy.tscn")
const COVERAGE := preload("res://scripts/dream/character_coverage_material.gd")


func _spawn_bridge(container: Node3D, actor: EmployeeEnemy) -> Node3D:
	var bridge := BRIDGE.new()
	container.add_child(bridge)
	var capture := SubViewport.new()
	capture.size = Vector2i(128, 128)
	capture.transparent_bg = true
	capture.disable_3d = true
	bridge.add_child(capture)
	var canvas := Node2D.new()
	capture.add_child(canvas)
	bridge.set_world_camera(host.camera)
	bridge.configure(actor, capture, canvas, null, [^"CharacterVisual", ^"WeaponRoot"])
	return bridge


func _swing(actor: EmployeeEnemy) -> void:
	actor._start_enemy_melee_visual(Vector2.RIGHT, "melee_machete")
	for i in 18:
		actor._update_enemy_melee_visual(1.0 / 60.0, false)
		_advance(1)


func _walk(actor: EmployeeEnemy, steps: int, sign_x: float) -> void:
	# A scripted walk with no animation clock uses the distance fallback.
	for i in steps * 5:
		actor.position.x += sign_x * 5.0
		_advance(1)


func _footprints(actor: EmployeeEnemy, bridge: Node3D) -> void:
	var tracks := host._transfer.footprints
	actor.position.x = -106
	_advance(2)
	var point: Vector3 = bridge._character_ground() + Vector3(25.0 / 32.0, 0, -0.105)
	var floor_hit := host.trace(point + Vector3.UP, point - Vector3.UP)
	host.deposit(floor_hit, 4.0)
	_advance(4)
	_check(tracks.total == 0, "no tracks while idle")
	_walk(actor, 1, 1.0)
	_check(tracks.surface_contacts == 1 and tracks.total == 0, "a real painted tile wets a clean shoe")
	_walk(actor, 7, 1.0)
	_check(tracks.total == tracks.STRIDES and tracks.surface_contacts == 1, "finite trail after leaving ground paint")
	_walk(actor, 4, -1.0)
	_check(tracks.total == tracks.STRIDES, "walking back across old prints never renews the trail")
	host.elapsed += tracks.PRINT_LIFETIME + 0.01
	_advance(1)
	_check(is_instance_valid(tracks.batch) and not tracks.batch.visible and host.faces.size() == 1,
		"temporary prints expire without changing the permanent stain")
	host.clear_blood()
	tracks.wet(bridge)
	_advance(1)
	_walk(actor, 2, -1.0)
	_check(tracks.total == 2 and host.faces.is_empty(), "body alone can leave tracks on a clean floor")
	host.clear_blood()
	_check(tracks.total == 0 and tracks.batch.multimesh.visible_instance_count == 0, "reset also clears the footwear batch")


func _run() -> void:
	if not _muted(): return
	root.get_node("SettingsManager").settings_loaded.connect(_muted)
	print("ACTOR_BLOOD_PID ", OS.get_process_id())
	host = SYSTEM.new()
	host.camera = Camera3D.new()
	host.add_child(host.camera)
	root.add_child(host)
	host.camera.position = Vector3(0, 6, 6)
	host.camera.look_at(Vector3.ZERO)
	host.set_physics_process(false)
	host.record_diagnostics = true
	host.enable_wall_flow()
	var container := Node3D.new()
	host.add_child(container)
	var actor := EMPLOYEE.instantiate() as EmployeeEnemy
	root.add_child(actor)
	actor.set_room_runtime_active(true)
	actor.set_player_vision_visible(true)
	actor.equip_weapon("melee_machete")
	actor.set_physics_process(false)
	actor.set_process(false)
	var bridge := _spawn_bridge(container, actor)
	var foot: Vector3 = bridge._character_ground()
	var wall := _box(foot + Vector3(0, 1.5, -0.19), Vector3(4, 3, 0.12))
	_box(Vector3(0, -0.1, 0), Vector3(12, 0.2, 12))
	host.receivers.back().name = "地面"
	await physics_frame
	await physics_frame
	var source := foot + Vector3(0, 0.66, -0.74)
	host.emit_spray(source, Vector3.BACK, false, 1.0, 931)
	_check(host._transfer == null and not host.drops.front().has("contacts"), "disabled by default")
	host.clear_blood()
	host.enable_actor_splashes(container)
	var transfer := host._transfer
	transfer.random.seed = 488
	host.emit_spray(source, Vector3.BACK, false, 1.0, 931)
	_advance(55)
	_check(not host.impacts.is_empty() and transfer.body_hits == 0 and transfer.item_hits == 0,
		"thin wall blocks stains even inside the contact radius")
	host.clear_blood()
	wall.hide()
	await physics_frame
	await physics_frame
	host.emit_spray(source, Vector3.BACK, false, 1.0, 931)
	_advance(55)
	_check(transfer.body_hits > 0 and transfer.body_hits <= 3, "same spray through open space stains the actor with a bounded count")
	var r = transfer._live.get(bridge.get_instance_id())
	if r != null and r.body != null and r.equipped:
		var tip: Vector3 = r.root.lerp(r.tip, 0.73)
		host.emit_spray(tip, Vector3.RIGHT, false, 1.0, 826)
		_advance(130)
		transfer._process(0.0)
		var edge := COVERAGE.get_edge(bridge.lit_material)
		_check(r.item != null and r.item.cells > 0 and transfer.released == 0, "a resting weapon retains specks after flight")
		_check(bridge.lit_material.get_shader_parameter(&"stain_mask") == edge.get_shader_parameter(&"stain_mask")
			and edge.get_shader_parameter(&"stain_active") and edge.get_shader_parameter(&"stain_pigment") == SYSTEM.ORANGE,
			"lit interior and silhouette share the same mask and pigment")
		var retained: int = r.body.cells
		_swing(actor)
		_check(transfer.released == 1 and transfer.shed_drops == 15 and r.item == null
			and r.body.cells == retained, "one sweep sheds only the held stain")
		_swing(actor)
		_check(transfer.shed_drops == 15, "dry sweep produces no drops")
		_advance(70)
		_check(host.impacts.any(func(i: Dictionary) -> bool: return i.shed), "cast-off leaves surface marks")
		host.elapsed = r.body_since + transfer.BODY_HOLD + transfer.BODY_FADE * 0.5
		_advance(1)
		_check(absf(edge.get_shader_parameter(&"stain_pigment").a - 0.5) < 0.02, "natural fade shared by both passes")
		transfer._coat_body(r, foot + Vector3.UP * 0.5)
		_check(edge.get_shader_parameter(&"stain_pigment").a == 1.0, "a new splash renews a fading stain")
		host.elapsed += transfer.BODY_HOLD + transfer.BODY_FADE
		_advance(1)
		_check(r.body == null and not edge.get_shader_parameter(&"stain_active"), "body expires without a roll")
		host.clear_blood()
		_check(not edge.get_shader_parameter(&"stain_active") and edge.get_shader_parameter(&"stain_mask") == null
			and transfer._live.is_empty() and not transfer.is_processing(), "clear detaches both passes and tracking")
	else:
		_check(false, "real employee body and weapon ready")
	_footprints(actor, bridge)
	actor.free()
	host.free()
	print("ACTOR_BLOOD_RESULT checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
