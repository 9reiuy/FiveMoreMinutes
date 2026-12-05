extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const MARKET := preload("res://scripts/levels/chapter_01/air_chase/chase_market.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")

static func food(g: SET, market: MARKET, wall: Transform3D, bay: Vector2, edge: float,
		sector: int, seed: int, hanger_height := 3.46) -> void:
	var width := bay.y-bay.x
	var front := edge+.93
	var kitchen := lerpf(bay.x,bay.y,.308)
	var pantry := lerpf(bay.x,bay.y,.654)
	var facing := wall.basis*Basis(Vector3.UP,PI)
	var station := Transform3D(facing,wall*Vector3(kitchen,.027,front))
	market.stall(g,station,Vector2(minf(width*.296,3.10),1.03),0,seed+11,true)
	var cupboard := Transform3D(facing,wall*Vector3(pantry,.027,front+.11))
	var pantry_width := minf(2.48,width*.254)
	market.stall(g,cupboard,Vector2(pantry_width,.87),1 if sector in [0,5] else 4,seed+38,true)
	# Shelf stock sits behind the takeaway window, above the utility plinth.
	var height := 1.63
	var rear := Vector3(0,height,-.74)
	_part(g,cupboard,"chase_steel",rear,Vector3(pantry_width,.113,.33))
	for side: float in [-1.0,1.0]:
		_part(g,cupboard,"plant_sill",rear+Vector3(side*pantry_width*.45,-height*.44,0),
			Vector3(.095,height*.95,.16))
	for i in 4:
		var x := ((float(i)+.5)*.25-.50)*pantry_width*.89
		var color := "tin_ochre" if i%2==0 else ("ivory" if sector%2==0 else "tin_red")
		g.drum(color,cupboard*(rear+Vector3(x,.211,0)),Vector3(.142,.275,.142))
	var fixture := Vector3(kitchen-.37,3.01,front+.64)
	var grill := Vector3(kitchen+.66,1.29,front+.19)
	g.rod("chase_steel",wall*(fixture+Vector3.UP*.12),wall*Vector3(fixture.x,hanger_height,fixture.z),.106)
	_part(g,wall,"tower_bronze",fixture+Vector3.UP*.096,Vector3(.61,.25,.48))
	_part(g,wall,"service_lens",fixture-Vector3.UP*.061,Vector3(.48,.073,.37))
	var wash := LIGHTING._wash(g.root,"CookingCounterLight",wall*(fixture-Vector3.UP*.14),
		wall*grill,Color("ffd0a3"),14.6,6.9,57.0,.60)
	wash.distance_fade_enabled = true
	wash.distance_fade_begin = 84.0
	wash.distance_fade_length = 33.0
	var steam := LIGHTING._fog(g.root,"CookingSteam",wall*(grill+Vector3.UP*.84),
		Vector3(.93,1.46,.85),.049,Color("c9bbae"),Color.BLACK,Vector3(.48,.47,.47),.13)
	steam.basis = wall.basis
	(steam.material as ShaderMaterial).set_shader_parameter(&"world_repeat_z",MARKET.CITY_ROUTE.LOOP_LENGTH)
	if market.patrons!=null:
		market.patrons.idle(g.root,wall*Vector3(kitchen-.55,.028,edge+.26),seed+52,wall.basis.z)
		market.patrons.idle(g.root,wall*Vector3(pantry+.38,.028,edge+.34),seed+82,wall.basis.z)
	var counter_foot := Vector3(kitchen+.28,.025,front-.48)
	_floor_lantern(g,wall,counter_foot,Vector3(kitchen+.74,.024,edge-.81),.76,false)

