extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const FRONT := preload("res://scripts/levels/chapter_01/air_chase/chase_frontages.gd")
const MARKET := preload("res://scripts/levels/chapter_01/air_chase/chase_market.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")

enum { SOUP, PRODUCE, PARTS, PICKUP }

# District, bank. Widths are fitted to the existing promenade, and each
# rear edge is placed before the nearest wall, pipe rack or stair.
const SITES := {
	Vector2i(0,-1): [3.18,SOUP,"潮聲夜飯"],
	Vector2i(2,-1): [2.44,PICKUP,"夜班取件"],
	Vector2i(2,1): [2.96,PARTS,"南埠電修"],
	Vector2i(3,1): [2.83,PRODUCE,"河岸青果"],
	Vector2i(5,-1): [1.94,PICKUP,"POSTE 24",Vector2(2.10,1.95)],
	Vector2i(6,-1): [3.49,SOUP,"渡口麵廊"],
	Vector2i(6,1): [2.66,PRODUCE,"南町乾貨",Vector2(1.40,1.24)],
	Vector2i(7,-1): [3.24,PARTS,"VOLT 17"],
	Vector2i(8,-1): [3.15,SOUP,"橋間湯屋"],
	Vector2i(8,1): [3.53,PRODUCE,"潮間夜市"],
	Vector2i(9,1): [2.91,PICKUP,"收件・轉運"],
	Vector2i(10,-1): [2.40,PICKUP,"港灣寄取"],
	Vector2i(12,-1): [2.93,PARTS,"夜潮零件"],
	Vector2i(12,1): [2.27,PRODUCE,"市場小舖"],
	Vector2i(13,-1): [2.73,SOUP,"浮橋小食"],
}
const TRIM := ["tin_red","tin_ochre","plant_enamel","tin_teal"]
const ROOF := ["tin_red_roof","canvas_wheat","roof_zinc","roof_zinc"]
const TINT := [Color("ffd0a1"),Color("f3d4a6"),Color("bedbe3"),Color("b5d4e8")]

static func build(g: SET, market: MARKET, from: Vector3, to: Vector3, site: Vector2i) -> void:
	var plan: Array = SITES[site]
	var span := to-from
	var length := span.length()
	var frame := Transform3D(Basis.looking_at(span.normalized(),Vector3.UP,true),(from+to)*.5)
	var side := signf(frame.basis.x.x*float(site.y))
	var fit: Vector2 = plan[3] if plan.size()>3 else Vector2(6.26,0.0)
	var half := minf(fit.x,length*.50-1.88)
	var shift := fit.y*side
	var depth := float(plan[0])
	var trade := int(plan[1])
	FRONT.link(g,from,to,frame.basis.x*side,Vector2(shift-half+.13,shift+half-.13))
	var annex := Node3D.new()
	annex.name = "OccupiedStreetJoinWest" if site.y<0 else "OccupiedStreetJoinEast"
	annex.transform = frame*Transform3D(Basis(Vector3.UP,0.0 if side>0.0 else PI),Vector3(0,0,shift))
	g.root.add_child(annex)
	var parts := SET.new(annex,g.surfaces)
	_deck(parts,half,depth,length,-fit.y,trade)
	var stalls := 2 if half>4.10 and depth>2.75 else 1
	var pitch := (2.0*half-.48)/float(stalls)
	for i in stalls:
		var center := pitch*(float(i)+.50-float(stalls)*.50)
		var use := trade if i==0 else (PRODUCE if trade==SOUP else PICKUP)
		var booth := Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(1.55,.018,center))
		_shop(parts,market,booth,pitch-.24,depth-1.55,use,site.x*17+i*7)
		if i==0:
			_sign(parts,booth,pitch-.24,trade,String(plan[2]))
		market._passersby(parts,Vector3(1.19,.024,center+pitch*.22),site.x*18+i+523)
	parts.flush()
	if market.patrons!=null:
		var start := Vector3(-side*.065,.032,-length*.50+.56)
		var end := Vector3(-side*.065,.032,length*.50-.56)
		market.patrons.walk(g.root,frame*start,frame*end,site.x*51+site.y+530,.84+float(site.x%4)*.061)

