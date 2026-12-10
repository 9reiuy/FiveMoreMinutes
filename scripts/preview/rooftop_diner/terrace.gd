extends RefCounted

const Set := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const Block := preload("res://scripts/preview/rooftop_diner/diner_block.gd")
const Signs := preload("res://scripts/preview/rooftop_diner/shop_signs.gd")
const Neighbors := preload("res://scripts/preview/rooftop_diner/market_neighbors.gd")
const Saloon := preload("res://scripts/preview/rooftop_diner/saloon.gd")
const Parking := preload("res://scripts/preview/rooftop_diner/hover_parking.gd")
const VENTS := preload("res://art/h06_lift_exterior/meshes/tower_exhaust.res")
const DOOR := Block.DINING_THRESHOLD
const DOOR_HALF_WIDTH := Saloon.HALF_OPENING
const ENTRY_WALL_DEPTH := 0.44
const HATCH_X := Block.FRONT_X-0.34
const SPAWN := Vector3(0.67,0,-0.32)
const DINER_NAME := "星轨餐吧"
enum Table { COFFEE, MENU, SUPPER }

static func build(room: Node3D, palette: Dictionary) -> Node3D:
	# The drains and threshold travel with this roof when it is placed in the harbour.
	var deck := palette.roof as ShaderMaterial
	deck.set_shader_parameter(&"world_to_patio", room.global_transform.affine_inverse())
	var g := Set.new(room, palette)
	var roof_node := Node3D.new()
	roof_node.name = "DinerRoof"
	room.add_child(roof_node)
	var roof := Set.new(roof_node,palette)
	_roof(g)
	Parking.build(room,palette)
	_storefront(g,roof)
	_service_core(g)
	_cafe_table(g, Vector3(-6.45,0,1.65), 0.25,Table.COFFEE)
	_cafe_table(g, Vector3(-2.25,0,-1.14), -0.27,Table.MENU)
	_cafe_table(g, Vector3(-3.75,0,3.70), 0.10,Table.SUPPER)
	_service_yard(g)
	_deck_wear(g)
	_string_lamps(g)
	_terrace_atmosphere(room)
	Block.build(g,roof,-7.2)
	g.flush()
	roof.flush()
	var residents := Neighbors.new()
	residents.name = "Neighborhood"
	room.add_child(residents)
	var evening := DirectionalLight3D.new()
	evening.rotation_degrees = Vector3(-43,-38,0)
	evening.name = "NightSkyFill"
	evening.light_color = Color("b0bdc6")
	evening.light_energy = 0.115
	evening.light_volumetric_fog_energy = 0.12
	evening.shadow_enabled = true
	evening.directional_shadow_max_distance = 29.0
	room.add_child(evening)
	return roof_node

