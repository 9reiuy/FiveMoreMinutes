extends Node3D
## Night shift seen from the fixed guard camera. All distances are in the
## plateau's metre frame. The ride clock owns poses, including pauses.
const AIR = preload("res://scripts/levels/chapter_01/exterior_air_traffic.gd")
const APPROACH = preload("res://scripts/levels/chapter_01/lift_overlook/rescue_approach.gd")
const FACADE = preload("res://scripts/levels/chapter_01/lift_landmark_district.gd")
const HARDWARE = preload("res://scripts/levels/chapter_01/lift_overlook/hardware.gd")
const ART = preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const LIGHT = preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const VIADUCT = [
	Vector3(-843, 91, 447), Vector3(-193, 91, 494), Vector3(94, 91, 540),
	Vector3(637, 91, 487), Vector3(934, 91, 362)
]
# The near flights cross once. Their offscreen endpoints never loop.
const ROUTES = [
	[AIR.SALOON, Vector3(-155, 349, 860), Vector3(121, 351, 790), Vector3(391, 359, 698), Vector3(568, 364, 714), 22.7, 4.8, 0.75],
	[AIR.PANEL_VAN, Vector3(578, 362, 499), Vector3(428, 364, 647), Vector3(301, 369, 842), Vector3(212, 371, 968), 21.6, 13.9, 0.35],
	[AIR.CAB, Vector3(252, 462, 925), Vector3(328, 463, 891), Vector3(420, 465, 891), Vector3(474, 461, 856), 13.8, 3.6, 0.85],
	[AIR.SALOON, Vector3(610, 303, 544), Vector3(472, 313, 682), Vector3(370, 314, 862), Vector3(344, 327, 934), 15.3, -1.8, 0.53],
	# Keep the lower right lane clear during the inbound taxi's turn.
	[AIR.CITY_BUS, Vector3(513, 439, 804), Vector3(428, 441, 826), Vector3(350, 446, 891), Vector3(235, 449, 939), 16.2, -14.6, 0.4],
	[AIR.PANEL_VAN, Vector3(-155, 349, 860), Vector3(121, 351, 790), Vector3(391, 359, 698), Vector3(537, 364, 714), 26., -12.2, 0.67],
	[AIR.SALOON, Vector3(578, 362, 499), Vector3(428, 364, 647), Vector3(301, 369, 842), Vector3(212, 371, 968), 21.7, -14.8, 0.76],
	[AIR.PANEL_VAN, Vector3(-236, 426, 773), Vector3(93, 429, 816), Vector3(291, 436, 899), Vector3(397, 443, 927), 18.9, -20.5, 0.58],
	[AIR.CAB, Vector3(559, 391, 567), Vector3(446, 394, 717), Vector3(401, 393, 817), Vector3(407, 396, 903), 13.6, -24.7, 0.86],
	[AIR.SALOON, Vector3(-32, 308, 943), Vector3(139, 315, 811), Vector3(419, 324, 768), Vector3(562, 343, 731), 21.3, -24.8, 0.45],
]
const CARS = 6
const PITCH = 15.8
const SERVICE_SPEED = 46.5
const RAIL_HEIGHT = 3.85
var lanes: Array[ShaderMaterial] = []
var traffic = AIR.new()
var inbound: APPROACH
var line = Curve3D.new()
var train: Array[Node3D] = []
var watch: Array[SpotLight3D] = []
var banks: Array[FogVolume] = []
var rest: Array[Vector3] = []

func install(plateau: Node3D, decks: Array[PackedVector3Array]):
	name = "NightShift"
	plateau.add_child(self)
	for deck in decks:
		_make_street(deck[0], deck[1])
	_make_flights()
	inbound = APPROACH.new()
	add_child(inbound)
	inbound.install(traffic)
	_make_train()
	_watch_lamp(Vector3(339, 154, 554), Color("c1dafa"), 268., 0.5)
	_watch_lamp(Vector3(-66, 186, 657), Color("dbc9a8"), 395., 3.6)
	for obj in plateau.get_children():
		if obj is FogVolume and obj.material is ShaderMaterial and obj.material.shader == LIGHT.MIST:
			if obj.size.y == 117. or obj.size.y == 75. or obj.size.y == 53.:
				banks.append(obj)
				rest.append(obj.position)
	advance(0.)

