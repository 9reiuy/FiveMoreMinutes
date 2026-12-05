extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")

enum Trade { SOUP, PRODUCE, REPAIR }

# Bank, bay, trade and which end of the bay connects to the upper market.
const SITES := {
	0: Vector4i(-1,2,Trade.SOUP,-1), 1: Vector4i(1,4,Trade.PRODUCE,1),
	3: Vector4i(1,1,Trade.REPAIR,-1), 4: Vector4i(-1,3,Trade.PRODUCE,-1),
	6: Vector4i(-1,4,Trade.SOUP,1), 7: Vector4i(1,3,Trade.REPAIR,1),
	8: Vector4i(1,2,Trade.SOUP,-1), 11: Vector4i(-1,1,Trade.REPAIR,1),
	13: Vector4i(-1,2,Trade.PRODUCE,-1),
}
const DROP := 2.56
const DEPTH := 3.60
const STAIR_REACH := 3.05
const STEPS := 14
const STALL_STYLES := [0,1,3]
const STALL_NAMES := ["深井熱湯","早市青果","夜修電器"]
const LAMP_COLORS := [Color("ffc287"),Color("eed597"),Color("b6dce1")]
const FASCIA := ["tin_red","tin_ochre","signal_steel"]
const BRACE_STATIONS := [.15,.49,.84]
# The last district's return main runs directly under the near end of the landing.
const BRACES_BY_SECTOR := {13: [.36,.62,.88]}

static func build(g: SET, deck: SET.BUILDER.MeshBuilder, a: Vector3, b: Vector3,
		outward: Vector3, sector: int, seed: int, stall: Callable,
		patron: Callable) -> void:
	var plan: Vector4i = SITES[sector]
	var use := plan.z as Trade
	var far_stair := plan.w>0
	var opening := Vector2(.716,.899) if far_stair else Vector2(.101,.284)
	var left := a.lerp(b,opening.x)
	var right := a.lerp(b,opening.y)
	g.rail(a,left,3 if far_stair else 1)
	g.rail(right,b,1 if far_stair else 3)
	var start := a.lerp(b,.065)-Vector3.UP*DROP
	var finish := a.lerp(b,.935)-Vector3.UP*DROP
	_landing(g,deck,start,finish,outward,BRACES_BY_SECTOR.get(sector,BRACE_STATIONS))
	_stair(g,left,right,outward)

	# The counters face the walkway between the stair and the outer railing.
	var counter := start.lerp(finish,.33 if far_stair else .67)+outward*(1.60 if use==Trade.REPAIR else 1.36)
	var frame := Transform3D(Basis.looking_at(outward,Vector3.UP,true),counter)
	_booth(g,frame,use,seed,stall)
	patron.call(g,counter+outward*1.19+(b-a).normalized()*(1.65 if far_stair else -1.65),seed+497)

static func _landing(g: SET, deck: SET.BUILDER.MeshBuilder, a: Vector3, b: Vector3, outward: Vector3,
		braces: Array) -> void:
	var edge_a := a+outward*DEPTH
	var edge_b := b+outward*DEPTH
	var rear_a := a-outward*.47
	var rear_b := b-outward*.47
	var web := Vector3.DOWN*.43
	deck.quad(g.surfaces.gallery_tread,rear_a,rear_b,edge_b,edge_a,Vector3.UP)
	deck.quad(g.surfaces.chase_steel,rear_a+web,rear_b+web,edge_b+web,edge_a+web,Vector3.DOWN)
	deck.quad(g.surfaces.tower_bronze,edge_a,edge_b,edge_b+web,edge_a+web,outward)
	var along := (b-a).normalized()
	deck.quad(g.surfaces.signal_steel,rear_a,edge_a,edge_a+web,rear_a+web,-along)
	deck.quad(g.surfaces.signal_steel,rear_b,edge_b,edge_b+web,rear_b+web,along)
	g.rail(edge_a,edge_b,4)
	g.rail(a+outward*.16,edge_a,2)
	g.rail(b+outward*.16,edge_b,2)
	g.rod("plant_sill",edge_a+web,edge_b+web,.20)

	# Three triangular brackets return the steel shelf to the battered shaft wall.
	for station: float in braces:
		var wall := a.lerp(b,station)
		var pin := wall+outward*(DEPTH-.18)+web
		var heel := wall-outward*2.54-Vector3.UP*3.26
		g.rod("signal_steel",wall-outward*.43+web,pin,.33)
		g.rod("chase_steel",heel,pin,.38)
		g.box("plant_sill",heel+outward*.22,Vector3(.82,.64,.75))
		g.box("plant_sill",pin,Vector3(.48,.36,.59))

