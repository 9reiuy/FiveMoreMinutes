extends Node3D
## One-way, floor-owned destruction clock. Gameplay and scenery retire together.
const CONSIST := preload("res://scripts/levels/prologue/metro/train_chapter_consist.gd")
const PARTICLES := preload("res://scripts/dream/elemental_particles_3d.gd")
const CONTACTS := preload("res://scripts/audio/contact_audio.gd")
const SPATIAL := preload("res://scripts/audio/mechanical_audio.gd")
const INTERVAL := 20.0
const WARNING_SECONDS := 2.0
const RETIRE_DISTANCE := CONSIST.D.TRAIN_LENGTH + CONSIST.D.CAR_LENGTH
const ROCKET_DRIFT_RUN := 12.0
const ROCKET_IMPACT_SHIFT := 3.0
const DEATH_DRIFT_SPEED := 16.0
const CRASH := preload("res://sfx/combat_machinery/explosion_collapse.res")
var world: Node3D
var consist: CONSIST
var elapsed_real := 0.0
var _next_deadline_real := INTERVAL
var next_car := 0
var retired: Dictionary = {}
var wrecks: Array[Dictionary] = []
var effects: Node3D
var _last_clock_usec := 0
var _strain: AudioStreamPlayer3D
var _shift: AudioStreamPlayer3D
var _travel := 0.0
var _fatal_rocket_hit := false
var _death_drift_distance := 0.0


func configure(owner_world: Node3D, player_train: CONSIST) -> void:
	world = owner_world
	consist = player_train
	name = "TrainDerailment"
	_strain = SPATIAL.voice(self, &"CouplerStrain", CONTACTS.STRAIN, Vector3.ZERO, -19.0, 42.0, &"Environment")
	_shift = SPATIAL.voice(self, &"CouplerShift", CONTACTS.SHIFT, Vector3.ZERO, -17.5, 42.0, &"Environment")
	effects = PARTICLES.new()
	effects.name = "CarExplosionEffects"
	add_child(effects)
	# A coupling is a gap, not a floor receiver for glowing ground cracks.
	var deck := effects.to_local(consist.root.to_global(Vector3(0, CONSIST.DECK_OFFSET, 0))).y
	effects.explosion.set_surface_context(deck, false)
	effects.set_wind(Vector3(-5,0,0))
	var pause_manager := get_node_or_null("/root/PauseManager")
	if pause_manager != null: pause_manager.pause_state_changed.connect(_on_pause_changed)


func _on_pause_changed(_paused: bool) -> void:
	_last_clock_usec = 0


func update_clock(enabled: bool) -> void:
	if not enabled:
		_last_clock_usec = 0
		return
	var now := Time.get_ticks_usec()
	if _last_clock_usec > 0: advance((now-_last_clock_usec)/1000000.0)
	_last_clock_usec = now


func advance(real_delta: float) -> void:
	if world.player.dead or next_car >= CONSIST.CAR_COUNT: return
	var previous := elapsed_real
	elapsed_real += maxf(0.0,real_delta)
	while next_car < CONSIST.CAR_COUNT and elapsed_real+.00001 >= _next_deadline_real:
		_derail(next_car)
		next_car += 1
		_next_deadline_real += INTERVAL
		if world.player.dead: return
	if next_car < CONSIST.CAR_COUNT:
		var remaining := _next_deadline_real - elapsed_real
		if remaining <= WARNING_SECONDS:
			var progress := 1.0 - remaining / WARNING_SECONDS
			var before := 1.0 - (_next_deadline_real - previous) / WARNING_SECONDS
			consist.warn_derailment(next_car, progress)
			# Only the current pulse survives a long frame. Do not play both at once.
			if before < .04 and progress >= .04 and progress < .50:
				CONTACTS.plant(_strain, coupling_position(next_car))
			elif before < .50 and progress >= .50 and progress < .92:
				CONTACTS.plant(_shift, coupling_position(next_car))


func derail_through(target_car: int) -> bool:
	if world.player.dead or target_car < next_car or target_car >= CONSIST.CAR_COUNT:
		return false
	# The timed deadline stays with the next live carriage after impact.
	while next_car <= target_car:
		_derail(next_car, next_car == target_car, true)
		next_car += 1
	_fatal_rocket_hit = world.player.dead
	return true


