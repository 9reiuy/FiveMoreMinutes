extends RefCounted

const Set := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const Elevated := preload("res://scripts/preview/elevated_street_art.gd")
const Understreet := preload("res://scripts/preview/prologue_08_taxi/taxi_understreet.gd")
const Egress := preload("res://scripts/preview/prologue_08_taxi/taxi_egress.gd")
const Shopfronts := preload("res://scripts/preview/prologue_08_taxi/taxi_shopfronts.gd")
const Billboards := preload("res://scripts/preview/prologue_08_taxi/taxi_billboards.gd")
const Lighting := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const Station := preload("res://scripts/preview/prologue_08_taxi/taxi_station.gd")
const CITY_FINISH := preload("res://art/h06_lift_exterior/building_night.tres")
const CITY_SURFACE := preload("res://shaders/preview/rooftop_diner_windows.gdshader")
const PRECAST := preload("res://art/Dream/CC0/AtriumLoop11/polyhaven/precast_concrete_wall_diff_1k.jpg")
const PRECAST_NORMAL := preload("res://art/Dream/CC0/AtriumLoop11/polyhaven/precast_concrete_wall_nor_gl_1k.jpg")
const PRECAST_ROUGHNESS := preload("res://art/Dream/CC0/AtriumLoop11/polyhaven/precast_concrete_wall_rough_1k.jpg")
const DISTANT_BLOCKS := [
	preload("res://art/h06_lift_exterior/meshes/setback_works.res"),
	preload("res://art/h06_lift_exterior/meshes/paired_offices.res"),
	preload("res://art/h06_lift_exterior/meshes/stairwell_block.res"),
	preload("res://art/h06_lift_exterior/meshes/slab_offices.res"),
]
# Opaque interior walls and decks in the same unit-size coordinates as the imported shells.
const CITY_BLOCK_BACKINGS := [
	[
		AABB(Vector3(-.474,0.0,-.470),Vector3(.948,.564,.940)),
		AABB(Vector3(-.493,.555,-.493),Vector3(.986,.0105,.986)),
		AABB(Vector3(-.345,.559,-.354),Vector3(.761,.336,.708)),
		AABB(Vector3(-.359,.888,-.377),Vector3(.789,.0075,.754)),
	],
	[
		AABB(Vector3(-.479,.006,-.469),Vector3(.674,.128,.808)),
		AABB(Vector3(-.445,.130,-.381),Vector3(.607,.6725,.630)),
		AABB(Vector3(.152,.004,-.351),Vector3(.337,.091,.654)),
		AABB(Vector3(.169,.091,-.278),Vector3(.303,.4735,.510)),
	],
	[
		AABB(Vector3(-.264,.010,-.312),Vector3(.512,.778,.549)),
	],
	[
		AABB(Vector3(-.470,.007,-.469),Vector3(.940,.127,.808)),
		AABB(Vector3(-.423,.130,-.381),Vector3(.846,.6725,.630)),
	],
]

const START_X := 61.0
const ARRIVAL_X := -175.0
const HOVER_Y := 1.15
const LANE_EDGE := 5.62
const WEST_END := -188.0
const EAST_END := 73.0
const LOOP_WEST := -239.0
const LOOP_EAST := 121.0
const LOOP_LENGTH := LOOP_EAST-LOOP_WEST
const EDGE_VIEW_DISTANCE := 128.0
const TOWER_FOOT_Y := -32.0
const LOWER_STOREYS_Y := -5.44
const CURB_Z := 5.50
const DECK_Y := 0.18
const STOP_NAMES := ["星轨餐吧", "夜市露台", "旧港公寓", "西岸换乘台"]
const STOPS := [
	Vector3(START_X,DECK_Y,-6.88),
	Vector3(13.2,DECK_Y,7.20),
	Vector3(-61.0,DECK_Y,-6.72),
	Vector3(ARRIVAL_X,DECK_Y,6.86),
]

