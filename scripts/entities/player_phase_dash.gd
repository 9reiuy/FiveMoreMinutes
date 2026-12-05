extends Node
## Shared movement authority for the fast dash and the dive roll.
const VISUAL := preload("res://scripts/dream/phase_dash_visual_3d.gd")
const ROLL_POSE := preload("res://scripts/entities/player_dive_roll_pose.gd")
const SFX := preload("res://scripts/audio/sfx_manager.gd")
# The recorded attacks lead the palm and foot poses by about one animation tick.
const ROLL_BODY_SOUND_TIME := ROLL_POSE.ROLL_DURATION * ROLL_POSE.POSE_END_TICKS[ROLL_POSE.ART.Cel.LOWER] / ROLL_POSE.TOTAL_TICKS
const ROLL_FEET_SOUND_TIME := ROLL_POSE.ROLL_DURATION * ROLL_POSE.POSE_END_TICKS[ROLL_POSE.ART.Cel.HIP] / ROLL_POSE.TOTAL_TICKS
const TAIL_DURATION := .24
var player: CharacterBody2D
var active := false
var dive_roll := false
var landed := false
var origin := Vector2.ZERO
var endpoint := Vector2.ZERO
var direction := Vector2.RIGHT
var elapsed := 0.0
var damage := 0.0
var source: StringName = &"player_punch"
var old_layer := 0
var old_mask := 0
var world: Node
var floor_token := -1
var effect: Node3D
var tail_left := 0.0
var previous_usec := 0
var query := PhysicsShapeQueryParameters2D.new()
var last_result := {"hits":0,"kills":0}
var body_scale := Vector2.ONE
var handled := {}
var previous_attack_position := Vector2.ZERO
var impact_played := false

func _strike_segment(point: Vector2) -> void:
	if not _current(): return
	# The real travelled segment owns destruction. Landing searches and
	# cancelled previews remain pure; use the body center, not the foot anchor.
	if world.has_method("queue_dash_wall_breaches"):
		var collision: CollisionShape2D=player.body_collision
		var offset:=collision.global_position-player.global_position
		var radius:=8.0
		if collision.shape is CircleShape2D or collision.shape is CapsuleShape2D:
			radius=collision.shape.radius
		elif collision.shape is RectangleShape2D:
			radius=collision.shape.size.x*0.5
		world.queue_dash_wall_breaches(previous_attack_position+offset,point+offset,radius,floor_token)
	var result: Dictionary = world.resolve_phase_dash_attack(previous_attack_position,point,float(player.runtime_config.phase_dash_attack_radius),damage,source,handled,not impact_played)
	last_result.hits += int(result.get("hits",0))
	last_result.kills += int(result.get("kills",0))
	impact_played = impact_played or int(result.get("hits",0))>0
	previous_attack_position = point

func configure(actor: CharacterBody2D) -> void:
	player = actor
	query.collide_with_bodies = true
	query.collide_with_areas = false
	previous_usec = Time.get_ticks_usec()

func _current() -> bool:
	return is_instance_valid(world) and (floor_token < 0 or int(world.get("_layout_generation"))==floor_token)

func _floor_supported(point: Vector2, supported_cells: Dictionary[Vector2i, bool] = {}) -> bool:
	if not player._dash_floor_position_valid(point): return false
	var shape: CollisionShape2D = player.body_collision
	var offset := shape.global_position-player.global_position
	var radius := float(shape.shape.radius) if shape.shape is CircleShape2D else 8.0
	var owner_world: Node=world if is_instance_valid(world) else player._dream_world()
	if not is_instance_valid(owner_world) or not owner_world.has_method("_cell_for_gameplay_position"): return true
	# A conservative supported box covers the complete circular body, including
	# diagonal tile corners missed by eight circumference probes. The extra
	# 1.01px is half the 2px traversal step: neighboring checks cover the entire
	# swept path rather than allowing a brief corner scrape between samples.
	for bounds in [Rect2(point-Vector2.ONE*1.01,Vector2.ONE*2.02),Rect2(point+offset-Vector2.ONE*(radius+1.01),Vector2.ONE*(radius+1.01)*2.0)]:
		var low: Vector2i=owner_world._cell_for_gameplay_position(bounds.position)
		var high: Vector2i=owner_world._cell_for_gameplay_position(bounds.end)
		for y in range(low.y,high.y+1):
			for x in range(low.x,high.x+1):
				var cell := Vector2i(x,y)
				if not supported_cells.has(cell):
					supported_cells[cell] = player._dash_floor_position_valid(Vector2(cell)*32.0)
				if not supported_cells[cell]: return false
	return true

