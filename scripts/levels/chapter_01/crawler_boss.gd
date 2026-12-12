extends StaticBody2D
## The displayed H06 and this gameplay body share one position. Shots use the game's swept projectile path.
signal health_changed(ratio: float)
signal defeated
const SHOT := preload("res://scenes/entities/basic_projectile.tscn")
const RULES := preload("res://scripts/dream/dream_firearm_rules.gd")
const KILL_CREDIT := preload("res://scripts/dream/player_kill_credit.gd")
const STAGGER := preload("res://scripts/entities/enemy_death_stagger.gd")
const BURN := preload("res://scripts/dream/burning_effects.gd")
const ELEMENTAL := preload("res://scripts/dream/elemental_particles_3d.gd")
const ARMOR_DEBRIS := preload("res://scripts/levels/chapter_01/crawler_armor_debris.gd")
const MAX_HEALTH := 160.0
const LEG_FAILURE_HEALTH := .40
const FAILED_LEG_ROOT := &"Leg_L_Front_Root"
const SPARK_HEALTH := .50
const BODY_SPARK_POINTS: Array[Vector3] = [
	Vector3(-.89, .55, .65), Vector3(.89, .55, .65), # Sensor mounts
	Vector3(-.43, .96, -.58), Vector3(.61, 1.08, -.72), # Cannon and launcher
	Vector3(0., .74, -1.35), # Rear cooling outlet
]
const DEATH_BLAST_TIMES: Array[float] = [0.0, .50, 1.08, 1.78]
const DEATH_DURATION := 2.54
const ATTACKS := preload("res://scripts/levels/chapter_01/crawler_attacks.gd")
var current_health := MAX_HEALTH
var dead := false
var death_stagger: STAGGER
var world: Node3D
var model: Node3D
var warning: MeshInstance3D
var ring_material := StandardMaterial3D.new()
var wait := 1.1
var winding := false
var volley := false
var aim := Vector2.ZERO
var return_y := 0.0
var motion: CharacterBody2D
var attacks: ATTACKS
var red_lamp_material: StandardMaterial3D
var _lamp_energy := 0.0
var _lamp_colour := Color.BLACK
var _lamp_fade: Tween
var _upper_body: Node3D
var _armor_debris: ARMOR_DEBRIS
var _spark_time := 0.0
var _last_spark_socket := -1
var _spark_order: Array[int] = []
var _spark_rng := RandomNumberGenerator.new()

func configure(host: Node3D,visual: Node3D,at: Vector2,prepared_effects: ATTACKS.FX = null) -> void:
	world = host
	model = visual
	_upper_body = model.find_child("UpperBody", true, false) as Node3D
	if _upper_body == null: _upper_body = model
	var shell := _upper_body.get_node_or_null("UpperBody_Mesh") as MeshInstance3D
	if is_instance_valid(shell) and shell.mesh != null:
		_armor_debris = ARMOR_DEBRIS.new()
		_armor_debris.name = "H06ArmorFragments"
		_armor_debris.configure(shell)
		world.floor_root.add_child(_armor_debris)
	_spark_rng.randomize()
	_bind_red_lamps()
	position = at*world.CELL_PIXELS
	motion = host.ensure_crawler_motion()
	if is_instance_valid(motion): motion.set_arena(self)
	collision_layer = 0 if is_instance_valid(motion) else 2 | 16
	collision_mask = 0
	add_to_group(&"dream_enemies")
	set_meta(&"dream_room_id",0)
	set_meta(&"content_kind",&"boss")
	if not is_instance_valid(motion):
		var collider := CollisionShape2D.new()
		var hull := CircleShape2D.new()
		hull.radius = 1.5*world.CELL_PIXELS
		collider.shape = hull
		add_child(collider)
	var mesh := TorusMesh.new()
	mesh.inner_radius = 2.3
	mesh.outer_radius = 2.55
	mesh.rings = 36
	mesh.ring_segments = 6
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_material.albedo_color = Color("ff6645")
	warning = MeshInstance3D.new()
	warning.name = "TargetWarning"
	warning.mesh = mesh
	warning.material_override = ring_material
	warning.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.floor_root.add_child(warning)
	warning.hide()
	if world.get_meta(&"h06_boss_patterns",true) and is_instance_valid(motion):
		attacks=ATTACKS.new()
		attacks.configure(self,prepared_effects)

