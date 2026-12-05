extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const FOUNDATION := preload("res://scripts/levels/chapter_01/air_chase/chase_market_foundation.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")

# Bank, start and end along the district, deck elevation. Each run fits between the well heads.
const SITES := {
	0:Vector4(1,19.8,39.2,-47.4),
	1:Vector4(1,39.4,56.2,-49.8),
	2:Vector4(-1,26.5,45.2,-46.3),
	3:Vector4(1,19.7,36.8,-42.9),
	4:Vector4(1,25.4,44.1,-47.8),
	5:Vector4(1,30.3,40.9,-49.8),
	6:Vector4(1,24.9,43.2,-46.5),
	7:Vector4(-1,25.2,48.5,-46.9),
	8:Vector4(-1,31.3,40.9,-47.5),
	9:Vector4(-1,15.9,29.2,-43.7),
	10:Vector4(-1,24.4,44.3,-49.6),
	11:Vector4(-1,21.5,50.4,-47.6),
	12:Vector4(1,27.0,45.6,-49.7),
	13:Vector4(-1,25.2,49.1,-48.6),
}
const CROSSINGS := {0:27.1,2:34.8,4:31.1,6:36.4,7:30.8,11:36.6,12:32.4,13:34.3}
const WIDTH := 2.37
const CROSSING_WIDTH := 1.88

static func build(g: SET, sector: int) -> void:
	if not SITES.has(sector):
		return
	var layout: Vector4 = SITES[sector]
	var origin := sector*ROUTE.SECTOR_LENGTH
	var from := origin+layout.y
	var to := origin+layout.z
	var bank := layout.x
	var height := layout.w
	var walkway := SET.BUILDER.MeshBuilder.new()
	var crossing := origin+float(CROSSINGS.get(sector,INF))
	var stations := _stations(from,to,crossing)
	var forward := -Vector3.RIGHT*bank
	var lower_pipe := PackedVector3Array()
	# Piping and the decking follow the same survey as the concrete retaining wall.
	var inlet := FOUNDATION.wall_frame(from,height-2.95,bank)
	lower_pipe.append(inlet.origin+forward*-.36)
	for i in stations.size():
		var address := stations[i]
		var wall := FOUNDATION.wall_frame(address,height,bank).origin
		var socket := FOUNDATION.wall_frame(address,height-2.95,bank).origin
		lower_pipe.append(socket+forward*.89)
		if i==0:
			continue
		var last := FOUNDATION.wall_frame(stations[i-1],height,bank).origin
		var midpoint := (stations[i-1]+address)*.50
		_deck(g,walkway,last,wall,forward,absf(midpoint-crossing)>CROSSING_WIDTH*.50)
	var outlet := FOUNDATION.wall_frame(to,height-2.95,bank)
	lower_pipe.append(outlet.origin+forward*-.36)
	var network := PIPES.for_section(g.root) as PIPES
	network.add_pipe(lower_pipe,Transform3D.IDENTITY,g.surfaces.tower_bronze,.87)
	if is_finite(crossing):
		_crossing(g,network,crossing,height,bank,sector)
	for offset: float in [.14,.43,.69,.88]:
		_bracket(g,lerpf(from,to,offset),bank,height,forward)
	for address: float in [from+.88,to-.88]:
		FOUNDATION.service_door(g,address,height+.022,bank)
	for address: float in [from,to]:
		var at := FOUNDATION.wall_frame(address,height,bank).origin
		g.rail(at+forward*.26,at+forward*(WIDTH-.074),1)
	var deck := MeshInstance3D.new()
	deck.name = "ShaftServiceGallery"
	deck.mesh = walkway.bake()
	g.root.add_child(deck)
	_lighting(g,lerpf(from,to,.63),bank,height,sector)

static func _stations(from: float, to: float, crossing: float) -> PackedFloat64Array:
	var points := PackedFloat64Array([from])
	var bay_length := FOUNDATION.MARKET.BAY_LENGTH
	for bay in range(floori(from/bay_length)+1,ceili(to/bay_length)):
		var point := bay*bay_length
		if point>from+.40 and point<to-.40:
			points.append(point)
	points.append(to)
	if is_finite(crossing):
		points.append(crossing-CROSSING_WIDTH*.50-.17)
		points.append(crossing+CROSSING_WIDTH*.50+.17)
		points.sort()
	return points

static func _deck(g: SET, mesh: SET.BUILDER.MeshBuilder, a: Vector3, b: Vector3,
		forward: Vector3, guard: bool) -> void:
	var wall_a := a-forward*.28
	var wall_b := b-forward*.28
	var edge_a := a+forward*WIDTH
	var edge_b := b+forward*WIDTH
	var web := Vector3.DOWN*.47
	mesh.quad(g.surfaces.gallery_tread,wall_a,wall_b,edge_b,edge_a,Vector3.UP)
	mesh.quad(g.surfaces.signal_steel,wall_a+web,wall_b+web,edge_b+web,edge_a+web,Vector3.DOWN)
	mesh.quad(g.surfaces.tower_bronze,edge_a,edge_b,edge_b+web,edge_a+web,forward)
	var tangent := (b-a).normalized()
	var span := a.distance_to(b)
	if guard:
		g.rail(edge_a-forward*.085,edge_b-forward*.085,maxi(1,ceili(span/2.92)))
	g.rod("chase_steel",edge_a+web,edge_b+web,.24)
	if span>2.7:
		var lip := (edge_a+edge_b)*.50+forward*.041-Vector3.UP*.269
		g.rod("waymark",lip-tangent*minf(span*.25,1.07),lip+tangent*minf(span*.25,1.07),.101)