static func food_pavilion(g: SET, market: MARKET, wall: Transform3D, bay: Vector2, edge: float,
		end: float, corner: float, sector: int, seed: int) -> void:
	var wide := sector==0
	var frame := wall.translated_local(Vector3((bay.x+bay.y)*.50,0,0))
	var width := bay.y-bay.x-2.0*corner-.16
	var rear := Vector2(edge-.32,3.36 if wide else 4.03)
	var ridge := Vector2(edge+1.57,4.56)
	var lip := Vector2(end-.31,3.12 if wide else 2.96)
	var apron := ridge if wide else ridge+Vector2(.04,-.80)
	_roof_panel(g,frame,rear,ridge,width,"roof_zinc" if wide else "roof_roll")
	_roof_panel(g,frame,apron,lip,width,"tin_red_roof" if wide else "canvas_russet")
	if not wide:
		var pitch := width/5.0
		for cell in 5:
			var x := (float(cell)-2.0)*pitch
			var pane := Vector3(x,(ridge.y+apron.y)*.50,ridge.x+.016)
			_part(g,frame,"chase_steel",pane,Vector3(pitch,.87,.115))
			g.piece(g.pane_mesh,"passage_glass_amber",frame*(pane+Vector3.BACK*.064),
				Vector3(pitch-.12,.66,1.0),frame.basis)
	var header := Vector3(0,lip.y-.093,lip.x-.17)
	_part(g,frame,"tower_bronze",header,Vector3(width+.17,.23,.37))
	var ridge_tie := Vector3(0,ridge.y-.134,ridge.x)
	_part(g,frame,"chase_steel",ridge_tie,Vector3(width,.182,.23))
	for side: float in [-1.0,1.0]:
		var x := side*(width*.5-.18)
		var back_foot := Vector3(x,.021,edge+.18)
		var front_foot := Vector3(x,.021,header.z)
		var back_y := lerpf(rear.y,ridge.y,inverse_lerp(rear.x,ridge.x,back_foot.z))
		var back_head := Vector3(x,back_y-.096,back_foot.z)
		var front_head := Vector3(x,header.y,front_foot.z)
		for foot: Vector3 in [back_foot,front_foot]:
			_part(g,frame,"signal_steel",foot+Vector3.UP*.065,Vector3(.32,.13,.32))
		g.rod("chase_steel",frame*back_foot,frame*back_head,.157)
		g.rod("plant_sill",frame*front_foot,frame*front_head,.155)
		g.rod("chase_steel",frame*back_head,frame*(ridge_tie+Vector3.RIGHT*x),.133)
		g.rod("chase_steel",frame*(ridge_tie+Vector3.RIGHT*x),frame*front_head,.132)
		var lamp := Vector3(side*width*.28,header.y-.139,lip.x-.12)
		_part(g,frame,"signal_steel",lamp+Vector3.UP*.065,Vector3(1.01,.21,.29))
		_part(g,frame,"service_lens",lamp,Vector3(.84,.064,.23))
		var label := "MarketPavilionCounter" if side<0.0 else "MarketPavilionApron"
		var spill := LIGHTING._wash(g.root,label,frame*(lamp-Vector3.UP*.078),
			frame*Vector3(side*width*.20,.03,edge+1.04),Color("ffd2a7") if wide else Color("f4a272"),
			21.8 if side<0.0 else 15.1,9.8,57.0,.66,side<0.0)
		spill.distance_fade_enabled = true
		spill.distance_fade_begin = 104.0
		spill.distance_fade_shadow = 53.0
		spill.distance_fade_length = 34.0
	var duct := Vector3(-width*.21,ridge.y+.34,ridge.x-.35)
	g.drum("roof_flashing",frame*duct,Vector3(.51,.82,.51))
	g.drum("signal_steel",frame*(duct+Vector3.UP*.41),Vector3(.69,.14,.69))
	food(g,market,wall,bay,edge,sector,seed,ridge_tie.y)
	_serving_rail(g,frame,Vector3(width*.10,.021,end-.79),width*(.42 if wide else .53),wide)