func _bind_red_lamps() -> void:
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh == null: continue
		for surface in mesh.mesh.get_surface_count():
			var original := mesh.get_active_material(surface) as StandardMaterial3D
			if original==null or original.resource_name!="M_Emissive_Red": continue
			if red_lamp_material==null:
				# All four emissive surfaces share one material inside this boss only.
				red_lamp_material = original.duplicate() as StandardMaterial3D
				_lamp_energy = original.emission_energy_multiplier
				_lamp_colour = original.albedo_color
			mesh.set_surface_override_material(surface,red_lamp_material)

func set_stun_lamps(stunned: bool) -> void:
	if not dead: _fade_red_lamps(.18 if stunned else 1.0,.14 if stunned else .19)

func _fade_red_lamps(level: float, seconds: float) -> void:
	if red_lamp_material==null: return
	if _lamp_fade!=null and _lamp_fade.is_valid(): _lamp_fade.kill()
	_lamp_fade = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_lamp_fade.tween_property(red_lamp_material,"emission_energy_multiplier",_lamp_energy*level,seconds)
	_lamp_fade.tween_property(red_lamp_material,"albedo_color",_lamp_colour.darkened(1.0-level),seconds)

func _physics_process(delta: float) -> void:
	if dead or not is_instance_valid(world): return
	if death_stagger != null:
		death_stagger.advance_machine(delta, _move_disabled, _die)
		if not dead: _advance_damage_sparks(delta)
		return
	if world.player.dead: return
	if attacks!=null:
		attacks.advance(delta)
		_advance_damage_sparks(delta)
		return
	var target: Vector2 = world.player.body_collision.global_position/world.CELL_PIXELS
	var origin := Vector2(model.position.x,model.position.z)
	var direction := origin.direction_to(target)
	if is_instance_valid(motion):
		# Move between attacks; planted feet also reposition when turning to face the player.
		var destination := origin
		if not winding and origin.distance_to(target)>5.6:
			destination = origin.move_toward(target,delta*2.3)
			var safe := world.PLAN.ARENA_DECK.grow(-world.PLAN.CRAWLER_RADIUS-.15) as Rect2
			destination = destination.clamp(safe.position,safe.end)
		motion.move_toward_point(Vector3(destination.x,0,destination.y),delta,target)
		position = motion.position
		origin = Vector2(model.position.x,model.position.z)
	else:
		model.rotation.y = lerp_angle(model.rotation.y,atan2(direction.x,direction.y),1.0-exp(-delta*4.0))
		return_y = move_toward(return_y,0,delta*1.9)
		model.position.y = return_y
	_advance_damage_sparks(delta)
	wait -= delta
	if wait > 0: return
	if not winding:
		aim = target
		winding = true
		wait = .8 if volley else 1.05
		warning.position = Vector3(aim.x,.045,aim.y)
		warning.scale = Vector3(.48,.11,.48) if volley else Vector3(1,.16,1)
		warning.show()
	else:
		warning.hide()
		if volley:
			var heading := origin.direction_to(aim)
			for angle: float in [-.14,0.0,.14]:
				var bullet: Node2D = SHOT.instantiate()
				var dir := heading.rotated(angle)
				bullet.position = (origin+dir*1.8)*world.CELL_PIXELS
				RULES.setup_projectile(bullet,dir,12,29*world.CELL_PIXELS,340,&"enemy",self,&"assault_rifle")
				world.add_projectile(bullet,self)
		else:
			return_y = .22
			world.request_camera_impulse(&"heavy",direction)
			world.SFX.play_world_sfx_3d(&"wall_break",Vector3(aim.x,.2,aim.y))
			if target.distance_to(aim)<=2.45:
				world.player.receive_damage(25,&"h06_stomp",aim*world.CELL_PIXELS,direction)
		volley = not volley
		winding = false
		wait = 1.5

func present_projectile_shield_impact(at: Vector2, direction: Vector2, height: float) -> bool:
	return not dead and death_stagger == null and attacks != null and attacks.present_projectile_shield_impact(at, direction, height)

