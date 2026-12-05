extends RefCounted

const STREET_BOUNCE := preload("res://scripts/levels/chapter_01/air_chase/chase_street_bounce.gd")

const CITY_ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const TRADE_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_trade_signs.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const WORKERS := preload("res://art/characters/workers/performance.png")
const PATRONS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_patrons.gd")
const MARKET_CROSSINGS := preload("res://scripts/levels/chapter_01/air_chase/chase_market_crossings.gd")
const MARKET_LANDINGS := preload("res://scripts/levels/chapter_01/air_chase/chase_market_landings.gd")
const FLOOR_Y := -27.9
const BAY_LENGTH := 9.0
const BAYS_PER_SECTION := 8
const HALF_WIDTH := 6.35
const SHAFT_HALF_WIDTH := 4.58
const BANK_OUTER_WIDTH := 8.98
const BANK_DECK_DEPTH := 1.46
# Setback at each bay joint. At the larger wells, adjacent districts share an open throat.
const SHAFT_PROFILES := [
	[0.0,.55,1.0,.82,.35,0.0,0.0,0.0,0.0],
	[0.0,0.0,.20,.68,1.0,.75,.32,0.0,0.0],
	[0.0,0.0,0.0,0.0,.29,.77,1.0,.55,0.0],
	[0.0,.24,.65,.91,1.0,.98,.74,.31,0.0],
	[0.0,.13,.42,.78,.98,1.0,.90,.56,0.0],
]
# Profile, west setback and east setback in metres. Wider courts sit beside the deeper lots.
const SHAFT_PLANS := [
	Vector3(3,7.8,6.2),Vector3(2,0.0,6.1),Vector3(0,7.55,4.8),Vector3(1,6.9,2.55),
	Vector3(4,7.7,6.3),Vector3(2,5.5,5.05),Vector3(1,6.1,3.7),Vector3(3,3.6,8.2),
	Vector3(2,5.9,0.0),Vector3(0,6.4,0.0),Vector3(1,2.6,4.7),Vector3(3,7.0,5.7),
	Vector3(2,5.0,3.8),Vector3(4,4.8,7.8),
]
# West and east bank offsets at the district boundary.
const SHAFT_JOINTS := [
	Vector2(3.6,4.7),Vector2.ZERO,Vector2(1.3,2.7),Vector2(3.1,1.9),
	Vector2.ZERO,Vector2(3.9,4.3),Vector2(1.70,2.1),Vector2.ZERO,
	Vector2(4.2,2.6),Vector2(2.4,1.1),Vector2.ZERO,Vector2(2.9,4.7),
	Vector2(2.1,1.0),Vector2.ZERO,
]
const CLOTH := ["canvas_russet","canvas_wheat","canvas_blue","canvas_olive"]
const STALL_TRADES := [TRADE_SIGNS.COOKSHOP,TRADE_SIGNS.PRODUCE,TRADE_SIGNS.PROVISIONS,
	TRADE_SIGNS.REPAIR,TRADE_SIGNS.FISH]
# Covered groups occupy the wider parts of the bank, on either side of the crossings.
const BANK_MARKETS := [
	[[0,2,5],[1,7]], [[1,5],[0,4,7]], [[0,4],[2,5,7]], [[1,5,7],[0,4]],
	[[2,5],[1,4,7]], [[1,4,7],[0,2]], [[0,2,6],[1,5]], [[1,5],[0,4,7]],
	[[0,4,7],[1,5]], [[1,4],[0,2,6]], [[0,5,7],[1,4]], [[1,4],[0,5,7]],
	[[1,5,7],[0,2]], [[0,4],[1,5,7]],
]
# Compact pairs keep trade on the banks where the widened shaft reduces the apron.
const COMPACT_BANK_STALLS := {
	0:[[1],[5]],
	1:[[2,4],[2,5]],
	4:[[0,1,4,7],[0,2,5]],
	7:[[0,2,4,7],[1,2,5]],
	8:[[2,6],[2,4]],
	11:[[0,2,5,6],[1,2,4,6]],
	13:[[1,2,5,7],[0,2,4]],
}
const THREE_COUNTER_CANOPIES := [[2,5],[1]]
const MARKET_SHOPS := [[0,4],[3,2],[1,4]]
const MARKET_TRIM := ["tin_red","tin_teal","tin_ochre"]
const MARKET_INK := [Color("ffd39d"),Color("b4dce8"),Color("ffe1af")]

var _tin: ArrayMesh
var _tarp: ArrayMesh
var _parasol: ArrayMesh
var patrons: PATRONS

func _init(materials: Dictionary, corrugated: ArrayMesh, inhabited := false) -> void:
	_tin = corrugated
	_tarp = _canvas_roof(materials.canvas_wheat)
	_parasol = _parasol_roof(materials.canvas_russet)
	if inhabited:
		patrons = PATRONS.new()

static func add_wear_finishes(g: SET) -> void:
	var bank := (g.surfaces.market_paving as ShaderMaterial).duplicate() as ShaderMaterial
	bank.set_shader_parameter(&"bank_wear",true)
	g.surfaces.market_bank_paving = bank
	for cloth: String in CLOTH:
		var canvas := (g.surfaces[cloth] as ShaderMaterial).duplicate() as ShaderMaterial
		canvas.set_shader_parameter(&"service_wear",.86)
		g.surfaces[cloth+"_worn"] = canvas
	for sheet: String in ["tin_teal","tin_red","tin_gray","tin_ochre"]:
		for finish: String in [sheet,sheet+"_roof"]:
			var metal := (g.surfaces[finish] as ShaderMaterial).duplicate() as ShaderMaterial
			var paint: Color = metal.get_shader_parameter(&"paint")
			var exposed: Color = metal.get_shader_parameter(&"exposed")
			metal.set_shader_parameter(&"paint",paint.lerp(Color("6c6c60"),.34).darkened(.18))
			metal.set_shader_parameter(&"exposed",exposed.darkened(.19))
			metal.set_shader_parameter(&"oxidation",.91)
			metal.set_shader_parameter(&"dampness",.34)
			g.surfaces[finish+"_worn"] = metal