func _make_street(a: Vector3, b: Vector3):
	# Pairs of headlights and tail lamps, on the road plane so roofs occlude them.
	var forward = (b-a).normalized()
	var strip = MeshInstance3D.new()
	var quad = QuadMesh.new()
	quad.size = Vector2(a.distance_to(b), 3.72)
	var lamps = ShaderMaterial.new()
	lamps.shader = FACADE._get_viaduct_traffic_shader()
	var seed_value = lanes.size() * .77
	lamps.set_shader_parameter(&"span_m", quad.size.x)
	lamps.set_shader_parameter(&"seed", seed_value)
	lamps.set_shader_parameter(&"speed_a", (15.7+seed_value*2.4) * .82)
	lamps.set_shader_parameter(&"speed_b", (13.3+seed_value*1.7) * .82)
	strip.mesh = quad
	strip.material_override = lamps
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.transform = Transform3D(Basis(forward, Vector3.UP.cross(forward), Vector3.UP), (a+b)*.5)
	add_child(strip)
	lanes.append(lamps)

func _make_flights():
	traffic.name = "UpperAirCorridor"
	traffic.routes = ROUTES
	traffic.trail_seconds = .145
	traffic.ribbon_finish = AIR.TAIL_LIGHT.duplicate()
	traffic.ribbon_finish.set_shader_parameter("ribbon_energy", .8)
	traffic.ribbon_finish.set_shader_parameter("ribbon_width", 1.04)
	add_child(traffic)
	for craft in traffic.vehicles:
		var body: Mesh = craft.mesh
		var socket: Vector3 = AIR.REAR_LAMPS[body]
		var nose = body.get_aabb().end.z - .13
		for side in [-1., 1.]:
			var head = Vector3(socket.x * side, socket.y, nose)
			var rear = Vector3(socket.x * side, socket.y, socket.z)
			FACADE._pinpoint_star(craft, head, 2.75, Color("ffefce"), side)
			FACADE._pinpoint_star(craft, rear, 2.6, Color("ff4932"), -side)
		var cone = Node3D.new()
		cone.position = Vector3(0., socket.y, nose)
		cone.rotation = Vector3(.10, PI, 0.)
		craft.add_child(cone)
		HARDWARE.attach_beam_cone(cone, Color("f7e1bd"), 14., .47, 1.94, .083, 1.2)
		if body == AIR.CITY_BUS:
			# Warm window bands can be seen between the passing bus's roof rails.
			var trim = ART.MeshBuilder.new()
			var raised = FACADE._solid(42., FACADE.Finish.ZINC)
			var vent = FACADE._solid(28., FACADE.Finish.STEEL)
			var top = body.get_aabb().end.y
			for z in [-2.8, 2.8]:
				trim.box(raised, Vector3(0, top, z), Vector3(1.78, .18, 2.74))
				trim.box(vent, Vector3(0, top+.1, z), Vector3(1.47, .09, 2.48))
				for j in 6:
					trim.box(raised, Vector3(0, top+.16, z+j*.39-.98), Vector3(1.44, .06, .1))
			var warm = FACADE._lamp(Color("ffd095"), 1.22)
			var glass = FACADE._lamp(Color("abc0cf"), .66)
			for sign_x in [-1., 1.]:
				for k in 9:
					var centre = Vector3(sign_x*(body.get_aabb().end.x+.01), .12, 4.-k*1.04)
					trim.box(glass if k%4 == 1 else warm, centre, Vector3(.06, .48, .76))
			FACADE._mesh(craft, &"Cabin", trim)

