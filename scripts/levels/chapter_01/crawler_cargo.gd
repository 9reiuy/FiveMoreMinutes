extends Node3D
## One crane drop and one falling load that slides into the lift's rail.
signal event(kind: StringName, data: Dictionary)

const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const FREIGHT := preload("res://scripts/levels/chapter_01/freight_art.gd")
const ATTACK_FX := preload("res://scripts/levels/chapter_01/crawler_attack_effects.gd")
const MOTION := preload("res://scripts/levels/chapter_01/crawler_motion.gd")
const ROLL := preload("res://scripts/levels/chapter_01/crawler_cargo_roll.gd")
const SHADOW := preload("res://shaders/dream3d/office_contact_shadow.gdshader")
const WARNING_CN := preload("res://assets/fonts/fusion_pixel/fusion-pixel-12px-proportional-zh_hans.ttf")
const WARNING_EN := preload("res://assets/fonts/signage/ChakraPetch-Bold.ttf")
const DROP_SIZE := Vector2(3.8, 2.4)
const TINTS := ["slate","ochre"]
const FIREARMS := ["basic","assault_rifle","mp5","shotgun"]
const HEIGHT := 2.62
const START_HEIGHT := 9.8
const WARNING_LEAD := 3.0
const SUSPEND_TIME := .40
const STAGGER := 1.40
const BOUNCE_TIME := .22
const VERTICAL_DENT_TIME := .10
const VERTICAL_DENT_ON_HIT := .78
const ROUND_INTERVAL := 15.0
const WARNING_DELAY := ROUND_INTERVAL + SUSPEND_TIME - WARNING_LEAD
const MIN_CLEARANCE := 3.0
const ROLL_DAMAGE := 25.
const SCRAPE_INTERVAL := .072
enum Phase { WAITING, WARNING, AIRBORNE, LANDED, ROLLING, CRUSHING, BROKEN }

class Drop:
	var id: StringName
	var rolling := false
	var rect := Rect2()
	var tint := ""
	var phase := Phase.WAITING
	var age := 0.0
	var model: Node3D
	var warning: Node3D
	var warning_material: ShaderMaterial
	var warning_title: Node3D
	var crane: Node3D
	var body: StaticBody2D
	var footprint: RectangleShape2D
	var hull: MeshInstance3D
	var hit_player := false
	var hit_forklift := false

var world: Node3D
var drops: Array[Drop] = []
var debris: Array[Dictionary] = []
var random := RandomNumberGenerator.new()
var round_active := false
var last_mech_impact := Vector2.ZERO
var _next_warning_in := WARNING_DELAY
var _finished := false
var _rail_recovery := 0.0
var _fold_shell: Callable
var _rolling_shadow: MeshInstance3D

