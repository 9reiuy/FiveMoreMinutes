extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const BOUNCE := preload("res://scripts/levels/chapter_01/air_chase/chase_street_bounce.gd")
const PATRONS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_patrons.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")

enum Use { CANTEEN, PARCEL_HALL, LODGING }

# The two jambs extend back into the podium. Heights are surveyed against the
# promenade, guideways and existing bays on the perpendicular wall.
const SITES := {
	Vector3i(0,-1,0): [Use.PARCEL_HALL,Vector2(-3.83,14.16),"潮口收發"],
	Vector3i(1,-1,0): [Use.LODGING,Vector2(-3.72,16.72),"VESPER HOUSE"],
	Vector3i(1,-1,1): [Use.PARCEL_HALL,Vector2(-3.38,18.16),"NORTH TRANSFER"],
	Vector3i(2,1,0): [Use.PARCEL_HALL,Vector2(-1.79,14.25),"鹽庫物流"],
	Vector3i(3,1,0): [Use.PARCEL_HALL,Vector2(-3.66,19.14),"EAST QUAY POST"],
	Vector3i(4,1,0): [Use.LODGING,Vector2(-3.30,13.23),"堤岸客舍"],
	Vector3i(4,1,1): [Use.CANTEEN,Vector2(-3.80,17.88),"渡口湯飯"],
	Vector3i(5,1,0): [Use.PARCEL_HALL,Vector2(-3.86,19.22),"河向仕分所"],
	Vector3i(6,1,0): [Use.LODGING,Vector2(-3.69,13.51),"午月旅社"],
	Vector3i(7,-1,0): [Use.CANTEEN,Vector2(-3.74,17.27),"雨宿食堂"],
	Vector3i(8,-1,0): [Use.LODGING,Vector2(-3.47,17.94),"NACRE ROOMS"],
	Vector3i(9,-1,0): [Use.CANTEEN,Vector2(-3.86,19.19),"南市茶廊"],
	Vector3i(10,1,0): [Use.CANTEEN,Vector2(-3.18,18.12),"TABLE DE NUIT"],
	Vector3i(11,1,1): [Use.LODGING,Vector2(-3.55,18.40),"橋口旅社"],
	Vector3i(12,1,0): [Use.PARCEL_HALL,Vector2(-3.73,15.44),"海灯荷捌"],
	Vector3i(13,-1,0): [Use.CANTEEN,Vector2(-3.82,14.30),"BRUMA COMEDOR"],
}

const SKINS := ["tin_red","plant_enamel","tower_bronze"]
const LENSES := ["service_lens","waymark","neon_amber"]
const LIGHT := [Color("ffc899"),Color("b7d5e9"),Color("f8c895")]

static func opening(edge: float, depth: float, bank: float, start: float, site: Vector3i,
		corner_tower: bool, side_recess: float) -> AABB:
	var spec: Array = SITES[site]
	var use := int(spec[0])
	var levels: Vector2 = spec[1]
	var margin := maxf(5.35,maxf(side_recess+.72,depth*.155))
	if corner_tower:
		# On the curved podiums the existing corner tower occupies the inner nine metres.
		margin = maxf(margin,9.88)
	var width := minf(depth*(.74 if use==Use.PARCEL_HALL else .683),depth-margin-2.77)
	var recess := [7.66,8.23,7.12][use] as float
	var near := edge+bank*margin
	var far := near+bank*width
	return AABB(Vector3(minf(near,far),levels.x,-start-recess),
		Vector3(width,levels.y-levels.x,recess))