# Centre X, frontage width, inner Z and rooftop elevation.
const NORTH_BANK := [
	Vector4(65.2, 14.4, -6.88, 0.12), Vector4(49.2, 15.4, -6.80, 4.9),
	Vector4(32.0, 17.1, -7.40, 6.7), Vector4(14.0, 16.7, -6.72, 4.1),
	Vector4(-4.0, 17.4, -7.05, 7.2), Vector4(-22.1, 17.1, -7.55, 3.45),
	Vector4(-40.4, 17.9, -6.85, 5.2), Vector4(-58.7, 17.4, -6.72, 0.12),
	Vector4(-70.7, 6.5, -7.18, 3.8),
	Vector4(-82.8, 16.5, -7.52, 6.35), Vector4(-102.4, 21.3, -7.05, 5.1),
	Vector4(-123.2, 18.8, -6.85, 2.65), Vector4(-144.4, 21.1, -7.50, 8.1),
	Vector4(-165.0, 18.8, -6.78, 3.50), Vector4(-182.0, 13.8, -7.14, 5.4),
	Vector4(-199.2, 18.2, -7.66, 3.6), Vector4(-219.4, 20.3, -8.4, 5.1),
	Vector4(83.5, 20.6, -7.3, 2.85), Vector4(104.6, 19.0, -8.2, 6.90),
	Vector4(LOOP_WEST+4.5, 7.7, -9.36, 2.74),
	Vector4(LOOP_EAST-3.125, 7.55, -8.42, 4.36),
]
const SOUTH_BANK := [
	Vector4(66.3, 12.1, 7.0, 0.10), Vector4(50.6, 17.1, 6.74, 1.6),
	Vector4(32.4, 17.9, 6.70, -0.95), Vector4(13.2, 18.6, 7.2, 0.12),
	Vector4(-5.6, 17.7, 6.87, -0.25), Vector4(-24.9, 18.2, 6.62, 1.55),
	Vector4(-44.1, 18.1, 6.80, -1.20), Vector4(-61.1, 13.6, 6.60, 0.43),
	Vector4(-71.0, 5.1, 7.12, 1.0),
	Vector4(-82.4, 16.6, 6.74, -.66), Vector4(-101.4, 19.8, 6.64, 1.7),
	Vector4(-121.3, 18.8, 7.22, .53), Vector4(-140.9, 18.5, 6.68, -1.2),
	Vector4(-159.4, 17.1, 6.71, .88), Vector4(ARRIVAL_X, 12.2, 6.86, 0.12),
	Vector4(-185.7, 7.7, 7.0, -1.0),
	Vector4(-198.4, 16.0, 7.1, 0.62), Vector4(-216.7, 18.5, 8.2, -0.45),
	Vector4(83.65, 19.5, 7.24, -0.38), Vector4(104.0, 18.5, 8.2, 2.11),
	Vector4(LOOP_WEST+4.3, 7.45, 8.82, .78),
	Vector4(LOOP_EAST-3.5875, 8.325, 8.46, -.64),
]
const WALKWAYS := [
	Vector3(46.8,-2.12,2.6), Vector3(6.2,-2.68,-2.0), Vector3(-24.0,-1.79,2.3),
	Vector3(-46.0,-2.24,-2.7), Vector3(-77.8,-2.42,3.1), Vector3(-108.0,-2.26,-2.4),
	Vector3(-139.6,-1.93,3.2), Vector3(-161.6,-2.66,-1.8),
	Vector3(LOOP_WEST+4.3,-3.34,1.02),
]
# Plot index, building mesh, X offset and setback, then the width, height and depth.
const NORTH_UPPER_STOREYS := [
	[1, 0, Vector2(3.43,1.38), Vector3(7.55,23.6,6.82)],
	[2, 2, Vector2(-3.51,1.55), Vector3(8.38,12.35,5.27)],
	[4, 1, Vector2(-3.38,1.34), Vector3(9.53,26.7,6.62)],
	[6, 3, Vector2(-2.72,1.19), Vector3(8.90,32.0,5.21)],
	[8, 2, Vector2(0.00,4.18), Vector3(5.38,27.6,4.52)],
	[9, 0, Vector2(3.40,1.28), Vector3(7.80,6.90,5.20)],
	[11, 0, Vector2(3.88,1.65), Vector3(8.93,21.8,7.88)],
	[13, 1, Vector2(3.20,1.27), Vector3(8.70,24.25,6.68)],
	[16, 0, Vector2(-3.48,1.75), Vector3(8.54,19.5,5.18)],
	[18, 3, Vector2(-3.71,1.44), Vector3(8.77,17.25,5.36)],
]
const SOUTH_UPPER_STOREYS := [
	[2, 2, Vector2(2.65,4.55), Vector3(7.80,7.7,4.30)],
	[10, 3, Vector2(3.52,4.00), Vector3(8.15,8.9,3.74)],
	[13, 0, Vector2(2.63,4.40), Vector3(7.30,5.2,3.70)],
]

static func station_finishes() -> Dictionary:
	var finishes := Set.exterior_finishes(Set.finishes())
	var soot := (finishes.storefront_wall as StandardMaterial3D).duplicate() as StandardMaterial3D
	soot.albedo_color = Color("596167")
	finishes.soot_plaster = soot
	var cast_wall := (finishes.panel_wall as ShaderMaterial).duplicate() as ShaderMaterial
	cast_wall.set_shader_parameter("wall_tint",Color("626970"))
	cast_wall.set_shader_parameter("panel_width",3.61)
	finishes.board_cast = cast_wall
	var precast := (finishes.facade_concrete as StandardMaterial3D).duplicate() as StandardMaterial3D
	precast.albedo_color = Color("929496")
	precast.albedo_texture = PRECAST
	precast.normal_texture = PRECAST_NORMAL
	precast.roughness_texture = PRECAST_ROUGHNESS
	precast.normal_scale = .82
	precast.roughness = .95
	precast.metallic_specular = .06
	precast.uv1_scale = Vector3(.31,.46,.31)
	finishes.lower_precast = precast
	var apron := precast.duplicate() as StandardMaterial3D
	apron.albedo_color = Color("6e7277")
	apron.uv1_scale = Vector3(.43,.29,.43)
	finishes.podium = apron
	(finishes.room_glass as ShaderMaterial).set_shader_parameter("varied_treatments",true)
	return finishes

