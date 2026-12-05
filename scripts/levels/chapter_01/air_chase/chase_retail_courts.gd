extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const TOWERS := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const SHOPS := preload("res://scripts/levels/chapter_01/air_chase/chase_shopfronts.gd")
const MARKET := preload("res://scripts/levels/chapter_01/air_chase/chase_market.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")

const USES := TOWERS.RetailUse
const TENANTS := {
	0:"潮汐食集", 1:"FOG CANTEEN", 2:"BOBINA", 3:"港霧茶房", 4:"北岸機修", 6:"夜渡茶社",
	7:"宵待喫茶", 8:"屋台横丁", 9:"第九修理所", 11:"MERCADO ALTO", 13:"BARRIO 13",
}
const TRIM := ["tin_red","chase_steel","plant_oxide"]
const LENS := ["ad_coral","waymark","service_lens"]
const LIGHT := [Color("ffc088"),Color("add2e4"),Color("f5b782")]

static func street(g: SET, market: MARKET, frame: Transform3D, width: float, height: float,
		deck_edge: float, use: TOWERS.RetailUse, sector: int, seed: int) -> void:
	var clear := width-.84
	var share: float = [.56,.68,.43][use]
	var lead: int = [SHOPS.COOKSHOP,SHOPS.REPAIR,SHOPS.TEAHOUSE][use]
	var second: int = [SHOPS.PROVISIONS,SHOPS.DISPATCH,SHOPS.COOKSHOP][use]
	SHOPS.build(g,market,frame.translated_local(Vector3(-clear*(1.0-share)*.50,0,.20)),
		clear*share-.34,height,lead,seed*103,true)
	SHOPS.build(g,market,frame.translated_local(Vector3(clear*share*.50,0,-.17)),
		clear*(1.0-share)-.34,height-.31,second,seed*103+1,false)
	var mullion := clear*(share-.50)
	_box(g,frame,"tower_slate",Vector3(mullion,height*.50,-.96),Vector3(.44,height,.76))
	var upper_floor := TOWERS.UPPER_ARCADE.x-TOWERS.STREET_LEVEL
	for side: float in [-1.0,1.0]:
		var jamb := Vector3(side*(width*.50-.136),upper_floor*.50,-.37)
		_box(g,frame,"tower_bronze",jamb,Vector3(.32,upper_floor-.073,.70))
		_box(g,frame,"plant_sill",Vector3(jamb.x,.27,jamb.z),Vector3(.46,.48,.83))
		_box(g,frame,"chase_steel",Vector3(jamb.x,upper_floor-.43,jamb.z),Vector3(.50,.55,.77))
		var conduit := jamb.x-side*.27
		g.rod("plant_oxide",frame*Vector3(conduit,.29,-.40),frame*Vector3(conduit,upper_floor+.44,-.39),.116)
		for y: float in [1.11,4.07,6.91]:
			_box(g,frame,"plant_sill",Vector3(conduit,y,-.36),Vector3(.19,.21,.29))
	var visor := Vector3(0,4.56,.14)
	var reach := clear*.91
	match use:
		USES.CANTEEN:
			# The hot counter and the pickup window have separate roofs and light levels.
			visor += Vector3(-clear*.165,.25,.08)
			reach = clear*.63
			var skirt := frame.translated_local(visor)
			skirt.basis *= Basis(Vector3.RIGHT,.195)
			_box(g,skirt,"roof_zinc",Vector3(0,0,-.43),Vector3(reach,.24,3.26))
			_box(g,skirt,"tin_red",Vector3(0,-.12,1.18),Vector3(reach+.11,.57,.23))
			_box(g,skirt,"service_lens",Vector3(0,-.34,1.299),Vector3(reach*.967,.059,.046))
			for x: float in [-.385,-.141,.14,.384]:
				_box(g,skirt,"plant_sill",Vector3(reach*x,.125,-.41),Vector3(.073,.098,3.22))
				_pendant(g,skirt,Vector3(reach*x,-.222,1.07),.34)
			for x: float in [-reach*.435,reach*.435]:
				g.rod("signal_steel",frame*Vector3(visor.x+x,6.32,-2.90),skirt*Vector3(x,.103,.86),.137)
			var hatch := frame.translated_local(Vector3(clear*.31,3.84,-.60))
			hatch.basis *= Basis(Vector3.RIGHT,.08)
			_box(g,hatch,"roof_flashing",Vector3.ZERO,Vector3(clear*.312,.20,2.45))
			_box(g,hatch,"warm_window",Vector3(0,-.13,.98),Vector3(clear*.262,.067,.14))
		USES.WORKSHOP:
			visor += Vector3(-clear*.14,1.13,-.18)
			reach = clear*.72
			_workshop_gantry(g,frame,width,clear,sector)
		USES.TEA_PAVILION:
			_tea_eaves(g,frame,clear)
			reach = clear*.56
			visor += Vector3(clear*.168,.50,-.02)
	var board := visor+Vector3(0,.22,1.235 if use==USES.CANTEEN else .86)
	var title: String = TENANTS[sector]
	var sign_width := minf(reach*.83,7.35)
	var skin: String = TRIM[use]
	var lens: String = LENS[use]
	var tint: Color = LIGHT[use]
	_box(g,frame,"signal_steel",board,Vector3(sign_width,.91,.225))
	for side: float in [-1.0,1.0]:
		var mount := board+Vector3(side*sign_width*.34,-.27,-.20)
		_box(g,frame,"plant_sill",mount,Vector3(.19,.28,.39))
		if use==USES.TEA_PAVILION:
			g.rod("signal_steel",frame*Vector3(mount.x,6.27,-2.90),frame*mount,.111)
	_box(g,frame,skin,board+Vector3.BACK*.127,Vector3(sign_width-.11,.75,.065))
	_box(g,frame,lens,board+Vector3(0,-.422,.156),Vector3(sign_width-.09,.053,.054))
	STREET_SIGNS.place_face(g,frame,board+Vector3(0,.035,.168),Vector2(sign_width-.18,.68),"h",int(use)+sector)
	var source := visor+Vector3(-reach*.20,-.24,.52)
	if use==USES.TEA_PAVILION:
		source = Vector3(clear*.244,4.13,.74)
	elif use==USES.WORKSHOP:
		source = Vector3(-clear*.194,4.98,.48)
	_eave_lights(g,frame,source,reach,deck_edge,use,tint)
	var air := LIGHTING._fog(g.root,"RetailCourtAir",frame*Vector3(0,3.66,.16),
		Vector3(clear,7.11,5.30),.023,Color("c1bec1"),Color.BLACK,Vector3(.49,.36,.51),.10)
	air.basis = frame.basis
	(air.material as ShaderMaterial).set_shader_parameter(&"world_repeat_z",MARKET.CITY_ROUTE.LOOP_LENGTH)

