extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const HIGHRISES := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const MARKET := preload("res://scripts/levels/chapter_01/air_chase/chase_market.gd")
const STAIRS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_stairs.gd")
const SHOPS := preload("res://scripts/levels/chapter_01/air_chase/chase_shopfronts.gd")
const RETAIL_COURTS := preload("res://scripts/levels/chapter_01/air_chase/chase_retail_courts.gd")
const COMMERCIAL_ROOMS := preload("res://scripts/levels/chapter_01/air_chase/chase_commercial_rooms.gd")
const DISTRICT_LIGHTING := preload("res://scripts/levels/chapter_01/air_chase/chase_district_lighting.gd")
const TERRACE_TRADE := preload("res://scripts/levels/chapter_01/air_chase/chase_terrace_trade.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")
const FASCIA := preload("res://scripts/levels/chapter_01/air_chase/chase_promenade_fascia.gd")
const STREET_BOUNCE := preload("res://scripts/levels/chapter_01/air_chase/chase_street_bounce.gd")
const TREES := preload("res://scripts/levels/chapter_01/air_chase/chase_street_trees.gd")
const END_MARGIN := 1.35
const BOARDING_HALF_WIDTH := 1.30
const DISTRICT_SHOPS := [
	[SHOPS.COOKSHOP,SHOPS.PROVISIONS,SHOPS.COOKSHOP,SHOPS.TEAHOUSE],
	[SHOPS.REPAIR,SHOPS.DISPATCH,SHOPS.REPAIR,SHOPS.COOKSHOP],
	[SHOPS.DISPATCH,SHOPS.PROVISIONS,SHOPS.TEAHOUSE,SHOPS.COOKSHOP],
	[SHOPS.TEAHOUSE,SHOPS.TEAHOUSE,SHOPS.COOKSHOP,SHOPS.PROVISIONS],
]
enum { AMBER, CORAL, BLUE, PLUM }
enum { FOOD_HALL, TRANSIT_HALL, HARDWARE_HALL, CINEMA_HALL }

const STREET_INKS := [Color("ffb576"),Color("ff805d"),Color("76c6e6"),Color("cf93ca")]
const STREET_LENSES := ["service_lens","ad_coral","ad_aqua","ad_orchid"]
const DISTRICT_LIGHTS := [
	Vector2i(AMBER,CORAL),Vector2i(BLUE,AMBER),Vector2i(CORAL,AMBER),Vector2i(AMBER,BLUE),
	Vector2i(PLUM,AMBER),Vector2i(CORAL,AMBER),Vector2i(AMBER,BLUE),Vector2i(AMBER,CORAL),
	Vector2i(BLUE,AMBER),Vector2i(AMBER,PLUM),Vector2i(AMBER,CORAL),Vector2i(CORAL,BLUE),
	Vector2i(PLUM,AMBER),Vector2i(AMBER,CORAL),
]
const TEA_PLANTS := ["canyon_copper_leaf","canyon_straw_leaf"]
const PUBLIC_BAYS := {0:-1.0,1:1.0,2:-1.0,3:1.0,5:-1.0,6:1.0,8:1.0,10:-1.0,11:1.0,13:-1.0}
# Overhang beyond the promenade, and half-width as a fraction of the frontage.
const TERRACE_EXTENSIONS := {
	0:Vector2(3.80,.213), 2:Vector2(3.68,.205), 5:Vector2(4.05,.220),
	8:Vector2(3.72,.223), 11:Vector2(3.58,.205), 13:Vector2(3.87,.220),
}
const HALL_NAMES := ["潮間食堂","北港換乘所","海層配件","長夜小劇場"]
const HALL_SKINS := ["tin_red","plant_enamel","tin_gray","tower_bronze"]
const HALL_LIGHTS := [Color("ffac73"),Color("9bc9e2"),Color("f2c68e"),Color("ef98a6")]
const TERRACE_CROWNS := {
	1:Vector3(2.85,6.32,1.45), 6:Vector3(2.32,7.05,1.40),
	8:Vector3(3.65,8.05,2.01), 13:Vector3(3.75,8.47,2.08),
}

class Walkway:
	var lot: HIGHRISES.Parcel
	var wall: Transform3D
	var width: float
	var edge: float
	var clearance: float
	var public_bay := Vector2.INF
	var stair_opening := Vector2.INF
	var boarding_bay := Vector2.INF
	var patron_obstacles: Array[Vector2] = []

	func local_x(along: float) -> float:
		return -lot.bank*(along-lot.along())

	func end_point(at_start: bool) -> Vector3:
		var along := lot.start+END_MARGIN if at_start else lot.end-END_MARGIN
		return wall*Vector3(local_x(along),.012,edge-.78)

	func landing(along: float) -> Vector3:
		var x := clampf(local_x(along),-width*.5+2.3,width*.5-2.3)
		return wall*Vector3(x,.012,edge-.26)

static func walkway(lot: HIGHRISES.Parcel, section := HIGHRISES.STREET_ARCADE) -> Walkway:
	var walk := Walkway.new()
	walk.lot = lot
	walk.wall = lot.frontage_frame(section.x,lot.along())
	walk.width = lot.frontage()-END_MARGIN*2.0
	walk.edge = 1.74+float(lot.type%3)*.27 if section==HIGHRISES.STREET_ARCADE else .68
	walk.clearance = section.y-section.x
	return walk

static func upper_edge(lot: HIGHRISES.Parcel, sector: int) -> float:
	return 1.27+float((sector+int(lot.bank>0.0))%3)*.152 if lot.late_gallery else .68

static func add_finishes(g: SET) -> void:
	FASCIA.add_finishes(g)
	TREES.add_finishes(g)
	SHOPS.add_finishes(g)
	var paper_lantern := StandardMaterial3D.new()
	paper_lantern.albedo_color = Color("b04932")
	paper_lantern.roughness = .81
	paper_lantern.emission_enabled = true
	paper_lantern.emission = Color("ff6238")
	paper_lantern.emission_energy_multiplier = .78
	g.surfaces.paper_lantern = paper_lantern
	for i in TEA_PLANTS.size():
		var material := StandardMaterial3D.new()
		material.albedo_color = [Color("87583e"),Color("ad8254")][i]
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.roughness = .96
		material.metallic_specular = .09
		material.backlight_enabled = true
		material.backlight = Color("422924")
		g.surfaces[TEA_PLANTS[i]] = material