func build(g: SET, start: float, section: int, zone: int) -> void:
	var walk := SET.BUILDER.MeshBuilder.new()
	var stone: Material = g.surfaces.market_paving
	var sidewall: Material = g.surfaces.chase_steel
	for bay in BAYS_PER_SECTION:
		var from := start+float(bay)*BAY_LENGTH
		var to := from+BAY_LENGTH
		var left := Vector3(CITY_ROUTE.market_axis(from)-HALF_WIDTH,FLOOR_Y,-from)
		var right := left+Vector3.RIGHT*(2.0*HALF_WIDTH)
		var next_left := Vector3(CITY_ROUTE.market_axis(to)-HALF_WIDTH,FLOOR_Y,-to)
		var next_right := next_left+Vector3.RIGHT*(2.0*HALF_WIDTH)
		walk.quad(stone,left,right,next_right,next_left,Vector3.UP)
		for side: float in [-1.0,1.0]:
			var a := left if side<0.0 else right
			var b := next_left if side<0.0 else next_right
			walk.quad(sidewall,a,b,b+Vector3.DOWN*.63,a+Vector3.DOWN*.63,Vector3.RIGHT*side)
			if bay in [1,4,6]:
				var drain := a.lerp(b,.73 if side<0.0 else .34) + Vector3(-side*.26,.016,0)
				for bar in 5:
					var edge := drain + Vector3.BACK*(float(bar)-2.0)*.155
					walk.quad(sidewall,edge,edge+Vector3.RIGHT*.22,edge+Vector3(.22,0,-.105),
						edge+Vector3.FORWARD*.105,Vector3.UP)
		var crossing := bay==3
		var along := from+(5.85 if crossing else 4.5)
		var phase := section*BAYS_PER_SECTION+bay
		var axis := CITY_ROUTE.market_axis(along)
		var aisle := 1.04*sin(along*.13)
		var walk_yaw := atan2(CITY_ROUTE.market_axis(along-1.0)-CITY_ROUTE.market_axis(along+1.0),2.0)
		var walk_frame := Transform3D(Basis(Vector3.UP,walk_yaw),Vector3(axis+aisle,FLOOR_Y,-along))
		for side: float in [-1.0,1.0]:
			var shift := .69*sin(float(phase)*1.64+side)
			var at := walk_frame*Vector3(side*1.43,0,shift if not crossing else -.68)
			var yaw := walk_yaw-side*PI*.5 + .074*sin(float(phase)+side)
			var counter := Transform3D(Basis(Vector3.UP,yaw),at)
			var width := 4.3+1.61*fposmod(float(phase)*.613+side,.98)
			var depth := 2.42+.89*fposmod(float(phase)*.357-side,.96)
			var variety := posmod(phase*3+(0 if side<0.0 else 2),5)
			if crossing:
				# Low produce benches keep the route under the iron bridge clear.
				_produce(g,counter,Vector2(2.8,2.1),phase)
			else:
				stall(g,counter,Vector2(width,depth),variety,phase)
		if bay%2==0:
			_light_court(g,walk_frame,zone,phase)
		if bay in [0,2,5,7]:
			_shade_passage(g,walk_frame,zone,phase)
			_passersby(g,walk_frame*Vector3(.23,0,1.8),phase)
		if bay%3==1:
			var support := walk_frame*Vector3(-HALF_WIDTH+.23,-2.08,0)
			g.box("plant_cast",support,Vector3(.47,3.37,3.7))
			g.box("plant_cast",support+Vector3.RIGHT*(HALF_WIDTH*2.0-.46),Vector3(.47,3.37,3.7))
	var floor_node := MeshInstance3D.new()
	floor_node.name = "PedestrianMarketDeck"
	floor_node.mesh = walk.bake()
	g.root.add_child(floor_node)