static func _roof(g: Set) -> void:
	# The patio ends at the room's front wall; the eastern stair landing extends beside it.
	var south_edge := 5.32
	var depth := south_edge-Block.FRONT_Z
	var center_z := (south_edge+Block.FRONT_Z)*0.5
	g.box("iron",Vector3(-1.78,-0.33,center_z),Vector3(14.70,0.65,depth))
	g.box("roof",Vector3(-1.78,-0.05,center_z),Vector3(14.62,0.10,depth))
	g.blocker(Vector3(-1.78,-0.17,center_z),Vector3(14.70,0.34,depth))
	var landing_width := 5.53-Block.EAST_X
	var stair_landing := Vector3(Block.EAST_X+landing_width*0.5,-0.05,Block.FRONT_Z-0.285)
	g.box("roof",stair_landing,Vector3(landing_width,0.10,0.57))
	g.blocker(stair_landing-Vector3.UP*0.12,Vector3(landing_width,0.34,0.57))
	# The old standalone foundation is replaced by the harbor podium. These brackets carry the lip.
	for x: float in [-8.46,-5.27,-1.92,1.42,4.56]:
		var base := Vector3(x,-2.28,4.19)
		g.rod("iron",base,Vector3(x,-.34,5.22),.201)
		g.box("painted_rail",base+Vector3.BACK*.15,Vector3(.30,.46,.33))
	for z in [-4.04,5.10]:
		g.box("caution_paint",Vector3(-1.79,0.028,z),Vector3(14.48,0.045,0.095))
	g.box("caution_paint",Vector3(-8.92,0.028,0.37),Vector3(0.095,0.045,9.5))
	for span: Vector2 in [Vector2(-4.38,Parking.ACCESS.x),Vector2(Parking.ACCESS.y,5.12)]:
		g.box("caution_paint",Vector3(5.35,.028,(span.x+span.y)*.5),Vector3(.095,.045,span.y-span.x))
	for x: float in [-1.05,0.85]:
		g.box("black",Vector3(x,0.001,3.73),Vector3(1.59,0.014,2.10))
		for side: float in [-1.0,1.0]:
			g.box("painted_rail",Vector3(x+side*0.752,0.017,3.73),Vector3(0.083,0.033,2.09))
			g.box("painted_rail",Vector3(x,0.017,3.73+side*0.99),Vector3(1.43,0.033,0.096))
			for z: float in [2.76,4.70]:
				g.drum("iron",Vector3(x+side*0.751,0.034,z),Vector3(0.055,0.017,0.055))
		for k in 12:
			g.box("iron",Vector3(x-0.66+k*0.12,0.019,3.73),Vector3(0.043,0.023,1.91))
		g.box("painted_rail",Vector3(x,0.021,3.73),Vector3(1.42,0.025,0.057))
	Block.edge(g,Vector3(-9.0,0,5.23),Vector3(5.46,0,5.23))
	Block.edge(g,Vector3(5.46,0,5.23),Vector3(5.46,0,Parking.ACCESS.y))
	Block.edge(g,Vector3(5.46,0,Parking.ACCESS.x),Vector3(5.46,0,-4.52))
	Block.edge(g,Vector3(5.46,0,-4.52),Block.UPPER_GATE+Vector3.RIGHT*Block.HALF_STAIR)
	Block.edge(g,Block.UPPER_GATE+Vector3.LEFT*Block.HALF_STAIR,Vector3(Block.EAST_X,0,-4.52))
	# Narrow planters at the exposed corners, away from the entry aisle.
	for at: Vector3 in [Vector3(3.93,0,4.78),Vector3(-7.73,0,-0.62)]:
		g.box("teal",at+Vector3.UP*0.23,Vector3(1.48,0.46,0.49))
		g.box("darkwood",at+Vector3.UP*0.465,Vector3(1.36,0.05,0.41))
		var leaves := Set.BUILDER.MeshBuilder.new()
		for j in 5:
			var p := at+Vector3(-0.54+j*0.27,0.49,sin(j*2.0)*0.05)
			for k in 7:
				var a := TAU*k/7.0+j*2.10
				var outward := Vector3(cos(a),0,sin(a))
				var width := Vector3(-outward.z,0,outward.x)*0.055
				var ridge := p+outward*0.12+Vector3.UP*(0.14+0.055*sin(j+k))
				var tip := p+outward*(0.23+0.07*sin(j+2*k))+Vector3.UP*(0.24+0.13*cos(k*1.7))
				var normal := (Vector3.UP-outward*0.66).normalized()
				for direction in [-1,1]:
					var edge: Vector3 = ridge+width*direction
					leaves.quad(g.surfaces.leaf,p,ridge+Vector3.UP*0.035,tip,edge,normal)
					leaves.quad(g.surfaces.leaf,p,edge,tip,ridge+Vector3.UP*0.035,-normal)
		var foliage := MeshInstance3D.new()
		foliage.mesh = leaves.bake()
		g.root.add_child(foliage)
		g.blocker(at+Vector3.UP*0.25,Vector3(1.48,0.51,0.52))

