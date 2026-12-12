extends "res://tests/h06_crawler_chapter_test.gd"
const PATTERNS := preload("res://scripts/levels/chapter_01/crawler_attacks.gd")
const BURN := preload("res://scripts/dream/burning_effects.gd")
const PLAYER_SHOT := preload("res://scenes/entities/basic_projectile.tscn")
const RULES := preload("res://scripts/dream/dream_firearm_rules.gd")
var director: PATTERNS
var log_events: Array[Dictionary] = []
var peak := 0.0

func events(kind: StringName) -> Array[Dictionary]:
	return log_events.filter(func(row:Dictionary):return row.kind==kind)

func tick(count: int = 1) -> void:
	for i in count:
		director.advance(1./60)
		peak=maxf(peak,world.blockout.mech.position.y)
		world._frame_encounter(world._feet(),1./60,null)
		world._update_camera_and_actor_projection(1./60)
		await physics_frame

func finish(limit: int = 1000) -> bool:
	for i in limit:
		if director.state==PATTERNS.State.RECOVER:return true
		await tick()
	print("ATTACK_NOT_FINISHED ",director.attack," state=",director.state," age=",director.age," spin=",director.spin_progress)
	return false

func reset_case(at: Vector2 = PLAN.BOSS_MARK+Vector2(0,7.6)) -> void:
	log_events.clear()
	director.cancel_projectiles()
	director.rig.reset()
	world.crawler_motion.teleport(BOSS_MARK_3D,0)
	world.crawler_motion.set_arena(world.boss)
	world._place_feet(at)
	world.player.maximum_health=1000
	world.player.current_health=1000
	world.player.invulnerability_left=0
	world.player.dash_invulnerability_left=0
	world.player.helmet_equipped=false
	world.player.movement_enabled=false
	world.player.set_scripted_locomotion(Vector2.ZERO,0)
	director.state=PATTERNS.State.REST
	director.wait=1000
	director.stomp_cooldown=0
	director.practice_single=false
	peak=0

func shot_at(from: Vector2, at: Vector2) -> WeakRef:
	var shot: Node2D = PLAYER_SHOT.instantiate()
	shot.position = from*32.
	RULES.setup_projectile(shot, from.direction_to(at), 9., 30.*32., 29.*32., &"player", world.player, &"assault_rifle")
	world.add_projectile(shot, world.player)
	return weakref(shot)

func facing_error() -> float:
	var bearing := director.origin().direction_to(director.player_at())
	return absf(director._forward(director.motion.model.rotation.y).angle_to(bearing))

func check_footwork() -> void:
	reset_case(PLAN.BOSS_MARK + Vector2.DOWN * 7.6)
	await tick(45)
	check(absf(director.origin().x-PLAN.BOSS_MARK.x) > 1. and facing_error() < deg_to_rad(12.),
		"H06 travels sideways on its feet with the player in front")

	reset_case(PLAN.BOSS_MARK + Vector2.DOWN * 3.6)
	director.stomp_cooldown = 4.
	await tick(36)
	check(director.origin().y < PLAN.BOSS_MARK.y-.65 and facing_error() < deg_to_rad(16.),
		"inside the firing distance a recovering foot backs away while the nose tracks the player")

	reset_case(PLAN.BOSS_MARK + Vector2.DOWN * 7.2)
	var max_angle := 0.
	for frame in 156:
		var bearing := Vector2.DOWN.rotated(2.55 * frame / 155.)
		world._place_feet(PLAN.BOSS_MARK + bearing * 7.2)
		await tick()
		max_angle = maxf(max_angle, facing_error())
	check(max_angle < deg_to_rad(55.), "a runner circling 146 degrees cannot walk around an idle chassis to its tail")
	print("H06_ORBIT_MAX_ANGLE ", rad_to_deg(max_angle))

	reset_case(PLAN.BOSS_MARK - Vector2(.7,6.8))
	director.next_attack = PATTERNS.Attack.CHARGE
	director.wait = 0.
	await tick()
	check(director.state==PATTERNS.State.REST and facing_error()>deg_to_rad(135.),
		"a sudden rear flank earns a real opening and the crawler starts turning before announcing its charge")
	for i in 125:
		await tick()
		if director.state==PATTERNS.State.ACTIVE: break
	var locked := director.heading
	var yaw_at_launch := director.motion.model.rotation.y
	check(director.state==PATTERNS.State.ACTIVE and director._forward(yaw_at_launch).dot(locked)>.80,
		"a forward charge does not launch tail first after a flank")
	world._place_feet(director.origin() - locked.orthogonal()*6.)
	await tick(6)
	check(director.heading.is_equal_approx(locked),"crossing the announced charge leaves its lane locked")

	reset_case()
	director.orbit_side = 1.
	var deck := director._arena_inset(PLAN.CRAWLER_RADIUS)
	var edge := PLAN.BOSS_MARK
	var outward := Vector2.DOWN.orthogonal().x
	edge.x = deck.end.x-.18 if outward>0. else deck.position.x+.18
	director.motion.teleport(Vector3(edge.x,0.,edge.y),0.)
	world._place_feet(edge+Vector2.DOWN*7.6)
	await tick(55)
	check(director.orbit_side<0. and (edge.x-director.origin().x)*outward>1. and deck.has_point(director.origin()),
		"the crawler reverses the arc before the rail and continues back onto the deck")