static func build(g: SET, recess: AABB, site: Vector3i, round_pier: bool, patrons: PATRONS) -> void:
	var spec: Array = SITES[site]
	var use := int(spec[0])
	var root := Node3D.new()
	root.name = "ApproachMarket" if use==Use.CANTEEN else ("ApproachPost" if use==Use.PARCEL_HALL else "ApproachLodging")
	root.position = Vector3(recess.get_center().x,recess.position.y,recess.end.z)
	g.root.add_child(root)
	var parts := SET.new(root,g.surfaces)
	parts.box_mesh = g.box_mesh
	parts.drum_mesh = g.drum_mesh
	parts.globe_mesh = g.globe_mesh
	parts.pane_mesh = g.pane_mesh
	var w := recess.size.x
	var h := recess.size.y
	var d := recess.size.z
	var bank := float(site.y)
	var upper := [4.84,6.20,4.45][use] as float
	_structure(parts,w,h,d,upper,use)
	match use:
		Use.CANTEEN:
			_market(parts,w,d,upper,bank)
		Use.PARCEL_HALL:
			_post(parts,w,d,upper,bank)
		Use.LODGING:
			_hotel(parts,w,d,upper,bank)
	_mezzanine(parts,w,h,d,upper,use,bank)
	_upper_storeys(parts,w,h,d,upper,use,bank)
	_header(parts,w,upper,String(spec[2]),use)
	var hue: Color = LIGHT[use]
	var lower_hit := Vector3(-bank*w*.18,.08,-d*.49)
	var upper_hit := Vector3(bank*w*.17,upper+.88,-d*.48)
	_fixture(parts,Vector3(-bank*w*.27,upper-.31,-.65),lower_hit,hue,use,29.0)
	_fixture(parts,Vector3(bank*w*.28,upper+4.3,-.48),upper_hit,hue.lerp(Color("c1d9e5"),.27),use,30.4)
	if use!=Use.PARCEL_HALL:
		# A landing light picks out the public threshold under the existing header.
		var entry := Vector3(bank*w*.256,upper-.61,-.18)
		var visitor := Vector3(bank*w*.18,.192,-d*.20)
		_fixture(parts,entry,visitor,hue,use,16.1)
	if patrons!=null:
		_occupy(patrons,root,w,d,upper,use,site)
	if round_pier:
		_service_return(parts,w,h,bank,use)
	# The buildings move with this sector, so the rooms can share its opaque draw batches.
	for finish: String in parts.batches:
		if not g.batches.has(finish):
			g.batches[finish] = {}
		var batches: Dictionary = g.batches[finish]
		for mesh: Mesh in parts.batches[finish]:
			if not batches.has(mesh):
				batches[mesh] = []
			var transforms: Array = batches[mesh]
			for piece: Transform3D in parts.batches[finish][mesh]:
				transforms.append(root.transform*piece)

static func _occupy(patrons: PATRONS, room: Node3D, w: float, d: float, upper: float,
		use: int, site: Vector3i) -> void:
	var bank := float(site.y)
	var seed := 1720+site.x*89+site.y*13+site.z*6
	var ground := .162
	match use:
		Use.CANTEEN:
			var server := Vector3(-bank*w*.204,ground,-d*.43-.91)
			var guest := Vector3(-bank*w*.13,ground,-d*.43+1.14)
			patrons.idle(room,server,seed,Vector3.BACK)
			patrons.idle(room,guest,seed+8,Vector3.FORWARD)
		Use.PARCEL_HALL:
			var clerk := Vector3(bank*w*.178,ground,-d*.516)
			var customer := Vector3(bank*w*.21,ground,-d*.346+1.13)
			patrons.idle(room,clerk,seed,Vector3.BACK)
			patrons.idle(room,customer,seed+16,Vector3.FORWARD)
		Use.LODGING:
			var entry := bank*w*.13
			patrons.walk(room,Vector3(entry,ground,-d*.683),Vector3(entry,ground,-d*.114),seed,.92)
	var center := -bank*w*.139
	patrons.walk(room,Vector3(center-w*.206,upper+.197,-d*.173),
		Vector3(center+w*.206,upper+.197,-d*.173),seed+83,.86)

