extends SceneTree
## Exercise real spawns, defeat accounting, collision and floor-owned stains.
const LAB := preload("res://scripts/testing/game_test_lab.gd")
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
	if root.get_node("SettingsManager").get_volume(&"master_volume") == 0 and AudioServer.is_bus_mute(0) and AudioServer.get_driver_name() == "Dummy":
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

func staggered(kind: StringName, at: Vector2, facing: Vector2) -> EmployeeEnemy:
	var enemy := spawn(kind, at)
	enemy.weapon_root.global_rotation = facing.angle()
	enemy.take_damage(enemy.maximum_health * 0.77, at - Vector2(18, 0), 90.0)
	hit(enemy, enemy.current_health + 1.0)
	return enemy

func check_standing_bleedout(centre: Vector2) -> void:
	var backward := staggered(&"employee", centre + Vector2(-40, 32), Vector2.LEFT)
	var forward := staggered(&"waitress", centre + Vector2(-35, -62), Vector2.RIGHT)
	check(backward.death_stagger != null and forward.death_stagger != null, "Both wounded humanoids start a live standing stagger")
	if backward.death_stagger == null or forward.death_stagger == null:
		return
	check(backward.death_stagger.heading.dot(backward.last_facing_direction) < -0.9 and forward.death_stagger.heading.dot(forward.last_facing_direction) > 0.9,
		"A frontal hit sends the actor backwards and a hit from behind pitches them forwards")
	var start := backward.global_position
	var clock := backward.death_stagger
	world.wake_room_enemies(1, start)
	backward.equip_weapon("basic")
	check(backward.state == EmployeeEnemy.State.DYING_STAGGER and not backward.prioritize_weapon_search() and backward.held_weapon_id.is_empty(),
		"Room alert and pickup cannot rearm the disarmed enemy")
	check(drops.get(backward, 0) == 1 and deaths.get(backward, 0) == 0 and backward.is_standing_for_punch(),
		"Disarm drops the weapon once and leaves a valid standing melee target")
	backward.set_room_runtime_active(false)
	await frames(3)
	check(backward.is_damage_runtime_active() and backward.is_physics_processing() and not backward.hurtbox_collision.disabled and backward.hurtbox.monitorable,
		"The standing hurtbox and the bleedout timer survive room deactivation")
	var step_runs := 0
	var moving := false
	for i in 240:
		var previous := backward.global_position
		await physics_frame
		if clock.age > 0.57 and not forward.dead:
			forward.take_damage(0.0, forward.global_position)
			check(forward.is_bleeding_out(), "Zero damage does not interrupt the steps")
			world.resolve_player_hit(forward, 0.1, forward.global_position - Vector2.RIGHT, &"player_punch")
			check(forward.dead and forward.death_landed and not forward.is_damage_runtime_active(), "A positive melee follow-up lands the corpse in the hit frame")
			hit(forward, 8)
			check(deaths.get(forward, 0) == 1 and drops.get(forward, 0) == 1, "Subsequent hits cannot duplicate the kill or drop")
		if backward.dead:
			break
		var moved := backward.global_position.distance_to(previous) > 0.001
		if moved and not moving:
			step_runs += 1
		moving = moved
	var travelled := backward.global_position.distance_to(start)
	check(step_runs == 3 and absf(travelled - 30.0) < 1.0, "Three separated physical steps cross open floor (runs %d, travel %.2f)" % [step_runs, travelled])
	check(backward.dead and is_equal_approx(clock.age, EmployeeEnemy.DEATH_STAGGER.DURATION) and deaths.get(backward, 0) == 1,
		"Uninterrupted bleeding commits defeat once on the final step")
	await frames(30)
	check(backward.death_landed and drops.get(backward, 0) == 1, "Natural collapse reaches the floor without dropping a second weapon")
	print("STAGGER steps=", step_runs, " travel_px=", travelled, " seconds=", clock.age)
	backward.queue_free()
	forward.queue_free()
	await frames(2)
	var blocked := staggered(&"employee", start, Vector2.LEFT)
	if not blocked.death_stagger:
		check(false,"Wall case enters the standing stagger")
		return
	var wall := StaticBody2D.new()
	wall.collision_layer = 4
	wall.collision_mask = 0
	var slab := RectangleShape2D.new()
	slab.size = Vector2(4,48)
	var collider := CollisionShape2D.new()
	collider.shape = slab
	wall.add_child(collider)
	world.collision_root.add_child(wall)
	wall.global_position = blocked.body_collision.global_position + Vector2(18,0)
	var standing_shape := blocked.hurtbox_collision.shape
	for i in 180:
		if blocked.death_stagger == null or blocked.death_stagger.age >= 0.93:
			break
		await physics_frame
	var wall_travel := blocked.global_position.distance_to(start)
	check(blocked.is_bleeding_out() and blocked.hurtbox_collision.shape == standing_shape and wall_travel > 0.1 and wall_travel < 16.0,
		"A solid wall stops the steps with the standing hurtbox active (%.2f px)" % wall_travel)
	hit(blocked, 0.1)
	check(blocked.dead and blocked.death_landed and drops.get(blocked,0) == 1 and deaths.get(blocked,0) == 1,
		"A bullet finishes the wall-blocked actor immediately, with one kill and drop")
	wall.queue_free()
	blocked.queue_free()
	await frames(2)

func run() -> void:
	muted()
	if not AudioServer.is_bus_mute(0) or AudioServer.get_driver_name() != "Dummy":
		return
	root.get_node("SettingsManager").settings_loaded.connect(muted)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	lab = LAB.create()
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
	world.enemy_death_stagger_chance = 0.0
	var immediate := spawn(&"employee", centre)
	hit(immediate, immediate.current_health + 1.0)
	check(immediate.dead and not immediate.is_bleeding_out() and deaths.get(immediate, 0) == 1, "A missed stagger roll commits the ordinary defeat in the hit frame")
	world.enemy_death_stagger_chance = 1.0
	var old := spawn(&"employee", centre + Vector2(-80, -35))
	check(world.enemy_wounded_crawl_chance == 0.0, "Campaign base world has no opt-in chance")
	var horizontal: Vector2 = old.hand_presentation.project_direction(Vector2.RIGHT)
	var vertical: Vector2 = old.hand_presentation.project_direction(Vector2.DOWN)
	var lateral := Vector2.RIGHT if absf(horizontal.x) >= absf(vertical.x) else Vector2.DOWN
	world.resolve_player_hit(old, old.current_health + 2.0, old.global_position - lateral * 18.0, &"player_projectile_basic")
	check(old.wounded_crawl == null and old.death_stagger != null and old.injury_pose != null, "One lateral lethal bullet can start the standing stagger from full health")
	hit(old, 1.0)
	check(old.dead and old.death_landed, "Gun follow-up ends an upright stagger immediately")
	check(old.dead and deaths.get(old, 0) == 1, "Finishing a stagger awards exactly one defeat")
	await check_standing_bleedout(centre)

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
	check(ignored.is_wounded_crawling() and ignored.death_stagger == null and ignored.current_health > 0.0 and ignored.is_damage_runtime_active(), "An awarded crawl takes precedence over even a guaranteed stagger")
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