func check_barrage() -> void:
	var arena := PLAN.ARENA_DECK
	reset_case(Vector2(48.6,arena.position.y+arena.size.y/3.))
	director.begin(PATTERNS.Attack.BARRAGE)
	var rows := director.fx.salvo_rows
	var across_arena := rows.size()==3
	for row: MeshInstance3D in rows:
		var half: Vector2 = (row.material_override as ShaderMaterial).get_shader_parameter("half_size")
		across_arena = across_arena and row.visible and is_equal_approx(half.y*2,arena.size.x)
	check(across_arena and rows[0].position.z<rows[1].position.z and rows[1].position.z<rows[2].position.z,"all three marked rows span the full width of the real room")
	var maximum_in_flight := 0
	var gap_safe := false
	var moved_into_row := false
	for i in 180:
		await tick()
		maximum_in_flight=maxi(maximum_in_flight,director.rockets.size())
		var landed := events(&"barrage_row_impact").size()
		if landed==1 and not moved_into_row:
			gap_safe=world.player.current_health==1000
			world._place_feet(Vector2(48.6,arena.get_center().y))
			moved_into_row=true
		if landed==3:break
	var launches := events(&"barrage_row_fired")
	var impacts := events(&"barrage_row_impact")
	var correct_rows := launches.size()==3 and impacts.size()==3
	if correct_rows:
		for i in 3:
			correct_rows = correct_rows and launches[i].data.count==6 and impacts[i].data.row==i
			correct_rows = correct_rows and absf(impacts[i].data.time-launches[i].data.time-.72)<.025
	check(correct_rows and maximum_in_flight==18,"three fast six-round waves fly directly and strike from the back of the arena to the front")
	check(gap_safe and is_equal_approx(world.player.current_health,982.),"the gap is safe and standing in a marked row takes a single hit")
	check(rows.all(func(row:MeshInstance3D):return not row.visible) and director.rockets.is_empty(),"each row warning expires at impact and releases all projectile slots")
	var winds := events(&"windup")
	check(correct_rows and winds.size()>=2 and winds[1].data.time<impacts[-1].data.time,"full-room barrage also overlaps the next attack")
	await photograph("barrage-aftermath")

func check_leg_failure() -> void:
	reset_case()
	var boss = world.boss
	var gait = director.motion.gait
	var threshold: float = boss.MAX_HEALTH * boss.LEG_FAILURE_HEALTH
	boss.take_damage(boss.current_health - threshold)
	check(gait.disabled_leg.is_empty(), "the joints stay powered at the low-health threshold")
	var foot: Vector3 = gait.legs[0].ankle.global_position
	world._place_feet(Vector2(foot.x, foot.z))
	check(director.begin(PATTERNS.Attack.STOMP) and gait.legs[director.stomp_leg].root.name == boss.FAILED_LEG_ROOT,
		"the healthy front leg can begin a stomp before it fails")
	await tick(4)
	boss.take_damage(.25)
	var locked_leg: Dictionary = gait.disabled_leg
	var spark_fx = world._firearm_fx()
	var fresh := 0
	if not locked_leg.is_empty():
		var knee: Vector3 = locked_leg.knee.global_position
		for particle in spark_fx._hot_particles:
			if particle.style == spark_fx.SPARK and particle.age < .025 and particle.origin.distance_to(knee) < .35:
				fresh += 1
	check(not locked_leg.is_empty() and locked_leg.root.name == boss.FAILED_LEG_ROOT and fresh >= 6
		and not director.motion.disable_leg(&"Leg_R_Rear_Root"),
		"dropping below the threshold jams one knee with a spark and rejects a second leg failure")
	await tick()
	check(director.state == PATTERNS.State.RECOVER and events(&"stomp_impact").is_empty(),
		"a leg that fails during a stomp cancels the impact and clears the warning")
	await frames(18)
	reset_case(PLAN.BOSS_MARK + Vector2.DOWN * 8.1)
	director.practice_single = true
	var start := director.origin()
	var steps: int = gait.total_steps
	var locked := true
	var largest_roll := 0.0
	for frame in 55:
		await tick()
		largest_roll = maxf(largest_roll, absf(boss.model.rotation.z))
		if not locked_leg.is_empty():
			var local: Vector3 = boss.model.to_local(locked_leg.ankle.global_position)
			locked = locked and not locked_leg.swing and local.distance_to(locked_leg.disabled_to) < .035
	var active: Array = gait.legs.filter(func(leg: Dictionary) -> bool: return not leg.disabled)
	check(active.size() == 5 and locked and director.origin().distance_to(start) > 1.3
		and gait.total_steps > steps + 2 and largest_roll > .035,
		"five legs keep stepping while the jammed leg stays fixed to the swaying chassis")
	var healthy := 3
	foot = gait.legs[healthy].ankle.global_position
	world._place_feet(Vector2(foot.x, foot.z))
	check(director.begin(PATTERNS.Attack.STOMP) and not gait.legs[director.stomp_leg].disabled,
		"subsequent stomps pick a working leg")
	check(await finish(48) and events(&"stomp_impact").size() == 1,
		"a working leg still completes the warned stomp")
	reset_case()
	director.practice_single = true
	director.begin(PATTERNS.Attack.SLAM)
	var saw_flight := false
	var passive_in_flight := true
	for frame in 180:
		await tick()
		if director.motion.jump == MOTION.Jump.FLIGHT:
			saw_flight = true
			passive_in_flight = passive_in_flight and not locked_leg.is_empty() and not locked_leg.swing
		if director.state == PATTERNS.State.RECOVER: break
	check(saw_flight and passive_in_flight and director.state == PATTERNS.State.RECOVER,
		"slam and landing keep the jammed leg out of the active pose")