static func _storefront(g: Set, roof: Set) -> void:
	var z := Block.FRONT_Z
	var floorplan := Block.FOOTPRINT
	var height := Saloon.SHELL_SIZE.y
	var dx := DOOR.x
	var left_jamb := dx-DOOR_HALF_WIDTH
	var right_jamb := dx+DOOR_HALF_WIDTH
	var front := z+ENTRY_WALL_DEPTH
	var lintel_bottom := Saloon.OPENING_HEIGHT+0.14
	var tall_face := lintel_bottom-0.90
	for span: Vector2 in [
		Vector2(floorplan.position.x,HATCH_X-1.66),
		Vector2(HATCH_X+1.66,left_jamb),Vector2(right_jamb,Block.EAST_X)
	]:
		roof.box("storefront_wall",Vector3((span.x+span.y)*0.5,0.90+tall_face*0.5,z+ENTRY_WALL_DEPTH*0.5),
			Vector3(span.y-span.x,tall_face,ENTRY_WALL_DEPTH))
	for span: Vector2 in [Vector2(floorplan.position.x,left_jamb),Vector2(right_jamb,Block.EAST_X)]:
		var mid := (span.x+span.y)*0.5
		var width := span.y-span.x
		g.box("storefront_wall",Vector3(mid,0.45,z+ENTRY_WALL_DEPTH*0.5),Vector3(width,0.90,ENTRY_WALL_DEPTH))
		g.box("storefront_plinth",Vector3(mid,0.21,front+0.019),Vector3(width,0.42,0.105))
		g.box("storefront_wall",Vector3(mid,0.437,front+0.015),Vector3(width,0.035,0.096))
		g.blocker(Vector3(mid,1.61,z+(ENTRY_WALL_DEPTH+0.07)*0.5),Vector3(width,3.22,ENTRY_WALL_DEPTH+0.07))
	roof.capped_box("StorefrontLintel","storefront_wall",
		Vector3(Block.FRONT_X,(height+lintel_bottom)*0.5,z+ENTRY_WALL_DEPTH*0.5),
		Vector3(floorplan.size.x,height-lintel_bottom,ENTRY_WALL_DEPTH+0.04))
	var crown_depth := 2.32+ENTRY_WALL_DEPTH+0.08
	var crown_z := front+0.08-crown_depth*0.5
	roof.capped_box("StorefrontTopBlack","iron",Vector3(Block.FRONT_X,height+0.065,crown_z),Vector3(floorplan.size.x+0.10,0.13,crown_depth))
	roof.box("iron",Vector3(Block.FRONT_X,height+0.14,front+0.06),Vector3(floorplan.size.x+0.19,0.20,0.15))
	for x: float in [floorplan.position.x,Block.EAST_X]:
		roof.box("iron",Vector3(x,height+0.14,crown_z),Vector3(0.14,0.20,crown_depth))
	# The concrete opening has a deep jamb and its own visible head, separate from the signboards.
	for side: float in [-1.0,1.0]:
		var jamb_x := dx+side*(DOOR_HALF_WIDTH+0.053)
		roof.box("storefront_plinth",Vector3(jamb_x,Saloon.OPENING_HEIGHT*0.5,z+ENTRY_WALL_DEPTH*0.5),
			Vector3(0.106,Saloon.OPENING_HEIGHT,ENTRY_WALL_DEPTH+0.083))
	roof.box("storefront_plinth",Vector3(dx,Saloon.OPENING_HEIGHT+0.07,z+ENTRY_WALL_DEPTH*0.5),
		Vector3(DOOR_HALF_WIDTH*2+0.212,0.14,ENTRY_WALL_DEPTH+0.083))
	roof.box("brass",Vector3(dx,Saloon.OPENING_HEIGHT+0.026,front+0.049),Vector3(DOOR_HALF_WIDTH*2,0.042,0.023))
	g.box("painted_rail",Vector3(dx,0.01,front-0.086),Vector3(DOOR_HALF_WIDTH*2-0.02,0.018,0.20))
	for strip in 3:
		g.box("iron",Vector3(dx,0.021,front-0.145+strip*0.053),Vector3(DOOR_HALF_WIDTH*2-0.10,0.006,0.018))

	# The two signs share one row on the wall, above the passage and outside the opening.
	var sign_width := 4.72
	var title_x := left_jamb-0.22-sign_width*0.5
	var sign_y := 3.53
	var sign_face := Vector3(title_x,sign_y,front+0.18)
	roof.box("marquee_housing",sign_face-Vector3.BACK*0.10,Vector3(sign_width,0.81,0.23))
	roof.box("teal",sign_face+Vector3.BACK*0.022,Vector3(sign_width-0.14,0.67,0.075))
	var marquee := g.lamp(sign_face+Vector3(-0.63,0.31,0.43),Color("ead6bd"),1.42,3.6)
	marquee.light_volumetric_fog_energy = 1.85
	marquee.name = "StorefrontMarqueeLight"
	for side: float in [-1.0,1.0]:
		var rail := sign_face+Vector3(0,side*0.348,0.065)
		roof.box("brass",rail-Vector3.BACK*0.040,Vector3(sign_width+0.01,0.046,0.105))
		if side < 0.0:
			var lens := roof.fixture_lens(roof.drum_mesh,"neon_cherry",rail,Vector3(.036,4.52,.036),Basis(Vector3.FORWARD,PI*.5))
			Set.OPTICS.mark_fixture(lens, marquee, [lens], -INF, Vector3.BACK)
		else:
			roof.rod("neon_cherry",rail-Vector3.RIGHT*2.26,rail+Vector3.RIGHT*2.26,0.036)
	Signs.diner_title(roof,sign_face+Vector3(0.025,0,0.084))
	var open_face := sign_face+Vector3(sign_width*0.5+0.97,0,0.078)
	Signs.diner_open(roof,open_face)
	var open_lamp := g.lamp(open_face+Vector3(0.57,0,0.29),Color("e6a2ac"),1.18,2.75)
	open_lamp.light_volumetric_fog_energy = 1.95
	open_lamp.name = "StorefrontOpenLight"
	var door_lamp := g.lamp(Vector3(dx,Saloon.OPENING_HEIGHT-0.02,front+0.69),Color("f4c58e"),2.65,5.80,true)
	door_lamp.light_volumetric_fog_energy = 1.55
	door_lamp.name = "StorefrontDoorLight"
	_takeaway(g,Vector3(HATCH_X,0,z))
	g.box("darkwood",Vector3(dx+1.40,1.23,front+0.035),Vector3(0.61,0.91,0.12))
	g.box("slate",Vector3(dx+1.40,1.23,front+0.108),Vector3(0.52,0.81,0.033))
	Signs.place_diner_face(g,1,Vector3(dx+1.40,1.23,front+0.129),Vector2(0.50,0.78))
	for i in 2:
		var p := Vector3(-8.69+i*0.29,height+0.12,-5.66)
		roof.rod("iron",p,p+Vector3(0,1.05+i*0.13,0),0.17)
		roof.drum("tar",p+Vector3(0,1.09+i*0.13,0),Vector3(0.29,0.11,0.29))
	_place_model(roof.root, VENTS, Vector3(-2.05,height+0.13,-5.52),Vector3(1.56,0.67,0.87),1,g.surfaces.iron)
	# The extraction unit discharges sideways behind a circular safety grille.
	roof.box("iron",Vector3(-6.92,4.89,-5.50),Vector3(2.10,0.73,1.06))
	for x: float in [-7.43,-6.43]:
		roof.piece(roof.drum_mesh,"tar",Vector3(x,4.90,-4.95),Vector3(0.58,0.10,0.58),Basis(Vector3.RIGHT,PI*0.5))
		roof.ellipse("iron",Vector3(x,4.90,-4.88),Vector3.RIGHT*0.25,Vector3.UP*0.25,0.032)
		for j in 4:
			var d := Vector3(cos(j*PI/4),sin(j*PI/4),0)*0.24
			roof.rod("iron",Vector3(x,4.90,-4.87)-d,Vector3(x,4.90,-4.87)+d,0.026)

