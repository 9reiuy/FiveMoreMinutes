extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const MARKET := preload("res://scripts/levels/chapter_01/air_chase/chase_market.gd")
const TOWERS := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const STREET_BOUNCE := preload("res://scripts/levels/chapter_01/air_chase/chase_street_bounce.gd")
const TRADE_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_trade_signs.gd")
const DISTRICT := preload("res://scripts/levels/chapter_01/air_chase/chase_district_lighting.gd")

const COOKSHOP := TRADE_SIGNS.COOKSHOP
const REPAIR := TRADE_SIGNS.REPAIR
const PROVISIONS := TRADE_SIGNS.PROVISIONS
const TEAHOUSE := TRADE_SIGNS.TEAHOUSE
const DISPATCH := TRADE_SIGNS.DISPATCH
const CLOSED := TRADE_SIGNS.CLOSED

const TRIM := ["tin_red","chase_steel","tin_ochre","plant_enamel","chase_steel","tower_bronze"]
const LENS := ["service_lens","waymark","service_lens","warm_window","neon_blue","warm_window"]
const LIGHT := [Color("ffc18a"),Color("abd3e0"),Color("ffca91"),Color("efa97c"),Color("a6ceee"),Color("d4a889")]
const REAR := -TOWERS.ARCADE_RECESS+.079

const CANOPY_PROFILES := [
	[Vector2(-.50,.21),Vector2(-.29,.255),Vector2(-.015,.155),Vector2(.25,-.055),Vector2(.50,-.235)],
	[Vector2(-.50,.33),Vector2(-.30,.31),Vector2(.07,.13),Vector2(.50,-.19)],
	[Vector2(-.50,.14),Vector2(-.36,.271),Vector2(.18,.147),Vector2(.50,-.058)],
]
const CANOPY_NAMES := ["MarketRollCanopy","TeaHouseEave","ServiceHatchCanopy"]
static var _canopy_meshes: Dictionary = {}

static func add_finishes(g: SET) -> void:
	var zinc := (g.surfaces.roof_zinc as ShaderMaterial).duplicate() as ShaderMaterial
	zinc.set_shader_parameter(&"panel_size",Vector2(1.42,2.74))
	zinc.set_shader_parameter(&"paint",Color("66696c"))
	zinc.set_shader_parameter(&"exposed",Color("937157"))
	zinc.set_shader_parameter(&"dampness",.23)
	g.surfaces.shop_canopy_zinc = zinc

