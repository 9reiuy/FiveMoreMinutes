extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const FRONTAGES := preload("res://scripts/levels/chapter_01/air_chase/chase_frontages.gd")
const HIGHRISES := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const NEON := preload("res://scripts/levels/chapter_01/air_chase/chase_neon.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")

const WORDS := ["ORBIT","TONE","SORA","NITE","PORT","MIRA","RADIO","NOIR","HALO","KITE","DOCK","TIDE"]
const BLADE_NAMES := ["夜讀","修表","洗衣","茶寮","北港","旅舍","配件","果飲","書房","夜刊","藥房","咖啡","唱片","劇場","夜市","食堂"]
const PLATES := ["配電室","空港郵便","轉乘口","夜間窗口","工務局","升降梯","水務站","驗票口","泵房","維修中","貨運登記","緊急電話"]
const SERVICE_NAMES := ["相位通信","MORI","港湾電材","DOBRA","電機修理","PHASE FM","東碼頭旅社",
	"外港通信","HYDRA","深夜装置","南岸録音","PALMA","夜間轉乘","跡地旅店"]
const TRADE_NAMES := ["雲臺物流","LOOP","電波工房","RUE 16","月面百貨","WAVE","藥局",
	"夜光書店","RUTA","CANTO","喫茶駅","VENDA","拾音工房","弥生酒店"]
const GLYPHS := {
	"A":["083068","1555"], "B":["0008","004052544404","044465674608"],
	"C":["601001071868"], "D":["08004062664808"], "E":["60000868","0444"],
	"H":["0008","6068","0464"], "I":["0060","3038","0868"],
	"K":["0008","600468"], "L":["000868"], "M":["0800346068"],
	"N":["08006860"], "O":["105061675818070110"], "P":["08004062634404"],
	"R":["08004062634404","3468"], "S":["60100103145465675808"],
	"T":["0060","3038"],
}

static func frontage(g: SET, walk: FRONTAGES.Walkway, sector: int, slot: int, has_display: bool,
		lower_projection: float) -> void:
	var seed := sector*11+slot*5+int(walk.lot.bank>0.0)*3
	var hue := [2,0,1,2,3,0][seed%6] as int
	var wing := -1.0 if seed%2==0 else 1.0
	var post := wing*(walk.width-1.40)*.50
	_blade(g,walk.wall,post,seed,hue)
	var address := walk.width*(.158 if seed%3==0 else -.194)
	var width := minf(walk.width*.38,8.2)
	var cable_span := walk.width
	var court := walk.lot.retail_court
	if court!=Vector2.ZERO:
		var limit := walk.width*.50-.39
		var span := Vector2(-limit,court.x) if court.x+limit>limit-court.y else Vector2(court.y,limit)
		address = (span.x+span.y)*.50
		width = minf(width,span.y-span.x-.69)
		var inner := court.x if wing<0.0 else court.y
		cable_span = (absf(post-inner)-.40)/.61
	_marquee(g,walk.wall.translated_local(Vector3(address,5.71,.61)),
		width,seed,(hue+3)%NEON.TUBES.size())
	var placard_side := -signf(address)
	var regular_lower_wall := not has_display and walk.lot.lower_court==Vector4.ZERO
	_wall_plates(g,walk.wall,placard_side,walk.width,seed,regular_lower_wall,lower_projection)
	_fascia_lamps(g,walk,seed)
	_facade_feeds(g,walk.wall,post,wing,cable_span,seed)
	if seed%3!=1:
		_deck_feeds(g,walk,lower_projection,seed,has_display)
	if (sector+slot+int(walk.lot.bank>0.0))%4!=1:
		_end_sign(g,walk,seed,(hue+1)%NEON.TUBES.size())

