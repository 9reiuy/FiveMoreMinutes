extends "res://tests/train_chase_derailment_test.gd"

func put_at(local_feet: Vector2) -> void:
	world.player.global_position = (Vector2(world.TRANSIT_OFFSET)+local_feet)*world.CELL_PIXELS-world.player.body_collision.position
	world.player.velocity = Vector2.ZERO

func run() -> void:
	output = OS.get_environment("FORKLIFT_EVIDENCE")
	preload("res://tests/support/background_gpu.gd").start(self)
	create_timer(40,true,false,true).timeout.connect(func():quit(3))
	display = load("res://scenes/levels/prologue/Prologue.tscn").instantiate()
	root.add_child(display)
	current_scene = display
	world = display.world
	world._finish_opening_time()
	world._arrive_in_garage()
	world._arrive_in_storage()
	world._arrive_in_transit()
	world.player.dash_invulnerability_left = 1000.
	await ticks(20)
	put_at(Vector2(12.5,1.))
	await ticks(10)
	var concourse = world._transit
	check(not concourse._arrival_heard and not concourse._fare.visible and not concourse._brakes.playing,
		"the train approach waits while the concourse guards are alive")
	put_at(Vector2(22.,-2.2))
	for guard: EmployeeEnemy in world.enemy_root.get_children():
		if not guard.dead: guard.take_damage(guard.maximum_health+100.,world.player.global_position,0.,&"test_clear")
	await ticks(10)
	check(not concourse._arrival_heard,"clearing the distant waiting room preserves the ticket for the north passage")
	put_at(Vector2(12.5,-1.4))
	for i in 40:
		if concourse._arrival_heard: break
		await physics_frame
	check(concourse._arrival_heard and concourse._fare.visible and world._exit_unlocked,"the last guard unlocks the platform and the approaching player gets one ticket")
	await ticks(69)
	check(concourse._fare.position.y>.30 and concourse._fare.position.z > -9.,"the ticket tumbles in from the station")
	await capture("north-passage-ticket")
	await ticks(95)
	var settled: Vector3 = concourse._fare.position
	put_at(Vector2(12.5,0.))
	await ticks(15)
	check(settled.y<.03 and concourse._fare.position.is_equal_approx(settled) and not concourse._brakes.playing,"the ticket stays down and the sound does not replay")
	var retired: WeakRef = weakref(concourse._fare)
	put_at(Vector2(12.5,-13.2))
	await ticks(45)
	check(world.transit_finished and world._transit==null and retired.get_ref()==null,"the real platform transition retires the ticket and its audio together")
	FileAccess.open(output.path_join("approach.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures}))
	display.queue_free()
	await ticks(3)
	print("STATION_APPROACH checks=",checks," failures=",failures)
	quit(0 if failures.is_empty() else 1)
