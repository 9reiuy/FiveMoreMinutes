extends RefCounted
## Occupied service terraces on broad sloped hulls. Dimensions are in city metres.

const STEEL := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const ENVELOPE := preload("res://art/h06_lift_exterior/envelope_finish.tres")
const AIR := preload("res://scripts/levels/chapter_01/exterior_air_traffic.gd")
const OCCUPIED := preload("res://art/h06_lift_exterior/lift_city_surface.tres")
const DISTANT_GROUND := preload("res://art/h06_lift_exterior/distant_city_ground.gdshader")
const HORIZON_WARDS := preload("res://art/h06_lift_exterior/horizon_ward_meshes.res")
const HARBOUR := preload("res://scripts/levels/chapter_01/lift_city_district.gd")
const FINISH := preload("res://scripts/levels/chapter_01/air_chase/chase_finishes.gd")
const PROJECTOR_MIST := preload("res://art/h06_lift_exterior/terrace_projector_mist.gdshader")
const PARCEL_CELL := 88.0
const FLOOR_TO_FLOOR := 3.35
const STREET_GRADE := [
	Vector2(-758,-91), Vector2(-853,-112), Vector2(-1200,-112),
	Vector2(-1430,-130), Vector2(-1820,-130), Vector2(-1980,-148),
]
const WARD_MESHES := [
	preload("res://art/h06_lift_exterior/meshes/paired_offices.res"),
	preload("res://art/h06_lift_exterior/meshes/terrace_offices.res"),
	preload("res://art/h06_lift_exterior/meshes/ribbon_spire.res"),
	preload("res://art/h06_lift_exterior/meshes/operations_block.res"),
	preload("res://art/h06_lift_exterior/meshes/production_hall.res"),
	preload("res://art/h06_lift_exterior/meshes/stairwell_block.res"),
]
# Normalized roof deck heights measured on the meshes above.
const WARD_ROOF_LEVELS := [.8053,.8053,.9056,.9313,1.0,.7909]
const WARD_ROOF_RISE := [7.6,8.5,9.0,5.2,0.0,5.8]
const WARD_OFFICE_GLASS := [.58,.71,.87,.27,.18,.32]
const WARD_WINDOW_COVERAGE := [.84,.52,.47,.87,.55,.94]
const FREIGHT_PARCELS := Rect2(-975.0,-822.0,1400.0,495.0)
const FREIGHT_STREET := [
	Vector2(-535,-685),Vector2(-415,-685),Vector2(-272,-691),Vector2(-169,-695),
	Vector2(-94,-694),Vector2(-56,-671),Vector2(-55,-650),
]
const DISTRICT_AVENUES := [-488.0,-296.0,-104.0,88.0,280.0,472.0,664.0]
const DISTRICT_CROSS_STREETS := [-716.0,-882.0,-1048.0,-1214.0,-1380.0,-1546.0,-1712.0]
const AVENUE := Rect2(-190.0,-1132.0,550.0,14.0)
const AVENUE_ELEVATION := -86.5
const BOULEVARD_HALF_WIDTH := 11.0
const EAST_BOULEVARD := [
	Vector2(640,-1110), Vector2(765,-1250), Vector2(873,-1410),
	Vector2(934,-1534), Vector2(1007,-1710), Vector2(1094,-1880),
	Vector2(1260,-2040), Vector2(1440,-2180), Vector2(1615,-2440), Vector2(2040,-2800),
]

# Each pair is elevation and width, as fractions of the full hull dimensions.
# Equal elevations form walkable service terraces at the setbacks.
const PROFILE := [
	Vector2(0.0,1.0), Vector2(.039,1.0), Vector2(.051,.963),
	Vector2(.235,.781), Vector2(.25,.781), Vector2(.25,.707),
	Vector2(.511,.478), Vector2(.526,.478), Vector2(.526,.412),
	Vector2(.808,.19), Vector2(.824,.19), Vector2(.824,.15),
	Vector2(1.0,.078),
]
const MAIN_BASE := Vector3(-715,-179,-4580)
const MAIN_DIMENSIONS := Vector3(4080,1445,2420)
const RESERVOIR_BASE := Vector3(2890,-182,-5570)
const RESERVOIR_DIMENSIONS := Vector3(2340,1045,1550)
# The added height layers also leave room for a lane behind the office spines.
const SPINE_BYPASS := [
	AIR.PANEL_VAN,Vector3(17,37,-619),Vector3(99,41,-627),
	Vector3(202,40,-616),Vector3(352,33,-629),114.3,27.7,.63,
]
const OVERLOOK_TRAFFIC := [
	[AIR.SALOON,Vector3(-15,150,-697),Vector3(-8,158,-798),Vector3(23,147,-922),Vector3(65,145,-1045),86.0,23.0,.64],
	[AIR.CITY_BUS,Vector3(106,184,-1105),Vector3(154,176,-1030),Vector3(98,175,-880),Vector3(62,178,-756),106.0,19.0,.48],
	[AIR.CAB,Vector3(-114,211,-918),Vector3(-83,217,-723),Vector3(-45,205,-675),Vector3(-42,202,-630),78.0,14.0,.36],
]

class Roofscape extends RefCounted:
	var quartiers: Node3D
	var horizon: Node3D
	var foundations: Array[Transform3D] = []
	var parcels: Dictionary = {}