static func _structure(g: SET, w: float, h: float, d: float, upper: float, use: int) -> void:
	var skin: String = SKINS[use]
	g.box("arcade_paving",Vector3(0,.04,-d*.50),Vector3(w-.088,.19,d+.098))
	g.box("signal_steel",Vector3(0,upper-.21,-d*.50-.11),Vector3(w+.075,.44,d-.16))
	g.box("gallery_tread",Vector3(0,upper+.039,-d*.49-.142),Vector3(w-.11,.135,d-.14))
	g.box("chase_steel",Vector3(0,h-.17,-d*.50),Vector3(w+.21,.41,d+.16))
	g.box("tower_limestone",Vector3(0,h*.50,-d+.092),Vector3(w-.19,h-.13,.228))
	var ends := [-w*.50+.048,w*.50-.048]
	for x: float in ends:
		g.box(skin,Vector3(x,h*.503,-.163),Vector3(.53,h+.17,.51))
		g.box("tower_bronze",Vector3(x,h*.49,-d*.51),Vector3(.39,h,d-.60))
		g.rod("chase_steel",Vector3(x,upper-1.25,-.48),Vector3(x-signf(x)*1.70,upper-.25,-.12),.29)
	g.box(skin,Vector3(0,.078,.35),Vector3(w+.10,.31,.73))
	for side: float in [-1.0,1.0]:
		var hanger := Vector3(side*w*.369,.010,.28)
		var heel := Vector3(side*w*.369,-1.22,-.13)
		g.box("plant_sill",heel,Vector3(.51,1.28,.34))
		g.rod("chase_steel",heel,hanger,.21)
		var x := side*w*.459
		g.rail(Vector3(x,.145,.621),Vector3(x,.145,-.82),2)
	g.rail(Vector3(-w*.459,.145,.621),Vector3(w*.459,.145,.621),maxi(3,ceili(w/2.54)))
	var left := Vector3(-w*.478,upper+.152,-.057)
	var right := Vector3(w*.478,upper+.152,-.057)
	g.rail(left,right,maxi(3,ceili(w/2.45)))
	g.box("signal_steel",Vector3(0,upper+.204,-.064),Vector3(w,.37,.15))

static func _market(g: SET, w: float, d: float, ceiling: float, bank: float) -> void:
	var foyer := bank*w*.355
	var market := -bank*w*.164
	var back := -d+.92
	_door(g,foyer,back,2.31,0.0)
	g.box("darkwood",Vector3(market,.61,-d*.43),Vector3(w*.49,1.13,1.06))
	g.box("roof_flashing",Vector3(market,1.208,-d*.43),Vector3(w*.51,.099,1.24))
	g.box("tin_red",Vector3(market,.682,-d*.43+.56),Vector3(w*.46,.75,.092))
	g.box("service_lens",Vector3(market,1.079,-d*.43+.611),Vector3(w*.42,.070,.095))
	_window(g,market,back-.05,Vector2(w*.53,ceiling*.54),Vector2(.91,ceiling-.45),"arcade_glass_amber")
	for i in 4:
		var x := market+(float(i)-1.5)*w*.112
		g.box("tin_ochre",Vector3(x,1.41,-d*.43-.118),Vector3(w*.068,.31,.24))
		g.box("roof_zinc",Vector3(x+.18,1.355,-d*.43+.25),Vector3(.31,.24,.32))
	var roof := Basis(Vector3.RIGHT,-.217)
	var shade := Vector3(market,ceiling-.56,-d*.38)
	g.piece(g.box_mesh,"canvas_russet",shade,Vector3(w*.56,.115,1.52),roof)
	g.box("tower_bronze",shade+Vector3(0,-.11,.73),Vector3(w*.56,.20,.21))
	for x: float in [-.16,.20]:
		g.globe("service_lens",shade+Vector3(w*x,-.30,.61),Vector3(.44,.41,.33))