static func _deck(g: SET, half: float, depth: float, length: float, bridge_center: float, trade: int) -> void:
	var extension := depth-.76
	var center := (.76+depth)*.50
	g.box("signal_steel",Vector3(center,-.217,0),Vector3(extension,.43,half*2.0))
	g.box("arcade_paving",Vector3(center,.006,0),Vector3(extension,.036,half*2.0))
	# The longitudinal chord and cross members transfer the shop deck to both existing walkway bearings.
	g.box("chase_steel",Vector3(.59,-.45,bridge_center),Vector3(.29,.48,length+.12))
	g.box("tower_bronze",Vector3(depth-.24,-.48,0),Vector3(.37,.43,half*2+.18))
	for u: float in [-.71,0.0,.71]:
		var z := half*u
		var seat := Vector3(.537,-.406,z)
		var knee := Vector3(depth-.16,-.435,z)
		g.rod("chase_steel",seat,knee,.32)
		g.rod("signal_steel",seat+Vector3.DOWN*.88,knee,.255)
		g.box("plant_sill",seat+Vector3.DOWN*.35,Vector3(.43,1.10,.53))
	for end: float in [-1.0,1.0]:
		var block := Vector3(.61,-.50,bridge_center+end*(length*.5-.15))
		g.rod("chase_steel",block,Vector3(depth-.22,-.41,end*half*.67),.315)
		g.box("plant_sill",block+Vector3.UP*.105,Vector3(.50,.65,.48))
		var tip := end*(half-.10)
		g.rail(Vector3(.745,.029,tip),Vector3(depth-.12,.029,tip),2)
		g.box("signal_steel",Vector3(depth-.135,1.75,tip),Vector3(.22,3.46,.17))
		g.box("plant_sill",Vector3(depth-.138,.61,tip),Vector3(.29,.92,.36))
	g.box("tower_slate",Vector3(depth-.108,1.74,0),Vector3(.18,3.45,half*2-.14))
	var cap := Transform3D(Basis(Vector3.BACK,-.054 if trade==PRODUCE else -.10),
		Vector3((.93+depth)*.50,3.46,.0))
	_part(g,cap,ROOF[trade],Vector3.ZERO,Vector3(depth-.89,.17,half*2+.18))
	g.box("tower_bronze",Vector3(.96,3.53,0),Vector3(.21,.24,half*2+.29))
	g.box("chase_steel",Vector3(depth-.16,3.33,0),Vector3(.27,.28,half*2))
	for z: float in [-half+.19,0.0,half-.19]:
		if is_zero_approx(z) and half<4.1:
			continue
		g.box("plant_sill",Vector3(depth-.27,1.70,z),Vector3(.19,3.39,.15))
		g.box("chase_steel",Vector3(center,3.318,z),Vector3(extension-.14,.15,.22))
	var face := Vector3(.742,-.41,half*.22)
	g.box("plant_sill",face+Vector3.BACK*.08,Vector3(.20,.20,half*.73))
	g.box("waymark" if trade in [PARTS,PICKUP] else "service_lens",face,
		Vector3(.064,.086,half*.64))