static func preparation(city: Node3D) -> Array[Callable]:
	var envelope := _hull()
	var layout := Roofscape.new()
	return [_build_plateau.bind(city,envelope),_build_reservoir.bind(city,envelope),
		_build_atmosphere.bind(city),_start_roofscape.bind(city,layout),
		_build_quarter.bind(layout,Vector2(-735,-336),Vector2i(4,1),3117,false),
		_build_quarter.bind(layout,Vector2(-900,-453),Vector2i(6,1),3139,false),
		_build_quarter.bind(layout,Vector2(228,-319),Vector2i(1,1),3187,false),
		_build_quarter.bind(layout,Vector2(-620,-698),Vector2i(4,1),3361,false),
		_build_quarter.bind(layout,Vector2(390,-246),Vector2i(7,2),9217,false),
		_build_quarter.bind(layout,Vector2(-1640,-563),Vector2i(9,4),1107,false),
		_build_quarter.bind(layout,Vector2(88,-563),Vector2i(9,4),2089,false),
		_build_quarter.bind(layout,Vector2(-1640,-1227),Vector2i(9,6),3203,false),
		_build_quarter.bind(layout,Vector2(88,-1227),Vector2i(9,6),4413,false),
		_build_quarter.bind(layout,Vector2(-1650,-2238),Vector2i(11,6),5123,true),
		_build_quarter.bind(layout,Vector2(-3138,-2240),Vector2i(7,9),5039,true),
		_build_quarter.bind(layout,Vector2(691,-2238),Vector2i(7,6),6163,true),
		_build_quarter.bind(layout,Vector2(1812,-1390),Vector2i(7,7),6871,true),
		_build_quarter.bind(layout,Vector2(2170,-2610),Vector2i(8,7),7193,true),
		_build_quarter.bind(layout,Vector2(1645,-3835),Vector2i(11,8),8209,true),
		_build_quarter.bind(layout,Vector2(3260,-5200),Vector2i(8,11),8419,true),
		_build_quarter.bind(layout,Vector2(1410,-5230),Vector2i(9,10),8737,true),
		_infill_street_blocks.bind(layout)]

static func _build_plateau(city: Node3D, envelope: ArrayMesh) -> void:
	var plateau := city.get_node(^"Arcologies/CivicPlateau") as Node3D
	_place(plateau,MAIN_BASE,MAIN_DIMENSIONS,-15.0,envelope,31.0)
	var stations := city.get_node(^"StreetMist/NightTransit")
	_mount_station(stations.get_node(^"ArcologyLowerStation"),plateau,PROFILE[4],-123.0)
	_mount_station(stations.get_node(^"ArcologyUpperStation"),plateau,PROFILE[7],58.0)

static func _build_reservoir(city: Node3D, envelope: ArrayMesh) -> void:
	_place(city.get_node(^"Arcologies/OuterReservoir"),RESERVOIR_BASE,RESERVOIR_DIMENSIONS,-8.0,envelope,57.0)

static func _build_atmosphere(city: Node3D) -> void:
	var air := city.get_node(^"StreetMist")
	# The lookout clears the street inversion before it frames the arcology.
	LIGHTING._fog(air,"DepotInversion",Vector3(-215,-49,-1100),Vector3(1720,171,1004),.0049,
		Color("aabed1"),Color.BLACK,Vector3(.36,.43,.34))
	LIGHTING._fog(air,"ArcologyFoothillMist",Vector3(-320,-54,-2980),Vector3(3310,223,1340),.0040,
		Color("a8bad6"),Color.BLACK,Vector3(.35,.44,.35))
	LIGHTING._fog(air,"HorizonInversion",Vector3(2210,-16,-4540),Vector3(6800,308,3690),.0031,
		Color("a4b7e0"),Color(.046,.078,.138),Vector3(.37,.45,.33))
	var glow := OmniLight3D.new()
	glow.name = "FoundationsWorklights"
	glow.position = Vector3(360,-51,-3200)
	glow.light_color = Color("a1b9d6")
	glow.light_energy = 2.05
	glow.omni_range = 468.0
	glow.omni_attenuation = .52
	air.add_child(glow)
	glow.light_volumetric_fog_energy = 3.8

static func _mount_station(station: Node3D, plateau: Node3D, terrace: Vector2, along: float) -> void:
	station.reparent(plateau,false)
	station.transform = Transform3D(Basis.IDENTITY,Vector3(along,
		terrace.x*MAIN_DIMENSIONS.y,terrace.y*MAIN_DIMENSIONS.z*.5-8.0))

static func _start_roofscape(city: Node3D, layout: Roofscape) -> void:
	# The old warehouse shell hid the streets from the overlook.
	city.get_node(^"CityDepth/Megastructure").hide()
	var root := Node3D.new()
	root.name = "OverlookCity"
	city.add_child(root)
	layout.quartiers = Node3D.new()
	layout.quartiers.name = "ArcologyNeighbourhoods"
	root.add_child(layout.quartiers)
	layout.horizon = Node3D.new()
	layout.horizon.name = "DistantDistricts"
	root.add_child(layout.horizon)
	for path: NodePath in [^"Arcologies/CivicPlateau/Envelope",^"Arcologies/OuterReservoir/Envelope"]:
		var hull := city.get_node(path) as MeshInstance3D
		layout.foundations.append(hull.global_transform.affine_inverse()*city.global_transform)
	var basin_material := (city.get_node(^"Arcologies/CityStreets") as MeshInstance3D).material_override as ShaderMaterial
	var extension := MeshInstance3D.new()
	extension.name = "StreetExtension"
	var basin := PlaneMesh.new()
	basin.size = Vector2(10620.0,5160.0)
	extension.mesh = basin
	extension.position = Vector3(540.0,-148.08,-5100.0)
	var distance_finish := ShaderMaterial.new()
	distance_finish.shader = DISTANT_GROUND
	distance_finish.set_shader_parameter(&"scans",basin_material.get_shader_parameter(&"scans"))
	extension.material_override = distance_finish
	extension.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(extension)
	_east_streets(root,basin_material)
	_upper_avenue(root)
	_build_boulevard(root,city.get_node(^"StreetMist"),layout.parcels)
	_freight_streets(root,city.get_node(^"StreetMist"),layout.parcels)
	_clear_infrastructure_sites(city,layout.foundations,layout.parcels)
	_existing_parcels(city,layout.parcels)
	for block: Array in HARBOUR.BLOCKS.values():
		_add_parcel(layout.parcels,(block[0] as Rect2).grow(2.6))
	_add_parcel(layout.parcels,HARBOUR.TERMINAL_FOOTPRINT.grow(1.8))
	_add_parcel(layout.parcels,AVENUE.grow(4.0))
	_freight_courts(layout)

