extends RefCounted

const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const CITY := preload("res://scripts/preview/rooftop_diner/diner_air_traffic.gd")
const AIR := preload("res://scripts/levels/chapter_01/exterior_air_traffic.gd")
const MODELS := [CITY.CITY_CAR,CITY.SEDAN,CITY.VAN,CITY.SUV,CITY.FASTBACK,CITY.PICKUP,AIR.CITY_BUS]
const STREAMS := [
	Vector3(-6.8,-4.55,18.0),Vector3(6.3,-5.1,-16.9),Vector3(-3.2,-10.75,-14.7),
	Vector3(4.0,-15.55,16.2),
]
const DISTRICT_STREAMS := [
	Vector3(-6.45,-5.65,18.0),Vector3(6.45,-6.0,-16.9),Vector3(-3.55,-12.55,-14.7),
	Vector3(3.35,-22.2,16.2),
]
const SHUTTLE_LANE := 2
const DEEP_LANE := 3
const COMPACT_MODELS := [0,1,4]
const SHUTTLE_MODEL := 6
const SHUTTLE_SCALE := Vector3(.75,.70,.57)
const DISTRICT_SHUTTLE_SCALE := Vector3(.64,.59,.46)
const FRONT_LIMIT := 142.0
const REAR_LIMIT := 38.0
const DISTRICT_REAR_LIMIT := 50.0

class Craft:
	var rig: Node3D
	var hull: MeshInstance3D
	var trail: MeshInstance3D
	var tail: Vector3
	var red: MeshInstance3D
	var blue: MeshInstance3D
	var stream := Vector3.ZERO
	var stream_index := 0
	var start := 0.0

var traffic: Array[Craft] = []
var patrols: Array[Craft] = []
var background: Array[Craft] = []
var _ribbon: ArrayMesh
var _emergency_bar := BoxMesh.new()
var _district_study := false

func build(parent: Node3D, district_study := false) -> void:
	_district_study = district_study
	var source := AIR.new()
	_ribbon = source._make_light_ribbons()
	source.free()
	for record: Vector4 in ROUTE.TRAFFIC:
		var model := int(record.w)
		var vehicle := _craft(parent,model)
		if district_study and model==SHUTTLE_MODEL:
			vehicle.hull.set_instance_shader_parameter(&"livery",.24)
		traffic.append(vehicle)
	var red_lens := _light_material(Color("ff3855"),district_study)
	var blue_lens := _light_material(Color("56bdff"),district_study)
	for i in 3:
		var patrol := _craft(parent,3 if i!=2 else 5)
		patrol.rig.name = "PortPatrol%d" % (i+1)
		var roof_y := patrol.hull.mesh.get_aabb().end.y+.09
		patrol.red = _beacon(patrol.rig,Vector3(-.36,roof_y,.14),red_lens)
		patrol.blue = _beacon(patrol.rig,Vector3(.36,roof_y,.14),blue_lens)
		patrols.append(patrol)
	_build_streams(parent)

func build_civilian_streams(parent: Node3D) -> void:
	_district_study = true
	var source := AIR.new()
	_ribbon = source._make_light_ribbons()
	source.free()
	_build_streams(parent)

func _build_streams(parent: Node3D) -> void:
	var district_study := _district_study
	var streams := DISTRICT_STREAMS if district_study else STREAMS
	var bus_scale := DISTRICT_SHUTTLE_SCALE if district_study else SHUTTLE_SCALE
	for stream in streams.size():
		for i in 18:
			var model := (4*i+stream)%(SHUTTLE_MODEL if stream>=2 else MODELS.size())
			if district_study:
				model = (i+3*stream+floori(float(i)/4.0))%SHUTTLE_MODEL
				if stream==SHUTTLE_LANE and i%3==0:
					model = SHUTTLE_MODEL
				elif stream==DEEP_LANE:
					model = COMPACT_MODELS[i%COMPACT_MODELS.size()]
			var passing := _craft(parent,model,bus_scale)
			if district_study and model==SHUTTLE_MODEL:
				passing.hull.set_instance_shader_parameter(&"livery",.29+.09*float(i)/3.0)
			passing.stream = streams[stream]
			passing.stream_index = stream
			passing.start = float(i)*ROUTE.LOOP_LENGTH/18.0+float(stream)*10.3+sin(float(i*9+stream))*8.3
			background.append(passing)