static func build(g: SET, market: MARKET, walk: Walkway, sector: int, slot: int,
		arcade_levels: Array[Vector2], bridge_entry: Vector3, gallery_below: bool, boarding_bay := Vector2.INF) -> void:
	var lot := walk.lot
	var seed := sector*3+slot*5+(1 if lot.bank>0.0 else 0)
	var use_bay: bool = slot==1 and PUBLIC_BAYS.get(sector,0.0)==lot.bank
	if use_bay:
		var extension: Vector2 = TERRACE_EXTENSIONS.get(sector,Vector2(0,.183))
		var center := walk.width*(.127 if sector%2==0 else -.119)
		var half := minf(6.05 if extension.x>0.0 else 5.45,walk.width*extension.y)
		walk.public_bay = Vector2(center-half,center+half)
	var stair_plan: Vector4 = STAIRS.PLANS.get(sector,Vector4.ZERO)
	if slot==0 and stair_plan.x==lot.bank and arcade_levels.has(HIGHRISES.UPPER_ARCADE) and bridge_entry==Vector3.INF:
		walk.stair_opening = STAIRS.opening(walk.width,stair_plan)
	var district := DISTRICT_LIGHTING.look(sector)
	_promenade(g,walk,bridge_entry,seed,district if slot==1 or sector%3==0 else {},sector)
	_storefronts(g,market,walk,seed,sector,bridge_entry)
	if use_bay:
		_public_terrace(g,market,walk,sector,seed,gallery_below)
	var lower := walk
	for level in arcade_levels.slice(1):
		var upper := walkway(lot,level)
		if level==HIGHRISES.UPPER_ARCADE:
			upper.boarding_bay = boarding_bay
		var evening: bool = level==HIGHRISES.UPPER_ARCADE and lot.late_gallery
		if level==HIGHRISES.UPPER_ARCADE:
			upper.edge = upper_edge(lot,sector)
		if level==HIGHRISES.UPPER_ARCADE and walk.stair_opening!=Vector2.INF:
			upper.stair_opening = walk.stair_opening
			STAIRS.build(g,walk.wall,walk.width,walk.edge,upper.edge,stair_plan,market.patrons,seed+1863)
		if lower!=walk or lot.retail_court==Vector2.ZERO:
			_service_course(g,lower,level.x-lower.wall.origin.y-lower.clearance,seed)
		if level==lot.commercial_band:
			COMMERCIAL_ROOMS.build(g,market,lot,sector)
			continue
		var upper_light: Dictionary = {}
		if evening:
			upper_light = district.duplicate()
			upper_light["street_gain"] = float(district["street_gain"])*.52
		elif level==HIGHRISES.UPPER_ARCADE and sector in [0,3,6,9,12]:
			upper_light = district
		_promenade(g,upper,Vector3.INF,seed+1,upper_light,sector)
		if level==HIGHRISES.RETAIL_HALL:
			_retail_hall(g,market,upper,seed,sector)
		else:
			_storefronts(g,market,upper,seed+97,sector,Vector3.INF,evening)
			_promenade_patrons(g,market,upper,Vector3.INF,sector,seed+117)
		lower = upper
	if (sector+slot+int(lot.bank>0.0))%3!=1:
		_street_lanterns(g,walk,sector,seed,bridge_entry)
	if not use_bay and (sector+slot+int(lot.bank>0.0))%2==0:
		var side := -lot.bank if seed%2==0 else lot.bank
		var root := Vector3(walk.width*.423*side,.018,walk.edge-.64)
		if bridge_entry!=Vector3.INF and absf((walk.wall.affine_inverse()*bridge_entry).x-root.x)<2.7:
			root.x *= -1.0
		_planter(g,walk.wall,root,seed)
		walk.patron_obstacles.append(Vector2(root.x-.98,root.x+.98))
	_promenade_patrons(g,market,walk,bridge_entry,sector,seed)

static func _promenade_patrons(g: SET, market: MARKET, walk: Walkway, bridge_entry: Vector3,
		sector: int, seed: int) -> void:
	if market.patrons==null:
		return
	var kind: int = DISTRICT_LIGHTING.SECTORS[sector]
	var limit := walk.width*.337
	var barriers := walk.patron_obstacles.duplicate()
	var gap := walk.stair_opening
	if bridge_entry!=Vector3.INF:
		var entry := (walk.wall.affine_inverse()*bridge_entry).x
		gap = Vector2(entry-1.87,entry+1.87)
	if gap!=Vector2.INF:
		barriers.append(gap+Vector2(-.64,.64))
	elif kind in [DISTRICT_LIGHTING.MARKET,DISTRICT_LIGHTING.EXCHANGE] and walk.width>21.2:
		barriers.append(Vector2(-1.12,1.12))
	barriers.append(Vector2(limit,limit))
	barriers.sort_custom(func(a: Vector2,b: Vector2) -> bool: return a.x<b.x)
	var start := -limit
	for barrier: Vector2 in barriers:
		var end := minf(limit,barrier.x)
		var from_x := start
		start = maxf(start,barrier.y)
		if end-from_x<3.22:
			continue
		var aisle := walk.edge-(.83 if walk.edge>1.0 else .47)
		var from := walk.wall*Vector3(from_x,.029,aisle)
		var to := walk.wall*Vector3(end,.029,aisle)
		var route_seed := seed+roundi(end*6.0)+481
		market.patrons.walk(g.root,from,to,route_seed,.78+float(posmod(seed,6))*.073,market.patrons.visitor_outfit(route_seed))

static func _service_course(g: SET, walk: Walkway, gap: float, seed: int) -> void:
	var h := walk.clearance
	var frame := walk.wall
	var span := walk.width
	var feed := h+.46
	var end := span*.452
	var left := Vector3(-end,feed,.41)
	var right := Vector3(end,feed,.41)
	g.rod("plant_oxide",frame*left,frame*right,.219)
	g.rod("tower_bronze",frame*(left+Vector3(.31,-.37,-.14)),frame*(right+Vector3(-.21,-.37,-.14)),.14)
	var vent_side := -1.0 if seed%2==0 else 1.0
	for side: float in [-1.0,1.0]:
		var x := side*end
		var lift := gap*.66 if side==vent_side else gap*.36
		_bent_pipe(g,frame,PackedVector3Array([
			Vector3(side*(end-1.0),feed,.41),Vector3(x,feed,.41),
			Vector3(x,feed+lift,.41),Vector3(x,feed+lift,-.26),
		]),"plant_oxide",.219)
		var at := Vector3(x-side*.96, h+.38+lift*.46,.46)
		var width := 1.76 if side==vent_side else 1.17
		_box(g,frame,"tower_bronze",at,Vector3(width+.31,1.48,.45))
		_box(g,frame,"tin_gray" if side==vent_side else "plant_enamel",at+Vector3.BACK*.30,Vector3(width,1.33,.19))
		var face := at+Vector3.BACK*.40
		for i in range(5 if side==vent_side else 3):
			var strip := face+Vector3(0,-.47+i*.208,.054)
			_box(g,frame,"chase_steel",strip,Vector3(width*.84,.075,.13))
		_box(g,frame,"plant_sill",face+Vector3(0,.635,.103),Vector3(width+.17,.130,.48))
	for x: float in [-.39,-.16,.19,.38]:
		var clamp_at := Vector3(x*span,feed,.34)
		_box(g,frame,"plant_sill",clamp_at,Vector3(.21,.37,.66))