static func upper_service_signs(g: SET, lot: HIGHRISES.Parcel, sector: int, trade := false) -> void:
	# The upper bank sits above the arcades. The lower row uses the solid second podium bays.
	var seed := sector+(5 if trade else 0)
	var height := ([10.72,11.16,9.88] if trade else [14.53,15.12,14.31])[seed%3] as float
	var width := minf(7.55,lot.frontage()*.248)
	var half := width*.50
	var address := lot.start+lot.frontage()*(.33 if trade else .231)
	var commercial := lot.commercial_band
	var mount_x := -lot.bank*(address-lot.along())
	if commercial!=Vector2.ZERO and height+.87>commercial.x and height-.87<commercial.y \
			and mount_x+half>lot.commercial_span.x and mount_x-half<lot.commercial_span.y:
		height = commercial.y+1.22
	var wall := lot.frontage_frame(height,address)
	var sign_frame := wall.translated_local(Vector3.BACK*.77)
	var hue := [0,2,3,1,2,1][seed%6] as int
	var neon: String = NEON.TUBES[hue]
	var ink: Color = NEON.INK[hue]
	var name: String = (TRADE_NAMES if trade else SERVICE_NAMES)[sector]
	match seed%3:
		0:
			# Open neon ring on a steel badge with a separate row of mounted lettering.
			var boss := Vector3(-half+.85,.16,0)
			g.piece(g.drum_mesh,"plant_oxide",sign_frame*boss,Vector3(1.46,.20,1.46),
				sign_frame.basis*Basis(Vector3.RIGHT,PI*.5))
			g.ellipse(neon,sign_frame*(boss+Vector3.BACK*.116),sign_frame.basis.x*.62,Vector3.UP*.62,.079)
			g.rod(neon,sign_frame*(boss+Vector3(-.35,-.18,.13)),sign_frame*(boss+Vector3(.35,.26,.13)),.10)
			_part(g,sign_frame,"signal_steel",Vector3(.79,.21,-.05),Vector3(width-1.64,1.26,.18))
			STREET_SIGNS.place_face(g,sign_frame,Vector3(.79,.24,.048),Vector2(width-1.76,1.06),"h",seed)
			_part(g,sign_frame,neon,Vector3(.79,-.37,.066),Vector3((width-1.67)*.87,.076,.075))
		1:
			# Three separate enamel tiles and a long line of socketed lamps below.
			_part(g,sign_frame,"signal_steel",Vector3.ZERO,Vector3(width,1.19,.22))
			for tile in 3:
				var size := width/3.0
				var x := (float(tile)-1.0)*size
				_part(g,sign_frame,["plant_enamel","tin_red","signal_steel"][tile],
					Vector3(x,0,.129),Vector3(size-.071,1.09,.065))
			STREET_SIGNS.place_face(g,sign_frame,Vector3(0,.14,.170),Vector2(width-.30,.88),"h",seed)
			for lamp in 7:
				var x := (float(lamp)-3.0)*width*.129
				_part(g,sign_frame,"plant_sill",Vector3(x,-.475,.175),Vector3(.245,.15,.14))
				_part(g,sign_frame,neon if lamp in [0,3,6] else "service_lens",
					Vector3(x,-.474,.254),Vector3(.163,.087,.048))
		2:
			# Unboxed tube arrows, with an offset directory panel on the other side.
			_part(g,sign_frame,"signal_steel",Vector3(0,.056,-.064),Vector3(width-.19,1.6,.23))
			STREET_SIGNS.place_face(g,sign_frame,Vector3(-half*.19,.18,.062),Vector2(width-1.70,1.24),"h",seed)
			for row in 2:
				var x := half-.52+float(row)*.22
				var a := sign_frame*Vector3(x-.48,.57,.135)
				var tip := sign_frame*Vector3(x,.17,.135)
				var b := sign_frame*Vector3(x-.48,-.22,.135)
				g.rod(neon,a,tip,.088)
				g.rod(neon,tip,b,.088)
	var rail_y := -.77
	_part(g,wall,"chase_steel",Vector3(0,rail_y,.44),Vector3(width+.23,.144,.164))
	for side: float in [-1.0,1.0]:
		var x := side*(half-.19)
		_part(g,wall,"plant_sill",Vector3(x,rail_y,.203),Vector3(.33,.29,.49))
		g.rod("signal_steel",wall*Vector3(x,rail_y,.38),wall*Vector3(x,-.49,.73),.117)
		var bolt := side*(half-.85)
		g.rod("plant_sill",wall*Vector3(bolt,.12,-.044),wall*Vector3(bolt,.12,.75),.18)
	var plaque := wall.translated_local(Vector3(-half*.32,-1.39,.325))
	_plate(g,plaque,Vector2(width*.43,.51),PLATES[(sector+6)%PLATES.size()],sector,false)
	for side: float in [-1.0,1.0]:
		_part(g,plaque,"plant_sill",Vector3(side*width*.16,0,-.16),Vector3(.15,.21,.37))
	var terminal := Vector3(half-.53,-1.38,.31)
	var feed := Vector3(half-1.13,-.37,.712)
	_part(g,wall,"signal_steel",terminal,Vector3(.56,.57,.54))
	for strand in 3:
		var step := Vector3.BACK*(float(strand)*.087)+Vector3.DOWN*(float(strand)*.076)
		var a := wall*(feed+step)
		var b := wall*(terminal+step+Vector3.BACK*.20)
		_cable(g,a,b,.447+float(strand)*.23,.036+float(strand)*.009)
	var slack := wall*Vector3(-half*.75,-1.12,.29)
	_part(g,wall,"plant_sill",Vector3(-half*.75,-1.11,.192),Vector3(.215,.28,.32))
	_cable(g,wall*(terminal+Vector3(0,-.17,.227)),slack,.464,.053)
	if seed%2==0:
		var fixture := wall*Vector3(-.66,rail_y-.147,.59)
		_part(g,wall,"signal_steel",Vector3(-.66,rail_y-.079,.59),Vector3(.59,.20,.41))
		_part(g,wall,neon,Vector3(-.66,rail_y-.18,.59),Vector3(.43,.063,.30))
		var wash := LIGHTING._wash(g.root,"UpperSignSpill",fixture-Vector3.UP*.085,
			wall*Vector3(-.19,-4.63,.13),NEON.SPILL[hue],7.7,10.9,57.0,1.04)
		_fade(wash,105.0)