static func _freight_courts(layout: Roofscape) -> void:
	# Broad assembly shops occupy the parcels facing the access road.
	var buildings: Array[Array] = [[],[],[],[],[],[]]
	for shop: Array in [
		[Vector2(-146,-650),Vector3(34,43.55,23),3],
		[Vector2(-251,-727),Vector3(34,33.5,23),4],
		[Vector2(-92,-638),Vector3(28,36.85,26),5],
		[Vector2(-288,-740),Vector3(24,26.8,20),4],
	]:
		var at: Vector2 = shop[0]
		var size: Vector3 = shop[1]
		var plot := Rect2(at-Vector2(size.x,size.z)*.5,Vector2(size.x,size.z)).grow(1.4)
		if _parcel_is_occupied(layout.parcels,plot):
			continue
		_add_parcel(layout.parcels,plot)
		var floor_y := _street_elevation(at.y-size.z*.65)
		var pose := Transform3D(Basis.from_scale(size),Vector3(at.x,floor_y,at.y))
		buildings[shop[2]].append(pose)
	var courts := Node3D.new()
	courts.name = "FreightCourts"
	layout.quartiers.add_child(courts)
	_add_ward(courts,buildings,false)

static func _build_quarter(layout: Roofscape, origin: Vector2, count: Vector2i,
		seed: int, deep: bool) -> void:
	var shapes: Array[Array] = []
	for model in WARD_MESHES:
		shapes.append([])
	var random := RandomNumberGenerator.new()
	random.seed = seed
	var block := Vector2(213.0,175.0) if deep else Vector2(192.0,166.0)
	var plots := Vector2i(5,4) if deep else Vector2i(5,5)
	var spacing := Vector2(38.0,37.0) if deep else Vector2(33.0,28.5)
	for street in count.y:
		for avenue in count.x:
			var anchor := origin+Vector2(block.x*avenue,-block.y*street)
			var commercial := (avenue+street*2+seed)%7<2
			for row in plots.y:
				for column in plots.x:
					var at := anchor+Vector2(18.0+column*spacing.x,-16.0-row*spacing.y)
					at += Vector2(random.randf_range(-2.3,2.3),random.randf_range(-2.8,2.8))
					var footprint := Vector2(random.randf_range(.71,.92),random.randf_range(.70,.93))*spacing
					var variation := (avenue+row*3+column+random.randi_range(0,3))%3
					var stories := random.randi_range(5,11)
					var shape := variation+3
					if FREIGHT_PARCELS.has_point(at):
						stories = random.randi_range(4,12)
					elif commercial and column==1 and row in [0,2]:
						stories = random.randi_range(25,40)
						shape = variation
					elif commercial or row==0 or random.randf()<.47:
						stories = random.randi_range(12,22)
						shape = variation
					var height := float(stories)*FLOOR_TO_FLOOR+float(WARD_ROOF_RISE[shape])
					var ground_y := _street_elevation(at.y-footprint.y*.66)
					var size := Vector3(footprint.x,height,footprint.y)
					var turn := Basis(Vector3.UP,random.randf_range(-.115,.115)).scaled_local(size)
					var pose := Transform3D(turn,Vector3(at.x,ground_y,at.y))
					var model: Mesh = WARD_MESHES[shape]
					var bounds := pose*model.get_aabb()
					var parcel := Rect2(Vector2(bounds.position.x,bounds.position.z),
						Vector2(bounds.size.x,bounds.size.z)).grow(.7)
					if _crosses_foundation(bounds,layout.foundations) or _parcel_is_occupied(layout.parcels,parcel):
						continue
					_add_parcel(layout.parcels,parcel)
					shapes[shape].append(pose)
	var parent := layout.horizon if deep else layout.quartiers
	var sector := Node3D.new()
	sector.name = StringName("Quarter%d"%seed)
	parent.add_child(sector)
	_add_ward(sector,shapes,deep)

static func _infill_street_blocks(layout: Roofscape) -> void:
	var shapes: Array[Array] = [[],[],[],[],[],[]]
	var random := RandomNumberGenerator.new()
	random.seed = 6181
	for row in 37:
		for column in 49:
			var at := Vector2(-534+column*24,-828-row*24)
			at += Vector2(random.randf_range(-4.5,4.5),random.randf_range(-5.0,5.0))
			var footprint := Vector2(random.randf_range(12.0,19.0),random.randf_range(11.0,18.0))
			var plot := Rect2(at-footprint*.5,footprint).grow(2.2)
			if _parcel_is_occupied(layout.parcels,plot):
				continue
			var shape := 3+random.randi_range(0,2)
			var height := float(random.randi_range(2,6))*FLOOR_TO_FLOOR+float(WARD_ROOF_RISE[shape])
			var size := Vector3(footprint.x,height,footprint.y)
			var floor_y := _street_elevation(at.y-footprint.y*.50)
			var pose := Transform3D(Basis.from_scale(size),Vector3(at.x,floor_y,at.y))
			if _crosses_foundation(pose*WARD_MESHES[shape].get_aabb(),layout.foundations):
				continue
			_add_parcel(layout.parcels,plot)
			shapes[shape].append(pose)
	var blocks := Node3D.new()
	blocks.name = "StreetLevelBlocks"
	layout.quartiers.add_child(blocks)
	_add_ward(blocks,shapes,false)

static func _street_elevation(z: float) -> float:
	var previous: Vector2 = STREET_GRADE.front()
	if z>=previous.x:
		return previous.y
	for index in range(1,STREET_GRADE.size()):
		var next: Vector2 = STREET_GRADE[index]
		if z>=next.x:
			return lerpf(previous.y,next.y,inverse_lerp(previous.x,next.x,z))
		previous = next
	return previous.y

static func _east_streets(root: Node3D, material: Material) -> void:
	var plan := STEEL.MeshBuilder.new()
	var limits: Array[float] = [-1120,-1200,-1430,-1820,-1980,-2530]
	for index in range(1,limits.size()):
		var z0 := limits[index-1]
		var z1 := limits[index]
		var a := _street_elevation(z0)-.065
		var b := _street_elevation(z1)-.065
		plan.quad(material,Vector3(1840,a,z0),Vector3(4370,a,z0),
			Vector3(4370,b,z1),Vector3(1840,b,z1),Vector3.UP)
	var district := MeshInstance3D.new()
	district.name = "EastStreetExtension"
	district.mesh = plan.bake()
	district.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(district)