static func build(g: SET, market: MARKET, frame: Transform3D, width: float, height: float,
		kind: int, seed: int, lead: bool, projection := 0.0, commercial := false, neighbour := false) -> void:
	var frontage := -.87-.16*float((seed+kind)%4)
	var head := minf(height-.55, 2.76+.14*float(kind%3)+(.19 if lead else .0))
	var skin: String = TRIM[kind]
	var base := -.50*(absf(REAR)+absf(frontage))
	var room_depth := frontage-REAR
	# Finish the visible recess against the podium core and the deck of the existing arcade.
	_box(g,frame,"old_sootwall",Vector3(0,head*.50,REAR-.046),Vector3(width,head,.14))
	_box(g,frame,"gallery_tread" if kind==REPAIR else "arcade_paving",
		Vector3(0,.036,base),Vector3(width-.04,.061,room_depth+.14))
	_box(g,frame,"tower_bronze",Vector3(0,head+.108,base),Vector3(width+.07,.208,room_depth+.27))
	_box(g,frame,skin,Vector3(0,(head+height)*.50,frontage-.034),Vector3(width+.027,height-head,.28))
	for side: float in [-1.0,1.0]:
		var jamb := Vector3(side*(width*.50-.12),head*.50,frontage)
		_box(g,frame,"signal_steel",jamb,Vector3(.235,head+.035,.33))
		_box(g,frame,"plant_sill",jamb-Vector3.UP*(head*.50-.221),Vector3(.26,.442,.36))
		_box(g,frame,"old_sootwall",Vector3(jamb.x,head*.50,base),Vector3(.12,head,room_depth+.039))
	var service_end := 1.0 if seed%2==0 else -1.0
	var showcase := lead and width>=3.35 and kind!=CLOSED
	var threshold := Vector3(0,.044,frontage+.042)
	_box(g,frame,"plant_sill",threshold,Vector3(width-.32,.052,.446))
	match kind:
		COOKSHOP:
			_counter(g,market,frame,width,head,frontage,seed,false,service_end,lead)
		PROVISIONS:
			_counter(g,market,frame,width,head,frontage,seed,true,service_end,lead)
		TEAHOUSE:
			_tea_window(g,market,frame,width,head,frontage,service_end,seed,showcase)
		DISPATCH, REPAIR:
			_workshop(g,market,frame,width,head,frontage,service_end,kind==DISPATCH,seed,showcase)
		CLOSED:
			_shutter(g,frame,width-.45,head-.259,Vector3(0,.093,frontage-.094))
			_box(g,frame,"plant_oxide",Vector3(width*.278,1.28,frontage+.014),Vector3(.234,.35,.115))
	var fixture := Vector3.ZERO
	if showcase or neighbour and projection>0.0 and kind!=CLOSED and width>=3.27:
		fixture = _lead_awning(g,frame,width,head,frontage,kind,projection,seed)
	else:
		fixture = _awning(g,frame,width,head,frontage,kind,lead,seed,projection)
	var nameplate := seed%3==2 if kind==CLOSED else seed%2==0
	if lead or nameplate:
		var fascia := fixture+Vector3(0,.43,.182) if showcase else Vector3.INF
		_marquee(g,frame,width,head,frontage,kind,seed,lead,fascia)
	if lead and kind in [COOKSHOP,REPAIR,TEAHOUSE,DISPATCH]:
		_service_fittings(g,frame,width,head,frontage,kind,service_end,seed)
	if kind!=CLOSED and (lead or seed%3!=1 or neighbour and projection>0.0):
		_spill(g,frame,width,frontage,fixture,kind,lead,projection>0.0,showcase,commercial,neighbour)
	if showcase and kind in [COOKSHOP,PROVISIONS,TEAHOUSE,REPAIR]:
		_counter_light(g,frame,width,head,frontage,kind,service_end)

