extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const BEAMS := preload("res://scripts/levels/chapter_01/air_chase/chase_landmark_bridges.gd")
const PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")

enum { MARKET_HALL, TRANSFER_HALL, WORKS }
const SITES := {0:MARKET_HALL, 7:TRANSFER_HALL, 9:WORKS, 13:MARKET_HALL}
const STREET := -8.55
const LANDING := -.68
const DEEP_FOOTING := -132.0
const WALK_WIDTH := 2.14
const MOUTH_LIP := .40

class Concourse:
	var frame: Transform3D
	var width: float
	var depth: float
	var bank: float

	func entrance() -> Vector3:
		return frame*Vector3(0,STREET+.026,MOUTH_LIP-.078)

	func far_landing() -> Vector3:
		return frame*Vector3(0,LANDING+.025,-depth+.15)

	func outer_edge() -> float:
		return (frame*Vector3(0,0,-depth)).x*bank+absf(frame.basis.x.x)*(width*.50+.58)

static func survey(gap: Vector2, outer_wall: float, bank: float, sector: int) -> Concourse:
	var opening := Concourse.new()
	var span := gap.y-gap.x
	opening.width = clampf(span*(.467 if sector!=13 else .481),8.4,10.5)
	opening.depth = clampf(span*.63,12.3,14.5)
	opening.bank = bank
	var tangent := Vector3(bank*.846,0,-.533).normalized()
	var approach := Basis.looking_at(-tangent,Vector3.UP,true)
	var address := (gap.x+gap.y)*.50+opening.depth*tangent.z*.50
	opening.frame = Transform3D(approach,Vector3(bank*(outer_wall+2.05),0,-address))
	return opening

static func build(g: SET, shell: Mesh, opening: Concourse, sector: int, finish: String) -> void:
	var root := Node3D.new()
	root.name = "AngledSideConcourse"
	root.transform = opening.frame
	g.root.add_child(root)
	var parts := SET.new(root,g.surfaces)
	var use: int = SITES[sector]
	var width := opening.width
	var depth := opening.depth
	var roof := 17.86+float(sector%4)*1.03
	var side := -opening.bank
	var lane := side*(width*.276-WALK_WIDTH*.55)
	_structure(parts,shell,width,depth,roof,side,finish)
	_stairs(parts,lane,depth,width)
	_frontage(parts,use,width,depth,side,roof,sector)
	_inner_rooms(parts,use,width,depth,side,sector)
	_practicals(parts,use,width,depth,side,roof)
	var network := root.get_node_or_null("ServicePipes") as PIPES
	if network!=null:
		network.bake()
	parts.flush()

static func _structure(g: SET, shell: Mesh, width: float, depth: float, roof: float,
		hand: float, finish: String) -> void:
	var middle := -depth*.50
	for sign: float in [-1.0,1.0]:
		var x := sign*width*.389
		var pier := Vector3(x,(DEEP_FOOTING+STREET-.24)*.50,middle)
		g.piece(shell,"tower_slate",pier,Vector3(width*.259,STREET-.24-DEEP_FOOTING,depth*.814))
		var core_w := width*(.224 if sign==hand else .207)
		var at := Vector3(sign*(width-core_w)*.5,(STREET+roof)*.50,middle)
		if sign==hand:
			g.box(finish,at,Vector3(core_w,roof-STREET,depth))
		else:
			_open_side(g,at.x,core_w,width,depth,roof,sign,finish)
		for edge: float in [-depth+.29,-.33]:
			g.box("chase_steel",Vector3(at.x,at.y,edge),Vector3(core_w+.25,roof-STREET,.68))
			g.box("tower_bronze",Vector3(at.x,roof-.61,edge),Vector3(core_w+.37,.88,.94))
		for height: float in [-4.39,5.42,roof-1.98]:
			g.box("tower_bronze",Vector3(at.x,height,middle),Vector3(core_w+.17,.36,depth+.11))

	g.box("signal_steel",Vector3(0,STREET-.305,middle+MOUTH_LIP*.50),Vector3(width+.26,.65,depth+MOUTH_LIP+.35))
	g.box("arcade_paving",Vector3(0,STREET+.027,middle+.20),Vector3(width-.18,.091,depth+.37))
	g.box("tower_bronze",Vector3(0,roof-.21,middle),Vector3(width+.44,.91,depth+.49))
	g.box("roof_roll",Vector3(0,roof+.32,middle),Vector3(width+.52,.18,depth+.53))
	var shoulder := roof+22.10
	var tower := Vector3(hand*width*.122,(roof+shoulder)*.50,middle-depth*.100)
	g.piece(shell,finish,tower,Vector3(width*.759,shoulder-roof+.16,depth*.764))
	g.box("roof_zinc",Vector3(tower.x,shoulder+.048,tower.z),Vector3(width*.79,.29,depth*.798))
	var cap := Vector3(hand*width*.217,shoulder+7.27,middle-depth*.152)
	g.piece(shell,"tower_slate",cap,Vector3(width*.563,14.54,depth*.633))
	g.box("roof_flashing",cap+Vector3.UP*7.31,Vector3(width*.59,.27,depth*.67))
	for tier in 5:
		var at := Vector3(tower.x,roof+2.92+float(tier)*3.37,tower.z+depth*.382+.027)
		g.box("tower_bronze",at-Vector3.UP*.41,Vector3(width*.633,.29,.43))
		for bay in 4:
			var x := float(bay-1.5)*width*.153
			g.piece(g.pane_mesh,"upper_glass_ice" if tier%2==0 else "passage_glass_amber",
				at+Vector3(x,.38,.08),Vector3(width*.122,1.31,1.0),Basis.IDENTITY)