static func build(host: Node3D, lighting: Lighting) -> Array[Station]:
	var finishes := station_finishes()
	var cycle := Vector2(LOOP_WEST,LOOP_LENGTH)
	for key: String in ["room_glass","board_cast","panel_wall","adjacent_roof","painted_rail"]:
		(finishes[key] as ShaderMaterial).set_shader_parameter("city_loop",cycle)
	for finish: Material in finishes.values():
		var surface := finish as StandardMaterial3D
		if surface and surface.uv1_world_triplanar:
			# Whole texture repeats in one lap keep both sides of the join identical.
			surface.uv1_scale.x = roundf(surface.uv1_scale.x*LOOP_LENGTH)/LOOP_LENGTH
	var g := Set.new(host, finishes)
	g.ground.name = "TaxiLaneCollision"
	_flight_lane(g)
	var walkways := Egress.plan_walkways(NORTH_BANK,SOUTH_BANK,WALKWAYS)
	var escapes := plan_fire_escapes(walkways)
	var doors := PackedVector3Array()
	for endpoints in walkways:
		doors.append_array(endpoints)
	for levels in escapes:
		doors.append_array(levels.slice(1))
	for index in NORTH_BANK.size():
		_tower(g,NORTH_BANK[index],true,index,Egress.openings_on(doors,NORTH_BANK[index]))
	for index in SOUTH_BANK.size():
		_tower(g,SOUTH_BANK[index],false,index+3,Egress.openings_on(doors,SOUTH_BANK[index]))
	Understreet.build(g,NORTH_BANK,SOUTH_BANK,TOWER_FOOT_Y,LOOP_WEST,LOOP_EAST)
	_service_crossings(g)
	_plant_galleries(g)
	Egress.build(g,walkways,escapes)
	for x: float in [44.0, 22.2, -9.7, -34.8, -54.5, -79.7, -100.5, -128.0, -150.7, -168.8]:
		_overhead_wires(g, x)
	var stations: Array[Station] = []
	for index in STOPS.size():
		var at: Vector3 = STOPS[index]
		_boarding_lip(g,at,index)
		var station := Station.new()
		station.name = "RooftopStation%d" % (index+1)
		station.position = at
		station.rotation.y = PI if at.z<0.0 else 0.0
		host.add_child(station)
		station.build(finishes,index,STOP_NAMES[index])
		stations.append(station)
	Shopfronts.build(g)
	Billboards.build(g)
	_stack(g, Vector3(16.5,4.11,-9.5))
	_stack(g, Vector3(-18.15,3.46,-10.8))
	var skyline := _city_silhouette(g)
	_repeat_city_edges(g)
	lighting.build(host,g.surfaces,skyline,LOOP_WEST,LOOP_EAST,EDGE_VIEW_DISTANCE)
	g.flush()
	return stations

static func _repeat_city_edges(g: Set) -> void:
	var fixtures := g.root.get_children()
	fixtures.append_array(g.root.get_node("UpperStoreys").get_children())
	for side: float in [-1.0,1.0]:
		var district := Node3D.new()
		district.name = "WestContinuation" if side<0.0 else "EastContinuation"
		district.position.x = side*LOOP_LENGTH
		g.root.add_child(district)
		var pieces := {}
		for finish: String in g.batches:
			for mesh: Mesh in g.batches[finish]:
				var bounds := mesh.get_aabb()
				var visible_pieces: Array[Transform3D] = []
				for placement: Transform3D in g.batches[finish][mesh]:
					if _reaches_edge(placement*bounds,side):
						visible_pieces.append(placement)
				if not visible_pieces.is_empty():
					if not pieces.has(finish):
						pieces[finish] = {}
					pieces[finish][mesh] = visible_pieces
		Set.build_batches(district,pieces,g.surfaces)
		for node in fixtures:
			var visual := node as GeometryInstance3D
			var light := node as OmniLight3D
			if node.name.begins_with("ServiceSconceFixture"):
				var lamp := node.get_node(^"SconceLight") as OmniLight3D
				var reach := Vector3.ONE*lamp.omni_range
				if _reaches_edge(AABB(lamp.position-reach,2.0*reach),side):
					var fixture := node.duplicate() as Node3D
					district.add_child(fixture,true)
					_bind_service_sconce(fixture)
			elif visual and _reaches_edge(visual.transform*visual.get_aabb(),side):
				district.add_child(visual.duplicate(),true)
			elif light:
				var reach := Vector3.ONE*light.omni_range
				if _reaches_edge(AABB(light.position-reach,2.0*reach),side):
					district.add_child(light.duplicate(),true)

static func _reaches_edge(bounds: AABB, side: float) -> bool:
	if side<0.0:
		return bounds.end.x>LOOP_EAST-EDGE_VIEW_DISTANCE
	return bounds.position.x<LOOP_WEST+EDGE_VIEW_DISTANCE

static func _service_crossings(g: Set) -> void:
	# Below the lower traffic, crossovers supply the mechanical floors on both banks.
	var profiles := [
		Vector3(94.0,-19.8,2.5),Vector3(27.5,-15.7,2.0),Vector3(0.7,-19.1,-1.7),
		Vector3(-44.1,-16.9,3.4),Vector3(-88.4,-19.6,-1.6),Vector3(-128.4,-16.5,4.2),
		Vector3(-172.6,-20.3,-2.5),Vector3(-208.0,-16.7,2.9),
	]
	for i in profiles.size():
		var level: Vector3 = profiles[i]
		var x1 := level.x-level.z*.5
		var x2 := level.x+level.z*.5
		var north: Vector4 = NORTH_BANK[Egress.building_index(NORTH_BANK,x1)]
		var south: Vector4 = SOUTH_BANK[Egress.building_index(SOUTH_BANK,x2)]
		var a := Vector3(clampf(x1,Egress.left_slot(north),Egress.right_slot(north)),level.y,north.z)
		var b := Vector3(clampf(x2,Egress.left_slot(south),Egress.right_slot(south)),level.y,south.z)
		Elevated.utility_span(g,a,b,.93 if i%3==1 else .68,1.1)
		Elevated.cable_bundle(g,a+Vector3(-.56,.36,.08),b+Vector3(-.56,.44,-.08),.83)
		var fixture := a+Vector3(0,-.16,.75)
		g.box("iron",fixture,Vector3(.76,.18,.33))
		g.box("tube_mint" if i%3!=1 else "table_light",fixture+Vector3(0,-.106,0),Vector3(.61,.07,.24))
		var light := g.lamp(fixture+Vector3(0,-.52,.5),Color("a7ccd9") if i%3!=1 else Color("ffb67f"),2.55,8.9)
		light.light_volumetric_fog_energy = .88