func prepare_slot(art, index: int) -> void:
	world = art.world
	name = "H06CargoDrop"
	set_process(false)
	if index==0: random.randomize()
	var drop := Drop.new()
	drop.rolling = index == 1
	drop.tint = TINTS[index]
	if drop.rolling:
		drop.id = &"H06RollingCargo"
		drop.model = FREIGHT.spawn_cc0_container(self, art.fittings, "rolling_container", Vector3.ZERO,
			ROLL.BOX, 0., drop.tint, null, false)
		drop.hull = drop.model.get_node(^"ContainerHull")
		var landing := ROLL.arrival_at(ROLL.ENTRY_TIME)
		var corner := landing.affine_inverse() * ROLL.deck_contact(landing)
		var local_hit := ROLL.TAIL_POSE.affine_inverse() * ROLL.RAIL_CONTACT
		_fold_shell = ROLL.dented_both_ends.bind(corner, local_hit)
		drop.hull.mesh = ROLL.deformed_mesh(drop.hull.mesh, {
			&"DeckImpact": ROLL.dented_landing.bind(corner),
			&"RailImpact": _fold_shell,
		})
		_build_warning(drop, ROLL.WARNING)
		var shadow_material := ShaderMaterial.new()
		shadow_material.shader = SHADOW
		shadow_material.render_priority = -1
		_rolling_shadow = MeshInstance3D.new()
		_rolling_shadow.name = "TumblingContainerGroundShadow"
		_rolling_shadow.mesh = QuadMesh.new()
		_rolling_shadow.material_override = shadow_material
		_rolling_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rolling_shadow.rotation.x = -PI * .5
		_rolling_shadow.hide()
		add_child(_rolling_shadow)
	else:
		drop.id = &"H06Cargo1"
		drop.rect = Rect2(-DROP_SIZE * .5, DROP_SIZE)
		drop.model = FREIGHT.spawn_functional_cargo_module(self, art.fittings, "arena_container", Vector3.ZERO,
			Vector3(DROP_SIZE.x, HEIGHT, DROP_SIZE.y), 0., drop.tint, drop.tint, null, false, true)
		drop.hull = drop.model.get_node(^"ISOContainer_arena_container/ContainerHull")
		var shell_offset := drop.hull.get_parent_node_3d().position
		drop.hull.mesh = ROLL.deformed_mesh(drop.hull.mesh, {&"FloorCompression": _dented_vertical.bind(shell_offset)})
		drop.crane = drop.model.get_node(^"CraneSpreaderRig")
		_build_warning(drop, drop.rect)
		drop.body = art._dynamic_freight_body(drop.id, drop.rect, false)
		drop.body.set_meta(&"shot_height_pixels", HEIGHT * MOTION.PIXELS)
		drop.footprint = (drop.body.get_child(0) as CollisionShape2D).shape
	drop.model.name = "TumblingContainer" if drop.rolling else "CraneContainer1"
	drop.model.hide()
	art.cutout.register_tree(drop.model,true)
	drops.append(drop)

func _build_warning(drop: Drop, rect: Rect2) -> void:
	var center := rect.get_center()
	drop.warning = Node3D.new()
	drop.warning.name = "RollingLaneWarning" if drop.rolling else "CargoLandingWarning"
	drop.warning.position = Vector3(center.x, .036, center.y)
	drop.warning.hide()
	add_child(drop.warning)
	var ground := ATTACK_FX.make_floor_warning(drop.warning, "HazardGroundPad", false, drop.rolling)
	ATTACK_FX.size_floor_warning(ground, rect.size * .5)
	ground.show()
	drop.warning_material = ground.material_override as ShaderMaterial
	if not drop.rolling: return
	drop.warning_material.set_shader_parameter(&"stencilled", true)
	drop.warning_title = Node3D.new()
	drop.warning_title.name = "DangerStencil"
	drop.warning.add_child(drop.warning_title)
	_add_stencil(drop.warning_title, "危险", WARNING_CN, .0105, -.34)
	_add_stencil(drop.warning_title, "DANGER", WARNING_EN, .0125, .15)

