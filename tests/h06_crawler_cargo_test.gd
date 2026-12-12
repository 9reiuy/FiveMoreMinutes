extends "res://tests/h06_boss_attacks_test.gd"

const CARGO := preload("res://scripts/levels/chapter_01/crawler_cargo.gd")
var cargo: CARGO
var record := false
var cargo_frames: Array[Image] = []

func prepare_match(random_seed: int) -> void:
	await open_motion_chapter(CHAPTER.Save.ARENA,true,true)
	world.blockout.mech.show()
	world.crawler_motion.teleport(BOSS_MARK_3D,0.)
	world._begin_crawler_boss()
	world.blockout.inclined_lift.start_ascent()
	world.boss.set_physics_process(false)
	world.crawler_motion.set_physics_process(false)
	world.player.set_physics_process(false)
	director = world.boss.attacks
	cargo = director.cargo
	cargo.random.seed = random_seed
	reset_case(PLAN.BOSS_MARK+Vector2(0,4.9))
	world.player.critical_chance = 0.
	director.event.connect(func(kind: StringName,data: Dictionary):
		log_events.append({"kind":kind,"data":data.duplicate(true)}))

func move_mech(at: Vector2, yaw: float = 0.) -> void:
	world.crawler_motion.teleport(Vector3(at.x,0.,at.y),yaw)
	world.boss.position = world.crawler_motion.position

func arm_drops() -> void:
	var phase_hp: float = world.boss.MAX_HEALTH*PATTERNS.SHIELD_HEALTH
	world.boss.take_damage(world.boss.current_health-phase_hp+.01)
	director.practice_single = true
	if not cargo.round_active: cargo.advance(CARGO.WARNING_DELAY,director.motion)

func check_rolling_mesh(drop: CARGO.Drop) -> void:
	var intact := drop.hull.mesh as ArrayMesh
	var largest_dent := 0.
	var largest_fold := 0.
	var first_dent_preserved := true
	var shading_ok := true
	for surface in intact.get_surface_count():
		var base := intact.surface_get_arrays(surface)
		var shapes := intact.surface_get_blend_shape_arrays(surface)
		var dented: Array = shapes[CARGO.ROLL.ShellShape.DECK_IMPACT]
		var folded: Array = shapes[CARGO.ROLL.ShellShape.RAIL_IMPACT]
		for index in base[Mesh.ARRAY_VERTEX].size():
			var untouched: Vector3 = base[Mesh.ARRAY_VERTEX][index]
			var first: Vector3 = dented[Mesh.ARRAY_VERTEX][index]
			var last: Vector3 = folded[Mesh.ARRAY_VERTEX][index]
			largest_dent = maxf(largest_dent, untouched.distance_to(first))
			largest_fold = maxf(largest_fold, first.distance_to(last))
			if untouched.z > CARGO.ROLL.HALF.z - .30:
				first_dent_preserved = first_dent_preserved and first.is_equal_approx(last)
			shading_ok = shading_ok and absf(dented[Mesh.ARRAY_NORMAL][index].length() - 1.) < .015 \
				and absf(folded[Mesh.ARRAY_NORMAL][index].length() - 1.) < .015
		var material := drop.hull.get_active_material(surface)
		if material is ShaderMaterial and material.get_shader_parameter(&"iron_color") != null:
			shading_ok = shading_ok and material.get_shader_parameter(&"iron_normal") != null
	check(largest_fold > .72 and shading_ok, "the worn steel bends in its mesh and retains lit surface normals")
	check(largest_dent > .42 and first_dent_preserved,
		"the first impact buckles the struck end and the rail impact keeps that dent on the opposite end")
	var rail_z := PLAN.ARENA_DECK.position.y + .28
	var crosses_front := false
	var clears_front := true
	for step in 61:
		var bounds := CARGO.ROLL.arrival_at(CARGO.ROLL.ENTRY_TIME * step / 60.) * CARGO.ROLL.BOUNDS
		if bounds.position.z <= rail_z and bounds.end.z >= rail_z:
			crosses_front = true
			clears_front = clears_front and bounds.position.y > CARGO.ROLL.RAIL_TOP
	check(crosses_front and clears_front, "the incoming box visibly clears the original front guardrail before landing")