static func _build_boulevard(root: Node3D, air: Node3D, parcels: Dictionary) -> void:
	var guide := Curve2D.new()
	guide.bake_interval = 14.0
	for index in EAST_BOULEVARD.size():
		var at: Vector2 = EAST_BOULEVARD[index]
		var before: Vector2 = EAST_BOULEVARD[maxi(0,index-1)]
		var after: Vector2 = EAST_BOULEVARD[mini(index+1,EAST_BOULEVARD.size()-1)]
		var tangent := (after-before)*.155
		guide.add_point(at,-tangent,tangent)
	var course := guide.get_baked_points()
	var marked := STEEL.MeshBuilder.new()
	var asphalt := StandardMaterial3D.new()
	asphalt.albedo_color = Color("242935")
	asphalt.roughness = .84
	asphalt.emission_enabled = true
	asphalt.emission = Color("8c5838")
	asphalt.emission_energy_multiplier = .18
	var structure := StandardMaterial3D.new()
	structure.albedo_color = Color("343b45")
	structure.roughness = .91
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color("cb9f6b")
	lamp.emission_enabled = true
	lamp.emission = Color("ffc17f")
	lamp.emission_energy_multiplier = 1.75
	var shoulder := StandardMaterial3D.new()
	shoulder.albedo_color = Color("4b443f")
	shoulder.roughness = .76
	shoulder.emission_enabled = true
	shoulder.emission = Color("c98d54")
	shoulder.emission_energy_multiplier = .54
	var lane_paint := StandardMaterial3D.new()
	lane_paint.albedo_color = Color("c1a892")
	lane_paint.emission_enabled = true
	lane_paint.emission = Color("aa744e")
	lane_paint.emission_energy_multiplier = .31
	var ground_clearance := BOULEVARD_HALF_WIDTH+5.0
	var last_edge := Vector3.ZERO
	var last_point := Vector3.ZERO
	var distance := 0.0
	var pillar_at := 30.0
	for step in course.size():
		var point := course[step]
		var before := course[maxi(0,step-1)]
		var after := course[mini(step+1,course.size()-1)]
		var cross := (after-before).orthogonal().normalized()*BOULEVARD_HALF_WIDTH
		var edge := Vector3(cross.x,0,cross.y)
		var here := _boulevard_surface(point)
		if step>0:
			marked.quad(asphalt,last_point-last_edge,last_point+last_edge,here+edge,here-edge,Vector3.UP)
			for side: float in [-1.0,1.0]:
				var bank := last_point+last_edge*side
				var next_bank := here+edge*side
				var barrier := Vector3.UP*.78
				marked.quad(structure,bank+barrier,next_bank+barrier,
					next_bank-Vector3.UP*2.15,bank-Vector3.UP*2.15,edge*side)
				var kerb := Vector3.UP*.042
				var shoulder_start := last_point+last_edge*side*.75+kerb
				var shoulder_end := here+edge*side*.75+kerb
				marked.quad(shoulder,shoulder_start,bank+kerb,next_bank+kerb,shoulder_end,Vector3.UP)
				var line := last_point+last_edge*side*.91+Vector3.UP*.10
				var end_line := here+edge*side*.91+Vector3.UP*.10
				marked.bar(lamp,line.lerp(end_line,.04),line.lerp(end_line,.70),.73)
			var divider := Vector3.UP*.045
			marked.bar(lane_paint,last_point.lerp(here,.13)+divider,last_point.lerp(here,.56)+divider,.30)
			_add_parcel(parcels,Rect2(before,Vector2.ZERO).expand(point).grow(ground_clearance))
			distance += point.distance_to(before)
			if distance>=pillar_at:
				pillar_at += 63.0
				var support_y := _street_elevation(point.y)-2.3
				var height := here.y-support_y
				if height>4.0:
					marked.box(structure,Vector3(point.x,support_y+height*.5,point.y),
						Vector3(5.8,height,5.6))
					marked.bar(structure,here-edge*.88-Vector3.UP*1.92,
						here+edge*.88-Vector3.UP*1.92,2.45)
		last_point = here
		last_edge = edge
	var avenue := MeshInstance3D.new()
	avenue.name = "EastBoulevard"
	avenue.mesh = marked.bake()
	avenue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(avenue)
	for stop: int in [2,4,6,8]:
		var junction: Vector2 = EAST_BOULEVARD[stop]
		var at := _boulevard_surface(junction)
		LIGHTING._fog(air,StringName("BoulevardMist%d"%stop),at+Vector3.UP*16.0,Vector3(153,90,184),
			.009,Color("e4b490"),Color(.29,.142,.066),Vector3(.39,.45,.35))
		if stop==2 or stop==4:
			var pool := OmniLight3D.new()
			pool.name = StringName("BoulevardLights%d"%stop)
			pool.position = at+Vector3.UP*22.0
			pool.light_color = Color("ffad6e")
			pool.light_energy = 3.10
			pool.light_volumetric_fog_energy = 3.50
			pool.omni_range = 124.0
			pool.omni_attenuation = .78
			air.add_child(pool)

static func _boulevard_surface(point: Vector2) -> Vector3:
	var rise := smoothstep(1110.0,1395.0,-point.y)*(1.0-smoothstep(2410.0,2800.0,-point.y))
	return Vector3(point.x,_street_elevation(point.y)+.18+rise*36.0,point.y)