func build_banks(g: SET, start: float, section: int) -> void:
	var deck := SET.BUILDER.MeshBuilder.new()
	var lower: Vector4i = MARKET_LANDINGS.SITES.get(section,Vector4i.ZERO)
	for bay in BAYS_PER_SECTION:
		var from := start+float(bay)*BAY_LENGTH
		var to := from+BAY_LENGTH
		var address := (from+to)*.5
		var phase := section*BAYS_PER_SECTION+bay
		var crossing := crosses_shaft(section,bay)
		for side: float in [-1.0,1.0]:
			var a := shaft_point(from,side,SHAFT_HALF_WIDTH)
			var b := shaft_point(to,side,SHAFT_HALF_WIDTH)
			var outer_a := shaft_point(from,side,BANK_OUTER_WIDTH)
			var outer_b := shaft_point(to,side,BANK_OUTER_WIDTH)
			var bank_width := BANK_OUTER_WIDTH-SHAFT_HALF_WIDTH
			var bank_offset := 17.5 if side<0.0 else 0.0
			deck.quad(g.surfaces.market_bank_paving,a,b,outer_b,outer_a,Vector3.UP,
				Vector2(0,from+bank_offset),Vector2(0,to+bank_offset),
				Vector2(bank_width,to+bank_offset),Vector2(bank_width,from+bank_offset))
			var bottom := Vector3.DOWN*BANK_DECK_DEPTH
			var inner_normal := (b-a).cross(Vector3.UP).normalized()*-side
			deck.quad(g.surfaces.chase_steel,a,b,b+bottom,a+bottom,inner_normal)
			var trim := Vector3.DOWN*.88+inner_normal*.032
			g.rod("tower_bronze",a+trim,b+trim,.17)
			if crossing:
				g.rail(a,a.lerp(b,.29),1)
				g.rail(a.lerp(b,.71),b,1)
			elif lower.x==int(side) and lower.y==bay:
				MARKET_LANDINGS.build(g,deck,a,b,inner_normal,section,phase,stall,_passersby)
			else:
				g.rail(a,b,3)
			var width_on_ground := inner_normal.dot(a-outer_a)
			var setback := minf(1.64,width_on_ground-2.04)
			var at := a.lerp(b,.23 if crossing else .50)-inner_normal*setback+Vector3.UP*.001
			var frame := Transform3D(Basis.looking_at(inner_normal,Vector3.UP,true),at)
			var bank := int(side>0.0)
			var covered: bool = not crossing and bay in BANK_MARKETS[section][bank]
			if not crossing and (phase+bank*3)%5 in [0,2]:
				_floor_fittings(g,a,b,inner_normal,(phase+bank)%3)
			if crossing:
				_produce(g,frame,Vector2(2.40,1.35),phase)
			elif covered:
				_bank_market(g,frame,section,bay,side,width_on_ground)
			elif COMPACT_BANK_STALLS.has(section) and bay in COMPACT_BANK_STALLS[section][bank]:
				var bay_margin := minf(frame.origin.z+to,-from-frame.origin.z)
				_bank_stall_pair(g,frame,width_on_ground-setback,bay_margin,phase,bank)
			else:
				var width := 3.49+fposmod(float(phase)*.61+side,1.68)
				var kind := posmod(phase*3+int(side>0.0),5)
				stall(g,frame,Vector2(width,1.83),kind,phase)
				if (phase+int(side>0.0))%3!=2:
					_bank_stall_light(g,frame,width,kind,phase)
			if (phase+int(side>0.0))%3==0:
				_passersby(g,shaft_point(address-2.91,side,SHAFT_HALF_WIDTH+.64),phase)
			if not crossing and not covered and (bay+int(side>0.0)*2)%4==1:
				_bank_lantern_wire(g,from+.72,to-.64,side,phase)
		if crossing:
			_bank_crossing(g,deck,from,to,section if bay==primary_crossing(section) else -1)
			if patrons!=null:
				var walk_address := lerpf(from,to,.45 if section%2==0 else .55)
				var west := shaft_point(walk_address,-1.0,SHAFT_HALF_WIDTH-1.07)+Vector3.UP*.029
				var east := shaft_point(walk_address,1.0,SHAFT_HALF_WIDTH-1.07)+Vector3.UP*.029
				patrons.walk(g.root,west,east,phase+811,.79+float(phase%4)*.086)
	var floor_node := MeshInstance3D.new()
	floor_node.name = "MarketBanks"
	floor_node.mesh = deck.bake()
	g.root.add_child(floor_node)

static func crosses_shaft(section: int, bay: int) -> bool:
	return bay==primary_crossing(section) or (section%3==1 and bay==6)

static func primary_crossing(section: int) -> int:
	return MARKET_CROSSINGS.BRIDGE_BAYS.get(section,3)

func _bank_crossing(g: SET, deck: SET.BUILDER.MeshBuilder, from: float, to: float, sector: int) -> void:
	var front := lerpf(from,to,.29)
	var back := lerpf(from,to,.71)
	var near_west := shaft_point(front,-1.0,SHAFT_HALF_WIDTH+.25)+Vector3.UP*.014
	var near_east := shaft_point(front,1.0,SHAFT_HALF_WIDTH+.25)+Vector3.UP*.014
	var far_west := shaft_point(back,-1.0,SHAFT_HALF_WIDTH+.25)+Vector3.UP*.014
	var far_east := shaft_point(back,1.0,SHAFT_HALF_WIDTH+.25)+Vector3.UP*.014
	var fascia := Vector3.DOWN*.38
	deck.quad(g.surfaces.gallery_tread,near_west,near_east,far_east,far_west,Vector3.UP)
	deck.quad(g.surfaces.chase_steel,near_west+fascia,near_east+fascia,
		far_east+fascia,far_west+fascia,Vector3.DOWN)
	_crossing_girder(g,deck,near_west,near_east,Vector3.BACK,fascia)
	_crossing_girder(g,deck,far_west,far_east,Vector3.FORWARD,fascia)
	MARKET_CROSSINGS.edge(g,deck,near_west+Vector3.RIGHT*.25,near_east+Vector3.LEFT*.25,
		Vector3.BACK,sector,stall,_passersby)
	MARKET_CROSSINGS.edge(g,deck,far_west+Vector3.RIGHT*.25,far_east+Vector3.LEFT*.25,
		Vector3.FORWARD,sector,stall,_passersby)

static func _crossing_girder(g: SET, deck: SET.BUILDER.MeshBuilder, west: Vector3, east: Vector3,
		outward: Vector3, fascia: Vector3) -> void:
	deck.quad(g.surfaces.chase_steel,west,east,east+fascia,west+fascia,outward)
	var panels := maxi(3,roundi(east.distance_to(west)/2.8))
	g.rod("chase_steel",west+Vector3.DOWN*1.36,east+Vector3.DOWN*1.36,.24)
	for panel in panels:
		var left := west.lerp(east,float(panel)/panels)
		var right := west.lerp(east,float(panel+1)/panels)
		var drop := float(panel%2)*1.04
		g.rod("chase_steel",left+Vector3.DOWN*(.29+drop),right+Vector3.DOWN*(1.33-drop),.21)

static func shaft_setback(along: float, bank: float) -> float:
	var district := floori(along/CITY_ROUTE.SECTOR_LENGTH)
	var local := (along-district*CITY_ROUTE.SECTOR_LENGTH)/BAY_LENGTH
	var bay := mini(floori(local),BAYS_PER_SECTION-1)
	var index := posmod(district,SHAFT_PLANS.size())
	var plan: Vector3 = SHAFT_PLANS[index]
	var profile: Array = SHAFT_PROFILES[int(plan.x)]
	var side := int(bank>0.0)
	var opening := plan[side+1]
	var entry: float = SHAFT_JOINTS[index][side]
	var exit: float = SHAFT_JOINTS[(index+1)%SHAFT_JOINTS.size()][side]
	var from := maxf(profile[bay]*opening,lerpf(entry,exit,float(bay)/BAYS_PER_SECTION))
	var to := maxf(profile[bay+1]*opening,lerpf(entry,exit,float(bay+1)/BAYS_PER_SECTION))
	return lerpf(from,to,local-bay)