static func _post(g: SET, w: float, d: float, ceiling: float, bank: float) -> void:
	var office := -bank*w*.282
	var counter := bank*w*.205
	_door(g,office,-d+.85,minf(w*.24,2.8),0.0)
	var lockers := Vector3(counter,1.02,-d*.704)
	g.box("plant_enamel",lockers,Vector3(w*.39,2.10,1.24))
	for i in 3:
		var x := counter+float(i-1)*w*.115
		g.box("signal_steel",Vector3(x,1.03,lockers.z+.64),Vector3(w*.103,1.78,.160))
		g.box("waymark",Vector3(x+.154,1.58,lockers.z+.732),Vector3(.288,.071,.054))
	g.box("tower_bronze",Vector3(counter,.861,-d*.346),Vector3(w*.40,1.66,1.19))
	g.box("plant_sill",Vector3(counter,1.73,-d*.346),Vector3(w*.422,.082,1.34))
	g.box("ad_aqua",Vector3(counter,1.13,-d*.346+.625),Vector3(w*.335,.088,.094))
	_window(g,counter,-d+.49,Vector2(w*.52,ceiling*.38),Vector2(ceiling*.48,ceiling-.36),"passage_glass_ice")
	for z: float in [-d*.285,-d*.554]:
		var jamb := Vector3(-bank*w*.427,ceiling*.48,z)
		g.box("signal_steel",jamb,Vector3(.41,ceiling*.92,.52))
		g.box("service_lens",jamb+Vector3(0,-ceiling*.22,.276),Vector3(.34,.109,.070))

static func _hotel(g: SET, w: float, d: float, ceiling: float, bank: float) -> void:
	var entry := bank*w*.117
	_door(g,entry,-d+.75,minf(w*.31,3.42),0.0)
	_window(g,-bank*w*.313,-d+.64,Vector2(w*.252,2.1),Vector2(.55,ceiling-.37),"passage_glass_amber")
	_window(g,bank*w*.362,-d+.58,Vector2(w*.176,2.0),Vector2(.48,ceiling-.38),"arcade_glass_amber")
	g.box("tin_teal",Vector3(-bank*w*.31,.37,-d*.427),Vector3(w*.23,.73,1.21))
	g.box("tower_bronze",Vector3(-bank*w*.31,.68,-d*.427+.31),Vector3(w*.23,.40,.36))
	var lobby := Vector3(entry,ceiling-.622,-d*.48)
	g.box("signal_steel",lobby+Vector3.UP*.178,Vector3(w*.45,.38,.44))
	g.box("neon_amber",lobby,Vector3(w*.394,.091,.283))
	for x: float in [entry-w*.217,entry+w*.219]:
		var pier := Vector3(x,ceiling*.482,-d*.337)
		g.box("tower_bronze",pier,Vector3(.38,ceiling-.18,.57))
		g.box("service_lens",pier+Vector3(0,.24,.30),Vector3(.295,.35,.070))

static func _mezzanine(g: SET, w: float, h: float, d: float, upper: float, use: int, bank: float) -> void:
	var head := upper+(5.54 if use==Use.PARCEL_HALL else 4.56)
	var rise := head-upper
	var back := -d+.75
	var plain := "passage_glass_ice" if use==Use.PARCEL_HALL else "passage_glass_amber"
	var deck := Vector3(-bank*w*.139,upper+.096,-d*.49)
	g.box("tower_bronze",deck,Vector3(w*.52,.14,d*.83))
	_door(g,bank*w*.351,back,minf(w*.23,2.36),upper)
	var glass_height := Vector2(upper+.55,head-.39)
	if use==Use.LODGING:
		for offset: float in [-.332,-.117,.12]:
			_window(g,w*offset*bank,back,Vector2(w*.172,rise*.72),glass_height,plain)
	else:
		_window(g,-bank*w*.131,back,Vector2(w*.64,rise*.69),glass_height,plain)
	for side: float in [-1.0,1.0]:
		var x := side*w*.31
		var cross := Vector3(x,upper+rise*.76,-d*.31)
		g.rod("plant_sill",cross,Vector3(x,head-.104,-d*.72),.16)
		var strip := Vector3(x,upper+rise*.48,-.13)
		g.box("tower_bronze",strip,Vector3(.27,rise-.77,.47))
		g.box(LENSES[use],strip+Vector3(0,.224,.249),Vector3(.115,rise*.48,.079))
	var end := Vector3(0,h-.45,.067)
	g.box("signal_steel",end,Vector3(w+.07,.48,.39))
	for position: float in [-.27,.27]:
		g.box(LENSES[use],end+Vector3(w*position,-.097,.212),Vector3(w*.334,.098,.072))

