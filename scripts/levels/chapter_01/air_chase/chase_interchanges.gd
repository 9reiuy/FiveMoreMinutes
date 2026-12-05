extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const DISTRICT := preload("res://scripts/levels/chapter_01/air_chase/chase_district_study.gd")
const SIGNAGE := preload("res://scripts/levels/chapter_01/air_chase/chase_signage.gd")
const BEAMS := preload("res://scripts/levels/chapter_01/air_chase/chase_landmark_bridges.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")

enum Use { PASSENGER, PUMP_TRANSFER, DISPATCH }

const CABINET := DISTRICT.Cabinet
# Use, main and secondary cabinets, bank carrying the larger room, landing depth.
const STATIONS := {
	0:[Use.PASSENGER,Vector2i(CABINET.WIDE,8),Vector2i(CABINET.PORTRAIT,9),-1.0,8.42],
	5:[Use.PUMP_TRANSFER,Vector2i(CABINET.PORTRAIT,12),Vector2i(CABINET.CLASSIC,1),1.0,7.20],
	10:[Use.DISPATCH,Vector2i(CABINET.WIDE,4),Vector2i(CABINET.PORTRAIT,13),1.0,8.89],
	13:[Use.PASSENGER,Vector2i(CABINET.CLASSIC,1),Vector2i(CABINET.PORTRAIT,7),1.0,9.14],
}

static func build(g: SET, west: Vector3, east: Vector3, sector: int) -> void:
	var plan: Array = STATIONS[sector]
	var span := east-west
	var across := span.normalized()
	var frame := Transform3D(Basis(across,Vector3.UP,across.cross(Vector3.UP)),(west+east)*.50)
	var width := span.length()
	var depth: float = plan[4]
	var use: int = plan[0]
	var main_bank: float = plan[3]
	var link_z := depth*(-.12 if sector==10 else .035)
	var link_depth := 2.76 if use==Use.PUMP_TRANSFER else (3.15 if sector==0 else 3.42)
	var ends := Vector2.ZERO
	for bank: float in [-1.0,1.0]:
		var main := bank==main_bank
		var length := width*(.286 if main else .201)
		var bearing := bank*width*.50
		var tip := bearing-bank*length
		var middle := (bearing+tip)*.50
		var landing := frame.translated_local(Vector3(middle,0,0))
		_landing(g,landing,length,depth,bank,link_z,link_depth)
		var height := (5.68 if main else 4.68)-float(use==Use.PUMP_TRANSFER)*.74
		var cabinet: Vector2i = plan[1 if main else 2]
		_room(g,landing,length,depth,bank,height,link_z,use,sector,main,cabinet)
		if bank<0.0:
			ends.x = tip
		else:
			ends.y = tip
	_open_link(g,frame,ends,link_z,link_depth,use,sector)
	_lighting(g,frame,width,depth,use,sector)

static func _landing(g: SET, frame: Transform3D, length: float, depth: float,
		bank: float, link_z: float, link_depth: float) -> void:
	_part(g,frame,"signal_steel",Vector3(bank*.18,-.28,0),Vector3(length+.50,.67,depth))
	_part(g,frame,"arcade_paving",Vector3(bank*.13,.092,0),Vector3(length+.31,.091,depth-.18))
	_part(g,frame,"tower_bronze",Vector3(0,-.31,depth*.48),Vector3(length+.21,.37,.30))
	var abutment := bank*(length*.50+.10)
	var nose := -bank*(length*.50-.21)
	for flank: float in [-1.0,1.0]:
		var z := flank*depth*.368
		var base := Vector3(abutment,-3.14,z)
		var head := Vector3(nose+bank*.65,-.49,z)
		BEAMS._beam(g,"chase_steel",frame*base,frame*head,.45,.59)
		_part(g,frame,"tower_bronze",base,Vector3(1.79,1.02,.62))
		_part(g,frame,"plant_sill",head,Vector3(.70,.53,.59))
		var edge := flank*(depth*.50-.125)
		g.rail(frame*Vector3(nose,.139,edge),frame*Vector3(abutment,.139,edge),
			maxi(2,roundi(length/2.5)))
		var guard := link_z+flank*link_depth*.453
		g.rail(frame*Vector3(nose,.139,edge),frame*Vector3(nose,.139,guard),1)

