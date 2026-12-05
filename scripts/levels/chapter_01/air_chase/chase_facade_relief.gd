extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")

enum { PRECAST, CLERESTORY, PLANT, LODGING }

const FLOOR_PITCH := [4.88,5.48,6.15,3.91]
const BAY_PITCH := [6.22,7.60,7.30,4.15]
const TREATMENTS := ["plant_glass","room_glass","arcade_glass_amber","arcade_glass_ice"]
const SERVICE_SPANS := [Vector2(.108,.276),Vector2(-.396,-.186),
	Vector2(-.157,.203),Vector2(.045,.235)]
const HIGH_OFFICE_LEVEL := 2.5

static func build(g: SET, wall: Transform3D, extent: float, bounds: Vector2, style: int, seed: int) -> void:
	var width := extent*.84
	if width<10.70:
		_window_wing(g,wall,width,bounds,style,seed)
		return
	# Anchor the vertical divisions to the parcel so adjacent floor runs share the same service core.
	var address := roundi(wall.origin.x*1.38)+roundi(wall.origin.z*.77)
	var hand := -1.0 if posmod(address,4) in [0,3] else 1.0
	var span: Vector2 = SERVICE_SPANS[style]
	span = span if hand>0.0 else Vector2(-span.y,-span.x)
	span += Vector2.ONE*float(posmod(address,3)-1)*.032
	span *= width
	for wing: Vector2 in [Vector2(-width*.50,span.x-.118),Vector2(span.y+.118,width*.50)]:
		var frame := wall.translated_local(Vector3((wing.x+wing.y)*.50,0,0))
		var wing_width := wing.y-wing.x
		if wing_width>=2.9:
			_window_wing(g,frame,wing_width,bounds,style,seed+roundi(wing.x*2.17))
		else:
			_part(g,frame,"tower_slate",Vector3(0,(bounds.x+bounds.y)*.50,.035),
				Vector3(wing_width,bounds.y-bounds.x,.171))
	var shaft := wall.translated_local(Vector3((span.x+span.y)*.50,0,0))
	_service_core(g,shaft,span.y-span.x,bounds,style,address)

static func _window_wing(g: SET, wall: Transform3D, width: float, bounds: Vector2, style: int, seed: int) -> void:
	var height := bounds.y-bounds.x
	var floors := clampi(roundi(height/float(FLOOR_PITCH[style])),1,7)
	# Machinery and concourses occupy taller spaces than the older flats beside them.
	if style in [CLERESTORY,PLANT] and width>8.4 and height>=9.5:
		floors = maxi(1,roundi(height/(6.5 if style==CLERESTORY else 7.15)))
	var floor_height := height/float(floors)
	var finish := "tower_slate" if style in [CLERESTORY,PLANT] else "tower_limestone"
	for story in floors:
		var frame := wall.translated_local(Vector3(0,bounds.x+float(story)*floor_height,0))
		var course := seed+story*17
		match style:
			PRECAST:
				_precast_floor(g,frame,width,floor_height,course)
			CLERESTORY:
				_clerestory_floor(g,frame,width,floor_height,course)
			PLANT:
				_plant_floor(g,frame,width,floor_height,course)
			LODGING:
				_lodging_floor(g,frame,width,floor_height,course)
	_part(g,wall,finish,Vector3(0,bounds.y-.117,.10),Vector3(width+.17,.252,.30))
	for side: float in [-1.0,1.0]:
		var edge := side*(width*.50-.13)
		var post := Vector3(edge,(bounds.x+bounds.y)*.50,.116)
		_part(g,wall,finish,post,Vector3(.28,height,.326))
		if style==PLANT or (style==LODGING and absf(side+float(posmod(seed,5)-2)*.49)<.86):
			_riser(g,wall,edge-side*.43,bounds,style==PLANT)

