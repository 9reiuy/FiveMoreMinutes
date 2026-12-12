extends SceneTree
## Exercises the production spawner and depth copies, including the original art
## on each hip. A clock-only test would miss a shoe detached from the coat.
const PROLOGUE := preload("res://scenes/levels/prologue/PrologueWorld.tscn")
const GAIT := preload("res://scripts/story/pixel_actor_gait.gd")
const DT := 1.0 / 60.0
var world: Node3D
var checks := 0
var failures: Array[String] = []
var images := {}
var sample_count := 0
var sample_costs: Array[int] = []

func _initialize() -> void:
	call_deferred("run")

func quiet() -> bool:
	if AudioServer.is_bus_mute(0) and AudioServer.get_driver_name() == "Dummy":
		return true
	AudioServer.set_bus_mute(0, true)
	push_error("Private test profile was not muted")
	quit(8)
	return false

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)

func pixels(sprite: Sprite2D) -> Image:
	if not images.has(sprite.texture):
		images[sprite.texture] = sprite.texture.get_image()
	return images[sprite.texture]

func joined(boot: Sprite2D, upper: Sprite2D, pivot: Node2D) -> bool:
	var shoe := pixels(boot)
	var coat := pixels(upper)
	var to_coat := (pivot.transform * upper.transform).affine_inverse() * boot.transform
	var top_left := upper.get_rect().position
	for y in mini(4, shoe.get_height()):
		for x in shoe.get_width():
			if shoe.get_pixel(x,y).a <= 0.5: continue
			var relative := Vector2i((to_coat * (Vector2(x+.5,y+.5)+boot.get_rect().position) - top_left).floor())
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var at := relative + Vector2i(dx,dy)
					if Rect2i(Vector2i.ZERO,coat.get_size()).has_point(at) and coat.get_pixelv(at).a > 0.5:
						return true
	return false

func copy_body(e: EmployeeEnemy, bridge: Node3D) -> Node2D:
	return bridge.clone_roots[bridge.source_roots.find(e.character_visual)]

func drawn_sole(foot: Sprite2D, to_camera_plane: Transform3D, bridge: Node3D) -> float:
	var rect := foot.get_rect()
	var lowest := -INF
	for corner: Vector2 in [rect.end,Vector2(rect.position.x,rect.end.y)]:
		var pixel := foot.to_global(corner) - Vector2(bridge.render_viewport.size)*.5
		var p: Vector3 = to_camera_plane * (Vector3(pixel.x,-pixel.y,0)/bridge.PIXELS_PER_WORLD_CELL)
		lowest = maxf(lowest, -p.y*bridge.PIXELS_PER_WORLD_CELL)
	return lowest

func exposed_rows(e: EmployeeEnemy, back: bool) -> int:
	e._set_back_facing(back)
	var hem := e.body_pivot_base_position.y + e.head_base_position.y + e.head.get_rect().position.y + pixels(e.head).get_used_rect().end.y
	var shoe := e.left_leg_base_position.y + e.left_leg.get_rect().position.y + pixels(e.left_leg).get_used_rect().end.y
	return roundi(shoe-hem)

func check_backpedal_shot(e: EmployeeEnemy, camera: Camera3D, bridge: Node3D) -> void:
	e.equip_weapon("basic")
	e.state = EmployeeEnemy.State.INVESTIGATE_GUNSHOT
	var heading := Vector2(-.9,-.42).normalized()
	e.gunshot_threat_position = e.global_position + heading*160.0
	e.velocity = -heading*e._get_current_move_speed()
	e._update_weapon_aim()
	var gun: Node2D = bridge.weapon_capture_root.get_node(^"WeaponRoot")
	var muzzle: Node2D = gun.get_node(e.weapon_root.get_path_to(e.projectile_origin))
	var worst := 0.0
	var aim_error := 0.0
	for i in 42:
		e._update_human_animation(DT)
		e._update_hand_presentation()
		bridge._process_profiled(0.0)
		var shot: Dictionary = bridge.get_weapon_visual_snapshot(e.projectile_origin.global_position)
		var pixel: Vector2 = muzzle.global_position - Vector2(bridge.layer_viewports[0].size)*.5
		var colour: Vector3 = bridge.weapon_sprite.global_transform * (Vector3(pixel.x,-pixel.y,0)/bridge.PIXELS_PER_WORLD_CELL)
		worst = maxf(worst,camera.unproject_position(colour).distance_to(camera.unproject_position(shot.world_origin)))
		var barrel := gun.global_transform.x.normalized()
		var along: Vector3 = bridge.weapon_sprite.global_basis * Vector3(barrel.x,-barrel.y,0)
		var painted := camera.unproject_position(colour+along)-camera.unproject_position(colour)
		var level: Node3D = bridge.get_parent_node_3d()
		var grip: Vector3 = level.to_global(Vector3(e.weapon_root.global_position.x/32.0,bridge.weapon_reference_height,e.weapon_root.global_position.y/32.0))
		var expected := camera.unproject_position(grip+level.global_basis*Vector3(heading.x,0,heading.y))-camera.unproject_position(grip)
		aim_error = maxf(aim_error,absf(painted.angle_to(expected)))
	check(e.pixel_actions.action==&"run" and e.last_facing_direction.dot(heading)>.99 and e.velocity.dot(heading)<0,
			String(e.enemy_archetype)+" can run away while aiming back")
	check(worst<.15,"%s running shot tracks the painted muzzle (%.3f screen pixels)" % [e.enemy_archetype,worst])
	check(aim_error<.01,"%s gun keeps its screen direction through body lean (%.3f degrees)" % [e.enemy_archetype,rad_to_deg(aim_error)])