static func _counter(g: SET, market: MARKET, frame: Transform3D, width: float, head: float,
		frontage: float, seed: int, produce: bool, service_end: float, lead: bool) -> void:
	var hatch := width-clampf(width*.225,.84,1.11)-.48
	var offset := (width-.48-hatch)*.50*service_end
	var counter := frame.translated_local(Vector3(offset,.005,frontage-.22))
	var back := REAR+.32
	var garnish := "tin_ochre" if produce else "tin_red"
	_box(g,frame,"old_mineralwall",Vector3(0,1.84,back-.21),Vector3(width-.37,1.60,.29))
	_box(g,frame,"plant_sill",Vector3(offset,1.84,back),Vector3(hatch-.17,.088,.29))
	_box(g,frame,"plant_sill",Vector3(offset,2.23,back),Vector3(hatch-.17,.081,.27))
	var displays := 8 if lead and width>=3.35 else 4
	for i in displays:
		var slot := i%4
		var x := offset+hatch*(-.37+float(slot)*.223+(.076 if i>=4 else 0.0))
		var y := 2.327 if (i>=4 or displays==4 and i%3==0) else 1.945
		var pack := "market_crate" if produce else "zinc"
		_box(g,frame,pack,Vector3(x,y,back+.032),Vector3(.19+.063*float(i%2),.171,.212))
	if produce and hatch>=2.04:
		market._produce(g,counter,Vector2(hatch-.15,1.14),seed)
		_box(g,counter,garnish,Vector3(0,.47,.139),Vector3(hatch-.42,.59,.095))
	else:
		_box(g,counter,garnish,Vector3(0,.52,0),Vector3(hatch,.96,.56))
		_box(g,counter,"plant_sill",Vector3(0,1.086,.05),Vector3(hatch+.13,.13,.68))
		_box(g,counter,"chase_steel",Vector3(0,.24,.318),Vector3(hatch-.12,.16,.063))
		if produce:
			market._dry_goods(g,counter,hatch,seed)
		else:
			market._food(g,counter,hatch)
	var portal := -service_end*(width*.5-.663)
	_door(g,frame,Vector3(portal,0,REAR+.23),.83,2.17,"plant_glass")
	if lead and width>=3.4 and market.patrons!=null:
		var cashier := Vector3(offset-hatch*.21,.073,maxf(REAR+.39,frontage-.94))
		var customer := Vector3(offset+hatch*.16,.031,frontage+.51)
		market.patrons.idle(g.root,frame*cashier,seed+539,frame.basis.z)
		market.patrons.idle(g.root,frame*customer,seed+773,-frame.basis.z)
	if not produce:
		for offset_x: float in [-.37,.37]:
			var at := Vector3(offset+hatch*offset_x,head-.42,frontage+.15)
			g.rod("plant_sill",frame*at,frame*(at+Vector3.UP*.32),.043)
			g.globe("paper_lantern",frame*(at-Vector3.UP*.17),Vector3(.289,.369,.285))
			g.drum("tin_red",frame*(at-Vector3.UP*.357),Vector3(.186,.071,.18))

static func _tea_window(g: SET, market: MARKET, frame: Transform3D, width: float, head: float,
		frontage: float, service_end: float, seed: int, showcase: bool) -> void:
	var door_width := .96
	var window_width := width-door_width-.48
	var edge := service_end*door_width*.50
	var panel := frame.translated_local(Vector3(edge,0,frontage-.035))
	_box(g,panel,"tower_limestone",Vector3(0,.43,0),Vector3(window_width,.79,.25))
	if showcase:
		var hatch := clampf(window_width*.56,1.02,2.28)
		var closed := window_width-hatch
		_panes(g,panel,Vector3(-service_end*hatch*.50,(head+.67)*.50,0),
			Vector2(closed-.17,head-.98),maxi(1,roundi(closed/1.03)),"arcade_glass_amber")
		var counter := Vector3(service_end*closed*.50,.968,.10)
		_box(g,panel,"plant_sill",counter,Vector3(hatch+.04,.139,.53))
		for i in 3:
			var plate := counter+Vector3((float(i)-1.0)*hatch*.256,.13,-.027)
			_box(g,panel,"zinc",plate,Vector3(.204,.131,.174))
			g.drum("plant_enamel",panel*(plate+Vector3(-.018,.117,.021)),Vector3(.118,.14,.110))
		_box(g,panel,"tower_bronze",counter+Vector3(0,1.42,-.45),Vector3(hatch-.14,.123,.56))
		_box(g,panel,"service_lens",counter+Vector3(0,1.351,-.33),Vector3(hatch-.29,.028,.17))
		var shelf_z := REAR-frontage+.283
		var kettle_x := counter.x-service_end*hatch*.35
		_box(g,panel,"plant_sill",Vector3(counter.x,1.47,shelf_z),Vector3(hatch-.12,.10,.41))
		_box(g,panel,"plant_sill",Vector3(counter.x,2.02,shelf_z),Vector3(hatch-.12,.079,.34))
		g.drum("iron",panel*Vector3(kettle_x,1.665,shelf_z+.019),Vector3(.26,.31,.25))
		g.drum("zinc",panel*Vector3(kettle_x,1.827,shelf_z+.02),Vector3(.094,.048,.10))
		for jar in range(3):
			var at := Vector3(counter.x+hatch*(-.24+.27*float(jar)),2.164,shelf_z)
			g.drum("plant_enamel" if jar==1 else "tin_ochre",panel*at,Vector3(.143,.216,.137))
			g.drum("chase_steel",panel*(at+Vector3.UP*.111),Vector3(.163,.047,.160))
		if market.patrons!=null:
			var server := Vector3(counter.x+service_end*hatch*.12,.069,-.49)
			var guest := Vector3(counter.x-service_end*hatch*.17,.032,.67)
			market.patrons.idle(g.root,panel*server,seed+1147,frame.basis.z)
			if seed%3!=1:
				market.patrons.idle(g.root,panel*guest,seed+1153,-frame.basis.z)
	else:
		_panes(g,panel,Vector3(0,(head+.67)*.50,0),Vector2(window_width-.18,head-.98),
			clampi(roundi(window_width/1.21),2,5),"arcade_glass_amber")
	_box(g,panel,"plant_sill",Vector3(0,.89,.114),Vector3(window_width+.077,.157,.359))
	_box(g,panel,"plant_sill",Vector3(0,head-.60,.191),Vector3(window_width+.066,.062,.094))
	var door := -service_end*(width*.5-.68)
	_door(g,frame,Vector3(door,0,frontage-.127),door_width,head-.117,
		"arcade_glass_amber" if seed%3==2 else "plant_glass")