static func _upper_storeys(g: SET, w: float, h: float, d: float, upper: float, use: int, bank: float) -> void:
	var floor := upper+(5.54 if use==Use.PARCEL_HALL else 4.56)
	var roof := h-.93
	var plans := maxi(1,roundi((roof-floor)/(4.48 if use==Use.PARCEL_HALL else 3.76)))
	var pitch := (roof-floor)/float(plans)
	var finish: String = SKINS[use]
	for storey in plans:
		var sill := floor+float(storey)*pitch
		# Set the next occupied floor further inside the court, leaving the head
		# of the tall opening clear and letting light strike the return wall.
		var edge := minf(.69+float(storey)*.74,d*.475)
		var deck := Vector3(0,sill-.13,-(d+edge)*.5)
		g.box("signal_steel",deck,Vector3(w+.08,.37,d-edge+.055))
		g.box("gallery_tread",deck+Vector3.UP*.196,Vector3(w-.12,.09,d-edge))
		var lip := Vector3(0,sill-.067,-edge)
		g.box(finish,lip,Vector3(w+.11,.405,.38))
		for side: float in [-1.0,1.0]:
			var at := lip+Vector3(side*w*.432,-.95,-.62)
			g.rod("plant_sill",at,Vector3(at.x,lip.y-.23,lip.z+.05),.26)
		g.rail(lip+Vector3(-w*.476,.18,0),lip+Vector3(w*.476,.18,0),ceili(w/2.45))
		match use:
			Use.PARCEL_HALL:
				_parcel_storey(g,w,d,sill,pitch,bank,storey)
			Use.CANTEEN:
				_food_storey(g,w,d,sill,pitch,bank,storey)
			Use.LODGING:
				for bay in 3:
					var x := w*(float(bay)-1.0)*.29
					var glass := "closed_upper_glass" if (bay+storey)%3==1 else "plant_glass"
					_window(g,x,-d+.68,Vector2(w*.19,pitch*.56),Vector2(sill+.73,sill+pitch-.46),glass)
					if (bay+storey)%2==0:
						g.box("service_lens",Vector3(x+w*.119,sill+pitch*.60,-d+.90),Vector3(.14,.27,.15))
				for x: float in [-w*.36,w*.36]:
					g.box("tower_bronze",Vector3(x,sill+.154,-edge-.38),Vector3(w*.207,.31,.55))
		var lens := Vector3(w*.30*bank,sill-.313,-edge-.37)
		g.box("plant_sill",lens,Vector3(w*.188,.21,.45))
		g.box(LENSES[use],lens-Vector3.UP*.12,Vector3(w*.165,.076,.32))
	var crossing := Vector3(-bank*w*.385,(upper+roof)*.5,-d*.712)
	g.rod("tower_bronze",Vector3(crossing.x,upper+.17,crossing.z),
		Vector3(crossing.x,roof+.34,crossing.z),.34 if use==Use.PARCEL_HALL else .21)
	for y: float in [upper+1.10,floor+1.05,roof-.47]:
		g.box("plant_sill",Vector3(crossing.x,y,crossing.z),Vector3(.67,.27,.57))

