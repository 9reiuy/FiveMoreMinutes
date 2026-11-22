extends Node3D
## Two crane drops on the moving lift. The real landing footprints become shot and movement cover.
signal event(kind: StringName, data: Dictionary)

const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const FREIGHT := preload("res://scripts/levels/chapter_01/freight_art.gd")
const MOTION := preload("res://scripts/levels/chapter_01/crawler_motion.gd")
const BURN := preload("res://scripts/dream/burning_effects.gd")
const FOOTPRINTS := [Vector2(3.8,2.4),Vector2(2.4,3.8)]
const TINTS := ["slate","ochre"]
const FIREARMS := ["basic","assault_rifle","mp5","shotgun"]
const HEIGHT := 2.62
const START_HEIGHT := 9.8
const WARNING_LEAD := 3.0
const SUSPEND_TIME := .40
const STAGGER := 1.40
const BOUNCE_TIME := .22
const ROUND_INTERVAL := 15.0
const WARNING_DELAY := ROUND_INTERVAL + SUSPEND_TIME - WARNING_LEAD
const MIN_CLEARANCE := 3.0
enum Phase { WAITING, WARNING, AIRBORNE, LANDED, BROKEN }

class Drop:
	var rect := Rect2()
	var tint := ""
	var phase := Phase.WAITING
	var age := 0.0
	var model: Node3D
	var warning: Node3D
	var crane: Node3D
	var body: StaticBody2D
	var footprint: RectangleShape2D

var world: Node3D
var drops: Array[Drop] = []
var debris: Array[Dictionary] = []
var random := RandomNumberGenerator.new()
var round_active := false
var last_mech_impact := Vector2.ZERO
var _next_warning_in := WARNING_DELAY
var _finished := false

func prepare_slot(art, index: int) -> void:
	world = art.world
	name = "H06CargoDrop"
	set_process(false)
	if index==0: random.randomize()
	var drop := Drop.new()
	var size: Vector2 = FOOTPRINTS[index]
	drop.rect = Rect2(-size*.5,size)
	drop.tint = TINTS[index]
	drop.model = FREIGHT.spawn_functional_cargo_module(self,art.fittings,"arena_container",
		Vector3.ZERO,Vector3(size.x,HEIGHT,size.y),0.,drop.tint,drop.tint,null,false,true)
	drop.model.name = "CraneContainer%d"%(index+1)
	drop.crane = drop.model.get_node(^"CraneSpreaderRig")
	drop.model.hide()
	art.cutout.register_tree(drop.model,true)
	drop.warning = FREIGHT.build_holographic_warning_zone(self,drop.rect,true)
	drop.body = art._dynamic_freight_body("H06Cargo%d"%(index+1),drop.rect,false)
	drop.body.set_meta(&"shot_height_pixels",HEIGHT*MOTION.PIXELS)
	drop.footprint = (drop.body.get_child(0) as CollisionShape2D).shape
	drops.append(drop)

func start_countdown(intro_elapsed: float) -> void:
	_next_warning_in = maxf(WARNING_DELAY-intro_elapsed,0.)

func _sample_center(area: Rect2) -> Vector2:
	return Vector2(random.randf_range(area.position.x,area.end.x),
		random.randf_range(area.position.y,area.end.y))

func _prepare_pair() -> void:
	var allowed := PLAN.ARENA_DECK.grow(-2.65)
	var first := _sample_center(allowed)
	var first_size := drops[0].rect.size
	var second_size := drops[1].rect.size
	var exclusion := Rect2(first-first_size*.5,first_size).grow(MIN_CLEARANCE)
	# After retries, the far corner still leaves room to move between the containers.
	var middle := allowed.get_center()
	var second := Vector2(allowed.end.x if first.x<middle.x else allowed.position.x,
		allowed.end.y if first.y<middle.y else allowed.position.y)
	for _attempt in 16:
		var candidate := _sample_center(allowed)
		if not exclusion.intersects(Rect2(candidate-second_size*.5,second_size)):
			second = candidate
			break
	round_active = true
	for index in drops.size():
		var drop := drops[index]
		var center := first if index==0 else second
		drop.rect.position = center-drop.rect.size*.5
		drop.body.position = center*MOTION.PIXELS
		drop.model.position = Vector3(center.x,START_HEIGHT,center.y)
		drop.model.rotation.z = 0.
		drop.crane.show()
		drop.warning.position = Vector3(center.x,.036,center.y)
		drop.phase = Phase.WAITING
		# Each crate's age reaches zero at the start of its fall.
		drop.age = -WARNING_LEAD-float(index)*STAGGER