func present(run: ROUTE, air_time: float, origin_at: float, weight := 1.0) -> void:
	var elapsed := lerpf(run.previous_elapsed,run.elapsed,weight)
	var distance := lerpf(run.previous_distance,run.distance,weight)
	var player_lane := lerpf(run.previous_lane,run.lane,weight)
	for i in traffic.size():
		var record: Vector4 = ROUTE.TRAFFIC[i]
		var at := ROUTE.traffic_distance(record,elapsed,distance)
		if _in_reach(traffic[i],at-distance):
			var point := ROUTE.point(at,ROUTE.traffic_lane(record,elapsed),
				.035*sin(air_time*2.5+at*.31),origin_at,_district_study)
			_pose(traffic[i],point,ROUTE.heading(at,_district_study)*signf(record.z),absf(record.z),0.0)
	var pursuit_live := run.outcome==ROUTE.Outcome.RUNNING
	for i in patrols.size():
		var body := patrols[i]
		var at := lerpf(run.previous_pursuit_distance[i],run.pursuit_distance[i],weight)
		var lane := lerpf(run.previous_pursuit_lane[i],run.pursuit_lane[i],weight)
		var bob := .10*sin(air_time*4.5+float(i)*1.8)
		var toward := clampf((player_lane-lane)*.027,-.17,.17)
		_pose(body,ROUTE.point(at,lane,bob,origin_at,_district_study),ROUTE.heading(at,_district_study)+Vector3(toward,0,0),
			24.0 if pursuit_live else 5.0,toward*.5)
		if _district_study:
			# These lamps pass close below the lens. Keep the housings visible as the signal rotates.
			var red_power := .5+.5*cos(air_time*TAU/1.5+float(i)*TAU/3.0)
			(body.red.material_override as StandardMaterial3D).emission_energy_multiplier = 1.25*red_power
			(body.blue.material_override as StandardMaterial3D).emission_energy_multiplier = 1.25*(1.0-red_power)
		else:
			var strobe := fposmod(air_time+float(i)*.087,.69)
			body.red.visible = strobe<.20
			body.blue.visible = strobe>.35 and strobe<.56
	present_civilian_streams(distance,air_time,origin_at)

func present_civilian_streams(distance: float, air_time: float, origin_at: float) -> void:
	for civilian in background:
		var stream := civilian.stream
		var at := ROUTE.nearest_copy(civilian.start+air_time*stream.z,distance)
		if _in_reach(civilian,at-distance):
			if _district_study:
				var position := _district_traffic_point(at,civilian.stream_index,origin_at)
				var phase := TAU*fposmod(at,ROUTE.LOOP_LENGTH)/ROUTE.LOOP_LENGTH
				position.y += .11*sin(air_time*2.0+phase*19.0+stream.y)
				var ahead := _district_traffic_point(at+.65,civilian.stream_index,origin_at)
				var behind := _district_traffic_point(at-.65,civilian.stream_index,origin_at)
				_pose(civilian,position,(ahead-behind)*signf(stream.z),absf(stream.z),0.0)
				continue
			var offset := stream.x+.42*sin(at*.061+float(stream.y))
			var point := Vector3(ROUTE.axis(at,_district_study)+offset,stream.y+.22*sin(air_time*2.0+at*.12),origin_at-at)
			var dir := ROUTE.heading(at,_district_study)
			dir.y = 0.0
			_pose(civilian,point,dir*signf(stream.z),absf(stream.z),0.0)