static func _parcel_storey(g: SET, w: float, d: float, floor: float, pitch: float, bank: float, level: int) -> void:
	var freight := Vector3(bank*w*.25,floor+pitch*.46,-d+.78)
	g.box("chase_steel",freight,Vector3(w*.38,pitch*.83,.91))
	g.box("tin_gray",freight+Vector3.BACK*.503,Vector3(w*.327,pitch*.715,.19))
	g.box("waymark",freight+Vector3(0,pitch*.362,.63),Vector3(w*.27,.14,.12))
	var tray := freight+Vector3(-bank*w*.26,pitch*.39,1.12)
	g.rod("plant_sill",tray-Vector3.RIGHT*w*.423,tray+Vector3.RIGHT*w*.423,.23)
	_window(g,-bank*w*.152,-d+.87,Vector2(w*(.32 if level%2==0 else .36),pitch*.53),
		Vector2(floor+.88,floor+pitch-.47),"passage_glass_ice")

static func _food_storey(g: SET, w: float, d: float, floor: float, pitch: float, bank: float, level: int) -> void:
	var awning := Vector3(-bank*w*.156,floor+pitch-.52,-d+1.94)
	g.piece(g.box_mesh,"canvas_russet" if level%2==0 else "canvas_wheat",awning,
		Vector3(w*.58,.133,2.43),Basis(Vector3.RIGHT,-.19))
	g.box("tin_red",awning+Vector3(0,-.22,1.08),Vector3(w*.60,.207,.17))
	for bay in 2:
		var x := awning.x+(float(bay)-.5)*w*.256
		_window(g,x,-d+.61,Vector2(w*.222,pitch*.58),
			Vector2(floor+.65,floor+pitch-.72),"arcade_glass_amber")
		g.globe("service_lens",Vector3(x,awning.y-.39,awning.z+.50),Vector3(.37,.46,.33))
	var counter := Vector3(bank*w*.281,floor+.57,-d*.595)
	g.box("tower_bronze",counter,Vector3(w*.26,1.05,.97))
	g.box("roof_flashing",counter+Vector3.UP*.55,Vector3(w*.278,.092,1.18))

static func _service_return(g: SET, w: float, h: float, bank: float, use: int) -> void:
	# The curved lift core begins behind this pier. Vent cassettes and feed pipes service it from the end wall.
	var at := Vector3(-bank*(w*.5+6.72),h*.5,.052)
	var rise := h-.96
	var cover := "tower_bronze" if use==Use.LODGING else "chase_steel"
	g.box("tower_limestone",at,Vector3(3.92,rise,.18))
	for side: float in [-1.0,1.0]:
		g.box(cover,at+Vector3(side*1.64,0,.171),Vector3(.244,rise+.074,.29))
		g.box("plant_sill",at+Vector3(side*1.64,-rise*.5+.18,.184),Vector3(.53,.315,.42))
	for section in 3:
		var y := (.17+float(section)*.31)*rise-rise*.50
		var vent := at+Vector3(-bank*.37,y,.143)
		var height := rise*.226
		g.box(cover,vent,Vector3(2.02,height,.26))
		g.box("black",vent+Vector3.BACK*.147,Vector3(1.79,height-.30,.061))
		for slat in 7:
			var y_at := (float(slat)-3.0)*(height-.24)/7.0
			g.piece(g.box_mesh,"plant_sill",vent+Vector3(0,y_at,.251),Vector3(1.75,.12,.124),
				Basis(Vector3.RIGHT,.31))
		g.box("signal_steel",vent+Vector3(0,-height*.5-.19,.222),Vector3(2.12,.27,.33))
	var pipe_x := at.x+bank*.99
	var bottom := at.y-rise*.49
	var top := at.y+rise*.462
	for x: float in [pipe_x,pipe_x+bank*.36]:
		g.rod("plant_oxide",Vector3(x,bottom,.35),Vector3(x,top,.35),.17)
		for y: float in [bottom,top]:
			g.rod("tower_bronze",Vector3(x,y,-.18),Vector3(x,y,.35),.218)
		for fraction: float in [.17,.49,.76]:
			var y := lerpf(bottom,top,fraction)
			g.box("tower_bronze",Vector3(x,y,.178),Vector3(.26,.164,.46))
	var fixture := Vector3(at.x,at.y+1.63,.47)
	g.box("signal_steel",fixture+Vector3.UP*.131,Vector3(1.22,.29,.81))
	g.box("service_lens" if use==Use.LODGING else "waymark",fixture,Vector3(1.03,.073,.52))
	var tint := Color("fbc594") if use==Use.LODGING else Color("8ebfd5")
	var target := Vector3(at.x,at.y-3.90,.211)
	var light := LIGHTING._wash(g.root,"LiftPierDownlight",fixture+Vector3(0,-.13,.14),target,
		tint,17.4,12.7,46.0,.83)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 136.0
	light.distance_fade_length = 36.0
	BOUNCE.mark(light,target,Vector2(4.7,4.4),.63)