static func shaft_point(along: float, bank: float, offset: float) -> Vector3:
	return bank_point(along,bank,offset+shaft_setback(along,bank))

static func bank_point(along: float, side: float, offset: float) -> Vector3:
	return Vector3(bank_axis(along)+side*offset,FLOOR_Y,-along)

static func bank_axis(along: float) -> float:
	var from := floorf(along/BAY_LENGTH)*BAY_LENGTH
	return lerpf(CITY_ROUTE.market_axis(from,true),CITY_ROUTE.market_axis(from+BAY_LENGTH,true),
		(along-from)/BAY_LENGTH)

static func _bank_stall_light(g: SET, frame: Transform3D, width: float, kind: int, seed: int) -> void:
	var height := 2.36+.23*fposmod(float(seed)*.381,1.0)
	var at := Vector3(-width*.22,height-.17,-.38)
	if kind in [1,3]:
		at = Vector3(.27,height-.56,-.37 if kind==1 else .18)
		var brace := Vector3(at.x,at.y+.37,-.51 if kind==1 else -.17)
		g.rod("plant_sill",frame*at,frame*brace,.067)
		_box(g,frame,"chase_steel",at+Vector3.UP*.065,Vector3(.61,.156,.22))
		_box(g,frame,"service_lens",at-Vector3.UP*.032,Vector3(.46,.056,.13))
	var tint := Color("ffc28b") if kind in [0,1,4] else Color("b4daf0")
	var target := frame*Vector3(.41,.71,.05)
	var lamp := LIGHTING._wash(g.root,"StallCounterLight",frame*(at-Vector3.UP*.081),target,tint,8.4 if kind==3 else 9.8,5.2,64.0,.72)
	STREET_BOUNCE.mark(lamp,target,Vector2(4.15,2.8),.34)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 81.0
	lamp.distance_fade_length = 37.0

func _bank_stall_pair(g: SET, frame: Transform3D, available_depth: float, bay_margin: float,
		seed: int, bank: int) -> void:
	var depth := minf(1.69,available_depth-.23)
	var half_bay := bay_margin-.26-absf(frame.basis.z.z)*(depth+.25)
	var width := minf(3.04,half_bay/maxf(.01,absf(frame.basis.x.z))-.51)
	for counter in 2:
		var x := (float(counter)-.50)*(width+.72)
		var stand := frame.translated_local(Vector3(x,0.0,.08 if counter==0 else -.09))
		var kind := posmod(seed+bank+counter*2,5)
		stall(g,stand,Vector2(width,depth),kind,seed*2+counter)
		if counter==0:
			_bank_stall_light(g,stand,width,kind,seed*2)

