extends SceneTree

const DUNGEON_SCENE = preload("res://scenes/dream/Dream3D_RandomDungeon.tscn")
const PROJECTILE_SCENE = preload("res://scenes/entities/basic_projectile.tscn")

const PROPS := [
	"res://scenes/dream/props/trash_can_01.tscn",
	"res://scenes/dream/props/parcel_box_01.tscn",
	"res://scenes/dream/props/small_table_01.tscn",
	"res://scenes/dream/props/side_table_01.tscn",
	"res://scenes/dream/props/chair.tscn",
	"res://scenes/dream/props/desk.tscn",
	"res://scenes/dream/props/chair_02.tscn",
	"res://scenes/dream/props/floor_lamp_01.tscn",
	"res://scenes/dream/props/office_chair_01.tscn",
	"res://scenes/dream/props/fridge_01.tscn",
	"res://scenes/dream/props/wardrobe_01.tscn",
	"res://scenes/dream/props/filing_cabinet_01.tscn",
	"res://scenes/dream/props/bed_01.tscn",
	"res://scenes/dream/props/storage_cabinet_01.tscn",
]

class RearTarget extends StaticBody2D:
	var hp: float = 100.0
	func _init() -> void:
		add_to_group(&"damageable_props")
		collision_layer = 8
		var d_shape := CollisionShape2D.new()
		var d_box := RectangleShape2D.new()
		d_box.size = Vector2(24.0, 24.0)
		d_shape.shape = d_box
		add_child(d_shape)
	func take_damage(amount: float, _hit_dir: Vector2 = Vector2.ZERO, _force: float = 1.0) -> void:
		hp -= amount
	func is_damage_runtime_active() -> bool:
		return true

var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		print("FAIL: ", message)
	else:
		print("PASS: ", message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	print("=== STARTING FURNITURE PROJECTILE BLOCKING TEST ===")
	var world = DUNGEON_SCENE.instantiate()
	world.generate_on_ready = false
	world.spawn_content = false
	world.persist_profile = false
	world.enable_game_start_cab_exit = false
	root.add_child(world)
	world.set_process(false)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	var start := Vector2(10000, 10000)
	for path in PROPS:
		var prop_scene: PackedScene = load(path)
		var prop: RigidBody2D = prop_scene.instantiate()
		world.furniture_root.add_child(prop)
		prop.global_position = start + Vector2(50, 0)
		prop.freeze = true
		var line_start := Vector2(start.x, prop.get_node("CollisionShape2D").global_position.y)
		var dummy := RearTarget.new()
		world.furniture_root.add_child(dummy)
		dummy.global_position = line_start + Vector2(185, 0)
		await physics_frame
		await physics_frame
		var prop_init_hp: float = prop.hp
		var dummy_init_hp: float = dummy.hp

		var proj = PROJECTILE_SCENE.instantiate()
		world.gameplay_world.add_child(proj)
		proj.global_position = line_start
		proj.setup(Vector2.RIGHT, 15.0, 300.0, 600.0, &"player")
		for tick in 26:
			await physics_frame
		check(prop.hp < prop_init_hp, "%s takes damage" % path.get_file())
		check(dummy.hp == dummy_init_hp, "%s shields the rear target" % path.get_file())
		check(not is_instance_valid(proj) or proj.consumed, "Bullet is consumed on impact with %s" % path.get_file())

		if is_instance_valid(proj):
			proj.queue_free()
		prop.queue_free()
		dummy.queue_free()
		await physics_frame
	world.queue_free()
	await process_frame
	print("FURNITURE PROJECTILE BLOCKING: %d checks, %d failures" % [PROPS.size() * 3, failures.size()])
	quit(0 if failures.is_empty() else 1)
