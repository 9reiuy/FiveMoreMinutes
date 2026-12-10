extends "res://tests/enemy_wounded_crawl_test.gd"
## New enemy families should exercise the ordinary damage entry, including their proxies.
const ROBOT := preload("res://scripts/entities/hotel_robot_unit.gd")
const DRONE := preload("res://scripts/entities/exterior_patrol_drone_3d.gd")

class NewHumanoid extends EmployeeEnemy:
	pass

func check_default_stagger_rate(at: Vector2) -> void:
	const COUNT := 160
	check(is_equal_approx(world.enemy_death_stagger_chance, 0.05), "The lab inherits the five percent campaign chance")
	var rng := EmployeeEnemy.DEATH_STAGGER._chance_rng
	var original_state := rng.state
	rng.seed = 51005
	var expected_rolls := RandomNumberGenerator.new()
	expected_rolls.seed = rng.seed
	var immediate := 0
	var stagger := 0
	var mismatched := 0
	var wounded_staggers := 0
	for i in COUNT:
		var actor := spawn(&"employee", at)
		var direction := Vector2.RIGHT.rotated((i % 4) * TAU / 4.0)
		var origin := at - direction * 24.0
		var wounded := i % 8 >= 4
		if wounded:
			actor.take_damage(actor.maximum_health * 0.77, origin, 1.0, &"player_projectile_basic")
		world.resolve_player_hit(actor, actor.current_health + 1.0, origin, &"player_projectile_basic")
		var expected_stagger: bool = expected_rolls.randf() < world.enemy_death_stagger_chance
		if (actor.death_stagger != null) != expected_stagger:
			mismatched += 1
		if actor.dead:
			immediate += 1
		elif actor.death_stagger != null and actor.is_damage_runtime_active():
			stagger += 1
			wounded_staggers += int(wounded)
			hit(actor, 0.1)
		actor.queue_free()
		if i % 8 == 7:
			await frames(2)
	check(mismatched == 0 and rng.state == expected_rolls.state, "Only the initial eligible lethal hit rolls, for both fresh and already wounded targets")
	rng.state = original_state
	check(immediate + stagger == COUNT and immediate > stagger and wounded_staggers > 0 and stagger > wounded_staggers, "Both fresh and wounded targets can stagger while most fall immediately")
	print("DEFAULT STAGGER hits=", COUNT, " immediate=", immediate, " stagger=", stagger, " fresh=", stagger - wounded_staggers, " wounded=", wounded_staggers)

func fresh_humanoid(at: Vector2) -> EmployeeEnemy:
	var enemy: EmployeeEnemy = world.EMPLOYEE_SCENE.instantiate()
	enemy.set_script(NewHumanoid)
	enemy.position = at
	enemy.enemy_archetype = &"unregistered_test_actor"
	enemy.set_meta(&"dream_room_id", 1)
	world.enemy_root.add_child(enemy)
	enemy.configure(null, 100.0, 0.0, world._room_bounds_pixels(1, 2.0), 0.0, 0.0, world.config)
	enemy.set_room_bounds(world._room_bounds_pixels(1, 2.0))
	enemy.set_room_runtime_active(true)
	enemy.equip_weapon("basic")
	world._spawn_depth_bridge(enemy, [NodePath("Shadow"), NodePath("CharacterVisual"), NodePath("WeaponRoot")])
	return enemy

func check_humanoid(enemy: EmployeeEnemy, role: String) -> void:
	var origin := enemy.global_position - Vector2(24, 0)
	if enemy.helmet_equipped:
		hit(enemy, enemy.current_health + 1.0)
		check(not enemy.helmet_equipped and enemy.current_health == 1.0 and not enemy.is_bleeding_out(), "Helmet takes the first lethal contact")
	else:
		enemy.take_damage(enemy.maximum_health * .77, origin, 1.0, &"player_projectile_basic")
	check(enemy.injury_pose != null and enemy.impact_pose != null and enemy.wound_spray_enabled, role + " inherits living impact and wound pose")
	hit(enemy, enemy.current_health + 2.0)
	check(enemy.death_stagger != null and enemy.held_weapon_id.is_empty() and enemy.is_damage_runtime_active(), role + " disarms but remains hittable")
	enemy.take_damage(80, origin, 0.0, &"player_burning")
	enemy.take_damage(0, origin)
	check(not enemy.dead, role + " keeps its full stagger after passive damage")
	hit(enemy, .1)
	check(enemy.dead and enemy.death_landed and not enemy.is_damage_runtime_active(), role + " lands on a positive follow-up")

func spawn_robot(at: Vector2) -> ROBOT:
	check(world._spawn_hotel_robot(1, at, world._hotel_robot_visual_container()), "Real robot factory succeeds")
	for child in world.enemy_root.get_children():
		if child is ROBOT and not child.dead and child.global_position.is_equal_approx(at):
			return child
	return null