static func _eave_lights(g: SET, frame: Transform3D, source: Vector3, span: float,
		deck_edge: float, use: TOWERS.RetailUse, tint: Color) -> void:
	var public_room := use!=USES.WORKSHOP
	var fixture_width := span*(.48 if public_room else .32)
	_box(g,frame,"plant_sill",source+Vector3.UP*.053,Vector3(fixture_width,.134,.30))
	if public_room:
		for index in 2:
			var inner := index==0
			var lens := source+Vector3.RIGHT*fixture_width*(-.26 if inner else .26)
			_box(g,frame,"service_lens",lens,Vector3(fixture_width*.432,.056,.23))
			var target := Vector3(source.x+span*(.045 if inner else .46),
				1.07 if inner else .056, -.56 if inner else deck_edge-.26)
			var label := "RetailCourtInterior" if inner else "RetailCourtApron"
			var lamp := LIGHTING._wash(g.root,label,frame*(lens-Vector3.UP*.081),
				frame*target,tint if inner else tint.lerp(Color("ffd8aa"),.31),
				27.8 if inner else 32.6,10.45,55.0 if inner else 57.0,.84 if inner else 1.08)
			_eave_falloff(lamp,111.0,36.0,1.24)
	else:
		_box(g,frame,"waymark",source,Vector3(fixture_width*.91,.050,.23))
		var target := Vector3(source.x+span*.15,1.12,.49)
		var lamp := LIGHTING._wash(g.root,"RetailCourtWash",frame*(source-Vector3.UP*.095),
			frame*target,tint,23.6,9.35,48.0,.68)
		_eave_falloff(lamp,89.0,30.0,1.41)

static func _eave_falloff(light: SpotLight3D, distance: float, transition: float, attenuation: float) -> void:
	light.distance_fade_enabled = true
	light.distance_fade_begin = distance
	light.distance_fade_length = transition
	light.spot_attenuation = attenuation