static func _street_lanterns(g: SET, walk: Walkway, sector: int, seed: int, bridge_entry: Vector3) -> void:
	var wall := walk.wall
	var pair: Vector2i = DISTRICT_LIGHTS[sector]
	var hue := pair.x if walk.lot.bank<0.0 else pair.y
	var color: Color = STREET_INKS[hue]
	var district := DISTRICT_LIGHTING.look(sector)
	var tint := color.lerp(district["street_tint"],.53)
	var gain: float = district["street_gain"]
	var fixture: String = STREET_LENSES[hue]
	var terrace := walk.public_bay!=Vector2.INF
	var spacing := walk.width*.276
	var shift := -1.34 if seed%2==0 else 1.27
	var bridge_x := INF if bridge_entry==Vector3.INF else (wall.affine_inverse()*bridge_entry).x
	for x: float in [shift-spacing,shift+spacing]:
		if absf(x-bridge_x)<2.27:
			x += signf(x)*2.98
		if x>walk.public_bay.x-.56 and x<walk.public_bay.y+.56:
			x = walk.public_bay.x-.82 if x<(walk.public_bay.x+walk.public_bay.y)*.5 else walk.public_bay.y+.82
		if x>walk.stair_opening.x-.58 and x<walk.stair_opening.y+.58:
			x = walk.stair_opening.x-.79 if x<(walk.stair_opening.x+walk.stair_opening.y)*.5 else walk.stair_opening.y+.79
		x = clampf(x,-walk.width*.50+.74,walk.width*.50-.74)
		var ledge := Vector3(x,.05,walk.edge-.20)
		var reach := .77 if seed%3==0 else .53
		var lamp := Vector3(x,2.86,walk.edge+reach-.22)
		_box(g,wall,"tower_bronze",ledge+Vector3(0,.116,0),Vector3(.35,.33,.39))
		g.rod("chase_steel",wall*(ledge+Vector3.UP*.18),wall*Vector3(x,3.03,ledge.z),.112)
		g.rod("chase_steel",wall*Vector3(x,3.03,ledge.z),wall*(lamp+Vector3.UP*.20),.128)
		_box(g,wall,"chase_steel",lamp+Vector3.UP*.126,Vector3(.59,.33,.43))
		_box(g,wall,"waymark" if hue==BLUE else "service_lens",lamp,Vector3(.45,.081,.31))
		var visor := lamp+Vector3(0,.14,-.257)
		_box(g,wall,"signal_steel",visor,Vector3(.46,.21,.22))
		_box(g,wall,fixture,visor+Vector3(0,.07,-.134),Vector3(.391,.109,.060))
		var wall_target := wall*Vector3(x-signf(x)*1.58,walk.clearance+(.96 if terrace else .26),-.15)
		var spill := LIGHTING._wash(g.root,"StreetFacadeLight",wall*(visor+Vector3(0,.083,-.188)),wall_target,
			tint,(32.4 if terrace else 20.2)*gain,18.2 if terrace else 14.8,
			49.0,(2.21 if terrace else 1.32)*gain)
		STREET_BOUNCE.mark(spill,wall_target,Vector2(11.9,6.5),(.81 if terrace else .63)*gain)
		spill.spot_attenuation = 1.36
		spill.distance_fade_enabled = true
		spill.distance_fade_begin = 92.0
		spill.distance_fade_length = 35.0
		var deck_target := wall*Vector3(x-signf(x)*.82,.034,walk.edge-.99)
		var pavement := LIGHTING._wash(g.root,"StreetPavementLight",wall*(lamp-Vector3.UP*.14),deck_target,
			tint.lerp(Color("ffe0af"),.27),11.9*gain,9.1,51.0,.52*gain)
		STREET_BOUNCE.mark(pavement,deck_target,Vector2(7.2,3.15),.36*gain)
		pavement.distance_fade_enabled = true
		pavement.distance_fade_begin = 61.0
		pavement.distance_fade_length = 36.0
	if terrace or seed%5 in [0,2]:
		var mist := LIGHTING._fog(g.root,"LitArcadeAir",wall*Vector3(shift,5.04,walk.edge+.79),
			Vector3(walk.width*.73,10.2,8.27),.028 if terrace else .022,
			Color("c8c9ca"),Color.BLACK,Vector3(.43,.47,.47),.11)
		mist.basis = wall.basis
		(mist.material as ShaderMaterial).set_shader_parameter(&"world_repeat_z",MARKET.CITY_ROUTE.LOOP_LENGTH)
static func _promenade(g: SET, walk: Walkway, bridge_entry: Vector3, seed: int, lighting: Dictionary, sector: int) -> void:
	var w := walk.width
	var d := walk.edge
	var wall := walk.wall
	var cut := walk.lot.retail_court if is_equal_approx(wall.origin.y,HIGHRISES.UPPER_ARCADE.x) else Vector2.ZERO
	var recess := cut
	if cut==Vector2.ZERO:
		_deck(g,wall,Vector2(-w*.50,w*.50),d)
	else:
		if walk.lot.retail_use==HIGHRISES.RetailUse.CANTEEN:
			recess.x = lerpf(cut.x,cut.y,.39)
		elif walk.lot.retail_use==HIGHRISES.RetailUse.TEA_PAVILION:
			recess.y = lerpf(cut.x,cut.y,.63)
		_deck(g,wall,Vector2(-w*.50,recess.x),d)
		_deck(g,wall,recess,HIGHRISES.RETAIL_BALCONY_EDGE)
		_deck(g,wall,Vector2(recess.y,w*.50),d)
	var edge := d-.07
	var from := -w*.5+.075
	var end := w*.5-.075
	var rail_opening := walk.stair_opening
	if walk.boarding_bay!=Vector2.INF:
		var center := (walk.boarding_bay.x+walk.boarding_bay.y)*.50
		rail_opening = Vector2(center-BOARDING_HALF_WIDTH,center+BOARDING_HALF_WIDTH)
	var fascia_gap := Vector2.INF
	if cut!=Vector2.ZERO:
		var inner := HIGHRISES.RETAIL_BALCONY_EDGE-.07
		_rail_span(g,wall,from,recess.x,edge,rail_opening)
		_rail_span(g,wall,recess.x,recess.y,inner)
		_rail_span(g,wall,recess.y,end,edge,rail_opening)
		for limit: float in [recess.x,recess.y]:
			g.rail(wall*Vector3(limit,.03,edge),wall*Vector3(limit,.03,inner),1)
	elif walk.public_bay!=Vector2.INF:
		fascia_gap = walk.public_bay
		_rail_span(g,wall,from,fascia_gap.x,edge)
		_rail_span(g,wall,fascia_gap.y,end,edge)
	elif rail_opening!=Vector2.INF:
		fascia_gap = rail_opening
		_rail_span(g,wall,from,fascia_gap.x,edge)
		_rail_span(g,wall,fascia_gap.y,end,edge)
	elif bridge_entry==Vector3.INF:
		_rail_span(g,wall,from,end,edge)
	else:
		var opening := (wall.affine_inverse()*bridge_entry).x
		fascia_gap = Vector2(opening-1.80,opening+1.80)
		_rail_span(g,wall,from,fascia_gap.x,edge)
		_rail_span(g,wall,fascia_gap.y,end,edge)
	var street_level := is_equal_approx(wall.origin.y,HIGHRISES.STREET_LEVEL)
	if street_level:
		FASCIA.frontage(g,wall,w,d,fascia_gap,sector,walk.lot.bank,seed,lighting)
	var beam_count := ceili(w/4.4)
	var wash_point := floori(float(beam_count+posmod(seed,2)-1)*.50)
	var lens_span := float(lighting.get("fascia_span",0.0))
	for i in beam_count:
		var x := (float(i)+.5-float(beam_count)*.5)*w/float(beam_count)
		var rim := d
		if cut!=Vector2.ZERO and x>recess.x-.48 and x<recess.y+.48:
			if x<recess.x+.48 or x>recess.y-.48:
				continue
			rim = HIGHRISES.RETAIL_BALCONY_EDGE
		var at := Vector3(x,-.32,rim+.226)
		var room := INF if cut==Vector2.ZERO else minf(absf(x-recess.x),absf(x-recess.y))
		if not street_level:
			if lens_span>0.0 and room>lens_span*.50+.18 and (i!=0 or seed%3==0):
				var span := minf(w/float(beam_count)-.40,lens_span*(.73 if (seed+i)%3==2 else 1.0))
				_fascia_light(g,wall,at,span,lighting,i==wash_point)
			else:
				var finish := "waymark" if (seed+i)%4==0 else "warm_window"
				_box(g,wall,finish,Vector3(x,-.29,rim+.176),Vector3(.90,.078,.032))
		if d>1.0 and (seed+i)%3==0:
			var face := Vector3(x,-1.24,d-.49)
			_box(g,wall,"chase_steel",face,Vector3(.62,1.24,.79))
			_box(g,wall,"service_lens",face+Vector3(0,-.39,.415),Vector3(.39,.072,.042))
			g.rod("plant_sill",wall*face,wall*Vector3(x,-1.37,.075),.16)
	# The drain line runs along the underside, with wall returns beside the expansion joints.
	if d>1.0:
		_walkway_drains(g,walk,seed)
		for side: float in [-1.0,1.0]:
			var x := side*(w*.5-.64)
			g.rod("tower_bronze",wall*Vector3(0,-.77,d-.49),wall*Vector3(x,-.77,d-.49),.24)
			g.rod("tower_bronze",wall*Vector3(x,-.77,d-.49),wall*Vector3(x,-1.44,.08),.24)

