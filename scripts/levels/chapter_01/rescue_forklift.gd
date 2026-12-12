extends "res://scripts/dream/props/drivable_forklift.gd"
## Bay vehicle. A strike is accepted only on the rescue door's real physics body.
## All driving, swept forks, contact reactions and rider animation use the common vehicle.
signal struck(speed_into_door: float, point: Vector2)
signal bumped
var target: StaticBody2D
var parked := false
var pinned := false
var bump_delay := 0.

func _physics_process(delta: float) -> void:
	if parked or pinned:
		if is_instance_valid(driver): _sync_driver()
		return
	var approaching := is_instance_valid(driver) and not destroyed and speed>0.
	var forward := get_forward_direction()
	var normal_speed := -forward.y*speed
	bump_delay = maxf(0.,bump_delay-delta)
	super._physics_process(delta)
	if not approaching or not is_instance_valid(driver) or not is_instance_valid(target): return
	for i in get_slide_collision_count():
		var contact := get_slide_collision(i)
		if contact.get_collider()!=target or contact.get_normal().y<.65: continue
		var tip := to_local(contact.get_position()).x/PIXELS_PER_METRE
		if normal_speed>=3.7 and forward.y<-.66 and tip>MODEL.CHASSIS_MAX_X-.12:
			parked = true
			reset_motion()
			struck.emit(normal_speed,contact.get_position()/PIXELS_PER_METRE)
		elif bump_delay<=0.:
			bump_delay = 1.45
			bumped.emit()
		return

func can_board(candidate: PLAYER) -> bool:
	return not parked and not pinned and super.can_board(candidate)

func _unhandled_input(event: InputEvent) -> void:
	if not active or not event is InputEventJoypadButton or not event.pressed or event.button_index!=JOY_BUTTON_X: return
	if not is_instance_valid(world.player) or world.player.phone_input_locked: return
	var used := try_exit() if is_instance_valid(driver) else board(world.player)
	if used:
		world.weapon_interaction_consumed_until_release = true
		get_viewport().set_input_as_handled()

func reset_at(at: Vector2) -> void:
	set_active(false)
	parked = false
	pinned = false
	bump_delay = 0.
	global_position = at*PIXELS_PER_METRE
	global_rotation = PI*.5
	visual.position = Vector3(at.x,0.,at.y)
	visual.rotation = Vector3(0.,-PI*.5,0.)
	restore_state({})
	set_active(true)