static func _crossing(g: SET, network: PIPES, address: float, height: float, bank: float,
		sector: int) -> void:
	var wall := FOUNDATION.wall_frame(address,height,bank).origin
	var from := wall-Vector3.RIGHT*bank*(WIDTH-.24)
	var landing := FOUNDATION.service_door(g,address,height-.049,-bank)
	var to := Vector3(landing.x,height,landing.z)
	var span := to-from
	var length := span.length()
	var frame := Transform3D(Basis.looking_at(span.normalized(),Vector3.UP,true),from.lerp(to,.5))
	_part(g,frame,"signal_steel",Vector3(0,-.21,0),Vector3(CROSSING_WIDTH,.44,length+.21))
	_part(g,frame,"gallery_tread",Vector3(0,.023,0),Vector3(CROSSING_WIDTH-.10,.054,length+.10))
	var bays := maxi(4,ceili(length/3.1))
	var plate_girder := sector==2
	var braced_bays := sector==6
	var web := 1.98 if sector in [4,6,11,12] else 1.35
	var inner := length*.50
	for side: float in [-1.0,1.0]:
		var edge := side*(CROSSING_WIDTH*.50-.083)
		g.rail(frame*Vector3(edge,.048,-inner),frame*Vector3(edge,.048,inner),bays)
		_part(g,frame,"tower_bronze",Vector3(edge,-.41,0),Vector3(.219,.34,length+.15))
		_part(g,frame,"chase_steel",Vector3(edge,-web,0),Vector3(.17,.23,length-.25))
		for bay in bays:
			var a := lerpf(-inner,inner,float(bay)/bays)
			var b := a+length/bays
			if sector%2==0 or bay%3!=1:
				_part(g,frame,"waymark",Vector3(edge+side*.127,-.43,(a+b)*.50),
					Vector3(.068,.12,(b-a)*.57))
			var center := (a+b)*.50
			if plate_girder:
				_part(g,frame,"plant_oxide",Vector3(edge,-.96,center),Vector3(.172,.82,(b-a)*.97))
				_part(g,frame,"tower_bronze",Vector3(edge+side*.092,-.92,a+.10),Vector3(.089,.74,.21))
			elif braced_bays:
				var pin := frame*Vector3(edge,-web,center)
				for end: float in [a,b]:
					g.rod("signal_steel",frame*Vector3(edge,-.49,end),pin,.186)
				g.rod("chase_steel",frame*Vector3(edge,-.48,center),pin,.162)
			else:
				g.rod("chase_steel",frame*Vector3(edge,-.48,a if bay%2==0 else b),
					frame*Vector3(edge,-web,b if bay%2==0 else a),.203)
		var knee := frame*Vector3(edge,-web,inner-1.19)
		var wall_bearing := FOUNDATION.wall_frame(-knee.z,height-web-1.66,-bank)
		g.rod("chase_steel",knee,wall_bearing.origin-Vector3.RIGHT*bank*.17,.31)
	var line_y := height-2.95
	var feed := FOUNDATION.wall_frame(address,line_y,bank).origin-Vector3.RIGHT*bank*.89
	var drain := FOUNDATION.wall_frame(address,line_y,-bank).origin-Vector3.RIGHT*bank*.29
	var finish := "tower_bronze" if sector in [4,11] else "signal_steel"
	network.add_pipe(PackedVector3Array([feed,drain]),Transform3D.IDENTITY,g.surfaces[finish],.78)
	g.rod("plant_sill",feed+Vector3.BACK*.21,feed-Vector3.BACK*.21,1.06)

static func _bracket(g: SET, address: float, bank: float, height: float, forward: Vector3) -> void:
	var top := FOUNDATION.wall_frame(address,height,bank).origin
	var pin := top+forward*(WIDTH-.12)-Vector3.UP*.53
	var wall := FOUNDATION.wall_frame(address,height-3.08,bank)
	var root := wall.origin-forward*.14
	var collar := FOUNDATION.wall_frame(address,height-2.95,bank)
	g.rod("chase_steel",root,pin,.30)
	g.rod("signal_steel",top-forward*.19-Vector3.UP*.53,pin,.32)
	g.rod("plant_sill",collar.origin+forward*.89-wall.basis.x*.15,
		collar.origin+forward*.89+wall.basis.x*.15,1.04)
	g.piece(g.box_mesh,"plant_sill",root+forward*.18,Vector3(.67,1.19,.53),wall.basis)

static func _lighting(g: SET, address: float, bank: float, height: float, sector: int) -> void:
	var wall := FOUNDATION.wall_frame(address,height,bank)
	var lamp := Vector3(.27,2.32,1.0)
	var warm := sector in [0,4,11]
	g.rod("chase_steel",wall*Vector3(.27,2.29,-.14),wall*lamp,.19)
	g.piece(g.box_mesh,"signal_steel",wall*lamp,Vector3(.65,.39,.59),wall.basis)
	g.piece(g.box_mesh,"service_lens" if warm else "waymark",wall*(lamp-Vector3.UP*.215),
		Vector3(.48,.067,.43),wall.basis)
	var spill := LIGHTING._wash(g.root,"ShaftGalleryLamp",wall*(lamp-Vector3.UP*.305),
		wall*Vector3(-3.9,-4.37,2.63),Color("ecad7b") if warm else Color("aad1e5"),
		30.0,17.9,44.5,1.54)
	spill.distance_fade_enabled = true
	spill.distance_fade_begin = 154.0
	spill.distance_fade_length = 49.0

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