static func _fascia_light(g: SET, wall: Transform3D, at: Vector3, span: float,
		lighting: Dictionary, wash_wall: bool) -> void:
	_box(g,wall,"signal_steel",at,Vector3(span+.15,.29,.23))
	_box(g,wall,lighting["fascia_lens"],at+Vector3(0,.015,.119),Vector3(span,.142,.035))
	if not wash_wall:
		return
	var tint: Color = lighting["street_tint"]
	var gain: float = lighting["street_gain"]
	# The angled reflector on the underside lights the wall and balconies below the deck.
	var lamp := LIGHTING._wash(g.root,"PromenadeFasciaWash",wall*(at+Vector3(0,-.18,.11)),
		wall*Vector3(at.x+span*.82,-6.05,.24),tint,34.0*gain,14.4,49.0,1.65*gain)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 89.0
	lamp.distance_fade_length = 37.0

static func _deck(g: SET, wall: Transform3D, span: Vector2, edge: float) -> void:
	var x := (span.x+span.y)*.50
	var width := span.y-span.x
	var center := (edge-HIGHRISES.ARCADE_RECESS)*.50
	var depth := edge+HIGHRISES.ARCADE_RECESS
	_box(g,wall,"signal_steel",Vector3(x,-.31,center),Vector3(width,.63,depth+.23))
	_box(g,wall,"arcade_paving",Vector3(x,-.012,center),Vector3(width-.02,.064,depth+.06))
	_box(g,wall,"plant_sill",Vector3(x,-.34,edge+.096),Vector3(width,.16,.13))
	_box(g,wall,"roof_flashing",Vector3(x,.024,edge-.67),Vector3(width,.023,.083))

static func _walkway_drains(g: SET, walk: Walkway, seed: int) -> void:
	var wall := walk.wall
	for side: float in [-1.0,1.0]:
		var a := side*walk.width*(.298 if seed%2==0 else .399)
		var edge := walk.edge-(.59 if side<0.0 else .47)
		var span := 1.26+float(posmod(seed+int(side>0.0)*2,3))*.33
		var drain := Vector3(a,.029,edge)
		_box(g,wall,"roof_flashing",drain,Vector3(span,.027,.39))
		_box(g,wall,"black",drain+Vector3.UP*.015,Vector3(span-.11,.015,.265))
		var slats := ceili(span/.145)
		for rung in slats:
			var offset := ((float(rung)+.5)/float(slats)-.5)*(span-.07)
			_box(g,wall,"chase_steel",drain+Vector3(offset,.027,0),Vector3(.042,.019,.343))
		for cap: float in [-span*.442,span*.442]:
			var stud := drain+Vector3(cap,.034,.168)
			g.drum("plant_sill",wall*stud,Vector3(.042,.018,.042))

static func _public_terrace(g: SET, market: MARKET, walk: Walkway, sector: int, seed: int, gallery_below: bool) -> void:
	var wall := walk.wall
	var bay := walk.public_bay
	var width := bay.y-bay.x
	var enlarged := TERRACE_EXTENSIONS.has(sector)
	var extension: Vector2 = TERRACE_EXTENSIONS.get(sector,Vector2(2.40+.21*float(sector%3),.183))
	var end := walk.edge+extension.x
	var corner := .96 if sector%3==1 else 1.24
	var a := wall*Vector3(bay.x,.021,walk.edge+.03)
	var b := wall*Vector3(bay.x+corner,.021,end)
	var c := wall*Vector3(bay.y-corner,.021,end)
	var d := wall*Vector3(bay.y,.021,walk.edge+.03)
	var terrace := SET.BUILDER.MeshBuilder.new()
	_terrace_surface(terrace,g.surfaces.arcade_paving,g.surfaces.chase_steel,[a,b,c,d])
	var deck := MeshInstance3D.new()
	deck.name = "PublicTerraceBay"
	deck.mesh = terrace.bake()
	g.root.add_child(deck)
	FASCIA.terrace(g,a,b,c,d,sector,walk.lot.bank)
	# Follow the chamfered edge. The opening at the back belongs to the promenade.
	var nose := end-.08
	var rail := [Vector3(bay.x,.036,walk.edge-.07),Vector3(bay.x+corner,.036,nose),
		Vector3(bay.y-corner,.036,nose),Vector3(bay.y,.036,walk.edge-.07)]
	for i in rail.size()-1:
		g.rail(wall*rail[i],wall*rail[i+1],maxi(1,ceili(rail[i].distance_to(rail[i+1])/1.88)))
	var bearings := [.18,.50,.82] if enlarged else [.24,.72]
	var anchor_y := -2.43 if enlarged else -1.69
	if gallery_below:
		anchor_y = -.98
	for t: float in bearings:
		var x := lerpf(bay.x,bay.y,t)
		var bearing_z := end-(.73 if enlarged and t!=.50 else .30)
		var near := wall*Vector3(x,anchor_y,-.09)
		var far := wall*Vector3(x,-.31,bearing_z)
		g.rod("signal_steel",near,far,.37 if enlarged else .31)
		g.rod("chase_steel",wall*Vector3(x,-.29,.04),far,.33)
		_box(g,wall,"plant_sill",Vector3(x,-.274,bearing_z-.03),Vector3(.57,.29,.51))
		_box(g,wall,"signal_steel",Vector3(x,anchor_y+.06,.041),Vector3(.56,.68,.42))
	var kind := 2 if sector in [2,11] else (sector+floori(float(sector)*.25))%3
	var tenant := lerpf(bay.x,bay.y,.385)
	match kind:
		0:
			if enlarged:
				TERRACE_TRADE.food_pavilion(g,market,wall,bay,walk.edge,end,corner,sector,seed)
			else:
				TERRACE_TRADE.food(g,market,wall,bay,walk.edge,sector,seed)
				_terrace_canopy(g,walk,lerpf(bay.x,bay.y,.47),width*.762,end,true,sector)
		1:
			TERRACE_TRADE.tea_bench(g,market,wall,bay,walk.edge,end,corner,seed)
			var tree_z := walk.edge+(2.22 if enlarged else 1.51)
			var bed_width := 2.28 if enlarged else 1.83
			var chamfer := corner*inverse_lerp(walk.edge,end,tree_z+.55)
			var tree := Vector3(minf(lerpf(bay.x,bay.y,.782 if enlarged else .808),bay.y-chamfer-bed_width*.5-.14),.023,tree_z)
			_terrace_tree(g,wall.translated_local(tree),TERRACE_CROWNS[sector],seed+71,enlarged,bed_width)
			_terrace_lamps(g,wall,bay,end)
		_:
			var dock := wall.translated_local(Vector3(tenant,.021,walk.edge+1.24))
			_parcel_counter(g,dock,width*.44,seed)
			TERRACE_TRADE.parcel_rack(g,market,wall,bay,walk.edge,seed)
			if enlarged:
				TERRACE_TRADE.loading_gantry(g,wall,bay,walk.edge,end,corner,sector)
			else:
				_terrace_canopy(g,walk,lerpf(bay.x,bay.y,.483),width*.682,end,false,sector)

