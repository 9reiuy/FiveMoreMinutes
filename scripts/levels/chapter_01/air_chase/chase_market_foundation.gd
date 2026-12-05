extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const MARKET := preload("res://scripts/levels/chapter_01/air_chase/chase_market.gd")
const HIGHRISES := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const PLANT := preload("res://scripts/levels/chapter_01/air_chase/chase_lower_service_rooms.gd")

const APRON_Y := MARKET.FLOOR_Y
const RETAINING_LIP := MARKET.FLOOR_Y-MARKET.BANK_DECK_DEPTH+.08
const BACK_OFFSET := 41.1
const SERVICE_Y := -111.40
const COPING := [
	Vector2(MARKET.SHAFT_HALF_WIDTH+.03, MARKET.FLOOR_Y-.15),
	Vector2(MARKET.SHAFT_HALF_WIDTH-.19, MARKET.FLOOR_Y-.36),
	Vector2(MARKET.SHAFT_HALF_WIDTH-.19, RETAINING_LIP-.31),
	Vector2(MARKET.SHAFT_HALF_WIDTH+.12, RETAINING_LIP-.63),
]
const PROFILE := [
	Vector2(MARKET.SHAFT_HALF_WIDTH+.05,RETAINING_LIP),
	Vector2(MARKET.SHAFT_HALF_WIDTH+.23,-30.93),
	Vector2(7.54,-35.76),
	Vector2(7.54,-47.30),
	Vector2(9.08,-51.85),
	Vector2(9.08,HIGHRISES.DEEP_FOUNDATION),
]
const COURSES := ["chase_steel","tower_sandstone","tower_slate","tower_limestone","tower_slate"]

# Center and half length along the district, then west and east recess.
# The surveyed cuts widen the service stories below the market deck.
const LOWER_WELLS := {
	0: Vector4(35,25,4.8,5.8),
	2: Vector4(21,20,2.4,5.9),
	4: Vector4(46,21,2.8,4.4),
	5: Vector4(27,22,4.5,6.9),
	7: Vector4(34,25,4.8,5.5),
	8: Vector4(49,21,5.9,3.3),
	9: Vector4(37,22,2.3,5.3),
	10: Vector4(40,26,6.4,5.8),
	11: Vector4(43,20,4.3,2.5),
	12: Vector4(37,23,4.4,4.2),
	13: Vector4(24,23,5.3,2.2),
}

# Bank, bay, clear width and equipment type. The openings sit between the load-bearing piers.
const PLANT_ROOMS := {
	2: Vector4(-1,1,5.84,PLANT.Use.EXHAUST), 4: Vector4(1,3,6.32,PLANT.Use.PUMPS),
	5: Vector4(-1,7,5.72,PLANT.Use.SWITCHGEAR), 7: Vector4(-1,3,6.18,PLANT.Use.FREIGHT),
	8: Vector4(-1,1,6.20,PLANT.Use.PUMPS), 9: Vector4(-1,5,6.36,PLANT.Use.EXHAUST),
	10: Vector4(1,3,5.68,PLANT.Use.SWITCHGEAR), 11: Vector4(1,1,6.46,PLANT.Use.FREIGHT),
	12: Vector4(1,5,6.02,PLANT.Use.PUMPS), 13: Vector4(-1,3,5.92,PLANT.Use.SWITCHGEAR),
}
const PLANT_SILL := -45.46
const PLANT_LINTEL := -37.07
const PLANT_COURSE := 2