static func _plant_galleries(g: Set) -> void:
	# Open service ledges are cut into the utility storey, with braces back to the tower.
	var positions := [
		[Vector3(26.35,-12.6,-7.40),4.9], [Vector3(-10.40,-12.55,-7.05),3.55],
		[Vector3(-51.92,-16.2,-6.72),3.64], [Vector3(-110.62,-16.45,-7.05),4.14],
		[Vector3(-158.68,-14.35,-6.78),4.68],
	]
	for index in positions.size():
		var wall: Vector3 = positions[index][0]
		var width: float = positions[index][1]
		g.box("lower_precast",wall+Vector3(0,-.15,.78),Vector3(width,.31,1.68))
		g.box("iron",wall+Vector3(0,2.27,.73),Vector3(width+.13,.21,1.53))
		g.box("slate",wall+Vector3(0,1.05,.18),Vector3(width,2.12,.46))
		g.box("iron",wall+Vector3(0,-.18,1.59),Vector3(width+.05,.23,.13))
		g.rail(wall+Vector3(-width*.5,0,1.55),wall+Vector3(width*.5,0,1.55),ceili(width/1.18))
		for side: float in [-1.0,1.0]:
			var column := wall+Vector3(side*(width*.5-.12),0,0)
			g.box("painted_rail",column+Vector3(0,.95,1.42),Vector3(.14,2.52,.19))
			g.rod("painted_rail",column+Vector3(0,-2.16,.09),column+Vector3(0,-.20,1.54),.18)
			var cabinet := wall+Vector3(side*width*.255,.94,.46)
			g.box("iron",cabinet,Vector3(width*.40,1.72,.24))
			for vane in 5:
				g.box("black",cabinet+Vector3(0,-.59+float(vane)*.24,.14),Vector3(width*.32,.11,.08))
		var warm := index%2==0
		var lamp := wall+Vector3(0,2.13,1.04)
		g.box("table_light" if warm else "tube_mint",lamp,Vector3(width*.52,.08,.11))
		var spill := g.lamp(lamp+Vector3(0,-.64,.24),Color("f6ab6a") if warm else Color("9dd4da"),2.07,5.9)
		spill.light_volumetric_fog_energy = .64

static func plan_fire_escapes(walkways: Array[PackedVector3Array]) -> Array[PackedVector3Array]:
	var paths: Array[PackedVector3Array] = []
	for anchor: Vector2i in [Vector2i(0,0),Vector2i(1,1),Vector2i(2,0),Vector2i(4,0),Vector2i(5,0),Vector2i(7,1)]:
		var at := walkways[anchor.x][anchor.y]
		var bank := NORTH_BANK if anchor.y==0 else SOUTH_BANK
		paths.append(Egress.plan_escape(at,bank[Egress.building_index(bank,at.x)]))
	return paths

static func _flight_lane(g: Set) -> void:
	var center := (LOOP_WEST+LOOP_EAST)*0.5
	var lamp_span := EAST_END-WEST_END-4.0
	var intervals := ceili(lamp_span/7.8)
	var spacing := lamp_span/float(intervals)
	var first_lamp := WEST_END+2.0
	var first_index := ceili((LOOP_WEST-first_lamp)/spacing)
	var past_last := ceili((LOOP_EAST-first_lamp)/spacing)
	for side: float in [-1.0,1.0]:
		var rail_z := side*(LANE_EDGE+0.23)
		g.blocker(Vector3(center,HOVER_Y,rail_z),Vector3(LOOP_LENGTH+2.0,2.45,0.46))
		# Small position lights mark the air lane. The street stays open between buildings.
		for i in range(first_index,past_last):
			var x := first_lamp+float(i)*spacing
			var near_stop := false
			for stop: Vector3 in STOPS:
				if signf(stop.z)==side and absf(stop.x-x)<3.6:
					near_stop = true
					break
			if near_stop:
				continue
			var anchor_z := side*(LANE_EDGE+1.46)
			if x<WEST_END or x>EAST_END:
				var bank := NORTH_BANK if side<0.0 else SOUTH_BANK
				var lot: Vector4 = bank[Egress.building_index(bank,x)]
				if absf(x-lot.x)>lot.y*.5-.24 or lot.w<-.22:
					continue
				anchor_z = lot.z+side*.07
			var mount := Vector3(x,-0.24,anchor_z)
			var nose := Vector3(x,-0.12,side*LANE_EDGE)
			g.rod("iron",mount,nose,.19)
			g.rod("painted_rail",mount-Vector3.UP*.77,nose,.089)
			g.box("black",nose+Vector3.UP*.052,Vector3(.32,.20,.28))
			g.box("tube_mint",nose+Vector3.UP*.16,Vector3(.22,.046,.18))