func _bank_market(g: SET, frame: Transform3D, section: int, bay: int, bank: float, deck_width: float) -> void:
	var seed := section*8+bay+int(bank>0.0)*17
	var worn := _show_wear(seed)
	var use := posmod(section+bay+int(bank>0.0),3)
	var depth := minf(2.49,deck_width-1.77)
	var eave := Vector2(-depth-.087,.34)
	var start := float(section)*CITY_ROUTE.SECTOR_LENGTH+float(bay)*BAY_LENGTH
	var back := (frame*Vector3(0,0,eave.x)).z
	var face := (frame*Vector3(0,0,eave.y)).z
	var room := minf(-start-maxf(back,face),minf(back,face)+start+BAY_LENGTH)-.21
	# The skewed roof and its plinths stay within the same bay on the sharper bank bends.
	var width := minf(6.85+float(seed%4)*.29,room/(absf(frame.basis.x.z)*.55))
	var counters := 3 if section==4 and bay in THREE_COUNTER_CANOPIES[int(bank>0.0)] else 2
	var pitch := (width-.54)/float(counters)
	var facet := float(seed%3)*.16
	var center_join := facet-.24
	var header_height := 2.84+float(seed%2)*.10
	var ridge := lerpf(eave.x,eave.y,.58)
	# Each profile carries the back and front coordinates, followed by their rise over the header.
	var first_roof: Vector4 = [Vector4(eave.x,ridge,0,.68),Vector4(eave.x,eave.y,.70,.057),
		Vector4(eave.x,eave.y,.27,-.04)][use]
	var second_roof: Vector4 = [Vector4(ridge,eave.y,.68,.06),Vector4(eave.x,eave.y,.22,-.055),
		Vector4(eave.x+.37,eave.y-.095,.57,.042)][use]
	var trim: String = MARKET_TRIM[use]
	_box(g,frame,"arcade_paving",Vector3(0,.025,(eave.x+eave.y)*.50),Vector3(width+.24,.07,eave.y-eave.x))
	for shop in counters:
		var shift := (float(shop)-float(counters-1)*.50)*(pitch+.26)+center_join*.27
		var front := -.116 if shop==0 else .028
		var counter := frame.translated_local(Vector3(shift,.068,front))
		var kind: int = MARKET_SHOPS[use][shop] if shop<2 else (use+2)%5
		stall(g,counter,Vector2(pitch-.18,minf(depth-.28,1.92)),kind,seed*7+shop,true)
	for flank in 2:
		var x := (float(flank)*2.0-1.0)*(width*.50-.13)
		for end in 2:
			var z := eave.x+.48 if end==0 else .095
			var first := end==0 if use==0 else flank==0
			var profile := first_roof if first else second_roof
			var height := header_height+lerpf(profile.z,profile.w,inverse_lerp(profile.x,profile.y,z))
			_box(g,frame,"plant_cast",Vector3(x,.08,z),Vector3(.39,.20,.38))
			_box(g,frame,"signal_steel",Vector3(x,height*.50,z),Vector3(.16,height,.16))
			g.rod("chase_steel",frame*Vector3(x,header_height-.61,z),
				frame*Vector3(x-signf(x)*.61,header_height-.096,z),.087)
	_box(g,frame,"chase_steel",Vector3(0,header_height-.067,.106),Vector3(width,.29,.20))
	_box(g,frame,"tower_bronze",Vector3(0,header_height-.018,eave.x+.48),Vector3(width,.245,.20))
	match use:
		0:
			_bank_roof(g,frame,_worn("tin_red_roof",worn),0,width+.23,first_roof,header_height)
			_bank_roof(g,frame,"roof_zinc",0,width+.22,second_roof,header_height)
			_box(g,frame,"roof_flashing",Vector3(0,header_height+.709,ridge),Vector3(width+.32,.09,.19))
			for socket: float in [-.351,.295]:
				var at := Vector3(width*socket,header_height-.107,.216)
				g.rod("plant_sill",frame*at,frame*(at-Vector3.UP*.27),.049)
				g.globe("paper_lantern",frame*(at-Vector3.UP*.344),Vector3(.26,.375,.26))
		1:
			var crest := eave.x+1.03
			_bank_roof(g,frame,_worn("tin_gray_roof",worn),-width*.218,width*.565,first_roof,header_height)
			_bank_roof(g,frame,"roof_roll",width*.286,width*.426,second_roof,header_height)
			_box(g,frame,"plant_sill",Vector3(width*.061,header_height+.234,eave.x+.29),Vector3(.185,.51,.24))
			_box(g,frame,"plant_oxide",Vector3(-width*.28,header_height+.468,crest),Vector3(1.06,.46,.92))
			for louver in 4:
				_box(g,frame,"chase_steel",Vector3(-width*.28,header_height+.31+float(louver)*.091,crest+.49),
					Vector3(.86,.034,.065))
		_:
			_bank_roof(g,frame,_worn("canvas_wheat",worn),-width*.246,width*.513,first_roof,header_height)
			var cloth := _worn("canvas_russet" if seed%2==0 else "canvas_blue",worn or seed%3==0)
			_bank_roof(g,frame,cloth,width*.274,width*.53,
				second_roof,header_height)
			for end: float in [-1.0,1.0]:
				var hem := Vector3(end*width*.49,header_height-.061,eave.y-.085)
				g.rod("plant_sill",frame*hem,frame*Vector3(hem.x,header_height+.08,eave.x+.185),.052)
	var nameplate := Vector3(-width*.073,header_height-.26,.284)
	_box(g,frame,"signal_steel",nameplate,Vector3(width*.514,.51,.15))
	_box(g,frame,trim,nameplate+Vector3.BACK*.087,Vector3(width*.481,.377,.040))
	TRADE_SIGNS.place(g,frame,nameplate+Vector3.BACK*.116,Vector2(width*.46,.35),TRADE_SIGNS.MARKET,seed+bay)
	var site := ("West" if bank<0.0 else "East")+str(bay)
	var source := Vector3(-width*.26,header_height-.211,-.29)
	g.rod("signal_steel",frame*(source+Vector3(0,.13,.395)),frame*(source+Vector3.UP*.112),.071)
	_box(g,frame,"plant_sill",source+Vector3.UP*.072,Vector3(1.19,.17,.30))
	_box(g,frame,"waymark" if use==1 else "service_lens",source,Vector3(1.07,.057,.22))
	var target := frame*Vector3(width*.17,.04,.94)
	var wash := LIGHTING._wash(g.root,"BankMarketWash"+site,frame*(source-Vector3.UP*.09),target,MARKET_INK[use],17.8,9.65,60.0,.90)
	STREET_BOUNCE.mark(wash,target,Vector2(6.6,3.3),.53)
	wash.distance_fade_enabled = true
	wash.distance_fade_begin = 98.0
	wash.distance_fade_length = 34.0

static func _bank_roof(g: SET, frame: Transform3D, finish: String, x: float, width: float,
		profile: Vector4, header: float) -> void:
	var run := profile.y-profile.x
	var rise := profile.w-profile.z
	var roof := frame.translated_local(Vector3(x,header+(profile.z+profile.w)*.50,(profile.x+profile.y)*.50))
	roof.basis *= Basis(Vector3.RIGHT,-atan2(rise,run))
	_box(g,roof,finish,Vector3.ZERO,Vector3(width,.128,Vector2(run,rise).length()))

static func _bank_lantern_wire(g: SET, from: float, to: float, side: float, seed: int) -> void:
	var a := shaft_point(from,side,SHAFT_HALF_WIDTH+.36)
	var b := shaft_point(to,side,SHAFT_HALF_WIDTH+.45)
	for stand: Vector3 in [a,b]:
		g.box("plant_sill",stand+Vector3.UP*.13,Vector3(.23,.27,.26))
		g.rod("tower_bronze",stand,stand+Vector3.UP*3.52,.104)
	var previous := a+Vector3.UP*3.52
	for i in range(1,9):
		var t := float(i)*.125
		var at := a.lerp(b,t)+Vector3.UP*(3.52-.57*sin(t*PI))
		g.rod("black",previous,at,.029)
		if i%2==1:
			g.drum("plant_oxide",at-Vector3.UP*.086,Vector3(.145,.13,.146))
			g.globe("service_lens" if i!=3 or seed%3!=0 else "waymark",at-Vector3.UP*.182,Vector3(.123,.161,.13))
		previous = at
	var light := g.lamp(a.lerp(b,.50)+Vector3(side*.27,2.85,.12),Color("ffc28f"),5.1,7.0)
	light.light_volumetric_fog_energy = .89
	light.distance_fade_enabled = true
	light.distance_fade_begin = 87.0
	light.distance_fade_length = 39.0