static func build(g: SET, sector: int) -> void:
	var built := SET.BUILDER.MeshBuilder.new()
	var concrete: Material = g.surfaces.market_base
	var apron: Material = g.surfaces.market_apron
	var start := float(sector)*ROUTE.SECTOR_LENGTH
	var plant: Vector4 = PLANT_ROOMS.get(sector,Vector4.ZERO)
	for bay in MARKET.BAYS_PER_SECTION:
		var from := start+float(bay)*MARKET.BAY_LENGTH
		var to := from+MARKET.BAY_LENGTH
		for bank: float in [-1.0,1.0]:
			var recess := plant.x==bank and int(plant.y)==bay
			var back := Vector2(BACK_OFFSET,APRON_Y)
			built.quad(apron,MARKET.shaft_point(from,bank,MARKET.BANK_OUTER_WIDTH),
				MARKET.shaft_point(to,bank,MARKET.BANK_OUTER_WIDTH),_point(to,bank,back),_point(from,bank,back),Vector3.UP)
			_face(built,concrete,from,to,bank,back,Vector2(BACK_OFFSET,HIGHRISES.DEEP_FOUNDATION),
				Vector3.RIGHT*bank,Vector2.ZERO)
			for course in range(PROFILE.size()-1):
				if recess and course==PLANT_COURSE:
					_plant_room(g,built,from,to,bank,plant.z,int(plant.w))
				else:
					_face(built,g.surfaces[COURSES[course]],from,to,bank,PROFILE[course],PROFILE[course+1])
			# The cast edge overlaps the deck lip and returns into the retaining wall below it.
			for course in range(COPING.size()-1):
				_face(built,g.surfaces.tower_limestone,from,to,bank,COPING[course],COPING[course+1])
			_face(built,concrete,from,to,bank,PROFILE.back(),
				Vector2(BACK_OFFSET,HIGHRISES.DEEP_FOUNDATION),Vector3.DOWN,Vector2(1,0))
			_bearings(g,built,from,to,bank,sector,bay,recess)
		_service_floor(g,built,from,to)
	var foundation := MeshInstance3D.new()
	foundation.name = "MarketFoundations"
	foundation.mesh = built.bake()
	g.root.add_child(foundation)

static func _plant_room(g: SET, mesh: SET.BUILDER.MeshBuilder, from: float, to: float,
		bank: float, width: float, use: int) -> void:
	var station := (from+to)*.50
	var shaft := wall_frame(station,PLANT_SILL,bank)
	var half := width*.50
	var extent := half*absf(shaft.basis.x.z)
	var first := station-extent
	var last := station+extent
	var top: Vector2 = PROFILE[PLANT_COURSE]
	var foot: Vector2 = PROFILE[PLANT_COURSE+1]
	var head := Vector2(top.x,PLANT_LINTEL)
	var sill := Vector2(top.x,PLANT_SILL)
	var concrete: Material = g.surfaces[COURSES[PLANT_COURSE]]
	_face(mesh,concrete,from,first,bank,top,foot)
	_face(mesh,concrete,last,to,bank,top,foot)
	_face(mesh,concrete,first,last,bank,top,head)
	_face(mesh,concrete,first,last,bank,sill,foot)

	# Close the opening with a floor, ceiling, jambs and a rear wall behind the equipment.
	var depth: float = PLANT.DEPTHS[use]
	var height := PLANT_LINTEL-PLANT_SILL
	var a := shaft*Vector3(-half,0,0)
	var b := shaft*Vector3(half,0,0)
	var inset := -shaft.basis.z*depth
	var lift := Vector3.UP*height
	mesh.quad(g.surfaces.gallery_tread,a,b,b+inset,a+inset,Vector3.UP)
	mesh.quad(g.surfaces.tower_slate,a+lift,b+lift,b+lift+inset,a+lift+inset,Vector3.DOWN)
	mesh.quad(g.surfaces.tower_limestone,a,a+inset,a+inset+lift,a+lift,shaft.basis.x)
	mesh.quad(g.surfaces.tower_limestone,b,b+inset,b+inset+lift,b+lift,-shaft.basis.x)
	mesh.quad(g.surfaces.chase_steel,a+inset,b+inset,b+lift+inset,a+lift+inset,shaft.basis.z)
	var wash := PLANT.build(g,shaft,width,height,use)
	wash.name = "ShaftRoomLight"
	wash.distance_fade_begin = 156.0
	wash.distance_fade_length = 53.0

	# Keep the room's weathered bronze collar visible against the dark concrete.
	for edge: float in [-half,half]:
		_part(g,shaft,"tower_bronze",Vector3(edge,height*.5,.062),Vector3(.289,height+.42,.35))
	_part(g,shaft,"tower_bronze",Vector3(0,height+.14,.11),Vector3(width+.34,.49,.49))
	_part(g,shaft,"plant_sill",Vector3(0,-.22,.16),Vector3(width+.32,.43,.62))
	var lens := "service_lens" if use in [PLANT.Use.FREIGHT,PLANT.Use.SWITCHGEAR] else "waymark"
	_part(g,shaft,lens,Vector3(0,height-.11,.19),Vector3(width*.43,.091,.135))

