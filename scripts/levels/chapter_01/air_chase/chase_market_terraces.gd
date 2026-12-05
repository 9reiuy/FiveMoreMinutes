extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const MARKET := preload("res://scripts/levels/chapter_01/air_chase/chase_market.gd")
const HALLS := preload("res://scripts/levels/chapter_01/air_chase/chase_market_halls.gd")
const FRONTAGES := preload("res://scripts/levels/chapter_01/air_chase/chase_frontages.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")

enum Use { COOKSHOPS, REPAIR_YARD, COLD_EXCHANGE }

# District, bank and parcel. Each landing has a raised hall and a small ground-level shop row.
const SITES := {
	Vector3i(1,1,1): [Use.COOKSHOPS,1.52,1.0,"海鱸湯堂"],
	Vector3i(4,1,0): [Use.REPAIR_YARD,2.19,-1.0,"晚班電機"],
	Vector3i(6,-1,0): [Use.COLD_EXCHANGE,1.86,1.0,"潮汐果菜"],
	Vector3i(8,-1,1): [Use.COOKSHOPS,2.38,-1.0,"夜潮食集"],
	Vector3i(11,1,0): [Use.COLD_EXCHANGE,2.57,-1.0,"八層冷藏"],
	Vector3i(13,1,1): [Use.REPAIR_YARD,1.28,1.0,"港灣機務"],
}
const MIN_WIDTH := 14.0
const MIN_DEPTH := 8.5
const FRAMES := ["plant_oxide","signal_steel","tower_bronze"]
const WORK_LIGHTS := [Color("f3b37f"),Color("b1ccdb"),Color("c3d6d0")]
const COUNTERS := [[0,4,0],[3,2,4],[1,4,1]]

static func build(g: SET, market: MARKET, frame: Transform3D, extent: Vector2, site: Vector3i) -> void:
	var plan: Array = SITES[site]
	var use: Use = plan[0]
	var rise: float = plan[1]
	var hand: float = plan[2]
	var court := Node3D.new()
	court.name = "SteppedMarketWest" if site.y<0 else "SteppedMarketEast"
	court.transform = frame
	g.root.add_child(court)
	var parts := SET.new(court,g.surfaces)
	var width := extent.x*.65
	var x := -hand*extent.x*.127
	var front := minf(extent.y-1.95,8.16 if use==Use.COLD_EXCHANGE else 7.73)
	var rear := .55
	var landing := Vector3(x,rise,(front+rear)*.50)
	parts.box("tower_slate",landing-Vector3.UP*(rise*.50+.016),Vector3(width,rise+.044,front-rear))
	parts.box("arcade_paving",landing+Vector3.UP*.026,Vector3(width+.016,.052,front-rear+.028))
	parts.box("roof_flashing",Vector3(x,rise-.175,front+.025),Vector3(width+.042,.247,.088))
	_fascia(parts,x,width,front,rise,use)
	_stair_and_rails(parts,x,width,front,rear,rise,hand)
	_hall(parts,market,x,width,Vector2(rear,front),rise,hand,use,site.x*16+site.z,str(plan[3]))
	_ground_counters(parts,market,extent,hand,use,site.x*19+site.z)
	parts.flush()

static func _fascia(g: SET, x: float, width: float, front: float, rise: float, use: Use) -> void:
	for fraction: float in [-.36,-.10,.22,.40]:
		var pier := Vector3(x+width*fraction,rise*.38,front+.028)
		g.box("tower_limestone",pier,Vector3(.274,rise*.77,.193))
	var inset := Vector3(x-width*.141,rise*.46,front+.038)
	var panel := "market_base" if use==Use.COOKSHOPS else "signal_steel"
	var size := Vector3(minf(3.44,width*.46),rise*.53,.124)
	g.box("plant_sill",inset,size+Vector3(.17,.111,.01))
	g.box(panel,inset+Vector3.BACK*.073,size)
	for band in 3:
		var y := (float(band)-1.0)*size.y*.239
		g.box("tower_bronze",inset+Vector3(0,y,.152),Vector3(size.x*.91,.048,.078))