static func _workshop(g: SET, market: MARKET, frame: Transform3D, width: float, head: float,
		frontage: float, service_end: float, office: bool, seed: int, showcase: bool) -> void:
	var door := -service_end*(width*.5-.71)
	var panel := frame.translated_local(Vector3(service_end*.523,0,frontage-.06))
	var length := width-1.55
	_door(g,frame,Vector3(door,0,frontage-.54),.93,head-.164,"plant_glass")
	if office:
		_box(g,panel,"plant_oxide",Vector3(0,.595,.016),Vector3(length,1.13,.34))
		_panes(g,panel,Vector3(0,1.96,.066),Vector2(length-.21,1.47),2,"arcade_glass_ice")
		_box(g,panel,"plant_sill",Vector3(0,1.152,.207),Vector3(length+.11,.113,.25))
		_box(g,panel,"chase_steel",Vector3(length*.291,1.232,.17),Vector3(.26,.061,.154))
	else:
		var shutter_bottom := 2.17 if showcase else 1.51
		_shutter(g,panel,length,head-shutter_bottom-.17,Vector3(0,shutter_bottom,-.155))
		_box(g,panel,"chase_steel",Vector3(0,.515,.006),Vector3(length-.17,.971,.50))
		_box(g,panel,"plant_sill",Vector3(0,1.05,.062),Vector3(length+.05,.138,.57))
		for i in 3:
			var x := length*(-.29+float(i)*.29)
			var y := 1.23+.044*float((seed+i)%3)
			_box(g,panel,"market_crate" if i==1 else "plant_oxide",Vector3(x,y,.055),Vector3(.267,.19,.31))
		_box(g,panel,"waymark",Vector3(-length*.23,1.52,-.061),Vector3(length*.286,.050,.147))
		if showcase:
			var cabinet := Vector3(-length*.262,1.37,-.47)
			_box(g,panel,"plant_oxide",cabinet,Vector3(length*.31,.51,.46))
			_box(g,panel,"waymark",cabinet+Vector3(0,.187,.235),Vector3(length*.211,.073,.043))
			for bit in 4:
				_box(g,panel,"plant_sill",Vector3(length*(.03+bit*.11),1.78,-.39),
					Vector3(.079,.31-.031*float(bit),.28))
			if market.patrons!=null:
				market.patrons.idle(g.root,panel*Vector3(length*.16,.071,-.58),seed+1421,frame.basis.z)