static func _tower(g: Set, site: Vector4, north: bool, index: int, doors: PackedVector3Array) -> void:
	var along := 1.0 if north else -1.0
	var yaw := 0.0 if north else PI
	var width := site.y
	var face_z := site.z
	var roof_y := site.w
	var depth := 7.0+float(index%3)*1.65
	var center_z := face_z-along*depth*0.5
	var finish := ["board_cast","soot_plaster","facade_concrete"][index%3] as String
	var lower_top := LOWER_STOREYS_Y+float(index%4-1)*.67
	var left := site.x-width*.5
	Egress.wall(g,finish,Rect2(left,lower_top,width,roof_y-lower_top),face_z,along,depth,doors)
	var base_finish := "lower_precast" if index%3!=0 else "podium"
	Egress.wall(g,base_finish,Rect2(left,TOWER_FOOT_Y,width,lower_top-TOWER_FOOT_Y),face_z,along,depth,doors)
	_lower_storeys(g,site,depth,along,index,lower_top,doors)
	var roof_rect := Rect2(site.x-width*0.5,center_z-depth*0.5,width,depth).grow(-0.12)
	var skin := ["cast_roof","asphalt_roof","adjacent_roof"][index%3] as String
	g.roof_surface(roof_rect,roof_y,skin)
	g.box("slate",Vector3(site.x,roof_y-0.12,face_z+along*0.02),Vector3(width+0.16,0.36,0.53))
	var eave := face_z+along*0.20
	var stop_index := -1
	for i in STOPS.size():
		var stop: Vector3 = STOPS[i]
		if stop.z==face_z and absf(stop.x-site.x)<width*.5:
			stop_index = i
			break
	var left_edge := Vector3(site.x-width*0.47,roof_y+0.04,eave)
	var right_edge := Vector3(site.x+width*0.47,roof_y+0.04,eave)
	if stop_index<0:
		g.rail(left_edge,right_edge,maxi(3,ceili(width/1.95)))
	else:
		var dock_x: float = STOPS[stop_index].x
		_rail_to_dock(g,left_edge,Vector3(dock_x-3.34,left_edge.y,eave))
		_rail_to_dock(g,Vector3(dock_x+3.34,left_edge.y,eave),right_edge)

	var bays := maxi(2,floori(width/2.48))
	var split_bay := index%maxi(bays,2)
	var spacing := 2.34+float(index%3)*.36
	for row in 7:
		var y := roof_y-1.45-float(row)*spacing
		if y<lower_top+.41:
			break
		if (row+index)%3==0:
			Egress.trimmed_wall(g,"slate",Rect2(left-.05,y-1.28,width+.10,.16),face_z+along*.18,.39,doors)
		for bay in bays:
			var x := site.x+(float(bay)+0.50-float(bays)*0.5)*width/float(bays)
			if Egress.covers_opening(doors,Rect2(x-.98,y-1.00,1.96,1.81)):
				continue
			if bay==split_bay and (row+index)%4!=0:
				g.box("slate",Vector3(x,y,face_z+along*.10),Vector3(.72,spacing+.014,.19))
				continue
			if (bay+3*row+index)%7==0:
				g.box("black",Vector3(x,y,face_z+along*.08),Vector3(1.06,.67,.16))
				continue
			var layout := Set.DOUBLE_WINDOW if (bay+index)%4==1 else Set.CASEMENT
			var window_size := Vector2(1.07+float((index+bay)%3)*.24,.94+float(index%2)*.22)
			g.window(layout,Vector3(x,y,face_z+along*0.014),window_size,yaw,window_size+Vector2(.24,.36),finish)
			if row<3 and (bay+row+index)%5==2:
				g.box("iron",Vector3(x+0.40,y-0.75,face_z+along*0.35),Vector3(.62,.40,.38))
				for fin in 3:
					g.box("black",Vector3(x+0.40,y-0.85+float(fin)*.081,face_z+along*.56),Vector3(.47,.023,.026))

	var pipe_x := site.x+(0.41 if index%2==0 else -0.39)*width
	if Egress.covers_opening(doors,Rect2(pipe_x-.15,-23.2,.30,roof_y+23.2)):
		pipe_x = site.x-signf(pipe_x-site.x)*width*.46
	var pipe_z := face_z+along*0.34
	g.rod("iron",Vector3(pipe_x,-23.2,pipe_z),Vector3(pipe_x,roof_y-0.30,pipe_z),0.22)
	for row in ceili((roof_y+21.0)/2.86):
		var y := roof_y-0.54-float(row)*2.86
		g.drum("painted_rail",Vector3(pipe_x,y,pipe_z),Vector3(.29,.095,.29))
	var room_width := minf(3.52+float(index%3)*0.72,width-.82)
	var spare := (width-room_width)*.5-.35
	var offset := clampf(width*(0.23 if index%2==0 else -0.20),-spare,spare)
	var shack := Vector3(site.x+offset,roof_y,face_z-along*2.45)
	if stop_index<0:
		_roof_room(g,shack,along,1.72 if north else 1.58,room_width,index)
	if north and stop_index<0:
		_balcony(g,Vector3(site.x-width*0.12,roof_y-1.06,face_z+0.78),width*0.55)
	elif stop_index<0 and index%3==0:
		var tank := shack+Vector3(3.52,0.0,1.06)
		g.box("slate",tank+Vector3.UP*0.30,Vector3(1.70,.60,1.56))
		g.drum("painted_rail",tank+Vector3.UP*1.36,Vector3(1.54,1.55,1.54))
		g.drum("iron",tank+Vector3.UP*2.16,Vector3(1.63,.12,1.63))