static func _room(g: SET, frame: Transform3D, length: float, depth: float, bank: float,
		height: float, link_z: float, use: int, sector: int, main: bool, cabinet: Vector2i) -> void:
	var run := length-1.48
	var center := Vector3(bank*.54,.14,-depth*.056)
	var room := frame.translated_local(center)
	var face := depth*.296
	var sill := .76 if use==Use.PASSENGER else 1.13
	var back := "old_sootwall" if use==Use.PASSENGER else "tower_slate"
	_part(g,room,"plant_sill",Vector3(0,sill*.50,0),Vector3(run,sill,face*2.0))
	_part(g,room,back,Vector3(0,height*.50,-face+.11),Vector3(run,height,.28))
	_part(g,room,"tower_bronze",Vector3(0,height*.82,face-.116),Vector3(run,height*.36,.38))
	_part(g,room,"chase_steel",Vector3(bank*(run*.50-.16),height*.50,0),
		Vector3(.34,height,face*2.0-.24))
	var roof_at := Vector3(0,height+.18,0)
	var roof := room.translated_local(roof_at)
	if use==Use.PASSENGER and main:
		roof.basis *= Basis(Vector3.RIGHT,.075 if sector==0 else -.089)
	_part(g,roof,"roof_roll" if use==Use.DISPATCH else "roof_zinc",Vector3.ZERO,
		Vector3(run+.48,.35,face*2.0+.63))
	_part(g,room,"roof_flashing",Vector3(0,height*.79,face+.25),Vector3(run+.33,.23,1.10))
	var bays := maxi(2,roundi(run/2.73))
	var pitch := run/float(bays)
	for bay in bays:
		var x := (float(bay)+.50-float(bays)*.50)*pitch
		var y := lerpf(sill,height*.64,.52)
		var opening := Vector3(x,y,face)
		if use==Use.PUMP_TRANSFER or (use==Use.DISPATCH and bay==0):
			_louver(g,room,opening,Vector2(pitch-.25,(height*.64-sill)*.86))
		else:
			_panes(g,room,opening,Vector2(pitch-.27,(height*.64-sill)*.89),use==Use.DISPATCH)
		_part(g,room,"signal_steel",Vector3(x-pitch*.50+.11,height*.44,face-.12),
			Vector3(.21,height*.81,.38))
	var entry_x := -bank*(run*.50-.13)
	var entry_z := link_z-center.z
	var aperture := 1.57
	for edge: float in [-1.0,1.0]:
		var panel_depth := face-edge*entry_z-aperture*.50
		var middle := entry_z+edge*(aperture+panel_depth)*.50
		_part(g,room,back,Vector3(entry_x,height*.50,middle),Vector3(.27,height,panel_depth+.09))
	_part(g,room,"signal_steel",Vector3(entry_x,height*.50+1.11,entry_z),
		Vector3(.27,height-2.22,aperture+.09))
	_part(g,room,"tin_gray",Vector3(entry_x,1.085,entry_z),Vector3(.23,2.18,aperture+.14))
	_part(g,room,"plant_sill",Vector3(entry_x-bank*.15,1.26,entry_z),Vector3(.106,.59,1.29))
	_part(g,room,"waymark",Vector3(entry_x-bank*.229,2.39,entry_z),Vector3(.102,.113,1.37))

	if use==Use.PUMP_TRANSFER:
		_pump_wing(g,room,run,face,height,bank,main)
	elif use==Use.DISPATCH and main:
		_part(g,room,"plant_oxide",Vector3(bank*run*.19,height+.81,-face*.28),
			Vector3(run*.42,1.25,face*1.08))
		for i in 4:
			var fin := Vector3(bank*run*.19,height+1.47,-face*.64+float(i)*face*.24)
			_part(g,room,"plant_sill",fin,Vector3(run*.35,.24,.155))
		var mast := Vector3(bank*run*.345,height+1.38,-face*.66)
		g.rod("signal_steel",room*mast,room*(mast+Vector3.UP*2.3),.128)
		_part(g,room,"ad_coral",mast+Vector3.UP*2.31,Vector3(.158,.136,.158))

	var size := DISTRICT.cabinet_size(cabinet.x,run-1.00,3.86 if main else 3.19)
	var at := Vector3(-bank*run*.054,height-.25,face+.61)
	_mount_screen(g,room,at,size,cabinet.y,face)
	# Exit light falls along the deck and onto the bridge seat.
	var lens := Vector3(entry_x-bank*.34,2.40,entry_z)
	var warm := use==Use.PASSENGER
	var light := LIGHTING._wash(g.root,"InterchangeDoorLamp",room*lens,
		room*(lens+Vector3(-bank*1.7,-2.23,.53)),
		Color("f7be8e") if warm else Color("a4c4dd"),9.5,9.7,42.0,.42)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 84.0
	light.distance_fade_length = 39.0