static func _shutter(g: SET, frame: Transform3D, width: float, height: float, lower: Vector3) -> void:
	_box(g,frame,"tin_gray",lower+Vector3.UP*height*.50,Vector3(width,height,.138))
	for i in range(ceili(height/.230)):
		var y := minf(height-.06,(float(i)+.50)*.225)
		_box(g,frame,"chase_steel",lower+Vector3(0,y,.064),Vector3(width-.082,.040,.061))
	_box(g,frame,"signal_steel",lower+Vector3(0,height+.109,.044),Vector3(width+.18,.265,.31))
	_box(g,frame,"plant_sill",lower+Vector3(0,.040,.076),Vector3(width+.037,.114,.183))

static func _door(g: SET, frame: Transform3D, threshold: Vector3, width: float, height: float, glass: String) -> void:
	var center := threshold+Vector3.UP*height*.50
	_box(g,frame,"signal_steel",center,Vector3(width+.15,height,.19))
	_box(g,frame,"plant_enamel",center+Vector3(0,-.018,.112),Vector3(width-.104,height-.161,.065))
	_panes(g,frame,center+Vector3(0,.312,.144),Vector2(width-.221,height*.571),1,glass)
	_box(g,frame,"plant_sill",center+Vector3(width*.286,-.234,.167),Vector3(.065,.203,.060))
	_box(g,frame,"plant_sill",threshold+Vector3(0,.025,.103),Vector3(width+.14,.071,.271))

static func _panes(g: SET, frame: Transform3D, at: Vector3, size: Vector2, panes: int, finish: String) -> void:
	_box(g,frame,"signal_steel",at,Vector3(size.x+.101,size.y+.11,.112))
	var pitch := size.x/float(panes)
	for i in panes:
		var x := (float(i)+.50-float(panes)*.5)*pitch
		var glass := "plant_glass" if panes>2 and i==panes-1 else finish
		g.piece(g.pane_mesh,glass,frame*(at+Vector3(x,0,.059)),Vector3(pitch-.066,size.y-.056,1),frame.basis)

static func _lead_awning(g: SET, frame: Transform3D, width: float, head: float, frontage: float,
		kind: int, projection: float, seed: int) -> Vector3:
	var family := 0 if kind in [COOKSHOP,PROVISIONS] else (1 if kind==TEAHOUSE else 2)
	var span: Array = CANOPY_PROFILES[family]
	var back := frontage-.19
	var tip := projection if projection>0.0 else .30
	var depth := tip-back
	var roof := Vector3(0,head-.055,(tip+back)*.50)
	var material := "shop_canopy_zinc"
	if family==0:
		material = "canvas_russet" if kind==COOKSHOP else "canvas_wheat"
	var shell := _canopy_shell(family)
	g.piece(shell,material,frame*roof,Vector3(width+.102,1.0,depth),frame.basis)
	if family==0:
		var stripe := "canvas_wheat" if kind==COOKSHOP else "canvas_russet"
		var patches := [-.34,.09,.32] if seed%3!=0 else [-.29,.24]
		for seam: float in patches:
			var patch := roof+Vector3(seam*width,.014,0)
			g.piece(shell,stripe,frame*patch,Vector3(width*.135,1.0,depth-.022),frame.basis)
	elif family==1:
		var cap := roof+Vector3(width*(.08 if seed%2==0 else -.08),.141,-depth*.171)
		g.piece(shell,"roof_flashing",frame*cap,Vector3(width*.701,.65,depth*.635),frame.basis)
		for side: float in [-1.0,1.0]:
			var pier := cap+Vector3(side*width*.272,.14,depth*.19)
			_box(g,frame,"tower_bronze",pier,Vector3(.125,.229,.48))
	else:
		for seam: float in [-.39,-.137,.143,.391]:
			var rib := roof+Vector3(seam*width,.027,0)
			g.piece(shell,"tower_bronze",frame*rib,Vector3(.105,1.02,depth+.022),frame.basis)
	var eave_y := roof.y+float(span[-1].y)
	var fascia := Vector3(0,eave_y-.056,tip-.042)
	_box(g,frame,TRIM[kind],fascia,Vector3(width+.137,.179,.146))
	for side: float in [-1.0,1.0]:
		var sx := side*(width*.50-.122)
		var anchor := Vector3(sx,head-.521,frontage+.089)
		var nose := Vector3(sx,eave_y-.065,lerpf(frontage,tip,.89))
		_box(g,frame,"tower_bronze",anchor,Vector3(.301,.31,.235))
		g.rod("chase_steel",frame*anchor,frame*nose,.109)
		_box(g,frame,"plant_sill",nose,Vector3(.19,.108,.273))
	var lens := Vector3(0,eave_y-.135,tip-.138)
	_box(g,frame,"signal_steel",lens+Vector3.UP*.064,Vector3(width*.73,.154,.193))
	_box(g,frame,LENS[kind],lens,Vector3(width*(.64 if family==2 else .53),.047,.149))
	if kind==COOKSHOP and projection>0.0:
		for inset: float in [-.36,.36]:
			var top := lens+Vector3(width*inset,.13,-.11)
			g.rod("plant_sill",frame*top,frame*(top-Vector3.UP*.135),.037)
			g.globe("paper_lantern",frame*(top-Vector3.UP*.211),Vector3(.198,.24,.198))
	return lens-Vector3.UP*.071

