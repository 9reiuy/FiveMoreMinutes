extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const TOWERS := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const DISTRICT := preload("res://scripts/levels/chapter_01/air_chase/chase_district_study.gd")
const FRONTAGES := preload("res://scripts/levels/chapter_01/air_chase/chase_frontages.gd")
const SIGNAGE := preload("res://scripts/levels/chapter_01/air_chase/chase_signage.gd")
const FACADES := preload("res://scripts/levels/chapter_01/air_chase/chase_skyline_facades.gd")
const EQUIPMENT := preload("res://scripts/levels/chapter_01/air_chase/chase_overhead_equipment.gd")
const LANDMARKS := preload("res://scripts/levels/chapter_01/air_chase/chase_airway_landmarks.gd")
const BRIDGES := preload("res://scripts/levels/chapter_01/air_chase/chase_landmark_bridges.gd")
const SKYLINE := preload("res://scripts/levels/chapter_01/air_chase/chase_skyline_structures.gd")
const SKYLINE_RELAYS := preload("res://scripts/levels/chapter_01/air_chase/chase_skyline_relays.gd")
const DISTRICT_LIGHTING := preload("res://scripts/levels/chapter_01/air_chase/chase_district_lighting.gd")

enum { POWER_GALLERY, HEAT_EXCHANGE, FREIGHT_RAIL, SIGNAL_GANTRY,
	FREIGHT_ARCH, SPLIT_MAINTENANCE, DISPATCH_CROSSING }

# Type, parcel on each bank, west and east addresses, deck elevation, structure depth.
const SPANS := [
	[SIGNAL_GANTRY,0,12.7,21.1,26.80,5.0],
	[HEAT_EXCHANGE,1,49.2,61.7,29.90,4.5],
	[SPLIT_MAINTENANCE,0,23.9,17.5,27.62,4.6],
	[FREIGHT_ARCH,1,56.2,47.4,31.42,7.1],
	[SIGNAL_GANTRY,1,51.6,61.7,28.70,5.5],
	[HEAT_EXCHANGE,0,19.0,11.7,27.46,4.5],
	[SPLIT_MAINTENANCE,0,22.7,27.4,18.25,6.25],
	[FREIGHT_RAIL,0,16.8,22.6,35.20,7.2],
	[SIGNAL_GANTRY,1,48.1,62.0,25.60,5.4],
	[DISPATCH_CROSSING,1,61.6,52.2,27.64,4.8],
	[SPLIT_MAINTENANCE,0,21.5,12.3,29.54,5.2],
	[FREIGHT_RAIL,1,55.7,65.4,33.58,6.9],
	[SIGNAL_GANTRY,0,20.9,30.6,28.94,5.1],
	[POWER_GALLERY,1,61.2,54.8,27.91,3.9],
]
const CABINET := DISTRICT.Cabinet
const GANTRY_DISPLAYS := {
	0:Vector3i(CABINET.WIDE,10,3),4:Vector3i(CABINET.NARROW,6,13),
	8:Vector3i(CABINET.CLASSIC,2,11),12:Vector3i(CABINET.NARROW,13,6),
}
# Surveyed wall faces and addresses for the service structures above the lower spans.
const HIGH_PLANTS := {
	4: [61.0,Vector2(16.9,21.4),Vector2(-8.467,48.769)],
	13: [65.8,Vector2(56.9,61.7),Vector2(-28.740,31.095)],
}