func _add_stencil(parent: Node3D, text: String, typeface: Font, pixel_size: float, z: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = typeface
	label.font_size = 48
	label.pixel_size = pixel_size
	label.modulate = Color("ff525f")
	label.outline_size = 0
	label.render_priority = 1
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	label.position = Vector3(0., .015, z)
	label.rotation.x = -PI * .5
	parent.add_child(label)

func start_countdown(intro_elapsed: float) -> void:
	_next_warning_in = maxf(WARNING_DELAY-intro_elapsed,0.)

func rolling_camera_target() -> Vector3:
	if drops.size() < 2:
		return Vector3.INF
	var rolling := drops[1]
	if rolling.phase == Phase.WARNING:
		return ROLL.arrival_at(ROLL.ENTRY_TIME * .43).origin
	if rolling.phase == Phase.ROLLING:
		return ROLL.pose_at(rolling.age + .14).origin
	if rolling.phase == Phase.CRUSHING:
		return rolling.model.position
	if _rail_recovery > 0.:
		return ROLL.RAIL_CONTACT
	return Vector3.INF

func _sample_center(area: Rect2) -> Vector2:
	return Vector2(random.randf_range(area.position.x,area.end.x),
		random.randf_range(area.position.y,area.end.y))

func _prepare_pair() -> void:
	var allowed := PLAN.ARENA_DECK.grow(-2.65)
	# Leave a clear escape strip between the moving load and the persistent cover.
	var first_x := ROLL.WARNING.end.x + MIN_CLEARANCE + DROP_SIZE.x * .5
	allowed = allowed.intersection(Rect2(first_x, allowed.position.y, allowed.end.x - first_x, allowed.size.y))
	var center := _sample_center(allowed)
	var falling := drops[0]
	falling.rect.position = center - DROP_SIZE * .5
	falling.body.position = center * MOTION.PIXELS
	falling.model.position = Vector3(center.x, START_HEIGHT, center.y)
	falling.model.rotation = Vector3.ZERO
	falling.hull.set_blend_shape_value(0, 0.)
	falling.crane.show()
	falling.warning.position = Vector3(center.x, .036, center.y)
	var rolling := drops[1]
	rolling.model.transform = ROLL.arrival_at(0.)
	rolling.hull.set_blend_shape_value(ROLL.ShellShape.DECK_IMPACT, 0.)
	rolling.hull.set_blend_shape_value(ROLL.ShellShape.RAIL_IMPACT, 0.)
	rolling.rect = _footprint_of(rolling.model.transform * ROLL.BOUNDS)
	rolling.hit_player = false
	rolling.hit_forklift = false
	rolling.warning_material.set_shader_parameter(&"cleared_lane", 0.)
	rolling.warning_title.show()
	round_active = true
	for index in drops.size():
		var drop := drops[index]
		drop.phase = Phase.WAITING
		drop.warning_material.set_shader_parameter(&"charge", 0.)
		# Each crate's age reaches zero when it is released.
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
		var previous_age := drop.age
		drop.age += delta
		if drop.phase==Phase.WAITING:
			if drop.age<-WARNING_LEAD-.00001: continue
			drop.phase = Phase.WARNING
			drop.warning.show()
			var at := drop.rect.get_center()
			world.SFX.play_world_sfx_3d(&"enemy_fire_cue",to_global(Vector3(at.x,1.,at.y)),.8,34.)
			event.emit(&"cargo_warning",{"at":at,"body":drop.id,"rolling":drop.rolling})
		if drop.phase==Phase.WARNING:
			drop.warning_material.set_shader_parameter(&"charge", clampf(1. + drop.age / WARNING_LEAD, 0., 1.))
			if drop.age<-SUSPEND_TIME-.00001: continue
			if drop.age<-.00001:
				if not drop.rolling:
					drop.model.show()
					drop.model.position.y = START_HEIGHT-(drop.age+SUSPEND_TIME)*.9
				continue
			drop.model.show()
			if drop.rolling:
				drop.phase = Phase.ROLLING
				event.emit(&"cargo_rolling", {"at":drop.rect.get_center(),"body":drop.id})
			else:
				drop.phase = Phase.AIRBORNE
				drop.crane.hide()
				event.emit(&"cargo_falling",{"at":drop.rect.get_center(),"body":drop.id})
		if drop.phase==Phase.AIRBORNE:
			hit_mech = _fall(drop,motion) or hit_mech
		elif drop.phase == Phase.ROLLING:
			_roll(drop, previous_age)
		elif drop.phase == Phase.CRUSHING:
			_crush(drop)
		elif drop.phase == Phase.LANDED and drop.age < BOUNCE_TIME + delta:
			var t := clampf(drop.age/BOUNCE_TIME,0.,1.)
			drop.model.position.y = HEIGHT*.5+sin(t*PI)*.16*(1.-t*.3)
			drop.model.rotation.z = sin(t*TAU)*.045*(1.-t)
			var settle := smoothstep(0., VERTICAL_DENT_TIME, drop.age)
			drop.hull.set_blend_shape_value(0, lerpf(VERTICAL_DENT_ON_HIT, 1., settle))
	return hit_mech

func _footprint_of(bounds: AABB) -> Rect2:
	return Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z))

