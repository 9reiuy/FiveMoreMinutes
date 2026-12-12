extends RefCounted
## The short, playable breach at the entrance to 1-3. Time spent watching
## the two setup impacts is followed by an open dodge window for the third.
const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const MOTION := preload("res://scripts/levels/chapter_01/crawler_motion.gd")
const WINDUP_SECONDS := [.54,.31,.73]
const RAM_SPEED := [8.5,10.0,12.5]
const RAM_SOUNDS := [&"h06_gate_strike", &"h06_gate_buckle", &"h06_gate_breach"]
const PEAK_BUCKLE := [.54,1.00,1.58]
const SET_BUCKLE := [.12,.39]
const RECOIL_SECONDS := .35
const BREACH_SPEED_RETENTION := .80
const BREACH_TIMEOUT := .98
const BRAKING := 18.0
const DEBRIS_DAMAGE := 24.0

enum Phase { WINDUP, RAM, RECOIL, DEBRIS, DONE }
var phase := Phase.DONE
var hit_count := 0
var phase_age := 0.0
var dodge_at := Vector2.INF
var debris_hit := false
var _hit_point := Vector2.ZERO
var _hit_direction := Vector2.DOWN
var _recoil_to := Vector3.ZERO
var _held := false
var _saved_movement := true
var _saved_attack := true
var _keep_pose := false
var _vehicle: Node
var _vehicle_physics := false
var _vehicle_input := false
var _world
var _motion: MOTION

func start(world: Node3D, motion: MOTION) -> void:
	_world = world
	_motion = motion
	_motion.rear_gate.disabled = false
	_motion.model.hide()
	_hold_controls()
	_set_phase(Phase.WINDUP)

func active() -> bool:
	return phase!=Phase.DONE

func focus(feet: Vector2) -> Vector3:
	var runner := feet if not dodge_at.is_finite() else dodge_at.lerp(feet,.35)
	return Vector3(lerpf(PLAN.REAR_GATE.get_center().x,runner.x,.38),1.15,lerpf(12.7,runner.y,.19))

func shot_weight() -> float:
	return 1.-smoothstep(.45,.94,phase_age) if phase==Phase.DEBRIS else 1.

func _hold_controls() -> void:
	var player = _world.player
	_saved_movement = player.movement_enabled
	_saved_attack = player.attacking_enabled
	_keep_pose = player._keep_weapon_pose
	player.movement_enabled = false
	player.set_attacking_enabled(false,true)
	player.clear_scripted_locomotion()
	player.velocity = Vector2.ZERO
	_vehicle = player.mounted_vehicle
	if is_instance_valid(_vehicle):
		_vehicle_physics = _vehicle.is_physics_processing()
		_vehicle_input = _vehicle.is_processing_unhandled_key_input()
		_vehicle.call("reset_motion")
		_vehicle.set_physics_process(false)
		_vehicle.set_process_unhandled_key_input(false)
	_held = true

func _release_controls() -> void:
	if not _held: return
	_held = false
	var player = _world.player
	if not player.dead:
		player.movement_enabled = _saved_movement
		player.set_attacking_enabled(_saved_attack,_keep_pose)
	if is_instance_valid(_vehicle):
		_vehicle.set_physics_process(_vehicle_physics)
		_vehicle.set_process_unhandled_key_input(_vehicle_input)

func _set_phase(next: Phase) -> void:
	phase = next
	phase_age = 0.