static func build(g: SET, west: Array[TOWERS.Parcel], east: Array[TOWERS.Parcel],
		sector: int) -> DISTRICT.BillboardProgram:
	var plan: Array = SPANS[sector]
	var use: int = plan[0]
	var west_lot := west[int(plan[1])]
	var east_lot := east[int(plan[1])]
	var address := sector*ROUTE.SECTOR_LENGTH
	var elevation: float = plan[4]
	var depth: float = plan[5]
	var housing := 3.96 if use in [FREIGHT_RAIL,FREIGHT_ARCH] else (2.75 if use==HEAT_EXCHANGE else 2.25)
	# Seat the top chords in the narrowest tier so a shoulder setback cannot leave an upper end hanging.
	var seat_elevation := elevation+housing
	var west_end := west_lot.upper_bearing(address+float(plan[2]),seat_elevation,depth*.5+.92,1.27)
	var east_end := east_lot.upper_bearing(address+float(plan[3]),seat_elevation,depth*.5+.92,1.27)
	west_end.y = elevation
	east_end.y = elevation
	var separation := east_end-west_end
	var across := separation.normalized()
	var frame := Transform3D(Basis(across,Vector3.UP,across.cross(Vector3.UP)),(west_end+east_end)*.50)
	var width := separation.length()
	if use==SPLIT_MAINTENANCE:
		var east_brace := -2.41 if sector in [2,10] else -5.49
		SKYLINE.split_maintenance_walks(g,frame,width,depth,east_brace)
		return null
	var bays := clampi(roundi(width/(4.28 if use!=POWER_GALLERY else 3.68)),7,17)
	var broadcast: DISTRICT.BillboardProgram
	match use:
		POWER_GALLERY:
			_frame(g,frame,width,depth,bays,housing,true)
			_power_gallery(g,frame,width,depth,bays)
		HEAT_EXCHANGE:
			_frame(g,frame,width,depth,bays,housing,false)
			_heat_exchange(g,frame,width,depth,sector)
		FREIGHT_RAIL:
			_freight_rail(g,frame,width,depth,bays,sector)
		FREIGHT_ARCH:
			SKYLINE.freight_arch(g,frame,width,depth)
		DISPATCH_CROSSING:
			SKYLINE.dispatch_crossing(g,frame,width,depth)
		SIGNAL_GANTRY:
			_frame(g,frame,width,depth,bays,housing,true)
			broadcast = _signal_gantry(g,frame,width,depth,sector)
	_bearings(g,frame,width,depth,housing)
	BRIDGES.build(g,frame,width,depth,sector)
	var fixture := EQUIPMENT.build(g,frame,width,depth,sector)
	_lighting(g,frame,width,depth,use,sector,fixture)
	LANDMARKS.build(g,frame,width,depth,sector)
	SKYLINE_RELAYS.build(g,frame,width,depth,housing,sector)
	return broadcast

static func high_plants(g: SET, sector: int) -> void:
	if not HIGH_PLANTS.has(sector):
		return
	var plan: Array = HIGH_PLANTS[sector]
	var address: Vector2 = plan[1]+Vector2.ONE*sector*ROUTE.SECTOR_LENGTH
	var walls: Vector2 = plan[2]
	var left := Vector3(walls.x-.83,plan[0],-address.x)
	var right := Vector3(walls.y+.83,plan[0],-address.y)
	var across := (right-left).normalized()
	var frame := Transform3D(Basis(across,Vector3.UP,across.cross(Vector3.UP)),left.lerp(right,.50))
	var intake := sector==4
	var parts := SKYLINE._assembly(g,frame,"HighAirIntake" if intake else "HighDispatchTower")
	var width := right.distance_to(left)
	const DEPTH := 5.1
	_frame(parts,Transform3D.IDENTITY,width,DEPTH,ceili(width/4.8),3.37,false)
	_bearings(parts,Transform3D.IDENTITY,width,DEPTH,2.79,-2.16 if intake else -3.57)
	parts.box("chase_steel",Vector3(0,-.98,0),Vector3(width,.78,3.98))
	if intake:
		_high_air_intake(parts,width)
	else:
		_high_dispatch(parts,width)
	parts.flush()

