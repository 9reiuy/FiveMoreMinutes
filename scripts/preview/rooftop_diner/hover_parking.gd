extends RefCounted

const Set := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const Block := preload("res://scripts/preview/rooftop_diner/diner_block.gd")
const Traffic := preload("res://scripts/preview/rooftop_diner/diner_air_traffic.gd")
const DepartureTaxi := preload("res://scripts/preview/rooftop_diner/diner_departure_taxi.gd")
const ACCESS := Vector2(-.60,.77)
const DECK := Rect2(5.53,-4.34,3.88,8.51)
const BEVEL := Vector2(8.57,3.19)
const RAIL_X := 9.32
const BAY_X := 7.43
const BAY_WIDTH := 2.22

static func build(parent: Node3D, palette: Dictionary) -> void:
	var parking := Node3D.new()
	parking.name = "HoverParking"
	parent.add_child(parking)
	var g := Set.new(parking,palette)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("ad9165")
	paint.roughness = .94
	paint.metallic_specular = .08
	g.surfaces.parking_paint = paint
	_deck(g)
	var taxi := DepartureTaxi.new()
	taxi.name = "ParkedTaxi"
	parking.add_child(taxi)
	taxi.berth_blocker = _bay(g,taxi,taxi.hull_bounds,-2.33,3.76,0.0)
	var city_car := MeshInstance3D.new()
	city_car.name = "ParkedCityCar"
	Traffic.calibrate_vehicle_mesh(Traffic.CITY_CAR)
	city_car.mesh = Traffic.CITY_CAR
	parking.add_child(city_car)
	_bay(g,city_car,city_car.get_aabb(),2.38,3.34,PI)
	var sign := Vector3(5.56,.62,ACCESS.y+.14)
	g.box("iron",sign,Vector3(.12,.51,.41))
	g.lettering("P",sign+Vector3.LEFT*.067,.285,Color("f1dab1"),-PI*.5)
	var fixture := Vector3(9.08,1.41,.12)
	g.rod("iron",Vector3(fixture.x,0,fixture.z),fixture,.093)
	g.box("painted_rail",fixture,Vector3(.32,.16,.22))
	g.box("tube_mint",fixture+Vector3(-.11,-.083,0),Vector3(.14,.023,.16))
	g.lamp(fixture+Vector3(-.23,-.15,0),Color("b7d8df"),1.18,4.54)
	g.flush()

static func _deck(g: Set) -> void:
	# The membrane is laid on the existing podium, with a metal threshold along the patio joint.
	var rim := PackedVector3Array([
		Vector3(DECK.position.x,0,DECK.position.y),Vector3(DECK.end.x,0,DECK.position.y),
		Vector3(DECK.end.x,0,BEVEL.y),Vector3(BEVEL.x,0,DECK.end.y),Vector3(DECK.position.x,0,DECK.end.y)])
	_floor(g,rim)
	var threshold := Vector3(DECK.position.x,.008,(ACCESS.x+ACCESS.y)*.5)
	g.box("zinc",threshold,Vector3(.19,.021,ACCESS.y-ACCESS.x))
	for bolt in 5:
		g.drum("iron",threshold+Vector3(0,.015,-.53+float(bolt)*.265),Vector3(.033,.012,.033))
	var north := DECK.position.y+.07
	var south := DECK.end.y-.07
	var corner := Vector3(RAIL_X,0,BEVEL.y-.02)
	var foot := Vector3(BEVEL.x-.015,0,south)
	Block.edge(g,Vector3(5.46,0,north),Vector3(RAIL_X,0,north))
	Block.edge(g,Vector3(5.46,0,south),foot)
	Block.edge(g,Vector3(RAIL_X,0,north),corner)
	Block.edge(g,corner,foot)
	for fraction: float in [.14,.50,.86]:
		var z := lerpf(north,corner.z,fraction)
		g.box("zinc",Vector3(RAIL_X-.16,.012,z),Vector3(.18,.026,.33))

static func _floor(g: Set, rim: PackedVector3Array) -> void:
	# Match the existing chamfer at the end of the podium.
	var slab := Set.BUILDER.MeshBuilder.new()
	var points := PackedVector3Array()
	var mid := DECK.get_center()
	var center := Vector3(mid.x,0,mid.y)
	var base := Vector3.DOWN*.124
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i+1)%rim.size()]
		slab._tri(g.surfaces.asphalt_roof,center,a,b,Vector3.UP,Vector2.INF,Vector2.INF,Vector2.INF)
		slab.quad(g.surfaces.iron,a+base,b+base,b,a,Vector3.UP.cross(b-a))
		points.append(a)
		points.append(a+Vector3.DOWN*.332)
	var plate := MeshInstance3D.new()
	plate.mesh = slab.bake()
	g.root.add_child(plate)
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	var collision := CollisionShape3D.new()
	collision.name = "ParkingFloor"
	collision.shape = hull
	g.ground.add_child(collision)

static func _bay(g: Set, body: Node3D, bounds: AABB, z: float, length: float, yaw: float) -> CollisionShape3D:
	var at := Vector3(BAY_X,0,z)
	for side: float in [-1.0,1.0]:
		for end: float in [-1.0,1.0]:
			var corner := at+Vector3(side*BAY_WIDTH*.5,.009,end*length*.5)
			g.box("parking_paint",corner-Vector3(side*.22,0,0),Vector3(.49,.017,.057))
			g.box("parking_paint",corner-Vector3(0,0,end*.30),Vector3(.052,.017,.60))
			var dock_light := corner+Vector3(side*.14,0,-end*.11)
			g.box("iron",dock_light+Vector3.UP*.007,Vector3(.12,.046,.27))
			g.box("tube_gold",dock_light+Vector3.UP*.032,Vector3(.071,.015,.19))
		for offset: float in [-.69,.69]:
			var shoe := at+Vector3(side*.48,.065,offset)
			g.box("iron",shoe,Vector3(.31,.13,.45))
			g.box("tar",shoe+Vector3.UP*.072,Vector3(.27,.042,.36))

	body.basis = Basis(Vector3.UP,yaw)
	var pivot := Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	var sill := .14
	body.position = at+Vector3.UP*sill-body.basis*pivot
	var collision := g.blocker(at+Vector3.UP*(sill+bounds.size.y*.5),bounds.size)
	collision.name = body.name
	return collision