static func _terrace_surface(mesh: SET.BUILDER.MeshBuilder, paving: Material, rim: Material,
		corners: Array[Vector3]) -> void:
	mesh.quad(paving,corners[0],corners[1],corners[2],corners[3],Vector3.UP)
	for i in 3:
		var p := corners[i]
		var q := corners[i+1]
		mesh.quad(rim,p,q,q-Vector3.UP*.41,p-Vector3.UP*.41,(q-p).cross(Vector3.UP))
	mesh.quad(rim,corners[0]-Vector3.UP*.41,corners[3]-Vector3.UP*.41,
		corners[2]-Vector3.UP*.41,corners[1]-Vector3.UP*.41,Vector3.DOWN)

static func _parcel_counter(g: SET, frame: Transform3D, width: float, seed: int) -> void:
	_box(g,frame,"signal_steel",Vector3(0,.42,.34),Vector3(width,.84,.71))
	_box(g,frame,"plant_sill",Vector3(0,.84,.32),Vector3(width+.097,.125,.79))
	_box(g,frame,"tin_red",Vector3(-width*.14,.47,.730),Vector3(width*.54,.39,.13))
	for i in 3:
		var x := (float(i)-1.0)*width*.260
		var height := .31+.107*float((seed+i)%3)
		_box(g,frame,"market_crate",Vector3(x,.91+height*.50,.33),Vector3(width*.224,height,.56))
		_box(g,frame,"plant_oxide",Vector3(x,.93+height,.33),Vector3(width*.238,.061,.58))
	_box(g,frame,"plant_oxide",Vector3(width*.50,.87,-.285),Vector3(.23,1.74,.24))
	_box(g,frame,"waymark",Vector3(width*.50,1.73,-.285),Vector3(.176,.12,.18))

static func _terrace_canopy(g: SET, walk: Walkway, center: float, width: float, end: float,
		food_market: bool, sector: int) -> void:
	var frame := walk.wall.translated_local(Vector3(center,0,0))
	var rear := Vector2(walk.edge-.43,3.85)
	var rim := Vector2(end-.41,3.18 if food_market else 3.45)
	var roof := ("tin_red_roof" if sector in [0,5] else "canvas_russet") if food_market else "roof_zinc"
	for section: int in range(3):
		var a := rear.lerp(rim,float(section)/3.0)
		var b := rear.lerp(rim,float(section+1)/3.0)
		if food_market and section==2:
			b.y -= .13
		var center_line := (a+b)*.5
		var panel := frame.translated_local(Vector3(0,center_line.y,center_line.x))
		panel.basis *= Basis(Vector3.RIGHT,atan2(a.y-b.y,b.x-a.x))
		_box(g,panel,roof,Vector3.ZERO,Vector3(width,.092,a.distance_to(b)+.022))
		_box(g,panel,"roof_flashing",Vector3(0,.052,-a.distance_to(b)*.46),Vector3(width+.043,.091,.105))
		_box(g,panel,"chase_steel",Vector3(0,-.131,-a.distance_to(b)*.415),Vector3(width-.11,.178,.127))
	var lip := Vector3(0,rim.y-(.17 if food_market else .05),rim.x)
	_box(g,frame,"plant_sill",lip,Vector3(width+.09,.208,.231))
	_box(g,frame,"tin_ochre" if food_market else "signal_steel",lip-Vector3.UP*.18,Vector3(width-.14,.218,.104))
	for side: float in [-1.0,1.0]:
		var x := side*width*.449
		var foot := Vector3(x,.08,rim.x-.29)
		var brace := Vector3(x,lip.y-.16,rim.x-.29)
		_box(g,frame,"signal_steel",foot,Vector3(.29,.18,.29))
		g.rod("chase_steel",frame*foot,frame*brace,.153)
		g.rod("plant_sill",frame*Vector3(x,lip.y-.79,rim.x-.29),frame*Vector3(x,lip.y-.07,rim.x-.92),.117)
		g.rod("signal_steel",frame*Vector3(x,rear.y-.27,-HIGHRISES.ARCADE_RECESS-.12),
			frame*Vector3(x,rear.y-.21,rear.x+.25),.123)
		var lamp := Vector3(side*width*.314,lip.y-.24,rim.x-.73)
		_box(g,frame,"tower_bronze",lamp+Vector3.UP*.092,Vector3(.82,.292,.36))
		_box(g,frame,"service_lens" if food_market else "waymark",lamp,Vector3(.72,.092,.25))
		var inner := side<0.0
		var target := Vector3(side*width*(.107 if inner else .408),.063,
			walk.edge+(1.04 if inner else -.40))
		var color := Color("ffd1a3") if inner else Color("ffb680")
		if not food_market:
			color = Color("abc7d5") if inner else Color("93b2c6")
		var energy := (22.6 if inner else 19.4) if food_market else (17.8 if inner else 9.4)
		var label := "TerraceCanopyInterior" if inner else "TerraceCanopyApron"
		var beam := LIGHTING._wash(g.root,label,frame*(lamp-Vector3.UP*.093),
			frame*target,color,energy,10.6,54.0,.74 if food_market else .46,inner and sector in [2,11])
		STREET_BOUNCE.mark(beam,frame*target,Vector2(6.7,3.4),.51 if food_market else .32)
		beam.distance_fade_enabled = true
		beam.distance_fade_begin = 112.0
		beam.distance_fade_shadow = 61.0
		beam.distance_fade_length = 35.0
	var air := LIGHTING._fog(g.root,"TerraceCanopyAir",frame*Vector3(0,1.8,walk.edge+1.01),
		Vector3(width+1.45,5.2,7.7),.032,Color("c4c5c9"),Color.BLACK,Vector3(.44,.50,.44),.06)
	air.basis = frame.basis
	(air.material as ShaderMaterial).set_shader_parameter(&"world_repeat_z",MARKET.CITY_ROUTE.LOOP_LENGTH)