static func _high_air_intake(g: SET, width: float) -> void:
	for i in 2:
		var x := width*(-.147 if i==0 else .086)
		var height := 29.1 if i==0 else 20.8
		var breadth := 6.47 if i==0 else 4.82
		var finish := "tower_slate" if i==0 else "tower_sandstone"
		g.box("signal_steel",Vector3(x,1.85,0),Vector3(breadth+.95,4.38,4.17))
		g.box(finish,Vector3(x,height*.50,0),Vector3(breadth,height,3.89))
		g.box("roof_zinc",Vector3(x,height+.19,0),Vector3(breadth+.85,.41,4.67))
		var plenum := Vector3(x,height-6.90,2.04)
		g.box("signal_steel",plenum,Vector3(breadth-.91,10.72,.63))
		for blade in 6:
			var at := plenum+Vector3(0,(float(blade)-2.5)*1.57,.30)
			g.box("plant_sill",at,Vector3(breadth*.76,.37,.59))
		g.box("waymark",plenum+Vector3(0,-5.61,.34),Vector3(breadth*.68,.12,.19))
		for side: float in [-1.0,1.0]:
			var ankle := Vector3(x+side*breadth*.5,1.37,-1.83)
			var upper := ankle+Vector3(0,height-3.25,.15)
			g.rod("tower_bronze",ankle,upper,.43)
	var pipe_y := 13.18
	var first := Vector3(-width*.144,pipe_y,.03)
	var second := Vector3(width*.081,pipe_y,.03)
	g.rod("tower_bronze",first,second,2.23)
	for t: float in [.243,.68]:
		var band := first.lerp(second,t)
		g.rod("plant_sill",band-Vector3.RIGHT*.22,band+Vector3.RIGHT*.22,2.57)

static func _high_dispatch(g: SET, width: float) -> void:
	var x := -width*.048
	g.box("tower_bronze",Vector3(x,2.43,0),Vector3(10.25,5.36,4.96))
	g.box("tower_slate",Vector3(x,11.84,.02),Vector3(8.45,19.12,4.40))
	g.box("signal_steel",Vector3(x-1.19,22.08,.08),Vector3(12.93,2.66,4.89))
	g.box("tower_slate",Vector3(x-2.41,26.96,.05),Vector3(8.02,7.41,4.14))
	g.box("roof_cast",Vector3(x-2.41,30.98,.05),Vector3(8.72,.73,4.56))
	var face := Transform3D(Basis.IDENTITY,Vector3(x,0,2.23))
	FACADES.build(g,face,8.11,Vector2(5.22,20.80),FACADES.MECHANICAL,18)
	var watch := Transform3D(Basis.IDENTITY,Vector3(x-2.41,0,2.14))
	FACADES.build(g,watch,7.69,Vector2(24.2,29.99),FACADES.RIBBON,22)
	g.box("service_lens",Vector3(x-2.41,24.07,2.31),Vector3(6.23,.13,.34))
	for side: float in [-1.0,1.0]:
		var p := Vector3(x-2.41+side*2.94,31.34,-1.19)
		var mast := p+Vector3.UP*(4.11+side*.96)
		g.rod("tower_bronze",p,mast,.21)
		g.globe("ad_coral",mast,Vector3.ONE*.22)

static func _frame(g: SET, frame: Transform3D, width: float, depth: float,
		bays: int, height: float, open_web: bool) -> void:
	var pitch := width/float(bays)
	for side: float in [-1.0,1.0]:
		var z := depth*.46*side
		_part(g,frame,"signal_steel",Vector3(0,-1.10,z),Vector3(width+.17,.39,.43))
		_part(g,frame,"tower_bronze",Vector3(0,height-.37,z),Vector3(width+.28,.34,.37))
		for i in bays:
			var x := pitch*float(i)-width*.50
			var low := Vector3(x,-1.09,z)
			var top := Vector3(x,height-.35,z)
			var diagonal := Vector3(pitch,0,0)
			g.rod("chase_steel",frame*low,frame*top,.157)
			g.rod("chase_steel",frame*low,frame*(top+diagonal),.212)
			if open_web or i%2==0:
				g.rod("plant_sill",frame*top,frame*(low+diagonal),.118)
			if i%3==1:
				_part(g,frame,"plant_sill",Vector3(x+pitch*.094,-.58,z+side*.08),Vector3(.53,.89,.28))
	for i in range(bays+1):
		var x := pitch*float(i)-width*.50
		_part(g,frame,"chase_steel",Vector3(x,-1.071,0),Vector3(.34,.31,depth+.09))
		if i%2==0:
			_part(g,frame,"signal_steel",Vector3(x,height-.38,0),Vector3(.29,.26,depth-.09))
	_part(g,frame,"gallery_tread",Vector3(0,-.19,0),Vector3(width+.12,.23,depth*.39))
	for toe: float in [-.8,.8]:
		_part(g,frame,"tower_bronze",Vector3(0,-.307,depth*.21*toe),Vector3(width+.18,.169,.20))