func advance(delta: float, motion: MOTION, allow_new_round := true) -> bool:
	if _finished: return false
	if not round_active:
		if not allow_new_round: return false
		_next_warning_in -= delta
		if _next_warning_in>0.00001: return false
		delta = maxf(-_next_warning_in,0.)
		_prepare_pair()
	var hit_mech := false
	for drop in drops:
		if drop.phase==Phase.BROKEN: continue
		drop.age += delta
		if drop.phase==Phase.WAITING:
			if drop.age<-WARNING_LEAD-.00001: continue
			drop.phase = Phase.WARNING
			drop.warning.show()
			var at := drop.rect.get_center()
			world.SFX.play_world_sfx_3d(&"enemy_fire_cue",to_global(Vector3(at.x,1.,at.y)),.8,34.)
			event.emit(&"cargo_warning",{"at":at,"body":drop.body.name})
		if drop.phase==Phase.WARNING:
			if drop.age<-SUSPEND_TIME-.00001: continue
			drop.model.show()
			if drop.age<-.00001:
				drop.model.position.y = START_HEIGHT-(drop.age+SUSPEND_TIME)*.9
				continue
			drop.phase = Phase.AIRBORNE
			drop.crane.hide()
			event.emit(&"cargo_falling",{"at":drop.rect.get_center(),"body":drop.body.name})
		if drop.phase==Phase.AIRBORNE:
			hit_mech = _fall(drop,motion) or hit_mech
		elif drop.age<BOUNCE_TIME+delta:
			var t := clampf(drop.age/BOUNCE_TIME,0.,1.)
			drop.model.position.y = HEIGHT*.5+sin(t*PI)*.16*(1.-t*.3)
			drop.model.rotation.z = sin(t*TAU)*.045*(1.-t)
	return hit_mech

func _fall(drop: Drop, motion: MOTION) -> bool:
	var fall_time := maxf(drop.age,0.)
	drop.model.position.y = maxf(HEIGHT*.5,START_HEIGHT-.9*SUSPEND_TIME-6.8*fall_time-13.*fall_time*fall_time)
	drop.model.rotation.z = sin(drop.model.position.y*.5)*.035
	var bottom := drop.model.position.y-HEIGHT*.5
	var at := drop.rect.get_center()
	if _strikes_mech(drop,motion,bottom):
		var mech_at := Vector2(motion.model.position.x,motion.model.position.z)
		last_mech_impact = mech_at.clamp(drop.rect.position,drop.rect.end)
		var transmitted := at.direction_to(mech_at)
		world.blockout.inclined_lift.shake_on_impact(.84)
		world.request_camera_impulse(&"medium",transmitted if not transmitted.is_zero_approx() else Vector2.DOWN)
		_break(drop,mech_at,&"cargo_fall",last_mech_impact)
		return true
	if bottom>0.: return false
	_impact(at)
	drop.warning.hide()
	drop.phase = Phase.LANDED
	drop.age = 0.0
	var truck = world.blockout.forklift
	if (is_instance_valid(truck) and truck.is_damage_runtime_active()
			and drop.rect.grow(.88).has_point(truck.global_position/MOTION.PIXELS)):
		_break(drop,at,&"cargo_floor")
		return false
	_clear_player(drop.rect)
	world.blockout.set_freight_body_enabled(drop.body,true)
	event.emit(&"cargo_landed",{"at":at,"body":drop.body.name})
	return false

func _strikes_mech(drop: Drop, motion: MOTION, bottom: float) -> bool:
	var mech_height: float = motion.model.position.y
	if bottom>mech_height+2.5 or bottom+HEIGHT<mech_height: return false
	var transform_2d := drop.body.global_transform
	if drop.footprint.collide(transform_2d,motion.hull.shape,motion.hull.global_transform):
		return true
	if bottom>mech_height+1.1: return false
	for limb in motion.leg_shapes:
		for segment: CollisionShape2D in limb:
			if drop.footprint.collide(transform_2d,segment.shape,segment.global_transform): return true
	return false

func _clear_player(footprint: Rect2) -> void:
	var feet: Vector2 = world._feet()
	var margin := footprint.grow(.48)
	if not margin.has_point(feet): return
	var adjacent := [Vector2(margin.position.x-.10,feet.y),Vector2(margin.end.x+.10,feet.y),
		Vector2(feet.x,margin.position.y-.10),Vector2(feet.x,margin.end.y+.10)]
	var nearest := INF
	var safe := feet
	for candidate: Vector2 in adjacent:
		var distance := feet.distance_squared_to(candidate)
		if PLAN.ARENA_DECK.grow(-.32).has_point(candidate) and distance<nearest:
			nearest = distance
			safe = candidate
	world._place_feet(safe)