static func _upper_lettering(g: SET, frame: Transform3D, title: String, at: Vector3, height: float, ink: Color) -> void:
	var text := g.lettering(title,frame*at,height,ink*1.36,frame.basis.get_euler().y)
	text.visibility_range_end = 172.0
	text.visibility_range_end_margin = 19.0

static func _blade(g: SET, wall: Transform3D, x: float, seed: int, hue: int) -> void:
	var light: String = NEON.TUBES[hue]
	var ink: Color = NEON.INK[hue]
	var words: String = BLADE_NAMES[seed%BLADE_NAMES.size()]
	var foot := wall*Vector3(x,3.01,.27)
	var center := foot+wall.basis.z*.76
	var board := Transform3D(Basis.IDENTITY,center)
	var width := 1.06 if seed%3==1 else 1.29
	var height := 2.67 if seed%3==0 else 2.37
	for y: float in [-.73,.78]:
		g.rod("plant_oxide",foot+Vector3.UP*y,center+Vector3.UP*y,.095)
		g.box("plant_sill",foot+Vector3.UP*y,Vector3(.24,.29,.29))
	if seed%4==0:
		g.piece(g.drum_mesh,"signal_steel",center,Vector3(width+.20,.20,height),Basis(Vector3.RIGHT,PI*.5))
		g.ellipse(light,center+Vector3.BACK*.124,Vector3.RIGHT*width*.50,Vector3.UP*height*.46,.064)
		STREET_SIGNS.place_face(g,board,Vector3(0,0,.114),Vector2(width*.64,height*.66),"v",seed)
	else:
		_part(g,board,"chase_steel",Vector3.ZERO,Vector3(width,height,.22))
		_part(g,board,"plant_oxide" if seed%2==0 else "tin_red",Vector3.BACK*.121,Vector3(width-.14,height-.16,.053))
		for edge: float in [-1.0,1.0]:
			_part(g,board,light,Vector3(edge*(width*.50-.054),0,.166),Vector3(.055,height-.15,.059))
		if seed%3==2:
			_part(g,board,light,Vector3(0,-height*.45,.164),Vector3(width-.084,.066,.056))
			_part(g,board,"service_lens",Vector3(0,height*.44,.162),Vector3(width*.68,.062,.056))
		STREET_SIGNS.place_face(g,board,Vector3(0,0,.156),Vector2(width-.24,height-.28),"v",seed)
	if seed%3==1:
		var glow := g.lamp(center+Vector3(0,-.212,.37),NEON.SPILL[hue],3.6,5.45)
		glow.light_volumetric_fog_energy = .84
		_fade(glow,76.0)