static func _open_side(g: SET, x: float, core_w: float, width: float, depth: float,
		roof: float, side: float, finish: String) -> void:
	var soffit := roof-3.48
	g.box(finish,Vector3(x,(soffit+roof)*.5,-depth*.50),Vector3(core_w,roof-soffit,depth))
	for anchor: float in [.054,.537,.944]:
		var z := -depth*anchor
		var pier := Vector3(x,(STREET+soffit)*.50,z)
		g.box(finish,pier,Vector3(core_w,soffit-STREET,1.28 if anchor==.537 else 1.56))
		g.box("tower_bronze",Vector3(x,LANDING-.58,z),Vector3(core_w+.20,.79,1.75))
		g.box("signal_steel",Vector3(x,soffit-.27,z),Vector3(core_w+.15,.68,1.69))
		var truss := Vector3(x,soffit-.62,z)
		var toe := truss+Vector3(0,-2.43,-1.36 if anchor<.8 else 1.36)
		BEAMS._beam(g,"chase_steel",truss,toe,.43,.44)
	var loft := Vector3(side*width*.372,LANDING,-depth*.54)
	var run := depth*.81
	g.box("signal_steel",loft-Vector3.UP*.227,Vector3(1.87,.44,run+.18))
	g.box("gallery_tread",loft+Vector3.UP*.034,Vector3(1.80,.070,run))
	for rail: float in [-.842,.842]:
		var a := loft+Vector3(rail,.074,run*.50-.12)
		var b := loft+Vector3(rail,.074,-run*.50+.12)
		if rail*side<0.0:
			b.z = maxf(b.z,-depth+2.56)
		g.rail(a,b,maxi(3,roundi(run/2.56)))
	var end := loft+Vector3(0,.075,run*.50-.08)
	g.rail(end-Vector3.RIGHT*.84,end+Vector3.RIGHT*.84,2)
	for depth_fraction: float in [.26,.76]:
		var at := Vector3(loft.x+side*.84,LANDING-.31,-depth*depth_fraction)
		g.box("tower_bronze",at,Vector3(.27,.38,2.18))
		g.box("service_lens",at+Vector3.RIGHT*side*.160,Vector3(.065,.102,1.76))
	var spot := Vector3(x+side*(core_w*.50+.046),LANDING+.09,-depth*.535)
	var top := spot+Vector3.UP*3.68
	g.rod("tower_bronze",spot,top,.19)
	g.box("chase_steel",top+Vector3.RIGHT*side*.44,Vector3(1.02,.36,.60))
	g.box("service_lens",top+Vector3(side*.61,-.19,0),Vector3(.54,.067,.43))
	var light := LIGHTING._wash(g.root,"SideGalleryLight",top+Vector3(side*.61,-.31,0),
		Vector3(-side*width*.217,STREET+.46,-depth*.30),Color("f0b889"),24.0,22.0,45.0,1.20)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 128.0
	light.distance_fade_length = 40.0