static func _service_core(g: SET, frame: Transform3D, width: float, bounds: Vector2, style: int, address: int) -> void:
	var height := bounds.y-bounds.x
	var side := -1.0 if posmod(address,2)==0 else 1.0
	var center := Vector3(0,(bounds.x+bounds.y)*.50,.03)
	var housing := "old_mineralwall" if style==LODGING else "tower_slate"
	_part(g,frame,housing,center,Vector3(width,height,.169))
	for flank: float in [-1.0,1.0]:
		_part(g,frame,"tower_bronze",center+Vector3(flank*(width*.50-.077),0,.116),
			Vector3(.148,height,.27))
	var runs := maxi(1,roundi(height/(7.15 if style==PLANT else 5.60)))
	var pitch := height/float(runs)
	for story in runs:
		var floor := bounds.x+float(story)*pitch
		var plate := Vector3(0,floor+pitch*.50,.126)
		var upper := Vector3(0,floor+pitch-.155,.109)
		_part(g,frame,"chase_steel",upper,Vector3(width-.11,.102,.178))
		match style:
			LODGING:
				var window := plate+Vector3(side*width*.132,pitch*.087,-.006)
				_aperture(g,frame,window,Vector2(width*.43,pitch*.353),"plant_glass",1)
				_part(g,frame,"tower_bronze",window+Vector3(0,-pitch*.226,.116),
					Vector3(width*.62,.233,.445))
			PLANT:
				var vent := plate+Vector3(-side*width*.129,0,.087)
				var grille := Vector2(width*.533,pitch*.59)
				_part(g,frame,"plant_sill",vent,Vector3(grille.x,grille.y,.15))
				for rib in 5:
					_part(g,frame,"signal_steel",vent+Vector3(0,(float(rib)-2.0)*grille.y*.178,.101),
						Vector3(grille.x-.091,.133,.158))
				if posmod(story+address,3)==0:
					_part(g,frame,"service_lens",vent+Vector3(width*.306,-grille.y*.37,.083),
						Vector3(.275,.086,.045))
			_:
				var vent := plate+Vector3(-side*width*.125,-pitch*.225,.063)
				_part(g,frame,"tower_bronze",vent,Vector3(width*.384,.55,.208))
				for rib in 3:
					_part(g,frame,"plant_sill",vent+Vector3(0,(float(rib)-1.0)*.144,.115),
						Vector3(width*.342,.062,.075))
				var stain := plate-Vector3.BACK*.003+Vector3.DOWN*pitch*.184
				g.piece(g.pane_mesh,"runoff",frame*stain,Vector3(width*.73,pitch*.573,1.0),frame.basis)
	_riser(g,frame,side*width*.324,bounds,style in [CLERESTORY,PLANT])

static func _precast_floor(g: SET, frame: Transform3D, width: float, height: float, seed: int) -> void:
	var plate := Vector3(0,.31,.078)
	_part(g,frame,"tower_limestone",plate,Vector3(width,.62,.33))
	_part(g,frame,"tower_bronze",plate+Vector3(0,.27,.161),Vector3(width+.073,.14,.15))
	var bays := clampi(roundi(width/float(BAY_PITCH[PRECAST])),1,6)
	var pitch := (width-.88)/float(bays)
	for bay in bays:
		var at := (float(bay)+.50-float(bays)*.50)*pitch
		var span := pitch*(.82 if (seed+bay)%4!=2 else .63)-.15
		var center := Vector3(at,height*(.587 if posmod(seed+bay,3)==2 else .523),.097)
		var glazing := "room_glass" if (seed+bay)%3!=0 else "arcade_glass_amber"
		_aperture(g,frame,center,Vector2(span,height*.410),glazing,3 if span>=3.21 else 2)
		var lintel := Vector3(at,height*.859,.189)
		_part(g,frame,"tower_slate",lintel,Vector3(pitch-.121,.252,.384))
		var girt := Vector3(at-pitch*.50+.067,height*.47,.103)
		_part(g,frame,"tower_limestone",girt,Vector3(.244,height*.65,.35))
		if (bay+seed)%4==1:
			_part(g,frame,"signal_steel",center+Vector3(span*.392,-.199,.151),Vector3(span*.219,height*.377,.100))
			var stain := frame*Vector3(at-span*.18,height*.191,.251)
			g.piece(g.pane_mesh,"runoff",stain,Vector3(span*.61,height*.219,1.0),frame.basis)