func check_machines(center: Vector2) -> void:
	var robot_at := center - Vector2(52, 40)
	world.enemy_death_stagger_chance = 0.0
	var direct := spawn_robot(center)
	if direct != null:
		world.resolve_player_hit(direct, direct.hp + 1.0, center - Vector2.RIGHT * 32, &"player_projectile_basic")
	check(direct != null and direct.dead and direct.hp == 0.0 and direct.death_stagger == null, "A missed machine stagger roll commits defeat on the first lethal hit")
	world.enemy_death_stagger_chance = 1.0
	var robot := spawn_robot(robot_at)
	if robot == null: return
	robot.facing = Vector2.RIGHT
	robot.deploy = 1.0
	robot._aiming = true
	world.resolve_player_hit(robot, robot.hp + 1, robot_at - Vector2.RIGHT * 32, &"player_projectile_basic")
	check(robot.death_stagger != null and not robot.dead and robot.hurtbox.monitorable and robot.get_ranged_telegraph_state().is_empty(), "Robot drops aim and retains its real hurtbox")
	robot.take_damage(3, robot_at, 0.0, &"burning")
	var serial := robot.shot_serial
	robot._fire(Vector2.RIGHT)
	check(not robot.dead and robot.shot_serial == serial, "A pending shot and passive fire cannot interrupt the disabled robot")
	await frames(22)
	check(robot.global_position.distance_to(robot_at) > 6 and robot.deploy < .1, "Robot physically rolls and retracts both weapons")
	world.resolve_player_hit(robot, .1, robot_at, &"player_punch")
	check(robot.dead and not robot.is_damage_runtime_active(), "Positive melee follow-up defeats the robot immediately")

	var drone: DRONE = DRONE.new()
	drone.world = world
	drone.player = world.player
	drone.hit_parent = world.enemy_root
	# Homogeneous open air, away from laboratory room walls.
	drone.patrol_center = world.to_global(Vector3(-6, 1.45, -6))
	drone.inward_normal = Vector2.RIGHT
	world.add_child(drone)
	var start := drone._proxy.global_position
	var height := drone.global_position.y
	world.resolve_player_hit(drone._proxy, drone.hp + 1, start - Vector2.RIGHT * 30, &"player_projectile_basic")
	check(drone.death_stagger != null and drone._proxy.is_damage_runtime_active() and not drone._spot_light.visible and not drone._beam.visible,
		"Flying body remains targetable through its own proxy while its searchlight shuts down")
	drone.set_searchlight_powered(true)
	check(not drone._spot_light.visible, "Power circuit cannot reactivate a disabled weapon")
	for i in 145:
		if drone._dead or drone.death_stagger.age >= 1.20: break
		await physics_frame
	var point := world.to_local(drone.global_position)
	check(not drone._dead and drone.global_position.y < height - .4 and drone._proxy.global_position.distance_to(start) > 12.0, "Drone loses height and moves across the floor plane")
	check(drone._proxy.global_position.distance_to(Vector2(point.x, point.z) * drone.CELL_PIXELS) < .01, "Hit proxy tracks the moving airframe")
	var clock := drone.death_stagger
	for i in 80:
		if drone._dead: break
		await physics_frame
	check(drone._dead and clock != null and is_equal_approx(clock.age, clock.DURATION), "Without a second hit the drone fails after the shared three steps")

func run() -> void:
	muted()
	root.get_node("SettingsManager").settings_loaded.connect(muted)
	lab = LAB.create()
	root.add_child(lab)
	while lab.busy or not lab.ready_world: await process_frame
	world = lab.world
	for child in world.enemy_root.get_children(): child.queue_free()
	lab.teleport(1)
	lab.panel.hide()
	world.player.set_physics_process(false)
	world.player.lab_ignore_damage = true
	world.set_physics_process(false)
	world.set_process(false)
	world._get_dream_time_controller().set_slow_time_enabled(false)
	await frames(3)
	var center: Vector2 = world.player.global_position - Vector2(0, 18)
	var at := center + Vector2(22, -10)
	await check_default_stagger_rate(at)
	world.enemy_death_stagger_chance = 1.0
	for kind: StringName in [&"employee", &"waitress", &"engineer", &"scientist"]:
		var actor := spawn(kind, at)
		if kind == &"scientist":
			actor.throw_age = .12
			actor.flask.show()
		check_humanoid(actor, String(kind))
		if kind == &"scientist": check(actor.throw_age < 0.0 and not actor.flask.visible, "Scientist releases a primed flask")
	var boss := spawn(&"employee", at)
	boss.configure_boss(true)
	check_humanoid(boss, "Humanoid boss")
	check_humanoid(fresh_humanoid(at), "New unregistered subtype")
	await check_machines(center)
	print("SHARED ENEMY REACTIONS checks=", checks, " failures=", failures)
	lab.free()
	await process_frame
	quit(0 if failures == 0 else 1)
