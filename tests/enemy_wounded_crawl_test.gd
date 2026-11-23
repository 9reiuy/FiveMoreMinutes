extends SceneTree
## Exercise real spawns, defeat accounting, collision and floor-owned stains.
const LAB := preload("res://scenes/testing/GameTestLab.tscn")
const DT := 1.0 / 60.0
var lab: Control
var world: Node3D
var checks := 0
var failures := 0
var deaths: Dictionary = {}
var drops: Dictionary = {}

func _initialize() -> void:
	call_deferred("run")

func muted() -> void:
	if AudioServer.is_bus_mute(0) and AudioServer.get_driver_name() == "Dummy":
		return
	AudioServer.set_bus_mute(0, true)
	push_error("Private test audio settings were not loaded")
	quit(8)

func check(result: bool, message: String) -> void:
	checks += 1
	if not result:
		failures += 1
		push_error(message)

func spawn(kind: StringName, at: Vector2) -> EmployeeEnemy:
	var enemy: EmployeeEnemy = world._spawn_regular_employee(1, at, kind, false, "basic")
	enemy.target = null
	enemy.set_room_runtime_active(true)
	enemy.set_player_vision_visible(true)
	enemy.defeated.connect(func(_pos, _count): deaths[enemy] = int(deaths.get(enemy, 0)) + 1)
	enemy.weapon_drop_requested.connect(func(_id, _pos, _impulse, _skin): drops[enemy] = int(drops.get(enemy, 0)) + 1)
	return enemy