static func _power_gallery(g: SET, frame: Transform3D, width: float, depth: float, bays: int) -> void:
	for i in 3:
		var edge := depth*(-.27+float(i)*.16)
		var off := Vector3(0,.32+float(i)*.12,edge)
		g.rod("plant_sill",frame*(off-Vector3.RIGHT*width*.50),frame*(off+Vector3.RIGHT*width*.50),.28+float(i)*.07)
		for tick in range(2,bays,3):
			var x := width*(float(tick)/bays-.5)
			var terminal := off+Vector3.RIGHT*x
			_part(g,frame,"signal_steel",terminal,Vector3(.41,.64,.42))
			_part(g,frame,"waymark" if i==2 else "warm_window",terminal+Vector3(0,.01,.228),Vector3(.15,.09,.043))
	for i in 5:
		var x := (float(i)-2.0)*width*.117
		var from := Vector3(x-width*.21,-.93,depth*.48-.06*float(i))
		var to := from+Vector3(width*.46,-.02,-.22)
		SIGNAGE._cable(g,frame*from,frame*to,.76+float(i)*.19,.059+float(i%2)*.032)

static func _heat_exchange(g: SET, frame: Transform3D, width: float, depth: float, sector: int) -> void:
	var shift := width*(.089 if sector%2==0 else -.142)
	var hood := Vector3(shift,1.10,-.36)
	_part(g,frame,"signal_steel",hood,Vector3(7.12,2.88,depth*.84))
	_part(g,frame,"roof_flashing",hood+Vector3(0,1.47,0),Vector3(7.40,.23,depth*.98))
	_part(g,frame,"chase_steel",hood+Vector3(0,-.12,depth*.43),Vector3(6.57,1.89,.23))
	for rib in 7:
		var p := hood+Vector3((float(rib)-3.0)*.89,-.13,depth*.46)
		_part(g,frame,"plant_sill",p,Vector3(.20,1.62,.16))
	for side: float in [-1.0,1.0]:
		var z := depth*.312*side
		var y := .56 if side>0.0 else 1.63
		var diameter := 1.19 if side>0.0 else .81
		var path := PackedVector3Array([
			Vector3(-width*.50,y+.83*side,z),Vector3(-width*.458,y,z),
			Vector3(shift-3.39,y,z),Vector3(shift-2.28,y,z*.57),
			Vector3(shift+2.61,y,z*.57),Vector3(shift+3.38,y,z),
			Vector3(width*.452,y,z),Vector3(width*.50,y-.43*side,z),
		])
		FRONTAGES._bent_pipe(g,frame,path,"tower_bronze" if side<0.0 else "plant_oxide",diameter)
		for run: Vector2i in [Vector2i(1,2),Vector2i(5,6)]:
			for t: float in [.24,.72]:
				var flange := path[run.x].lerp(path[run.y],t)
				g.rod("plant_sill",frame*(flange-Vector3.RIGHT*.153),frame*(flange+Vector3.RIGHT*.153),diameter+.30)
				var strap := flange+Vector3(0,-diameter*.59,0)
				_part(g,frame,"chase_steel",strap,Vector3(.40,.29,diameter+.15))
	var label := hood+Vector3(0,-1.55,.76)
	_part(g,frame,"signal_steel",label,Vector3(2.49,.37,.96))
	_part(g,frame,"service_lens",label+Vector3.DOWN*.20,Vector3(1.93,.07,.45))