static func _takeaway(g: Set, p: Vector3) -> void:
	g.box("darkwood",p+Vector3(0,1.76,.16),Vector3(3.28,1.90,.10))
	g.box("painted_rail",p+Vector3(0,.89,.50),Vector3(3.42,.62,.65))
	g.box("iron",p+Vector3(.17,1.215,.51),Vector3(3.09,.085,.87))
	g.box("zinc",p+Vector3(.17,1.243,.955),Vector3(3.10,.058,.085))
	g.blocker(p+Vector3(0,.78,.45),Vector3(3.42,1.56,.86))

	# A narrow enamel menu sits beside a single open pickup bay and a glazed shelf.
	var menu := p+Vector3(-1.20,1.93,.53)
	g.box("zinc",menu,Vector3(.65,1.32,.20))
	g.box("oxblood",menu+Vector3(0,0,.115),Vector3(.58,1.19,.034))
	Signs.place_diner_face(g,2,menu+Vector3(0,0,.135),Vector2(.56,1.14))
	g.box("table_light",menu+Vector3(0,.54,.138),Vector3(.41,.023,.027))
	for x: float in [-.80,.72,1.58]:
		g.box("painted_rail",p+Vector3(x,1.92,.68),Vector3(.10,1.43,.15))
	g.box("iron",p+Vector3(-.04,2.53,.64),Vector3(1.49,.23,.19))
	g.box("tar",p+Vector3(-.04,2.48,.748),Vector3(1.36,.033,.04))
	g.box("zinc",p+Vector3(1.13,1.91,.38),Vector3(.72,.052,.45))
	g.box("zinc",p+Vector3(1.13,2.49,.69),Vector3(.82,.065,.15))
	g.piece(g.pane_mesh,"showcase_glass",p+Vector3(1.15,1.89,.747),Vector3(.75,1.20,1))
	for i in 3:
		g.bottle(p+Vector3(.90+i*.18,1.94,.40),"amber" if i==0 else "bottle",.26+i*.032)
	g.box("teal",p+Vector3(1.17,1.48,.33),Vector3(.57,.43,.28))
	g.box("iron",p+Vector3(1.17,1.50,.49),Vector3(.50,.25,.044))
	g.box("tar",p+Vector3(-.46,1.33,.54),Vector3(.40,.12,.39))
	g.mug(p+Vector3(-.44,1.39,.54),.36)
	g.box("paper",p+Vector3(.48,1.295,.78),Vector3(.31,.048,.25),-.12)
	g.box("iron",p+Vector3(.35,1.49,.34),Vector3(.36,.43,.29))
	g.box("tar",p+Vector3(.35,1.52,.50),Vector3(.30,.21,.035))
	g.box("table_light",p+Vector3(.35,1.56,.521),Vector3(.19,.044,.015))

	# A single sloping steel canopy, with one wide repair sheet at the weather edge.
	var hood := p+Vector3(0,2.79,.61)
	var pitch := Basis(Vector3.RIGHT,.21)
	g.piece(g.box_mesh,"painted_rail",hood,Vector3(3.57,.11,.99),pitch)
	g.piece(g.box_mesh,"iron",hood+pitch*Vector3(-1.29,.065,0),Vector3(.79,.026,.93),pitch)
	g.box("zinc",hood+Vector3(0,-.11,.49),Vector3(3.64,.115,.10))
	g.box("iron",hood+Vector3(.69,-.161,.40),Vector3(1.37,.072,.13))
	g.box("table_light",hood+Vector3(.69,-.204,.40),Vector3(1.23,.024,.07))
	for x: float in [-1.61,1.58]:
		g.rod("iron",p+Vector3(x,2.21,.23),p+Vector3(x,2.68,.99),.052)
	g.lamp(p+Vector3(-.44,2.33,.58),Color("ffbf88"),1.65,3.10).name = "StorefrontHatchLight"
	g.lamp(p+Vector3(.63,2.51,1.16),Color("ffe0ac"),1.52,3.86).name = "StorefrontCanopyLight"