static func _stair(g: SET, a: Vector3, b: Vector3, outward: Vector3) -> void:
	var riser := DROP/float(STEPS)
	var tread := STAIR_REACH/float(STEPS)
	var basis := Basis.looking_at(outward,Vector3.UP,true)
	var width := a.distance_to(b)
	for step in STEPS:
		var top := (a+b)*.50+outward*((float(step)+.50)*tread)-Vector3.UP*((step+1)*riser)
		g.piece(g.box_mesh,"gallery_tread",top-Vector3.UP*.061,Vector3(width,.122,tread+.011),basis)
		g.piece(g.box_mesh,"plant_sill",top+outward*(tread*.40)-Vector3.UP*.023,
			Vector3(width-.11,.046,.039),basis)
	for head: Vector3 in [a,b]:
		var foot := head+outward*STAIR_REACH-Vector3.UP*DROP
		g.rod("painted_rail",head+Vector3.UP*1.04,foot+Vector3.UP*1.04,.085)
		g.rod("iron",head+Vector3.UP*.55,foot+Vector3.UP*.55,.045)
		for step: int in [4,9,13]:
			var fraction := (float(step)+.50)/float(STEPS)
			var base := head+outward*(fraction*STAIR_REACH)-Vector3.UP*((step+1)*riser)
			g.rod("painted_rail",base,head.lerp(foot,fraction)+Vector3.UP*1.04,.085)
		g.rod("chase_steel",head-Vector3.UP*.27,foot-Vector3.UP*.13,.24)

static func _booth(g: SET, frame: Transform3D, use: Trade, seed: int, stall: Callable) -> void:
	var width := 3.63 if use==Trade.SOUP else 3.36
	stall.call(g,frame,Vector2(width,1.36),STALL_STYLES[use],seed,true)
	var header_y := 2.26
	match use:
		Trade.SOUP:
			var roof := frame.translated_local(Vector3(0,2.37,-.08))
			roof.basis *= Basis(Vector3.RIGHT,.15)
			_box(g,roof,"tin_red_roof",Vector3.ZERO,Vector3(width+.34,.14,2.25))
			_box(g,roof,"roof_flashing",Vector3(0,.071,.985),Vector3(width+.34,.039,.15))
			for side: float in [-1.0,1.0]:
				var x := side*(width*.50-.12)
				_box(g,frame,"chase_steel",Vector3(x,1.15,.37),Vector3(.115,2.30,.14))
				_box(g,frame,"plant_sill",Vector3(x,1.245,-.95),Vector3(.105,2.49,.13))
				var lamp := Vector3(x,1.98,.81)
				g.rod("plant_sill",frame*lamp,frame*(lamp+Vector3.UP*.205),.048)
				g.globe("paper_lantern",frame*lamp,Vector3(.256,.312,.256))
		Trade.PRODUCE:
			var hip := frame.translated_local(Vector3(0,2.26,.16))
			var pitch := .235
			for face: float in [-1.0,1.0]:
				var roof := hip.translated_local(Vector3(0,0,face*.54))
				roof.basis *= Basis(Vector3.RIGHT,face*pitch)
				_box(g,roof,"canvas_wheat",Vector3.ZERO,Vector3(width+.36,.082,1.15))
			for side: float in [-width*.447,width*.447]:
				for end: float in [-.80,.98]:
					g.rod("tower_bronze",frame*Vector3(side,0,end),frame*Vector3(side,2.20,end),.082)
			header_y = 2.12
		Trade.REPAIR:
			_box(g,frame,"painted_rail",Vector3(width*.42,1.40,.49),Vector3(.12,1.18,.22))
			_box(g,frame,"plant_oxide",Vector3(width*.37,.26,.51),Vector3(.62,.48,.57))
			header_y = 2.40
	var header := Vector3(0,header_y,.987 if use!=Trade.REPAIR else .20)
	_box(g,frame,FASCIA[use],header,Vector3(width*.92,.29,.16))
	var tint: Color = LAMP_COLORS[use]
	STREET_SIGNS.place_face(g,frame,header+Vector3.BACK*.089,Vector2(width*.86,.25),"s",int(use)+roundi(width))
	var lens := header+Vector3(0,-.201,-.147)
	_box(g,frame,"waymark" if use==Trade.REPAIR else "service_lens",lens,Vector3(width*.79,.070,.12))
	var worklight := LIGHTING._wash(g.root,"MarketLandingWorklight",frame*(lens-Vector3.UP*.065),
		frame*Vector3(0,.58,.52),tint,12.8,7.7,57.0,.60)
	worklight.distance_fade_enabled = true
	worklight.distance_fade_begin = 108.0
	worklight.distance_fade_length = 29.0

static func _box(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