static func _freight_rail(g: SET, frame: Transform3D, width: float, depth: float, bays: int, sector: int) -> void:
	var pitch := width/float(bays)
	for side: float in [-1.0,1.0]:
		var z := side*depth*.40
		_part(g,frame,"chase_steel",Vector3(0,.95,z),Vector3(width+.21,1.35,.45))
		_part(g,frame,"signal_steel",Vector3(0,-.15,z),Vector3(width+.17,.44,.66))
		_part(g,frame,"plant_sill",Vector3(0,-.413,z-side*.077),Vector3(width+.29,.10,.414))
		for i in bays:
			var x := pitch*(float(i)-float(bays)*.50)
			var rim := frame*Vector3(x,.02,z)
			g.rod("chase_steel",rim,frame*Vector3(x+pitch*.5,-2.77,z),.24)
			g.rod("chase_steel",frame*Vector3(x+pitch*.5,-2.77,z),frame*Vector3(x+pitch,.02,z),.24)
			_part(g,frame,"plant_oxide",Vector3(x+pitch*.5,-2.71,z),Vector3(.48,.37,.42))
			if (i+sector)%3==1:
				_part(g,frame,"service_lens",Vector3(x+.45,.71,z+side*.25),Vector3(.73,.10,.043))
	for i in range(bays+1):
		var x := width*(float(i)/bays-.50)
		_part(g,frame,"tower_bronze",Vector3(x,.11,0),Vector3(.30,.32,depth*.90))
static func _signal_gantry(g: SET, frame: Transform3D, width: float, depth: float, sector: int) -> DISTRICT.BillboardProgram:
	var display: Vector3i = GANTRY_DISPLAYS[sector]
	var height := 6.16 if display.x==CABINET.NARROW else 7.12
	var size := DISTRICT.cabinet_size(display.x,minf(width*.32,12.8),height)
	var x := width*(-.19 if sector%2==0 else .158)
	var screen := Vector3(x,-.86-size.y*.41,depth*.387)
	var mount := frame.translated_local(screen)
	mount.basis *= Basis(Vector3.RIGHT,deg_to_rad(19.0))
	_part(g,mount,"signal_steel",Vector3(0,0,-.26),Vector3(size.x+.53,size.y+.49,.69))
	var program := DISTRICT.illuminated_display(g,mount,size,display.y,0.0,0.0,display.z)
	for side: float in [-1.0,1.0]:
		var local := side*size.x*.413
		var crown := Vector3(x+local,-.48,depth*.19)
		_part(g,frame,"plant_sill",crown,Vector3(.36,1.18,depth*.54))
		g.rod("chase_steel",frame*crown,mount*Vector3(local,size.y*.37,-.34),.29)
		g.rod("signal_steel",frame*(crown-Vector3.BACK*1.40),mount*Vector3(local,-size.y*.32,-.35),.28)
	var receiver := Vector3(-x-width*.032,-.84,depth*.36)
	_part(g,frame,"chase_steel",receiver,Vector3(width*.198,1.30,depth*.33))
	var fascia := receiver+Vector3(0,-.14,depth*.176)
	_part(g,frame,"plant_oxide",fascia,Vector3(width*.181,.50,.38))
	for i in 4:
		var lamp := fascia+Vector3((float(i)-1.5)*width*.038,-.02,.205)
		_part(g,frame,"waymark" if (i+sector)%3!=0 else "warm_window",lamp,Vector3(width*.023,.153,.068))
	for side: float in [-1.0,1.0]:
		var body := receiver+Vector3(side*width*.086,-.63,-.31)
		_part(g,frame,"signal_steel",body,Vector3(.78,.51,.82))
		_part(g,frame,"ad_coral",body+Vector3(-side*.09,-.24,.04),Vector3(.50,.073,.51))
	return program