static func _service_core(g: Set) -> void:
	var lot := Block.FOOTPRINT
	var west_face := Block.DINING_ORIGIN.x+Saloon.WEST_WALL_X-0.15
	var back_face := Block.DINING_ORIGIN.z-5.56
	var service_width := west_face-lot.position.x
	var service_depth := Block.DINING_THRESHOLD.z-back_face
	var west_service := Vector3(lot.position.x+service_width*0.5,2.01,back_face+service_depth*0.5)
	var west_size := Vector3(service_width,4.02,service_depth)
	g.capped_box("WestServiceCore","darkwood",west_service,west_size)
	g.blocker(west_service,west_size)
	var rear_depth := back_face-lot.position.y
	var rear_service := Vector3(Block.FRONT_X,2.01,lot.position.y+rear_depth*0.5)
	var rear_size := Vector3(lot.size.x,4.02,rear_depth)
	g.capped_box("RearServiceCore","darkwood",rear_service,rear_size)
	g.blocker(rear_service,rear_size)

static func _cafe_table(g: Set, at: Vector3, angle: float, style: Table) -> void:
	var top := at+Vector3.UP*0.68
	var width := 0.84
	var depth := 0.84
	match style:
		Table.COFFEE:
			g.drum("iron",at+Vector3.UP*0.035,Vector3(0.41,0.07,0.41))
			g.drum("iron",at+Vector3.UP*0.34,Vector3(0.092,0.58,0.092))
			g.drum("chrome",top-Vector3.UP*0.032,Vector3(width,0.060,depth))
			g.drum("enamel",top-Vector3.UP*0.008,Vector3(width-0.025,0.020,depth-0.025))
			g.drum("cream",top+Vector3(-0.10,0.012,0.06),Vector3(0.225,0.022,0.225))
			g.mug(top+Vector3(-0.10,0.027,0.06),0.64)
			g.rod("chrome",top+Vector3(0.103,0.013,-0.10),top+Vector3(0.18,0.013,0.043),0.014)
		Table.MENU:
			width = 0.78
			depth = 0.72
			for dx: float in [-0.26,0.26]:
				for dz: float in [-0.23,0.23]:
					g.rod("painted_rail",at+Vector3(dx*1.12,0.025,dz*1.12),at+Vector3(dx,0.63,dz),0.042)
			g.cushion("iron",top-Vector3.UP*0.039,Vector3(width+0.025,0.063,depth+0.025),0.027)
			g.cushion("stone",top-Vector3.UP*0.015,Vector3(width,0.035,depth),0.016)
			g.menu_and_receipt(top)
		Table.SUPPER:
			width = 1.10
			depth = 0.70
			for dx: float in [-0.36,0.36]:
				g.rod("iron",at+Vector3(dx,0.04,-0.28),at+Vector3(dx,0.63,0.23),0.048)
				g.rod("iron",at+Vector3(dx,0.04,0.28),at+Vector3(dx,0.63,-0.23),0.048)
				g.box("iron",at+Vector3(dx,0.625,0),Vector3(0.063,0.065,0.67))
			for i in 5:
				g.cushion("darkwood" if i==3 else "wood",top+Vector3(0,-0.025,(i-2)*0.141),
					Vector3(width,0.05,0.129),0.016)
			g.supper_tray(top)
			g.globe("glass",top+Vector3(0.35,0.095,-0.07),Vector3(0.125,0.185,0.125))
	g.blocker(at+Vector3.UP*0.34,Vector3(width,0.68,depth))
	for side: float in [-1.0,1.0]:
		var outward := Vector3(cos(angle)*side,0,sin(angle)*side)
		var across := Vector3(-outward.z,0,outward.x)
		var p := at+outward*(width*0.5+0.46)
		var seat_top := p+Vector3.UP*0.385
		g.drum("oxblood" if style!=Table.MENU else "iron",seat_top-Vector3.UP*0.038,Vector3(0.46,0.076,0.46))
		for j: float in [-1.0,1.0]:
			g.rod("iron", p+across*0.17*j+outward*0.18, p+across*0.16*j+outward*0.18+Vector3.UP*0.71,0.035)
			g.rod("iron", p+across*0.18*j-outward*0.18, p+across*0.15*j-outward*0.14+Vector3.UP*0.36,0.035)
		g.rod("wood" if style==Table.COFFEE else "painted_rail",p-across*0.18+outward*0.18+Vector3.UP*0.67,
			p+across*0.18+outward*0.18+Vector3.UP*0.67,0.065)
		g.blocker(p+Vector3.UP*0.20,Vector3(0.46,0.40,0.46))
		# The seated drawing faces three-quarters towards the camera, with its boots over the near edge.
		var contact := seat_top+Vector3.BACK*0.196-outward*0.036
		if style==Table.COFFEE and side>0: g.seat_contact("Coffee",contact,false)
		if style==Table.SUPPER and side<0: g.seat_contact("Supper",contact,true)