static func _marquee(g: SET, frame: Transform3D, width: float, seed: int, hue: int) -> void:
	var finish: String = NEON.TUBES[hue]
	var base := "signal_steel" if seed%2==0 else "plant_oxide"
	_part(g,frame,base,Vector3(0,0,-.14),Vector3(width,1.78,.29))
	_part(g,frame,"tower_bronze",Vector3(0,.841,.026),Vector3(width+.088,.20,.30))
	for side: float in [-1.0,1.0]:
		var mount := Vector3(side*width*.42,-.33,-.06)
		g.rod("chase_steel",frame*(mount-Vector3.BACK*.63),frame*mount,.098)
		_part(g,frame,"plant_sill",Vector3(side*width*.47,0,.079),Vector3(.10,1.52,.12))
	STREET_SIGNS.place_face(g,frame,Vector3(0,.05,.020),Vector2(width-.26,1.22 if seed%3!=0 else 1.48),"h",seed)
	if seed%3!=0:
		_part(g,frame,finish,Vector3(-width*.125,-.650,.099),Vector3(width*.57,.069,.075))
		_part(g,frame,"service_lens",Vector3(width*.272,-.65,.099),Vector3(width*.13,.048,.060))
	if seed%2==0:
		var from := frame*Vector3(-width*.236,-.40,1.58)
		var toward := frame*Vector3(width*.19,-3.5,-.22)
		var spill := LIGHTING._wash(g.root,"TubeLightSpill",from,toward,NEON.SPILL[hue],8.8,11.0,65.0,1.04)
		_fade(spill,92.0)

static func _wall_plates(g: SET, wall: Transform3D, wing: float, width: float,
		seed: int, below_deck: bool, lower_projection: float) -> void:
	var post := wing*(width-1.4)*.50
	for i in 3:
		var x := post-wing*(.47+float(i)*1.13)
		var at := Vector3(x,4.88+float((seed+i)%3)*.43,.319)
		var use := PLATES[(seed+i*3)%PLATES.size()] as String
		var span := Vector2(1.06+.12*float(i),.47 if i!=1 else .86)
		_plate(g,wall.translated_local(at),span,use,i+seed,false)
	if below_deck:
		var x := width*(.162 if seed%2==0 else -.198)
		var frame := wall.translated_local(Vector3(x,-3.17,maxf(.91,lower_projection+.082)))
		var span := Vector2(minf(width*.40,11.4),1.31 if seed%3!=1 else 1.78)
		var name: String = PLATES[(seed+3)%PLATES.size()]
		_plate(g,frame,span,name,seed+1,true)
		for side: float in [-1.0,1.0]:
			var foot := Vector3(side*span.x*.41,-span.y*.31,-.04)
			g.rod("chase_steel",frame*foot,wall*Vector3(x+foot.x,-3.74,-.07),.18)
		var notice := g.lettering("PORT / SERVICE %02d" % (7+seed%19),frame*Vector3(span.x*.24,-.36,.150),
			.31,Color("c7d8d6"),frame.basis.get_euler().y,true,"dotgothic",4)
		notice.shaded = true
		notice.visibility_range_end = 106.0
		notice.visibility_range_end_margin = 12.0

static func _plate(g: SET, frame: Transform3D, size: Vector2, words: String, seed: int, long_plate: bool) -> void:
	var body := ["plant_enamel","tin_red","tin_gray"][seed%3] as String
	_part(g,frame,"chase_steel",Vector3.ZERO,Vector3(size.x+.065,size.y+.063,.092))
	_part(g,frame,body,Vector3.BACK*.058,Vector3(size.x,size.y,.045))
	var limit := -.25*size.x if long_plate else 0.0
	var height := .48 if long_plate else minf(size.y*.60,size.x*.25)
	var text := g.lettering(words,frame*Vector3(limit,.021,.089),height,
		Color("e9cca2") if seed%3==1 else Color("bbd0ce"),frame.basis.get_euler().y,true,"dela",4)
	text.shaded = true
	text.visibility_range_end = clampf(height*280.0,57.0,126.0)
	text.visibility_range_end_margin = 12.0
	for side: float in [-1.0,1.0]:
		_part(g,frame,"plant_sill",Vector3(side*(size.x*.50-.047),size.y*.376,.089),Vector3(.040,.037,.032))
	if long_plate:
		_part(g,frame,"waymark" if seed%2==0 else "warm_window",Vector3(size.x*.173,.30,.092),Vector3(size.x*.400,.072,.057))
		_part(g,frame,"chase_steel",Vector3(0,-size.y*.48,.10),Vector3(size.x+.110,.125,.119))