static func lower_recess(along: float, bank: float) -> float:
	var sector := floori(along/ROUTE.SECTOR_LENGTH)
	var site: Vector4 = LOWER_WELLS.get(posmod(sector,ROUTE.SECTOR_COUNT),Vector4.ZERO)
	if site.y<=0.0:
		return 0.0
	var local := along-float(sector)*ROUTE.SECTOR_LENGTH
	var bay := floorf(local/MARKET.BAY_LENGTH)*MARKET.BAY_LENGTH
	# Interpolate the same 9 m joints the wall mesh uses, so a door or brace
	# set between joints stays flush with the face.
	var start := 1.0-smoothstep(0.0,site.y,absf(bay-site.x))
	var finish := 1.0-smoothstep(0.0,site.y,absf(bay+MARKET.BAY_LENGTH-site.x))
	return lerpf(start,finish,(local-bay)/MARKET.BAY_LENGTH)*(site.z if bank<0.0 else site.w)

static func _point(along: float, bank: float, profile: Vector2, follows_shaft := 0.0) -> Vector3:
	var shaft_shift := MARKET.shaft_setback(along,bank)
	if follows_shaft>0.0 and profile.y<PROFILE[1].y:
		var shoulder := clampf(inverse_lerp(PROFILE[1].y,PROFILE[2].y,profile.y),0.0,1.0)
		var foot := clampf(inverse_lerp(PROFILE[5].y,PROFILE[4].y,profile.y),0.0,1.0)
		shaft_shift += lower_recess(along,bank)*shoulder*foot
	var offset := profile.x+shaft_shift*follows_shaft
	return Vector3(MARKET.bank_axis(along)+bank*offset,profile.y,-along)

# Both ends of a wall course follow the setback. Apron and service floor cross into fixed ground.
static func _face(mesh: SET.BUILDER.MeshBuilder, finish: Material, from: float, to: float,
		bank: float, upper: Vector2, lower: Vector2, normal := Vector3.ZERO, shaft_shift := Vector2.ONE) -> void:
	var a := _point(from,bank,upper,shaft_shift.x)
	var b := _point(to,bank,upper,shaft_shift.x)
	var c := _point(to,bank,lower,shaft_shift.y)
	var d := _point(from,bank,lower,shaft_shift.y)
	if normal==Vector3.ZERO:
		normal = (b-a).cross(d-a).normalized()*bank
	mesh.quad(finish,a,b,c,d,normal)

static func _face_offset(height: float) -> float:
	if height>=RETAINING_LIP:
		return PROFILE[0].x
	for course in range(PROFILE.size()-1):
		var top: Vector2 = PROFILE[course]
		var end: Vector2 = PROFILE[course+1]
		if height>=end.y:
			return lerpf(top.x,end.x,inverse_lerp(top.y,end.y,height))
	return PROFILE.back().x

static func wall_frame(along: float, elevation: float, bank: float) -> Transform3D:
	var from := floorf(along/MARKET.BAY_LENGTH)*MARKET.BAY_LENGTH
	var to := from+MARKET.BAY_LENGTH
	var profile := Vector2(_face_offset(elevation),elevation)
	var across := _point(to,bank,profile,1.0)-_point(from,bank,profile,1.0)
	var normal := across.cross(Vector3.UP).normalized()*-bank
	return Transform3D(Basis.looking_at(normal,Vector3.UP,true),_point(along,bank,profile,1.0))

static func service_door(g: SET, address: float, height: float, bank: float) -> Vector3:
	# The platform projects from the wall just far enough to hold a complete vertical door frame.
	var lintel := wall_frame(address,height+2.84,bank)
	var threshold := wall_frame(address,height-.23,bank)
	var outward := lintel.basis.z
	var depth := maxf(.30,(lintel.origin-threshold.origin).dot(outward)+.39)
	var apron := Transform3D(lintel.basis,Vector3(lintel.origin.x,height,lintel.origin.z))
	_part(g,apron,"tower_sandstone",Vector3(0,1.21,.17-depth*.50),Vector3(2.51,3.04,depth))
	_part(g,apron,"signal_steel",Vector3(0,1.20,.20),Vector3(1.87,2.51,.18))
	_part(g,apron,"plant_oxide",Vector3(0,1.11,.307),Vector3(1.46,2.20,.078))
	_part(g,apron,"plant_sill",Vector3(0,0,.26),Vector3(2.28,.17,.61))
	_part(g,apron,"waymark",Vector3(0,2.56,.29),Vector3(.72,.086,.29))
	return apron*Vector3(0,.073,.47)