static func _stair_and_rails(g: SET, x: float, width: float, front: float, rear: float,
		rise: float, hand: float) -> void:
	var edge := x+hand*width*.50
	var z := front-1.18
	var steps := ceili(rise/.192)
	var ratio := rise/float(steps)
	var pitch := .286
	var run := float(steps)*pitch
	var stair_width := 1.62
	for i in steps:
		var y := rise+.052-float(i)*ratio
		var at := Vector3(edge+hand*(float(i)+.5)*pitch,y*.50-.013,z)
		g.box("gallery_tread",at,Vector3(pitch+.002,y+.026,stair_width))
		var nose := Vector3(at.x+hand*(pitch*.5-.034),y+.007,z)
		g.box("tower_bronze",nose,Vector3(.078,.025,stair_width-.13))
		if i==steps-1:
			g.box("market_plinth",nose+Vector3(hand*.348,-y,0),Vector3(.744,.045,stair_width+.17))
	for side: float in [-1.0,1.0]:
		var zs := z+side*(stair_width*.50+.019)
		var start := Vector3(edge,rise+.046,zs)
		var end := Vector3(edge+hand*run,ratio+.045,zs)
		g.rail(start,end,3)
	var rail_y := rise+.06
	var left := Vector3(x-width*.50+.073,rail_y,front-.09)
	var right := Vector3(x+width*.50-.073,rail_y,front-.09)
	g.rail(left,right,maxi(3,roundi(width/2.2)))
	var back := z-stair_width*.50-.11
	g.rail(Vector3(edge-hand*.043,rail_y,rear+.107),Vector3(edge-hand*.043,rail_y,back),2)
	var post := Vector3(edge-hand*.24,rise+.047,z+stair_width*.49)
	g.rod("tower_bronze",post,post+Vector3.UP*2.46,.134)
	var lamp := post+Vector3(hand*.29,2.41,-.151)
	g.rod("signal_steel",post+Vector3.UP*2.36,lamp,.103)
	_fixture(g,"MarketStairLamp",lamp,Vector3(edge+hand*run*.63,rise*.31,z),
		Color("eec090"),9.0,7.5,"service_lens")