static func _stairs(g: SET, lane: float, depth: float, width: float) -> void:
	var stair_start := -1.32
	var stair_end := -depth+2.43
	var rise := LANDING-STREET
	var count := ceili(rise/.188)
	var tread := (stair_start-stair_end)/count
	for i in count:
		var y := STREET+rise*float(i+1)/count
		var z := stair_start-(float(i)+.50)*tread
		g.box("gallery_tread",Vector3(lane,y-.219,z),Vector3(WALK_WIDTH,.437,tread+.018))
		if i%5==0:
			g.box("plant_sill",Vector3(lane,y+.021,z+tread*.32),Vector3(WALK_WIDTH-.156,.032,.089))
	var left := Vector3(lane,STREET-.21,stair_start)
	var right := Vector3(lane,LANDING-.21,stair_end)
	for edge: float in [-WALK_WIDTH*.48,WALK_WIDTH*.48]:
		var rim := Vector3.RIGHT*edge
		g.rail(left+rim+Vector3.UP*.251,right+rim+Vector3.UP*.251,9)
		BEAMS._beam(g,"tower_bronze",left+rim-Vector3.UP*.27,right+rim-Vector3.UP*.27,.31,.42)
	var loft := Vector3(0,LANDING,-depth+1.24)
	g.box("signal_steel",loft-Vector3.UP*.239,Vector3(width*.69,.476,2.49))
	g.box("gallery_tread",loft+Vector3.UP*.031,Vector3(width*.68,.068,2.53))
	for side: float in [-1.0,1.0]:
		var seat := Vector3(side*width*.399,LANDING-2.38,loft.z-.21)
		BEAMS._beam(g,"chase_steel",seat,loft+Vector3(side*width*.215,-.31,0),.34,.46)
	var front := loft+Vector3.BACK*1.19
	var rail_start := front-Vector3.RIGHT*width*.327
	var rail_end := front+Vector3.RIGHT*width*.327
	if lane>0.0:
		g.rail(rail_start,Vector3(lane-WALK_WIDTH*.50-.05,front.y,front.z),2)
	else:
		g.rail(Vector3(lane+WALK_WIDTH*.50+.05,front.y,front.z),rail_end,2)
	for flank: float in [-1.0,1.0]:
		var rim := Vector3(flank*width*.318,STREET+.071,-depth+.23)
		g.rail(rim,Vector3(0,STREET+.071,rim.z),2)

static func _frontage(g: SET, use: int, width: float, depth: float, hand: float,
		roof: float, sector: int) -> void:
	var fascia := Vector3(0,roof-2.10,.09)
	g.box("signal_steel",fascia,Vector3(width+.36,2.83,.61))
	g.box("tower_bronze",fascia+Vector3(0,-1.58,.43),Vector3(width+.57,.37,1.17))
	var x := -hand*(width*.281-.45)
	var color := "service_lens" if use!=WORKS else "waymark"
	var nameplate := fascia+Vector3(x,0,.38)
	g.box("plant_sill",nameplate,Vector3(width*.441,1.46,.21))
	STREET_SIGNS.place_face(g,Transform3D(Basis.IDENTITY,nameplate),Vector3(0,0,.115),Vector2(width*.42,1.34),"h",int(use)+sector)
	for style: float in [-1.0,1.0]:
		var column := Vector3(style*width*.397,3.82,.158)
		g.box("plant_sill",column,Vector3(.53,roof+4.3,.88))
		for y: float in [-3.41,4.47,10.38]:
			g.box("tower_bronze",Vector3(column.x,y,.229),Vector3(.79,.37,1.15))
			g.box(color,Vector3(column.x,y-.215,.831),Vector3(.39,.116,.073))
	var bench := Vector3(x,STREET+.72,-depth*.304)
	match use:
		MARKET_HALL:
			var skin := "tin_red" if sector==0 else "tin_ochre"
			g.box(skin,bench,Vector3(1.14,1.41,depth*.37))
			g.box("tower_bronze",bench+Vector3.UP*.779,Vector3(1.32,.16,depth*.38))
			for shelf in 5:
				var sample := bench+Vector3(hand*.19,.99,-depth*.13+float(shelf)*depth*.061)
				g.box("warm_window",sample,Vector3(.38,.41,.42))
				g.box("signal_steel",sample+Vector3.UP*.23,Vector3(.46,.09,.61))
			var cover := bench+Vector3(hand*.43,2.32,-.16)
			g.piece(g.box_mesh,"roof_zinc",cover,Vector3(1.94,.18,depth*.41),
				Basis(Vector3.BACK,hand*.113))
		TRANSFER_HALL:
			var ticket := bench+Vector3(-hand*.12,.66,.73)
			g.box("plant_enamel",ticket,Vector3(1.43,2.62,2.17))
			g.box("signal_steel",ticket+Vector3(hand*.71,.64,.07),Vector3(.17,.94,1.18))
			g.box("waymark",ticket+Vector3(hand*.811,.64,.07),Vector3(.079,.64,.84))
			g.box("tower_bronze",bench+Vector3(0,-.13,-2.51),Vector3(1.36,.25,1.68))
		WORKS:
			var network := PIPES.for_section(g.root) as PIPES
			var from := Vector3(-hand*(width*.281-.60),STREET+5.7,-1.18)
			var to := Vector3(from.x,from.y,-depth+.84)
			var span := Vector3(hand*width*.145,0,0)
			network.add_pipe(PackedVector3Array([from-span,from, to, to-Vector3.UP*5.54,to-span-Vector3.UP*5.54]),
				Transform3D.IDENTITY,g.surfaces.signal_steel,1.11)
			for t: float in [.20,.49,.72]:
				var collar := from.lerp(to,t)
				g.rod("tower_bronze",collar-Vector3.BACK*.144,collar+Vector3.BACK*.144,1.29)
				g.rod("plant_sill",collar,collar-span,.27)
			var rack := bench+Vector3(0,.69,-.02)
			g.box("signal_steel",rack,Vector3(1.31,2.76,2.14))
			for louver in 5:
				g.box("plant_sill",rack+Vector3(hand*.729,-.78+.29*float(louver),0),Vector3(.11,.106,1.73))