func _roll(drop: Drop, previous_age: float) -> void:
	var before := drop.model.transform * ROLL.BOUNDS
	drop.model.transform = ROLL.pose_at(drop.age)
	var bounds := drop.model.transform * ROLL.BOUNDS
	var footprint := _footprint_of(bounds)
	var sweep := drop.rect.merge(footprint)
	drop.rect = footprint
	_update_rolling_shadow(footprint, bounds.position.y - ROLL.DECK_Y)
	if minf(before.position.y, bounds.position.y) < .74 and PLAN.ARENA_DECK.intersects(sweep):
		_hit_rolling_path(drop, sweep)
	if drop.age >= ROLL.ENTRY_TIME:
		var settle := smoothstep(ROLL.ENTRY_TIME, ROLL.ENTRY_TIME + ROLL.DECK_YIELD_TIME, drop.age)
		drop.hull.set_blend_shape_value(ROLL.ShellShape.DECK_IMPACT, lerpf(.68, 1., settle))
		var cleared := (footprint.position.y - ROLL.WARNING.position.y) / ROLL.WARNING.size.y
		drop.warning_material.set_shader_parameter(&"cleared_lane", clampf(cleared, 0., 1.))
		drop.warning_title.visible = cleared < .48
		if previous_age < ROLL.ENTRY_TIME:
			_roll_deck_impact(drop, true)
	if drop.age >= ROLL.SLIDE_START and previous_age < ROLL.SLIDE_START:
		_roll_deck_impact(drop, false)
	if drop.age >= ROLL.CONTACT_TIME:
		drop.phase = Phase.CRUSHING
		drop.age -= ROLL.CONTACT_TIME
		drop.warning.hide()
		var contact := to_global(ROLL.RAIL_CONTACT)
		world.SFX.play_world_sfx_3d(&"container_impact", contact, 4., 36.)
		world._firearm_fx().impact(contact, Vector3.FORWARD, &"metal", 1.10, 0.)
		world.blockout.inclined_lift.shake_on_impact(.85)
		world.request_camera_impulse(&"medium", Vector2.DOWN)
		event.emit(&"cargo_rail_contact", {"at":ROLL.RAIL_CONTACT,"body":drop.id})
		_crush(drop)
	elif drop.age >= ROLL.SLIDE_START:
		var slot := floori((drop.age - ROLL.SLIDE_START) / SCRAPE_INTERVAL)
		if previous_age < ROLL.SLIDE_START + slot * SCRAPE_INTERVAL:
			var skid_progress := (drop.age - ROLL.SLIDE_START) / (ROLL.CONTACT_TIME - ROLL.SLIDE_START)
			var runner := drop.model.position + Vector3(ROLL.HALF.x + .06, -ROLL.HALF.y, -ROLL.HALF.z + .40)
			_scrape_contact(runner, Vector3(.83, 0., -1.), lerpf(1.12, .82, skid_progress))
			if slot % 2 == 0:
				var other_runner := runner - Vector3.RIGHT * (ROLL.BOX.x + .12)
				_scrape_contact(other_runner, Vector3(-.63, 0., -1.), .48)

func _update_rolling_shadow(footprint: Rect2, clearance: float) -> void:
	var edge := .28 + minf(clearance, 2.) * .32
	var patch := footprint.grow(edge).intersection(PLAN.ARENA_DECK.grow(-.08))
	_rolling_shadow.visible = patch.has_area() and clearance < 4.5
	if not _rolling_shadow.visible:
		return
	var center := patch.get_center()
	_rolling_shadow.position = Vector3(center.x, .029, center.y)
	_rolling_shadow.scale = Vector3(patch.size.x, patch.size.y, 1.)
	var shadow_material := _rolling_shadow.material_override as ShaderMaterial
	shadow_material.set_shader_parameter(&"shadow_opacity", .52 * (1. - smoothstep(.25, 4.5, clearance)))