static func _hall(g: SET, market: MARKET, x: float, width: float, ends: Vector2, rise: float,
		hand: float, use: Use, seed: int, title: String) -> void:
	var rear := ends.x
	var front := ends.y
	var eave := rise+(3.34 if use==Use.COOKSHOPS else 3.61)
	var frame_finish: String = FRAMES[use]
	var roof := SET.BUILDER.MeshBuilder.new()
	var compact := width<10.0 and use==Use.REPAIR_YARD
	var main_width := width*(.565 if compact else .708)
	var annex_width := width-main_width-width*.008
	var main_x := x-hand*(width-main_width)*.5
	var side_x := x+hand*(width-annex_width)*.5
	var side_front := front-(.76 if use==Use.REPAIR_YARD else 1.05)
	# The narrow service market has a low annexe under the existing cross-canyon duct.
	var side_eave := eave-(1.0 if compact else (.22 if use==Use.REPAIR_YARD else .49))
	_roof(g,roof,main_x,main_width,rear,front,eave,use)
	var lower_span := Vector2(side_x-annex_width*.5,side_x+annex_width*.5)
	var auxiliary := ["canvas_wheat","roof_patch","tin_gray_roof"][use] as String
	HALLS._skin(roof,g.surfaces[auxiliary],lower_span,Vector2(rear-.07,side_front+.143),Vector2(side_eave+.43,side_eave))
	g.box("roof_flashing",Vector3(side_x,side_eave-.058,side_front+.153),Vector3(annex_width+.03,.156,.199))
	var mesh := MeshInstance3D.new()
	mesh.name = "MarketRoof"
	mesh.mesh = roof.bake()
	g.root.add_child(mesh)
	var roof_faces := mesh.mesh.get_faces()
	_columns(g,roof_faces,main_x,main_width,Vector2(rear,front),rise,frame_finish)
	_columns(g,roof_faces,side_x,annex_width,Vector2(rear,side_front),rise,frame_finish)
	var count := 3 if width>=13.5 else 2
	var pitch := (width-.93)/float(count)
	for index in count:
		var shift := pitch*(float(index)+.50-float(count)*.50)
		var counter_edge := side_front if shift*hand>width*.18 else front
		var at := Vector3(x+shift,rise+.053,counter_edge-1.38+.12*float(index%2))
		var stand := Transform3D(Basis.IDENTITY,at)
		market.stall(g,stand,Vector2(pitch-.42,2.02+.17*float(index%2)),COUNTERS[use][index],seed+index,true)
	var beam := Vector3(main_x-width*.032,eave-.311,front-.255)
	var panel_width := minf(main_width*.88,5.78)
	g.box("chase_steel",beam+Vector3.BACK*.04,Vector3(panel_width,.61,.29))
	var lens := "waymark" if use==Use.REPAIR_YARD else "service_lens"
	g.box(lens,beam+Vector3(0,-.269,.203),Vector3(panel_width-.25,.053,.071))
	STREET_SIGNS.place_face(g,Transform3D(Basis.IDENTITY,beam),Vector3(0,.025,.200),Vector2(panel_width-.22,.48),"h",int(use)+seed)
	for side: float in [-1.0,1.0]:
		var side_wing := side==hand
		var fascia := side_front if side_wing else front
		var at := Vector3(x+width*side*.326,(side_eave if side_wing else eave)-.282,
			fascia-.54)
		var mount := Vector3(at.x,rise+2.1,fascia-.24)
		mount.y = _soffit(roof_faces,mount)-.094
		g.rod("signal_steel",at+Vector3.UP*.163,mount,.106)
		var light_name := "MarketAnnexLight" if side_wing else "MarketLandingLight"
		_fixture(g,light_name,at,Vector3(at.x,rise+.33,front-1.65),WORK_LIGHTS[use],20.0,12.0,lens)
	if use==Use.COOKSHOPS:
		for u: float in [-.287,-.182,.215]:
			var at := Vector3(main_x+width*u,eave-.42,front-.115)
			g.rod("iron",at+Vector3.UP*.25,at-Vector3.UP*.14,.044)
			g.globe("paper_lantern",at-Vector3.UP*.276,Vector3(.31,.36,.32))
	var edge := Vector2(main_x-main_width*.5+.14,main_x+main_width*.5-.14)
	var drain := PackedVector3Array([Vector3(edge.x,eave-.151,front+.146),Vector3(edge.y,eave-.197,front+.146),
		Vector3(edge.y,eave-.66,front-.181),Vector3(edge.y,rise+.18,front-.181)])
	FRONTAGES._bent_pipe(g,Transform3D.IDENTITY,drain,"roof_flashing",.155)
	g.root.get_node("ServicePipes").bake()

static func _columns(g: SET, roof: PackedVector3Array, x: float, width: float,
		ends: Vector2, rise: float, finish: String) -> void:
	for z: float in [ends.x+.18,ends.y-.24]:
		# Fit the beams to the actual soffit of each roof profile.
		var seat := _soffit(roof,Vector3(x,rise+2.1,z))
		var height := seat-rise-.033
		for edge: float in [-1.0,1.0]:
			var base := Vector3(x+edge*(width*.50-.15),rise+.042,z)
			g.box("market_base",base+Vector3.UP*.088,Vector3(.43,.191,.46))
			g.box(finish,base+Vector3.UP*height*.50,Vector3(.182,height,.183))
			g.box("tower_bronze",base+Vector3.UP*.279,Vector3(.243,.116,.249))
			var end := base+Vector3.UP*(height-.135)
			g.rod("chase_steel",end-Vector3.UP*.63,end+Vector3.LEFT*.46*edge,.099)
		g.box("signal_steel",Vector3(x,seat-.092,z),Vector3(width-.09,.278,.218))