func _impact(at: Vector2) -> void:
	var effects: Node3D = BURN.install(world).effects
	var contact := to_global(Vector3(at.x,.28,at.y))
	effects.emit_smoke(effects.to_local(contact),14,1.25)
	world.SFX.play_world_sfx_3d(&"container_impact",contact,0.0,34.)
	world.blockout.inclined_lift.shake_on_landing()
	world.request_camera_impulse(&"medium",Vector2.DOWN)

func break_body(body: Object, origin: Vector2, source: StringName, point := Vector2.INF, strength := 1.) -> bool:
	for drop in drops:
		if drop.phase==Phase.LANDED and drop.body==body:
			_break(drop,origin,source,point,strength)
			return true
	return false

func break_in_radius(at: Vector2, radius: float, source: StringName) -> void:
	for drop in drops:
		if drop.phase!=Phase.LANDED: continue
		var nearest := at.clamp(drop.rect.position,drop.rect.end)
		if at.distance_squared_to(nearest)<=radius*radius: _break(drop,at,source)

func break_in_area(area: Rect2, origin: Vector2, source: StringName) -> void:
	for drop in drops:
		if drop.phase==Phase.LANDED and area.intersects(drop.rect): _break(drop,origin,source)

func _break(drop: Drop, origin: Vector2, source: StringName, point := Vector2.INF, strength := 1.) -> void:
	drop.phase = Phase.BROKEN
	if drops.all(func(slot: Drop) -> bool: return slot.phase==Phase.BROKEN):
		round_active = false
		_next_warning_in = WARNING_DELAY
	drop.model.hide()
	drop.warning.hide()
	world.blockout.set_freight_body_enabled(drop.body,false)
	var at := drop.rect.get_center()
	var direction := origin.direction_to(at)
	if direction==Vector2.ZERO: direction = Vector2.DOWN
	if not point.is_finite(): point = origin.clamp(drop.rect.position,drop.rect.end)
	var falling := source==&"cargo_fall"
	var base := Vector3(at.x,drop.model.position.y-HEIGHT*.5,at.y)
	var contact := Vector3(point.x,base.y+(.10 if falling else .86),point.y)
	var recoil := Vector3(-direction.x,.46,-direction.y).normalized()
	var effects: Node3D = BURN.install(world).effects
	effects.emit_smoke(effects.to_local(to_global(contact)),9,.95,recoil*1.25)
	world._firearm_fx().impact(to_global(contact),recoil,&"metal",.45+.65*strength,.28)
	if source==&"h06_charge":
		world.blockout.inclined_lift.shake_on_impact(.82*strength)
		world.request_camera_impulse(&"medium",direction)
	FREIGHT.spawn_container_debris(self,base,direction,
		Vector3(drop.rect.size.x,HEIGHT,drop.rect.size.y),drop.tint,debris,true,contact,falling,strength)
	set_process(true)
	# A falling load striking the crawler has no separate floor-impact callback.
	# A floor hit already played _impact before a vehicle underneath broke it.
	if source!=&"cargo_floor":
		world.SFX.play_world_sfx_3d(&"container_impact" if source==&"cargo_fall" else &"wall_break",to_global(contact),0.0 if source==&"cargo_fall" else 1.25,36.)
	var weapon: String = FIREARMS[random.randi_range(0,FIREARMS.size()-1)]
	var safe := PLAN.ARENA_DECK.grow(-.75)
	var position := (at+direction*.52).clamp(safe.position,safe.end)
	var request := {"weapon_id":weapon,"position":position*MOTION.PIXELS,
		"impulse":Vector2.ZERO,"skin_index":0,"room_id":0,"from_pit":false,
		"floor_token":world.get_current_floor_token(),"root":weakref(world.world_weapon_root)}
	world._commit_employee_weapon_drop.call_deferred(request)
	event.emit(&"cargo_broken",{"at":at,"contact":contact,"strength":strength,"body":drop.body.name,"source":source,"weapon":weapon})

func _process(delta: float) -> void:
	FREIGHT.tick_container_debris(delta,debris,PLAN.ARENA_DECK)
	if debris.is_empty(): set_process(false)

func finish() -> void:
	_finished = true
	round_active = false
	for drop in drops:
		if drop.phase in [Phase.WAITING,Phase.WARNING,Phase.AIRBORNE]:
			drop.phase = Phase.BROKEN
			drop.model.hide()
			drop.warning.hide()