func stall(g: SET, frame: Transform3D, size: Vector2, style: int, seed: int, under_canopy := false) -> void:
	var width := size.x
	var depth := size.y
	var worn := patrons!=null and frame.origin.y<FLOOR_Y+1.0 and _show_wear(seed)
	var cloth := _worn(CLOTH[posmod(seed+style,4)],worn)
	var tin := ["tin_teal","tin_red","tin_gray","tin_ochre"][posmod(seed+3,4)] as String
	var height := 2.36+.23*fposmod(float(seed)*.381,1.0)
	var counter_top := "plant_sill" if style in [0,4] else "darkwood"
	var body := "plant_oxide" if style==0 else ("tin_teal" if style==4 else "darkwood")
	_box(g,frame,"market_plinth",Vector3(0,.065,-depth*.48),Vector3(width+.20,.13,depth+.15))
	if style==1:
		_produce(g,frame,size,seed)
		if not under_canopy:
			var shade_width := minf(width-.25,depth+.34)
			_box(g,frame,"plant_sill",Vector3(.29,height*.5,-depth*.55),Vector3(.093,height,.093))
			g.piece(_parasol,cloth,frame*Vector3(.29,height-.24,-depth*.55),
				Vector3(shade_width,.82,shade_width),frame.basis.rotated(Vector3.UP,float(seed)*.68))
	elif style==3:
		_repair(g,frame,size,height,tin,worn)
		if not under_canopy and seed%3!=2:
			_trade_plate(g,frame,Vector3(0,2.02,.10),Vector2(minf(width*.62,1.85),.29),style,seed)
	else:
		_box(g,frame,body,Vector3(0,.56,-.10),Vector3(width-.60,1.0,.65))
		_box(g,frame,counter_top,Vector3(0,1.091,-.096),Vector3(width-.47,.117,.80))
		if style!=4:
			var skirt := width-(.80 if style==0 else 1.48)
			_box(g,frame,cloth,Vector3(0,.65,.246),Vector3(skirt,.58,.043))
		else:
			_box(g,frame,"chase_steel",Vector3(0,.34,.246),Vector3(width-.77,.19,.042))
		_box(g,frame,"chase_steel",Vector3(0,.06,-depth+.11),Vector3(width-.12,.14,.19))
		var back := Vector3(0,height*.38,-depth+.085)
		_box(g,frame,"old_mineralwall" if style==0 else _worn(tin,worn),back,Vector3(width-.15,height*.75,.125))
		if not under_canopy:
			for side: float in [-1.0,1.0]:
				var x := side*(width*.5-.13)
				_box(g,frame,"iron",Vector3(x,height*.50,.13),Vector3(.095,height,.095))
				_box(g,frame,"iron",Vector3(x,height*.50,-depth+.09),Vector3(.097,height,.112))
				_box(g,frame,"plant_sill",Vector3(x,height-.055,-depth*.43),Vector3(.096,.133,depth+.38))
			var roof_at := frame*Vector3(0,height,-depth*.44)
			g.piece(_tarp,cloth,roof_at,Vector3(width+.34,.94 if style!=4 else .53,depth+.41),frame.basis)
			_box(g,frame,cloth,Vector3(0,height-.11,.31),Vector3(width+.19,.226,.057))
			_box(g,frame,"service_lens",Vector3(-width*.22,height-.12,-.38),Vector3(.65,.046,.117))
			if seed%3!=2:
				_trade_plate(g,frame,Vector3(0,height-.19,.355),Vector2(minf(width*.68,2.28),.36),style,seed)
		match style:
			0: _food(g,frame,width)
			4: _fish_counter(g,frame,width,seed)
			_: _dry_goods(g,frame,width,seed)
		if worn and seed%3!=1:
			var kickplate := Vector3(width*(.17 if seed%2==0 else -.19),.513,.278)
			_box(g,frame,"plant_oxide",kickplate,Vector3(width*.32,.267,.049))
			for edge: float in [-.142,.142]:
				_box(g,frame,"plant_sill",kickplate+Vector3(width*edge,.083,.032),Vector3(.043,.051,.019))
	if patrons!=null and frame.origin.y<FLOOR_Y+1.0 and style!=3 and seed%3==1:
		var counter_space := maxf(.96,depth*.58) if style==1 else depth*.53
		var feet := Vector3(width*(.09 if seed%2==0 else -.13),.139,-counter_space)
		patrons.idle(g.root,frame*feet,seed+1283,frame.basis.z)
	var crate := Vector3(width*.39,.28,-depth*.65)
	_box(g,frame,"market_crate",crate,Vector3(.51,.47,.61))
	if worn and style!=3 and seed%4==1:
		var returns := frame.translated_local(crate+Vector3(-.11,.369,-.064))
		returns.basis = returns.basis*Basis(Vector3.UP,.143)
		_box(g,returns,"plant_oxide",Vector3.ZERO,Vector3(.42,.24,.48))
		_box(g,returns,"chase_steel",Vector3(0,.13,0),Vector3(.44,.048,.50))

static func _show_wear(seed: int) -> bool:
	return seed%5 in [0,1,3]

static func _worn(finish: String, worn: bool) -> String:
	return finish+"_worn" if worn else finish

static func _floor_fittings(g: SET, from: Vector3, to: Vector3, inward: Vector3, kind: int) -> void:
	var reach := from.lerp(to,.35 if kind==0 else .73)-inward*.57
	var frame := Transform3D(Basis.looking_at(inward,Vector3.UP,true),reach)
	if kind==1:
		_box(g,frame,"roof_flashing",Vector3(0,.013,0),Vector3(1.18,.025,.59))
		_box(g,frame,"plant_sill",Vector3(0,.029,0),Vector3(.96,.017,.42))
		for side: float in [-1.0,1.0]:
			_box(g,frame,"signal_steel",Vector3(side*.34,.041,0),Vector3(.10,.014,.065))
	else:
		_box(g,frame,"signal_steel",Vector3(0,.011,0),Vector3(1.36,.022,.31))
		for bar in 8:
			var x := (float(bar)-3.5)*.156
			_box(g,frame,"plant_oxide",Vector3(x,.028,0),Vector3(.081,.019,.28))