static func _lower_storeys(g: Set, site: Vector4, depth: float, toward: float, variant: int, top: float, doors: PackedVector3Array) -> void:
	var front_z := site.z
	var width := site.y
	var shell := "podium" if variant%3==0 else "lower_precast"
	var belt := Vector3(site.x,top,front_z-toward*depth*.5)
	Egress.trimmed_wall(g,"podium",Rect2(site.x-width*.5-.11,top-.20,width+.22,.40),belt.z,depth+.38,doors)
	Egress.trimmed_wall(g,"iron",Rect2(site.x-width*.5-.08,top-.115,width+.16,.11),front_z+toward*.22,.20,doors)
	var turn := Basis(Vector3.UP,0.0 if toward>0 else PI)
	var columns := maxi(2,floori(width/2.10))
	var pitch := width/float(columns)
	var picture := Billboards.picture_opening(site)
	for tier in 8:
		var y := top-1.24-2.83*float(tier)
		Egress.trimmed_wall(g,"podium",Rect2(site.x-width*.5-.025,y-.93,width+.05,.16),front_z+toward*.125,.29,doors)
		for column in columns:
			var x := site.x+(float(column)+.5-float(columns)*.5)*pitch
			var bay := Rect2(x-.80,y-.59,1.60,1.11)
			if picture.intersects(bay) or Egress.covers_opening(doors,bay):
				continue
			var address := posmod(column*3+tier*5+variant,11)
			if address<3:
				continue
			var mount := Vector3(x,y,front_z+toward*.014)
			var opening := 1.21 if address%3==0 else .88
			g.box("iron",mount+Vector3.BACK*toward*.063,Vector3(opening+.23,.93,.16))
			var service_level := (tier==2 and variant%4==1) or (tier==5 and variant%4==3)
			if address<8 and not service_level:
				g.piece(g.pane_mesh,"room_glass",mount+Vector3.BACK*toward*.149,
					Vector3(opening,.73,1),turn)
				g.box("iron",mount+Vector3.BACK*toward*.172,Vector3(.055,.79,.058))
			else:
				g.box("black",mount+Vector3.BACK*toward*.152,Vector3(opening,.72,.058))
				for rib in 4:
					var slat := mount+Vector3(0,-.27+float(rib)*.17,toward*.206)
					g.box("iron",slat,Vector3(opening,.046,.047))
			g.box(shell,mount+Vector3(0,-.49,toward*.159),Vector3(opening+.33,.10,.32))
		if tier%2==0:
			_side_bays(g,site,depth,toward,variant,y)
	for side: float in [-1.0,1.0]:
		var x := site.x+side*(width*.5-.23)
		g.box(shell,Vector3(x,(top+TOWER_FOOT_Y)*.5,front_z+toward*.18),Vector3(.36,top-TOWER_FOOT_Y,.41))
	if width>12.0 and doors.size()<3:
		_service_landing(g,Vector3(site.x-width*.24,top-5.68,front_z),toward,variant)

static func _side_bays(g: Set, site: Vector4, depth: float, toward: float, variant: int, y: float) -> void:
	for side: float in [-1.0,1.0]:
		var turn := Basis(Vector3.UP,side*PI*.5)
		for bay in 2:
			var at := Vector3(site.x+side*(site.y*.5+.025),y,site.z-toward*(2.43+float(bay)*depth*.36))
			g.piece(g.box_mesh,"iron",at,Vector3(1.12,.81,.16),turn)
			var finish := "room_glass" if posmod(variant+bay+roundi(y),4)==0 else "black"
			g.piece(g.pane_mesh,finish,at+Vector3.RIGHT*side*.091,Vector3(.92,.65,1),turn)

static func _service_landing(g: Set, wall: Vector3, toward: float, variant: int) -> void:
	var platform := wall+Vector3.BACK*toward*.48
	g.box("podium",platform-Vector3.UP*.14,Vector3(2.44,.30,.99))
	var edge := platform+Vector3.BACK*toward*.49
	g.rail(edge-Vector3.RIGHT*1.15,edge+Vector3.RIGHT*1.15,2)
	for side: float in [-1.0,1.0]:
		var anchor := wall+Vector3.RIGHT*1.0*side
		g.rod("iron",anchor-Vector3.UP*.81,anchor+Vector3(0,-.16,toward*.78),.12)
	g.box("painted_rail",wall+Vector3(0,.88,toward*.065),Vector3(.90,1.76,.13))
	var sconce := wall+Vector3(0,1.94,toward*.21)
	var size := Vector3(.48,.064,.17)
	if variant%3==0:
		var lamp := g.lamp(sconce+Vector3(0,-.46,toward*.49),Color("eac086"),1.64,4.45)
		lamp.name = "SconceLight"
		var lens := g.fixture_lens(g.box_mesh,"table_light",sconce,size)
		var fixture := Node3D.new()
		fixture.name = "ServiceSconceFixture"
		g.root.add_child(fixture,true)
		lamp.reparent(fixture,false)
		lens.reparent(fixture,false)
		_bind_service_sconce(fixture)
	else:
		g.box("table_light",sconce,size)

static func _bind_service_sconce(fixture: Node3D) -> void:
	var lamp := fixture.get_node(^"SconceLight") as OmniLight3D
	var lens := fixture.get_node(^"FixtureLens") as MeshInstance3D
	Set.OPTICS.mark_fixture(fixture, lamp, [lens], -INF, Vector3.UP)

static func _rail_to_dock(g: Set, left: Vector3, right: Vector3) -> void:
	if right.x-left.x>.2:
		g.rail(left,right,maxi(1,ceili((right.x-left.x)/1.95)))

static func _roof_room(g: Set, at: Vector3, along: float, height: float, width: float, variant: int) -> void:
	var front := at.z+along*1.17
	g.box("facade_concrete",at+Vector3.UP*height*0.5,Vector3(width,height,2.34))
	var tilt := Basis(Vector3.RIGHT,along*0.12)
	var cover := "asphalt_roof" if variant%2==0 else "iron"
	g.piece(g.box_mesh,cover,at+Vector3.UP*(height+0.10),Vector3(width+0.38,0.12,2.86),tilt)
	if variant%2==1:
		for seam in ceili(width/0.42):
			var x := at.x-width*0.5+float(seam)*0.42
			g.piece(g.box_mesh,"zinc",Vector3(x,at.y+height+0.175,at.z),Vector3(0.037,0.062,2.83),tilt)
	var yaw := 0.0 if along>0.0 else PI
	g.window(Set.DOUBLE_WINDOW,Vector3(at.x+0.48,at.y+height*0.58,front),Vector2(1.56,0.94),yaw,
		Vector2(1.85,1.20),"facade_concrete")
	g.box("painted_rail",Vector3(at.x-1.06,at.y+0.79,front+along*0.024),Vector3(.72,1.50,.066))
	g.box("table_light",Vector3(at.x-1.05,at.y+1.61,front+along*0.10),Vector3(.36,.07,.14))
	var duct := at+Vector3(width*0.39,height+0.36,-0.79*along)
	g.drum("iron",duct,Vector3(.33,.64,.33))
	g.drum("zinc",duct+Vector3.UP*0.38,Vector3(.51,.12,.51))
	if variant%3==1:
		var aerial := at+Vector3(-width*0.30,height,0.21)
		g.rod("iron",aerial,aerial+Vector3.UP*2.55,0.060)
		for arm in range(3):
			var high := aerial+Vector3.UP*(1.48+float(arm)*.32)
			g.rod("zinc",high-Vector3.RIGHT*.48,high+Vector3.RIGHT*.46,0.034)