static func _clerestory_floor(g: SET, frame: Transform3D, width: float, height: float, seed: int) -> void:
	var bays := clampi(roundi(width/float(BAY_PITCH[CLERESTORY])),1,5)
	var pitch := width/float(bays)
	var sill := Vector3(0,height*.111,.164)
	_part(g,frame,"tower_slate",sill,Vector3(width,.88,.39))
	_part(g,frame,"plant_sill",sill+Vector3(0,.382,.131),Vector3(width+.12,.162,.221))
	for bay in bays:
		var center := Vector3((float(bay)+.50-float(bays)*.50)*pitch,height*.548,.095)
		var extent := Vector2(pitch*(.85 if posmod(seed+bay,4)<2 else .69)-.18,height*.616)
		var glass := "arcade_glass_ice" if (seed+bay*2)%4==0 else "plant_glass"
		_aperture(g,frame,center,extent,glass,3)
		var upright := center-Vector3(pitch*.50-.133,0,-.087)
		_part(g,frame,"tower_limestone",upright,Vector3(.294,height*.91,.38))
		_part(g,frame,"plant_sill",upright+Vector3.BACK*.219,Vector3(.092,height*.84,.09))
		if (seed+bay)%3!=0:
			var belt := center+Vector3(0,extent.y*.094,.084)
			_part(g,frame,"chase_steel",belt,Vector3(extent.x,.113,.142))
		if (seed+bay)%5==1:
			var source := center+Vector3(extent.x*.18,extent.y*.403,.102)
			_part(g,frame,"cold_window",source,Vector3(extent.x*.57,.113,.049))

static func _plant_floor(g: SET, frame: Transform3D, width: float, height: float, seed: int) -> void:
	var rooms := clampi(roundi(width/float(BAY_PITCH[PLANT])),1,5)
	var pitch := width/float(rooms)
	_part(g,frame,"chase_steel",Vector3(0,.26,.141),Vector3(width,.52,.44))
	for bay in rooms:
		var x := (float(bay)+.50-float(rooms)*.50)*pitch
		var housing := Vector3(x,height*.52,.075)
		var broad := pitch-.54
		if (seed+bay)%3!=0:
			var unit := housing+Vector3(0,0,.075)
			var louvers := pitch*(.65 if (seed+bay)%2==0 else .43)
			_part(g,frame,"tower_bronze",unit,Vector3(broad,height*.74,.29))
			_part(g,frame,"signal_steel",unit+Vector3(-broad*.16,0,.18),Vector3(louvers,height*.61,.11))
			for rail in 4:
				var y := (float(rail)-1.5)*height*.125
				_part(g,frame,"plant_sill",unit+Vector3(-broad*.16,y,.281),Vector3(louvers-.089,.112,.153))
			var tab := unit+Vector3(broad*.343,-height*.19,.19)
			_part(g,frame,"plant_oxide",tab,Vector3(.48,.72,.18))
			_part(g,frame,"warm_window",tab+Vector3(0,.17,.099),Vector3(.232,.095,.034))
		else:
			_aperture(g,frame,housing+Vector3.UP*.61,Vector2(broad*.83,height*.387),"arcade_glass_ice",3)
			_part(g,frame,"tower_slate",housing-Vector3.UP*(height*.235),Vector3(broad,.84,.33))
		_part(g,frame,"tower_slate",housing+Vector3(-pitch*.452,0,.122),Vector3(.403,height-.19,.373))
		if (bay+seed)%4==0:
			var badge := housing+Vector3(broad*.23,height*.27,.141)
			_part(g,frame,"signal_steel",badge,Vector3(.88,.34,.193))
			_part(g,frame,"waymark",badge+Vector3.BACK*.111,Vector3(.66,.070,.052))