static func loading_gantry(g: SET, wall: Transform3D, bay: Vector2, edge: float,
		end: float, corner: float, sector: int) -> void:
	var open_truss := sector==2
	var width := bay.y-bay.x-2.0*corner-.55
	var back := edge+.29
	var front := end-.65
	var height := 4.58 if open_truss else 4.19
	var cross_z := front-.56
	var center := (bay.x+bay.y)*.50
	var frame := wall.translated_local(Vector3(center,0,0))
	for side: float in [-1.0,1.0]:
		var x := side*width*.50
		var top_back := Vector3(x,height,back)
		var top_front := Vector3(x,height,front)
		for post: Vector3 in [top_back,top_front]:
			var foot := Vector3(post.x,.021,post.z)
			_part(g,frame,"signal_steel",foot+Vector3.UP*.065,Vector3(.36,.13,.37))
			_part(g,frame,"chase_steel",foot.lerp(post,.50),Vector3(.18,height-.021,.20))
			_part(g,frame,"tin_ochre",foot+Vector3.UP*.58,Vector3(.23,.30,.245))
		var runner := top_back.lerp(top_front,.50)
		_part(g,frame,"plant_sill",runner,Vector3(.29,.23,front-back+.22))
		_part(g,frame,"roof_flashing",runner+Vector3.UP*.132,Vector3(.12,.076,front-back+.21))
		var brace := top_front-Vector3(0,.69,0)
		if open_truss:
			g.rod("signal_steel",frame*(top_back-Vector3.UP*.92),frame*top_front,.137)
			g.rod("plant_sill",frame*brace,frame*(top_front-Vector3.BACK*.80),.14)
		else:
			_part(g,frame,"tower_bronze",runner-Vector3.UP*.33,Vector3(.205,.45,front-back+.15))
			g.rod("signal_steel",frame*brace,frame*(top_front-Vector3.BACK*.58),.21)
	var traverse := Vector3(0,height-.18,cross_z)
	_part(g,frame,"chase_steel",traverse,Vector3(width+.35,.28,.36))
	_part(g,frame,"plant_sill",traverse+Vector3.UP*.16,Vector3(width+.33,.108,.46))
	_part(g,frame,"plant_sill",traverse-Vector3.UP*.16,Vector3(width+.33,.108,.46))
	if open_truss:
		for half: float in [-1.0,1.0]:
			var high := Vector3(0,height+.48,cross_z)
			g.rod("tower_bronze",frame*(traverse+Vector3.RIGHT*half*width*.48),frame*high,.14)
			g.rod("plant_sill",frame*(traverse+Vector3.RIGHT*half*width*.24),frame*high,.091)
		var drive := traverse+Vector3(-width*.257,.47,0)
		_part(g,frame,"tin_gray",drive,Vector3(1.57,.89,.69))
		_part(g,frame,"roof_flashing",drive+Vector3.UP*.46,Vector3(1.73,.14,.76))
		for louver in 4:
			_part(g,frame,"signal_steel",drive+Vector3(0,-.23+float(louver)*.151,.356),
				Vector3(1.15,.052,.055))
	else:
		var conduit := traverse+Vector3(0,.215,.32)
		g.rod("tower_bronze",frame*(conduit-Vector3.RIGHT*width*.52),
			frame*(conduit+Vector3.RIGHT*width*.52),.137)
		for side: float in [-1.0,1.0]:
			_part(g,frame,"signal_steel",conduit+Vector3.RIGHT*side*width*.41,Vector3(.14,.32,.41))
	for side: float in [-1.0,1.0]:
		var limit := traverse+Vector3(side*width*.43,0,.198)
		_part(g,frame,"tin_ochre",limit,Vector3(.67,.238,.059))
		_part(g,frame,"service_lens",limit+Vector3(.12,-.011,.041),Vector3(.127,.078,.047))
	var winch := traverse+Vector3(width*.071,-.39,0)
	_part(g,frame,"tin_ochre",winch,Vector3(.58,.49,.65))
	_part(g,frame,"chase_steel",winch+Vector3.UP*.248,Vector3(.72,.22,.60))
	_part(g,frame,"signal_steel",winch+Vector3.BACK*.35,Vector3(.41,.33,.13))
	var hook := Vector3(winch.x,1.74,cross_z)
	for side: float in [-1.0,1.0]:
		var offset := Vector3.RIGHT*side*.123
		g.rod("chase_steel",frame*(winch+offset),frame*(hook+offset),.037)
	_part(g,frame,"tower_bronze",hook,Vector3(.34,.20,.21))
	_part(g,frame,"plant_sill",Vector3(hook.x,.089,cross_z),Vector3(1.11,.16,.72))
	_part(g,frame,"market_crate",Vector3(hook.x,.54,cross_z),Vector3(.93,.76,.62))
	for side: float in [-1.0,1.0]:
		_part(g,frame,"roof_flashing",Vector3(hook.x+side*.31,.53,cross_z),Vector3(.065,.79,.644))
		g.rod("plant_sill",frame*(hook-Vector3.UP*.056),
			frame*Vector3(hook.x+side*.386,.932,cross_z+.16),.043)
	var lamp := traverse+Vector3(-width*.36,-.28,.12)
	_part(g,frame,"signal_steel",lamp+Vector3.UP*.068,Vector3(.84,.21,.34))
	_part(g,frame,"service_lens" if open_truss else "waymark",lamp,Vector3(.69,.067,.28))
	var worklight := LIGHTING._wash(g.root,"DispatchGantryWorklight",frame*(lamp-Vector3.UP*.072),
		frame*Vector3(hook.x,.2,cross_z+.22),Color("efc194") if open_truss else Color("adcedd"),23.4,9.2,52.0,.54)
	worklight.distance_fade_enabled = true
	worklight.distance_fade_begin = 100.0
	worklight.distance_fade_length = 32.0