func check_gaits(e: EmployeeEnemy, camera: Camera3D, bridge: Node3D) -> void:
	var kind := String(e.enemy_archetype)
	var copy := copy_body(e,bridge)
	var left: Sprite2D = copy.get_node(^"LeftFoot")
	var right: Sprite2D = copy.get_node(^"RightFoot")
	var pivot: Node2D = copy.get_node(^"BodyPivot")
	var upper: Sprite2D = pivot.get_node(^"Head")
	var saved := camera.global_transform
	var centre: Vector3 = world.get_gameplay_world_position(e.global_position, .65)
	var bases := [e.left_leg_base_position,e.right_leg_base_position]
	var disconnected := ""
	var phase_loss := 0.0
	var cadence_error := 0.0
	var peak_head_step := 0.0
	var max_walk_ground_error := 0.0
	var max_run_lift := 0.0
	var min_run_lift := INF
	var peak_walk_roll := 0.0
	var least_side_run_roll := INF
	var side_runs := 0
	var rigid_card := true
	var rest_sole := e.character_visual_base_position.y + maxf(e.left_leg_base_position.y + left.get_rect().end.y,
			e.right_leg_base_position.y + right.get_rect().end.y) * e.base_visual_scale.y
	var skewed := false
	for yaw: float in [0.0, 1.76]:
		var orbit := Basis(Vector3.UP,yaw)
		camera.global_transform = Transform3D(orbit * saved.basis, centre + orbit * (saved.origin-centre))
		for k in 8:
			var d := Vector2.from_angle(k*TAU/8.0)
			for running in [false,true]:
				e.state = EmployeeEnemy.State.ATTACK_PLAYER if running else EmployeeEnemy.State.NEUTRAL_WANDER
				e.velocity = d * e._get_current_move_speed()
				var before := e.pixel_actions.phase
				e._update_weapon_aim()
				e._update_human_animation(0.0)
				if running: phase_loss = maxf(phase_loss, absf(wrapf(e.pixel_actions.phase-before,-.5,.5)))
				var duration := 71 if not running else 37
				var last_height := INF
				var distance := GAIT.route_distance(running)
				for frame in duration:
					var previous := e.pixel_actions.phase
					var start := Time.get_ticks_usec()
					e._update_human_animation(DT)
					bridge._process_profiled(0.0)
					sample_costs.append(Time.get_ticks_usec() - start)
					var delta := fposmod(e.pixel_actions.phase - previous, 1.0)
					cadence_error = maxf(cadence_error, absf(distance * delta - e.velocity.length() * DT))
					if frame < 9: continue
					var sign_x := signf(copy.transform.determinant())
					var head: Vector2 = upper.to_global(upper.get_rect().get_center()) - bridge.viewport_offset
					var height := (e.pixel_actions.card_pose * head).y
					if is_finite(last_height):
						peak_head_step = maxf(peak_head_step, absf(height - last_height))
					last_height = height
					if disconnected.is_empty() and (not joined(left,upper,pivot) or not joined(right,upper,pivot)):
						disconnected = "%s yaw %.2f dir %d frame %d %s" % [kind,yaw,k,frame,e.pixel_actions.action]
					var hip := left.transform * Vector2(left.get_rect().get_center().x,0)
					skewed = skewed or hip.distance_to(e.left_leg_base_position + Vector2(left.get_rect().get_center().x,0))>.01 \
							or absf(upper.rotation)>0.001 or not upper.scale.is_equal_approx(Vector2.ONE) or absf(sign_x)!=1.0
					var displayed: Transform3D = bridge.attachment_sprite.global_transform.affine_inverse()*bridge.actor_sprite.global_transform
					var rotated := atan2(-displayed.basis.x.y,displayed.basis.x.x)
					rigid_card = rigid_card and displayed.basis.is_equal_approx(displayed.basis.orthonormalized())
					if frame>20 and absf(e.pixel_actions.screen_move.x)>.86:
						if running:
							least_side_run_roll = minf(least_side_run_roll,rotated*signf(e.pixel_actions.screen_move.x))
							side_runs += 1
						else: peak_walk_roll = maxf(peak_walk_roll,absf(rotated))
					var depth := e.pixel_actions.sole_depth
					var bottom := maxf(drawn_sole(left,displayed,bridge) - depth.x, drawn_sole(right,displayed,bridge) - depth.y)
					var lift: float = rest_sole + bridge.viewport_offset.y - bridge.render_viewport.size.y*.5 - bottom
					if running:
						max_run_lift = maxf(max_run_lift,lift)
						min_run_lift = minf(min_run_lift,lift)
					else:
						max_walk_ground_error = maxf(max_walk_ground_error,absf(lift))
					sample_count += 1
	check(disconnected.is_empty(), kind+" both shoe tops touch the original coat on every sampled pose "+disconnected)
	check(not skewed and bases == [e.left_leg_base_position,e.right_leg_base_position],kind+" hips stay registered and face pixels stay rigid")
	check(phase_loss < .002,kind+" preserves the leading foot when starting a run")
	check(cadence_error < .001, kind+" covers the same map distance per cycle as the player")
	check(peak_head_step < .8, "%s limits frame-to-frame head lift (%.3f px)" % [kind,peak_head_step])
	print("GAIT ",kind," cycle_error=",cadence_error," head_delta=",peak_head_step," walk_ground=",max_walk_ground_error," run_lift=",max_run_lift)
	check(rigid_card and side_runs>0 and least_side_run_roll>deg_to_rad(5.8) and peak_walk_roll<deg_to_rad(2.1),
			"%s final card leans into travel with a rigid face (walk <= %.2f deg, side run >= %.2f deg)" % [kind,rad_to_deg(peak_walk_roll),rad_to_deg(least_side_run_roll)])
	check(max_walk_ground_error < .04 and absf(max_run_lift - GAIT.RUN_LIFT_PIXELS * e.base_visual_scale.y) < .05 and absf(min_run_lift)<.04,
			"%s rendered soles support every walk step and touch down between flights (walk %.3f, run %.3f..%.3f)" % [kind,max_walk_ground_error,min_run_lift,max_run_lift])
	camera.global_transform = saved