func take_damage(amount: float,hit_at: Vector2=Vector2.ZERO,_force: float=1.0,source: StringName=&"") -> void:
	if dead or amount <= 0: return
	var hit_target: Node = motion if source == &"" and not has_meta(&"last_damage_source") else self
	var hit_player := KILL_CREDIT.player_for_damage(world, source, hit_target, hit_at)
	if attacks != null and death_stagger == null:
		amount *= attacks.damage_factor(hit_at, source)
	var facing := Vector2(sin(model.rotation.y), cos(model.rotation.y))
	if STAGGER.intercept_machine_hit(self, current_health, amount, facing, global_position - hit_at, hit_player, source):
		return
	var previous_health := current_health
	current_health = maxf(0,current_health-amount)
	var ratio := current_health/MAX_HEALTH
	if attacks != null:
		var player_hit := String(source).begins_with("player_") or source in [&"lucille", &"books"]
		attacks.health_changed(ratio, previous_health-current_health if player_hit else 0.0)
	_check_leg_failure(ratio)
	health_changed.emit(ratio)

func _check_leg_failure(ratio: float) -> void:
	if ratio < LEG_FAILURE_HEALTH and is_instance_valid(motion) and motion.disable_leg(FAILED_LEG_ROOT):
		_joint_sparks(motion.gait.disabled_leg, 1.16)
		world.SFX.play_world_sfx_3d(&"wall_break",motion.model.global_position,0.55,32.)
		world.request_camera_impulse(&"heavy",Vector2.LEFT)
		_spark_time = maxf(_spark_time, .18)

func _advance_damage_sparks(delta: float) -> void:
	if current_health >= MAX_HEALTH * SPARK_HEALTH or not model.is_visible_in_tree(): return
	_spark_time -= delta
	if _spark_time > 0.: return
	var legs: Array[Dictionary] = motion.gait.legs if is_instance_valid(motion) else []
	if _spark_order.is_empty():
		_refill_spark_order(legs.size() + BODY_SPARK_POINTS.size())
	_last_spark_socket = _spark_order.pop_back()
	var strength := _spark_rng.randf_range(.51, .88)
	if _last_spark_socket < legs.size():
		_joint_sparks(legs[_last_spark_socket], strength)
	else:
		var local := BODY_SPARK_POINTS[_last_spark_socket - legs.size()]
		var outward := (_upper_body.global_basis * local).slide(Vector3.UP).normalized()
		world._firearm_fx().scrape_metal(_upper_body.to_global(local), outward, strength)
	_spark_time = _spark_rng.randf_range(.16, .47)

func _refill_spark_order(count: int) -> void:
	for index in count:
		_spark_order.append(index)
	for index in range(count - 1, 0, -1):
		var other := _spark_rng.randi_range(0, index)
		var socket := _spark_order[index]
		_spark_order[index] = _spark_order[other]
		_spark_order[other] = socket
	if _spark_order[-1] == _last_spark_socket:
		_spark_order[-1] = _spark_order[0]
		_spark_order[0] = _last_spark_socket

func _joint_sparks(leg: Dictionary, strength: float) -> void:
	if not model.is_visible_in_tree(): return
	var knee: Vector3 = leg.knee.global_position
	var hip: Vector3 = leg.hip.global_position
	var outward := (knee - hip).slide(Vector3.UP).normalized()
	world._firearm_fx().scrape_metal(knee + outward * .19 - Vector3.UP * .06, outward, strength)

func _disarm_for_stagger(remaining: float) -> void:
	current_health = remaining
	winding = false
	warning.hide()
	if attacks != null: attacks.stop()
	_check_leg_failure(remaining / MAX_HEALTH)
	_fade_red_lamps(.18, .15)
	health_changed.emit(remaining / MAX_HEALTH)

func _move_disabled(step: Vector2, delta: float) -> void:
	var at := Vector2(model.position.x, model.position.z)
	var next: Vector2 = at + step / float(world.CELL_PIXELS)
	var slump := death_stagger.sag()
	var lean := Vector3(.13 * slump, .28 * slump, .11 * death_stagger.sway() + .12 * slump)
	if is_instance_valid(motion):
		if motion.jump == motion.Jump.FLIGHT:
			motion.advance_jump(delta)
		else:
			if motion.jump != motion.Jump.NONE: motion.settle_defeat_jump()
			motion.move_toward_point(Vector3(next.x, 0.0, next.y), delta, at, lean)
		position = motion.position
	else:
		model.position = Vector3(next.x, -lean.y, next.y)
		model.rotation.x = lean.x
		model.rotation.z = lean.z
		position = next * world.CELL_PIXELS