static func _string_lamps(g: Set) -> void:
	var end := Vector3(5.40,2.66,-.76)
	g.rod("iron",Vector3(end.x,0,end.z),end+Vector3.UP*0.14,0.075)
	var start := Vector3(-0.37,3.78,-4.12)
	var last := start
	var lamp := g.lamp(Vector3(2.68,2.36,-2.4),Color("ffc88b"),2.05,5.4)
	lamp.name = "TerraceStringLampLight"
	lamp.light_volumetric_fog_energy = 1.65
	for i in range(1,13):
		var t := i/12.0
		var p := start.lerp(end,t) - Vector3.UP*(sin(PI*t)*0.48)
		g.rod("black",last,p,0.026)
		if i % 2 == 1:
			g.rod("tar",p,p-Vector3.UP*0.17,0.045)
			var bulb := p-Vector3.UP*0.24
			var size := Vector3(.13,.16,.13)
			if i == 7:
				var lens := g.fixture_lens(g.globe_mesh,"table_light",bulb,size)
				Set.OPTICS.mark_fixture(lens, lamp, [lens], -INF, Vector3.BACK)
			else:
				g.globe("table_light",bulb,size)
		last = p

static func _service_yard(g: Set) -> void:
	for side in [-1,1]:
		var x: float = -2.64+side*1.08
		for end in [-1,1]:
			var z: float = 0.33+end*0.94
			g.box("paper",Vector3(x,0.014,z-end*0.16),Vector3(0.036,0.011,0.35))
			g.box("paper",Vector3(x-side*0.16,0.014,z),Vector3(0.35,0.011,0.036))
	for r in 3:
		for j in 4:
			g.box("caution_paint",Vector3(5.03,0.018,-3.43+r*3.25+j*0.19),Vector3(0.30,0.014,0.076),-0.41)
	for i in 2:
		var p := Vector3(-8.86+i*0.22,0,-3.92)
		g.rod("iron",p+Vector3.UP*0.24,p+Vector3.UP*(3.23+i*0.22),0.12)
		g.rod("iron",p+Vector3.UP*(3.23+i*0.22),p+Vector3(0.81,3.23+i*0.22,0),0.12)
		for h: float in [0.43,1.28,2.54]:
			g.drum("brass",p+Vector3.UP*h,Vector3(0.16,0.066,0.16))
	var board := Vector3(-3.64,0,-2.88)
	var turn := Basis(Vector3.RIGHT,-0.11)
	g.piece(g.box_mesh,"brass",board+Vector3.UP*0.57,Vector3(0.66,1.08,0.082),turn)
	g.piece(g.box_mesh,"slate",board+Vector3(0,0.60,0.058),Vector3(0.56,0.85,0.045),turn)
	for dx: float in [-0.28,0.28]:
		g.rod("wood",board+Vector3(dx,0.03,-0.37),board+Vector3(dx,1.09,-0.01),0.052)
		g.rod("wood",board+Vector3(dx,0.03,0.13),board+Vector3(dx,1.09,-0.01),0.052)
	Signs.place_diner_face(g,3,board+Vector3(0,0.60,0.058)+turn.z*0.028,Vector2(0.53,0.81),turn)
	g.blocker(board+Vector3.UP*0.51,Vector3(0.62,1.02,0.52))
	# A warm working lamp throws a pool across the terrace and the first table.
	var post := Vector3(-8.62,0,2.75)
	g.rod("iron",post,post+Vector3(0,2.72,0),0.12)
	g.rod("iron",post+Vector3.UP*2.70,post+Vector3(0.71,2.74,0),0.082)
	g.piece(g.shade_mesh,"brass",post+Vector3(0.72,2.62,0),Vector3(0.47,0.20,0.47))
	g.globe("table_light",post+Vector3(0.72,2.51,0),Vector3(0.39,0.13,0.39))
	var work_lamp := g.lamp(post+Vector3(0.72,2.37,0),Color("ffb27b"),3.4,6.6,true)
	work_lamp.light_volumetric_fog_energy = 1.45
	for z: float in [-2.83,1.33,4.51]:
		g.box("tar",Vector3(5.31,0.28,z),Vector3(0.20,0.39,0.32))
		g.box("tube_gold",Vector3(5.19,0.30,z),Vector3(0.022,0.075,0.22))