static func _balcony(g: Set, center: Vector3, width: float) -> void:
	g.box("slate",center-Vector3.UP*.14,Vector3(width,0.29,1.92))
	g.box("iron",center+Vector3(0,-0.17,1.02),Vector3(width+.13,.23,.20))
	g.rail(center+Vector3(-width*.5,0,0.94),center+Vector3(width*.5,0,0.94),maxi(2,ceili(width/1.7)))
	for side: float in [-1.0,1.0]:
		var p := center+Vector3(side*width*.32,0,0.0)
		g.rod("painted_rail",p+Vector3(0,-1.24,-0.88),p+Vector3(0,-0.24,1.0),.15)

static func _overhead_wires(g: Set, x: float) -> void:
	var near_roof := _wire_anchor(x+3.10,SOUTH_BANK,-1.0)
	var far_roof := _wire_anchor(x,NORTH_BANK,1.0)
	var left := Vector3(far_roof.x,maxf(5.66,far_roof.y+1.84),far_roof.z)
	var right := Vector3(near_roof.x,maxf(4.81,near_roof.y+2.60),near_roof.z)
	g.rod("iron",far_roof,left+Vector3.UP*.34,.085)
	g.rod("iron",near_roof,right+Vector3.UP*.29,.083)
	for index in 3:
		var split := Vector3.RIGHT*float(index)*.18
		var previous := left+split
		for k in range(1,10):
			var t := float(k)/9.0
			var point := left.lerp(right,t)+split-Vector3.UP*sin(PI*t)*(.69+float(index)*.20)
			g.rod("black",previous,point,.032 if index==0 else .023)
			previous = point

static func _wire_anchor(x: float, bank: Array, toward: float) -> Vector3:
	var nearest := Vector4.ZERO
	var distance := INF
	for site: Vector4 in bank:
		if absf(site.x-x)<distance:
			nearest = site
			distance = absf(site.x-x)
	return Vector3(clampf(x,nearest.x-nearest.y*.5+.25,nearest.x+nearest.y*.5-.25),
		nearest.w,nearest.z-toward*.54)

static func _boarding_lip(g: Set, at: Vector3, index: int) -> void:
	var outward := -signf(at.z)
	var curb := Vector3(at.x,at.y,-outward*CURB_Z)
	var back := at.z-outward*Station.DOOR_DEPTH
	var area := Rect2(at.x-3.45,minf(curb.z,back),6.90,absf(curb.z-back))
	var finish := "neon_amber" if index==0 else "neon_jade"
	g.box("podium",Vector3(at.x,at.y-.302,area.get_center().y),Vector3(area.size.x,.516,area.size.y))
	g.roof_surface(area.grow(-.083),at.y-.044,"adjacent_roof" if index!=1 else "cast_roof")
	g.box("iron",curb+Vector3(0,-.43,-outward*.066),Vector3(6.94,.14,.21))
	for i in 5:
		var joist := Vector3(at.x+(float(i)-2.0)*1.19,at.y-.67,area.get_center().y)
		g.box("painted_rail",joist,Vector3(.15,.27,area.size.y-.19))
	g.box("table_light",curb+Vector3(-2.09,-.58,-outward*.11),Vector3(.73,.063,.12))
	g.lamp(curb+Vector3(-2.09,-.79,-outward*.35),Color("dbb693"),1.21,3.6)
	for side: float in [-1.0,1.0]:
		var corner := curb+Vector3.RIGHT*3.36*side
		g.rail(corner,Vector3(corner.x,corner.y,back),2)
		var lip := curb+Vector3.RIGHT*1.23*side
		g.rail(corner,lip,2)
		g.box(finish,lip+Vector3(-.29*side,.045,-outward*.13),Vector3(.37,.055,.12))
		var support := curb+Vector3(side*2.36,-.32,-outward*.23)
		g.rod("iron",support,Vector3(support.x,-1.68,at.z-outward*.1),.18)
		for stripe in 5:
			var p := curb+Vector3(side*(.20+float(stripe)*.232),.018,-outward*.27)
			g.rod("brass",p,p+Vector3(.12,0,outward*.18),.049)

static func _stack(g: Set, at: Vector3) -> void:
	for side: float in [-1.0,1.0]:
		var duct := at+Vector3(side*0.55,1.34,0)
		g.drum("iron",duct,Vector3(.60,2.54,.60))
		g.drum("painted_rail",duct+Vector3.UP*1.32,Vector3(.78,.13,.78))
		g.rod("painted_rail",duct-Vector3.UP*.76,duct+Vector3(0,-.76,1.64),0.30)