static func _terrace_lamps(g: SET, wall: Transform3D, bay: Vector2, depth: float) -> void:
	var a := Vector3(lerpf(bay.x,bay.y,.10),3.63,depth-2.02)
	var b := Vector3(lerpf(bay.x,bay.y,.66),3.77,depth-1.73)
	for post: Vector3 in [a,b]:
		_box(g,wall,"signal_steel",Vector3(post.x,.11,post.z),Vector3(.24,.22,.26))
		g.rod("plant_sill",wall*Vector3(post.x,.11,post.z),wall*post,.101)
	var previous := wall*a
	for i in range(1,9):
		var t := float(i)*.125
		var local := a.lerp(b,t)-Vector3.UP*(.47*sin(t*PI))
		var point := wall*local
		g.rod("black",previous,point,.035)
		if i%2==1:
			g.rod("plant_oxide",point,point-Vector3.UP*.166,.044)
			g.globe("paper_lantern",point-Vector3.UP*.279,Vector3(.23,.32,.23))
			if i in [3,7]:
				var inner := i==3
				var target := Vector3(local.x+(.43 if inner else .76),.062,depth-(.73 if inner else 2.32))
				var label := "TeaTerraceTable" if inner else "TeaTerraceApproach"
				var lamp := LIGHTING._wash(g.root,label,point-Vector3.UP*.457,
					wall*target,Color("ffc996") if inner else Color("f7a575"),
					17.5 if inner else 15.2,8.15,57.0,.45 if inner else .67)
				lamp.distance_fade_enabled = true
				lamp.distance_fade_begin = 94.0
				lamp.distance_fade_length = 33.0
		previous = point

static func _rail_span(g: SET, frame: Transform3D, from: float, to: float, depth: float,
		opening := Vector2.INF) -> void:
	if from<opening.y and to>opening.x:
		_rail_span(g,frame,from,opening.x,depth)
		_rail_span(g,frame,opening.y,to,depth)
		return
	if to-from>.28:
		g.rail(frame*Vector3(from,.03,depth),frame*Vector3(to,.03,depth),maxi(1,ceili((to-from)/2.65)))

static func link(g: SET, from: Vector3, to: Vector3, branch_direction := Vector3.ZERO,
		opening := Vector2(-1.36,1.36)) -> void:
	var span := to-from
	var length := span.length()
	var frame := Transform3D(Basis.looking_at(span.normalized(),Vector3.UP,true),(from+to)*.5)
	_box(g,frame,"gallery_tread",Vector3(0,-.087,0),Vector3(1.58,.18,length+.15))
	for side: float in [-1.0,1.0]:
		var edge := side*.74
		if frame.basis.x.dot(branch_direction)*side>.65:
			var near_bays := maxi(1,ceili((length*.5+opening.x)/2.8))
			var far_bays := maxi(1,ceili((length*.5-opening.y)/2.8))
			g.rail(frame*Vector3(edge,.016,-length*.5),frame*Vector3(edge,.016,opening.x),near_bays)
			g.rail(frame*Vector3(edge,.016,opening.y),frame*Vector3(edge,.016,length*.5),far_bays)
		else:
			g.rail(frame*Vector3(edge,.016,-length*.5),frame*Vector3(edge,.016,length*.5),maxi(1,ceili(length/2.8)))
		_box(g,frame,"chase_steel",Vector3(edge,-.21,0),Vector3(.16,.29,length+.30))
		g.rod("tower_bronze",frame*Vector3(side*.52,-.37,-length*.5),frame*Vector3(side*.52,-.37,length*.5),.14)
	# Diagonal returns make the connection read as a bridge held by its two anchor decks.
	for end: float in [-1.0,1.0]:
		g.rod("chase_steel",frame*Vector3(.70,-.21,end*length*.12),
			frame*Vector3(.70,-.69,end*length*.49),.14)

static func _storefronts(g: SET, market: MARKET, walk: Walkway, seed: int, sector: int,
		bridge_entry := Vector3.INF, evening := false) -> void:
	var edge := walk.width*.50-.70
	var cut := walk.lot.retail_court
	if cut==Vector2.ZERO:
		_store_row(g,market,walk,seed,sector,Vector2(-edge,edge),bridge_entry,evening)
		return
	_store_row(g,market,walk,seed,sector,Vector2(-edge,cut.x),bridge_entry,evening)
	_store_row(g,market,walk,seed+19,sector,Vector2(cut.y,edge),bridge_entry,evening)
	var frame := walk.wall.translated_local(Vector3((cut.x+cut.y)*.50,0,0))
	var span := cut.y-cut.x
	var use := walk.lot.retail_use
	if is_equal_approx(walk.wall.origin.y,HIGHRISES.STREET_LEVEL):
		RETAIL_COURTS.street(g,market,frame,span,walk.clearance,walk.edge,use,sector,seed)
		if use!=HIGHRISES.RetailUse.WORKSHOP:
			var side := 1.0 if use==HIGHRISES.RetailUse.CANTEEN else -1.0
			var at := Vector3(side*span*.327,.024,walk.edge-.49)
			if bridge_entry!=Vector3.INF and absf((frame.affine_inverse()*bridge_entry).x-at.x)<2.5:
				at.x -= side*2.2
			_planter(g,frame,at,seed+46,1.91+float(sector%3)*.116)
			var tree_x := (cut.x+cut.y)*.5+at.x
			walk.patron_obstacles.append(Vector2(tree_x-1.07,tree_x+1.07))
			market._passersby(g,frame*Vector3(-side*span*.13,.025,.24),seed+13)
	else:
		RETAIL_COURTS.balcony(g,market,frame,span,use,seed)