func check_death_sequence() -> void:
	var boss = world.boss
	var pool: Node3D = BURN.install(world).effects.explosion
	# A busy fight can leave all eight slots occupied when the kill lands.
	for slot in pool.LIMIT - pool.bursts.size():
		pool.emit(Vector3(-40., 0., 40.), .25)
	var last_serial: int = pool.serial
	var blasts: Array[float] = []
	var ages: Array[float] = []
	var kill_signals := [0]
	var no_collisions := true
	var armor: Node3D = boss._armor_debris
	var first_plate_positions: Array[Vector3] = []
	var early_fragments := false
	var clad_plates := true
	var plate_spread := 0.
	var floor_clear := true
	var effects_ref: WeakRef = weakref(director.fx)
	boss.defeated.connect(func(): kill_signals[0] += 1)
	world.enemy_death_stagger_chance = 1.0
	boss.take_damage(10000.)
	check(not boss.dead and director.stopped, "a disabling hit cancels the salvo before a kill is awarded")
	director.motion.take_damage(.1)
	boss.take_damage(100.)
	for frame in ceili((boss.DEATH_DURATION + .12) * Engine.physics_ticks_per_second):
		await physics_frame
		no_collisions = no_collisions and director.motion.collision_layer == 0 and boss.collision_layer == 0
		for leg: Dictionary in director.motion.gait.legs:
			var foot: MeshInstance3D = leg.foot
			floor_clear = floor_clear and (foot.global_transform * foot.get_aabb()).position.y >= -.003
		if pool.serial > last_serial:
			blasts.append(pool.bursts[-1].strength)
			ages.append(float(frame) / Engine.physics_ticks_per_second)
			last_serial = pool.serial
		if is_instance_valid(armor) and armor.get_child_count() > 0:
			early_fragments = early_fragments or blasts.size() < 4
			for piece: MeshInstance3D in armor.get_children():
				var index := piece.get_index()
				if first_plate_positions.size() <= index:
					first_plate_positions.append(piece.position)
					clad_plates = clad_plates and piece.mesh.get_surface_count() == 2
				else:
					plate_spread = maxf(plate_spread, piece.position.distance_to(first_plate_positions[index]))
		if frame == 4:
			check(boss.dead and effects_ref.get_ref() == null and world.stage == CHAPTER.Stage.BOSS,
				"the kill stops the salvo immediately and keeps the fight camera for the wreck")
	var paced: bool = ages.size() == boss.DEATH_BLAST_TIMES.size()
	for index in ages.size():
		paced = paced and absf(ages[index] - boss.DEATH_BLAST_TIMES[index]) < .07
		if index > 0: paced = paced and ages[index] - ages[index - 1] > .42
	check(blasts == [.54, .72, .88, 1.80] and paced, "all four increasingly strong blasts play in order, even with a full pool")
	check(floor_clear, "the disabled and working feet stay above the deck throughout the collapse")
	check(not early_fragments and clad_plates and first_plate_positions.size() >= 6 and plate_spread > 2.,
		"the core blast alone throws painted armor plates clear of the chassis")
	check(world.stage == CHAPTER.Stage.EXIT and kill_signals[0] == 1 and no_collisions,
		"the collapsed wreck stays non-colliding and sends one lift arrival after the blasts")