func _roll_deck_impact(drop: Drop, first: bool) -> void:
	var contact_pose := ROLL.pose_at(ROLL.ENTRY_TIME if first else ROLL.SLIDE_START)
	var point := ROLL.deck_contact(contact_pose) if first else Vector3(ROLL.LANE_X, ROLL.DECK_Y, ROLL.SLIDE_Z)
	var at := to_global(point)
	world.SFX.play_world_sfx_3d(&"container_impact", at, 4. if first else -7., 38.)
	if first:
		_scrape_contact(point, Vector3(-.78, 0., .84), 1.36, 1.22)
		# The blow pushes dust across the deck and out from beneath the other rim.
		var bounds := contact_pose * ROLL.BOUNDS
		var rim := Vector3(bounds.end.x - .07, ROLL.DECK_Y, point.z + .63)
		_scrape_contact(rim, Vector3(.97, 0., .23), 0., 1.12)
		world.blockout.inclined_lift.shake_on_landing()
		world.request_camera_impulse(&"medium", Vector2.DOWN)
	else:
		var edge := contact_pose * Vector3(ROLL.HALF.x + .035, ROLL.HALF.y, ROLL.HALF.z - .32)
		_scrape_contact(edge, Vector3(.63, 0., -.78), .89, .82)
		world.blockout.inclined_lift.shake_on_impact(.42)
		world.SFX.play_world_sfx_3d(&"h06_plate_shake", at, -14., 32.)
	event.emit(&"cargo_slam" if first else &"cargo_sliding", {"at":point,"body":drop.id})

func _hit_rolling_path(drop: Drop, sweep: Rect2) -> void:
	var truck = world.blockout.forklift
	if not drop.hit_forklift and is_instance_valid(truck) and truck.is_damage_runtime_active():
		if sweep.grow(.65).has_point(truck.global_position / MOTION.PIXELS):
			drop.hit_forklift = true
			truck.take_damage(ROLL_DAMAGE, Vector2.DOWN)
			drop.hit_player = drop.hit_player or truck.driver == world.player
	var feet: Vector2 = world._feet()
	if not drop.hit_player and not world.player.dead and sweep.grow(.21).has_point(feet):
		drop.hit_player = true
		world.player.receive_damage(ROLL_DAMAGE, &"h06_cargo_roll", drop.rect.get_center() * MOTION.PIXELS, Vector2.DOWN)

func _crush(drop: Drop) -> void:
	var fold := smoothstep(0., .15, drop.age)
	# The rail shape already includes the first dent, so crossfade between them.
	drop.hull.set_blend_shape_value(ROLL.ShellShape.DECK_IMPACT, 1. - fold)
	drop.hull.set_blend_shape_value(ROLL.ShellShape.RAIL_IMPACT, fold)
	var rail: MeshInstance3D = world.blockout.inclined_lift.cargo_rail
	rail.set_blend_shape_value(0, smoothstep(0., .115, drop.age))
	drop.model.position = ROLL.TAIL_POSE.origin + Vector3(0., 0., .42) * fold
	if drop.age < ROLL.CRUSH_TIME:
		return
	_rail_recovery = ROLL.RESTORE_TIME
	var at := drop.rect.get_center()
	_break(drop, at + Vector2.DOWN, &"cargo_rail", Vector2(ROLL.RAIL_CONTACT.x, ROLL.RAIL_CONTACT.z), 1.13)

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
		drop.hull.set_blend_shape_value(0, 1.)
		_break(drop,mech_at,&"cargo_fall",last_mech_impact)
		return true
	if bottom>0.: return false
	drop.hull.set_blend_shape_value(0, VERTICAL_DENT_ON_HIT)
	_impact(drop.rect)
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
	event.emit(&"cargo_landed",{"at":at,"body":drop.id})
	return false

static func _dented_vertical(point: Vector3, offset := Vector3.ZERO) -> Vector3:
	var local := point + offset
	var height := local.y + HEIGHT * .5
	var along := local.x + DROP_SIZE.x * .5
	var depth := DROP_SIZE.y * .5 - local.z
	var loaded_end := 1. - smoothstep(.13, 1.96, along)
	var front := 1. - smoothstep(.15, 1.75, depth)
	var base := 1. - smoothstep(.12, 1.38, height)
	var crease := 1. - smoothstep(.045, .60, absf(along - (.60 + .28 * height)))
	# Compress the low corner, push in its corrugations, and rack the end frame.
	var buckle := Vector3(
		loaded_end * (.15 + .32 * base) * (.36 + .64 * front),
		(.42 * loaded_end + .19 * crease) * base * (.32 + .68 * front)
			- .16 * loaded_end * front * smoothstep(1.30, HEIGHT, height),
		-front * (.15 * loaded_end + .27 * crease) * (.25 + .75 * base))
	return point + buckle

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