func _produce(g: SET, frame: Transform3D, size: Vector2, seed: int) -> void:
	var width := size.x
	_box(g,frame,"chase_steel",Vector3(0,.40,-.30),Vector3(width-.32,.78,.81))
	_box(g,frame,"darkwood",Vector3(0,.84,-.28),Vector3(width-.20,.097,.93))
	var bins := clampi(floori(width/.79),3,6)
	var step := (width-.40)/float(bins)
	for i in bins:
		var x := (float(i)+.5-float(bins)*.5)*step
		_box(g,frame,"market_crate",Vector3(x,.97,-.29),Vector3(step-.081,.19,.76))
		var crop := ["market_squash","market_greens","market_apples"][posmod(seed+i,3)] as String
		for group in 3:
			var row := float(group)-1.0
			_box(g,frame,crop,Vector3(x+row*step*.237,1.093+.024*cos(x+row),-.29+row*.098),
				Vector3(step*.166,.14,.37))
	_box(g,frame,"market_crate",Vector3(-width*.36,.25,-size.y*.66),Vector3(.68,.50,.75))
	if width>=3.17 and seed%2==1:
		_trade_plate(g,frame,Vector3(0,.57,.118),Vector2(minf(width*.59,1.51),.31),1,seed)

func _repair(g: SET, frame: Transform3D, size: Vector2, height: float, tint: String, worn: bool) -> void:
	_box(g,frame,_worn(tint,worn),Vector3(0,height*.48,-size.y*.5),Vector3(size.x,height*.96,size.y-.15))
	_box(g,frame,"black",Vector3(0,1.30,-.036),Vector3(size.x*.78,1.44,.145))
	g.piece(g.pane_mesh,"plant_glass",frame*Vector3(-size.x*.1,1.45,.06),
		Vector3(size.x*.50,.85,1),frame.basis)
	for slat in 4:
		_box(g,frame,"plant_sill",Vector3(size.x*.25,1.07+float(slat)*.216,.068),Vector3(size.x*.249,.068,.111))
	_box(g,frame,"plant_sill",Vector3(-size.x*.1,.835,.17),Vector3(size.x*.54,.072,.31))
	var turn := frame.basis*Basis(Vector3.RIGHT,.13)
	g.piece(g.box_mesh,"chase_steel",frame*Vector3(0,height-.041,-size.y*.49),Vector3(size.x+.23,.15,size.y+.24),turn)
	g.piece(_tin,_worn(tint+"_roof",worn),frame*Vector3(0,height+.044,-size.y*.49),Vector3(size.x+.29,.236,size.y+.32),turn)
	_box(g,frame,"plant_sill",Vector3(size.x*.22,height+.292,-size.y*.63),Vector3(.76,.43,.58))
	_box(g,frame,"black",Vector3(size.x*.22,height+.524,-size.y*.63),Vector3(.61,.037,.43))

func _food(g: SET, frame: Transform3D, width: float) -> void:
	var griddle := frame*Vector3(-width*.22,1.22,-.22)
	g.box("chase_steel",griddle,Vector3(.63,.14,.45),frame.basis.get_euler().y)
	for i in 3:
		var cup := frame*Vector3(width*.12+float(i)*.209,1.208,-.118)
		g.drum("zinc" if i==0 else "cream",cup,Vector3(.151,.17,.151))
	g.drum("iron",griddle+Vector3.UP*.19,Vector3(.295,.21,.295))

func _dry_goods(g: SET, frame: Transform3D, width: float, seed: int) -> void:
	for i in 4:
		var x := (float(i)-1.5)*width*.165
		var color := CLOTH[posmod(seed+i,4)] as String
		_box(g,frame,color,Vector3(x,1.20,-.02),Vector3(width*.13,.127,.36))
		_box(g,frame,"market_crate",Vector3(x,.44,-.79),Vector3(.46,.38,.51))
	var scale := frame*Vector3(width*.27,1.212,-.354)
	g.drum("plant_oxide",scale,Vector3(.224,.20,.224))
	g.drum("plant_sill",scale+Vector3.UP*.142,Vector3(.294,.063,.294))

func _fish_counter(g: SET, frame: Transform3D, width: float, seed: int) -> void:
	var tray_width := minf(width*.25,.66)
	for i in 3:
		var x := (float(i)-1.0)*minf(width*.27,.79)
		var tray := Vector3(x,1.191,-.12+.022*float(i%2))
		_box(g,frame,"zinc",tray,Vector3(tray_width,.084,.42))
		_box(g,frame,"plant_sill",tray+Vector3(0,.052,.184),Vector3(tray_width,.085,.052))
		for j in 3:
			var at := tray+Vector3((float(j)-1.0)*tray_width*.27,.063,-.048)
			var finish := "zinc" if (seed+i+j)%3!=0 else "plant_oxide"
			g.piece(g.globe_mesh,finish,frame*at,Vector3(tray_width*.19,.074,.28),frame.basis)

