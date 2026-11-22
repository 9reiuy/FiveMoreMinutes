extends SceneTree
## Exercise the real pickup arc, physical tank collision and independent jet lifetime.
const FIXTURE := preload("res://tests/fire_extinguisher_test.gd")
const GAS := preload("res://scripts/dream/fire_extinguisher_system.gd")
const PICKUP := preload("res://scenes/dream/world_weapon_pickup.tscn")
var checks := 0
var failures: Array[String] = []
var sounds: Array[StringName] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)

func tank_at(world: Node3D, gas: Node3D, at: Vector2) -> CharacterBody2D:
	var tank := FIXTURE.TANK.new()
	tank.world = world
	tank.controller = gas
	tank.position = at
	world.key_root.add_child(tank)
	tank.set_physics_process(false)
	return tank

func check_weapon(world: Node3D) -> void:
	var pickup := PICKUP.instantiate() as WorldWeaponPickup
	world.key_root.add_child(pickup)
	pickup.set_physics_process(false)
	pickup.place_after_swap(Vector2.ZERO, Vector2.ZERO)
	pickup.start_sky_drop(80.0)
	for i in 90: pickup._physics_process(1.0/60.0)
	check(sounds.count(&"weapon_land") == 0, "swap and sky drop do not play an active throw landing")
	for attempt in 2:
		pickup.set_thrown(Vector2.RIGHT * 200.0, 10, 40, 0)
		pickup._finish_throw()
		check(pickup.throw_fake_height > 0.0 and sounds.count(&"weapon_land") == attempt, "horizontal stop does not land the airborne weapon")
		for i in 120: pickup._physics_process(1.0/60.0)
		check(pickup.throw_fake_height == 0.0 and sounds.count(&"weapon_land") == attempt+1, "one landing per completed arc")
	pickup.free()

func run() -> void:
	if not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0,true)
		quit(2)
		return
	var manager := root.get_node("SFXManager")
	manager.sfx_played.connect(func(id: StringName) -> void: sounds.append(id))
	var world := FIXTURE.World.new()
	root.add_child(world)
	world.add_to_group(&"dream_world")
	for y in 12:
		for x in 15:
			world.floor_cells[Vector2i(x,y)]="room"
			world.room_cells[Vector2i(x,y)]=0
	var gas: Node3D = GAS.install(world)
	gas.set_physics_process(false)
	check_weapon(world)
	var wall := StaticBody2D.new()
	var obstacle := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(4,160)
	obstacle.shape = shape
	wall.add_child(obstacle)
	wall.position = Vector2(112,64)
	world.key_root.add_child(wall)
	var first := tank_at(world,gas,Vector2(64,64))
	var second := tank_at(world,gas,Vector2(230,190))
	await physics_frame
	await physics_frame
	first.take_damage(10,Vector2.RIGHT)
	check(first.jet_voice == null and not first.broken, "partial damage is silent")
	first.take_damage(10,Vector2.RIGHT)
	var jet: AudioStreamPlayer3D = first.jet_voice
	check(jet != null and jet.playing and jet.get_parent() == first.visual, "jet plays at the moving cylinder")
	var stream := jet.stream as AudioStreamWAV
	check(jet.bus == &"Environment" and stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and stream.loop_begin > 0 and stream.loop_end < stream.data.size()/2, "only sustained gas loops on the effects bus")
	first.take_damage(20,Vector2.LEFT)
	check(first.jet_voice == jet, "repeat damage does not replay the valve")
	second.take_damage(20,Vector2.DOWN)
	check(second.jet_voice != jet and second.jet_voice.playing, "two cylinders own independent jet voices")
	world.floor_transition_in_progress = true
	second._physics_process(1.0/60.0)
	check(not second.jet_voice.playing, "suspended floor silences even a pending jet start")
	world.floor_transition_in_progress = false
	second._physics_process(1.0/60.0)
	check(second.jet_voice.playing, "restored floor resumes the jet")
	second.process_mode = Node.PROCESS_MODE_DISABLED
	check(not second.jet_voice.playing, "stashing the gameplay owner suspends the moving sound")
	second.process_mode = Node.PROCESS_MODE_INHERIT
	second._physics_process(1.0/60.0)
	check(second.jet_voice.playing, "rollback can resume the same unspent cylinder")
	var before := sounds.count(&"extinguisher_bounce")
	for i in 20:
		first.advance_flight(1.0/60.0)
		if first.emission_stopped: break
	check(first.bounces == 1 and first.jet_voice == null and not jet.playing and sounds.count(&"extinguisher_bounce") == before+1, "first real wall contact stops gas and rings once")
	check(second.jet_voice.playing, "other cylinder still vents")
	first.bounce(Vector2.RIGHT)
	check(sounds.count(&"extinguisher_bounce") == before+1, "same-tick contacts do not stack")
	for i in 2:
		first.flight_age += .25
		first.bounce(Vector2.LEFT)
	check(sounds.count(&"extinguisher_bounce") == before+3, "spaced rebounds remain audible")
	second.flight_age = 4.99
	second.advance_flight(.02)
	check(not second.flying and second.jet_voice == null, "timed-out flight cannot leave a loop")
	var third := tank_at(world,gas,Vector2(250,190))
	third.take_damage(20,Vector2.RIGHT)
	var held: WeakRef = weakref(third.jet_voice)
	third.free()
	await process_frame
	await process_frame
	check(held.get_ref() == null, "floor owner removal releases an active jet")
	world.free()
	print("ACTION_FOLEY checks=",checks," failures=",failures)
	quit(0 if failures.is_empty() else 1)

