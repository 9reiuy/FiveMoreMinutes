extends SceneTree

const CATALOG := preload("res://scripts/dream/office_furniture_catalog.gd")
const PROP := preload("res://scenes/dream/props/desk.tscn")
const BULLET := preload("res://scenes/entities/basic_projectile.tscn")
var world: Node
var checks := 0
var failures := 0

class Victim extends StaticBody2D:
	var dead := false
	var hits := 0
	var total_damage := 0.0
	func take_damage(amount: float,_origin: Vector2,_force: float,_source: StringName) -> void:
		hits += 1
		total_damage += amount
	func receive_damage(amount: float,_source: StringName,_origin: Vector2,_direction: Vector2) -> void:
		hits += 1
		total_damage += amount

class Shooter extends Node2D:
	func get_weapon_visual_snapshot(at: Vector2) -> Dictionary:
		return {"world_origin": Vector3(at.x / 32.0, 1.0, at.y / 32.0)}

func _init() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
func frames(count: int) -> void:
	for i in count:
		await process_frame
		await physics_frame
func prop(kind: String,at: Vector2,angle: float = 0.0) -> RigidBody2D:
	var item: RigidBody2D = PROP.instantiate()
	CATALOG.configure(item,kind)
	world.furniture_root.add_child(item)
	item.global_position = at
	item.rotation = angle
	item.freeze = true
	item.set_process(false)
	return item
func victim(at: Vector2,faction: StringName) -> Victim:
	var target := Victim.new()
	target.collision_layer = 16
	target.collision_mask = 0
	target.add_to_group(&"dream_enemies" if faction==&"player" else &"dream_player")
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(10,30)
	shape.shape = box
	target.add_child(shape)
	world.gameplay_world.add_child(target)
	target.global_position = at
	return target
func bullet(at: Vector2,faction: StringName,height: float = 10.0) -> Node2D:
	var shot: Node2D = BULLET.instantiate()
	world.gameplay_world.add_child(shot)
	shot.set_physics_process(false)
	shot.global_position = at
	shot.setup(Vector2.RIGHT,10.0,1536.0,1500.0,faction)
	shot.enable_office_ballistics()
	shot.set_meta(&"shot_height_pixels",height)
	return shot
func cleanup(nodes: Array) -> void:
	for node in nodes:
		if is_instance_valid(node): node.queue_free()
	await frames(2)
func run() -> void:
	AudioServer.set_bus_mute(0,true)
	world = load("res://scenes/dream/Dream3D_RandomDungeon.tscn").instantiate()
	world.generate_on_ready = false
	world.spawn_content = false
	world.persist_profile = false
	world.enable_game_start_cab_exit = false
	world.approved_sample_art_enabled = false
	root.add_child(world)
	world.set_process(false)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	var origin := Vector2(10000,10000)
	for faction in [&"player",&"enemy"]:
		for kind in ["desk","workstation","chair","table","coffee_table","sofa","sorting_table","counter","sink","washbasin","toilet","bin","box","cabinet","cabinet_open","shelf","fridge","server","partition","water_dispenser"]:
			var item := prop(kind,origin+Vector2(100,0),.3)
			var target := victim(origin+Vector2(250,0),faction)
			await frames(2)
			var hp: float = item.hp
			var shot := bullet(origin,faction)
			shot._physics_process(.2)
			var label := "%s/%s" % [faction,kind]
			check(is_equal_approx(hp-item.hp,10.0),label+": one normal furniture damage event")
			check(shot.consumed and target.hits == 0, label + ": furniture blocks the rear actor")
			check(is_equal_approx(shot.speed,1500.0) and is_equal_approx(shot.damage,10.0),label+": speed/damage unchanged")
			await cleanup([shot,item,target])
		var first := prop("coffee_table", origin + Vector2(75, 0))
		var second := prop("chair", origin + Vector2(150, 0))
		var rear := victim(origin + Vector2(250, 0), faction)
		await frames(2)
		var first_hp: float = first.hp
		var second_hp: float = second.hp
		var low_shot := bullet(origin, faction)
		for tick in 8:
			low_shot._physics_process(1.0 / 60.0)
		check(low_shot.consumed and low_shot.global_position.x < first.global_position.x, "several flight ticks end at the first low object")
		check(is_equal_approx(first_hp - first.hp, 10.0) and second.hp == second_hp and rear.hits == 0, "only the first object in the line receives damage")
		var middle_shot := bullet(origin, faction, 22.0)
		middle_shot._physics_process(.2)
		check(middle_shot.consumed and first.hp == first_hp - 10.0, "shot above the coffee table causes no false impact")
		check(is_equal_approx(second_hp - second.hp, 10.0) and rear.hits == 0, "the taller chair catches the shot")
		var high_shot := bullet(origin, faction, 32.0)
		high_shot._physics_process(.2)
		check(high_shot.consumed and rear.hits == 1 and is_equal_approx(second_hp - second.hp, 10.0), "a clear path above both props can still hit the actor")
		await cleanup([low_shot, middle_shot, high_shot, first, second, rear])
	var shooter := Shooter.new()
	world.gameplay_world.add_child(shooter)
	shooter.global_position = origin
	for kind in ["coffee_table","cabinet"]:
		var item := prop(kind, origin + Vector2(100, 0))
		await frames(2)
		check(world.is_furniture_shot_path_clear(origin, origin + Vector2(250, 0), shooter) == (kind == "coffee_table"), "AI clearance agrees with the projected muzzle height: " + kind)
		await cleanup([item])
	world.free()
	await frames(3)
	print("OFFICE_LOW_COVER checks=",checks," failures=",failures)
	quit(1 if failures else 0)