static func _lodging_floor(g: SET, frame: Transform3D, width: float, height: float, seed: int) -> void:
	var balconies := clampi(roundi(width/float(BAY_PITCH[LODGING])),1,8)
	var pitch := width/float(balconies)
	var row := Vector3(0,.143,.151)
	_part(g,frame,"tower_sandstone",row,Vector3(width+.097,.308,.41))
	for bay in balconies:
		var variant := posmod(seed+bay*11,5)
		var x := (float(bay)+.50-float(balconies)*.50)*pitch
		x += float(variant-2)*.080
		var span := pitch*(.81 if variant==1 else .66)
		var window := Vector3(x,height*(.592 if variant==1 else .539),.098)
		var room: String = TREATMENTS[variant%TREATMENTS.size()]
		_aperture(g,frame,window,Vector2(span,height*.516),room,2 if variant<4 else 1)
		if variant in [0,2]:
			var landing := Vector3(x,height*.221,.273)
			_part(g,frame,"tower_bronze",landing,Vector3(span+.19,.275,.68))
			_part(g,frame,"chase_steel",landing+Vector3(0,.16,.243),Vector3(span+.21,.08,.19))
			var lip := landing+Vector3(0,.16,.457)
			g.rod("plant_sill",frame*(lip+Vector3(-span*.48,.662,0)),frame*(lip+Vector3(span*.48,.662,0)),.066)
			for rail: float in [-.46,.0,.46]:
				_part(g,frame,"chase_steel",lip+Vector3(span*rail,.331,0),Vector3(.071,.682,.089))
		elif variant==3:
			var shade := Vector3(x,height*.86,.23)
			_part(g,frame,"tin_gray_roof",shade,Vector3(span+.61,.183,.65))
			_part(g,frame,"roof_flashing",shade-Vector3.UP*.132+Vector3.BACK*.27,Vector3(span+.56,.151,.102))
		else:
			var vent := Vector3(x+span*.223,height*.199,.274)
			_part(g,frame,"plant_oxide",vent,Vector3(.57,.367,.319))
			_part(g,frame,"chase_steel",vent+Vector3.BACK*.177,Vector3(.39,.23,.066))

static func corner(g: SET, frame: Transform3D, width: float, bounds: Vector2, style: int,
		seed: int, practical := false) -> void:
	var height := bounds.y-bounds.x
	var center := Vector3(0,(bounds.x+bounds.y)*.50,.032)
	var face := "tower_bronze" if style==CLERESTORY else "old_sootwall"
	_part(g,frame,face,center,Vector3(width+.028,height,.209))
	for shift: float in [-.42,.42]:
		_part(g,frame,"chase_steel",center+Vector3(width*shift,0,.164),Vector3(.141,height,.29))
	if practical:
		_corner_lamp(g,frame,width,bounds,seed%3==0)
	if style==PLANT:
		for shift: float in [-.21,.22]:
			_riser(g,frame,width*shift,bounds,true)
		return
	var floors := maxi(1,roundi(height/4.66))
	var step := height/float(floors)
	for story in floors:
		var sill := bounds.x+step*(float(story)+.211)
		var glass := "plant_glass" if (seed+story)%3!=0 else ("arcade_glass_amber" if style==LODGING else "arcade_glass_ice")
		var at := Vector3(0,sill+step*.29,.178)
		_aperture(g,frame,at,Vector2(width*.67,step*.58),glass,2 if width>2.34 else 1)
		_part(g,frame,"tower_slate",Vector3(0,sill-.139,.235),Vector3(width+.17,.276,.488))

static func _corner_lamp(g: SET, frame: Transform3D, width: float, bounds: Vector2,
		warm: bool) -> void:
	var base := Vector3(-width*.31,bounds.y-.48,.18)
	var caps := base+Vector3(0,-.09,.51)
	_part(g,frame,"plant_sill",base,Vector3(.39,.44,.47))
	_part(g,frame,"chase_steel",caps,Vector3(.43,.29,.81))
	_part(g,frame,"service_lens" if warm else "waymark",caps+Vector3.DOWN*.141,Vector3(.34,.050,.57))
	var tint := Color("ffb981") if warm else Color("9dbdce")
	var light := LIGHTING._wash(g.root,"CornerInspectionLamp",frame*(caps+Vector3.DOWN*.18),
		frame*Vector3(width*.07,maxf(bounds.x+.31,bounds.y-6.7),.12),tint,8.40,11.8,38.0,.78)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 84.0
	light.distance_fade_length = 35.0