func hit(enemy: EmployeeEnemy, amount: float) -> void:
	world.resolve_player_hit(enemy, amount, enemy.global_position - Vector2(18, 0), &"player_projectile_basic")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	muted()
	if not AudioServer.is_bus_mute(0) or AudioServer.get_driver_name() != "Dummy":
		return
	root.get_node("SettingsManager").settings_loaded.connect(muted)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	lab = LAB.instantiate()
	root.add_child(lab)
	while lab.busy or not lab.ready_world:
		await process_frame
	world = lab.world
	for enemy in world.enemy_root.get_children():
		enemy.queue_free()
	lab.teleport(1)
	lab.panel.hide()
	world.player.set_physics_process(false)
	world.player.lab_ignore_damage = true
	world.set_process(false)
	world.set_physics_process(false)
	await frames(3)
	var centre: Vector2 = world.player.global_position - Vector2(0, 18)
	var old := spawn(&"employee", centre + Vector2(-80, -35))
	check(world.enemy_wounded_crawl_chance == 0.0, "Campaign base world has no opt-in chance")
	hit(old, old.current_health + 2.0)
	check(old.dead and old.wounded_crawl == null and deaths.get(old, 0) == 1, "Default lethal hit uses normal death")

	var ignored := spawn(&"employee", centre + Vector2(-40, 32))
	var finished := spawn(&"waitress", centre + Vector2(-35, -62))
	var helmet := spawn(&"engineer", centre + Vector2(-70, 7))
	var blocked := spawn(&"scientist", centre + Vector2(30, -5))
	var scripted := spawn(&"employee", centre + Vector2(64, 15))
	scripted.set_meta(&"instant_scripted_death", true)

	world.enemy_wounded_crawl_chance = EmployeeEnemy.WOUNDED_CRAWL.PREVIEW_CHANCE
	var rolled := 0
	for i in 2048:
		rolled += int(ignored._roll_wounded_crawl(world, &"player_projectile_basic"))
	check(rolled > 204 and rolled < 410, "The preview chance produces both outcomes near 15%% (got %s / 2048)" % rolled)

	var barrier := StaticBody2D.new()
	barrier.collision_layer = 4
	barrier.collision_mask = 0
	barrier.position = blocked.global_position + Vector2(23.0, -3.0)
	var collider := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(4, 20)
	collider.shape = box
	barrier.add_child(collider)
	world.collision_root.add_child(barrier)
	await frames(3)

	world.enemy_wounded_crawl_chance = 1.0
	hit(scripted, scripted.current_health + 2.0)
	check(scripted.dead and scripted.wounded_crawl == null, "Scripted opening-style lethal hit skips the crawl")
	hit(helmet, helmet.current_health + 2.0)
	check(not helmet.dead and helmet.wounded_crawl == null and not helmet.helmet_equipped, "The helmet still absorbs its first lethal hit")
	hit(helmet, 10.0)
	check(helmet.is_wounded_crawling(), "Engineer can crawl after losing the helmet")

	var start := ignored.global_position
	var blocked_start := blocked.global_position
	var initial_marks: int = world.drag_art_reports.size()
	hit(ignored, ignored.current_health + 2.0)
	hit(finished, finished.current_health + 2.0)
	hit(blocked, blocked.current_health + 2.0)
	check(ignored.is_wounded_crawling() and ignored.current_health > 0.0 and ignored.is_damage_runtime_active(), "Lethal hit starts a live, damageable crawl")
	check(deaths.get(ignored, 0) == 0 and drops.get(ignored, 0) == 1 and ignored.held_weapon_id.is_empty(), "Crawl disarms once without awarding the kill")
	world.wake_room_enemies(1, ignored.global_position)
	check(ignored.state == EmployeeEnemy.State.WOUNDED_CRAWL and not ignored.prioritize_weapon_search(), "Room alert cannot restart a crawler's attacks or pickups")
	ignored.set_room_runtime_active(false)
	check(ignored.is_physics_processing() and ignored.is_damage_runtime_active(), "Off-screen floor combat keeps the crawl clock and low hurtbox")
	await frames(42)
	check(finished.is_wounded_crawling() and not finished.is_standing_for_punch(), "Crawler remains a valid grounded target")
	check(finished.hurtbox_collision.shape is CapsuleShape2D and absf(finished.hurtbox_collision.rotation) > 1.0 and not finished.hurtbox_collision.disabled, "Follow-up contact uses the low horizontal capsule")
	var stopped := finished.global_position
	hit(finished, 0.1)
	check(finished.dead and finished.death_landed and not finished.is_damage_runtime_active() and deaths.get(finished, 0) == 1, "A second positive hit kills immediately")
	hit(finished, 10.0)
	check(deaths.get(finished, 0) == 1 and drops.get(finished, 0) == 1, "Extra hits cannot count a second kill or drop")

	var budget := 480
	while not ignored.dead and budget > 0:
		budget -= 1
		await physics_frame
	check(ignored.dead and blocked.dead and helmet.dead, "Ignored crawlers expire without player actions")
	check(deaths.get(ignored, 0) == 1 and drops.get(ignored, 0) == 1, "Timeout commits defeat exactly once")
	check(is_equal_approx(ignored.wounded_crawl.age, EmployeeEnemy.WOUNDED_CRAWL.DURATION), "Timeout follows the authored crawl duration")
	var travelled := ignored.global_position.distance_to(start)
	var walled := blocked.global_position.distance_to(blocked_start)
	check(absf(travelled - 20.0 * ignored.base_visual_scale.x) < 0.1, "Open crawl moves by the exact two registered strokes")
	check(walled > 0.3 and walled < 12.0, "Real world wall clips the grounded crawl")
	check(finished.global_position.distance_to(stopped) < 0.1, "Finishing settles the pose without a second launch")
	var marks := 0
	var trace_row := ignored.wounded_crawl.ground_contact(ignored).y
	for report: Dictionary in world.drag_art_reports.slice(initial_marks):
		var bounds: Array = report.after_bounds
		if bounds[2] >= trace_row - 7.0 and bounds[3] <= trace_row + 7.0:
			marks += 1
	check(marks >= 4 and marks <= 9, "Open lane retains a few connected strokes for the four pulls")
	if DisplayServer.get_name() != "headless":
		var bridge: Node3D = finished.get_meta(&"depth_visual_bridge").get_ref()
		var copy: Node2D = bridge.clone_roots[bridge.source_roots.find(finished.character_visual)]
		var pose := copy.get_node_or_null(^"WoundedCrawlPose") as Sprite2D
		check(pose != null and pose.visible and not copy.get_node(^"BodyPivot").visible, "Formal depth pass keeps exactly one grounded character image")

	print("WOUNDED CRAWL checks=", checks, " failures=", failures, " chance_sample=", rolled,
		" open_px=", travelled, " wall_px=", walled, " duration=", ignored.wounded_crawl.age, " floor_segments=", marks)
	lab.free()
	await process_frame
	await create_timer(0.25).timeout
	quit(0 if failures == 0 else 2)