func advance(delta: float, feet: Vector2) -> void:
	phase_age += delta
	var shutter = _world.blockout.rear_shutter
	var warning: Node3D = _world.blockout.rear_debris_warning
	var gate := PLAN.REAR_GATE.get_center()
	var face := gate+Vector2.DOWN*3.0
	var model := _motion.model
	match phase:
		Phase.WINDUP:
			var charge := clampf(phase_age/float(WINDUP_SECONDS[hit_count]),0.,1.)
			_motion.pose_stun(.21*smoothstep(0.,1.,charge),.095*charge)
			if charge>=1.: _set_phase(Phase.RAM)
		Phase.RAM:
			var step := model.position.move_toward(Vector3(face.x,0.,face.y),float(RAM_SPEED[hit_count])*delta)
			_world._move_mech(step,delta,true,face)
			for i in _motion.get_slide_collision_count():
				var contact := _motion.get_slide_collision(i)
				if contact.get_collider()==_motion.rear_gate.get_parent():
					_hit_shutter(contact)
					break
		Phase.RECOIL:
			_world._move_mech(model.position.move_toward(_recoil_to,5.4*delta),delta,true,face)
			var recovery := clampf(phase_age/RECOIL_SECONDS,0.,1.)
			var residual := float(SET_BUCKLE[hit_count-1])
			var flex := pow(1.-recovery,2.)*cos(recovery*PI*.95)
			shutter.buckle(lerpf(residual,float(PEAK_BUCKLE[hit_count-1]),flex))
			if recovery>=1. and (model.position.z<=_recoil_to.z+.15 or phase_age>=.82):
				if hit_count==2:
					var landing := PLAN.REAR_DEBRIS_ZONE.grow(-.30)
					dodge_at = feet.clamp(landing.position,landing.end)
					warning.show()
					_release_controls()
				_set_phase(Phase.WINDUP)
		Phase.DEBRIS:
			var takeoff: Vector2 = PLAN.CHASE_JUMPS[0].takeoff
			var at := Vector2(model.position.x,model.position.z)
			var speed := minf(RAM_SPEED[2],sqrt(2.*BRAKING*at.distance_to(takeoff)))
			var next := at.move_toward(takeoff,speed*delta)
			_world._move_mech(Vector3(next.x,0.,next.y),delta,true,takeoff+Vector2.DOWN*3.)
			if not debris_hit and PLAN.REAR_DEBRIS_ZONE.has_point(feet) and shutter.airborne_debris_hits(feet,_world.jump_lift):
				debris_hit = true
				_world.player.receive_damage(DEBRIS_DAMAGE,&"h06_shutter_debris",gate*MOTION.PIXELS,feet.direction_to(gate))
			if shutter.has_incoming_debris(): return
			warning.hide()
			var arrived := Vector2(model.position.x,model.position.z).distance_squared_to(takeoff)<.05*.05
			if arrived or phase_age>=BREACH_TIMEOUT:
				_world.checkpoint = _world.Save.CHASE
				# Sidestepping farther east puts the runner farther from the first
				# marked crossing. Allow the return step only on the initial breach.
				var extra_metres := clampf(feet.x-2.4,0.,4.5)
				if feet.y<PLAN.LOWER.east_bank.position.y:
					_world.chase_grace = 1.4 + extra_metres/maxf(1.,_world.player.movement_speed/MOTION.PIXELS)
				_world.chase_distance = _world.mech_path.get_closest_offset(Vector2(model.position.x,model.position.z))
				_set_phase(Phase.DONE)

func _hit_shutter(contact: KinematicCollision2D) -> void:
	hit_count += 1
	_hit_point = contact.get_position()/MOTION.PIXELS
	_hit_direction = -contact.get_normal()
	var shutter = _world.blockout.rear_shutter
	shutter.locate_crease(_hit_point.x)
	shutter.buckle(float(PEAK_BUCKLE[hit_count-1]))
	if hit_count==RAM_SPEED.size():
		# The solid sheet stops this sweep. Carry the incoming momentum over
		# to the next sweep as the gate, mask and fragments change together.
		_motion.velocity = _motion.approach_velocity*(MOTION.PIXELS*BREACH_SPEED_RETENTION)
		shutter.break_open(_hit_point,dodge_at,_motion.approach_velocity.dot(_hit_direction))
		_motion.rear_gate.disabled = true
		_world.blockout.reveal_rear_shutter()
		_emit_impact(true)
		_set_phase(Phase.DEBRIS)
		return
	_emit_impact(false)
	_motion.gait.reset()
	_recoil_to = _motion.model.position+Vector3.FORWARD*(.83+.17*hit_count)
	_recoil_to.y = 0.
	_set_phase(Phase.RECOIL)

func _emit_impact(rupture: bool) -> void:
	var through := Vector3(_hit_direction.x,0.,_hit_direction.y)
	var at: Vector3 = _world.to_global(Vector3(_hit_point.x,1.45,_hit_point.y)+through*.23)
	_world._firearm_fx().impact(at,(through+Vector3.UP*.32).normalized(),&"metal",1.45 if rupture else .45+.21*hit_count,.32)
	if is_instance_valid(_world.night_lighting):
		_world.night_lighting.flash_muzzle_world(at+through*.42,&"shotgun" if rupture else &"basic")
	_world.SFX.play_world_sfx_3d(RAM_SOUNDS[hit_count-1],at,0.0,37.)
	_world.blockout.aftershock.hit(_hit_point,_world._feet(),1.31 if rupture else .5+.13*hit_count)
	_world.request_camera_impulse(&"heavy" if rupture else &"medium",_hit_direction)
	if rupture:
		var effects: Node3D = _world._ensure_freight_burn().effects
		effects.emit_smoke(effects.to_local(at-Vector3.UP*.87),12,1.3,through*2.8)