static func _store_row(g: SET, market: MARKET, walk: Walkway, seed: int, sector: int, span: Vector2,
		bridge_entry: Vector3, evening: bool) -> void:
	var reserved := walk.boarding_bay
	if reserved.x<span.y and reserved.y>span.x:
		if span.x<reserved.x:
			_store_row(g,market,walk,seed,sector,Vector2(span.x,reserved.x),bridge_entry,evening)
		if reserved.y<span.y:
			_store_row(g,market,walk,seed+19,sector,Vector2(reserved.y,span.y),bridge_entry,evening)
		return
	var width := span.y-span.x
	if width<1.80:
		if width>.12:
			_box(g,walk.wall,"tower_slate",Vector3((span.x+span.y)*.50,walk.clearance*.50,-.71),
				Vector3(width,walk.clearance,.76))
		return
	var bays := clampi(roundi((width+1.40)/4.75),1,7)
	if walk.lot.retail_court==Vector2.ZERO:
		bays = maxi(4,bays)
	var anchor := posmod(seed,bays-2)+1 if bays>=3 else posmod(seed,bays)
	var street_level := is_equal_approx(walk.wall.origin.y,HIGHRISES.STREET_LEVEL)
	var principal := DISTRICT_LIGHTING.commercial_bank(sector,walk.lot.bank)
	var freight: bool = DISTRICT_LIGHTING.SECTORS[sector]==DISTRICT_LIGHTING.FREIGHT
	var lead_weight := 2.19 if street_level and width>=18.5 else 1.68
	var trades: Array = DISTRICT_SHOPS[DISTRICT_LIGHTING.SECTORS[sector]]
	var lead_kind: int = trades[posmod(seed+sector,trades.size())]
	var continuity: bool = evening or street_level and (principal or not freight)
	var weights := PackedFloat32Array()
	var total := 0.0
	for i in bays:
		var weight := lead_weight if i==anchor else .80+float(posmod(seed+i*3,5))*.098
		weights.append(weight)
		total += weight
	var origin := span.x
	_column(g,walk,origin,.49)
	var trim := Vector2(-walk.width*.50,walk.width*.50) if walk.lot.retail_court==Vector2.ZERO else span
	_box(g,walk.wall,"tower_bronze",Vector3((trim.x+trim.y)*.50,walk.clearance-.16,.036),
		Vector3(trim.y-trim.x,.32,.53))
	for i in bays:
		var pitch := width*weights[i]/total
		var center := origin+pitch*.50
		var frame := walk.wall.translated_local(Vector3(center,0,0))
		origin += pitch
		_column(g,walk,origin,.61 if i==anchor else .49)
		var lead := i==anchor
		var kind: int = lead_kind if lead else (seed+i*5+walk.lot.type*2)%SHOPS.TRIM.size()
		var opening := pitch-.46-.09*float((seed+i)%2)
		if opening<2.50:
			kind = SHOPS.CLOSED
		elif continuity and kind==SHOPS.CLOSED and abs(i-anchor)==1:
			kind = trades[posmod(seed+sector+i+1,trades.size())]
		var neighbour: bool = continuity and absi(i-anchor)<=1 and kind!=SHOPS.CLOSED
		var projection := 0.0
		if (lead and street_level and opening>=3.60) or (neighbour and opening>=2.83):
			projection = _awning_projection(walk,Vector2(center-opening*.50,center+opening*.50),bridge_entry)
			if projection>0.0 and not lead:
				# Step the neighbouring eaves so the occupied row reads as several tenants.
				projection = maxf(.27,projection-[.25,.48,.35][posmod(seed+i,3)])
		var commercial := (street_level or evening) and principal
		SHOPS.build(g,market,frame,opening,walk.clearance,kind,seed*13+i,lead,projection,commercial,neighbour)
		if (seed+i)%5==2:
			var waiting := Vector3(opening*.16,.038,walk.edge-.49)
			var waiting_x := center+waiting.x
			if waiting_x<walk.stair_opening.x-.58 or waiting_x>walk.stair_opening.y+.58:
				market._passersby(g,frame*waiting,seed+i)
				walk.patron_obstacles.append(Vector2(waiting_x-.89,waiting_x+.89))

static func _awning_projection(walk: Walkway, frontage: Vector2, bridge_entry: Vector3) -> float:
	var clearances := [walk.public_bay,walk.stair_opening]
	if bridge_entry!=Vector3.INF:
		var x := (walk.wall.affine_inverse()*bridge_entry).x
		clearances.append(Vector2(x-1.8,x+1.8))
	for interval: Vector2 in clearances:
		if frontage.x<interval.y+.32 and frontage.y>interval.x-.32:
			return 0.0
	return walk.edge-.57

static func _retail_hall(g: SET, market: MARKET, walk: Walkway, seed: int, sector: int) -> void:
	var w := walk.width-1.30
	var wall := walk.wall
	var kind := posmod(seed,4)
	var primary_side := -1.0 if seed%2==0 else 1.0
	var mid := w*.103*primary_side
	var hall := wall.translated_local(Vector3(mid,0,0))
	var width := w*(.51+float(kind%3)*.027)
	var height := walk.clearance
	var tint: Color = HALL_LIGHTS[kind]
	var skin: String = HALL_SKINS[kind]
	_box(g,wall,"tower_bronze",Vector3(0,height-.19,-.10),Vector3(w+.57,.37,.74))
	_box(g,hall,"old_sootwall",Vector3(0,height*.5,-2.74),Vector3(width,height,.22))
	_hall_hood(g,hall,width,kind,sector)
	for side: float in [-1.0,1.0]:
		var edge := side*w*.5
		var hall_edge := mid+side*width*.5
		var strip := absf(edge-hall_edge)-.53
		var at := (edge+hall_edge)*.5
		_column(g,walk,edge,.55)
		_column(g,walk,hall_edge,.64)
		var wing := wall.translated_local(Vector3(at,0,0))
		_box(g,wing,"tower_slate",Vector3(0,height*.5,-1.69),Vector3(strip,height,.94))
		if side==primary_side:
			var leaf := "tin_gray" if kind!=CINEMA_HALL else "tin_ochre"
			var width_on_wall := strip-.30
			_box(g,wing,leaf,Vector3(0,1.54,-1.12),Vector3(width_on_wall,2.94,.26))
			for slat in 6:
				_box(g,wing,"plant_sill",Vector3(0,.48+.414*slat,-.958),Vector3(width_on_wall-.07,.057,.07))
			_box(g,wing,"signal_steel",Vector3(0,3.08,-1.008),Vector3(strip-.17,.253,.40))
			_box(g,wing,"warm_window",Vector3(-width_on_wall*.16,3.07,-.773),Vector3(.60,.088,.056))
		else:
			_windows(g,wing,strip-.45,-1.176,2.48,1.33,2,"closed_upper_glass")
			_box(g,wing,"plant_sill",Vector3(0,1.08,-.972),Vector3(minf(1.07,strip*.67),2.17,.19))
			_box(g,wing,skin,Vector3(0,1.04,-.854),Vector3(minf(.91,strip*.51),2.02,.086))
	if kind in [FOOD_HALL,HARDWARE_HALL]:
		var offset := width*.241
		var counter := hall.translated_local(Vector3(-offset,0,-.01))
		var other := hall.translated_local(Vector3(offset,0,-.17))
		var left_type := SHOPS.COOKSHOP if kind==FOOD_HALL else SHOPS.REPAIR
		var right_type := SHOPS.PROVISIONS if kind==FOOD_HALL else SHOPS.DISPATCH
		SHOPS.build(g,market,counter,width*.474-.20,3.62,left_type,seed*83+23,true)
		SHOPS.build(g,market,other,width*.474-.20,3.54,right_type,seed*83+26,false)
		_column(g,walk,mid,.45)
	else:
		_hall_lobby(g,hall,width,kind,primary_side)
	STREET_SIGNS.place_face(g,Transform3D(Basis(Vector3.UP,wall.basis.get_euler().y),hall*Vector3(0,4.61,-.436)),
		Vector3.ZERO,Vector2(minf(width-.24,5.4),.58),"h",kind+seed)