static func _header(g: SET, w: float, upper: float, title: String, use: int) -> void:
	var sign_at := Vector3(0,upper-.405,.22)
	var venue: String = SKINS[use]
	var width := w*(.79 if use==Use.PARCEL_HALL else .69)
	g.box("signal_steel",sign_at,Vector3(width+.35,.87,.35))
	g.box(venue,sign_at+Vector3.BACK*.196,Vector3(width,.71,.089))
	STREET_SIGNS.place_face(g,Transform3D(Basis.IDENTITY,sign_at),Vector3(0,0,.250),Vector2(width-.12,.64),"h",int(use)+roundi(w))
	var lip := sign_at+Vector3(0,-.436,.36)
	var bracket := Basis(Vector3.RIGHT,.145 if use==Use.CANTEEN else .036)
	g.piece(g.box_mesh,venue,lip,Vector3(w*.89,.19,1.44),bracket)
	g.box(LENSES[use],lip+Vector3(0,-.140,.659),Vector3(w*.51,.078,.12))

static func _window(g: SET, x: float, z: float, size: Vector2, levels: Vector2, glass: String) -> void:
	var height := minf(size.y,levels.y-levels.x)
	var center := Vector3(x,levels.x+height*.50,z)
	g.box("signal_steel",center-Vector3.BACK*.384,Vector3(size.x+.31,height+.30,.86))
	g.piece(g.pane_mesh,glass,center+Vector3.BACK*.056,Vector3(size.x,height,1.0))
	for trim: float in [-.50,0.0,.50]:
		g.box("tower_bronze",center+Vector3(size.x*trim,0,.13),Vector3(.13,height+.15,.18))

static func _door(g: SET, x: float, z: float, width: float, floor: float) -> void:
	var center := Vector3(x,floor+1.13,z)
	var size := Vector3(width,2.26,.25)
	g.box("signal_steel",center-Vector3.BACK*.443,size+Vector3(.29,.28,.80))
	g.box("tin_gray",center,size)
	g.piece(g.pane_mesh,"closed_upper_glass",center+Vector3(0,.35,.146),Vector3(width*.73,.77,1.0))
	g.box("service_lens",center+Vector3(0,1.22,.20),Vector3(width*.67,.092,.09))

static func _fixture(g: SET, at: Vector3, target: Vector3, tint: Color, use: int, power: float) -> void:
	g.box("chase_steel",at+Vector3.UP*.12,Vector3(.89,.26,.52))
	g.box(LENSES[use],at-Vector3.UP*.031,Vector3(.76,.074,.40))
	var reach := clampf(at.distance_to(target)+4.77,9.3,11.7)
	var light := LIGHTING._wash(g.root,"ApproachFixture",at-Vector3.UP*.105,target,tint,power,reach,52.0,.86)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 158.0
	light.distance_fade_length = 44.0
	BOUNCE.mark(light,target,Vector2(8.17,4.45),.72)