static func _workshop_gantry(g: SET, frame: Transform3D, width: float, clear: float, sector: int) -> void:
	var beam := Vector3(0,5.24,.47)
	_box(g,frame,"signal_steel",beam,Vector3(width-.12,.44,.91))
	for flange: float in [-.238,.238]:
		_box(g,frame,"plant_sill",beam+Vector3.UP*flange,Vector3(width-.05,.112,1.04))
	for side: float in [-1.0,1.0]:
		var mount := beam+Vector3(side*(width*.50-.28),0,0)
		_box(g,frame,"tower_bronze",mount,Vector3(.53,.67,1.12))
		g.rod("chase_steel",frame*(mount+Vector3(0,.09,-.08)),
			frame*Vector3(mount.x,6.73,-2.91),.206)
	var carriage := beam+Vector3(-clear*(.30 if sector%2==0 else .17),-.36,.10)
	_box(g,frame,"tin_ochre",carriage,Vector3(1.28,.57,.91))
	_box(g,frame,"plant_sill",carriage+Vector3(0,-.245,0),Vector3(1.34,.11,.97))
	for shoe: float in [-.45,.45]:
		_box(g,frame,"warm_window",carriage+Vector3(shoe,-.055,.471),Vector3(.17,.098,.037))
		g.rod("signal_steel",frame*(carriage+Vector3(shoe*.55,-.22,.03)),
			frame*(carriage+Vector3(shoe*.24,-1.32,.03)),.055)
	_box(g,frame,"plant_oxide",carriage+Vector3(0,-1.36,.04),Vector3(.55,.23,.29))
	var x := clear*.323
	var vent := Vector3(x,6.52,-2.18)
	_box(g,frame,"chase_steel",vent,Vector3(2.51,1.77,1.41))
	_box(g,frame,"tin_gray",vent+Vector3.BACK*.728,Vector3(2.21,1.49,.12))
	for slat in 6:
		_box(g,frame,"plant_sill",vent+Vector3(0,-.566+float(slat)*.204,.805),Vector3(2.16,.091,.20))
	var piping := PIPES.for_section(g.root) as PIPES
	for offset: float in [-.62,.53]:
		var riser := x+offset
		var lower := 3.47+offset*.55
		piping.add_pipe(PackedVector3Array([Vector3(riser,lower,-2.91),Vector3(riser,lower,-.99),
			Vector3(riser,6.19,-.99),Vector3(riser,6.19,-2.18)]),frame,g.surfaces.plant_oxide,.41)
		for y: float in [lower,6.19]:
			var flange := frame*Vector3(riser,y,-2.51)
			g.rod("plant_sill",flange,flange+frame.basis.z*.17,.53)

static func _tea_eaves(g: SET, frame: Transform3D, clear: float) -> void:
	for side: float in [-1.0,1.0]:
		var span := clear*(.364 if side<0.0 else .533)
		var eave := Vector3(side*clear*.244,4.31+side*.27,-.18)
		var roof := frame.translated_local(eave)
		roof.basis *= Basis(Vector3.RIGHT,.27+side*.061)
		_box(g,roof,"tin_red_roof" if side>0.0 else "roof_zinc",Vector3(0,0,-.48),Vector3(span,.158,2.81))
		var lip := roof.translated_local(Vector3(0,-.019,1.17))
		lip.basis *= Basis(Vector3.RIGHT,-.39)
		_box(g,lip,"roof_flashing",Vector3.ZERO,Vector3(span+.13,.16,.57))
		_box(g,lip,"plant_oxide",Vector3(0,-.022,.32),Vector3(span+.19,.201,.14))
		for offset: float in [-.388,-.12,.147,.401]:
			var x := span*offset
			_box(g,roof,"plant_sill",Vector3(x,.087,-.38),Vector3(.097,.082,2.68))
			_pendant(g,lip,Vector3(x,-.097,.11),.40 if offset>0.0 else .31)
		for x: float in [-span*.40,span*.40]:
			g.rod("chase_steel",frame*Vector3(eave.x+x,5.97+side*.18,-2.91),
				roof*Vector3(x,.078,.80),.158)