func _die(killer: Node) -> void:
	if dead: return
	dead = true
	death_stagger = null
	current_health = 0.0
	KILL_CREDIT.award(killer)
	health_changed.emit(0.0)
	_fade_red_lamps(.035,.32)
	if attacks!=null:attacks.stop()
	if is_instance_valid(motion):
		motion.begin_wreck()
	collision_layer = 0
	# A stagger can release the active telegraph before the final collapse.
	if is_instance_valid(warning):
		warning.hide()
	remove_from_group(&"dream_enemies")
	_play_death()

func _play_death() -> void:
	var effects: ELEMENTAL = BURN.install(world).effects
	var first_joint := _upper_body
	var first_offset := BODY_SPARK_POINTS[1]
	if is_instance_valid(motion) and not motion.gait.legs.is_empty():
		var leg: Dictionary = motion.gait.legs[0]
		first_joint = leg.knee
		first_offset = Vector3.ZERO
	var floor_y: float = motion.support_height if is_instance_valid(motion) else 0.
	# Pose components are pitch, suspension compression, roll and contact blend.
	var start := Vector4(model.rotation.x, floor_y - model.position.y, model.rotation.z, 0.)
	var buckle := Vector4(.10, .15, -.12, 1.)
	var sag := Vector4(.13, .22, -.17, 1.)
	var jam := Vector4(.15, .28, -.21, 1.)
	var kick := Vector4(.04, .14, -.13, 1.)
	var wreck := Vector4(.16, .34, -.25, 1.)
	var sequence := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	sequence.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	sequence.tween_callback(_death_blast.bind(effects, first_joint, first_offset, .54))
	sequence.tween_method(_pose_wreck, start, buckle, DEATH_BLAST_TIMES[1])
	sequence.tween_callback(_death_blast.bind(effects, _upper_body, BODY_SPARK_POINTS[0], .72))
	sequence.tween_method(_pose_wreck, buckle, sag, DEATH_BLAST_TIMES[2] - DEATH_BLAST_TIMES[1])
	sequence.tween_callback(_death_blast.bind(effects, _upper_body, BODY_SPARK_POINTS[3], .88))
	sequence.tween_method(_pose_wreck, sag, jam, DEATH_BLAST_TIMES[3] - DEATH_BLAST_TIMES[2])
	if attacks != null:
		var pod := attacks.rig.pod
		sequence.parallel().tween_property(pod, "rotation:x", pod.rotation.x + .33, .22)
	var cover_rest := attacks.rig.lid_rest if attacks != null else _upper_body.position
	var cover_lift := cover_rest + Vector3(.09, .43, -.10)
	cover_lift.y = maxf(cover_lift.y, _upper_body.position.y + .10)
	sequence.tween_callback(_death_blast.bind(effects, _upper_body, Vector3(.01, .80, .13), 1.80, true))
	sequence.tween_method(_pose_wreck, jam, kick, .09)
	if _upper_body != model:
		sequence.parallel().tween_property(_upper_body, "position", cover_lift, .09)
	sequence.tween_method(_pose_wreck, kick, wreck, .40).set_ease(Tween.EASE_IN)
	if _upper_body != model:
		sequence.parallel().tween_property(_upper_body, "position", cover_rest + Vector3(.15, .14, -.15), .34).set_ease(Tween.EASE_IN)
		sequence.parallel().tween_property(_upper_body, "rotation:z", _upper_body.rotation.z + .16, .34)
	sequence.tween_interval(DEATH_DURATION - DEATH_BLAST_TIMES[3] - .09 - .40)
	sequence.tween_callback(defeated.emit)

func _pose_wreck(pose: Vector4) -> void:
	if is_instance_valid(motion):
		motion.pose_wreck(pose)
	else:
		model.position.y = -pose.y
		model.rotation.x = pose.x
		model.rotation.z = pose.z

func _death_blast(effects: ELEMENTAL, part: Node3D, offset: Vector3, strength: float, core := false) -> void:
	var at := part.to_global(offset)
	var local := effects.to_local(at)
	effects.explode(local, strength, true)
	world.SFX.play_world_sfx_3d(&"explosion", at, 22. if core else lerpf(8., 15., strength), 48.)
	if core:
		_fade_red_lamps(.008, .16)
		world.request_camera_impulse(&"heavy")
		effects.emit_fire(local, .64, .26)
		if is_instance_valid(_armor_debris): _armor_debris.eject(at)
	else:
		world.request_camera_impulse(&"small")

func _exit_tree() -> void:
	if attacks!=null:attacks.stop()