func observe_roll(drop: CARGO.Drop) -> void:
	check_rolling_mesh(drop)
	var lane := CARGO.ROLL.WARNING
	world._place_feet(lane.get_center())
	var health: float = world.player.current_health
	var rail: MeshInstance3D = world.blockout.inclined_lift.cargo_rail
	var saw_air := false
	var rebound_height := 0.
	var previous_gap := 0.
	var descending := false
	var repeated_bounce := false
	var slide_start := INF
	var slide_end := -INF
	var floor_slide := true
	var intact_in_air := true
	var dent_after_touch := true
	var saw_crush := false
	for frame in 360:
		await tick()
		if drop.phase == CARGO.Phase.ROLLING:
			var bounds := drop.model.transform * CARGO.ROLL.BOUNDS
			var height := bounds.position.y - CARGO.ROLL.DECK_Y
			var dent := drop.hull.get_blend_shape_value(CARGO.ROLL.ShellShape.DECK_IMPACT)
			var crush := drop.hull.get_blend_shape_value(CARGO.ROLL.ShellShape.RAIL_IMPACT)
			if drop.age < CARGO.ROLL.ENTRY_TIME:
				saw_air = saw_air or (height > 6. and drop.model.position.z < PLAN.ARENA_DECK.position.y)
				intact_in_air = intact_in_air and is_zero_approx(dent) and is_zero_approx(crush)
			elif drop.age < CARGO.ROLL.SLIDE_START:
				dent_after_touch = dent_after_touch and dent > .65 and is_zero_approx(crush)
				rebound_height = maxf(rebound_height, height)
				if height < previous_gap - .004: descending = true
				if height > previous_gap + .004 and descending: repeated_bounce = true
				previous_gap = height
			else:
				var z := drop.model.position.z
				dent_after_touch = dent_after_touch and is_equal_approx(dent, 1.) and is_zero_approx(crush)
				floor_slide = floor_slide and absf(height) < .003 and z >= slide_end \
					and drop.model.basis.is_equal_approx(CARGO.ROLL.SLIDE_BASIS)
				slide_start = minf(slide_start, z)
				slide_end = z
		elif drop.phase == CARGO.Phase.CRUSHING:
			var crush := drop.hull.get_blend_shape_value(CARGO.ROLL.ShellShape.RAIL_IMPACT)
			var dent := drop.hull.get_blend_shape_value(CARGO.ROLL.ShellShape.DECK_IMPACT)
			if not saw_crush and crush > .8:
				saw_crush = is_equal_approx(dent + crush, 1.) and drop.model.visible \
					and rail.get_blend_shape_value(0) > .8 and cargo.debris.size() <= 14
				if record: await photograph("cargo-shell-and-rail-yield")
		elif drop.phase == CARGO.Phase.BROKEN:
			break
	check(saw_air and CARGO.ROLL.ENTRY_TURN > PI and events(&"cargo_slam").size() == 1,
		"the box makes a full aerial topple before the single hard deck impact")
	check(rebound_height > 1.20 and descending and not repeated_bounce and events(&"cargo_sliding").size() == 1,
		"the crate rebounds once and lands flat on its roof")
	check(floor_slide and slide_end - slide_start > 8.5 and absf(slide_end - CARGO.ROLL.STOP_Z) < .20,
		"the box slides forward without lifting or rotating until it reaches the guardrail")
	check(intact_in_air and dent_after_touch, "the deck dents the box on the first contact tick and stays dented through the rebound and skid")
	check(not is_instance_valid(drop.body) and events(&"cargo_rolling").size()==1
		and events(&"cargo_rail_contact").size()==1 and drop.phase==CARGO.Phase.BROKEN and not drop.warning.visible,
		"the tumbling load makes one rail contact and breaks without leaving static cover behind")
	check(saw_crush and events(&"cargo_broken").any(func(row: Dictionary): return row.data.source == &"cargo_rail"),
		"the shell buckles and the guardrail yields together before the tipped steel shatters")
	check(is_equal_approx(health - world.player.current_health, CARGO.ROLL_DAMAGE)
		and world.player.last_damage_source==&"h06_cargo_roll", "one rolling load damages a player in its swept path once")
	await frames(6)
	if record: await photograph("cargo-after-rail-break")