static func _district_traffic_point(at: float, stream_index: int, origin_at: float) -> Vector3:
	var stream: Vector3 = DISTRICT_STREAMS[stream_index]
	var height := stream.y
	if stream_index==DEEP_LANE:
		# Descend under the two lowest service bridges, including across the circuit seam.
		var first := absf(ROUTE.nearest_copy(777.0,at)-at)
		var second := absf(ROUTE.nearest_copy(995.5,at)-at)
		height -= 2.55*(1.0-smoothstep(3.0,19.0,first))
		height -= 2.25*(1.0-smoothstep(5.0,45.0,second))
	return Vector3(ROUTE.axis(at,true)+stream.x,height,origin_at-at)

func _craft(parent: Node3D, model: int, bus_scale := SHUTTLE_SCALE) -> Craft:
	var body := Craft.new()
	body.rig = Node3D.new()
	parent.add_child(body.rig)
	body.hull = MeshInstance3D.new()
	body.hull.mesh = MODELS[model]
	body.hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.rig.add_child(body.hull)
	if model==SHUTTLE_MODEL:
		# The larger shuttle was authored for the wider exterior corridor.
		body.hull.scale = bus_scale
		body.hull.material_override = AIR.PAINT
		body.hull.set_instance_shader_parameter(&"livery",.52)
	body.tail = AIR.REAR_LAMPS[AIR.CITY_BUS]*body.hull.scale if model==SHUTTLE_MODEL else body.hull.mesh.get_meta(&"rear_lamp")
	body.trail = add_trail(body.rig,body.tail)
	return body

func add_trail(parent: Node3D, tail: Vector3) -> MeshInstance3D:
	var trail := MeshInstance3D.new()
	trail.mesh = _ribbon
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.material_override = AIR.TAIL_LIGHT
	trail.custom_aabb = AABB(Vector3(-2.6,-2.0,-11),Vector3(5.2,5.0,14))
	trail.set_instance_shader_parameter(&"tail_lamp",tail)
	trail.set_instance_shader_parameter(&"half_axle",Vector3.RIGHT*tail.x)
	trail.set_instance_shader_parameter(&"end_axle",Vector3.RIGHT*tail.x)
	parent.add_child(trail)
	return trail

func _beacon(parent: Node3D, where: Vector3, finish: StandardMaterial3D) -> MeshInstance3D:
	var light := MeshInstance3D.new()
	light.mesh = _emergency_bar
	light.material_override = finish.duplicate() if _district_study else finish
	light.scale = Vector3(.60,.145,.32)
	light.position = where
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(light)
	return light

static func _pose(body: Craft, at: Vector3, forward: Vector3, speed: float, roll: float) -> void:
	var axis := forward.normalized()
	body.rig.transform = Transform3D(Basis.looking_at(axis,Vector3.UP,true).rotated(axis,roll),at)
	set_trail_length(body.trail,body.tail,clampf(speed*.22,1.1,6.6))

static func set_trail_length(trail: MeshInstance3D, tail: Vector3, length_m: float) -> void:
	var root := Vector3(0,tail.y,tail.z)
	trail.set_instance_shader_parameter(&"half_offset",root+Vector3.FORWARD*length_m*.5)
	trail.set_instance_shader_parameter(&"end_offset",root+Vector3.FORWARD*length_m)

func _in_reach(body: Craft, distance_to_car: float) -> bool:
	# Keep vehicles active behind the longer district camera boom until the whole hull clears it.
	var rear_limit := DISTRICT_REAR_LIMIT if _district_study else REAR_LIMIT
	var within := distance_to_car>-rear_limit and distance_to_car<FRONT_LIMIT
	body.rig.visible = within
	return within

static func _light_material(tint: Color, rotating: bool) -> StandardMaterial3D:
	var lit := StandardMaterial3D.new()
	if rotating:
		lit.albedo_color = tint.darkened(.64)
		lit.roughness = .73
		lit.emission_enabled = true
		lit.emission = tint
	else:
		lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lit.albedo_color = Color(tint.r*3.4,tint.g*3.4,tint.b*3.4)
	return lit