static func _shop(g: SET, market: MARKET, at: Transform3D, wide: float, depth: float,
		trade: int, seed: int) -> void:
	var casing: String = TRIM[trade]
	var width := minf(6.67,wide)
	for side: float in [-1.0,1.0]:
		var x := width*.48*side
		_part(g,at,"signal_steel",Vector3(x,1.60,.028),Vector3(.17,3.21,.36))
		_part(g,at,casing,Vector3(x,.225,.123),Vector3(.213,.45,.095))
	var counter_y := 1.04 if trade!=PARTS else .91
	var counter := Vector3(0,counter_y,-.034)
	_part(g,at,casing,counter-Vector3.UP*counter_y*.5,Vector3(width-.40,counter_y-.05,.233))
	_part(g,at,"plant_sill",counter,Vector3(width-.33,.118,.34))
	var head := Vector3(0,2.83,.036)
	_part(g,at,casing,head,Vector3(width-.14,.36,.27))
	_part(g,at,"tower_bronze",Vector3(0,3.05,-depth*.41),Vector3(width,.26,depth+.21))
	match trade:
		SOUP:
			market._food(g,at.translated_local(Vector3(0,-.045,-.18)),width-.66)
			for side: float in [-1.0,1.0]:
				var light := head+Vector3(side*width*.317,-.42,.365)
				var hook := Vector3(light.x,head.y-.02,.120)
				g.rod("plant_sill",at*hook,at*light,.048)
				g.globe("paper_lantern",at*light,Vector3(.29,.37,.29))
		PRODUCE:
			_part(g,at,"market_crate",Vector3(-width*.165,1.22,-.144),Vector3(width*.43,.23,.32))
			for group in 6:
				var x := -.34*width+float(group)*width*.07
				_part(g,at,["market_squash","market_greens","market_apples"][posmod(seed+group,3)],
					Vector3(x,1.39,-.14),Vector3(width*.057,.155,.215))
			market._dry_goods(g,at.translated_local(Vector3(width*.195,-.039,-.27)),width*.43,seed)
		PARTS:
			var panel := Vector3(0,1.98,-maxf(.34,depth-.18))
			_part(g,at,"tin_gray",panel,Vector3(width*.86,1.61,.08))
			for shelf: float in [1.35,1.76,2.23]:
				_part(g,at,"plant_sill",Vector3(0,shelf,panel.z+.12),Vector3(width*.82,.085,.23))
				for item: float in [-.31,-.12,.142,.32]:
					_part(g,at,"plant_oxide",Vector3(width*item,shelf+.163,panel.z+.137),
						Vector3(width*.113,.253,.121))
			_part(g,at,"waymark",Vector3(width*.326,1.57,.075),Vector3(width*.187,.074,.16))
		PICKUP:
			var middle := Vector3(0,1.892,-.12)
			_part(g,at,"signal_steel",middle,Vector3(width*.87,1.55,.08))
			for i in 3:
				var pane := middle+Vector3((float(i)-1.0)*width*.279,0,.052)
				g.piece(g.pane_mesh,"arcade_glass_ice" if i<2 else "plant_glass",
					at*pane,Vector3(width*.253,1.37,1),at.basis)
			_part(g,at,"waymark",Vector3(width*.194,1.154,.118),Vector3(width*.284,.068,.13))
	if depth>1.12 and trade!=PICKUP:
		var shelf := Vector3(0,2.46,-depth+.14)
		_part(g,at,"plant_sill",shelf,Vector3(width*.79,.114,.28))
		for i in 4:
			var container := shelf+Vector3((float(i)-1.5)*width*.139,.234,.021)
			_part(g,at,"market_crate" if trade!=PARTS else "chase_steel",container,Vector3(.29,.34,.22))
		if market.patrons!=null:
			var cashier := Vector3(width*(.15 if trade==PARTS else -.16),.061,-.56)
			market.patrons.idle(g.root,at*cashier,seed+1699,at.basis.z)
	var fixture := Vector3(-width*.207,2.65,.275)
	var lens := "waymark" if trade in [PARTS,PICKUP] else "service_lens"
	_part(g,at,"plant_sill",fixture+Vector3.UP*.081,Vector3(width*.65,.167,.288))
	_part(g,at,lens,fixture,Vector3(width*.59,.059,.19))
	var lamp := LIGHTING._wash(g.root,"StreetJoinCounterLight",at*(fixture-Vector3.UP*.092),
		at*Vector3(.19,.58,-.192),TINT[trade],11.3,7.0,62.0,.54)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 105.0
	lamp.distance_fade_length = 29.0

static func _sign(g: SET, at: Transform3D, width: float, trade: int, title: String) -> void:
	var panel := Vector3(0,3.199,.199)
	var span := minf(width*.78,3.47)
	_part(g,at,"signal_steel",panel,Vector3(span,.435,.216))
	_part(g,at,TRIM[trade],panel+Vector3.BACK*.116,Vector3(span-.12,.339,.053))
	STREET_SIGNS.place_face(g,at,panel+Vector3.BACK*.152,Vector2(span-.18,.31),"s",trade+roundi(width))

static func _part(g: SET, at: Transform3D, finish: String, center: Vector3, extent: Vector3) -> void:
	g.piece(g.box_mesh,finish,at*center,extent,at.basis)