func observe_stun_sources() -> void:
	var lamps: StandardMaterial3D = world.boss.red_lamp_material
	var full_light := lamps.emission_energy_multiplier if lamps!=null else 0.0
	var bound_surfaces := 0
	for mesh: MeshInstance3D in world.boss.model.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var authored := mesh.mesh.surface_get_material(i)
			if authored.resource_name=="M_Emissive_Red" and mesh.get_surface_override_material(i)==lamps and authored!=lamps:
				bound_surfaces += 1
	check(full_light>0.0 and bound_surfaces==4,"the stripe, two sensors and launcher share a boss-local lamp material")
	var untouched := cargo.drops.all(func(drop: CARGO.Drop):
		return not drop.model.visible and (not is_instance_valid(drop.body) or drop.body.collision_layer==0))
	check(not cargo.round_active and untouched and not director.fx.shield.is_shield_active(),
		"both prebuilt containers and the blue shield are dormant before the scheduled attack")
	var first := cargo.drops[0]
	var second := cargo.drops[1]
	cargo.advance(CARGO.WARNING_DELAY-.04,director.motion)
	check(not cargo.round_active and events(&"cargo_warning").is_empty(),
		"no warning appears before the scheduled warning time")
	cargo.advance(.04,director.motion)
	check(cargo.round_active and not director.fx.shield.is_shield_active()
		and first.warning.visible and not second.warning.visible and not first.model.visible
		and PLAN.ARENA_DECK.encloses(first.rect)
		and not first.rect.grow(CARGO.MIN_CLEARANCE-.001).intersects(CARGO.ROLL.WARNING),
		"the timer schedules a vertical fall with clearance from the later roll lane")
	var drop_at := first.rect.get_center()
	var lane_at := CARGO.ROLL.WARNING.get_center()
	check(first.warning_material.get_shader_parameter(&"half_size") == first.rect.size * .5
		and not first.warning_material.get_shader_parameter(&"corridor")
		and second.warning_material.get_shader_parameter(&"half_size") == CARGO.ROLL.WARNING.size * .5
		and second.warning_material.get_shader_parameter(&"corridor")
		and Vector2(first.warning.position.x, first.warning.position.z).is_equal_approx(drop_at)
		and Vector2(second.warning.position.x, second.warning.position.z).is_equal_approx(lane_at),
		"the landing footprint and rolling corridor line up with their authored hazard extents")
	arm_drops()
	check(director.fx.shield.is_shield_active() and not director.burst_pending,
		"the shield activates independently of the crate timer")
	var first_at := first.rect.get_center()
	world._place_feet(first_at+Vector2(0.,4.85))
	move_mech(first_at)
	await tick(ceili(CARGO.WARNING_LEAD*60.)-1)
	move_mech(first_at)
	check(director.begin(PATTERNS.Attack.LASER),"a committed sweep plants the chassis under the descending load")
	check(first.phase==CARGO.Phase.WARNING and first.model.visible and first.crane.visible
		and first.warning.visible and first.body.collision_layer==0 and events(&"cargo_falling").is_empty()
		and is_zero_approx(first.hull.get_blend_shape_value(0)),
		"the suspended box remains intact before the full warning lead elapses")
	await tick()
	check(first.phase==CARGO.Phase.AIRBORNE and first.warning.visible and not first.crane.visible
		and first.body.collision_layer==0 and events(&"cargo_falling").size()==1
		and is_zero_approx(first.hull.get_blend_shape_value(0)),
		"the crate begins its fall three seconds after its warning without a solid body in the air")
	for beat in 42:
		await tick(2)
		if record:
			await RenderingServer.frame_post_draw
			cargo_frames.append(display.world_viewport.get_texture().get_image())
		if director.state==PATTERNS.State.STUNNED: break
	check(first.phase==CARGO.Phase.BROKEN and events(&"cargo_broken").size()==1
		and events(&"cargo_broken")[0].data.source==&"cargo_fall"
		and is_equal_approx(first.hull.get_blend_shape_value(0), 1.)
		and director.state==PATTERNS.State.STUNNED
		and director.stun_left>=PATTERNS.STUN_DURATION-1./60.-.00001
		and not director.fx.shield.is_shield_active(),
		"a real falling load collides with the H06 hull, breaks and disables the shield for three seconds")
	await tick(20)
	check(director.rig.tail_open>.95 and director.rig.cooling_fins.is_visible_in_tree()
		and absf(director.motion.model.rotation.z)>.09,"the impact-side legs brace and both rear covers uncover the heat exchanger")
	await frames(15)
	check(lamps!=null and is_equal_approx(lamps.emission_energy_multiplier,full_light*.18),
		"stun visibly dims all the red lamps on the real imported model")
	if record: await photograph("cargo-stun-from-above")
	check(not director.begin(PATTERNS.Attack.CANNON) and not director.shell_active and director.rockets.is_empty(),
		"stunned H06 cannot start attacks or retain a pending projectile")
	var rear: Vector2 = director.motion.to_global(Vector2(0.,-1.9)*32.)
	world.boss.take_damage(25.,rear,1.,&"player_projectile_assault_rifle")
	world.boss.take_damage(2.,rear,1.,&"enemy_projectile_basic")
	world.boss.take_damage(25.,rear,1.,&"player_projectile_mp5")
	check(is_equal_approx(director.stun_damage,50.) and director.state==PATTERNS.State.STUNNED
		and not director.fx.shield.is_shield_active(),
		"only player health loss counts and exactly 50 damage keeps H06 stunned")
	world.boss.take_damage(1.,rear,1.,&"player_projectile_basic")
	check(is_zero_approx(director.rig.tail_open) and not director.rig.cooling_fins.visible
		and is_zero_approx(director.motion.model.rotation.z),"the armour closes and legs straighten on the damage interruption frame")
	check(director.state!=PATTERNS.State.STUNNED and director.fx.shield.is_shield_active()
		and events(&"cargo_stun_finished").size()==1 and events(&"cargo_stun_finished")[0].data.reason==&"damage",
		"the first point over 50 ends the stun and reactivates the shield immediately")
	await frames(16)
	check(lamps!=null and is_equal_approx(lamps.emission_energy_multiplier,full_light),
		"recovering from accumulated damage brings the red lamps back to full brightness")
	director.wait = 1000.
	await observe_roll(second)
	check(not cargo.round_active and events(&"cargo_warning").size()==2,
		"the wave finishes after the falling crate breaks and the rolling crate reaches the rail")
	cargo.advance(CARGO.WARNING_DELAY, director.motion)
	var target := first.rect.get_center()
	var forward := Vector2.RIGHT if target.x>38. else Vector2.LEFT
	var inset := PLAN.ARENA_DECK.grow(-4.8)
	var start := (target-forward*8.).clamp(inset.position,inset.end)
	var bearing := start.direction_to(target)
	var player_area := PLAN.ARENA_DECK.grow(-.72)
	move_mech(start,atan2(bearing.x,bearing.y))
	world._place_feet((target+bearing*3.).clamp(player_area.position,player_area.end))
	cargo.advance(CARGO.WARNING_LEAD + 1., director.motion, false)
	check(first.phase==CARGO.Phase.LANDED and (first.body.collision_layer&4)!=0 and not first.warning.visible,
		"the vertical drop still settles into real cover")
	check(is_equal_approx(first.hull.get_blend_shape_value(0), CARGO.VERTICAL_DENT_ON_HIT),
		"the hull deforms on the first tick of floor contact")
	if record: await photograph("cargo-landed-cover")
	await tick(ceili(CARGO.BOUNCE_TIME * 60.) + 2)
	check(is_equal_approx(first.hull.get_blend_shape_value(0), 1.) and (first.body.collision_layer&4)!=0,
		"the dent and the cover collision remain after the box stops bouncing")
	check(director.begin(PATTERNS.Attack.CHARGE),"the real charge starts with the landed container in its path")
	for frame in 130:
		if director.state==PATTERNS.State.STUNNED: break
		await tick()
	check(first.phase==CARGO.Phase.BROKEN and first.body.collision_layer==0
		and events(&"cargo_stun").size()==2 and events(&"cargo_stun")[-1].data.source==&"cargo_charge"
		and director.origin().distance_to(start)>.25 and not director.fx.shield.is_shield_active(),
		"chassis movement strikes the solid container, shatters it and stuns H06")
	var broken := events(&"cargo_broken")
	if broken.size()==3:
		var contact: Vector3 = broken[-1].data.contact
		var offset := (Vector2(contact.x,contact.z)-target).abs()/first.rect.size
		check(maxf(offset.x,offset.y)>.48 and maxf(offset.x,offset.y)<.52,
			"the steel and dust originate on the struck face of the cover")
		var posts := 0
		var skins := 0
		for piece: Dictionary in cargo.debris:
			var shard: MeshInstance3D = piece.node
			if shard.name.begins_with("CornerChannel"): posts += 1
			elif shard.mesh is ArrayMesh and shard.mesh.get_surface_count()==2: skins += 1
		check(posts>0 and skins>=4,"the collision releases folded painted sheet and structural steel channels")
	await tick(20)
	if record:
		await photograph("cargo-charge-stun")
	await tick(159)
	check(director.state==PATTERNS.State.STUNNED and not director.fx.shield.is_shield_active(),
		"an undamaged stun lasts through the last frame before three seconds")
	await tick(1)
	check(is_zero_approx(director.rig.tail_open),"timer recovery also closes the rear cover")
	check(director.state!=PATTERNS.State.STUNNED and director.fx.shield.is_shield_active()
		and events(&"cargo_stun_finished")[-1].data.reason==&"timer",
		"the shield returns just as the full three seconds end")
	var loot: Array[Node] = world.world_weapon_root.get_children()
	var is_ranged_loot := loot.all(func(item: Node):
		return (item.is_in_group(&"world_weapon_pickups") and item.get("weapon_id") in CARGO.FIREARMS
			and item.has_meta(&"depth_visual_bridge")))
	check(loot.size()==4 and is_ranged_loot,
		"each destroyed container leaves exactly one real rendered ranged weapon pickup")
	if not loot.is_empty():
		var pickup: Node2D = loot[0]
		var weapon_id: String = pickup.get("weapon_id")
		world._place_feet(pickup.global_position/32.)
		await tick(2)
		world._swap_world_weapon(pickup)
		check(world.player.ranged_weapon_id==weapon_id,"the cargo weapon equips through the normal pickup action")