static func _canopy_shell(family: int) -> ArrayMesh:
	if _canopy_meshes.has(family):
		return _canopy_meshes[family]
	var builder := SET.BUILDER.MeshBuilder.new()
	var points: Array = CANOPY_PROFILES[family]
	var hem := Vector3.DOWN*.071
	for i in range(1,points.size()):
		var start: Vector2 = points[i-1]
		var stop: Vector2 = points[i]
		var a := Vector3(-.5,start.y,start.x)
		var b := a+Vector3.RIGHT
		var d := Vector3(-.5,stop.y,stop.x)
		var c := d+Vector3.RIGHT
		var normal := (d-a).cross(Vector3.RIGHT).normalized()
		builder.quad(null,a,b,c,d,normal)
		builder.quad(null,a+hem,b+hem,c+hem,d+hem,-normal)
		builder.quad(null,a,d,d+hem,a+hem,Vector3.LEFT)
		builder.quad(null,b,c,c+hem,b+hem,Vector3.RIGHT)
		if i==1:
			builder.quad(null,a,b,b+hem,a+hem,Vector3.FORWARD)
		if i==points.size()-1:
			builder.quad(null,d,c,c+hem,d+hem,Vector3.BACK)
	var mesh := builder.bake()
	mesh.resource_name = CANOPY_NAMES[family]
	_canopy_meshes[family] = mesh
	return mesh