static func _terrace_atmosphere(room: Node3D) -> void:
	const ATMO := preload("res://scripts/dream/scene_atmosphere_fx.gd")
	var atmo := Node3D.new()
	atmo.name = "TerraceAtmosphere"
	room.add_child(atmo)
	# Subtle neon & kitchen warm air haze hugging the storefront marquee & hatch.
	ATMO.add_fog_volume(atmo, &"StorefrontNeonHaze", Vector3(-2.6, 2.15, -3.35),
		Vector3(8.6, 3.4, 3.2), 0.032, Color(1.0, 0.88, 0.80), 1, 0.12, Vector3.ZERO,
		Vector3(0.28, 0.25, 0.30), 0.12)
	# Soft exhaust mist rising above the twin terrace vent grilles.
	ATMO.add_fog_volume(atmo, &"TerraceVentMist", Vector3(-0.1, 0.90, 3.80),
		Vector3(4.2, 1.85, 2.8), 0.038, Color(0.78, 0.94, 0.96), 1, -0.38, Vector3.ZERO,
		Vector3(0.30, 0.24, 0.30), 0.16)
	# Cool cyan street-canyon upglow grazing the south terrace lip & vent grilles.
	ATMO.add_accent_light(atmo, &"SouthCanyonCyanRim", Vector3(-0.1, -0.25, 5.55),
		Color("52d2c8"), 1.35, 5.8, 1.45, 2.4)
	# Subtle warm air motes around string lamps & storefront.
	ATMO.add_lit_dust_volume(atmo, &"TerraceNightAirMotes", Vector3(-1.2, 1.55, 0.2),
		Vector3(12.5, 2.6, 8.2), 46, Color(0.96, 0.90, 0.84), 1103, 0.85, 0.22)
	# Slow rising wispy steam from the twin south exhaust grilles & takeaway kitchen hatch.
	ATMO.add_steam_plume(atmo, &"TerraceVentSteam", Vector3(-0.1, 0.06, 3.73),
		Vector2(3.1, 1.5), 2.15, 18, Color(0.84, 0.96, 0.98, 0.16), 0.22, 0.74, 0.24, 3101)
	ATMO.add_steam_plume(atmo, &"KitchenHatchSteam", Vector3(HATCH_X, 1.68, Block.FRONT_Z + 0.58),
		Vector2(1.75, 0.42), 1.60, 12, Color(1.0, 0.93, 0.84, 0.14), 0.26, 0.50, 0.18, 3119)
	# The takeaway canopy ends 1.16 m forward of the façade. Rain can fall past its lip.
	ATMO.add_world_rain(atmo, &"TakeawayEavesRain", Vector3(HATCH_X, 2.44, Block.FRONT_Z + 1.89),
		Vector3(3.4, 4.68, 1.22), 40, 0.23, 0.015, 2111)
	ATMO.add_world_rain(atmo, &"TerraceLampRain", Vector3(-7.87, 2.49, 2.73),
		Vector3(2.12, 4.82, 3.28), 48, 0.22, 0.016, 2131)
	ATMO.add_world_rain(atmo, &"StringLightRain", Vector3(2.32, 3.06, -1.84),
		Vector3(5.6, 5.94, 2.65), 65, 0.24, 0.015, 2153)
	# The median separates the two parked cars. Its pool of rain sits behind their silhouettes.
	ATMO.add_world_rain(atmo, &"ParkingLightRain", Vector3(8.05, 2.06, 0.11),
		Vector3(2.6, 3.94, 0.93), 29, 0.20, 0.015, 2161)
	# Beyond the south railing, drops pass the lit lip and continue down the side of the block.
	ATMO.add_world_rain(atmo, &"SouthRailRain", Vector3(0.15, -0.68, 7.15),
		Vector3(7.6, 8.2, 3.32), 80, 0.28, 0.017, 2179)
	# Gentle low-frequency warm breathing on storefront neon & terrace string lamps.
	var breath_specs: Array = []
	for spec in [
		["StorefrontMarqueeLight", 0.055, 0.58, 0.2],
		["StorefrontOpenLight", 0.070, 0.76, 1.7],
		["TerraceStringLampLight", 0.050, 0.44, 3.1],
	]:
		var node := room.get_node_or_null(NodePath(spec[0])) as Light3D
		if node != null:
			breath_specs.append({"light": node, "amp": spec[1], "freq": spec[2], "phase": spec[3]})
	if not breath_specs.is_empty():
		ATMO.add_light_breather(atmo, breath_specs)