static func balcony(g: SET, market: MARKET, frame: Transform3D, width: float, use: TOWERS.RetailUse, seed: int) -> void:
	var back := -2.22
	var trim: String = TRIM[use]
	var clear := width-.69
	_box(g,frame,"old_sootwall",Vector3(0,1.93,-2.73),Vector3(clear,3.84,.20))
	_box(g,frame,"tower_slate",Vector3(0,.49,back),Vector3(clear,.97,.41))
	_box(g,frame,trim,Vector3(0,3.30,back),Vector3(clear+.089,.72,.43))
	_box(g,frame,"plant_sill",Vector3(0,1.007,back+.091),Vector3(clear+.12,.148,.46))
	var bays: int = [5,3,4][use]
	var pitch := clear/float(bays)
	for i in bays:
		var edge := -clear*.50+float(i)*pitch
		var pane := Vector3(edge+pitch*.50,2.03,back+.05)
		var closed := (i+seed)%5==1
		var entry := (use==USES.CANTEEN and i==0) or (use==USES.TEA_PAVILION and i==bays-1)
		if entry:
			_box(g,frame,"signal_steel",pane+Vector3(0,-.34,-.082),Vector3(pitch-.085,3.15,.26))
			SHOPS._door(g,frame,Vector3(pane.x,0,back+.10),1.22,2.47,"arcade_glass_amber")
			_box(g,frame,"service_lens",Vector3(pane.x,2.76,back+.26),Vector3(1.17,.10,.17))
		elif use==USES.WORKSHOP and i!=1:
			_box(g,frame,"tin_gray",pane,Vector3(pitch-.123,2.01,.22))
			for slat in 6:
				_box(g,frame,"plant_sill",pane+Vector3(0,-.668+float(slat)*.26,.14),
					Vector3(pitch-.39,.113,.21))
		else:
			var glass := "closed_upper_glass" if closed else ("arcade_glass_ice" if use==USES.WORKSHOP else "arcade_glass_amber")
			g.piece(g.pane_mesh,glass,frame*pane,Vector3(pitch-.129,1.94,1),frame.basis)
			var sash := .23 if (i+seed)%2==0 else -.31
			_box(g,frame,"chase_steel",pane+Vector3(pitch*sash,0,.051),Vector3(.098,1.98,.18))
			if use==USES.TEA_PAVILION and i%2==0:
				_tea_planter(g,frame,pane*Vector3(1,0,1)+Vector3(0,1.059,.33),minf(1.74,pitch*.75))
		_box(g,frame,"signal_steel",Vector3(edge,2.06,back+.073),Vector3(.139,2.12,.33))
	_box(g,frame,"signal_steel",Vector3(clear*.50,2.06,back+.073),Vector3(.16,2.12,.33))
	if use!=USES.WORKSHOP:
		var side := -1.0 if use==USES.CANTEEN else 1.0
		_terrace(g,market,frame.translated_local(Vector3(side*width*.315,0,0)),side,seed)

static func _terrace(g: SET, market: MARKET, frame: Transform3D, side: float, seed: int) -> void:
	for shoulder: float in [-.82,.71]:
		var seat := Vector3(shoulder,.0,.11)
		g.rod("chase_steel",frame*Vector3(shoulder,-2.22,-2.91),frame*Vector3(shoulder,-.60,.48),.207)
		_box(g,frame,"plant_sill",Vector3(shoulder,-.56,.33),Vector3(.34,.27,.66))
		_box(g,frame,"plant_oxide",seat+Vector3.UP*.24,Vector3(.64,.45,.56))
		_box(g,frame,"darkwood",seat+Vector3.UP*.48,Vector3(.72,.112,.61))
	var table := Vector3(0,0,.032)
	g.drum("signal_steel",frame*(table+Vector3.UP*.35),Vector3(.142,.70,.142))
	g.drum("tower_bronze",frame*(table+Vector3.UP*.72),Vector3(.67,.094,.62))
	g.drum("ivory",frame*(table+Vector3(-.154,.791,0)),Vector3(.162,.119,.162))
	g.bottle(frame*(table+Vector3(.094,.784,-.071)),"tin_ochre",.22)
	market._passersby(g,frame*Vector3(side*1.16,.026,-.64),seed+18)
	var lamp := Vector3(side*.77,2.67,-1.94)
	_box(g,frame,"chase_steel",lamp+Vector3.UP*.081,Vector3(.57,.23,.43))
	_box(g,frame,"service_lens",lamp,Vector3(.49,.078,.32))
	var glow := LIGHTING._wash(g.root,"RetailTerraceLight",frame*(lamp-Vector3.UP*.086),
		frame*Vector3(-side*.38,.29,.12),Color("ffc085"),13.3,7.3,52.0,.72)
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 69.0
	glow.distance_fade_length = 25.0

static func _pendant(g: SET, frame: Transform3D, top: Vector3, size: float) -> void:
	var globe := top-Vector3.UP*.36
	g.rod("signal_steel",frame*top,frame*(globe+Vector3.UP*size*.62),.044)
	g.globe("paper_lantern",frame*globe,Vector3(size,size*1.30,size))
	for side: float in [-1.0,1.0]:
		g.drum("plant_sill",frame*(globe+Vector3.UP*side*size*.58),Vector3(size*.60,.042,size*.60))

static func _tea_planter(g: SET, frame: Transform3D, at: Vector3, width: float) -> void:
	_box(g,frame,"plant_oxide",at+Vector3.UP*.09,Vector3(width,.18,.33))
	for i in 4:
		var base := at+Vector3((float(i)-1.5)*width*.198,.19,0)
		var tip := base+Vector3(.19 if i%2==0 else -.11,.33+float(i%3)*.14,.047)
		g.rod("canyon_straw_leaf" if i%2==0 else "canyon_copper_leaf",frame*base,frame*tip,.107)

static func _box(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