static func _louver(g: SET, frame: Transform3D, at: Vector3, size: Vector2) -> void:
	_part(g,frame,"signal_steel",at,Vector3(size.x+.14,size.y+.16,.28))
	for slat in 5:
		var y := (float(slat)-2.0)*size.y*.172
		_part(g,frame,"plant_sill",at+Vector3(0,y,.154),Vector3(size.x-.20,.096,.16))

static func _pump_wing(g: SET, frame: Transform3D, length: float, face: float,
		height: float, bank: float, main: bool) -> void:
	for i in (3 if main else 2):
		var base := Vector3(bank*(.14-float(i)*.24)*length,height+.36,-face*.30)
		var end := base+Vector3.UP*(1.12+float(i)*.37)
		var diameter := .79+float(i%2)*.18
		g.rod("tower_bronze",frame*base,frame*end,diameter)
		g.rod("plant_sill",frame*(end-Vector3.UP*.18),frame*(end+Vector3.UP*.09),diameter+.20)
		_part(g,frame,"chase_steel",base,Vector3(diameter+1.01,.23,diameter+1.05))
	_part(g,frame,"plant_oxide",Vector3(bank*length*.22,height+.61,-face*.64),
		Vector3(length*.26,.66,face*.49))

static func _open_link(g: SET, frame: Transform3D, ends: Vector2, z: float,
		depth: float, use: int, sector: int) -> void:
	var length := ends.y-ends.x
	var center := .5*(ends.x+ends.y)
	_part(g,frame,"signal_steel",Vector3(center,-.136,z),Vector3(length+.51,.38,depth))
	_part(g,frame,"gallery_tread",Vector3(center,.096,z),Vector3(length+.43,.106,depth-.16))
	var bays := maxi(5,roundi(length/3.52))
	for side: float in [-1.0,1.0]:
		var edge := z+side*depth*.455
		_part(g,frame,"tower_bronze",Vector3(center,-.32,edge),Vector3(length+.57,.29,.35))
		g.rail(frame*Vector3(ends.x,.149,edge),frame*Vector3(ends.y,.149,edge),bays)
		for i in bays:
			var t := float(i)/float(bays)
			var u := float(i+1)/float(bays)
			var a := lerpf(ends.x,ends.y,t)
			var b := lerpf(ends.x,ends.y,u)
			var low_a := Vector3(a,-1.52+.76*sin(PI*t),edge)
			var low_b := Vector3(b,-1.52+.76*sin(PI*u),edge)
			BEAMS._beam(g,"chase_steel",frame*low_a,frame*low_b,.235,.292)
			var foot := low_a if i%2==0 else low_b
			var head := Vector3(b if i%2==0 else a,-.29,edge)
			BEAMS._beam(g,"signal_steel",frame*foot,frame*head,.156,.162)
			BEAMS._beam(g,"plant_sill",frame*low_a,frame*Vector3(a,-.29,edge),.143,.166)
			if side>0.0 and (i+sector)%2==0:
				_part(g,frame,"waymark" if use!=Use.PUMP_TRANSFER else "service_lens",
					Vector3((a+b)*.50,-.232,edge+.181),Vector3((b-a)*.69,.091,.052))
		BEAMS._beam(g,"plant_sill",frame*Vector3(ends.y,-1.52,edge),
			frame*Vector3(ends.y,-.25,edge),.155,.177)
		for end: float in [ends.x,ends.y]:
			_part(g,frame,"signal_steel",Vector3(end,-.91,edge),Vector3(.58,1.52,.62))
	if use==Use.PUMP_TRANSFER:
		for tube in 2:
			var height := -.78-float(tube)*.42
			var lane := z+(.25 if tube==0 else -.42)
			var diameter := .51 if tube==0 else .31
			g.rod("plant_oxide" if tube==0 else "tower_bronze",
				frame*Vector3(ends.x-1.66,height,lane),frame*Vector3(ends.y+1.66,height,lane),diameter)
			for station: float in [.10,.46,.81]:
				var x := lerpf(ends.x,ends.y,station)
				_part(g,frame,"plant_sill",Vector3(x,-.56,lane),Vector3(.23,.49,.25))
				g.rod("chase_steel",frame*Vector3(x-.126,height,lane),
					frame*Vector3(x+.126,height,lane),diameter+.14)
	var edge := z+depth*.46
	for strand in 3:
		var start := Vector3(ends.x-.16,-1.25-float(strand)*.12,edge+.09*float(strand))
		var finish := Vector3(ends.y+.16,-1.27-float(strand)*.11,edge+.09*float(strand))
		SIGNAGE._cable(g,frame*start,frame*finish,.63+float(strand)*.33,.082+float(strand)*.012)