static func _soffit(roof: PackedVector3Array, at: Vector3) -> float:
	var seat := INF
	for i in range(0,roof.size(),3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(at,Vector3.UP,roof[i],roof[i+1],roof[i+2])
		if hit is Vector3:
			seat = minf(seat,hit.y)
	return seat

static func _roof(g: SET, mesh: SET.BUILDER.MeshBuilder, x: float, width: float,
		rear: float, front: float, eave: float, use: Use) -> void:
	var span := Vector2(x-width*.50-.103,x+width*.50+.103)
	var line := Vector2(rear-.083,front+.12)
	match use:
		Use.COOKSHOPS:
			var crest := lerpf(line.x,line.y,.435)
			var upper := eave+1.18
			HALLS._skin(mesh,g.surfaces.roof_roll,span,Vector2(line.x,crest),Vector2(eave+.03,upper))
			HALLS._skin(mesh,g.surfaces.tin_red_roof,span,Vector2(crest,line.y),Vector2(upper,eave))
			g.box("roof_flashing",Vector3(x,upper+.011,crest),Vector3(width+.26,.117,.285))
			var plinth := Vector3(x-width*.303,eave+.68,lerpf(crest,line.y,.28))
			HALLS._extract(g,Transform3D.IDENTITY,plinth,.41)
		Use.REPAIR_YARD:
			for bay in 3:
				var a := lerpf(line.x,line.y,float(bay)/3.0)
				var b := lerpf(line.x,line.y,float(bay+1)/3.0)
				var ridge := lerpf(a,b,.794)
				var peak := eave+(1.31 if bay==1 else 1.0)
				var alloy: Material = g.surfaces.tin_gray_roof if bay!=1 else g.surfaces.roof_zinc
				HALLS._skin(mesh,alloy,span,Vector2(a,ridge),Vector2(eave,peak))
				HALLS._skin(mesh,g.surfaces.passage_glass_ice,span,Vector2(ridge,b),Vector2(peak,eave+.015))
				g.box("roof_flashing",Vector3(x,peak+.011,ridge),Vector3(width+.235,.137,.211))
				for post: float in [-.34,-.08,.18,.37]:
					var start := Vector3(x+post*width,peak-.09,ridge+.014)
					var end := Vector3(start.x,eave+.07,b+.013)
					g.rod("chase_steel",start,end,.105)
		Use.COLD_EXCHANGE:
			const PANELS := 7
			for panel in PANELS:
				var a := float(panel)/PANELS
				var b := float(panel+1)/PANELS
				var heights := Vector2(eave+1.47*sin(a*PI),eave+1.47*sin(b*PI))
				var depths := Vector2(lerpf(line.x,line.y,a),lerpf(line.x,line.y,b))
				var finish := "roof_zinc" if panel in [0,2,3,6] else "tin_teal_roof"
				HALLS._skin(mesh,g.surfaces[finish],span,depths,heights)
				g.box("roof_flashing",Vector3(x,heights.y+.02,depths.y),Vector3(width+.24,.112,.17))
			var y := eave+1.15
			var stack := Vector3(x+width*.291,y,lerpf(line.x,line.y,.31))
			g.box("tower_bronze",stack+Vector3.UP*.363,Vector3(1.62,.83,.93))
			g.box("roof_flashing",stack+Vector3.UP*.805,Vector3(1.77,.19,1.06))
			for vent in 4:
				var v := -.54+float(vent)*.35
				g.box("plant_sill",stack+Vector3(v,.37,.487),Vector3(.185,.46,.062))

static func _ground_counters(g: SET, market: MARKET, extent: Vector2, hand: float,
		use: Use, seed: int) -> void:
	var width := minf(4.66,extent.x*.248)
	var x := extent.x*.352*hand
	var station := Vector3(x,.007,1.96)
	var frame := Transform3D(Basis.IDENTITY,station)
	var kind := 2 if use==Use.REPAIR_YARD else 0
	market.stall(g,frame,Vector2(width,1.64),kind,seed)
	MARKET._bank_stall_light(g,frame,width,kind,seed)
	var front := Transform3D(Basis.IDENTITY,Vector3(x-.24*hand,.006,4.01))
	market._produce(g,front,Vector2(width*.89,1.43),seed+1)
	var loadout := Vector3(x+hand*width*.31,.267,2.82)
	g.box("market_crate",loadout,Vector3(.73,.53,.64))
	g.box("market_crate",loadout+Vector3(-hand*.08,.424,.093),Vector3(.57,.31,.45))

static func _fixture(g: SET, title: String, from: Vector3, to: Vector3, color: Color,
		energy: float, radius: float, lens: String) -> void:
	g.box("signal_steel",from+Vector3.UP*.094,Vector3(.83,.19,.33))
	g.box(lens,from,Vector3(.674,.068,.261))
	var light := LIGHTING._wash(g.root,title,from-Vector3.UP*.08,to,color,energy,radius,49.0,.82)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 103.0
	light.distance_fade_length = 36.0