func _make_train():
	# Both trucks of every carriage follow the elevated alignment. Tangent
	# transitions are limited to the width of the existing viaduct at its bends.
	line.bake_interval = .9
	for i in range(VIADUCT.size()-1, -1, -1):
		var p: Vector3 = VIADUCT[i]+Vector3.UP*RAIL_HEIGHT
		if i == 0 or i == VIADUCT.size()-1:
			line.add_point(p)
		else:
			var inward = (VIADUCT[i+1]-VIADUCT[i]).normalized()
			var outward = (VIADUCT[i-1]-VIADUCT[i]).normalized()
			line.add_point(p+inward*14., Vector3.ZERO, -inward*9.33)
			line.add_point(p+outward*14., -outward*9.33, Vector3.ZERO)
	var casing = FACADE._solid(63., FACADE.Finish.ZINC)
	var iron = FACADE._solid(32., FACADE.Finish.STEEL)
	var roof = FACADE._solid(52., FACADE.Finish.STEEL)
	var warm = FACADE._lamp(Color("ffbe81"), 2.54)
	var cool = FACADE._lamp(Color("d0eafc"), 1.42)
	var head = HARDWARE.diffuser(Color("e8f5ff"), 4.2)
	var ruby = HARDWARE.diffuser(Color("ff4436"), 3.)
	for n in CARS:
		var b = ART.MeshBuilder.new()
		b.box(iron, Vector3(0, .42, 0), Vector3(3.22, .78, 15.72))
		b.box(casing, Vector3(0, 1.63, 0), Vector3(3.55, 2.53, 15.34))
		b.box(iron, Vector3(0, 1.94, 0), Vector3(3.64, 1.58, 15.39))
		b.box(roof, Vector3(0, 2.87, 0), Vector3(3.65, .46, 15.5))
		for z in [-4.3, 4.3]:
			b.box(iron, Vector3(0, 3.27, z), Vector3(2.29, .46, 4.67))
			b.box(casing, Vector3(0, 3.52, z), Vector3(1.93, .15, 4.41))
		for side in [-1., 1.]:
			for k in 8:
				var ink = cool if (k+3*n)%5 == 2 else warm
				b.box(ink, Vector3(side*1.83, 1.94, -6.33+k*1.8), Vector3(.12, 1.14, 1.39))
			b.box(cool, Vector3(side*1.62, 3.09, 0.), Vector3(.28, .14, 13.94))
			if n == 0 or n == CARS-1:
				b.box(head if n == 0 else ruby, Vector3(side*1.21, 1.5, 7.72 if n == 0 else -7.72), Vector3(.68, .76, .22))
		var unit = MeshInstance3D.new()
		unit.name = "CrossTown"+str(n)
		unit.mesh = b.bake()
		add_child(unit)
		train.append(unit)
		if n == 0:
			LIGHT._wash(unit, &"RunningLight", Vector3(0, 2., 7.9), Vector3(0, -.42, 25.), Color("cce4ff"), 34., 43., 18., 1.24)
			FACADE._pinpoint_star(unit, Vector3(0., 2.04, 7.97), 18., Color("cdeaff"), 0.)
		elif n == CARS-1:
			FACADE._pinpoint_star(unit, Vector3(0., 1.96, -7.96), 13., Color("ff4d29"), 1.)

func _watch_lamp(p: Vector3, colour: Color, reach: float, phase: float):
	var b = ART.MeshBuilder.new()
	var zinc = FACADE._solid(51., FACADE.Finish.ZINC)
	b.bar(zinc, p-Vector3.UP*8., p, 1.35)
	b.box(zinc, p-Vector3.UP*1., Vector3(3.3, 1.74, 3.3))
	FACADE._mesh(self, &"RoofPedestal", b)
	var spot = LIGHT._wash(self, &"HarbourPatrol", p, p+Vector3.FORWARD, colour, 362., reach*1.34, 6.5, .13, true)
	spot.spot_attenuation = .50
	HARDWARE.attach_beam_cone(spot, colour, reach*1.09, .72, reach*.054, .19, phase)
	FACADE._pinpoint_star(spot, Vector3(0, 0, -1.2), 14., colour, phase)
	watch.append(spot)

func _rail(distance_m: float) -> Vector3:
	return line.sample_baked(clampf(distance_m, 0., line.get_baked_length()), true)

func advance(t: float):
	for road in lanes:
		road.set_shader_parameter(&"flow_time", t)
	traffic.set_time(t)
	inbound.advance(t)
	for i in traffic.vehicles.size():
		var route = traffic.routes[i]
		var age = t + route[6]
		traffic.vehicles[i].visible = age >= 0. and age <= route[5]
	var front = 180.+SERVICE_SPEED*t
	for i in train.size():
		var distance_m = front - i*PITCH
		var a = _rail(distance_m-5.7)
		var b = _rail(distance_m+5.7)
		train[i].transform = Transform3D(Basis.looking_at(b-a, Vector3.UP, true), .5*(a+b))
	var right = Vector3(367.+88.*sin(.316*t-1.4), 168.+24.*cos(.371*t), 286.)
	var left = Vector3(-202.+106.*sin(.247*t+1.24), 162.+28.*cos(.204*t), 276.)
	watch[0].basis = Basis.looking_at(right-watch[0].position)
	watch[1].basis = Basis.looking_at(left-watch[1].position)
	for i in banks.size():
		var wind = (2.7+float(i%4)*.32)*(t-15.)
		banks[i].position = rest[i]+Vector3(wind*.54, 2.2*sin(t*.32+i), -wind*.17)