static func _roof_panel(g: SET, frame: Transform3D, from: Vector2, to: Vector2, width: float, skin: String) -> void:
	var length := from.distance_to(to)
	var center := from.lerp(to,.50)
	var plane := frame.translated_local(Vector3(0,center.y,center.x))
	plane.basis *= Basis(Vector3.RIGHT,atan2(from.y-to.y,to.x-from.x))
	_part(g,plane,skin,Vector3.ZERO,Vector3(width,.111,length+.037))
	for offset: float in [-.41,.22]:
		_part(g,plane,"chase_steel",Vector3(0,-.09,offset*length),Vector3(width-.08,.131,.145))
	for side: float in [-1.0,1.0]:
		_part(g,plane,"roof_flashing",Vector3(side*width*.497,.023,0),Vector3(.12,.119,length+.053))

static func _serving_rail(g: SET, wall: Transform3D, at: Vector3, width: float, zinc: bool) -> void:
	var frame := wall.translated_local(at)
	_part(g,frame,"roof_flashing" if zinc else "darkwood",Vector3(0,1.02,0),Vector3(width,.12,.48))
	_part(g,frame,"plant_sill",Vector3(0,.977,.231),Vector3(width+.05,.144,.051))
	for side: float in [-1.0,1.0]:
		var x := side*width*.378
		_part(g,frame,"chase_steel",Vector3(x,.483,0),Vector3(.144,.96,.151))
		_part(g,frame,"plant_oxide",Vector3(x,.043,0),Vector3(.27,.085,.31))
		g.mug(frame*Vector3(x*.74,1.081,-.08))
	g.menu_and_receipt(frame*Vector3(.27,1.083,.05))

static func tea_bench(g: SET, market: MARKET, wall: Transform3D, bay: Vector2, edge: float,
		end: float, corner: float, seed: int) -> void:
	var span := minf(2.46,(bay.y-bay.x)*.268)
	var center := bay.x+corner+span*.50+.20
	var frame := wall.translated_local(Vector3(center,.025,end-.41))
	var painted := "tin_red" if seed%2==0 else "tower_bronze"
	_part(g,frame,"chase_steel",Vector3(0,.423,0),Vector3(span,.14,.56))
	_part(g,frame,painted,Vector3(0,.514,-.009),Vector3(span-.075,.068,.504))
	_part(g,frame,"tower_bronze",Vector3(0,.785,.235),Vector3(span-.07,.39,.105))
	for side: float in [-1.0,1.0]:
		var x := side*span*.364
		_part(g,frame,"signal_steel",Vector3(x,.212,.04),Vector3(.17,.425,.34))
		g.rod("chase_steel",frame*Vector3(x,.06,.21),frame*Vector3(x,.72,.251),.068)
	var table := frame.translated_local(Vector3(.03,.0,-1.16))
	_part(g,table,"plant_sill",Vector3(0,.358,0),Vector3(.135,.72,.153))
	_part(g,table,"signal_steel",Vector3(0,.053,0),Vector3(.59,.089,.36))
	var table_width := span*.752
	var top := "roof_flashing" if seed%2==0 else "plant_sill"
	_part(g,table,top,Vector3(0,.712,0),Vector3(table_width,.14,.57))
	_part(g,table,"tower_bronze",Vector3(0,.681,-.293),Vector3(table_width+.04,.097,.043))
	if seed%2==0:
		g.tea_service(table*Vector3(-.13,.784,-.015))
	else:
		g.mug(table*Vector3(-.18,.783,.07))
		g.bottle(table*Vector3(.11,.783,-.08),"tin_ochre",.23)
		g.menu_and_receipt(table*Vector3(.26,.787,.09))
	if market.patrons!=null:
		var occupied := 2 if span>2.16 else 1
		for seat in occupied:
			var x := (float(seat)-float(occupied-1)*.50)*.93
			market.patrons.sit(g.root,frame*Vector3(x,.548,-.059),seed+93+seat*321,-frame.basis.z)
		if span>1.93:
			var arrival := Vector3(center+span*.69,.032,edge+.55)
			market.patrons.idle(g.root,wall*arrival,seed+41,-wall.basis.x)
	var lamp_frame := table.translated_local(Vector3(-table_width*.42,-.003,.164))
	_floor_lantern(g,lamp_frame,Vector3.ZERO,Vector3(.98,.011,-.98),.48,false)