static func _inner_rooms(g: SET, use: int, width: float, depth: float, hand: float, sector: int) -> void:
	var wall := Transform3D(Basis(Vector3.UP,-hand*PI*.50),Vector3(hand*width*.276,0,-depth*.50))
	var bay := depth*.27
	for floor_y: float in [-3.17,4.29]:
		var band := Vector3(0,floor_y-1.29,.063)
		g.piece(g.box_mesh,"tower_bronze",wall*band,Vector3(depth*.87,.31,.16),wall.basis)
		for slot in 3:
			var face := Vector3(float(slot-1)*bay,floor_y,.045)
			g.piece(g.box_mesh,"signal_steel",wall*face,Vector3(bay-.21,2.42,.102),wall.basis)
			if use==WORKS and slot!=2:
				for vane in 5:
					var louver := face+Vector3(0,(float(vane)-2.0)*.36,.073)
					g.piece(g.box_mesh,"plant_sill",wall*louver,Vector3(bay-.44,.16,.055),wall.basis)
			else:
				var warm := use==MARKET_HALL and (slot+sector)%3!=1
				var glass := "passage_glass_amber" if warm else "upper_glass_ice"
				g.piece(g.pane_mesh,glass,wall*(face+Vector3.BACK*.060),
					Vector3(bay-.51,1.85,1.0),wall.basis)
				g.piece(g.box_mesh,"chase_steel",wall*(face+Vector3.BACK*.112),
					Vector3(.104,1.99,.078),wall.basis)
			var lip := face+Vector3(0,-1.01,.104)
			g.piece(g.box_mesh,"plant_sill",wall*lip,Vector3(bay-.32,.12,.19),wall.basis)

static func _practicals(g: SET, use: int, width: float, depth: float, hand: float, roof: float) -> void:
	var at := Vector3(-hand*width*.243,roof-3.96,.287)
	var pin := at+Vector3.UP*.23
	g.box("tower_bronze",pin,Vector3(1.41,.43,.91))
	g.box("service_lens",at-Vector3.UP*.083,Vector3(1.12,.091,.62))
	var upper := LIGHTING._wash(g.root,"ConcoursePortalLight",at-Vector3.UP*.195,
		Vector3(hand*width*.40,1.21,-1.36),Color("efb782") if use!=WORKS else Color("a1c7e6"),
		35.0,27.0,38.0,.99)
	var rear := Vector3(hand*width*.281,LANDING-.34,-depth+1.7)
	g.box("signal_steel",rear,Vector3(.79,.28,1.32))
	g.box("waymark",rear-Vector3.UP*.162,Vector3(.59,.091,.98))
	var back := LIGHTING._wash(g.root,"ConcourseLandingLight",rear-Vector3.UP*.232,
		Vector3(-hand*width*.28,STREET+.2,-depth*.49),Color("93b9d7"),29.0,20.0,49.0,.84)
	var near := Vector3(-hand*width*.398,STREET+3.0,-depth*.38)
	g.box("plant_sill",near,Vector3(.88,.29,.73))
	g.box("service_lens",near-Vector3.UP*.161,Vector3(.72,.061,.55))
	var local := LIGHTING._wash(g.root,"ConcourseLocalLight",near-Vector3.UP*.245,
		Vector3(-hand*width*.18,STREET+.56,near.z-1.53),Color("f6c093"),16.0,9.8,58.0,.55)
	for lamp: SpotLight3D in [upper,back,local]:
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 134.0
		lamp.distance_fade_length = 38.0