static func _freight_streets(root: Node3D, air: Node3D, parcels: Dictionary) -> void:
	var network := STEEL.MeshBuilder.new()
	var asphalt := FINISH._concrete(FINISH.BITUMEN,FINISH.BITUMEN_NORMAL,FINISH.BITUMEN_ROUGH,
		Color("a1a7ad"),.031,.43)
	var kerb := FINISH._concrete(FINISH.CONCRETE,FINISH.CONCRETE_NORMAL,FINISH.CONCRETE_ROUGH,
		Color("9ba09c"),.063,.42)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("bcac86")
	paint.roughness = .84
	paint.emission_enabled = true
	paint.emission = Color("b29674")
	paint.emission_energy_multiplier = .32
	var lamp_housing := StandardMaterial3D.new()
	lamp_housing.albedo_color = Color("47505a")
	lamp_housing.roughness = .92
	var lens := StandardMaterial3D.new()
	lens.albedo_color = Color("ffdbaa")
	lens.emission_enabled = true
	lens.emission = Color("ffc48c")
	lens.emission_energy_multiplier = 1.3
	var alleys := [
		FREIGHT_STREET,
		[Vector2(-415,-782),Vector2(-415,-685),Vector2(-415,-572)],
		[Vector2(-221,-770),Vector2(-221,-693),Vector2(-222,-620)],
	]
	for x: float in DISTRICT_AVENUES:
		var avenue: Array[Vector2] = [Vector2(x,DISTRICT_CROSS_STREETS.front())]
		for level: Vector2 in STREET_GRADE:
			if level.x<avenue[0].y and level.x>DISTRICT_CROSS_STREETS.back():
				avenue.append(Vector2(x,level.x))
		avenue.append(Vector2(x,DISTRICT_CROSS_STREETS.back()))
		alleys.append(avenue)
	for z: float in DISTRICT_CROSS_STREETS:
		alleys.append([Vector2(DISTRICT_AVENUES.front(),z),Vector2(DISTRICT_AVENUES.back(),z)])
	for index in alleys.size():
		var course: Array = alleys[index]
		var width := 6.2 if index==0 else (4.1 if index<3 else 5.8)
		var offset_y := .11 if index<3 else (.14 if index<3+DISTRICT_AVENUES.size() else .20)
		var previous := Vector3.ZERO
		var previous_edge := Vector3.ZERO
		for leg in course.size():
			var at: Vector2 = course[leg]
			var before: Vector2 = course[maxi(leg-1,0)]
			var after: Vector2 = course[mini(leg+1,course.size()-1)]
			var bank := (after-before).orthogonal().normalized()*width
			var edge := Vector3(bank.x,0,bank.y)
			var center := Vector3(at.x,_street_elevation(at.y)+offset_y,at.y)
			if leg>0:
				network.quad(asphalt,previous-previous_edge,previous+previous_edge,
					center+edge,center-edge,Vector3.UP)
				for side: float in [-1.0,1.0]:
					var from := previous+previous_edge*side+Vector3.UP*.13
					var to := center+edge*side+Vector3.UP*.13
					network.quad(kerb,from,from+previous_edge.normalized()*side*1.1,
						to+edge.normalized()*side*1.1,to,Vector3.UP)
				if index==0 or index>=3:
					var stripes := maxi(1,roundi(previous.distance_to(center)/13.0))
					for stripe in stripes:
						var phase := float(stripe)/stripes
						var marker := previous.lerp(center,phase)
						if index>=3 and _at_intersection(marker,index<3+DISTRICT_AVENUES.size()):
							continue
						network.bar(paint,marker+Vector3.UP*.05,
							previous.lerp(center,phase+.31/stripes)+Vector3.UP*.05,.22)
						if index>=3 and (stripe+2*index)%5==0:
							var stand := marker+edge*float(1-(index%2)*2)*1.18
							network.box(lamp_housing,stand+Vector3.UP*3.3,Vector3(.26,6.6,.26))
							network.box(lens,stand+Vector3.UP*6.55,Vector3(.84,.26,.64))
				_add_parcel(parcels,Rect2(before,Vector2.ZERO).expand(at).grow(width+2.0))
			previous = center
			previous_edge = edge
	for at: Vector2 in [Vector2(-408,-693),Vector2(-272,-698),Vector2(-101,-701)]:
		var foot := Vector3(at.x,_street_elevation(at.y),at.y)
		var head := foot+Vector3(0,10.0,2.2)
		network.box(lamp_housing,foot+Vector3.UP*4.98,Vector3(.37,9.96,.37))
		network.bar(lamp_housing,foot+Vector3.UP*10.0,head,.28)
		network.box(lens,head-Vector3.UP*.13,Vector3(.97,.22,.64))
		LIGHTING._wash(air,&"FreightStreetLamp",head-Vector3.UP*.27,
			foot+Vector3(6.0,0,6.6),Color("f9c18a"),8.2,43.0,56.0,2.8)
	LIGHTING._fog(air,"FreightStreetMist",Vector3(-252,-73,-689),Vector3(418,45,111),
		.008,Color("d4b6a0"),Color(.107,.055,.029),Vector3(.29,.42,.33))
	for xz: Vector2 in [Vector2(-296,-1048),Vector2(-104,-1380),Vector2(88,-882),Vector2(472,-1214),
			Vector2(88,-1546),Vector2(280,-1380)]:
		var cool := xz.x<=-104.0 or xz.x==88.0
		var glow := OmniLight3D.new()
		glow.name = "JunctionLight"
		glow.position = Vector3(xz.x,_street_elevation(xz.y)+16.0,xz.y)
		glow.light_color = Color("89c6e2") if cool else Color("ffc397")
		glow.light_energy = 2.6
		glow.light_volumetric_fog_energy = 4.3
		glow.omni_range = 105.0
		glow.omni_attenuation = 1.3
		air.add_child(glow)
	var strip := MeshInstance3D.new()
	strip.name = "FreightStreets"
	strip.mesh = network.bake()
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(strip)

static func _at_intersection(at: Vector3, north_south: bool) -> bool:
	var axis: Array = DISTRICT_CROSS_STREETS if north_south else DISTRICT_AVENUES
	var station := at.z if north_south else at.x
	for crossing: float in axis:
		if absf(station-crossing)<10.0:
			return true
	return false

static func _crosses_foundation(bounds: AABB, foundations: Array[Transform3D]) -> bool:
	for to_hull: Transform3D in foundations:
		var parcel := to_hull*bounds
		if parcel.position.x<.513 and parcel.end.x>-.513 and parcel.position.z<.519 and parcel.end.z>-.519:
			return true
	return false