static func _bearings(g: SET, frame: Transform3D, width: float, depth: float,
		housing: float, east_heel := -3.57) -> void:
	for side: float in [-1.0,1.0]:
		var end := side*(width*.50-.50)
		_part(g,frame,"tower_slate",Vector3(end,-.78,0),Vector3(3.46,2.94,depth+.24))
		_part(g,frame,"tower_bronze",Vector3(end-side*.54,1.16,0),Vector3(1.72,housing,depth+.57))
		for z: float in [-.37,.37]:
			var bearing := Vector3(end+side*.74,-3.57 if side<0.0 else east_heel,depth*z)
			var collar := Vector3(end-side*3.08,-1.10,depth*z)
			g.rod("chase_steel",frame*bearing,frame*collar,.57)
			_part(g,frame,"plant_sill",bearing,Vector3(1.43,1.28,.72))

static func _lighting(g: SET, frame: Transform3D, width: float, depth: float, use: int,
		sector: int, fixture: Vector3) -> void:
	var flank := 1.0 if sector%3==1 else -1.0
	var integrated := fixture!=Vector3.INF
	var warm := use in [FREIGHT_RAIL,FREIGHT_ARCH] or (use==HEAT_EXCHANGE and sector==5)
	var district := DISTRICT_LIGHTING.look(sector)
	var color := (Color("f6aa74") if warm else Color("9abdd4")).lerp(district["structure_tint"],.55)
	var at := fixture if integrated else Vector3(width*.24*flank,-1.66,depth*.30)
	if not integrated:
		var seat := Vector3(at.x,-1.10,depth*.46)
		g.rod("signal_steel",frame*(at+Vector3.UP*.29),frame*seat,.23)
		_part(g,frame,"plant_sill",seat,Vector3(.39,.27,.45))
	_part(g,frame,"chase_steel",at+Vector3.UP*.31,Vector3(1.07,.71,.89))
	_part(g,frame,"service_lens" if warm else "waymark",at-Vector3.UP*.063,Vector3(.87,.09,.61))
	# Put the beam into the canyon below the bridge. The fascia lights stay at the structure.
	var backlight := sector in [2,4,6,8,9,12]
	var target := Vector3(width*(.34 if backlight else .379)*flank,
		-39.0 if backlight else (-23.6 if warm else -29.5),depth*.30+(17.5 if backlight else -15.5))
	var shielded := integrated and backlight
	if shielded:
		# The low beacon sits close to the camera when it passes under the bridge.
		# Its lamp is shrouded and points out toward the bank, below the flight lane.
		var wall := clampf(at.x+signf(at.x)*width*.27,-width*.47,width*.47)
		target = Vector3(wall,at.y-27.9,at.z+15.9)
	elif integrated:
		var near_facade := clampf(at.x+signf(at.x)*width*.127,-width*.47,width*.47)
		target = Vector3(near_facade,at.y-17.8,at.z-9.8)
	var energy := 26.4 if shielded else (31.0 if backlight else (30.3 if warm else 33.5))
	var scatter := 1.02 if shielded else (1.42 if backlight else 1.82)
	var cone := 18.0 if shielded else (22.0 if backlight else 30.0)
	var gain := minf(1.0,district["structure_gain"]) if shielded else float(district["structure_gain"])
	var light := LIGHTING._wash(g.root,"UpperWorksFieldLamp",frame*(at-Vector3.UP*.19),
		frame*target,color,energy*gain,53.5 if backlight else 42.5,cone,scatter*gain)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 142.0
	light.distance_fade_length = 54.0
	if sector%3!=1:
		var center := frame*at.lerp(target,.80 if backlight else .72)
		var extent := Vector3(width*(.30 if backlight else .36),18.3 if backlight else 16.6,32.0)
		# Keep the beam's dense air below the flight path as the camera enters the side street.
		center.y = minf(center.y,ROUTE.altitude(-center.z)-2.40-extent.y*.50)
		var pocket := LIGHTING._fog(g.root,"UpperWorksLitAir",center,extent,.019 if backlight else .016,
			Color("bdc9d2"),Color.BLACK,Vector3(.46,.46,.50),.092)
		pocket.basis = frame.basis
		(pocket.material as ShaderMaterial).set_shader_parameter(&"world_repeat_z",ROUTE.LOOP_LENGTH)

static func _part(g: SET, frame: Transform3D, surface: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,surface,frame*at,size,frame.basis)