static func _deck_mark(g: Set, finish: String, x: float, z: float, width: float, length: float, yaw: float) -> void:
	var level := Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-PI*0.5)
	g.piece(g.pane_mesh,finish,Vector3(x,0.010,z),Vector3(width,length,1),level)

static func _deck_wear(g: Set) -> void:
	# Heel marks follow the dining aisle. Damp patches are part of the deck coating.
	_deck_mark(g,"scuff",DOOR.x,-2.78,1.30,0.47,0.56)
	_deck_mark(g,"scuff",-3.16,-2.13,0.93,0.43,-0.41)
	_deck_mark(g,"scuff",0.57,-0.73,1.42,0.52,-0.83)
	_deck_mark(g,"scuff",-5.41,2.14,1.09,0.36,0.48)
	# A bolted repair straddles a panel join.
	var patch := Vector3(2.78,0.012,-1.27)
	g.box("iron",patch,Vector3(0.86,0.018,0.22),0.023)
	for dx: float in [-0.33,0.33]:
		for dz: float in [-0.068,0.068]:
			g.drum("iron",patch+Vector3(dx,0.017,dz),Vector3(0.042,0.017,0.042))
	var z := Block.FRONT_Z+0.129
	for x: float in [-6.46,-3.70,0.86]:
		g.piece(g.pane_mesh,"runoff",Vector3(x,0.64,z),Vector3(0.42,0.72,1))

static func _place_model(room: Node3D, mesh: Mesh, bottom: Vector3, size: Vector3, variant: int, finish: Material) -> void:
	var bounds := mesh.get_aabb()
	var factor := size/bounds.size
	var pivot := Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	var building := MeshInstance3D.new()
	building.mesh = mesh
	building.material_override = finish
	building.scale = factor
	building.position = bottom - pivot*factor
	building.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if finish is ShaderMaterial:
		building.set_instance_shader_parameter("variation",float(variant)*3.07)
		building.set_instance_shader_parameter("office",0.40+0.13*float(variant%5))
		building.set_instance_shader_parameter("roof_bounce",0.15)
	room.add_child(building)