static func _clear_infrastructure_sites(city: Node3D, foundations: Array[Transform3D],
		street_parcels: Dictionary) -> void:
	# Reserve the foundations and the right-of-way before keeping the older lots.
	var city_space := city.global_transform.affine_inverse()
	for ward: MultiMeshInstance3D in city.get_node(^"Arcologies/BeyondTheHorizon").get_children():
		var batch := ward.multimesh
		var frame := city_space*ward.global_transform
		var mesh_bounds := batch.mesh.get_aabb()
		var remaining: Array[Transform3D] = []
		for lot in batch.instance_count:
			var pose := batch.get_instance_transform(lot)
			var bounds := frame*pose*mesh_bounds
			var footprint := Rect2(Vector2(bounds.position.x,bounds.position.z),
				Vector2(bounds.size.x,bounds.size.z))
			if not _crosses_foundation(bounds,foundations) and not _parcel_is_occupied(street_parcels,footprint):
				remaining.append(pose)
		if remaining.size()==batch.instance_count:
			continue
		var trimmed := MultiMesh.new()
		trimmed.transform_format = MultiMesh.TRANSFORM_3D
		trimmed.mesh = batch.mesh
		trimmed.instance_count = remaining.size()
		for lot in remaining.size():
			trimmed.set_instance_transform(lot,remaining[lot])
		ward.multimesh = trimmed

static func _add_ward(root: Node3D, by_mesh: Array[Array], deep: bool) -> void:
	var models: Array = HORIZON_WARDS.get_meta(&"ward_meshes") if deep else WARD_MESHES
	for index in by_mesh.size():
		if by_mesh[index].is_empty():
			continue
		var houses := MultiMesh.new()
		houses.transform_format = MultiMesh.TRANSFORM_3D
		houses.mesh = models[index]
		houses.instance_count = by_mesh[index].size()
		for lot in houses.instance_count:
			houses.set_instance_transform(lot,by_mesh[index][lot])
		var ward := MultiMeshInstance3D.new()
		ward.name = StringName("Ward%d"%index)
		ward.multimesh = houses
		ward.material_override = OCCUPIED
		ward.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ward)
		ward.set_instance_shader_parameter(&"variation",12.3+float(index)*8.1)
		ward.set_instance_shader_parameter(&"office",WARD_OFFICE_GLASS[index])
		ward.set_instance_shader_parameter(&"skyline_glazing",WARD_WINDOW_COVERAGE[index])
		ward.set_instance_shader_parameter(&"roof_service_height",WARD_ROOF_LEVELS[index])
		ward.set_instance_shader_parameter(&"roof_service_rise",WARD_ROOF_RISE[index])
		ward.set_instance_shader_parameter(&"window_brightness",.97 if deep else 1.16)
		ward.set_instance_shader_parameter(&"floor_height",FLOOR_TO_FLOOR)

static func _existing_parcels(city: Node3D, grid: Dictionary) -> void:
	var city_space := city.global_transform.affine_inverse()
	for path: NodePath in [^"Backdrop",^"LowerCity",^"StreetMist/NightTransit",
			^"ElevatedGuidePiers",^"Arcologies/UrbanQuarters",
			^"Arcologies/InterchangeTowers",^"Arcologies/CanalWard",^"Arcologies/BeyondTheHorizon",^"Arcologies/StreetFronts"]:
		var group := city.get_node_or_null(path)
		if group==null:
			continue
		for part: GeometryInstance3D in group.find_children("*","GeometryInstance3D",true,false):
			var frame := city_space*part.global_transform
			if part is MeshInstance3D and part.mesh != null:
				_reserve(grid,frame*part.get_aabb())
			elif part is MultiMeshInstance3D and part.multimesh != null:
				var batch := part.multimesh as MultiMesh
				var bounds := batch.mesh.get_aabb()
				for lot in batch.instance_count:
					_reserve(grid,frame*batch.get_instance_transform(lot)*bounds)

static func _reserve(grid: Dictionary, bounds: AABB) -> void:
	if bounds.size.y<2.3:
		return
	_add_parcel(grid,Rect2(Vector2(bounds.position.x,bounds.position.z),
		Vector2(bounds.size.x,bounds.size.z)).grow(1.0))

static func _add_parcel(grid: Dictionary, plot: Rect2) -> void:
	var region := _parcel_cells(plot)
	for x in range(region.position.x,region.end.x):
		for z in range(region.position.y,region.end.y):
			var address := Vector2i(x,z)
			if not grid.has(address):
				grid[address] = []
			grid[address].append(plot)

static func _parcel_is_occupied(grid: Dictionary, plot: Rect2) -> bool:
	var region := _parcel_cells(plot)
	for x in range(region.position.x,region.end.x):
		for z in range(region.position.y,region.end.y):
			var address := Vector2i(x,z)
			if not grid.has(address):
				continue
			for reserved: Rect2 in grid[address]:
				if reserved.intersects(plot):
					return true
	return false

static func _parcel_cells(plot: Rect2) -> Rect2i:
	var start := Vector2i((plot.position/PARCEL_CELL).floor())
	var finish := Vector2i((plot.end/PARCEL_CELL).ceil())
	return Rect2i(start,finish-start)

static func _upper_avenue(root: Node3D) -> void:
	var deck := STEEL.MeshBuilder.new()
	var body := StandardMaterial3D.new()
	body.albedo_color = Color("242b2f")
	body.roughness = .91
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = Color("a1b9bc")
	light.emission_enabled = true
	light.emission = Color("a8c0ba")
	light.emission_energy_multiplier = .40
	var middle := AVENUE.get_center()
	var line := Vector3(middle.x,AVENUE_ELEVATION,middle.y)
	var span := AVENUE.size.x
	deck.box(body,line,Vector3(span,2.65,13.4))
	for side: float in [-1.0,1.0]:
		deck.box(body,line+Vector3(0,1.8,side*6.2),Vector3(span,.91,.57))
		for lamp in 32:
			var x := -span*.5+12.0+float(lamp)*17.0
			var p := line+Vector3(x,1.52,side*5.9)
			deck.box(light,p,Vector3(1.06,.24,.47))
		var terminus := line+Vector3(side*(span*.5-9.0),-33.0,0.0)
		deck.box(body,terminus,Vector3(18.0,70.0,13.4))
		deck.box(body,terminus+Vector3(0,34.5,0),Vector3(17.7,5.8,13.2))
		deck.box(light,terminus+Vector3(0,37.64,5.7),Vector3(11.3,.10,.42))
	for pier in 10:
		var x := -span*.5+32.0+float(pier)*54.0
		deck.box(body,line+Vector3(x,-34.9,0),Vector3(5.8,67.56,5.2))
		deck.box(body,line+Vector3(x,-2.1,0),Vector3(8.9,1.8,13.0))
	var bridge := MeshInstance3D.new()
	bridge.name = "TransverseServiceAvenue"
	bridge.mesh = deck.bake()
	bridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bridge)