static func _end_sign(g: SET, walk: FRONTAGES.Walkway, seed: int, hue: int) -> void:
	var lot := walk.lot
	var height := 5.40+float(seed%3)*.53
	var width := 1.56 if seed%3==0 else 1.32
	var elevation := 4.17+float(seed%5)*.68
	# The front end wall remains solid on this flank, even beside the atrium cutouts.
	var recess := HIGHRISES.ARCADE_RECESS
	var face_inset := recess+(lot.depth-recess)*.064+width*.57
	var at := Vector3(lot.edge+lot.bank*face_inset,elevation,-lot.start+.255)
	var frame := Transform3D(Basis.IDENTITY,at)
	var ink: Color = NEON.INK[hue]
	var light: String = NEON.TUBES[hue]
	_part(g,frame,"chase_steel",Vector3.ZERO,Vector3(width+.17,height+.23,.52))
	_part(g,frame,"tin_red" if seed%2==0 else "plant_oxide",Vector3.BACK*.275,Vector3(width,height,.051))
	var side := -.50 if seed%2==0 else .50
	_part(g,frame,light,Vector3(width*side,0,.328),Vector3(.081,height*.968,.086))
	_part(g,frame,light,Vector3(0,height*.461,.328),Vector3(width*.846,.080,.081))
	_part(g,frame,"waymark",Vector3(0,-height*.402,.328),Vector3(width*.77,.052,.080))
	STREET_SIGNS.place_face(g,frame,Vector3(0,.03,.312),Vector2(width*.80,height*.52),"v",seed+5)
	var top := frame.translated_local(Vector3(0,height*.348,.322))
	var bottom := frame.translated_local(Vector3(0,-height*.423,.322))
	_plate(g,top,Vector2(width*.717,.71),"港區",seed+1,false)
	_plate(g,bottom,Vector2(width*.69,.51),"%dF" % (12+seed%5),seed,false)
	var terminal := at+Vector3(width*side, height*.50+.58,.11)
	var plug := at+Vector3(-width*side,-height*.38,.38)
	g.box("plant_sill",terminal-Vector3.BACK*.195,Vector3(.34,.49,.43))
	for i in 2:
		var shift := Vector3(float(i)*.16,-float(i)*.24,.0)
		var lower := plug+Vector3(-width*side*.53,-.46,.28)+shift
		var upper := terminal+Vector3(-width*side*.47,-.34,.17)+shift
		_cable(g,terminal+shift,upper,.22+.15*float(i),.044)
		_cable(g,upper,lower,.58+.26*float(i),.050)
		_cable(g,lower,plug+shift,.51,.047)
	if seed%2==0:
		var lamp := g.lamp(at+Vector3(.0,-height*.372,.57),NEON.SPILL[hue],6.1,7.8)
		lamp.light_volumetric_fog_energy = 1.12
		_fade(lamp,96.0)

static func _fascia_lamps(g: SET, walk: FRONTAGES.Walkway, seed: int) -> void:
	var width := walk.width*.83
	var count := roundi(width/1.1)
	var pitch := width/float(count)
	var white := "service_lens" if seed%3==0 else "cold_window"
	for i in count:
		if (i+seed)%5==1:
			continue
		var x := (float(i)+.50-float(count)*.50)*pitch
		var at := Vector3(x,-.493,walk.edge+.147)
		var len := pitch*(.80 if (i+seed)%4!=1 else .41)
		_part(g,walk.wall,"plant_sill",at,Vector3(len+.07,.179,.13))
		_part(g,walk.wall,"waymark" if i%4==1 else white,at+Vector3.BACK*.072,Vector3(len,.102,.045))
		if (i+seed)%4 in [0,2] and seed%3!=2:
			var base := at+Vector3(len*.13,-.238,.006)
			_part(g,walk.wall,"signal_steel",base,Vector3(pitch*.68,.383,.156))
			_part(g,walk.wall,white,base+Vector3(0,.070,.091),Vector3(pitch*.618,.115,.047))
			_part(g,walk.wall,"waymark",base+Vector3(-len*.20,-.058,.091),Vector3(pitch*.26,.083,.046))