func run() -> void:
	preload("res://tests/support/background_gpu.gd").start(self)
	evidence=OS.get_environment("FORKLIFT_EVIDENCE")
	create_timer(100).timeout.connect(func():push_error("H06_BOSS_ATTACK_TIMEOUT");quit(2))
	await open_motion_chapter(CHAPTER.Save.ARENA)
	world.blockout.mech.show()
	world.crawler_motion.teleport(BOSS_MARK_3D,0)
	world.stage=CHAPTER.Stage.BOSS
	world._begin_crawler_boss()
	world.boss.set_physics_process(false)
	world.crawler_motion.set_physics_process(false)
	director=world.boss.attacks
	check(director!=null,"combat director runs in the actual elevator arena")
	director.event.connect(func(kind:StringName,data:Dictionary):log_events.append({"kind":kind,"data":data.duplicate(true)}))
	var wall:=StaticBody2D.new()
	wall.name="CannonTestWall"
	wall.collision_layer=4
	wall.collision_mask=0
	wall.set_meta(&"shot_height_pixels",2.4*MOTION.PIXELS)
	wall.position=(PLAN.BOSS_MARK+Vector2(0,6.))*32
	var collision:=CollisionShape2D.new()
	var box:=RectangleShape2D.new()
	box.size=Vector2(8,.4)*32
	collision.shape=box
	wall.add_child(collision)
	world.collision_root.add_child(wall)
	reset_case()
	await frames(2)
	var before_shot := director.origin()
	director.begin(PATTERNS.Attack.CANNON)
	var recoil:=false
	var muzzle_lit := false
	for i in 180:
		await tick()
		if director.fx.flash_light.visible:
			muzzle_lit = muzzle_lit or director.fx.flash_light.global_position.distance_to(director.rig.cannon_muzzle())<1.3
		recoil=recoil or director.rig.barrel.position.z<director.rig.barrel_rest.z-.10
		if director.state==PATTERNS.State.RECOVER:break
	check(events(&"cannon_fired").size()==1 and recoil,"cannon firing drives the actual imported barrel backward and recovers")
	check(muzzle_lit,"the cannon pulse lights the world around the recoiling muzzle")
	var body_kick := (before_shot-director.origin()).dot(director.shell_direction)
	check(body_kick>.30 and body_kick<.91 and director.motion.position.distance_to(director.origin()*MOTION.PIXELS)<.01,"the cannon kicks the real collision body backward with its mesh")
	print("H06_CANNON_KICK_METRES ",body_kick)
	var impacts:=events(&"cannon_impact")
	check(impacts.size()==1 and impacts[0].data.collider=="CannonTestWall" and absf((impacts[0].data.at as Vector2).y-PLAN.BOSS_MARK.y-5.80)<.08,"straight shell uses a real swept wall hit before exploding")
	check(world.player.current_health==1000,"wall blocks blast damage to the nearby player on its far side")
	await photograph("cannon-impact")
	reset_case()
	director.begin(PATTERNS.Attack.CANNON)
	for i in 100:
		if director.state==PATTERNS.State.ACTIVE:break
		await tick()
	var near_wall_origin := director.origin()
	var rear_foot_z := near_wall_origin.y
	for leg: Dictionary in director.motion.gait.legs:
		rear_foot_z=minf(rear_foot_z,leg.ankle.global_position.z)
	var rear_wall:=StaticBody2D.new()
	rear_wall.collision_layer=4
	var wall_edge := rear_foot_z-.48
	rear_wall.position=Vector2(38,wall_edge-.10)*MOTION.PIXELS
	var rear_shape:=CollisionShape2D.new()
	var rear_box:=RectangleShape2D.new()
	rear_box.size=Vector2(12,.20)*MOTION.PIXELS
	rear_shape.shape=rear_box
	rear_wall.add_child(rear_shape)
	world.collision_root.add_child(rear_wall)
	await frames(2)
	var rear_limit := 999.0
	for i in 40:
		if director.state==PATTERNS.State.RECOVER:break
		await tick()
		for leg: Dictionary in director.motion.gait.legs:
			rear_limit=minf(rear_limit,leg.ankle.global_position.z-.42)
	var wall_kick := (near_wall_origin-director.origin()).dot(director.shell_direction)
	print("H06_BLOCKED_KICK ",wall_kick," wall clearance=",rear_limit-wall_edge)
	check(director.state==PATTERNS.State.RECOVER and wall_kick<body_kick-.16 and rear_limit>=wall_edge-.05,"the recoil loses travel against the back wall and keeps the feet out of it")
	rear_wall.queue_free()
	await frames(2)
	world._clear_muzzle_and_burning_vfx()
	reset_case()
	director.begin(PATTERNS.Attack.LASER)
	var angular_steps: Array[float] = []
	var initial_yaw: float = world.blockout.mech.rotation.y
	var initial_position := director.origin()
	var max_body_yaw := 0.
	var max_body_shift := 0.
	var has_active_warning := false
	var seen_open_emitter := false
	var cover_lit := false
	var beam_matches_sweep := true
	var charge_start := 0.
	var charge_end := INF
	var charge_captured := false
	var charge_cleared := true
	var frames_of_laser: Array[Image] = []
	var record_laser := OS.get_environment("H06_RECORD_LASER")=="1"
	for i in 150:
		if director.state==PATTERNS.State.RECOVER:break
		var was_active := director.state==PATTERNS.State.ACTIVE
		var previous := director.spin_progress
		await tick()
		max_body_yaw=maxf(max_body_yaw,absf(angle_difference(initial_yaw,world.blockout.mech.rotation.y)))
		max_body_shift=maxf(max_body_shift,initial_position.distance_to(director.origin()))
		if director.state==PATTERNS.State.WINDUP and director.fx.charge_streams.visible:
			var source := director.fx.charge_ports.multimesh.get_instance_transform(0).origin
			var stream := director.fx.charge_streams.multimesh.get_instance_transform(0).origin
			charge_start = maxf(charge_start,stream.distance_to(source))
			charge_end = minf(charge_end,stream.distance_to(source))
			if not charge_captured and director.age>=.27:
				charge_captured = true
				await photograph("laser-charge")
		if was_active:
			angular_steps.append(director.spin_progress-previous)
			has_active_warning = has_active_warning or director.fx.lane.visible
			charge_cleared = charge_cleared and not director.fx.charge_streams.visible and not director.fx.charge_ports.visible
			if director.fx.beam.visible:
				var endpoint: OmniLight3D = world.blockout.inclined_lift._laser_wall_lights[0]
				if endpoint.visible and endpoint.light_cull_mask==1:
					cover_lit = cover_lit or absf(endpoint.position.z-PLAN.BOSS_MARK.y-5.48)<.09
				seen_open_emitter = seen_open_emitter or (director.rig.lid_open>.99 and director.fx.core.visible and director.fx.charge_light.visible)
				var laser_axis := director.fx.beam.basis.y.normalized()
				var angle := atan2(laser_axis.x,laser_axis.z)
				beam_matches_sweep = beam_matches_sweep and absf(angle_difference(angle,initial_yaw+director.spin_progress))<.02
	var spins := events(&"laser_complete")
	check(charge_captured and charge_start>3.7 and charge_end<.31 and charge_cleared,
		"red energy contracts into the actual port and clears when the beam starts")
	check(spins.size()==1 and spins[0].data.duration<=.57 and absf(spins[0].data.rotation-TAU)<.02,"single beam sweeps the full circle in under .57 seconds")
	check(angular_steps.size()>29 and angular_steps[27]>angular_steps[15] and angular_steps[15]>angular_steps[4],"fast laser sweep still accelerates")
	check(seen_open_emitter and beam_matches_sweep and max_body_shift<.01 and max_body_yaw<.01,"canopy opens and the actual beam rotates with the chassis held in place")
	print("H06_SINGLE_SWEEP ",spins," yaw drift=",max_body_yaw," shift=",max_body_shift)
	check(not has_active_warning,"ground range is hidden throughout the active laser rotation")
	check(cover_lit,"the sweep lights the near face of tall cover where the beam stops")
	check(world.player.current_health==1000,"laser stops at the wall and cannot damage the player behind it")
	check(not director.fx.beam.visible and not director.fx.lane.visible and not director.fx.charge_light.visible,
		"laser, pool of light and ground warning disappear after the attack")
	reset_case()
	director.begin(PATTERNS.Attack.CHARGE)
	await finish(120)
	var steel_hits := events(&"charge_wall_impact")
	check(steel_hits.size()==1 and steel_hits[0].data.force>.35 and steel_hits[0].data.force<=1.
		and is_equal_approx(steel_hits[0].data.force,steel_hits[0].data.speed/14.) and (steel_hits[0].data.normal as Vector2).y<-.9
		and absf((steel_hits[0].data.at as Vector2).y-PLAN.BOSS_MARK.y-5.8)<.09,
		"a head-on ram strikes the near steel surface once with its measured normal")
	check(director.ram_force>.35 and world.blockout.inclined_lift._shudder_duration>0.,
		"the planted legs compress and the elevator responds to the same impact")
	await tick(16)
	check(is_zero_approx(director.ram_force) and not director.fx.flash_light.visible,
		"the chassis settles and the brief contact light fades")
	wall.queue_free()
	await frames(3)
	if record_laser:
		reset_case()
		director.begin(PATTERNS.Attack.LASER)
		for i in 45:
			await tick(2)
			await RenderingServer.frame_post_draw
			frames_of_laser.append(display.world_viewport.get_texture().get_image())
			if director.state==PATTERNS.State.RECOVER and director.age>.12: break
	reset_case(PLAN.BOSS_MARK+Vector2(0,10.))
	director.begin(PATTERNS.Attack.MISSILES)
	var positions:Array[float]=[10.,8.,11.,7.3,9.,5.5]
	var max_elevation:=0.
	var previous_points := {}
	var continuous_flight := true
	var independent_warning := false
	for i in 400:
		if director.state==PATTERNS.State.WINDUP and director.attack==PATTERNS.Attack.MISSILES:
			var next:=mini(5,director.targets.size())
			world._place_feet(PLAN.BOSS_MARK+Vector2(0,positions[next]))
		await tick()
		max_elevation=maxf(max_elevation,director.rig.elevation)
		for flight: PATTERNS.Rocket in director.rockets:
			var point: Vector3=director.fx.missiles[flight.slot].position
			var id := flight.get_instance_id()
			if previous_points.has(id):continuous_flight=continuous_flight and point.distance_to(previous_points[id])>.008
			previous_points[id]=point
			if director.attack != PATTERNS.Attack.MISSILES:
				independent_warning=independent_warning or director.fx.marks[flight.marker].visible
		if events(&"missile_impact").size()==6:break
	var locks := events(&"lock")
	var launches := events(&"missile_launched")
	check(locks.size()==6 and launches.size()==6 and events(&"missile_impact").size()==6,"exactly six player locks, launches and impacts complete")
	var interleaved := locks.size()==6 and launches.size()==6
	if interleaved:
		for i in 5:interleaved = interleaved and launches[i].data.time < locks[i+1].data.time
	check(interleaved,"each of the first five missiles is already airborne before the next lock marker appears")
	check(max_elevation>.99 and events(&"missile_launched").all(func(row:Dictionary):return row.data.elevation>.99),"launcher is physically raised before the first missile leaves a tube")
	var hits:=events(&"missile_impact")
	check(continuous_flight and hits.size()==6 and hits.all(func(row:Dictionary):return row.data.flight<.805),"a continuous arc hits each lock in under .81 seconds with no holding phase")
	check(launches.size()==6 and hits.size()==6 and hits.all(func(row:Dictionary):return row.data.at==launches[row.data.index].data.target),"missiles hit the recorded locks instead of continuing to track the player")
	var next_windup := events(&"windup").filter(func(row:Dictionary):return row.data.attack!=&"missiles")
	check(independent_warning and hits.size()==6 and not next_windup.is_empty() and next_windup[0].data.time<hits[-1].data.time,"the next attack starts before impact and preserves the outstanding missile warning")
	await photograph("missile-aftermath")
	await check_barrage()
	reset_case(PLAN.BOSS_MARK+Vector2(5.5,-.5))
	director.begin(PATTERNS.Attack.SLAM)
	var windup_time := director.elapsed
	var saw_flight := false
	var valid_range := false
	var peak_time := 0.
	for i in 140:
		await tick()
		if world.crawler_motion.jump==MOTION.Jump.FLIGHT:
			saw_flight=true
			peak_time=director.elapsed-windup_time
			var mark_material := director.fx.marks[0].material_override as ShaderMaterial
			var half: Vector2 = mark_material.get_shader_parameter("half_size")
			valid_range = is_equal_approx(half.x,4.6)
			world._place_feet(director.aim+Vector2.UP*3.5)
			break
	check(await finish(400),"charged jump runs through impact suspension recovery")
	check(saw_flight and peak_time<=.86 and valid_range,"combat takeoff is approximately half as long and the radius display is widened to 4.6 metres")
	check(absf(director.origin().x-38)>3.5,"the real jump can land laterally without turning the chassis first")
	check(peak>2.5 and events(&"slam_impact").size()==1,"big jump gains actual height and only damages on its single landing impact")
	check(director.fx.smoke_bursts>0 and world.player.current_health<1000,"larger landing attack damages a player 3.5 metres away and emits smoke")
	check(world.crawler_motion.gait.debug_state().all(func(row:Dictionary):return row.error<.035),"slam leaves the original six legs connected after landing")
	await photograph("slam-landing")
	reset_case(PLAN.BOSS_MARK+Vector2(0,10.3))
	director.begin(PATTERNS.Attack.CHARGE)
	var hp:float=world.player.current_health
	check(await finish(260),"charged rush completes and returns to a punishable recovery")
	check(events(&"charge_contact").size()==1 and world.player.current_health<hp,"rush uses actual player collision and applies one contact hit")
	check(director.charge_distance>4.0,"rush covers real ground at substantially more than the idle walking pace")
	check(events(&"charge_started").size()==1 and events(&"charge_started")[0].data.time-events(&"windup")[0].data.time<=.524,"charge starts in approximately half a second")
	await photograph("charge-contact")
	var lane_start := PLAN.BOSS_MARK-Vector2(7.,0.)
	reset_case(lane_start+Vector2(11.,0.))
	director.motion.teleport(Vector3(lane_start.x,0.,lane_start.y),PI*.5)
	director.begin(PATTERNS.Attack.CHARGE)
	while director.state==PATTERNS.State.WINDUP: await tick()
	world._place_feet(lane_start+Vector2(8.,6.))
	await finish(140)
	var misses := events(&"charge_finished")
	check(misses.size()==1 and not misses[0].data.blocked and events(&"charge_wall_impact").is_empty()
		and not director.fx.flash_light.visible,"dodging an open-lane charge makes no steel impact at its range limit")
	reset_case(PLAN.BOSS_MARK+Vector2(2.8,3.2))
	await tick(2)
	check(director.attack==PATTERNS.Attack.STOMP and director.state==PATTERNS.State.WINDUP,"getting close during a ready period triggers a single-foot stomp")
	var lifted := 0.
	for i in 30:
		if director.state==PATTERNS.State.RECOVER:break
		await tick()
		if director.stomp_leg>=0:
			lifted = maxf(lifted,world.crawler_motion.gait.legs[director.stomp_leg].ankle.global_position.y)
	check(lifted>.7 and events(&"stomp_impact").size()==1 and world.player.current_health<1000,"selected foot visibly lifts, plants and damages at its actual contact point")
	await check_footwork()
	reset_case(PLAN.BOSS_MARK+Vector2(0,9.1))
	world.player.critical_chance=0.0
	var boss_hp: float=world.boss.current_health
	var front := PLAN.BOSS_MARK+Vector2(0,8.5)
	var rear := PLAN.BOSS_MARK-Vector2(0,5.7)
	shot_at(front,PLAN.BOSS_MARK)
	shot_at(PLAN.BOSS_MARK+Vector2(7,0),PLAN.BOSS_MARK)
	for i in 38: await physics_frame
	check(not director.fx.shield.is_shield_active() and events(&"shield_block").is_empty(),"full-health H06 has no active shield")
	check(is_equal_approx(world.boss.current_health,boss_hp-1.8),"a real nine-damage shot to either front or side inflicts exactly one tenth damage")
	boss_hp=world.boss.current_health
	world._place_feet(rear)
	for i in 36:
		world._frame_encounter(world._feet(),1./60,null)
		world._update_camera_and_actor_projection(1./60)
		await physics_frame
	shot_at(rear,PLAN.BOSS_MARK)
	for i in 28: await physics_frame
	print("H06_REAR_HIT hp=",world.boss.current_health," before=",boss_hp," blocked=",events(&"shield_block").size())
	check(is_equal_approx(world.boss.current_health,boss_hp-9.),"a real swept shot through the rear grille inflicts full damage")
	var shield_at: float = world.boss.MAX_HEALTH*PATTERNS.SHIELD_HEALTH
	world.boss.take_damage(world.boss.current_health-shield_at-.01)
	check(not director.fx.shield.is_shield_active(),"the shield stays off above two thirds health")
	world.boss.take_damage(world.boss.current_health-shield_at)
	check(director.fx.shield.is_shield_active() and not director.burst_pending,
		"the blue field activates at exactly two thirds health before the separate laser phase")
	world.boss.take_damage(world.boss.current_health-80.)
	check(not director.burst_pending and director.fx.shield.is_shield_active(),
		"exactly half health keeps the laser phase pending and the shield on")
	world.boss.take_damage(1.)
	check(director.burst_pending and director.fx.shield.is_shield_active(),"crossing below half health still arms the six-beam attack")
	var shield = director.fx.shield
	var record_shield := OS.get_environment("H06_RECORD_SHIELD")=="1"
	world._place_feet(front+Vector2(0,.1))
	for i in 26:
		world._frame_encounter(world._feet(),1./60,null)
		world._update_camera_and_actor_projection(1./60)
		await physics_frame
	var armored_hp: float = world.boss.current_health
	var blocked := shot_at(front,PLAN.BOSS_MARK)
	for i in 38: await physics_frame
	check(blocked.get_ref()==null and events(&"shield_block").size()==1 and is_equal_approx(world.boss.current_health,armored_hp-.9),"phase two shield shows an impact and allows one tenth damage to the armor")
	var front_hit := Vector3(shield.impacts[0].x,shield.impacts[0].y,shield.impacts[0].z)
	check(is_equal_approx(front_hit.length(),1.) and front_hit.z>.85,
		"the blocked front shot places its flash on the surface in front of H06")
	world._place_feet(rear)
	for i in 36:
		world._frame_encounter(world._feet(),1./60,null)
		world._update_camera_and_actor_projection(1./60)
		await physics_frame
	armored_hp=world.boss.current_health
	var blocked_rear := shot_at(rear,PLAN.BOSS_MARK)
	await frames(25)
	check(blocked_rear.get_ref()==null and is_equal_approx(world.boss.current_health,armored_hp-.9)
		and events(&"shield_block").size()==2 and shield.impacts[1].z<-.85,
		"an active shield now covers the rear and responds with a rear impact ripple")
	world._place_feet(front+Vector2(0,.1))
	for i in 24:
		world._frame_encounter(world._feet(),1./60,null)
		world._update_camera_and_actor_projection(1./60)
		await physics_frame
	if record_shield: await photograph("energy-field")
	shot_at(PLAN.BOSS_MARK+Vector2(-4.8,7.2),PLAN.BOSS_MARK+Vector2(-.5,0))
	shot_at(PLAN.BOSS_MARK+Vector2(4.1,7.6),PLAN.BOSS_MARK+Vector2(.35,0))
	var shield_frames: Array[Image] = []
	for i in 21:
		await frames(2)
		if record_shield:
			await RenderingServer.frame_post_draw
			shield_frames.append(display.world_viewport.get_texture().get_image())
	check(events(&"shield_block").size()==4 and shield.next_impact==0
		and shield.impacts[2].x*shield.impacts[3].x<0.
		and absf(shield.impacts[2].w-shield.impacts[3].w)<.17,
		"two real hits retain separate simultaneous ripples on opposite sides of the field")
	var open_height := 0.
	var six_beams := false
	var even_spacing := false
	var first_heading := Vector3.ZERO
	var beam_angle := 0.
	var burst_origin := director.origin()
	var burst_heading: float = world.blockout.mech.rotation.y
	var body_static := true
	var seen_six_charge_ports := false
	for i in 160:
		await tick()
		open_height=maxf(open_height,director.rig.upper_body.position.y-director.rig.lid_rest.y)
		body_static=body_static and burst_origin.distance_to(director.origin())<.01 and absf(angle_difference(burst_heading,world.blockout.mech.rotation.y))<.01
		if director.fx.charge_ports.visible and director.fx.charge_ports.multimesh.visible_instance_count==6:
			seen_six_charge_ports = true
		if director.fx.beam.visible:
			var axis := director.fx.beam.basis.y.normalized()
			if first_heading==Vector3.ZERO:first_heading=axis
			beam_angle=maxf(beam_angle,first_heading.angle_to(axis))
		if not six_beams and director.fx.beam.visible and director.fx.extra_beams.all(func(beam:MeshInstance3D):return beam.visible):
			six_beams=true
			var beams: Array[MeshInstance3D]=[director.fx.beam]
			beams.append_array(director.fx.extra_beams)
			even_spacing = true
			for j in 6:
				var a:=beams[j].basis.y.normalized()
				var b:=beams[(j+1)%6].basis.y.normalized()
				even_spacing = even_spacing and absf(a.dot(b)-.5)<.02
			if even_spacing:await photograph("six-way-burst")
		if events(&"burst_fired").size()==1 and director.state==PATTERNS.State.REST:break
	check(open_height>.8 and seen_six_charge_ports and six_beams and even_spacing,"below half health charges six ports then fires six simultaneous 60-degree beams")
	var bursts := events(&"burst_complete")
	check(body_static and beam_angle>.90 and bursts.size()==1 and bursts[0].data.duration<=.36
		and is_equal_approx(bursts[0].data.rotation,TAU/6.),"the six fast beams cover one full turn in their respective sectors")
	check(director.rig.lid_open==0.0 and not director.fx.core.visible and not director.fx.beam.visible,"the phase attack closes the lid and clears the complete laser burst")
	world.boss.take_damage(1.)
	await tick(35)
	check(events(&"burst_fired").size()==1 and director.burst_used and not director.burst_pending,"lower health does not repeat the once-per-fight six-way attack")
	await check_leg_failure()
	reset_case()
	director.begin(PATTERNS.Attack.MISSILES)
	await tick(64)
	await check_death_sequence()
	var body_ref:WeakRef=weakref(world.crawler_motion)
	display.queue_free()
	await frames(8)
	check(body_ref.get_ref()==null,"world exit cleans the attack director and physical mech")
	if record_laser:
		var folder := evidence.path_join("laser")
		DirAccess.make_dir_recursive_absolute(folder)
		for i in frames_of_laser.size():
			frames_of_laser[i].save_png(folder.path_join("%03d.png"%i))
	if record_shield:
		var folder := evidence.path_join("shield")
		DirAccess.make_dir_recursive_absolute(folder)
		for i in shield_frames.size():
			shield_frames[i].save_png(folder.path_join("%03d.png"%i))
	var failures:=checks.filter(func(row:Dictionary):return not row.pass)
	FileAccess.open(evidence.path_join("attack-result.json"),FileAccess.WRITE).store_string(JSON.stringify({"pid":OS.get_process_id(),"checks":checks,"failures":failures,"events":log_events,"renderer":RenderingServer.get_current_rendering_method(),"audio":AudioServer.get_driver_name(),"muted":AudioServer.is_bus_mute(0)},"\t"))
	print("H06_ATTACK_RESULT checks=",checks.size()," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