func check_foot_lock(e: EmployeeEnemy, bridge: Node3D) -> void:
	var origin := e.global_position
	var copy := copy_body(e, bridge)
	var boots := [copy.get_node(^"LeftFoot"), copy.get_node(^"RightFoot")]
	var slip := 0.0
	var counts := [0, 0]
	for running in [false, true]:
		e.state = EmployeeEnemy.State.ATTACK_PLAYER if running else EmployeeEnemy.State.NEUTRAL_WANDER
		e.velocity = Vector2.RIGHT * e._get_current_move_speed()
		var planted := -1
		var pin := 0.0
		var window := .08 if running else .25
		var base_speed := e.movement_speed * e.movement_speed_multiplier
		if running:
			var run_scale := e._cfg(&"employee_run_speed_multiplier", DemoConfig.DEFAULT_ENEMY_RUN_MULTIPLIER)
			check(is_equal_approx(e.velocity.length(), base_speed * run_scale), "Run keeps its original speed")
		else:
			check(is_equal_approx(e.velocity.length() / GAIT.PLANTED_WALK_DISTANCE, base_speed / GAIT.WALK_DISTANCE), "Patrol preserves the previous walking cadence")
		for i in 84:
			e.global_position += e.velocity * DT
			e._update_human_animation(DT)
			bridge._process_profiled(0.0)
			var phase := e.pixel_actions.phase
			var side := 0 if phase < .5 else 1
			if i < 15 or absf(phase - .25 - side * .5) > window:
				planted = -1
				continue
			var shoe: Sprite2D = boots[side]
			var rect := shoe.get_rect()
			var local := shoe.to_global(Vector2(rect.get_center().x, rect.end.y)) - Vector2(bridge.render_viewport.size) * .5
			var point: Vector3 = bridge.actor_sprite.global_transform * (Vector3(local.x, -local.y, 0.0) / bridge.PIXELS_PER_WORLD_CELL)
			var x: float = world.camera_3d.unproject_position(point).x
			if planted != side:
				planted = side
				pin = x
			else:
				counts[int(running)] += 1
				slip = maxf(slip, absf(x - pin))
	print("PLANT ", e.enemy_archetype, " samples=", counts, " slip=", slip)
	check(counts[0] >= 60 and counts[1] >= 4 and slip < .05, String(e.enemy_archetype) + " holds the supporting shoe on the floor")
	var before := e.pixel_actions.phase
	e._stride_time = DT
	e._stride_displacement = Vector2.ZERO
	e._update_human_animation(DT, true)
	check(e.pixel_actions.phase == before and e.pixel_actions.action not in [&"walk", &"run"], "Blocked movement does not play another step")
	e._stride_time = 0.0
	e.global_position = origin