static func rotunda_bay(g: SET, frame: Transform3D, width: float, height: float,
		seed: int) -> void:
	var courses: Array[Vector2] = [
		Vector2(1.19,4.41),Vector2(4.95,7.87),Vector2(8.96,12.34),
		Vector2(12.90,17.30),Vector2(18.58,21.89),Vector2(22.42,height-.67),
	]
	_part(g,frame,"tower_bronze",Vector3(-width*.473,height*.50,.088),Vector3(.138,height-.97,.286))
	for i in courses.size():
		var band := courses[i]
		var center := Vector3(0,(band.x+band.y)*.50,.091)
		var variant := (i*3+seed)%9
		if variant in [1,5,8]:
			_part(g,frame,"signal_steel",center,Vector3(width*.924,band.y-band.x,.20))
			for fin in 4:
				var strip := center+Vector3(0,(float(fin)-1.5)*(band.y-band.x)*.214,.117)
				_part(g,frame,"chase_steel",strip,Vector3(width*.85,.101,.118))
			continue
		var glass := "plant_glass" if variant%2==0 else "arcade_glass_amber"
		if i in [1,3] and variant in [0,3]:
			glass = "arcade_glass_ice"
		_aperture(g,frame,center,Vector2(width*.79,band.y-band.x-.35),glass,1)
		if i==0 or i==3:
			_part(g,frame,"tower_bronze",Vector3(0,band.x+.47,.177),Vector3(width*.89,.22,.271))
			if variant==3:
				_part(g,frame,"warm_window",Vector3(0,band.x+.48,.317),Vector3(width*.57,.069,.044))

static func _riser(g: SET, frame: Transform3D, x: float, bounds: Vector2, plant: bool) -> void:
	var z := .398 if plant else .27
	var start := Vector3(x,bounds.x+.116,z)
	var finish := Vector3(x,bounds.y-.215,z)
	var pipe := .234 if plant else .167
	g.rod("plant_oxide",frame*start,frame*finish,pipe)
	for t: float in [.14,.43,.71,.94]:
		var collar := start.lerp(finish,t)
		g.rod("plant_sill",frame*(collar-Vector3.UP*.105),frame*(collar+Vector3.UP*.105),pipe+.075)
		_part(g,frame,"chase_steel",collar-Vector3.BACK*z*.51,Vector3(.27,.25,z+.12))
	g.rod("signal_steel",frame*start,frame*(start-Vector3.BACK*(z+.10)),pipe)
	g.rod("signal_steel",frame*finish,frame*(finish-Vector3.BACK*(z+.10)),pipe)

static func _aperture(g: SET, frame: Transform3D, at: Vector3, size: Vector2, glass: String, panes: int) -> void:
	_part(g,frame,"black",at-Vector3.BACK*.043,Vector3(size.x+.182,size.y+.235,.147))
	var address := frame*at
	if address.y>HIGH_OFFICE_LEVEL:
		# Entire suites go dark together across a few adjacent openings.
		var suite := posmod(floori(address.z/15.8)+floori(address.y/5.5)*3+roundi(address.x*.31),7)
		if address.y>4.10 and suite<3:
			glass = "closed_upper_glass"
		elif glass.begins_with("arcade_glass_"):
			glass = glass.replace("arcade_glass_","upper_glass_")
	var width := size.x/float(panes)
	var center := at+Vector3.BACK*.038
	if glass in ["plant_glass","closed_upper_glass"]:
		# All panes of this opening look into the same room behind the metal mullions.
		g.piece(g.pane_mesh,glass,frame*center,Vector3(size.x-.084,size.y-.09,1.0),frame.basis)
	else:
		for pane in panes:
			var p := center+Vector3.RIGHT*((float(pane)+.5)*width-size.x*.5)
			g.piece(g.pane_mesh,glass,frame*p,Vector3(width-.084,size.y-.09,1.0),frame.basis)
	for mullion in range(1,panes):
		var post := center+Vector3.RIGHT*(float(mullion)*width-size.x*.5)
		_part(g,frame,"chase_steel",post,Vector3(.075,size.y,.184))
	_part(g,frame,"plant_sill",at+Vector3(0,-size.y*.51,.092),Vector3(size.x+.19,.102,.29))
	_part(g,frame,"chase_steel",at+Vector3(0,size.y*.51,.107),Vector3(size.x+.21,.118,.26))

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