func _scrape_contact(point: Vector3, direction: Vector3, strength: float, smoke := 0.0) -> void:
	var axis := (global_basis * direction).normalized()
	world._firearm_fx().scrape_metal(to_global(point + direction.normalized() * .085 + Vector3.UP * .068),
		axis, strength, smoke)

func _impact(footprint: Rect2) -> void:
	# The vertical load settles on its two base rails. Push the plumes out of the footprint.
	_scrape_contact(Vector3(footprint.position.x, ROLL.DECK_Y, footprint.end.y - .10), Vector3(-.78, 0., .62), 1.11, 1.15)
	_scrape_contact(Vector3(footprint.end.x, ROLL.DECK_Y, footprint.end.y - .10), Vector3(.81, 0., .59), .90, 1.04)
	var at := footprint.get_center()
	var contact := to_global(Vector3(at.x, ROLL.DECK_Y, at.y))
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
	if drop.rolling:
		_rolling_shadow.hide()
	world.blockout.set_freight_body_enabled(drop.body,false)
	var at := drop.rect.get_center()
	var direction := origin.direction_to(at)
	if direction==Vector2.ZERO: direction = Vector2.DOWN
	if not point.is_finite(): point = origin.clamp(drop.rect.position,drop.rect.end)
	var falling := source==&"cargo_fall"
	var size := Vector3(drop.rect.size.x, HEIGHT, drop.rect.size.y)
	var base := Vector3(at.x,drop.model.position.y-HEIGHT*.5,at.y)
	var contact := Vector3(point.x,base.y+(.10 if falling else .86),point.y)
	if drop.rolling:
		size = ROLL.BOX
		base = drop.model.position - Vector3.UP * ROLL.HALF.y
		contact = ROLL.RAIL_CONTACT
	var recoil := Vector3(-direction.x,.46,-direction.y).normalized()
	if source != &"cargo_floor":
		_scrape_contact(contact, Vector3(-direction.x, 0., -direction.y), .88, .93)
	world._firearm_fx().impact(to_global(contact), recoil, &"metal", .45 + .65 * strength, 0.)
	if source==&"h06_charge":
		world.blockout.inclined_lift.shake_on_impact(.82*strength)
		world.request_camera_impulse(&"medium",direction)
	FREIGHT.spawn_container_debris(self,base,direction,size,drop.tint,debris,true,contact,falling,strength,
		drop.model.basis, _fold_shell if drop.rolling else _dented_vertical)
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
	event.emit(&"cargo_broken",{"at":at,"contact":contact,"strength":strength,"body":drop.id,"source":source,"weapon":weapon})

func _process(delta: float) -> void:
	if _rail_recovery > 0.:
		_rail_recovery = maxf(0., _rail_recovery - delta)
		var rail: MeshInstance3D = world.blockout.inclined_lift.cargo_rail
		rail.set_blend_shape_value(0, smoothstep(0., ROLL.RESTORE_TIME, _rail_recovery))
	FREIGHT.tick_container_debris(delta,debris,PLAN.ARENA_DECK)
	if debris.is_empty() and _rail_recovery == 0.: set_process(false)

func finish() -> void:
	_finished = true
	round_active = false
	_rail_recovery = 0.
	var rail: MeshInstance3D = world.blockout.inclined_lift.cargo_rail
	if is_instance_valid(rail): rail.set_blend_shape_value(0, 0.)
	if is_instance_valid(_rolling_shadow): _rolling_shadow.hide()
	for drop in drops:
		if drop.phase in [Phase.WAITING,Phase.WARNING,Phase.AIRBORNE,Phase.ROLLING,Phase.CRUSHING]:
			drop.phase = Phase.BROKEN
			drop.model.hide()
			drop.warning.hide()