static func _place(root: Node3D, at: Vector3, dimensions: Vector3, yaw: float, hull: ArrayMesh,
		district: float) -> void:
	root.position = at
	root.rotation_degrees.y = yaw
	var envelope := root.get_node(^"Envelope") as MeshInstance3D
	envelope.transform = Transform3D(Basis.from_scale(dimensions),Vector3.ZERO)
	envelope.mesh = hull
	envelope.material_override = ENVELOPE
	envelope.set_instance_shader_parameter(&"district",district)
	envelope.set_instance_shader_parameter(&"profile",1.0)
	envelope.set_instance_shader_parameter(&"shadow",.89)
	envelope.set_instance_shader_parameter(&"arcology_lighting",1.0)
	_terrace_fittings(root,dimensions)

static func _hull() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for level in PROFILE.size()-1:
		var lower: Vector2 = PROFILE[level]
		var higher: Vector2 = PROFILE[level+1]
		for side in 4:
			var rotation := Basis(Vector3.UP,side*PI*.5)
			var a := rotation*Vector3(-lower.y*.5,lower.x,lower.y*.5)
			var b := rotation*Vector3(lower.y*.5,lower.x,lower.y*.5)
			var c := rotation*Vector3(higher.y*.5,higher.x,higher.y*.5)
			var d := rotation*Vector3(-higher.y*.5,higher.x,higher.y*.5)
			var rim := higher.x-lower.x<.019
			_panel(surface,a,b,c,d,Vector2(.08+.032*float(side),.76 if rim else .12))
	var crown: Vector2 = PROFILE.back()
	var edge := crown.y*.5
	_panel(surface,Vector3(-edge,crown.x,edge),Vector3(edge,crown.x,edge),
		Vector3(edge,crown.x,-edge),Vector3(-edge,crown.x,-edge),Vector2(.16,.38))
	return surface.commit()

static func _panel(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		finish: Vector2) -> void:
	var outward := (b-a).cross(c-a).normalized()
	for corner: Vector3 in [a,c,b,a,d,c]:
		surface.set_normal(outward)
		surface.set_uv2(finish)
		surface.add_vertex(corner)

static func _terrace_fittings(root: Node3D, size: Vector3) -> void:
	var structure := STEEL.MeshBuilder.new()
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("29383e")
	metal.roughness = .88
	var casing := metal.duplicate() as StandardMaterial3D
	casing.albedo_color = Color("344b54")
	casing.emission_enabled = true
	casing.emission = Color("4a6068")
	casing.emission_energy_multiplier = .26
	var intake := casing.duplicate() as StandardMaterial3D
	intake.albedo_color = Color("12191c")
	intake.emission = Color("141e26")
	var lamp := StandardMaterial3D.new()
	lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp.albedo_color = Color(.49,.69,.74)
	lamp.emission_enabled = true
	lamp.emission = Color(.35,.54,.61)
	lamp.emission_energy_multiplier = .54
	var marker := lamp.duplicate() as StandardMaterial3D
	marker.albedo_color = Color("d48e4f")
	marker.emission = Color("a85c36")
	marker.emission_energy_multiplier = .32
	var gallery_glazing := lamp.duplicate() as StandardMaterial3D
	gallery_glazing.albedo_color = Color("8fa8bc")
	gallery_glazing.emission = Color("abcbe0")
	gallery_glazing.emission_energy_multiplier = 1.22
	for section: Vector2i in [Vector2i(2,3),Vector2i(5,6),Vector2i(8,9)]:
		var lower: Vector2 = PROFILE[section.x]
		var upper: Vector2 = PROFILE[section.y]
		for side in 4:
			var turn := Basis(Vector3.UP,side*PI*.5)
			var width := size.x if side%2==0 else size.z
			var depth := size.z if side%2==0 else size.x
			for bay: float in [-.415,-.263,-.117,.128,.281,.407]:
				var bottom := turn*Vector3(width*lower.y*bay,size.y*lower.x,depth*lower.y*.5+1.12)
				var top := turn*Vector3(width*upper.y*bay,size.y*upper.x,depth*upper.y*.5+1.12)
				structure.bar(metal,bottom,top,3.1)
			var dimensions := Vector3(width,size.y,depth)
			var left_panel := -.20-.022*float(posmod(section.x+side,4))
			var right_panel := .225+.022*float(posmod(section.y+side,4))
			var bottom_band: Vector2 = lower.lerp(upper,.19 if side%2==0 else .31)
			var top_band: Vector2 = lower.lerp(upper,.81)
			_ventilation_gallery(structure,turn,dimensions,bottom_band,top_band,left_panel,casing,intake,lamp)
			_ventilation_gallery(structure,turn,dimensions,lower.lerp(upper,.43),
				lower.lerp(upper,.90),right_panel,casing,intake,marker)
	for tier: int in [4,7,10]:
		var level: Vector2 = PROFILE[tier]
		var opening: Vector2 = PROFILE[tier+1]
		var y := level.x*size.y
		for side in 4:
			var turn := Basis(Vector3.UP,side*PI*.5)
			var width := (size.x if side%2==0 else size.z)*level.y
			var depth := (size.z if side%2==0 else size.x)*level.y*.5
			var clear_depth := depth*(1.0-opening.y/level.y)
			var at := turn*Vector3(0,y+.63,depth-.61)
			structure.box(metal,at,(turn*Vector3(width-.7,1.26,1.36)).abs())
			if tier>=7:
				for bay: float in [-.39,-.21,.04,.27,.40]:
					var corridor := at+turn*Vector3(width*bay,-2.42,.96)
					structure.box(gallery_glazing,corridor,(turn*Vector3(width*.084,2.6,.24)).abs())
			var bays := maxi(3,roundi(width/38.0))
			for bay in bays:
				if (bay+side*3)%9==3:
					continue
				var x := (float(bay)+.5)/bays*width-width*.50
				var socket := at+turn.x*x
				structure.box(metal,socket+Vector3.UP*.65,(turn*Vector3(2.42,1.08,2.38)).abs())
				structure.box(marker if (bay+side)%7==0 else lamp,
					socket+turn.z*1.23+Vector3.UP*.65,(turn*Vector3(2.48,.75,.19)).abs())
			for offset: float in [-.37,.32]:
				var span := minf(width*.137,52.0)
				var awning := Vector3(span,1.22,clear_depth*.54)
				var terrace := turn*Vector3(width*offset,y,depth-clear_depth*.65)
				structure.box(casing,terrace+Vector3.UP*5.6,(turn*awning).abs())
				for column in 5:
					var footing := terrace+turn.x*(float(column)*span*.25-span*.5)
					structure.box(metal,footing+Vector3.UP*2.6,(turn*Vector3(1.05,5.2,1.39)).abs())
					if (column+side+tier)%3!=1 and column!=4:
						var next_bay := footing+turn.x*span*.125
						structure.box(lamp,next_bay+Vector3.UP*4.31,(turn*Vector3(span*.114,.49,.31)).abs())
	_terrace_projectors(root,size,structure,metal,lamp)
	var annex := MeshInstance3D.new()
	annex.name = "TerraceServiceLights"
	annex.mesh = structure.bake()
	annex.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(annex)