func _light_court(g: SET, frame: Transform3D, zone: int, seed: int) -> void:
	var a := frame*Vector3(-4.55,5.09,1.27)
	var b := frame*Vector3(4.55,4.92,.42)
	g.rod("plant_oxide",a,a-Vector3.UP*5.13,.138)
	g.rod("plant_oxide",b,b-Vector3.UP*4.96,.138)
	var last := a
	for i in range(1,9):
		var weight := float(i)/8.0
		var cord := a.lerp(b,weight)-Vector3.UP*(sin(weight*PI)*.52)
		g.rod("black",last,cord,.035)
		if i%2==1:
			g.drum("black",cord-Vector3.UP*.065,Vector3(.21,.13,.21))
			g.globe("service_lens",cord-Vector3.UP*.171,Vector3(.155,.178,.158))
		last=cord
	for side: float in [-1.0,1.0]:
		var post := a if side<0.0 else b
		var head := post+frame.basis.x*(-side*1.09)-Vector3.UP*.55
		g.rod("chase_steel",post-Vector3.UP*.55,head,.10)
		g.box("chase_steel",head,Vector3(.45,.21,.62))
		g.box("service_lens",head-Vector3.UP*.115,Vector3(.34,.05,.49))
		var tint := Color("ffbd84") if zone==1 or side<0.0 else Color("c6dbcf")
		LIGHTING._wash(g.root,"MarketCanopyLight",head-Vector3.UP*.17,frame*Vector3(side*2.72,2.36,-.70),
			tint,10.2,9.2,57.5,.40)
	if seed%7 in [0,1]:
		var sign_frame := frame.translated_local(Vector3(-.19,3.39,.68))
		for x: float in [-.82,.82]:
			g.rod("iron",sign_frame*Vector3(x,.22,0),sign_frame*Vector3(x,1.16,0),.042)
		_sign(g,sign_frame,3.19,seed)

func _shade_passage(g: SET, frame: Transform3D, zone: int, seed: int) -> void:
	var depth := 3.34+2.0*fposmod(float(seed)*.81,1.0)
	var width := 4.48+.60*fposmod(float(seed)*.45,1.0)
	var height := 3.46
	var cloth := CLOTH[posmod(seed+zone,4)] as String
	var back := -.68
	for side: float in [-1.0,1.0]:
		var x := side*(width*.5-.15)
		for end: float in [-1.0,1.0]:
			var z := back+end*(depth*.5-.16)
			_box(g,frame,"plant_sill",Vector3(x,height*.5,z),Vector3(.103,height,.10))
		_box(g,frame,"plant_sill",Vector3(x,height-.057,back),Vector3(.09,.134,depth+.033))
	_box(g,frame,"chase_steel",Vector3(0,height-.06,back+depth*.5-.17),Vector3(width,.13,.118))
	g.piece(_tarp,cloth,frame*Vector3(0,height,back),Vector3(width,1.13,depth),frame.basis)
	_box(g,frame,cloth,Vector3(0,height-.125,back+depth*.5-.023),Vector3(width-.02,.263,.06))
	if posmod(seed,4)==0:
		_sign(g,frame.translated_local(Vector3(0,height-.49,back+depth*.5-.12)),2.18,seed)
		_box(g,frame,"plant_sill",Vector3(0,height-.21,back+depth*.5-.12),Vector3(1.9,.15,.075))

func _passersby(g: SET, at: Vector3, seed: int) -> void:
	if patrons!=null:
		patrons.idle(g.root,at,seed)
		return
	var figure := Sprite3D.new()
	figure.name = "MarketPatron"
	figure.texture = WORKERS
	figure.region_enabled = true
	figure.region_rect = Rect2(0,48*posmod(seed,3),48,48)
	figure.pixel_size = .034
	figure.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	figure.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	figure.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	figure.shaded = true
	figure.modulate = Color("c0a99b") if seed%2==0 else Color("a9bcc0")
	figure.flip_h = seed%3!=0
	figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	figure.position = at+Vector3.UP*.78
	g.root.add_child(figure)

static func _sign(g: SET, mount: Transform3D, width: float, seed: int) -> void:
	_box(g,mount,"plant_sill",Vector3.ZERO,Vector3(width,.53,.153))
	_box(g,mount,"tin_red" if seed%2==0 else "plant_oxide",Vector3(0,0,.089),Vector3(width-.097,.423,.044))
	_box(g,mount,"neon_amber" if seed%2==0 else "neon_jade",Vector3(0,-.174,.123),Vector3(width-.23,.027,.026))
	TRADE_SIGNS.place(g,mount,Vector3(0,.015,.120),Vector2(width-.14,.37),TRADE_SIGNS.MARKET,seed)

static func _trade_plate(g: SET, frame: Transform3D, at: Vector3, size: Vector2, style: int, seed: int) -> void:
	var finish := "tin_red" if style==0 else "plant_oxide"
	_box(g,frame,finish,at,Vector3(size.x,size.y,.060))
	TRADE_SIGNS.place(g,frame,at+Vector3.BACK*.035,size-Vector2(.074,.039),STALL_TRADES[style],seed)

static func _box(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)

static func _canvas_roof(material: Material) -> ArrayMesh:
	var mesh := SET.BUILDER.MeshBuilder.new()
	for x in 4:
		for row in 3:
			var a := _canvas_point(x,row)
			var b := _canvas_point(x+1,row)
			var c := _canvas_point(x+1,row+1)
			var d := _canvas_point(x,row+1)
			mesh.quad(material,a,b,c,d,(c-a).cross(b-a),
				Vector2(a.x,a.z)+Vector2(.5,.5),Vector2(b.x,b.z)+Vector2(.5,.5),
				Vector2(c.x,c.z)+Vector2(.5,.5),Vector2(d.x,d.z)+Vector2(.5,.5))
	return mesh.bake()

static func _canvas_point(column: int, row: int) -> Vector3:
	var x := float(column)*.25-.5
	var z := [ -.5,-.08,.29,.50][row] as float
	var rise := [ .078,.346,.234,-.025][row] as float
	return Vector3(x,rise+(.032 if column%2==0 else -.012),z)

static func _parasol_roof(material: Material) -> ArrayMesh:
	var mesh := SET.BUILDER.MeshBuilder.new()
	var peak := Vector3(0,.48,0)
	for i in 8:
		var a := Vector3(cos(float(i)*TAU/8.0)*.50,0,sin(float(i)*TAU/8.0)*.50)
		var b := Vector3(cos(float(i+1)*TAU/8.0)*.50,0,sin(float(i+1)*TAU/8.0)*.50)
		mesh._tri(material,peak,a,b,(b-peak).cross(a-peak),Vector2(.5,.5),
			Vector2(a.x,a.z)+Vector2(.5,.5),Vector2(b.x,b.z)+Vector2(.5,.5))
	return mesh.bake()
