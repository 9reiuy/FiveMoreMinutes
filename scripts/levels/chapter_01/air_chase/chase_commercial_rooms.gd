extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const TOWERS := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const MARKET := preload("res://scripts/levels/chapter_01/air_chase/chase_market.gd")
const SHOPS := preload("res://scripts/levels/chapter_01/air_chase/chase_shopfronts.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
const STREET_BOUNCE := preload("res://scripts/levels/chapter_01/air_chase/chase_street_bounce.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")

const DINING := TOWERS.CommercialUse.DINING
const EXCHANGE := TOWERS.CommercialUse.EXCHANGE
const WORKSHOP := TOWERS.CommercialUse.WORKSHOP
const INKS := [Color("ffc49c"),Color("f0a492"),Color("a8cddb")]
const TRIM := ["tin_red","tower_bronze","tin_gray"]

static func build(g: SET, market: MARKET, lot: TOWERS.Parcel, sector: int) -> void:
	var span := lot.commercial_span
	var y := lot.commercial_band
	var local := lot.frontage_frame(y.x,lot.along()).translated_local(Vector3((span.x+span.y)*.50,0,0))
	var room := Node3D.new()
	room.name = "CommercialRecessWest" if lot.bank<0.0 else "CommercialRecessEast"
	room.transform = local
	g.root.add_child(room)
	var parts := SET.new(room,g.surfaces)
	var width := span.y-span.x
	var depth := lot.commercial_depth
	var height := y.y-y.x
	var use := lot.commercial_use
	var edge := [.98,.78,.61][use] as float
	_deck(parts,width,depth,edge,use==DINING)
	parts.box("old_mineralwall",Vector3(0,height*.5,-depth+.13),Vector3(width,height-.07,.252))
	for side: float in [-1.0,1.0]:
		var x := side*(width*.5-.19)
		parts.box(TRIM[use],Vector3(x,height*.5,-.14),Vector3(.45,height-.07,.48))
		parts.box("chase_steel",Vector3(x,.247,-.122),Vector3(.49,.44,.55))
		parts.box("tower_bronze",Vector3(x,height-.22,-.133),Vector3(.64,.32,.63))
	match use:
		DINING:
			_dining(parts,market,width,depth,height,sector)
		EXCHANGE:
			_exchange(parts,width,depth,height,sector)
		WORKSHOP:
			_workshop(parts,market,width,depth,height,sector)
	_title(parts,width,height,lot.commercial_name,use)
	parts.flush()

static func _deck(g: SET, w: float, d: float, edge: float, gallery: bool) -> void:
	var plank := Vector3(0,-.19,(edge-d)*.5)
	g.box("signal_steel",plank,Vector3(w,.42,d+edge))
	g.box("arcade_paving",plank+Vector3.UP*.223,Vector3(w,.062,d+edge))
	var lip := Vector3(0,-.202,edge+.038)
	g.box("tower_bronze",lip,Vector3(w,.217,.147))
	var deck_y := .067
	var near := edge-.11
	var end := w*.5-.156
	if gallery:
		var hw := w*.269
		var far := edge+.487
		g.box("chase_steel",Vector3(0,-.18,(edge+far)*.5),Vector3(hw*2.0,.40,far-edge+.17))
		g.box("gallery_tread",Vector3(0,.029,(edge+far)*.5),Vector3(hw*2.0,.075,far-edge+.06))
		g.box("tower_bronze",Vector3(0,-.21,far),Vector3(hw*2.03,.196,.16))
		g.rail(Vector3(-hw,deck_y,far-.056),Vector3(hw,deck_y,far-.056),maxi(2,ceili(hw*.81)))
		for side: float in [-1.0,1.0]:
			g.rail(Vector3(side*hw,deck_y,far-.056),Vector3(side*hw,deck_y,near),1)
			g.rail(Vector3(side*hw,deck_y,near),Vector3(side*end,deck_y,near),2)
	else:
		g.rail(Vector3(-end,deck_y,near),Vector3(end,deck_y,near),maxi(3,ceili(w/2.39)))
	for side: float in [-1.0,1.0]:
		g.rail(Vector3(side*end,deck_y,near),Vector3(side*end,deck_y,-.41),1)
		var near_foot := Vector3(side*end*.72,-1.14,-.13)
		g.rod("chase_steel",near_foot,Vector3(near_foot.x,-.27,near),.34)
		g.box("tower_bronze",near_foot,Vector3(.73,.45,.62))
		var strip := Vector3(side*w*.213,-.285,edge+.122)
		g.box("service_lens" if gallery else "waymark",strip,Vector3(w*.17,.067,.045))

static func _dining(g: SET, market: MARKET, w: float, d: float, h: float, sector: int) -> void:
	var upper := 3.27
	var overhang := -2.29
	var hand := -1.0 if sector==0 else 1.0
	var bridge_floor := Vector3(0,upper-.12,(overhang-d+.20)*.5)
	var front_width := w*.47
	g.box("chase_steel",bridge_floor,Vector3(front_width*2.0,.27,d+overhang-.20))
	g.box("gallery_tread",bridge_floor+Vector3.UP*.158,Vector3(front_width*2.0,.063,d+overhang-.21))
	var upper_rim := Vector3(0,upper-.107,overhang)
	g.box("tower_bronze",upper_rim,Vector3(front_width*2.0,.27,.28))
	var stair_start := Vector3(hand*(front_width-.60),.071,-1.42)
	var upper_stair := _mezzanine_stairs(g,stair_start,hand,upper)
	var opening := upper_stair-hand*.70
	var join := Vector3(opening,upper+.008,(overhang-1.42+.65)*.50)
	g.box("gallery_tread",join-Vector3.UP*.052,Vector3(1.43,.144,1.86))
	var rail_z := overhang+.058
	g.rail(Vector3(-front_width,upper+.076,rail_z),Vector3(opening-.712,upper+.076,rail_z),3)
	g.rail(Vector3(opening+.712,upper+.076,rail_z),Vector3(front_width,upper+.076,rail_z),3)
	g.rail(join+Vector3(-.689,.068,.869),join+Vector3(.689,.068,.869),1)

	for side: float in [-1.0,1.0]:
		var x := side*w*.262
		var counter := Transform3D(Basis.IDENTITY,Vector3(x,.058,-d*.595))
		market.stall(g,counter,Vector2(minf(5.49,w*.312),minf(1.96,d*.33)),0 if side<0.0 else 4,sector*9+6,true)
		var table := Vector3(x,upper+.78,-d*.68)
		g.box("darkwood",table,Vector3(1.49,.14,.92))
		g.rod("plant_oxide",table-Vector3.UP*.69,table-Vector3.UP*.07,.20)
		var window := Vector3(x,upper+1.81,-d+.256)
		g.box("plant_sill",window-Vector3.BACK*.03,Vector3(3.28,1.56,.182))
		for pane: float in [-1.0,1.0]:
			g.piece(g.pane_mesh,"arcade_glass_amber",window+Vector3(pane*.762,0,.091),Vector3(1.41,1.31,1))
		g.box("tower_bronze",window+Vector3(0,-.752,.118),Vector3(3.40,.175,.255))
		for dx: float in [-.564,.564]:
			g.box("plant_oxide",table+Vector3(dx,-.438,.65),Vector3(.43,.21,.49))
			g.rod("tower_bronze",table+Vector3(dx,-.68,.65),table+Vector3(dx,-.49,.65),.090)
		var light := Vector3(x,upper-.253,-d*.522)
		_lamp(g,"KitchenWest" if side<0.0 else "KitchenEast",light,Vector3(x,.91,-d*.61),
			Color("ffc08b"),17.2,9.81,"service_lens")
		var frame_x := side*w*.26
		g.rod("tower_bronze",Vector3(frame_x,upper-.24,-d+.21),
			Vector3(frame_x,upper-.08,overhang-.24),.25)
	market._passersby(g,Vector3(-hand*w*.155,.064,overhang+.73),sector*3+7)
	market._passersby(g,Vector3(hand*w*.101,upper+.079,-d*.762),sector*3+3)
	for step in 5:
		var x := (float(step)-2.0)*w*.154
		var off := h-1.13-float(posmod(step+sector,3))*.32
		var orb := Vector3(x,off,-.38 if step%2==1 else -.94)
		g.rod("signal_steel",Vector3(orb.x,h-.051,orb.z),orb+Vector3.UP*.21,.062)
		g.globe("paper_lantern",orb,Vector3(.53,.66,.54))
	var canopy_lamp := Vector3(0,h-.34,-1.36)
	g.rod("tower_bronze",canopy_lamp+Vector3.UP*.13,canopy_lamp+Vector3.UP*.363,.18)
	_lamp(g,"DiningGalleryLamp",canopy_lamp,Vector3(.44,upper+.52,-d*.52),
		Color("ffc18a"),25.8,13.62,"service_lens")

static func _mezzanine_stairs(g: SET, from: Vector3, side: float, to_y: float) -> float:
	var steps := ceili((to_y-from.y)/.191)
	var stride := .267
	var rise := (to_y-from.y)/float(steps)
	var end := Vector3(from.x-side*float(steps)*stride,to_y,from.z)
	for i in steps:
		var v := from+Vector3(-side*(float(i)+.5)*stride,(float(i)+1.0)*rise,0)
		g.box("gallery_tread",v-Vector3.UP*.083,Vector3(stride+.004,.166,1.37))
		var lip := v+Vector3(-side*(stride*.5-.029),.014,0)
		g.box("plant_sill",lip,Vector3(.058,.023,1.32))
	for flank: float in [-1.0,1.0]:
		var offset := Vector3.BACK*flank*.625
		g.rail(from+offset,end+offset,5)
		g.rod("signal_steel",from+offset-Vector3.UP*.153,end+offset-Vector3.UP*.153,.224)
		var support := from.lerp(end,.63)+offset
		g.rod("chase_steel",support-Vector3.UP*(support.y-.05),support-Vector3.UP*.19,.185)
	return end.x

static func _exchange(g: SET, w: float, d: float, h: float, sector: int) -> void:
	var parts := [-.472,-.336,-.181,.102,.354,.472]
	var fronts := [-d+.43,-d+.65,-2.08,-1.72,-d*.588,-d+.46]
	var gla := "arcade_glass_amber" if sector==3 else "passage_glass_ice"
	for i in range(parts.size()-1):
		var a := Vector3(w*parts[i],0,fronts[i])
		var b := Vector3(w*parts[i+1],0,fronts[i+1])
		var vec := b-a
		var u := vec.normalized()
		var basis := Basis(u,Vector3.UP,u.cross(Vector3.UP))
		var mid := (a+b)*.50
		var width := vec.length()
		var fac := Transform3D(basis,mid)
		g.piece(g.box_mesh,"plant_sill",fac*Vector3(0,1.78,-.045),Vector3(width,3.51,.18),basis)
		g.piece(g.box_mesh,"tower_bronze",fac*Vector3(0,3.692,-.092),Vector3(width+.045,.343,.77),basis)
		g.piece(g.box_mesh,TRIM[EXCHANGE],fac*Vector3(0,.36,.104),Vector3(width-.047,.62,.14),basis)
		var panes := 3 if i==2 else 2
		var pitch := width/float(panes)
		for p in panes:
			var x := (float(p)+.5-float(panes)*.5)*pitch
			var glass := "closed_upper_glass" if i in [0,4] else gla
			g.piece(g.pane_mesh,glass,fac*Vector3(x,1.94,.076),Vector3(pitch-.115,2.49,1),basis)
			g.piece(g.box_mesh,"tower_bronze",fac*Vector3(x+pitch*.503,1.72,.15),Vector3(.141,3.02,.25),basis)
		g.piece(g.box_mesh,"warm_window",fac*Vector3(0,3.45,.366),Vector3(width*.77,.081,.047),basis)
		g.rod("chase_steel",fac*Vector3(0,3.75,-.23),fac*Vector3(0,h-.01,-.23),.16)
	var door := Vector3(-w*.092,.02,-1.916)
	g.box("chase_steel",door+Vector3.UP*1.49,Vector3(1.55,2.94,.26))
	g.piece(g.pane_mesh,gla,door+Vector3(0,1.51,.158),Vector3(1.19,2.41,1))
	g.box("plant_sill",door+Vector3(.48,1.25,.186),Vector3(.075,.58,.115))
	g.box("gallery_tread",door+Vector3(0,.077,.326),Vector3(1.81,.141,.75))
	for side: float in [-1.0,1.0]:
		var x := side*w*.293
		var light := Vector3(x,h-.286,-.91)
		g.rod("tower_bronze",light+Vector3.UP*.14,light+Vector3.UP*.311,.17)
		_lamp(g,"ExchangeWest" if side<0.0 else "ExchangeEast",light,Vector3(x+side*.54,1.89,-2.56),
			INKS[EXCHANGE],24.0,12.6,"service_lens")
		var grill := Vector3(x,4.46,-d+.224)
		g.box("signal_steel",grill,Vector3(w*.26,.78,.29))
		for bay in 4:
			var grille := Vector3((float(bay)-1.5)*w*.061,0,.16)
			g.box("tower_bronze",grill+grille,Vector3(w*.053,.61,.096))
			g.box("warm_window" if sector==3 else "waymark",grill+grille+Vector3.BACK*.067,
				Vector3(w*.039,.079,.044))

static func _workshop(g: SET, market: MARKET, w: float, d: float, h: float, sector: int) -> void:
	var half := w*.5-.59
	var runway := Vector3(0,h-.59,-1.32)
	g.box("chase_steel",runway,Vector3(w-.08,.29,1.15))
	g.box("tower_bronze",runway+Vector3(0,-.174,.448),Vector3(w-.125,.186,.17))
	var pipes := PIPES.for_section(g.root) as PIPES
	for side: float in [-1.0,1.0]:
		var x := side*w*.258
		var station := Vector3(x,.061,-1.48 if side<0.0 else -1.83)
		var frame := Transform3D(Basis.IDENTITY,station)
		SHOPS.build(g,market,frame,minf(5.46,w*.39),3.47,SHOPS.REPAIR if side<0.0 else SHOPS.DISPATCH,sector*5+3,false)
		var gantry := Vector3(x,h-.495,-1.29)
		g.rod("tower_bronze",gantry,gantry+Vector3.UP*.55,.227)
		var feed := Vector3(x,h-1.08,-1.38)
		var diameter := .52 if side<0.0 else .41
		var drop := Vector3(x+side*1.24,h-2.17,-1.38)
		pipes.add_pipe(PackedVector3Array([Vector3(x,h-1.08,-d-.071),
			Vector3(x,h-1.08,-1.97),feed,Vector3(x+side*1.24,h-1.08,-1.38),
			drop]),Transform3D.IDENTITY,g.surfaces.plant_oxide,diameter)
		g.box("signal_steel",drop-Vector3.UP*.064,Vector3(diameter+.45,.41,.62))
		g.box("service_lens",drop+Vector3(0,-.096,.32),Vector3(.31,.09,.043))
		var cuff := Vector3(x,h-.83,-2.67)
		g.rod("plant_sill",cuff-Vector3.UP*.25,cuff+Vector3.UP*.78,.16)
		g.rod("tower_bronze",cuff+Vector3(0,-.25,-.13),cuff+Vector3(0,-.25,.12),diameter+.14)
		var light := Vector3(x,h-.88,-.963)
		_lamp(g,"LatheWest" if side<0.0 else "LatheEast",light,Vector3(x,.98,-1.08),
			INKS[WORKSHOP],19.7,11.3,"waymark")
	pipes.bake()
	for side: float in [-1.0,1.0]:
		g.rod("signal_steel",Vector3(side*half,h-.61,-2.28),Vector3(side*half,h-.04,-.31),.18)

static func _title(g: SET, w: float, h: float, title: String, use: TOWERS.CommercialUse) -> void:
	var size := minf(w*.52,8.37)
	var y := h-.24
	var panel := Vector3(-w*.091,y,.174)
	g.box("signal_steel",panel,Vector3(size,.91,.31))
	g.box(TRIM[use],panel+Vector3.BACK*.175,Vector3(size-.10,.77,.067))
	g.box("service_lens" if use==DINING else "waymark",panel+Vector3(0,-.334,.251),
		Vector3(size*.87,.058,.053))
	STREET_SIGNS.place_face(g,Transform3D(Basis.IDENTITY,panel),Vector3(0,.055,.218),Vector2(size-.22,.62),"h",int(use)+roundi(w))

static func _lamp(g: SET, title: String, from: Vector3, target: Vector3, tint: Color,
		energy: float, reach: float, lens: String) -> void:
	g.box("chase_steel",from+Vector3.UP*.095,Vector3(1.06,.24,.428))
	g.box(lens,from-Vector3.UP*.051,Vector3(.89,.076,.32))
	var light := LIGHTING._wash(g.root,title,from-Vector3.UP*.153,target,tint,energy,reach,47.0,1.04)
	STREET_BOUNCE.mark(light,target,Vector2(7.8,4.2),clampf(energy*.019,.28,.65))
	light.distance_fade_enabled = true
	light.distance_fade_begin = 126.0
	light.distance_fade_length = 37.0