static func _awning(g: SET, frame: Transform3D, width: float, head: float, frontage: float,
		kind: int, lead: bool, seed: int, projection: float) -> Vector3:
	if kind==CLOSED:
		return Vector3.ZERO
	var tip := projection if projection>0.0 else (.37 if lead else (.12 if seed%2==0 else -.12))
	var back := frontage-.15
	var span := tip-back
	var pivot := Vector3(0,head-.111,(tip+back)*.50)
	var mount := frame.translated_local(pivot)
	var shell := "roof_flashing"
	if kind in [COOKSHOP,PROVISIONS]:
		mount.basis *= Basis(Vector3.RIGHT,.156 if kind==COOKSHOP else .105)
		shell = "canvas_russet" if kind==COOKSHOP else "canvas_wheat"
		_box(g,mount,shell,Vector3.ZERO,Vector3(width+.081,.078,span))
		for i in 3:
			_box(g,mount,"plant_sill",Vector3(width*(float(i)*.435-.435),.048,-.031),Vector3(.044,.038,span-.078))
		_box(g,mount,TRIM[kind],Vector3(0,-.115,span*.485),Vector3(width+.08,.25,.14))
	else:
		mount.basis *= Basis(Vector3.RIGHT,.049 if kind==DISPATCH else .095)
		_box(g,mount,"signal_steel",Vector3.ZERO,Vector3(width+.04,.176,span))
		_box(g,mount,shell,Vector3(0,.096,-.047),Vector3(width+.103,.104,span-.050))
		var rim := width*.941 if kind==TEAHOUSE else width*.80
		_box(g,mount,TRIM[kind],Vector3(0,-.026,span*.473),Vector3(rim,.271,.217))
		for side: float in [-1.0,1.0]:
			_box(g,mount,"plant_sill",Vector3(side*width*.463,.015,-.044),Vector3(.127,.187,span+.064))
	if projection>0.0:
		for side: float in [-1.0,1.0]:
			var x := side*(width*.50-.12)
			var anchor := Vector3(x,head-.62,frontage+.128)
			_box(g,frame,"tower_bronze",anchor,Vector3(.25,.34,.19))
			g.rod("chase_steel",frame*anchor,mount*Vector3(x,-.023,span*.391),.097)
		_box(g,mount,"roof_flashing",Vector3(0,-.046,span*.504),Vector3(width+.16,.105,.18))
		var rail := Vector3(0,-.197,span*.50-.34)
		_box(g,mount,"signal_steel",rail+Vector3.UP*.065,Vector3(width*.73,.197,.264))
		_box(g,mount,LENS[kind],rail,Vector3(width*.63,.060,.173))
		return frame.affine_inverse()*(mount*(rail-Vector3.UP*.093))
	var rail := Vector3(0,head-.288,tip-.239)
	_box(g,frame,"signal_steel",rail+Vector3.UP*.057,Vector3(width*.754,.123,.252))
	_box(g,frame,LENS[kind],rail,Vector3(width*(.699 if lead else .448),.057,.168))
	return rail+Vector3(0,-.055,-.035)

static func _marquee(g: SET, frame: Transform3D, width: float, head: float, frontage: float,
		kind: int, seed: int, lead: bool, fascia: Vector3) -> void:
	var label_height := .392 if kind in [REPAIR,DISPATCH,CLOSED] else .548
	if kind==TEAHOUSE:
		label_height = .474
	if not lead:
		label_height *= .81
	var max_width := width*(.84 if lead else .69)
	var size := Vector2(minf(max_width,label_height*(5.24 if kind==COOKSHOP else 4.68)),label_height)
	var at := Vector3(0,head+.261,frontage+.150) if fascia==Vector3.INF else fascia
	var bezel: String = TRIM[kind] if kind in [COOKSHOP,PROVISIONS,TEAHOUSE] else "plant_oxide"
	if fascia!=Vector3.INF:
		for side: float in [-1.0,1.0]:
			var mount := at+Vector3(side*size.x*.384,-.24,-.16)
			_box(g,frame,"plant_sill",mount,Vector3(.103,.24,.27))
	var depth := .214 if kind in [COOKSHOP,PROVISIONS] else .111
	_box(g,frame,bezel,at,Vector3(size.x,size.y,depth))
	if kind in [COOKSHOP,PROVISIONS]:
		_box(g,frame,"tower_bronze",at+Vector3(0,-size.y*.44,depth*.31),Vector3(size.x+.048,.064,.164))
		_box(g,frame,LENS[kind],at+Vector3(0,-size.y*.49,depth*.45),Vector3(size.x*.85,.024,.051))
	elif kind!=CLOSED:
		for side: float in [-1.0,1.0]:
			_box(g,frame,"chase_steel",at+Vector3(side*size.x*.487,0,depth*.50),Vector3(.034,size.y,.088))
	TRADE_SIGNS.place(g,frame,at+Vector3.BACK*(depth*.50+.017),size-Vector2(.106,.053),kind,seed)