static func _city_silhouette(g: Set) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = CITY_SURFACE
	material.set_shader_parameter("city_paint",CITY_FINISH.get_shader_parameter("city_paint"))
	material.set_shader_parameter("city_grain",CITY_FINISH.get_shader_parameter("city_grain"))
	var upper_storeys := Node3D.new()
	upper_storeys.name = "UpperStoreys"
	g.root.add_child(upper_storeys)
	_rooftop_storeys(g,upper_storeys,material,NORTH_BANK,NORTH_UPPER_STOREYS,1.0)
	_rooftop_storeys(g,upper_storeys,material,SOUTH_BANK,SOUTH_UPPER_STOREYS,-1.0)
	for row in 2:
		for index in 20:
			var height := 36.0+float((index*7+row)%8)*5.6+TOWER_FOOT_Y-Understreet.STREET_Y
			var extent := Vector3(11.0+float(index%4)*2.2,height,9.0+float(index%3)*3.5)
			var site := Vector3(90.0-float(index)*16.7+float(row)*4.5,Understreet.STREET_Y,-28.0-float(row)*20.0-float(index%3)*2.7)
			var model := (index+2*row)%DISTANT_BLOCKS.size()
			var tower := _city_block(g,material,model,site,extent)
			tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tower.set_instance_shader_parameter("variation",float(index+13*row)*2.31)
			tower.set_instance_shader_parameter("office",.43+float(index%5)*.08)
			g.root.add_child(tower)
	# The distant skyline continues behind the blocks at the join.
	var end_block := _city_block(g,material,3,Vector3(LOOP_WEST-3.6,Understreet.STREET_Y,-70.5),
		Vector3(22.8,74.5,13.2))
	end_block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	end_block.set_instance_shader_parameter("variation",43.0)
	end_block.set_instance_shader_parameter("office",.56)
	g.root.add_child(end_block)
	return material

static func _rooftop_storeys(g: Set, host: Node3D, material: ShaderMaterial, bank: Array, blocks: Array, toward: float) -> void:
	for block: Array in blocks:
		var plot: Vector4 = bank[block[0]]
		var setback: Vector2 = block[2]
		var extent: Vector3 = block[3]
		var footing := Vector3(plot.x+setback.x,plot.w-.18,plot.z-toward*(setback.y+extent.z*.5))
		if toward>0.0 and block[0] in [2,11,18]:
			_relay_tower(g,footing,extent,1.0 if block[0]==11 else -1.0)
			continue
		var tower := _city_block(g,material,block[1],footing,extent)
		tower.set_instance_shader_parameter("variation",float(block[0])*1.73+toward)
		tower.set_instance_shader_parameter("office",.56 if toward>0.0 else .38)
		host.add_child(tower)

static func _relay_tower(g: Set, footing: Vector3, extent: Vector3, offset_side: float) -> void:
	var plinth := 3.35
	var top := footing.y+extent.y
	var depth := extent.z
	var width := extent.x
	g.box("board_cast",footing+Vector3.UP*plinth*.5,Vector3(width,plinth,depth))
	var core_x := footing.x+width*.14*offset_side
	var wing_x := footing.x-width*.365*offset_side
	var wing_top := footing.y+extent.y*.70
	g.box("soot_plaster",Vector3(core_x,(footing.y+top)*.5,footing.z-.13),
		Vector3(width*.72,extent.y,depth-.29))
	g.box("board_cast",Vector3(wing_x,(wing_top+footing.y)*.5,footing.z-.22),
		Vector3(width*.26,wing_top-footing.y,depth-.54))
	var zip := Vector3(core_x,top,footing.z-.13)
	g.roof_surface(Rect2(zip.x-width*.362,zip.z-depth*.5+.16,width*.724,depth-.32),top,"asphalt_roof")
	g.box("iron",zip+Vector3(0,-.15,0),Vector3(width*.76,.36,depth-.16))
	g.roof_surface(Rect2(wing_x-width*.128,footing.z-depth*.5+.05,width*.256,depth-.54),wing_top,"cast_roof")
	var height := top-footing.y
	var bay_z := footing.z+depth*.5-.260
	var front := Vector3(core_x,footing.y+height*.5,bay_z)
	g.box("iron",front+Vector3.BACK*.016,Vector3(width*.51,height-.78,.22))
	var vloors := floori((height-.72)/2.51)
	for level in vloors:
		var y := footing.y+1.52+float(level)*2.51
		for bay: float in [-1.0,1.0]:
			var at := Vector3(core_x+bay*width*.119,y,bay_z+.14)
			if level%4==2 or (level%4==1 and bay<0.0):
				g.box("black",at,Vector3(width*.19,1.19,.16))
				for slat in 5:
					g.box("painted_rail",at+Vector3(0,-.44+float(slat)*.205,.107),Vector3(width*.179,.059,.063))
			else:
				g.window(Set.DOUBLE_WINDOW,at,Vector2(width*.195,1.18),0.0,Vector2(width*.213,1.59),"iron")
		g.box("lower_precast",Vector3(core_x,y-.84,bay_z+.19),Vector3(width*.68,.11,.51))
	for side: float in [-1.0,1.0]:
		g.box("board_cast",front+Vector3(side*width*.305,0,.23),Vector3(.32,height-.39,.55))
	var mast := zip+Vector3(width*.16,0,-depth*.24)
	g.box("iron",mast+Vector3.UP*.40,Vector3(.87,.80,.91))
	g.rod("zinc",mast+Vector3.UP*.68,mast+Vector3.UP*2.52,.084)
	g.box("neon_cherry",mast+Vector3.UP*2.55,Vector3(.12,.08,.12))

static func _city_block(g: Set, material: ShaderMaterial, model: int, footing: Vector3, extent: Vector3) -> MeshInstance3D:
	var tower := MeshInstance3D.new()
	tower.mesh = DISTANT_BLOCKS[model]
	tower.material_override = material
	var bounds := tower.mesh.get_aabb()
	tower.scale = extent/bounds.size
	var pivot := Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	tower.position = footing-pivot*tower.scale
	for backing: AABB in CITY_BLOCK_BACKINGS[model]:
		g.box("podium",footing+backing.get_center()*extent,backing.size*extent)
	return tower