func _supported_travel_distance(start: Vector2, heading: Vector2, distance: float,
		supported_cells: Dictionary[Vector2i, bool] = {}) -> float:
	# Walls/glass can be broken, but missing ground is never phaseable. Check
	# the whole swept footprint, so a safe island beyond void is not a target.
	# Overlapping samples hit the same cells. Reuse their answers for this
	# sweep only, so a change in the floor is still detected on the next tick.
	if not _floor_supported(start,supported_cells): return 0.0
	var safe:=0.0
	for i in range(1,ceili(distance/2.0)+1):
		var along:=minf(distance,float(i)*2.0)
		if not _floor_supported(start+heading*along,supported_cells): break
		safe=along
	return safe

func _standable(point: Vector2, mask: int, supported_cells: Dictionary[Vector2i, bool] = {}) -> bool:
	if not _floor_supported(point,supported_cells): return false
	var shape: CollisionShape2D=player.body_collision
	var offset:=shape.global_position-player.global_position
	query.shape = shape.shape
	query.transform = Transform2D(shape.global_rotation,point+offset)
	query.collision_mask = mask
	query.exclude = [player.get_rid()]
	return player.get_world_2d().direct_space_state.intersect_shape(query,1).is_empty()

func find_landing(start: Vector2, heading: Vector2, distance: float, mask: int) -> Vector2:
	# Search only the continuous supported part of the path. Physics obstacles
	# still constrain the final pose; actual wall/glass contact commits later.
	var supported_cells: Dictionary[Vector2i, bool] = {}
	distance = _supported_travel_distance(start,heading,distance,supported_cells)
	var steps := ceili(distance/2.0)
	for i in range(steps+1):
		var point := start+heading*maxf(0.0,distance-i*2.0)
		if _standable(point,mask,supported_cells): return point
	return Vector2.INF

func _recover_landing(distance: float) -> Vector2:
	var landing := find_landing(origin,direction,distance,old_mask)
	if landing.is_finite(): return landing
	# Exceptional case: moving furniture covers the entire original segment.
	# Search nearby first, then the current floor; never restore inside a wall.
	for radius in range(8,257,8):
		for i in 16:
			var point := origin+Vector2.RIGHT.rotated(i*TAU/16)*radius
			if _standable(point,old_mask): return point
	var nearest := Vector2.INF
	var best := INF
	for cell in world.floor_cells:
		var point := Vector2(cell)*32.0
		var cost := origin.distance_squared_to(point)
		if cost<best and _standable(point,old_mask):
			nearest = point
			best = cost
	return nearest

func try_start(target_direction: Vector2 = Vector2.ZERO, use_dive_roll: bool = false) -> bool:
	if active or not player.can_start_dash_aim(true) or not player.attacking_enabled or player.throw_aim_active or player.tactical_plan_active or player.is_dash_hunger_disabled() or not player._presentation_pointer_input_allowed(): return false
	world = player._dream_world()
	if world == null or not world.has_method("resolve_phase_dash_attack"): return false
	origin = player.global_position
	if target_direction.length_squared() > 0.0001:
		direction = target_direction.normalized()
	else:
		var move_input: Vector2 = player._read_gameplay_movement_input() if is_instance_valid(player) and player.has_method("_read_gameplay_movement_input") else Vector2.ZERO
		if move_input.length_squared() > 0.0001:
			direction = move_input.normalized()
		else:
			direction = origin.direction_to(player.get_constrained_aim_position())
	if direction.length_squared()<.001: direction = player.last_aim_direction.normalized()
	if direction.length_squared()<.001: direction = Vector2.RIGHT
	old_layer = player.collision_layer
	old_mask = player.collision_mask
	endpoint = find_landing(origin,direction,player.dash_distance,old_mask)
	if not endpoint.is_finite() or origin.distance_to(endpoint)<1.0: return false
	dive_roll = use_dive_roll
	landed = false
	floor_token = int(world.get("_layout_generation"))
	source = StringName(player.melee_weapon_id) if not player.melee_weapon_id.is_empty() else &"player_punch"
	var weapon: Node = player._get_weapon_node(player.melee_weapon_id)
	damage = float(weapon.damage) if is_instance_valid(weapon) else float(player.runtime_config.player_punch_damage)
	player._cancel_melee_visual()
	player._cancel_punch()
	player._cancel_dash_input()
	player._set_weapon_activity(false)
	player.dash_charges -= 1
	player.dash_cooldown_left = player.dash_cooldown
	player.dash_start = origin
	player.dash_end = endpoint
	player.active_dash_duration = ROLL_POSE.ROLL_DURATION if dive_roll else player.dash_duration
	player.dash_elapsed = 0.0
	player.dash_roll_direction = direction
	player.dashing = true
	player.is_diving = false
	player.dash_invulnerability_left = player.active_dash_duration
	player.collision_layer = 0
	player.collision_mask = 0
	player.velocity = Vector2.ZERO
	player._time_locomotion_velocity = Vector2.ZERO
	elapsed = 0.0
	tail_left = 0.0
	last_result = {"hits":0,"kills":0}
	handled.clear()
	impact_played = false
	previous_attack_position = origin
	active = true
	body_scale = player.body_pivot.scale
	if is_instance_valid(player.held_weapon_sprite): player.held_weapon_sprite.visible = not player.selected_weapon_id.is_empty()
	if not is_instance_valid(effect): effect = null
	if dive_roll:
		player.time_reserve.spend_roll()
		if effect != null and effect.visible: effect.fade(0.0)
		player.dive_roll_pose.begin(direction)
	else:
		player.dive_roll_pose.restore()
		if effect == null:
			effect = VISUAL.new()
			effect.name = "PlayerPhaseDashVisual"
			world.floor_root.add_child(effect)
		effect.begin(world,player,origin,endpoint)
	SFX.play_event(&"roll_push" if dive_roll else &"dash")
	_strike_segment(origin)
	player._emit_dash_state()
	return true