static func _facade_feeds(g: SET, wall: Transform3D, post: float, wing: float, width: float, seed: int) -> void:
	var a := wall*Vector3(post,4.54,.37)
	var b := wall*Vector3(post-wing*width*.61,4.48,.22)
	var junction := wall*Vector3(post,4.54,.27)
	_part(g,wall,"tower_bronze",Vector3(post,4.54,.278),Vector3(.31,.50,.42))
	for strand in range(2 if seed%3==0 else 3):
		var offset := Vector3.BACK*(float(strand)*.112)+Vector3.UP*(float(strand)*.107)
		var slack := .53+float(strand)*.262+.29*float(seed%2)
		_cable(g,a+offset,b+offset,slack,.048+float(strand)*.010)
		g.rod("plant_sill",a+offset,junction,.062)
		g.rod("plant_sill",b+offset,b-Vector3.RIGHT*signf(wall.basis.z.x)*.33,.061)
	var drop := wall*Vector3(post,1.59,.26)
	g.rod("plant_oxide",junction,drop,.087)
	_part(g,wall,"signal_steel",Vector3(post,1.53,.18),Vector3(.207,.53,.30))

static func _deck_feeds(g: SET, walk: FRONTAGES.Walkway, lower_projection: float, seed: int,
		has_display: bool) -> void:
	var wall := walk.wall
	var projection := maxf(walk.edge+.41,lower_projection+.98)
	var left := -walk.width*(.27 if seed%2==0 else .41)
	var right := walk.width*(.37 if seed%2==0 else .16)
	for strand in 3:
		var stagger := float(strand)*.17
		var a := wall*Vector3(left+stagger,-.48-stagger,projection+stagger)
		var b := wall*Vector3(right+stagger,-.64+stagger*.31,projection+stagger*.54)
		var tension := 1.24+float(strand)*.70+.34*float(seed%2)
		if has_display:
			tension = .33+float(strand)*.15
		_cable(g,a,b,tension,.071+float(strand)*.014)
		for end: Vector3 in [a,b]:
			var hang := end-wall.basis.z*(projection-walk.edge+.22)+Vector3.UP*.178
			g.rod("chase_steel",end,hang,.088)
	for edge: float in [left,right]:
		_part(g,wall,"plant_oxide",Vector3(edge,-.50,walk.edge-.13),Vector3(.42,.42,.62))

static func bridge_cables(g: SET, a: Vector3, b: Vector3, deck_edge: float, high: bool, seed: int) -> void:
	var reach := b-a
	var midpoint := (a+b)*.50
	var t := reach.normalized()
	var forward := t.cross(Vector3.UP)
	if forward.z<0.0:
		forward = -forward
	var count := 4 if high else 3
	for strand in count:
		var projection := forward*(deck_edge+.22+float(strand)*.22)
		var y := -.29-float(strand)*.107
		var start := a+reach*(.04+.023*float(strand))+projection+Vector3.UP*y
		var finish := b-reach*(.046+.017*float(strand))+projection+Vector3.UP*y
		var sag := 1.45+float(strand)*.57 if high else .71+float(strand)*.17
		var diameter := .083+float(strand)*.015
		if high and strand%2==1:
			var strap := midpoint+t*(1.7 if seed%2==0 else -2.4)+projection+Vector3.DOWN*.54
			_cable(g,start,strap,sag*.54,diameter)
			_cable(g,strap,finish,sag*.67,diameter)
			g.rod("chase_steel",strap,strap-forward*(.55+float(strand)*.15)+Vector3.UP*.31,.092)
		else:
			_cable(g,start,finish,sag,diameter)
		for anchor: Vector3 in [start,finish]:
			var bracket := anchor-forward*(.39+float(strand)*.22)+Vector3.UP*.31
			g.rod("chase_steel",anchor,bracket,.114)

static func _cable(g: SET, start: Vector3, finish: Vector3, slack: float, diameter: float) -> void:
	var previous := start
	var divisions := clampi(ceili(start.distance_to(finish)/3.2),5,15)
	for i in range(1,divisions+1):
		var t := float(i)/float(divisions)
		var at := start.lerp(finish,t)-Vector3.UP*(slack*4.0*t*(1.0-t))
		g.rod("black",previous,at,diameter)
		previous = at

static func _fade(light: Light3D, distance: float) -> void:
	light.distance_fade_enabled = true
	light.distance_fade_begin = distance
	light.distance_fade_length = 39.0

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
