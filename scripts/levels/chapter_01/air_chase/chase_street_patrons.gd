extends RefCounted

const MATERIAL := preload("res://scripts/levels/chapter_01/air_chase/chase_street_patrons.gdshader")
const BODIES := preload("res://art/characters/workers/performance.png")
const STEPS := preload("res://art/characters/workers/steps.png")
const SEATING := preload("res://scripts/story/pixel_actor_seating.gd")
const TOURIST_LAVENDER := preload("res://art/Dream/enemy/Tourist.png")
const TOURIST_RIBBONS := preload("res://art/Dream/enemy/Tourist2.png")

enum Outfit { WORKER = -1, TOURIST = 3, TOURIST_2 = 4 }

class Patron:
	var host: Node3D
	var from: Vector3
	var to: Vector3
	var seed: int
	var speed: float
	var facing := Vector3.ZERO
	var seated := false
	var route := PackedVector3Array()
	var outfit := Outfit.WORKER

class RouteWalker:
	var batch: MultiMesh
	var index: int
	var stops := PackedVector3Array()
	var metres := PackedFloat32Array()
	var speed: float
	var costume: Color

	func present(elapsed: float) -> void:
		var distance := metres[-1]
		var travel_time := distance/speed
		var leg_time := travel_time+lerpf(1.24,2.98,costume.r)
		var cycle := fposmod(elapsed+costume.r*leg_time*2.0,leg_time*2.0)
		var returning := cycle>=leg_time
		var time := cycle-leg_time if returning else cycle
		var walked := minf(time*speed,distance)
		var travel := distance-walked if returning else walked
		var end := clampi(metres.bsearch(travel),1,metres.size()-1)
		var step := inverse_lerp(metres[end-1],metres[end],travel)
		var from := stops[end-1]
		var to := stops[end]
		var heading := to-from
		heading.y = 0.0
		var turn := Basis.looking_at(heading.normalized()*(-1.0 if returning else 1.0),Vector3.UP,true)
		batch.set_instance_transform(index,Transform3D(turn,from.lerp(to,step)))
		var look := costume
		# -3 means a stationary route pose. Values at or below -4 encode the step frame.
		look.b = -4.0-floorf(fposmod(walked/.91,1.0)*32.0) if time<travel_time else -3.0
		batch.set_instance_custom_data(index,look)

var _pending: Array[Patron] = []
var _route_walkers: Array[RouteWalker] = []
var _tourists_enabled := false
var material := ShaderMaterial.new()
var _mesh := QuadMesh.new()

func _init() -> void:
	set_shader(MATERIAL)

func set_shader(shader: Shader) -> void:
	material.shader = shader
	material.set_shader_parameter(&"bodies",BODIES)
	material.set_shader_parameter(&"steps",STEPS)
	material.set_shader_parameter(&"seated",SEATING.ATLAS)
	material.set_shader_parameter(&"seat_contact",SEATING.CONTACT)
	var cells := PackedVector2Array()
	for row in 3:
		for view in 4:
			cells.append(SEATING.frame_origin(SEATING.DATA,row,view,SEATING.DATA.SIT_END))
	material.set_shader_parameter(&"seat_cells",cells)
	if _tourists_enabled:
		enable_tourists()

func enable_tourists() -> void:
	_tourists_enabled = true
	material.set_shader_parameter(&"tourist_lavender",TOURIST_LAVENDER)
	material.set_shader_parameter(&"tourist_ribbons",TOURIST_RIBBONS)

func visitor_outfit(seed: int) -> Outfit:
	if _tourists_enabled:
		match posmod(seed, 11):
			0, 1:
				return Outfit.TOURIST
			2, 3:
				return Outfit.TOURIST_2
	return Outfit.WORKER

func idle(host: Node3D, feet: Vector3, seed: int, facing := Vector3.ZERO, outfit := Outfit.WORKER) -> void:
	_add(host,feet,feet,seed,0.0,facing,false,outfit)

func sit(host: Node3D, contact: Vector3, seed: int, facing: Vector3) -> void:
	_add(host,contact,contact,seed,0.0,facing,true)

func walk(host: Node3D, from: Vector3, to: Vector3, seed: int, speed: float, outfit := Outfit.WORKER) -> void:
	if from.distance_to(to)>1.90:
		_add(host,from,to,seed,speed,Vector3.ZERO,false,outfit)

func follow_route(host: Node3D, stops: PackedVector3Array, seed: int, speed: float) -> void:
	_add(host,stops[0],stops[-1],seed,speed)
	_pending[-1].route = stops

func _add(host: Node3D, from: Vector3, to: Vector3, seed: int, speed: float,
		facing := Vector3.ZERO, seated := false, outfit := Outfit.WORKER) -> void:
	var patron := Patron.new()
	patron.host = host
	patron.from = from
	patron.to = to
	patron.seed = seed
	patron.speed = speed
	patron.facing = facing
	patron.seated = seated
	patron.outfit = outfit
	_pending.append(patron)

func flush(section: Node3D) -> void:
	if _pending.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = _mesh
	batch.instance_count = _pending.size()
	var region := AABB()
	var local_to_section := section.global_transform.affine_inverse()
	for index in _pending.size():
		var person := _pending[index]
		var local := local_to_section*person.host.global_transform
		var from := local*person.from
		var to := local*person.to
		var run := to-from
		var rotation := Basis.IDENTITY
		var pace := person.speed
		if person.speed>0.0:
			rotation = Basis.looking_at(run.normalized(),Vector3.UP,true)
			rotation.z *= run.length()
		elif not person.facing.is_zero_approx():
			rotation = Basis.looking_at(local.basis*person.facing,Vector3.UP,true)
			pace = -2.0 if person.seated else -1.0
		batch.set_instance_transform(index,Transform3D(rotation,from))
		var phase := fposmod(float(person.seed)*.19753+.153,1.0)
		var outfit := posmod(person.seed*13+index,7)
		var row := 0 if pace>=0.0 and outfit<2 else 1+outfit%2
		var scale := lerpf(.0358,.0414,phase) if row==0 else lerpf(.0406,.0462,phase)
		if _tourists_enabled and person.outfit != Outfit.WORKER:
			row = person.outfit
			scale = 1.0 / 32.0
		var costume := Color(phase,float(row),pace,scale)
		batch.set_instance_custom_data(index,costume)
		if index==0:
			region = AABB(from,Vector3.ZERO)
		region = region.expand(from).expand(to)
		if not person.route.is_empty():
			var walker := RouteWalker.new()
			walker.batch = batch
			walker.index = index
			walker.stops = local*person.route
			walker.speed = pace
			walker.costume = costume
			walker.metres.append(0.0)
			for stop in range(1,walker.stops.size()):
				var previous := walker.stops[stop-1]
				var next := walker.stops[stop]
				var stride := Vector2(next.x-previous.x,next.z-previous.z).length()
				walker.metres.append(walker.metres[-1]+stride)
				region = region.expand(next)
			_route_walkers.append(walker)
	batch.custom_aabb = region.grow(2.20)
	var instance := MultiMeshInstance3D.new()
	instance.name = "StreetPatrons"
	instance.multimesh = batch
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	instance.visibility_range_end = 184.0
	section.add_child(instance)
	_pending.clear()

func present(elapsed: float) -> void:
	material.set_shader_parameter(&"street_time",elapsed)
	for walker in _route_walkers:
		walker.present(elapsed)