static func _mount_screen(g: SET, frame: Transform3D, at: Vector3, size: Vector2, campaign: int,
		face: float) -> void:
	var panel := frame.translated_local(at)
	DISTRICT.illuminated_display(g,panel,size,campaign,0.0)
	for side: float in [-1.0,1.0]:
		var x := side*size.x*.353
		var seat := Vector3(at.x+x,at.y-size.y*.34,face-.123)
		_part(g,frame,"tower_bronze",seat,Vector3(.44,.39,.22))
		BEAMS._beam(g,"chase_steel",frame*seat,panel*Vector3(x,-size.y*.28,.22),.21,.27)
		var upper := seat+Vector3.UP*(size.y*.46)
		BEAMS._beam(g,"signal_steel",frame*upper,panel*Vector3(x,size.y*.19,.22),.17,.21)

static func _lighting(g: SET, frame: Transform3D, width: float, depth: float, use: int, sector: int) -> void:
	var tint := Color("bacbdf") if use!=Use.PUMP_TRANSFER else Color("dec3a9")
	var glow := "waymark" if use!=Use.PUMP_TRANSFER else "service_lens"
	var flank := -1.0 if sector%2==0 else 1.0
	var near := Vector3(flank*width*.405,-.95,depth*.36)
	var far := Vector3(-flank*width*.401,-.95,-depth*.35)
	for lamp: Vector3 in [near,far]:
		_part(g,frame,"chase_steel",lamp+Vector3.UP*.30,Vector3(1.71,.74,.97))
		_part(g,frame,glow,lamp-Vector3.UP*.312,Vector3(1.46,.098,.71))
	var ice := LIGHTING._wash(g.root,"InterchangeDepthLamp",frame*(near-Vector3.UP*.42),
		frame*Vector3(-flank*3.8,-52.6,-34.9),tint,24.2,65.0,35.0,1.58)
	var fill := LIGHTING._wash(g.root,"InterchangeFarLamp",frame*(far-Vector3.UP*.42),
		frame*Vector3(flank*7.4,-38.6,-54.1),Color("9eb4ce"),28.6,71.0,36.0,1.93)
	for lamp: SpotLight3D in [ice,fill]:
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 188.0
		lamp.distance_fade_length = 50.0
	var air := LIGHTING._fog(g.root,"InterchangeLitAir",frame*Vector3(0,-38.0,-29.6),
		Vector3(width*.81,51.0,74.0),.022,Color("b8c3d0"),Color.BLACK,Vector3(.47,.47,.46),.10)
	air.basis = frame.basis
	(air.material as ShaderMaterial).set_shader_parameter(&"world_repeat_z",ROUTE.LOOP_LENGTH)

static func _panes(g: SET, frame: Transform3D, center: Vector3, size: Vector2, cold: bool) -> void:
	_part(g,frame,"plant_oxide",center,Vector3(size.x+.128,size.y+.27,.30))
	var surface := "passage_glass_ice" if cold else "passage_glass_amber"
	for side: float in [-1.0,1.0]:
		var at := center+Vector3(side*size.x*.25,0,.159)
		g.piece(g.pane_mesh,surface,frame*at,Vector3(size.x*.50-.063,size.y,1.0),frame.basis)
	_part(g,frame,"plant_sill",center+Vector3(0,-size.y*.45,.181),Vector3(size.x+.18,.103,.27))
	_part(g,frame,"chase_steel",center+Vector3(0,.029,.181),Vector3(.094,size.y+.09,.166))

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