static func _bearings(g: SET, mesh: SET.BUILDER.MeshBuilder, from: float, to: float,
		bank: float, sector: int, bay: int, recess: bool) -> void:
	var phase := sector*MARKET.BAYS_PER_SECTION+bay+int(bank>0.0)*3
	var crossing := MARKET.crosses_shaft(sector,bay)
	var clipped := lerpf(from,to,.50 if crossing else (.32 if phase%2==0 else .61))
	if crossing or phase%3==0:
		var width := (to-from)*.46 if crossing else 1.48+float(phase%5)*.21
		var pier_from := clipped-width*.50
		var pier_to := clipped+width*.50
		var pilaster := g.surfaces.tower_limestone as Material
		var lead := Vector2(PROFILE[0].x-.28,RETAINING_LIP+.14)
		var shoulder := Vector2(PROFILE[1].x-.56,PROFILE[1].y-.095)
		var heel := Vector2(PROFILE[2].x-(1.12 if crossing else .62),PROFILE[2].y-.24)
		var base := Vector2(PROFILE[3].x+.045,PROFILE[3].y+.60)
		if crossing:
			var seat := Vector2(lead.x-.21,MARKET.FLOOR_Y-1.26)
			var cap := Vector2(seat.x,MARKET.FLOOR_Y-.15)
			var back := Vector2(MARKET.SHAFT_HALF_WIDTH+.44,cap.y)
			_pier_course(mesh,pilaster,pier_from,pier_to,bank,cap,seat,back,PROFILE[0])
			_face(mesh,pilaster,pier_from,pier_to,bank,cap,back,Vector3.UP)
			_pier_course(mesh,pilaster,pier_from,pier_to,bank,seat,shoulder,PROFILE[0],PROFILE[1])
		else:
			_pier_course(mesh,pilaster,pier_from,pier_to,bank,lead,shoulder,PROFILE[0],PROFILE[1])
		_pier_course(mesh,pilaster,pier_from,pier_to,bank,shoulder,heel,PROFILE[1],PROFILE[2])
		_pier_course(mesh,pilaster,pier_from,pier_to,bank,heel,base,PROFILE[2],PROFILE[3])
	elif phase%3==1 and not recess:
		var frame := wall_frame(clipped,-38.75-float(phase%4)*.62,bank)
		_part(g,frame,"plant_oxide",Vector3(0,0,.08),Vector3(3.56,1.74,.31))
		_part(g,frame,"chase_steel",Vector3(0,0,.26),Vector3(3.28,1.47,.16))
		for louver in 5:
			_part(g,frame,"plant_sill",Vector3(0,(float(louver)-2.0)*.246,.365),Vector3(3.08,.105,.14))
	var seam_a := _point(from,bank,Vector2(7.51,-36.0),1.0)
	var seam_b := _point(to,bank,Vector2(7.51,-36.0),1.0)
	g.rod("tower_bronze",seam_a,seam_b,.16)

static func _pier_course(mesh: SET.BUILDER.MeshBuilder, material: Material, from: float, to: float,
		bank: float, top: Vector2, foot: Vector2, wall_top: Vector2, wall_foot: Vector2) -> void:
	_face(mesh,material,from,to,bank,top,foot)
	mesh.quad(material,_point(from,bank,wall_top,1.0),_point(from,bank,top,1.0),
		_point(from,bank,foot,1.0),_point(from,bank,wall_foot,1.0),Vector3.BACK)
	mesh.quad(material,_point(to,bank,top,1.0),_point(to,bank,wall_top,1.0),
		_point(to,bank,wall_foot,1.0),_point(to,bank,foot,1.0),Vector3.FORWARD)

static func _service_floor(g: SET, mesh: SET.BUILDER.MeshBuilder, from: float, to: float) -> void:
	var trench := Vector2(2.06,SERVICE_Y-3.05)
	for bank: float in [-1.0,1.0]:
		var verge := Vector2(2.56,SERVICE_Y)
		var perimeter := Vector2(PROFILE.back().x+.18,SERVICE_Y)
		_face(mesh,g.surfaces.market_base,from,to,bank,Vector2(0,trench.y),trench,Vector3.UP,Vector2.ZERO)
		_face(mesh,g.surfaces.tower_slate,from,to,bank,verge,trench,Vector3.ZERO,Vector2.ZERO)
		_face(mesh,g.surfaces.arcade_paving,from,to,bank,verge,perimeter,Vector3.UP,Vector2(0,1))
		var main := Vector2(5.98,SERVICE_Y+.71)
		g.rod("tower_bronze",_point(from,bank,main),_point(to,bank,main),.89)
		var center := (from+to)*.50
		g.box("signal_steel",_point(center,bank,Vector2(main.x,SERVICE_Y+.24)),Vector3(1.35,.48,.58))

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