func observe_ranged_breakage(initial_position: Vector2) -> void:
	arm_drops()
	var first := cargo.drops[0]
	var rolling := cargo.drops[1]
	var chosen_position := first.rect.get_center()
	check(chosen_position!=initial_position,"different seeds still choose different vertical landing positions")
	var safe := Vector2(34.6,-14. if chosen_position.y < -20. else -24.)
	move_mech(safe)
	world._place_feet(safe+Vector2(0.,3.6))
	cargo.advance(CARGO.WARNING_LEAD + 1., director.motion, false)
	check(first.phase==CARGO.Phase.LANDED and first.body.collision_layer!=0,
		"the different seed still produces a solid vertical drop")
	world._place_feet(Vector2(first.rect.end.x+.46,first.rect.get_center().y))
	check(director.begin(PATTERNS.Attack.MISSILES),"the real missile sequence aims at the container vicinity")
	for frame in 180:
		if first.phase==CARGO.Phase.BROKEN: break
		await tick()
	check(first.phase==CARGO.Phase.BROKEN and events(&"cargo_broken")[0].data.source==&"h06_missile"
		and events(&"cargo_stun").is_empty() and director.fx.shield.is_shield_active(),
		"missile splash breaks container cover and leaves normal boss attacks active")
	director.cancel_projectiles()
	world._place_feet(Vector2(34., -18.))
	var safe_health: float = world.player.current_health
	for frame in 300:
		if rolling.phase==CARGO.Phase.BROKEN:break
		await tick()
	check(rolling.phase==CARGO.Phase.BROKEN and is_equal_approx(safe_health, world.player.current_health),
		"a player beside the marked rolling lane is safe through the rail strike")
	# Use a landing point within a barrage band for this regression.
	cargo.random.seed = 12296
	cargo.advance(CARGO.WARNING_DELAY, director.motion)
	var next_position := first.rect.get_center()
	safe = Vector2(34.6, -14. if next_position.y < -20. else -24.)
	var bearing := safe.direction_to(next_position)
	move_mech(safe,atan2(bearing.x,bearing.y))
	cargo.advance(CARGO.WARNING_LEAD + 1., director.motion, false)
	await tick(2)
	for pattern: int in [PATTERNS.Attack.LASER,PATTERNS.Attack.BURST]:
		var label := String(PATTERNS.NAMES[pattern])
		check(director.begin(pattern),"%s begins with the other crate intact"%label)
		var hit_cover := false
		for frame in 105:
			await tick()
			if director.fx.beam.visible:
				var endpoint := director.fx.beam.position+director.fx.beam.basis.y*.5
				hit_cover = hit_cover or first.rect.grow(.08).has_point(Vector2(endpoint.x,endpoint.z))
			if director.state==PATTERNS.State.RECOVER:break
		check(hit_cover and first.phase==CARGO.Phase.LANDED and first.body.collision_layer!=0
			and not events(&"cargo_broken").any(func(row: Dictionary): return row.data.at == next_position)
			and events(&"cargo_stun").is_empty(),
			"the %s beam stops at the container and the cover remains solid"%label)
	check(director.begin(PATTERNS.Attack.BARRAGE),"the barrage begins with the crate still present")
	for frame in 160:
		if first.phase==CARGO.Phase.BROKEN:break
		await tick()
	check(first.phase==CARGO.Phase.BROKEN
		and events(&"cargo_broken").any(func(row: Dictionary): return row.data.source == &"h06_barrage"),
		"a subsequent barrage can still break the surviving container")
	if record: await photograph("cargo-broken-loot")
	for frame in 280:
		if rolling.phase==CARGO.Phase.BROKEN:break
		await tick()
	var warnings_before := events(&"cargo_warning").size()
	cargo.advance(CARGO.WARNING_DELAY-.04,director.motion)
	check(not cargo.round_active and events(&"cargo_warning").size()==warnings_before,
		"the next warning delay starts after both containers break")
	cargo.advance(.04,director.motion)
	check(cargo.round_active and events(&"cargo_warning").size()==warnings_before+1
		and cargo.drops==[first,rolling] and first.crane.visible and first.body.collision_layer==0
		and first.phase==CARGO.Phase.WARNING and rolling.phase==CARGO.Phase.WAITING
		and first.warning.visible and not first.model.visible
		and next_position!=first.rect.get_center()
		and is_zero_approx(first.hull.get_blend_shape_value(0))
		and is_zero_approx(rolling.hull.get_blend_shape_value(CARGO.ROLL.ShellShape.DECK_IMPACT))
		and is_zero_approx(rolling.hull.get_blend_shape_value(CARGO.ROLL.ShellShape.RAIL_IMPACT)),
		"the next wave reuses both slots with a new fall point and an intact rolling shell")
	cargo.advance(CARGO.WARNING_LEAD,director.motion)
	check(first.phase==CARGO.Phase.AIRBORNE and rolling.phase==CARGO.Phase.WARNING,
		"the restarted pair reaches the first fall after a full warning lead")
	world.boss.take_damage(1000.)
	world.crawler_motion.take_damage(.1)
	for frame in ceili((world.boss.DEATH_DURATION + .12) * Engine.physics_ticks_per_second):
		if world.stage == CHAPTER.Stage.EXIT: break
		await physics_frame
	cargo.advance(CARGO.ROUND_INTERVAL+CARGO.STAGGER,director.motion)
	check(world.boss.dead and world.stage==CHAPTER.Stage.EXIT and director.stopped and not cargo.round_active
		and cargo.drops.all(func(drop:CARGO.Drop):return not drop.warning.visible and not drop.model.visible),
		"boss defeat leaves the freight deck on its normal arrival path without any cargo warning")
	var lamps: StandardMaterial3D = world.boss.red_lamp_material
	check(lamps!=null and lamps.emission_energy_multiplier<.06 and lamps.albedo_color.r<.04,
		"the defeated boss remains barely lit through the existing arrival animation")
	if record: await photograph("cargo-dim-on-defeat")