static func parcel_rack(g: SET, market: MARKET, wall: Transform3D, bay: Vector2, edge: float,
		seed: int) -> void:
	var width := bay.y-bay.x
	var frame := wall.translated_local(Vector3(lerpf(bay.x,bay.y,.732),.026,edge+1.57))
	var span := minf(1.59,width*.187)
	for side: float in [-1.0,1.0]:
		var at := side*span*.47
		_part(g,frame,"signal_steel",Vector3(at,.974,0),Vector3(.088,1.96,.49))
		_part(g,frame,"plant_oxide",Vector3(at,.043,0),Vector3(.17,.093,.52))
	for shelf in 3:
		var y := .18+float(shelf)*.62
		_part(g,frame,"plant_sill",Vector3(0,y,0),Vector3(span+.10,.096,.53))
		for slot in 2:
			var x := (float(slot)-.5)*span*.51
			var height := .32+float(posmod(seed+shelf*2+slot,3))*.043
			var carton := Vector3(x,y+.059+height*.50,-.027)
			_part(g,frame,"market_crate",carton,Vector3(span*.423,height,.405))
			_part(g,frame,"zinc",carton+Vector3(0,.022,-.211),Vector3(span*.117,.117,.025))
	if market.patrons!=null:
		market.patrons.idle(g.root,wall*Vector3(lerpf(bay.x,bay.y,.63),.031,edge+.31),
			seed+67,wall.basis.z)
	var marker := Vector3(-span*.24,0,-.32)
	_floor_lantern(g,frame,marker,Vector3(-span*.69,0,-1.60),.52,true)

static func _floor_lantern(g: SET, frame: Transform3D, foot: Vector3, target: Vector3,
		width: float, cool: bool) -> void:
	var direction := (target-foot)*Vector3(1,0,1)
	var fixture := Transform3D(Basis.looking_at(direction,Vector3.UP,true),frame*foot)
	fixture.basis = frame.basis*fixture.basis
	_part(g,fixture,"signal_steel",Vector3(0,.201,0),Vector3(width+.10,.385,.28))
	_part(g,fixture,"plant_sill",Vector3(0,.402,.013),Vector3(width+.18,.10,.326))
	_part(g,fixture,"waymark" if cool else "service_lens",Vector3(0,.265,.148),
		Vector3(width,.128,.075))
	for side: float in [-1.0,1.0]:
		_part(g,fixture,"tower_bronze",Vector3(side*(width*.48),.202,.165),Vector3(.083,.22,.057))
	var wash := LIGHTING._wash(g.root,"TerraceStepLight",fixture*Vector3(0,.245,.21),
		frame*target,Color("a6c7d4") if cool else Color("f1b989"),2.62 if cool else 3.67,3.55,54.0,.06)
	wash.light_specular = .88
	wash.distance_fade_enabled = true
	wash.distance_fade_begin = 67.0
	wash.distance_fade_length = 27.0

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