static func _hall_hood(g: SET, hall: Transform3D, width: float, kind: int, sector: int) -> void:
	var roof_span := width+.22
	var backing := HALL_SKINS[kind] as String
	var face := Vector3(0,4.61,-.672)
	_box(g,hall,"signal_steel",face,Vector3(roof_span,.92,.34))
	_box(g,hall,backing,face+Vector3.BACK*.184,Vector3(roof_span-.21,.64,.084))
	var shade := hall.translated_local(Vector3(0,4.006,-.781))
	shade.basis *= Basis(Vector3.RIGHT,.19 if kind==FOOD_HALL else .082)
	_box(g,shade,"chase_steel",Vector3.ZERO,Vector3(roof_span,.181,2.23))
	_box(g,shade,"canvas_russet" if kind==FOOD_HALL else "roof_flashing",Vector3(0,.103,-.035),Vector3(roof_span+.043,.081,2.204))
	_box(g,shade,backing,Vector3(0,-.09,1.099),Vector3(roof_span+.11,.274,.186))
	var conduit := Vector3(0,3.875,-.173)
	g.rod("plant_sill",hall*(conduit-Vector3.RIGHT*width*.44),hall*(conduit+Vector3.RIGHT*width*.44),.098)
	var lens := "waymark" if kind==TRANSIT_HALL else "service_lens"
	for side: float in [-1.0,1.0]:
		var x := side*width*.405
		g.rod("signal_steel",hall*Vector3(x,4.87,-2.91),hall*Vector3(x,3.99,-.01),.161)
		var head := Vector3(side*width*.31,3.73,-.281)
		_box(g,hall,"chase_steel",head+Vector3.UP*.113,Vector3(width*.232,.234,.43))
		_box(g,hall,lens,head,Vector3(width*.199,.091,.25))
	var start := Vector3(-width*.29,3.615,-.262)
	var light_name := "UpperHallPoolWest" if hall.basis.z.x>0.0 else "UpperHallPoolEast"
	var target := hall*Vector3(start.x+width*.14,.11,.84)
	var lamp := LIGHTING._wash(g.root,light_name,hall*start,target,HALL_LIGHTS[kind],22.4,16.9,49.0,1.39,sector%4==0)
	STREET_BOUNCE.mark(lamp,target,Vector2(maxf(width*.58,6.2),4.86),.67)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 142.0
	lamp.distance_fade_shadow = 63.0
	lamp.distance_fade_length = 38.0

static func _hall_lobby(g: SET, frame: Transform3D, width: float, kind: int, entrance_side: float) -> void:
	var transit := kind==TRANSIT_HALL
	var glass := "arcade_glass_ice" if transit else "arcade_glass_amber"
	var shift := entrance_side*width*.18
	var threshold := Vector3(shift,.034,-.74)
	_box(g,frame,"plant_sill",threshold,Vector3(2.27,.071,.59))
	_box(g,frame,"tower_bronze",Vector3(shift,1.61,-1.87),Vector3(2.13,3.22,.28))
	_windows(g,frame.translated_local(Vector3(shift,0,0)),1.65,-1.679,1.67,2.68,2,glass)
	_box(g,frame,"plant_sill",Vector3(shift,3.14,-1.62),Vector3(2.3,.175,.54))
	for side: float in [-1.0,1.0]:
		var jamb := shift+side*1.15
		_box(g,frame,"tower_limestone",Vector3(jamb,1.57,-1.22),Vector3(.29,3.15,1.138))
		var wing := maxf(.55,absf(side*width*.50-jamb)-.38)
		var center := (side*width*.50+jamb)*.5
		var bay := frame.translated_local(Vector3(center,0,0))
		_box(g,bay,"old_mineralwall",Vector3(0,1.77,-1.25),Vector3(wing+.16,3.53,.47))
		if side==entrance_side:
			_windows(g,bay,wing-.096,-.912,2.18,2.15,2,"closed_upper_glass")
		else:
			_windows(g,bay,wing*.84,-.982,2.08,2.17,3,glass)
			_box(g,bay,HALL_SKINS[kind],Vector3(0,.56,-.818),Vector3(wing*.94,1.08,.269))

static func _column(g: SET, walk: Walkway, x: float, width: float) -> void:
	var h := walk.clearance
	_box(g,walk.wall,"tower_limestone",Vector3(x,h*.5,.045),Vector3(width,h+.08,.58))
	_box(g,walk.wall,"chase_steel",Vector3(x,.21,.045),Vector3(width+.08,.42,.65))
	_box(g,walk.wall,"chase_steel",Vector3(x,h-.18,.045),Vector3(width+.13,.36,.69))

static func _terrace_tree(g: SET, frame: Transform3D, crown: Vector3, seed: int, mature: bool, width: float) -> void:
	var depth := 1.05 if mature else .91
	_box(g,frame,"tower_slate",Vector3(0,.25,0),Vector3(width-.10,.50,depth-.09))
	_box(g,frame,"plant_sill",Vector3(0,.50,0),Vector3(width,.10,depth))
	_box(g,frame,"black",Vector3(0,.553,0),Vector3(width-.14,.036,depth-.14))
	# Two slotted grates protect the soil at the ends of the raised bed.
	for end: float in [-1.0,1.0]:
		for slat in 6:
			_box(g,frame,"chase_steel",Vector3(end*width*.367,.58,(float(slat)-2.5)*depth*.13),
				Vector3(width*.18,.042,depth*.081))
	TREES.plant(g,frame.translated_local(Vector3.UP*.565),crown,seed)
	var source := Vector3(-.54,.608,.24)
	_box(g,frame,"service_lens",source,Vector3(.162,.069,.126))
	var lamp := LIGHTING._wash(g.root,"TerraceTreeLight",frame*(source+Vector3.UP*.058),
		frame*Vector3(0,crown.y*.62,.235),Color("f1af7c"),22.8 if mature else 17.3,
		9.0 if mature else 8.7,44.0 if mature else 42.0,.21)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 98.0
	lamp.distance_fade_length = 32.0

static func _planter(g: SET, wall: Transform3D, root: Vector3, seed: int, height := 1.0) -> void:
	var frame := wall.translated_local(root)
	_box(g,frame,"tower_slate",Vector3(0,.26,0),Vector3(1.30,.54,.71))
	_box(g,frame,"plant_sill",Vector3(0,.52,0),Vector3(1.36,.095,.75))
	_box(g,frame,"black",Vector3(0,.575,0),Vector3(1.17,.041,.60))
	var mature := smoothstep(1.2,1.9,height)
	var crown := Vector3(lerpf(1.61,2.76,mature),2.87*height+.42,lerpf(.86,1.11,mature))
	TREES.plant(g,frame.translated_local(Vector3.UP*.581),crown,seed)
	if mature>.0 or seed%3!=2:
		var source := Vector3(-.53,.60,.24)
		_box(g,frame,"service_lens",source,Vector3(.15,.085,.13))
		var lamp := LIGHTING._wash(g.root,"PlanterUplight",frame*(source+Vector3.UP*.055),frame*Vector3(.11,crown.y*.62+.58,.14),
			Color("f4b281"),height*lerpf(5.7,7.0,mature),4.6*height,44.0,.16+.08*mature)
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 86.0
		lamp.distance_fade_length = 39.0

static func _windows(g: SET, frame: Transform3D, width: float, depth: float, height: float,
		pane_height: float, panes: int, glass: String) -> void:
	_box(g,frame,"chase_steel",Vector3(0,height,depth),Vector3(width+.20,pane_height+.24,.22))
	var stride := width/float(panes)
	for i in panes:
		var x := stride*(float(i)+.5-float(panes)*.5)
		var finish := "plant_glass" if i==1 and panes>2 else glass
		g.piece(g.pane_mesh,finish,frame*Vector3(x,height,depth+.118),
			Vector3(stride-.081,pane_height,1),frame.basis)
		_box(g,frame,"plant_sill",Vector3(x+stride*.41,height,depth+.151),Vector3(.092,pane_height+.16,.12))
	_box(g,frame,"plant_sill",Vector3(0,height-pane_height*.5-.112,depth+.13),
		Vector3(width+.17,.16,.30))

static func _bent_pipe(g: SET, frame: Transform3D, points: PackedVector3Array, finish: String, diameter: float) -> void:
	const PIPE_NETWORK := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
	var network := PIPE_NETWORK.for_section(g.root) as PIPE_NETWORK
	network.add_pipe(points,frame,g.surfaces[finish],diameter)

static func _box(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