func run() -> void:
	preload("res://tests/support/background_gpu.gd").start(self)
	evidence = OS.get_environment("FORKLIFT_EVIDENCE")
	create_timer(120).timeout.connect(func():push_error("H06_CARGO_TIMEOUT");quit(2))
	record = OS.get_environment("H06_RECORD_CARGO")=="1"
	await prepare_match(12296)
	await observe_stun_sources()
	var first_events := log_events.duplicate(true)
	var first_position := cargo.drops[0].rect.get_center()
	var old_cargo: WeakRef = weakref(cargo)
	var old_body: WeakRef = weakref(cargo.drops[0].body)
	display.queue_free()
	await frames(15)
	check(old_cargo.get_ref()==null and old_body.get_ref()==null,"leaving the arena releases cargo bodies and visuals")
	await prepare_match(71871)
	check(not cargo.round_active and world.world_weapon_root.get_child_count()==0,
		"a new arena starts with no old pickups, active drops or stun")
	await observe_ranged_breakage(first_position)
	var second_events := log_events.duplicate(true)
	display.queue_free()
	await frames(12)
	if record:
		var folder := evidence.path_join("cargo-fall")
		DirAccess.make_dir_recursive_absolute(folder)
		for i in cargo_frames.size(): cargo_frames[i].save_png(folder.path_join("%03d.png"%i))
	var failures := checks.filter(func(row:Dictionary):return not row.pass)
	var result := {"pid":OS.get_process_id(),"checks":checks,"fall_and_charge":first_events,
		"ranged":second_events,"renderer":RenderingServer.get_current_rendering_method(),
		"audio":AudioServer.get_driver_name(),"muted":AudioServer.is_bus_mute(0)}
	FileAccess.open(evidence.path_join("cargo-result.json"),FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print("H06_CARGO_RESULT checks=",checks.size()," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
