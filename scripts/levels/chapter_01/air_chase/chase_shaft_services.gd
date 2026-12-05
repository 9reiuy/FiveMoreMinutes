extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const FOUNDATION := preload("res://scripts/levels/chapter_01/air_chase/chase_market_foundation.gd")
const FRONTAGES := preload("res://scripts/levels/chapter_01/air_chase/chase_frontages.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const BAY_LENGTH := FOUNDATION.MARKET.BAY_LENGTH

enum { RETURN, EXTRACT, POWER }

# Bank, first and last service bay, and equipment carried below the market edge.
const RUNS := [
	Vector4(1, 5.2, 22.1, RETURN), Vector4(-1, 31.9, 46.4, EXTRACT),
	Vector4(1, 7.7, 22.4, POWER), Vector4(-1, 34.3, 49.3, RETURN),
	Vector4(1, 31.9, 48.3, EXTRACT), Vector4(-1, 9.8, 26.8, RETURN),
	Vector4(1, 32.5, 46.1, POWER), Vector4(-1, 33.4, 48.9, RETURN),
	Vector4(1, 32.7, 47.1, EXTRACT), Vector4(-1, 8.0, 22.9, RETURN),
	Vector4(-1, 33.3, 48.1, EXTRACT), Vector4(-1, 32.8, 46.7, POWER),
	Vector4(1, 34.1, 47.9, RETURN), Vector4(-1, 31.9, 48.1, POWER),
]

const TRUNK_Y := -30.85
const RETURN_Y := -35.12
const TRUNK_OFFSET := 2.26
const RETURN_OFFSET := 2.51
# The west heads stand above the deck. The east heads sit beneath the low traffic stream.
const HEAD_LEVELS := {1:-21.7,3:-20.6,4:-24.5,6:-24.8,7:-20.2,10:-21.4,11:-21.3,13:-20.7}

static func build(g: SET, sector: int) -> void:
	var plan: Vector4 = RUNS[sector]
	var bank := plan.x
	var address := float(sector)*ROUTE.SECTOR_LENGTH
	var reach := Vector2(address+plan.y,address+plan.z)
	var kind := int(plan.w)
	match kind:
		RETURN:
			_pipe(g,reach,bank,TRUNK_Y,TRUNK_OFFSET,1.76,"signal_steel")
			_pipe(g,reach+Vector2(1.64,-1.57),bank,RETURN_Y,RETURN_OFFSET,1.07,"tower_bronze")
			_valve(g,lerpf(reach.x,reach.y,.39),bank,sector%2==1)
		EXTRACT:
			_duct(g,reach,bank)
		POWER:
			_cable_tray(g,reach,bank)
	_brackets(g,reach,bank,kind)
	if HEAD_LEVELS.has(sector):
		_headworks(g,reach,bank,HEAD_LEVELS[sector],kind)
	_worklight(g,lerpf(reach.x,reach.y,.29),bank,kind)

static func path(reach: Vector2, bank: float, height: float, projection: float) -> PackedVector3Array:
	var lead := FOUNDATION.wall_frame(reach.x,height,bank)
	var tail := FOUNDATION.wall_frame(reach.y,height,bank)
	var run := PackedVector3Array([lead*Vector3(0,0,-.42),lead*Vector3(0,0,projection)])
	var last_joint := floori(reach.y/BAY_LENGTH)
	for joint in range(floori(reach.x/BAY_LENGTH)+1,last_joint+1):
		var station := float(joint)*BAY_LENGTH
		if station-reach.x>1.8 and reach.y-station>1.8:
			run.append(FOUNDATION.wall_frame(station,height,bank)*Vector3(0,0,projection))
	run.append(tail*Vector3(0,0,projection))
	run.append(tail*Vector3(0,0,-.42))
	return run

static func _pipe(g: SET, reach: Vector2, bank: float, height: float, projection: float,
		diameter: float, finish: String) -> void:
	var points := path(reach,bank,height,projection)
	FRONTAGES._bent_pipe(g,Transform3D.IDENTITY,points,finish,diameter)
	for station: float in [reach.x,reach.y]:
		var frame := FOUNDATION.wall_frame(station,height,bank)
		g.rod("chase_steel",frame*Vector3(0,0,-.35),frame*Vector3(0,0,.56),diameter+.36)
	for i in range(1,points.size()-2):
		var from := points[i]
		var to := points[i+1]
		var band := (from+to)*.50
		var direction := (to-from).normalized()
		g.rod("plant_sill",band-direction*.15,band+direction*.15,diameter+.24)

static func _duct(g: SET, reach: Vector2, bank: float) -> void:
	var points := path(reach,bank,TRUNK_Y-.23,TRUNK_OFFSET)
	for i in range(points.size()-1):
		var a := points[i]
		var b := points[i+1]
		_beam(g,"chase_steel",a,b,1.58,1.92,.21)
		if i>0 and i<points.size()-2:
			var face := (b-a).normalized().cross(Vector3.UP)*-bank
			var front := Transform3D(Basis.looking_at(face,Vector3.UP,true),(a+b)*.50+face*.798)
			_part(g,front,"signal_steel",Vector3(0,-.12,.073),Vector3((b-a).length()*.57,1.18,.21))
			for blade: float in [-.47,-.14,.19]:
				_part(g,front,"plant_sill",Vector3(0,blade,.217),Vector3((b-a).length()*.55,.128,.13))
	for end: float in [reach.x,reach.y]:
		var frame := FOUNDATION.wall_frame(end,TRUNK_Y-.23,bank)
		_part(g,frame,"tower_bronze",Vector3(0,0,.14),Vector3(2.28,2.38,.58))

static func _cable_tray(g: SET, reach: Vector2, bank: float) -> void:
	var points := path(reach,bank,TRUNK_Y+.06,TRUNK_OFFSET)
	for i in range(points.size()-1):
		var a := points[i]
		var b := points[i+1]
		var axis := (b-a).normalized()
		var side := axis.cross(Vector3.UP)
		_beam(g,"signal_steel",a-Vector3.UP*.32,b-Vector3.UP*.32,1.84,.31,.12)
		for rail: float in [-.83,.83]:
			var edge := side*rail
			_beam(g,"plant_sill",a+edge,b+edge,.20,.62,.12)
	for channel in 3:
		var offset := float(channel)-1.0
		var cable := path(reach+Vector2.ONE*offset*.36,bank,TRUNK_Y+.21,TRUNK_OFFSET+offset*.42)
		FRONTAGES._bent_pipe(g,Transform3D.IDENTITY,cable,"tower_bronze" if channel==1 else "chase_steel",.28)
	for joint: int in [1,points.size()-2]:
		var wall := FOUNDATION.wall_frame(reach.x if joint==1 else reach.y,TRUNK_Y,bank)
		_part(g,Transform3D(wall.basis,points[joint]),"plant_oxide",Vector3(0,-.28,0),Vector3(1.99,.34,1.99))
	for station: float in [reach.x,reach.y]:
		var frame := FOUNDATION.wall_frame(station,TRUNK_Y+.06,bank)
		_part(g,frame,"signal_steel",Vector3(0,-.20,.33),Vector3(2.04,2.35,1.02))
		_part(g,frame,"plant_oxide",Vector3(0,-.24,.86),Vector3(1.72,2.0,.11))
		_part(g,frame,"service_lens",Vector3(-.49,.49,.93),Vector3(.38,.09,.075))

static func _brackets(g: SET, reach: Vector2, bank: float, kind: int) -> void:
	for offset: float in [.23,.55,.79]:
		var station := lerpf(reach.x,reach.y,offset)
		var frame := FOUNDATION.wall_frame(station,TRUNK_Y,bank)
		var support_y := -.99 if kind!=POWER else -.53
		var knee := frame*Vector3(0,support_y,TRUNK_OFFSET+.73)
		var foot := FOUNDATION.wall_frame(station,TRUNK_Y-3.15,bank)*Vector3(0,0,-.22)
		_beam(g,"plant_sill",frame*Vector3(0,support_y,-.29),knee,.48,.35,.16)
		g.rod("chase_steel",foot,knee,.37)
		_part(g,frame,"signal_steel",Vector3(0,support_y-.68,.071),Vector3(.65,1.65,.58))
		if kind==RETURN:
			var bottom := FOUNDATION.wall_frame(station,RETURN_Y-.60,bank)
			g.rod("chase_steel",bottom*Vector3(0,-1.31,-.31),bottom*Vector3(0,0,RETURN_OFFSET+.16),.28)

static func _valve(g: SET, station: float, bank: float, warm: bool) -> void:
	var frame := FOUNDATION.wall_frame(station,TRUNK_Y,bank)
	var pipe := Vector3(0,0,TRUNK_OFFSET)
	g.rod("tower_bronze",frame*(pipe-Vector3.RIGHT*.77),frame*(pipe+Vector3.RIGHT*.77),2.01)
	g.rod("plant_sill",frame*pipe,frame*(pipe+Vector3.BACK*1.16),1.02)
	_part(g,frame,"plant_oxide",pipe+Vector3.BACK*1.27,Vector3(1.17,1.01,.42))
	_part(g,frame,"service_lens" if warm else "waymark",pipe+Vector3(-.14,.13,1.50),Vector3(.43,.11,.05))

static func head_feeds(reach: Vector2, bank: float) -> PackedVector3Array:
	var trunk := path(reach,bank,TRUNK_Y,TRUNK_OFFSET)
	var length := 0.0
	for i in range(1,trunk.size()-2):
		length += trunk[i].distance_to(trunk[i+1])
	var feeds := PackedVector3Array()
	for fraction: float in [.28,.72]:
		var remaining := length*fraction
		for i in range(1,trunk.size()-2):
			var span := trunk[i].distance_to(trunk[i+1])
			if remaining<=span:
				feeds.append(trunk[i].lerp(trunk[i+1],remaining/span))
				break
			remaining-=span
	return feeds

static func _headworks(g: SET, reach: Vector2, bank: float, top: float, kind: int) -> void:
	var feet := head_feeds(reach,bank)
	var first := Vector3(feet[0].x,top,feet[0].z)
	var last := Vector3(feet[1].x,top,feet[1].z)
	var axis := (last-first).normalized()
	var out := axis.cross(Vector3.UP)*-bank
	var bay := Transform3D(Basis.looking_at(out,Vector3.UP,true),(first+last)*.50)
	var rise := top-TRUNK_Y
	var walk_y := -3.96 if kind!=POWER else -2.88
	var rim := out*1.02
	_beam(g,"gallery_tread",first+Vector3.UP*walk_y,last+Vector3.UP*walk_y,1.92,.31,1.20)
	g.rail(first+rim+Vector3.UP*(walk_y+.18),last+rim+Vector3.UP*(walk_y+.18),3)
	for foot: Vector3 in feet:
		var seat := FOUNDATION.wall_frame(-foot.z,TRUNK_Y-2.24,bank)
		var pillar := foot-out*.53
		g.rod("chase_steel",seat*Vector3(0,0,-.19),pillar+Vector3.UP*.54,.46)
		_part(g,Transform3D(bay.basis,pillar),"signal_steel",Vector3(0,rise*.50-.82,0),Vector3(.48,rise+1.64,.68))
		_part(g,Transform3D(bay.basis,pillar),"tower_bronze",Vector3(0,.62,.309),Vector3(.68,.29,.23))

	match kind:
		RETURN:
			var feed := PackedVector3Array([feet[0],first,last,feet[1]])
			FRONTAGES._bent_pipe(g,Transform3D.IDENTITY,feed,"tower_bronze",1.73)
			for join: Vector3 in [first.lerp(last,.27),first.lerp(last,.73)]:
				g.rod("plant_sill",join-axis*.21,join+axis*.21,2.03)
			_part(g,bay,"plant_oxide",Vector3(0,-.14,1.01),Vector3(1.32,.89,.61))
			_part(g,bay,"service_lens",Vector3(0,-.03,1.33),Vector3(.58,.10,.11))
		EXTRACT:
			_beam(g,"chase_steel",feet[0],first,1.51,1.85,.21)
			_beam(g,"chase_steel",feet[1],last,1.51,1.85,.21)
			_beam(g,"signal_steel",first,last,1.98,1.83,1.69)
			var width := first.distance_to(last)
			_part(g,bay,"black",Vector3(0,-.005,1.00),Vector3(width*.77,1.37,.18))
			for fin: float in [-.45,-.14,.17,.48]:
				_part(g,bay,"plant_sill",Vector3(0,fin,1.144),Vector3(width*.74,.115,.20))
			_part(g,bay,"tower_bronze",Vector3(0,.99,.03),Vector3(width+1.71,.235,2.16))
		POWER:
			var rack_width := first.distance_to(last)
			_beam(g,"chase_steel",first,last,1.79,.23,1.18)
			for slot: float in [-.31,0.0,.31]:
				var at := Vector3(rack_width*slot,-1.33,.14)
				_part(g,bay,"signal_steel",at,Vector3(1.77,2.53,1.34))
				_part(g,bay,"plant_oxide",at+Vector3.BACK*.69,Vector3(1.57,2.11,.20))
				_part(g,bay,"service_lens",at+Vector3(.412,.61,.82),Vector3(.21,.19,.063))
				g.rod("tower_bronze",bay*(at-Vector3.UP*1.15),bay*Vector3(at.x,-rise,at.z),.32)
	var fixture := Vector3(0,-1.13,1.25)
	_part(g,bay,"signal_steel",fixture+Vector3(0,.22,-.42),Vector3(.76,.31,1.29))
	var amber := kind!=EXTRACT
	_part(g,bay,"service_lens" if amber else "waymark",fixture,Vector3(.63,.12,.55))
	var light := LIGHTING._wash(g.root,"ShaftEquipmentLight",bay*(fixture-Vector3.UP*.15),
		bay*Vector3(2.46,-7.72,.35),Color("ebb98c") if amber else Color("9dc1d8"),22.0,16.0,44.0,1.07)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 123.0
	light.distance_fade_length = 45.0

static func _worklight(g: SET, station: float, bank: float, kind: int) -> void:
	var frame := FOUNDATION.wall_frame(station,FOUNDATION.RETAINING_LIP-.37,bank)
	var bracket := Vector3(0,0,1.02)
	_part(g,frame,"signal_steel",bracket-Vector3.BACK*.35,Vector3(.45,.25,1.14))
	var warm := kind!=EXTRACT
	_part(g,frame,"service_lens" if warm else "waymark",bracket-Vector3.UP*.14,Vector3(.59,.11,.60))
	var target := FOUNDATION.wall_frame(station+4.05,TRUNK_Y-5.7,bank)*Vector3(0,0,2.03)
	var light := LIGHTING._wash(g.root,"UtilityRackLight",frame*(bracket-Vector3.UP*.27),target,
		Color("ffbc84") if warm else Color("a3c7df"),23.0 if warm else 29.0,16.7,44.0,1.28)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 127.0
	light.distance_fade_length = 42.0

static func _beam(g: SET, finish: String, a: Vector3, b: Vector3, width: float,
		height: float, lap: float) -> void:
	var direction := b-a
	var axis := direction.normalized()
	var up := Vector3.UP if absf(axis.y)<.97 else Vector3.BACK
	g.piece(g.box_mesh,finish,(a+b)*.50,Vector3(width,height,direction.length()+lap),
		Basis.looking_at(axis,up,true))

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