static func _ventilation_gallery(frame: RefCounted, turn: Basis, dimensions: Vector3, base: Vector2,
		head: Vector2, bay: float, casing: Material, intake: Material, lamp: Material) -> void:
	var centre := Vector2(base.y*bay,head.y*bay)*dimensions.x
	var width := clampf(dimensions.x*head.y*.049,7.5,27.0)
	var bottom := turn*Vector3(centre.x,base.x*dimensions.y,base.y*dimensions.z*.5)
	var top := turn*Vector3(centre.y,head.x*dimensions.y,head.y*dimensions.z*.5)
	var edge := turn.x*width*.5
	var outward := turn.z
	var hood := outward*4.8
	frame.quad(intake,bottom-edge+hood,bottom+edge+hood,top+edge+hood,top-edge+hood,outward)
	frame.quad(casing,bottom-edge+hood,bottom-edge,top-edge,top-edge+hood,-turn.x)
	frame.quad(casing,bottom+edge,bottom+edge+hood,top+edge+hood,top+edge,turn.x)
	frame.quad(casing,top-edge+hood,top+edge+hood,top+edge,top-edge,Vector3.UP)
	for side: float in [-1.0,1.0]:
		var corner := edge*side+hood
		frame.bar(casing,bottom+corner,top+corner,2.0)
	for grille in maxi(3,int(bottom.distance_to(top)/7.0)):
		var rail := bottom.move_toward(top,float(grille)*7.0)+hood+outward*.8
		frame.bar(casing,rail-edge,rail+edge,1.4)
		if grille%5==1:
			frame.bar(lamp,rail-edge*.66+Vector3.UP,rail+edge*.43+Vector3.UP,.64)

static func _terrace_projectors(root: Node3D, size: Vector3, structure: RefCounted,
		housing: Material, lens: Material) -> void:
	var mist := ShaderMaterial.new()
	mist.shader = PROJECTOR_MIST
	var bulb := lens.duplicate() as StandardMaterial3D
	bulb.emission = Color("99d9ef")
	bulb.emission_energy_multiplier = 1.24
	var envelope := root.get_node(^"Envelope") as MeshInstance3D
	for tier: int in [4,7]:
		var level: Vector2 = PROFILE[tier]
		var slope_start: Vector2 = PROFILE[tier+1]
		var slope_end: Vector2 = PROFILE[tier+2]
		var y := level.x*size.y
		var wall := slope_start.y*size.z*.5
		var grade := (slope_end.y-slope_start.y)*size.z*.5/((slope_end.x-slope_start.x)*size.y)
		var slots := PackedFloat32Array([-.27,-.034,.213] if tier==4 else [-.16,.234])
		var width := size.x*level.y
		var band := Vector4(slots[0]*width,slots[1]*width,slots[-1]*width,y+2.2)
		envelope.set_instance_shader_parameter(&"lower_projectors" if tier==4 else &"upper_projectors",band)
		for bay in slots.size():
			var x := slots[bay]*width
			var source := Vector3(x,y+2.2,wall+4.4)
			var axis := Vector3(-signf(x)*.095,1.0,grade+.023).normalized()
			structure.box(housing,source-Vector3.UP*1.13,Vector3(5.8,2.25,4.3))
			structure.box(bulb,source+axis*.28,Vector3(4.6,.55,2.7))
			structure.box(bulb,source+Vector3(0,-.4,2.16),Vector3(3.1,.85,.2))
			var label := "TerraceProjector%d_%d"%[tier,bay]
			var beam := LIGHTING._wash(root,StringName(label),source,source+axis*122.0,
				Color("a8d8e6"),25.0,166.0,10.1,4.6)
			beam.spot_attenuation = .48
			# The fog shader widens toward local -Y, following the pool of light.
			var air := FogVolume.new()
			var down := -axis
			var edge := Vector3.FORWARD.cross(down).normalized()
			air.name = StringName(label+"Mist")
			air.transform = Transform3D(Basis(edge,down,edge.cross(down)),source+axis*70.0)
			air.size = Vector3(39,140,36)
			air.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
			air.material = mist
			root.add_child(air)