static func _service_fittings(g: SET, frame: Transform3D, width: float, head: float, frontage: float,
		kind: int, side: float, seed: int) -> void:
	# Follow the existing storefront jamb into the recess. Fixtures stay behind the open arcade.
	var x := side*(width*.5-.17)
	var front := frontage+.192
	if kind in [REPAIR,DISPATCH]:
		var meter := Vector3(x,1.49+.09*float(seed%3),front)
		var feed := Vector3(x,head+.065,front-.027)
		g.rod("signal_steel",frame*(meter+Vector3.UP*.173),frame*feed,.047)
		_box(g,frame,"plant_oxide",meter,Vector3(.191,.341,.096))
		_box(g,frame,"plant_sill",meter+Vector3(.018,.046,.054),Vector3(.138,.078,.021))
	else:
		var rain_pipe := Vector3(x,head-.32,front)
		var elbow := Vector3(x-side*.11,head-.12,front-.065)
		g.rod("tower_bronze",frame*rain_pipe,frame*elbow,.061)
		g.rod("plant_sill",frame*rain_pipe,frame*Vector3(x,.28,front),.061)
		for height: float in [.60,1.78]:
			_box(g,frame,"plant_oxide",Vector3(x,height,front-.011),Vector3(.115,.091,.101))

static func _spill(g: SET, frame: Transform3D, width: float, frontage: float, fixture: Vector3,
		kind: int, lead: bool, sheltered: bool, showcase: bool, commercial: bool, neighbour: bool) -> void:
	var source := fixture-Vector3.RIGHT*width*.23
	var target := Vector3(width*.16,.043,fixture.z*.31-.20) if sheltered else Vector3(width*.16,.647,frontage-.84)
	var power := (25.5 if showcase else 17.4) if lead else 9.9
	var angle := 52.0 if showcase else 64.0
	var name := "CanopyShopLight" if sheltered else "ShopfrontLight"
	var warm := kind in [COOKSHOP,PROVISIONS,TEAHOUSE]
	var tint: Color = LIGHT[kind]
	if warm and commercial:
		tint = tint.lerp(DISTRICT.COMMERCIAL_TINT,.56)
	if showcase and warm:
		power *= 1.16
	var light := LIGHTING._wash(g.root,name,frame*source,frame*target,tint,
		power,8.9,angle,.48 if showcase else (.61 if lead else .28))
	if sheltered:
		if neighbour and warm:
			var reflection := Vector3(0,.94,frontage+.41)
			var spread := Vector2(width*(1.14 if lead else .98),3.83)
			STREET_BOUNCE.mark(light,frame*reflection,spread,.65 if commercial else .48)
		else:
			var spread := Vector2(width*.94,3.14) if showcase and warm else Vector2(width*.75,2.63)
			STREET_BOUNCE.mark(light,frame*target,spread,.44 if showcase and warm else (.31 if showcase else .26))
	light.distance_fade_enabled = true
	light.distance_fade_begin = 87.0
	light.distance_fade_length = 33.0
	light.spot_attenuation = 1.23

static func _counter_light(g: SET, frame: Transform3D, width: float, head: float, frontage: float,
		kind: int, hand: float) -> void:
	var rail := Vector3(width*.132*hand,head-.235,(frontage+REAR)*.50)
	_box(g,frame,"signal_steel",rail,Vector3(width*.45,.123,.23))
	_box(g,frame,"service_lens",rail-Vector3.UP*.072,Vector3(width*.385,.039,.159))
	var target := Vector3(-width*.122*hand,1.08,REAR+.40)
	var color: Color = LIGHT[kind] if kind==REPAIR else LIGHT[kind].lerp(Color("ffce9c"),.52)
	var lamp := LIGHTING._wash(g.root,"ShopCounterLight",frame*(rail-Vector3.UP*.112),frame*target,
		color,15.7 if kind==TEAHOUSE else 13.1,4.58,47.0,.15)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 76.0
	lamp.distance_fade_length = 33.0

static func _box(g: SET, frame: Transform3D, finish: String, at: Vector3, extent: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,extent,frame.basis)