func run() -> void:
	if not quiet(): return
	root.get_node("SettingsManager").settings_loaded.connect(quiet)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	# The long aisle in 0-3 has space for a full walk, sprint and wall stop.
	world = PROLOGUE.instantiate()
	world.generate_on_ready = false
	world.spawn_content = false
	world.persist_profile = false
	world.story_mode = true
	var aisle := (Vector2(world.STORAGE_OFFSET) + Vector2(7.42, 2.62)) * 32.0
	world.story_checkpoint = {"level": 3, "position": [aisle.x, aisle.y]}
	root.add_child(world)
	for frame in 2: await process_frame
	check(world.regenerate(31113) and world.current_room_id == world.STORAGE_ROOM_ID, "Restored the 0-3 aisle")
	world._finish_opening_time()
	for frame in 2: await process_frame
	world._get_dream_time_controller().set_slow_time_enabled(false)
	Engine.time_scale = 1.0
	for kind: StringName in [&"employee", &"engineer", &"waitress", &"scientist"]:
		world._spawn_regular_employee(world.STORAGE_ROOM_ID, world.player.global_position + Vector2(3, 9), kind)
	world.player.set_physics_process(false)
	world._update_camera_and_actor_projection(0.0)
	world.set_process(false)
	world.set_physics_process(false)
	# Use the production appearance selector to exercise both white coats.
	var coats := {}
	for candidate: EmployeeEnemy in world.enemy_root.get_children():
		if candidate.enemy_archetype == &"scientist": coats[candidate._character_atlas()] = true
	for i in 16:
		if coats.size()==2: break
		var at: Vector2 = world.player.global_position + Vector2(4+i,9)
		var scientist: EmployeeEnemy = world._spawn_regular_employee(world.STORAGE_ROOM_ID,at,&"scientist")
		coats[scientist._character_atlas()] = true
	check(coats.size()==2,"both scientist skins came from the production spawner")
	var seen := {}
	var counter := 0
	for e: EmployeeEnemy in world.enemy_root.get_children():
		e.set_physics_process(false)
		e.set_process(false)
		var kind := e.enemy_archetype
		var skin := e._character_atlas().resource_path if kind==&"scientist" else String(kind)
		if seen.has(skin): continue
		seen[skin] = true
		e.global_position = world.player.global_position
		e.set_room_runtime_active(true)
		e.set_room_preview_visible(true)
		e.set_player_vision_visible(true)
		e.set_process(false)
		e.set_physics_process(false)
		e.sky_drop_active = false
		e.character_visual.position = e.character_visual_base_position
		e.hostile = false
		e.has_last_known_target_position = false
		e.target = null
		var bridge: Node3D = e.get_meta(&"depth_visual_bridge").get_ref()
		bridge.set_room_presentation_active(true)
		for i in 2: await process_frame
		check(e.pixel_actions != null,String(kind)+" opted in through the real spawner")
		if e.pixel_actions == null: continue
		if kind in [&"employee",&"engineer",&"scientist"]:
			check(exposed_rows(e,false)==4 and exposed_rows(e,true)==4,String(kind)+" shows four source rows below both the front and rear hem")
			e._set_back_facing(false)
		check_gaits(e,world.camera_3d,bridge)
		check_foot_lock(e,bridge)
		# Multiple idle poses are sampled within a single process frame below.
		bridge.set_meta(&"test_legacy_character_sync_every_frame",true)
		if kind in [&"employee",&"engineer"]: check_backpedal_shot(e,world.camera_3d,bridge)
		if kind==&"waitress":
			e._update_weapon_aim()
			var grip := e.weapon_root.transform
			e._update_human_animation(DT)
			check(e.weapon_root.transform.is_equal_approx(grip),"the book stays in its solved grip between aim ticks")
			e._update_hand_presentation()
			bridge._process_profiled(0.0)
			var item: Node2D = bridge.weapon_capture_root.get_node(^"WeaponRoot")
			var palm: Node2D = item.get_node(e.weapon_root.get_path_to(e.hand_presentation.grip_right))
			var hand_pixel: Vector2 = palm.global_position - bridge.weapon_capture_root.position - bridge.viewport_offset
			var chest: Vector2 = e.hand_presentation.chest_at_rest() + e.pixel_actions.chest_at_rest_offset
			var reach: float = absf(e.left_hand_base_position.x-e.right_hand_base_position.x)*.5*e.base_visual_scale.x
			check(bridge._grip_actor==e and hand_pixel.distance_to(chest)<=reach+.2,"the book stays within one native wrist's reach of the coat")
			e.melee_attack_windup_pending=true
			bridge._process_profiled(0.0)
			check(bridge._pixel_actions==null,"the melee windup takes both hands immediately")
			e.melee_attack_windup_pending=false
		e.velocity = Vector2.ZERO
		e.state = EmployeeEnemy.State.NEUTRAL_WANDER
		if kind in [&"employee",&"engineer"]:
			e.equip_weapon("basic")
			e._update_human_animation(DT)
			check(e.pixel_actions.action==&"gun_breathe",String(kind)+" uses the armed idle pose when stationary")
			# Let the preceding backpedal return its weight to both feet.
			for i in 45:
				e._update_human_animation(DT)
				bridge._process_profiled(0.0)
			var breath_min := INF
			var breath_max := -INF
			var breath_positions := {}
			var sole_error := 0.0
			for i in 180:
				e._update_human_animation(DT)
				bridge._process_profiled(0.0)
				var drawn: Transform3D = bridge.attachment_sprite.global_transform.affine_inverse() * bridge.actor_sprite.global_transform
				var sole: Vector3 = bridge._shadow_contact
				var channel: Vector4 = bridge.lit_material.get_shader_parameter(&"breath_pose")
				var lift := channel.x
				sole_error = maxf(sole_error, absf(drawn.basis.y.length() - 1.0) * 32.0)
				sole_error = maxf(sole_error, (drawn * sole).distance_to(sole) * 32.0)
				breath_min = minf(breath_min, lift)
				breath_max = maxf(breath_max, lift)
				breath_positions[roundi(lift * 100.0)] = true
			check(breath_max - breath_min > .55 and breath_positions.size() > 45 and sole_error < .01,
				"%s idle chest travels %.3f px through %d positions with sole drift %.4f px" %
				[kind, breath_max-breath_min, breath_positions.size(), sole_error])
			e.equip_weapon("")
			e._update_human_animation(DT)
			check(e.pixel_actions.action==&"idle",String(kind)+" returns to unarmed idle")
			e.gunshot_recovery_left = .18
			e._update_human_animation(DT)
			check(e.pixel_actions.action==&"shiver",String(kind)+" uses fear during gunshot recovery")
			e.gunshot_recovery_left=0
			e.hit_flash_left=.08
			e._update_human_animation(DT)
			check(e.pixel_actions.action==&"flinch",String(kind)+" uses its hit pose")
		if kind==&"scientist":
			e.set("throw_age",.13)
			bridge._process_profiled(0.0)
			check(bridge._pixel_actions==null,"the throw takes both hands immediately")
			e.set("throw_age",-1.0)
		e.state=EmployeeEnemy.State.KNOCKED_DOWN
		e._update_human_animation(DT)
		bridge._process_profiled(0.0)
		check(bridge._pixel_actions==null,String(kind)+" gives the original knockdown rig the pose")
		e.state=EmployeeEnemy.State.NEUTRAL_WANDER
		e._update_human_animation(DT)
		check(not e.pixel_actions.action.is_empty(),String(kind)+" resumes shared motion after recovery")
		counter+=1
	check(counter==5,"four production archetypes, including both scientist skins")
	sample_costs.sort()
	if not sample_costs.is_empty():
		print("ANIMATION + CAPTURE CPU p95 us ", sample_costs[int(sample_costs.size() * .95)])
	print("EMPLOYEE ACTIONS checks=",checks," failures=",failures.size()," sampled poses=",sample_count," appearances=",seen.keys())
	world.free()
	quit(0 if failures.is_empty() else 1)
