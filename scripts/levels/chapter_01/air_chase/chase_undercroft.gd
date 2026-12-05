extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const SCATTER := preload("res://scripts/levels/chapter_01/air_chase/chase_light_scatter.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const MARKET := preload("res://scripts/levels/chapter_01/air_chase/chase_market.gd")
const FOUNDATION := preload("res://scripts/levels/chapter_01/air_chase/chase_market_foundation.gd")
const HIGHRISES := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
const FRONTAGES := preload("res://scripts/levels/chapter_01/air_chase/chase_frontages.gd")
const SHAFT_GALLERIES := preload("res://scripts/levels/chapter_01/air_chase/chase_shaft_galleries.gd")
const STREET_BOUNCE := preload("res://scripts/levels/chapter_01/air_chase/chase_street_bounce.gd")

const FLOODLIT_SHAFTS := [0,2,4,5,8,10,12]

# Position, upper landing height, bank. The higher equipment alternates with open spans.
const LANDINGS := [
	Vector3(13.1,-45.8,-1), Vector3(63.4,-40.3,1), Vector3(10.9,-51.2,1),
	Vector3(63.8,-44.4,-1), Vector3(15.4,-42.8,1), Vector3(64.4,-50.1,-1),
	Vector3(12.6,-46.9,-1), Vector3(65.1,-42.6,1), Vector3(13.3,-49.6,-1),
	Vector3(63.7,-43.4,1), Vector3(11.3,-51.1,1), Vector3(65.0,-45.1,-1),
	Vector3(13.2,-41.8,-1), Vector3(63.8,-47.3,1),
]
const TRUSS_SPANS := [0,3,6,8,11,13]
const TALL_PLANTS := [0,4,6,10,12]
# Addresses inside the wider wells, with the service bank and the machinery type.
const WELL_EXCHANGES := {
	0: Vector3(40.5,-1,0), 4: Vector3(49.5,-1,1), 5: Vector3(22.5,1,2), 7: Vector3(51.5,1,0),
	8: Vector3(49.5,-1,2), 10: Vector3(40.5,1,1), 11: Vector3(46.3,1,0), 13: Vector3(49.5,1,2),
}
enum Headworks { INTAKE, HOIST, VALVES }
const WIDE_WELL_HEADWORKS := {
	0: Headworks.INTAKE, 4: Headworks.HOIST, 5: Headworks.VALVES, 7: Headworks.VALVES,
	8: Headworks.INTAKE, 10: Headworks.HOIST, 11: Headworks.HOIST, 13: Headworks.INTAKE,
}

# Offset along the crown and toward the shaft, clear of the market bridge landings.
const MARKET_HEADS := {
	0:Vector2(-1.51,.46), 4:Vector2(1.18,.46), 7:Vector2(1.30,.46),
	8:Vector2(-1.28,.46), 11:Vector2(2.66,1.02), 13:Vector2(-.95,.46),
}

static func build(g: SET, west: Array[HIGHRISES.Parcel], east: Array[HIGHRISES.Parcel], sector: int) -> void:
	var landing: Vector3 = LANDINGS[sector]
	var address := sector*ROUTE.SECTOR_LENGTH+landing.x
	var slot := int(landing.x>33.0)
	var west_lot := west[slot]
	var east_lot := east[slot]
	# Set the pier to the outside of the open market shaft, far below the flight lanes.
	var at := Vector3(MARKET.bank_axis(address)+landing.z*4.2,landing.y,-address)
	var frame := Transform3D(Basis(Vector3.UP,-landing.z*PI*.5),at)
	var width := 3.6+float(sector%3)*.76
	var depth := 3.45+float((sector+1)%3)*.51
	var extent := Vector2(width,depth)
	_base(g,frame,extent,landing.z,west_lot,east_lot,sector)
	if sector in TALL_PLANTS:
		_pressure_plant(g,frame,extent,sector)
	elif sector in [1,7,9]:
		_exhaust_heads(g,frame,extent)
	else:
		_lift_head(g,frame,extent,sector)
	var crossing_y := at.y-11.6-float(sector%3)*2.8
	var outside := _shaft_door(g,frame,crossing_y,-depth*.50)
	_bridge(g,FOUNDATION.service_door(g,address,crossing_y,landing.z),outside,sector)
	if sector in TRUSS_SPANS:
		var inside := _shaft_door(g,frame,crossing_y,depth*.50)
		_bridge(g,inside,FOUNDATION.service_door(g,address+1.04,crossing_y,-landing.z),sector)
	_lighting(g,frame,extent,landing.z,sector)
	_shaft_inspection_bays(g,sector)
	SHAFT_GALLERIES.build(g,sector)
	if sector in FLOODLIT_SHAFTS:
		_market_flood(g,sector)
	if WELL_EXCHANGES.has(sector):
		_well_exchange(g,sector,WELL_EXCHANGES[sector])

static func _base(g: SET, frame: Transform3D, extent: Vector2, bank: float,
		west: HIGHRISES.Parcel, east: HIGHRISES.Parcel, sector: int) -> void:
	var height := frame.origin.y-HIGHRISES.DEEP_FOUNDATION
	var width := extent.x
	var depth := extent.y
	_part(g,frame,"tower_slate",Vector3(0,-height*.50,0),Vector3(width,height,depth))
	_part(g,frame,"signal_steel",Vector3(0,-5.5,0),Vector3(width+.44,.63,depth+.52))
	for side: float in [-1.0,1.0]:
		var buttress_x := side*(width*.50-.57)
		_part(g,frame,"chase_steel",Vector3(buttress_x,-height*.50,depth*.52),Vector3(.45,height-.82,.59))
		for level: float in [-10.5,-17.3,-25.4]:
			_part(g,frame,"plant_sill",Vector3(buttress_x,level,depth*.57),Vector3(.69,.35,.24))
	var footing_y := -94.0-float(sector%3)*4.1
	var left := west.bridge_end(-frame.origin.z,footing_y,1.1,2.2)
	var right := east.bridge_end(-frame.origin.z,footing_y,1.1,2.2)
	# The lowest crossbeam keys into the tower foundations on both sides.
	_beam(g,"tower_slate",left,right,5.9,4.6)
	var return_y := -77.0-float(sector%4)*3.14
	var inlet := frame*Vector3(-width*.33,-8.37,depth*.43)
	var base := Vector3(inlet.x,return_y,inlet.z)
	var lot := west if bank<0.0 else east
	var port := lot.bridge_end(-inlet.z-.78,return_y,1.1,2.0)
	var elbow := Vector3(inlet.x-bank*1.13,inlet.y,inlet.z)
	FRONTAGES._bent_pipe(g,Transform3D.IDENTITY,PackedVector3Array([
		inlet,elbow,Vector3(elbow.x,base.y,base.z),port,
	]),"tower_bronze",.94+float(sector%2)*.38)

static func _exhaust_heads(g: SET, frame: Transform3D, extent: Vector2) -> void:
	_part(g,frame,"signal_steel",Vector3(0,-.17,0),Vector3(extent.x+.43,.34,extent.y+.39))
	for side: float in [-1.0,1.0]:
		var start := Vector3(side*extent.x*.26,-.8,-side*.68)
		var bend := start+Vector3.UP*(3.9+side*1.1)
		var outlet := bend+Vector3(0,0,1.7+side*.50)
		FRONTAGES._bent_pipe(g,frame,PackedVector3Array([start,bend,outlet]),"signal_steel",1.32)
		g.rod("plant_sill",frame*(outlet-Vector3.BACK*.17),frame*outlet,1.48)
		g.rod("black",frame*(outlet-Vector3.BACK*.097),frame*(outlet+Vector3.BACK*.025),1.07)
		_part(g,frame,"service_lens",Vector3(start.x,-1.52,extent.y*.52),Vector3(.32,.11,.086))

static func _lift_head(g: SET, frame: Transform3D, extent: Vector2, sector: int) -> void:
	var height := 2.93+float(sector%3)*.83
	var cabin := Vector3(-extent.x*.14,height*.5,-extent.y*.14)
	_part(g,frame,"chase_steel",cabin,Vector3(extent.x*.68,height,extent.y*.67))
	_part(g,frame,"plant_oxide",cabin+Vector3.UP*(height*.5+.084),Vector3(extent.x*.75,.21,extent.y*.74))
	var front := cabin+Vector3(0,-.20,extent.y*.34)
	_part(g,frame,"signal_steel",front,Vector3(extent.x*.59,height*.72,.22))
	for i in 3:
		var slit := front+Vector3((float(i)-1.0)*extent.x*.179,.27,.13)
		_part(g,frame,"cold_window",slit,Vector3(extent.x*.129,height*.38,.07))
	var mast := Vector3(extent.x*.32,0,-extent.y*.30)
	g.rod("chase_steel",frame*mast,frame*(mast+Vector3.UP*(height+1.38)),.35)
	g.globe("ad_coral",frame*(mast+Vector3.UP*(height+1.49)),Vector3.ONE*.26)
	var half := extent.x*.495
	g.rail(frame*Vector3(-half,.02,extent.y*.49),frame*Vector3(half,.02,extent.y*.49),2)

static func _pressure_plant(g: SET, frame: Transform3D, extent: Vector2, sector: int) -> void:
	# Upper equipment sits on the full shaft while the taller risers end below the market floor.
	var height := -31.96-frame.origin.y
	var shoulder := height*.49
	var deck_width := extent.x*.91
	var deck_depth := extent.y*.83
	_part(g,frame,"tower_slate",Vector3(-extent.x*.11,shoulder*.50,-extent.y*.04),
		Vector3(deck_width,shoulder,deck_depth))
	_part(g,frame,"signal_steel",Vector3(-extent.x*.11,shoulder,-extent.y*.04),
		Vector3(deck_width+.53,.55,deck_depth+.62))
	if sector in [0,6,12]:
		for column: float in [-1.0,1.0]:
			var cap := height-(0.24 if column<0 else 2.96)
			var base := Vector3(column*extent.x*.253,shoulder-.25,-column*.317)
			var upper := Vector3(base.x,cap,base.z)
			var loop := PackedVector3Array([base,upper,upper+Vector3(0,0,.89+column*.21)])
			FRONTAGES._bent_pipe(g,frame,loop,"signal_steel",1.19 if column<0 else .91)
			var joint := upper-Vector3.UP*1.84
			g.rod("plant_sill",frame*(joint-Vector3.UP*.16),frame*(joint+Vector3.UP*.16),1.55 if column<0 else 1.19)
			var cap_lip := upper+Vector3.BACK*(.89+column*.21)
			g.rod("chase_steel",frame*(cap_lip-Vector3.BACK*.11),frame*cap_lip,1.35 if column<0 else 1.06)
	else:
		var cap := Vector3(-extent.x*.15,height-.31,-.27)
		_part(g,frame,"tower_slate",cap-Vector3.UP*(height-shoulder)*.50,
			Vector3(deck_width*.64,height-shoulder,deck_depth*.70))
		_part(g,frame,"plant_oxide",cap,Vector3(deck_width*.73,.46,deck_depth*.76))
		var face := Vector3(cap.x,height-2.86,cap.z+deck_depth*.364)
		_part(g,frame,"signal_steel",face,Vector3(deck_width*.49,2.65,.225))
		for slat in 5:
			_part(g,frame,"chase_steel",face+Vector3(0,(float(slat)-2.0)*.421,.128),
				Vector3(deck_width*.447,.188,.17))
	var duct_z := deck_depth*.46
	var front := Vector3(-extent.x*.28,shoulder-1.65,duct_z)
	var ports := PackedVector3Array([front+Vector3.FORWARD*.29,front+Vector3.BACK*.94,
		front+Vector3(0,-3.7,.94),front+Vector3(.66,-4.2,.14)])
	FRONTAGES._bent_pipe(g,frame,ports,"tower_bronze",.49)
	var deck := Vector3(extent.x*.14,shoulder-.43,duct_z+.27)
	_part(g,frame,"plant_sill",deck,Vector3(.92,.235,.80))
	_part(g,frame,"waymark",deck+Vector3(0,-.13,.17),Vector3(.63,.072,.41))
	var light := LIGHTING._wash(g.root,"PressurePlantWorkLight",frame*(deck-Vector3.UP*.22),
		frame*Vector3(-1.26,shoulder-14.1,duct_z+6.7),Color("b6c6d7"),12.8,21.0,46.0,1.19)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 143.0
	light.distance_fade_length = 38.0

static func _shaft_door(g: SET, frame: Transform3D, y: float, face: float) -> Vector3:
	var level := y-frame.origin.y
	var normal := signf(face)
	_part(g,frame,"plant_sill",Vector3(0,level+1.25,face),Vector3(1.82,2.68,.29))
	_part(g,frame,"signal_steel",Vector3(0,level+1.12,face+normal*.16),Vector3(1.34,2.20,.095))
	_part(g,frame,"waymark",Vector3(0,level+2.51,face+normal*.19),Vector3(.81,.082,.17))
	return frame*Vector3(0,level,face+normal*.08)

static func _bridge(g: SET, from: Vector3, to: Vector3, sector: int) -> void:
	var length := from.distance_to(to)
	var frame := Transform3D(Basis.looking_at((to-from).normalized(),Vector3.UP,true),(from+to)*.5)
	var width := 1.76+float(sector%3)*.48
	var depth := 1.08+float(sector%2)*.72
	_part(g,frame,"gallery_tread",Vector3(0,-.13,0),Vector3(width,.28,length+.34))
	for side: float in [-1.0,1.0]:
		var x := side*width*.475
		g.rail(frame*Vector3(x,.02,-length*.50),frame*Vector3(x,.02,length*.50),ceili(length/4.1))
		_part(g,frame,"chase_steel",Vector3(x,-depth,0),Vector3(.21,.32,length))
		var bays := maxi(2,roundi(length/4.9))
		for i in bays:
			var start := -length*.50+length*float(i)/bays
			var end := start+length/bays
			var drop := float(i%2)*depth
			g.rod("signal_steel",frame*Vector3(x,-.19-drop,start),frame*Vector3(x,-.19-depth+drop,end),.27)
	for t: float in [.27,.69]:
		var z := (t-.5)*length
		_part(g,frame,"signal_steel",Vector3(0,-depth,.04+z),Vector3(width+.22,.26,.31))
		_part(g,frame,"waymark",Vector3(0,-depth-.153,.04+z),Vector3(.52,.055,.20))

static func _lighting(g: SET, frame: Transform3D, extent: Vector2, bank: float, sector: int) -> void:
	var bracket := frame*Vector3(extent.x*.23,-3.29,extent.y*.71)
	_part(g,frame,"signal_steel",Vector3(extent.x*.23,-3.02,extent.y*.602),Vector3(.72,.49,1.07))
	_part(g,frame,"waymark",Vector3(extent.x*.23,-3.29,extent.y*.71),Vector3(.58,.095,.47))
	var warm := sector in [2,6,10]
	var target := bracket+Vector3(-bank*12.1,-21.4,-11.3)
	var light := LIGHTING._wash(g.root,"ShaftMaintenanceBeam",bracket-Vector3.UP*.22,target,
		Color("d7b291") if warm else Color("9fbcd9"),21.0 if warm else 29.0,42.0,51.0,1.85)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 167.0
	light.distance_fade_length = 54.0
	# Backscatter in this pocket sits behind the darker service frames when viewed in flight.
	if sector%3!=2:
		SCATTER.add(light,"LowerServiceHaze",target,Vector2(13.3,14.8),.028,Color("afc2d7"))

static func _market_flood(g: SET, sector: int) -> void:
	var address := sector*ROUTE.SECTOR_LENGTH+(float(MARKET.primary_crossing(sector))+.5)*MARKET.BAY_LENGTH
	var flank := -1.0 if sector in [0,5,8,12] else 1.0
	if flank<0.0:
		_shaft_crosslight(g,address,flank,sector)
		return
	# Seat the lamp against the actual bridge underside, inside the two edge girders.
	var lamp_address := address+.72
	var left := MARKET.shaft_point(lamp_address,-1.0,MARKET.SHAFT_HALF_WIDTH)
	var right := MARKET.shaft_point(lamp_address,1.0,MARKET.SHAFT_HALF_WIDTH)
	var fixture := left.lerp(right,.68)-Vector3.UP*.55
	g.box("signal_steel",fixture+Vector3.UP*.10,Vector3(1.12,.38,1.12))
	g.box("waymark",fixture-Vector3.UP*.144,Vector3(.85,.13,.80))
	var target := fixture+Vector3(-flank*7.5,-27.0,-15.0)
	var beam := LIGHTING._wash(g.root,"UndersideFloodlight",fixture-Vector3.UP*.24,target,
		Color("91beeb"),47.0,51.0,36.0,2.58,sector in [2,10])
	var receiver := FOUNDATION.wall_frame(lamp_address+15.0,-54.2,-flank).origin
	STREET_BOUNCE.mark(beam,receiver,Vector2(11.6,8.9),.74)
	beam.distance_fade_enabled = true
	beam.distance_fade_begin = 181.0
	beam.distance_fade_shadow = 116.0
	beam.distance_fade_length = 42.0
	SCATTER.add(beam,"MarketLightScatter",target,Vector2(15.8,17.6),.042,Color("c1d1e0"))

static func _shaft_crosslight(g: SET, address: float, bank: float, sector: int) -> void:
	var wall := FOUNDATION.wall_frame(address+.87,MARKET.FLOOR_Y-11.94,bank)
	var pivot := wall*Vector3(.13,.24,1.07)
	# Aim beyond the market deck so the lower ribs keep their silhouettes in the cool light.
	var aim := address+(14.7 if sector%2==0 else 11.6)
	var target := FOUNDATION.wall_frame(aim,-56.4,-bank).origin
	var direction := (target-pivot).normalized()
	var housing := Transform3D(Basis.looking_at(direction,Vector3.UP,true),pivot)
	_part(g,wall,"signal_steel",Vector3(.13,-.285,.19),Vector3(1.27,1.38,.54))
	for x: float in [-.31,.57]:
		var bearing := wall*Vector3(x,-.62,.19)
		g.rod("chase_steel",bearing,pivot+wall.basis.x*(x-.13)-Vector3.UP*.14,.28)
	_part(g,housing,"chase_steel",Vector3.ZERO,Vector3(1.23,.77,.89))
	_part(g,housing,"plant_sill",Vector3(0,0,.435),Vector3(1.32,.83,.20))
	_part(g,housing,"ad_aqua",Vector3(0,0,.559),Vector3(1.10,.625,.083))
	var light := LIGHTING._wash(g.root,"ShaftBacklight",housing*Vector3(0,0,.69),target,
		Color("9dbedb"),39.0,43.0,38.0,1.82,sector in [0,8])
	STREET_BOUNCE.mark(light,target,Vector2(10.3,7.9),.83)
	light.spot_attenuation = 1.17
	light.shadow_bias = .043
	light.distance_fade_enabled = true
	light.distance_fade_begin = 163.0
	light.distance_fade_shadow = 105.0
	light.distance_fade_length = 45.0
	SCATTER.add(light,"ShaftBackscatter",target,Vector2(14.7,15.1),.035,Color("bdcee3"))

static func _shaft_inspection_bays(g: SET, sector: int) -> void:
	var origin := float(sector)*ROUTE.SECTOR_LENGTH
	var vacant := posmod(2-sector*MARKET.BAYS_PER_SECTION,3)
	for bank: float in [-1.0,1.0]:
		var select_far := (bank<0.0)==(sector%2==0)
		var bay := vacant+3 if select_far and vacant!=0 else vacant
		# Leave the two grades of cross-bracing and the bridge bays clear.
		if MARKET.crosses_shaft(sector,bay):
			bay = vacant+3 if MARKET.crosses_shaft(sector,vacant) else vacant
		var address := origin+(float(bay)+.50)*MARKET.BAY_LENGTH
		var level := -43.23+.65*float((sector+int(bank>0.0))%3)
		var frame := FOUNDATION.wall_frame(address,level,bank)
		var broad := 4.08+float((sector+int(bank>0.0))%3)*.53
		var cool := select_far
		var lens := "waymark" if cool else "service_lens"
		var panel := Vector3(0,.64,.171)
		_part(g,frame,"tower_limestone",panel,Vector3(broad+.37,2.36,.62))
		_part(g,frame,"chase_steel",panel+Vector3.BACK*.334,Vector3(broad,.161,.247))
		_part(g,frame,"black",panel+Vector3.BACK*.331,Vector3(broad-.19,1.93,.21))
		var head := Vector3(0,1.631,.534)
		_part(g,frame,"signal_steel",head,Vector3(broad+.247,.214,.413))
		_part(g,frame,lens,head+Vector3(0,-.105,.074),Vector3(broad*.64,.078,.216))
		var sill := Vector3(0,-.29,.474)
		_part(g,frame,"plant_oxide",sill,Vector3(broad+.14,.228,.481))
		for side: float in [-1.0,1.0]:
			var at := side*(broad*.50-.16)
			_part(g,frame,"tower_bronze",Vector3(at,.67,.493),Vector3(.27,1.97,.280))
			g.rod("chase_steel",frame*Vector3(at,-1.14,-.13),frame*Vector3(at,-.39,.59),.213)
		for vane in 6:
			var x := broad*(float(vane)*.144-.36)
			var mount := frame.translated_local(Vector3(x,.65,.529))
			mount.basis *= Basis(Vector3.UP,.39 if cool else -.29)
			_part(g,mount,"plant_sill",Vector3.ZERO,Vector3(.141,1.74,.287))
		var fitting := Vector3(broad*.37,-.91,.277)
		var connection := Vector3(broad*.37,-2.39,.277)
		g.rod("tower_bronze",frame*fitting,frame*connection,.207)
		g.rod("chase_steel",frame*connection,frame*(connection-Vector3.BACK*.38),.182)
		_part(g,frame,"plant_oxide",fitting,Vector3(.351,.253,.389))
		if cool:
			var beam := LIGHTING._wash(g.root,"ShaftInspectionLight",frame*(head+Vector3(.56,-.239,.138)),
				frame*Vector3(-broad*.36,-4.46,.65),Color("b1c7e1"),11.3,9.2,60.0,.57)
			beam.distance_fade_enabled = true
			beam.distance_fade_begin = 140.0
			beam.distance_fade_length = 48.0

static func _well_exchange(g: SET, sector: int, exchange: Vector3) -> void:
	var address := sector*ROUTE.SECTOR_LENGTH+exchange.x
	var bank := exchange.y
	var level := -43.9+exchange.z*1.26
	var crossing := exchange.z==1
	var upper := _well_gallery(g,address,level,bank,5.5+exchange.z*.64,crossing)
	_well_gallery(g,address-.66,level-21.24-exchange.z*2.2,bank,4.77+exchange.z*.39)
	if WIDE_WELL_HEADWORKS.has(sector):
		_well_headworks(g,address,bank,level,WIDE_WELL_HEADWORKS[sector],sector)
	if crossing:
		var far_landing := FOUNDATION.service_door(g,address+4.62,level,-bank)
		_bridge(g,upper*Vector3(0,.048,2.18),far_landing,sector)

	var mount := Vector3(.79,-.76,1.86)
	var origin := upper*mount
	var backlit := sector in [0,7,10,13]
	var aim_station := address+(-10.8 if backlit else 12.8)
	var aim := FOUNDATION.wall_frame(aim_station,-68.0-exchange.z*2.4,-bank).origin
	var housing := Transform3D(Basis.looking_at((aim-origin).normalized(),Vector3.UP,true),origin)
	_part(g,upper,"signal_steel",Vector3(mount.x,-.41,mount.z),Vector3(1.86,.84,.94))
	_part(g,housing,"chase_steel",Vector3.ZERO,Vector3(1.57,.81,1.08))
	_part(g,housing,"plant_sill",Vector3(0,0,.46),Vector3(1.66,.94,.27))
	_part(g,housing,"waymark",Vector3(0,0,.597),Vector3(1.34,.62,.11))
	var flood := LIGHTING._wash(g.root,"WellExchangeFlood",housing*Vector3(0,0,.69),aim,
		Color("8cb6db"),64.0 if backlit else 55.0,57.0,37.0,3.18 if backlit else 2.17,sector in [7,10])
	flood.distance_fade_enabled = true
	flood.distance_fade_begin = 178.0
	flood.distance_fade_shadow = 124.0
	flood.distance_fade_length = 38.0
	SCATTER.add(flood,"WellExchangeHaze",aim,Vector2(17.6,18.3),.059,Color("b7c4d4"))

static func _well_headworks(g: SET, address: float, bank: float, landing_y: float, use: int, sector: int) -> void:
	var top := MARKET.FLOOR_Y-3.36
	var rig := Node3D.new()
	rig.name = "WellHeadworks"
	rig.transform = FOUNDATION.wall_frame(address,top,bank).translated_local(Vector3(0,0,1.42))
	g.root.add_child(rig)
	var parts := SET.new(rig,g.surfaces)
	var inverse := rig.transform.affine_inverse()
	var width: float = [10.83,9.65,10.47][use]
	var landing := landing_y-top
	var base := landing-13.65
	var head := landing+3.46
	var lens := "service_lens" if use==Headworks.HOIST else "waymark"
	# The crown sits under the market soffit. The steel frame hands its load back to the shaft wall.
	parts.box("tower_slate",Vector3(0,.45,-.49),Vector3(width+1.18,1.52,2.99))
	parts.box("tower_bronze",Vector3(0,-.16,.81),Vector3(width+1.41,.48,.64))
	parts.box("roof_flashing",Vector3(0,.98,.27),Vector3(width+1.24,.29,1.77))
	parts.box("plant_sill",Vector3(0,-1.04,-.53),Vector3(width*.80,.56,1.17))
	parts.box("signal_steel",Vector3(0,base,-.09),Vector3(width,.64,1.55))

	for side: float in [-1.0,1.0]:
		var x := side*width*.484
		var chord_z := .94+side*.23
		var post := Vector3(x,(base+.60)*.50,chord_z)
		parts.box("chase_steel",post,Vector3(.76,.60-base,1.03))
		parts.box("plant_sill",post+Vector3.BACK*.55,Vector3(.224,.67-base,.135))
		for y: float in [-.36,head-1.04,landing-3.98,base+.47]:
			var joint := Vector3(x,y,chord_z)
			var world := rig.transform*joint
			var wall := FOUNDATION.wall_frame(-world.z,world.y,bank)
			var footing := inverse*(wall*Vector3(0,0,-.56))
			_beam(parts,"signal_steel",footing,joint,.76,.68)
			parts.box("tower_bronze",joint,Vector3(1.09,.82,1.39))
		var frame_tip := Vector3(x*.91,head-.26,chord_z)
		var frame_heel := Vector3(x*.73,base+.32,chord_z)
		_beam(parts,"signal_steel",frame_tip,frame_heel,.44,.53)
		var heel := rig.transform*frame_heel
		var toe := FOUNDATION.wall_frame(-heel.z,heel.y-4.46,bank)
		_beam(parts,"chase_steel",inverse*(toe*Vector3(0,0,-.42)),frame_heel,.46,.61)
		parts.box(lens,Vector3(x,head-1.09,chord_z+.59),Vector3(.18,.58,.079))

	match use:
		Headworks.INTAKE:
			_well_intake(parts,width*.808,head)
		Headworks.HOIST:
			_well_hoist(parts,width*.818,head)
		Headworks.VALVES:
			_well_valves(g,parts,rig.transform,width*.771,head)
	_headwork_feeds(g,parts,rig.transform,width,base,bank,use)
	_headwork_light(parts,width,head,landing,lens,use)
	if MARKET_HEADS.has(sector):
		_market_head(parts,bank,use,MARKET_HEADS[sector],sector)
	parts.flush()

static func _market_head(g: SET, bank: float, use: int, offset: Vector2, sector: int) -> void:
	var node := Node3D.new()
	node.name = "MarketServiceHead"
	node.position = Vector3(offset.x,.53,offset.y)
	g.root.add_child(node)
	var parts := SET.new(node,g.surfaces)
	var width := 5.14+float((sector+1)%3)*.42
	var cap_y := 9.3+float(sector%4)*.72
	# The curb is cantilevered off the headworks crown, on the shaft side of the market railing.
	parts.box("tower_bronze",Vector3(0,0,-.37),Vector3(width+.62,.68,2.43))
	parts.box("gallery_tread",Vector3(0,.40,-.42),Vector3(width+.59,.16,2.37))
	var head := g.root.transform*node.transform
	var inverse := head.affine_inverse()
	for side: float in [-1.0,1.0]:
		var seat := Vector3(side*width*.37,-.26,.67)
		var outer := head*seat
		var socket := FOUNDATION.wall_frame(-outer.z,outer.y-2.66,bank)
		var toe := inverse*(socket*Vector3(0,0,-.42))
		_beam(parts,"chase_steel",toe,seat,.47,.72)
		parts.box("plant_sill",toe,Vector3(.88,.76,.57))

	match use:
		Headworks.INTAKE:
			for side: float in [-1.0,1.0]:
				var top := cap_y+side*.94
				var x := side*width*.259
				var trunk := Vector3(x,(top-.18)*.50,-.39)
				var skin := "plant_enamel" if side<0.0 else "signal_steel"
				parts.box(skin,trunk,Vector3(width*.457,top+.32,1.65))
				parts.box("tower_bronze",Vector3(x,top+.09,-.37),
					Vector3(width*.461,.33,1.82))
				var louver := Vector3(x,top-2.03,.492)
				parts.box("chase_steel",louver,Vector3(width*.421,3.15,.28))
				parts.box("passage_glass_ice",louver+Vector3.BACK*.157,Vector3(width*.371,2.72,.052))
				for vane in 6:
					var y := louver.y-1.22+float(vane)*.48
					parts.piece(parts.box_mesh,"plant_sill",Vector3(x,y,.67),
						Vector3(width*.393,.15,.39),Basis(Vector3.RIGHT,-.22))
				parts.box("service_lens",Vector3(x+side*.41,top-4.06,.487),Vector3(.64,.125,.091))
				parts.box("roof_flashing",Vector3(x,top+.29,-.37),Vector3(width*.477,.24,1.89))
			parts.box("signal_steel",Vector3(0,2.29,-.34),Vector3(width*.46,2.82,1.4))
		Headworks.HOIST:
			for side: float in [-1.0,1.0]:
				var x := side*width*.436
				var tip := Vector3(x,cap_y,.49)
				var foot := Vector3(x,.43,.49)
				parts.box("chase_steel",(tip+foot)*.50,Vector3(.59,tip.y-foot.y,.83))
				parts.box("plant_sill",(tip+foot)*.50+Vector3.BACK*.43,
					Vector3(.141,tip.y-foot.y,.083))
				for y: float in [2.21,5.74,8.33]:
					parts.box("tower_bronze",Vector3(x,y,-.38),Vector3(.67,.31,1.90))
			var base := Vector3(0,.46,-.34)
			var rolls := Vector3(0,cap_y,-.11)
			parts.box("tower_bronze",rolls,Vector3(width,1.71,2.07))
			parts.box("roof_zinc",rolls+Vector3.UP*.94,Vector3(width+.35,.26,2.43))
			parts.rod("signal_steel",rolls+Vector3(-.79,-.93,.69),
				rolls+Vector3(.79,-.93,.69),.74)
			for side: float in [-1.0,1.0]:
				var tie := Vector3(side*width*.377,-.04,.42)
				parts.rod("tar",rolls+Vector3(side*.57,-.84,.68),tie+Vector3.UP*2.93,.107)
				parts.box("signal_steel",base+Vector3(side*width*.24,.72,.15),
					Vector3(width*.31,1.44,1.70))
			parts.box("plant_sill",base+Vector3(0,.21,.70),Vector3(width*.92,.42,.33))
			parts.box("service_lens",rolls+Vector3(0,-.43,1.02),Vector3(1.49,.105,.12))
		Headworks.VALVES:
			var network := PIPES.for_section(node) as PIPES
			for index in 2:
				var top := cap_y-2.29*float(index)
				var style := "signal_steel" if index==0 else "tower_bronze"
				var z := .41-float(index)*1.05
				var gauge := 1.48 if index==0 else .96
				var curve := PackedVector3Array([
					Vector3(-width*.332,-.355,z),Vector3(-width*.332,top,z),
					Vector3(width*.320,top,z),Vector3(width*.320,.48,z),
				])
				network.add_pipe(curve,Transform3D.IDENTITY,parts.surfaces[style],gauge)
				for side: float in [-1.0,1.0]:
					var x := side*width*.325
					var split := Vector3(x,3.67+side*.59,z)
					parts.rod("plant_sill",split-Vector3.UP*.199,split+Vector3.UP*.199,gauge+.32)
					parts.box("chase_steel",Vector3(x,.49,z),Vector3(gauge+.37,.65,gauge+.39))
			network.bake()
			var console := Vector3(.13,2.31,.43)
			parts.box("plant_oxide",console,Vector3(1.54,2.57,.89))
			parts.box("waymark",console+Vector3(.39,.75,.46),Vector3(.25,.11,.082))

	var work := Vector3(width*.258,cap_y-.42,.93)
	parts.box("tower_bronze",work+Vector3(0,.21,-.51),Vector3(.45,.38,.83))
	parts.box("chase_steel",work+Vector3.UP*.04,Vector3(.91,.33,.59))
	parts.box("service_lens",work-Vector3.UP*.139,Vector3(.74,.075,.445))
	var key := LIGHTING._wash(node,"MarketHeadWorkLight",work-Vector3.UP*.22,
		Vector3(-width*.247,cap_y-4.31,.53),Color("e8b78b"),24.0,13.0,42.0,.68)
	key.distance_fade_enabled = true
	key.distance_fade_begin = 111.0
	key.distance_fade_length = 37.0

	var socket := Vector3(-width*.11,1.11,1.04)
	parts.box("signal_steel",socket+Vector3(0,.08,-.31),Vector3(1.32,.51,.79))
	parts.box("service_lens" if use==Headworks.HOIST else "waymark",
		socket-Vector3.UP*.205,Vector3(1.08,.084,.44))
	var lamp := LIGHTING._wash(node,"MarketHeadSpill",socket+Vector3(0,-.33,.04),
		Vector3(width*.12,-8.08,1.12),Color("efb381") if use==Headworks.HOIST else Color("a0c9e7"),
		32.0,20.5,43.0,1.30)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 132.0
	lamp.distance_fade_length = 37.0
	parts.flush()

static func _headwork_feeds(g: SET, parts: SET, frame: Transform3D, width: float, base: float,
		bank: float, use: int) -> void:
	var inverse := frame.affine_inverse()
	# Separate socket heights and lateral projections let the paired pipes read in silhouette.
	for side: float in [-1.0,1.0]:
		var x := side*width*.404
		var high := .13 if side<0.0 else -2.31
		var z := 2.31 if side<0.0 else 2.67
		var top := Vector3(x,high,z)
		var tail := Vector3(x,base-(4.25 if side<0.0 else .69),z)
		var inlet := frame*top
		var outlet := frame*tail
		var lead := FOUNDATION.wall_frame(-inlet.z,inlet.y,bank)
		var end := FOUNDATION.wall_frame(-outlet.z,outlet.y,bank)
		var a := inverse*(lead*Vector3(0,0,-.48))
		var b := inverse*(end*Vector3(0,0,-.46))
		var gauge := 1.36 if side<0.0 else (1.75 if use==Headworks.INTAKE else 1.61)
		FRONTAGES._bent_pipe(g,frame,PackedVector3Array([a,top,tail,b]),
			"tower_bronze" if side<0.0 else "signal_steel",gauge)
		# Flanges at the wall sockets cover the ends of the continuous runs.
		_part(g,lead,"plant_sill",Vector3(0,0,.11),Vector3(gauge+.41,gauge+.40,.63))
		_part(g,end,"plant_sill",Vector3(0,0,.09),Vector3(gauge+.39,gauge+.38,.59))
		for blend: float in [.20,.49,.81]:
			var cuff := top.lerp(tail,blend)
			parts.rod("plant_sill",cuff-Vector3.UP*.20,cuff+Vector3.UP*.20,gauge+.27)
			var source := cuff+Vector3(side*.32,-.09,-.58)
			var world := frame*source
			var wall := FOUNDATION.wall_frame(-world.z,world.y,bank)
			_beam(parts,"chase_steel",inverse*(wall*Vector3(0,0,-.32)),source,.29,.37)

static func _headwork_light(parts: SET, width: float, head: float, landing: float,
		lens: String, use: int) -> void:
	var warm := use==Headworks.HOIST
	var tint := Color("f3ba85") if warm else Color("a0c2de")
	var at := Vector3(width*.282,-.85,1.51)
	var bracket := at+Vector3(0,.27,-.63)
	_beam(parts,"signal_steel",bracket,at,.36,.35)
	parts.box("chase_steel",at,Vector3(1.24,.36,.92))
	parts.box(lens,at-Vector3.UP*.19,Vector3(.89,.09,.64))
	var key := LIGHTING._wash(parts.root,"WellHeadworksTopLight",at-Vector3.UP*.33,
		Vector3(-width*.26,head-3.78,1.61),tint,42.0,26.7,35.0,1.28)
	key.distance_fade_enabled = true
	key.distance_fade_begin = 141.0
	key.distance_fade_length = 35.0

	var source := Vector3(-width*.28,head-.22,1.18)
	parts.box("plant_sill",source+Vector3(0,.14,-.37),Vector3(.88,.37,.85))
	parts.box(lens,source-Vector3.UP*.03,Vector3(.64,.071,.49))
	var lamp := LIGHTING._wash(parts.root,"HeadworksInspectionLight",source-Vector3.UP*.14,
		Vector3(width*.19,landing-5.34,1.09),tint,26.0,18.1,42.0,.96)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 112.0
	lamp.distance_fade_length = 34.0

static func _well_intake(parts: SET, width: float, sill: float) -> void:
	var height := -.86-sill
	var center := Vector3(0,sill+height*.50,-.28)
	parts.box("tower_slate",center,Vector3(width*.88,height,.78))
	parts.box("black",center+Vector3.BACK*.44,Vector3(width*.81,height-.52,.16))
	for side: float in [-1.0,1.0]:
		var recess := center+Vector3(side*width*.209,-.05,.46)
		parts.box("signal_steel",recess,Vector3(width*.365,height-.66,.20))
		parts.box("passage_glass_ice",recess+Vector3.BACK*.13,Vector3(width*.31,height-.94,.12))
		for vane in 6:
			var y := sill+.62+float(vane)*(height-.93)/6.0
			parts.piece(parts.box_mesh,"plant_sill",Vector3(recess.x,y,.625),Vector3(width*.373,.19,.68),
				Basis(Vector3.RIGHT,-.27))
	parts.box("tower_bronze",Vector3(0,sill-.105,.12),Vector3(width*.885,.25,1.44))

static func _well_hoist(parts: SET, width: float, sill: float) -> void:
	var rail_width := width*.82
	var height := -.89-sill
	var lift := Vector3(-width*.08,sill+height*.38,.11)
	parts.box("signal_steel",lift+Vector3.FORWARD*.45,Vector3(width*.58,height*.70,.90))
	parts.box("plant_oxide",lift+Vector3.BACK*.19,Vector3(width*.54,height*.53,.21))
	for side: float in [-1.0,1.0]:
		var a := Vector3(side*rail_width*.50,-.93,.93)
		var b := Vector3(-side*rail_width*.50,sill+.16,.93)
		_beam(parts,"tower_bronze",a,b,.18,.29)
		var guide := lift+Vector3(side*width*.285,0,.18)
		parts.box("plant_sill",guide,Vector3(.21,height*.82,.30))
		parts.box("service_lens",guide+Vector3(.24*side,height*.25,.25),Vector3(.105,.86,.077))
	for vent in 4:
		parts.box("chase_steel",lift+Vector3(0,-.76+.29*float(vent),.35),Vector3(width*.34,.14,.18))
	parts.box("tower_limestone",Vector3(width*.17,sill,.30),Vector3(width*.45,.36,1.55))

static func _well_valves(g: SET, parts: SET, frame: Transform3D, width: float, sill: float) -> void:
	var manifold := Vector3(0,sill+.36,.42)
	parts.rod("signal_steel",manifold-Vector3.RIGHT*width*.39,manifold+Vector3.RIGHT*width*.39,1.13)
	for branch in 3:
		var x := width*(float(branch)-1.0)*.249
		var feed := Vector3(x,-1.04,-.39)
		var depth := .89+float(branch%2)*.42
		var route := PackedVector3Array([feed,Vector3(x,-1.73,depth),
			Vector3(x,sill+1.05,depth),Vector3(x,manifold.y,manifold.z)])
		FRONTAGES._bent_pipe(g,frame,route,"tower_bronze" if branch==1 else "chase_steel",.69+.13*float(branch))
		parts.drum("plant_sill",Vector3(x,sill+1.86,depth),Vector3(.99,.17,.99))
		parts.box("tower_bronze",Vector3(x,sill+1.29,depth+.51),Vector3(.51,.58,.16))
		parts.box("service_lens",Vector3(x,sill+1.29,depth+.61),Vector3(.29,.12,.065))
	parts.box("plant_sill",Vector3(0,sill-.48,.89),Vector3(width*.80,.22,.81))

static func _well_gallery(g: SET, address: float, level: float, bank: float, width: float,
		crossing := false) -> Transform3D:
	var frame := FOUNDATION.wall_frame(address,level,bank)
	var bearing := FOUNDATION.wall_frame(address,level-3.74,bank)
	_part(g,frame,"chase_steel",Vector3(0,-.29,1.06),Vector3(width,.54,2.70))
	_part(g,frame,"gallery_tread",Vector3(0,-.017,1.05),Vector3(width-.21,.074,2.58))
	_part(g,frame,"tower_bronze",Vector3(0,-.33,2.402),Vector3(width+.13,.49,.22))
	var lip := width*.48
	if crossing:
		g.rail(frame*Vector3(-lip,.03,2.33),frame*Vector3(-1.63,.03,2.33),1)
		g.rail(frame*Vector3(1.63,.03,2.33),frame*Vector3(lip,.03,2.33),1)
	else:
		g.rail(frame*Vector3(-lip,.03,2.33),frame*Vector3(lip,.03,2.33),ceili(width/1.85))
	for side: float in [-1.0,1.0]:
		var end := side*lip
		g.rail(frame*Vector3(end,.03,.27),frame*Vector3(end,.03,2.33),1)
		var strut := side*lip*.80
		_part(g,bearing,"tower_slate",Vector3(strut,.52,.08),Vector3(.80,1.64,.52))
		g.rod("signal_steel",bearing*Vector3(strut,.16,.11),frame*Vector3(strut,-.49,2.19),.39)
		g.rod("chase_steel",frame*Vector3(strut,-.56,.18),frame*Vector3(strut,-.49,2.19),.28)
		_part(g,frame,"service_lens",Vector3(strut,-.56,2.26),Vector3(.58,.09,.163))
	FOUNDATION.service_door(g,address,level,bank)
	return frame

static func _beam(g: SET, finish: String, left: Vector3, right: Vector3, width: float, height: float) -> void:
	var direction := right-left
	g.piece(g.box_mesh,finish,(left+right)*.5,Vector3(width,height,direction.length()),
		Basis.looking_at(direction.normalized(),Vector3.UP,true))

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