func _derail(index: int, burst := true, leave_tracks := false) -> void:
	_stop_strain()
	retired[index] = true
	var occupied: bool = world._room_id_at_position(world.player.body_collision.global_position) == index
	# Retire occupants before removing floor support, so death effects cannot
	# recover to a different live carriage or leave a weapon floating over void.
	for enemy: EmployeeEnemy in world.enemy_root.get_children():
		if int(enemy.get_meta(&"dream_room_id",-1)) != index: continue
		enemy.held_weapon_id = ""
		if not enemy.dead: enemy.force_pit_death(enemy.global_position)
		enemy.hide()
		enemy.queue_free()
	for host: Node in [world.world_weapon_root,world.world_effects_root,world.ground_debris_root,world.pickup_root]:
		for actor: Node in host.get_children():
			if int(actor.get_meta(&"dream_room_id",-1)) != index: continue
			if actor is CanvasItem: actor.hide()
			actor.queue_free()
	world._settled_blood_buckets.clear()
	restore_retired_floor_mask()
	world.employee_path_cache.clear()
	world._open_connected_rooms_cache.clear()
	world._open_boundary_edges_cache.clear()
	var car := consist.detach_tail_car(index,self)
	wrecks.append({"node":car,"base":car.transform,"travel_at":_travel,"leave_tracks":leave_tracks})
	if burst:
		_detonate_coupling(index)
	if occupied: world.player.force_hazard_death(&"train_derailment")


func coupling_position(index: int) -> Vector3:
	# The last remaining car uses its rear coupling.
	var joint_index := mini(index, CONSIST.CAR_COUNT - 2)
	return consist.root.to_global(Vector3(CONSIST.joint(joint_index), CONSIST.DECK_OFFSET + .65, 0.0))


func _detonate_coupling(index: int) -> void:
	var at := coupling_position(index)
	effects.explode(effects.to_local(at),1.5)
	var voice := AudioStreamPlayer3D.new()
	voice.stream = CRASH
	voice.bus = &"Environment"
	voice.volume_db = -27.0
	voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	voice.max_distance = 55.0
	effects.add_child(voice)
	voice.global_position = at
	voice.finished.connect(voice.queue_free)
	voice.play()
	world.request_camera_impulse(&"heavy",Vector2.LEFT)


func _stop_strain() -> void:
	if _strain != null:
		_strain.stop()
		_shift.stop()


func cancel_warning() -> void:
	_stop_strain()
	if next_car<CONSIST.CAR_COUNT and _next_deadline_real-elapsed_real<=WARNING_SECONDS:
		consist.restore_cabin_power(next_car)


func restore_retired_floor_mask() -> void:
	for index: int in retired:
		for cell: Vector2i in world.rooms[index].shape_cells:
			world.floor_cells.erase(cell)
			world.presentation_floor_cells.erase(cell)
			world.room_cells.erase(cell)
		world.room_states[index] = &"RETIRED"


func advance_wrecks_after_death(real_delta: float) -> void:
	if _fatal_rocket_hit:
		_death_drift_distance = minf(ROCKET_DRIFT_RUN, _death_drift_distance + real_delta * DEATH_DRIFT_SPEED)


func set_travel(distance: float) -> void:
	# Share the scenery's actual travel rather than a second real-time clock.
	# Pauses, the dodge slow motion and station braking then stay in sync.
	_travel = distance
	effects.position.x = -distance
	for i in range(wrecks.size()-1,-1,-1):
		var wreck: Dictionary = wrecks[i]
		var node: Node3D = wreck.node
		var behind: float = maxf(0.0,distance-wreck.travel_at)
		if wreck.leave_tracks:
			behind += _death_drift_distance
		if behind >= RETIRE_DISTANCE:
			node.queue_free()
			wrecks.remove_at(i)
			continue
		node.transform = wreck.base
		node.position.x -= behind
		if wreck.leave_tracks:
			var drift := smoothstep(0.0, ROCKET_DRIFT_RUN, behind + ROCKET_IMPACT_SHIFT)
			node.position.z -= drift * 3.6
			node.position.y -= drift * .45
			node.rotation.y += drift * .24
			node.rotation.x -= drift * .15