func step(delta: float) -> void:
	if not active: return
	if not _current() or player.dead or not player.movement_enabled or not player.attacking_enabled:
		cancel()
		return
	var previous_elapsed := elapsed
	elapsed += maxf(delta,0.0)
	var progress := clampf(elapsed/maxf(player.active_dash_duration,.001),0.0,1.0)
	var travel_progress := ROLL_POSE.travel_progress(progress) if dive_roll else progress
	var desired := origin.distance_to(endpoint) * travel_progress
	var supported:=_supported_travel_distance(origin,direction,desired)
	if supported+0.01<desired:
		endpoint=origin+direction*supported
		progress=1.0
		travel_progress = 1.0
	elif dive_roll:
		if previous_elapsed < ROLL_FEET_SOUND_TIME and elapsed >= ROLL_FEET_SOUND_TIME:
			SFX.play_event(&"roll_feet")
		elif previous_elapsed < ROLL_BODY_SOUND_TIME and elapsed >= ROLL_BODY_SOUND_TIME:
			SFX.play_event(&"roll_body")
	player.dash_elapsed = elapsed
	player.dash_invulnerability_left = maxf(player.active_dash_duration-elapsed,.001)
	player.global_position = origin.lerp(endpoint, travel_progress)
	player.velocity = Vector2.ZERO
	player.visual.rotation = 0.0
	var snap := sin(pow(progress,.65)*PI)
	player.body_pivot.rotation = player.body_base_rotation + snap*.32*(-1 if direction.x>0 else 1)
	player.body_pivot.scale = body_scale*Vector2(1.0+snap*.08,1.0-snap*.06)
	if not dive_roll and is_instance_valid(effect): effect.sync_pose(world, player, travel_progress, 1.0, false)
	if progress < 1.0:
		_strike_segment(player.global_position)
		return
	# A moving prop/enemy can occupy a previously legal endpoint during travel.
	var landing := find_landing(origin,direction,origin.distance_to(endpoint),old_mask)
	if not landing.is_finite():
		# Recovery is not a successful dash and must not deal remote damage.
		landing = _recover_landing(origin.distance_to(endpoint))
		if landing.is_finite():
			player.global_position = landing
			_restore()
			if is_instance_valid(effect): effect.fade(0.0)
		return
	endpoint = landing
	player.global_position = endpoint
	_strike_segment(endpoint)
	var killed := int(last_result.get("kills",0))>0
	_restore()
	landed = true
	if killed:
		player.dash_charges = mini(player.max_dash_charges,player.dash_charges+1)
		player.dash_cooldown_left = player.dash_cooldown if player.dash_charges<player.max_dash_charges else 0.0
	if not dive_roll and is_instance_valid(effect):
		tail_left = TAIL_DURATION
		effect.finish(endpoint,killed)
	player._emit_dash_state()

func _restore() -> void:
	active = false
	player.collision_layer = old_layer
	player.collision_mask = old_mask
	player.dashing = false
	player.is_diving = false
	player.dash_invulnerability_left = 0.0
	player.velocity = Vector2.ZERO
	player.visual.rotation = 0.0
	player.body_pivot.scale = body_scale
	player.body_pivot.rotation = player.body_base_rotation
	player.dash_roll_visual_offset = Vector2.ZERO
	player._set_weapon_activity(not player.dead)
	player._update_direction_animation(Vector2.ZERO,0.0)
	player._update_visual_feedback()

func cancel() -> void:
	if active:
		if _current():
			var landing := _recover_landing(origin.distance_to(player.global_position))
			if landing.is_finite(): player.global_position = landing
			else: return
		_restore()
	landed = false
	if dive_roll: player.dive_roll_pose.restore()
	tail_left = 0.0
	if is_instance_valid(effect): effect.fade(0.0)

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var real_delta := clampf(float(now-previous_usec)/1000000.0,0.0,.1)
	previous_usec = now
	if active or tail_left<=0.0: return
	tail_left = maxf(0.0,tail_left-real_delta)
	if is_instance_valid(effect): effect.fade(tail_left/TAIL_DURATION)

func _exit_tree() -> void:
	if active and is_instance_valid(player): _restore()
	if is_instance_valid(effect): effect.queue_free()
