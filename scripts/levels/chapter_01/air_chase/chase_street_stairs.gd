extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const TOWERS := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const PATRONS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_patrons.gd")

enum { OPEN_STEEL, MARKET, TRANSIT, SERVICE }

# Bank, position within the frontage, direction of the lower flight, and enclosure.
const PLANS := {
	1:Vector4(-1,-.15,1,OPEN_STEEL), 2:Vector4(1,.19,-1,MARKET),
	4:Vector4(-1,.18,-1,TRANSIT), 7:Vector4(-1,-.19,1,SERVICE),
	8:Vector4(-1,.15,-1,OPEN_STEEL), 10:Vector4(-1,-.16,1,MARKET),
	11:Vector4(1,.18,-1,TRANSIT), 13:Vector4(-1,.14,-1,SERVICE),
}
const LANDING_LENGTH := 2.05
const FLIGHT_WIDTH := 1.54
const FLIGHT_STEPS := 22
const RISE := TOWERS.UPPER_ARCADE.x-TOWERS.STREET_ARCADE.x
const FLOOR_LIP := .03

static func opening(width: float, plan: Vector4) -> Vector2:
	var inside := width*plan.y
	var outside := inside-plan.z*LANDING_LENGTH
	return Vector2(minf(inside,outside),maxf(inside,outside))

static func build(g: SET, wall: Transform3D, width: float, street_edge: float,
		upper_edge: float, plan: Vector4, patrons: PATRONS, seed: int) -> void:
	var dir := plan.z
	var style := int(plan.w)
	var frame := wall.translated_local(Vector3(width*plan.y,FLOOR_LIP,0))
	var run := [6.44,6.06,6.81,6.38][style] as float
	var inner := street_edge+.61
	var outer := inner+FLIGHT_WIDTH+.15
	var half := FLIGHT_WIDTH*.5
	var far_x := dir*run
	var end_x := -dir*LANDING_LENGTH
	var turn_x := far_x+dir*LANDING_LENGTH
	var mid := RISE*.5
	var deck := SET.BUILDER.MeshBuilder.new()
	var tread: Material = g.surfaces.plant_cast if style==MARKET else g.surfaces.gallery_tread
	var low_steps := _flight(g,deck,frame,tread,Vector3(0,0,inner),Vector3(far_x,mid,inner))
	var high_steps := _flight(g,deck,frame,tread,Vector3(far_x,mid,outer),Vector3(0,RISE,outer))
	_landing(deck,g.surfaces.arcade_paving,end_x,0.0,street_edge-.20,inner+half,0.0)
	_landing(deck,g.surfaces.arcade_paving,far_x,turn_x,inner-half,outer+half,mid)
	_landing(deck,g.surfaces.arcade_paving,end_x,0.0,upper_edge-.19,outer+half,RISE)
	var steps := MeshInstance3D.new()
	steps.name = "StreetStairs"
	steps.transform = frame
	steps.mesh = deck.bake()
	g.root.add_child(steps)
	_guard(g,frame,Vector3(end_x,0,street_edge-.07),Vector3(end_x,0,inner+half))
	_guard(g,frame,Vector3(end_x,0,inner+half),Vector3(0,0,inner+half))
	_guard(g,frame,Vector3(end_x,RISE,upper_edge-.07),Vector3(end_x,RISE,outer+half))
	_guard(g,frame,Vector3(end_x,RISE,outer+half),Vector3(0,RISE,outer+half))
	_guard(g,frame,Vector3(0,RISE,upper_edge-.07),Vector3(0,RISE,outer-half))
	_guard(g,frame,Vector3(far_x,mid,inner-half),Vector3(turn_x,mid,inner-half))
	_guard(g,frame,Vector3(turn_x,mid,inner-half),Vector3(turn_x,mid,outer+half))
	_guard(g,frame,Vector3(turn_x,mid,outer+half),Vector3(far_x,mid,outer+half))
	_bearing(g,frame,end_x*.54,.00,inner+half,2.18)
	# The turn hangs from the floor above, with the brace outside its guardrail.
	_bearing(g,frame,turn_x+dir*.11,mid,outer+half,-1.27)
	_bearing(g,frame,end_x*.56,RISE,outer+half,2.91)
	_cover(g,frame,style,dir,Vector3(turn_x-dir*.84,mid,outer-.55),outer+half,inner-half)
	if patrons!=null:
		var approach := end_x*.535
		var turn := (far_x+turn_x)*.50
		var route := PackedVector3Array([
			Vector3(approach,0,street_edge-.13),Vector3(approach,0,inner),Vector3(-dir*.013,0,inner),
		])
		route.append_array(low_steps)
		route.append(Vector3(turn,mid,inner))
		route.append(Vector3(turn,mid,outer))
		route.append(Vector3(far_x+dir*.013,mid,outer))
		route.append_array(high_steps)
		route.append(Vector3(approach,RISE,outer))
		route.append(Vector3(approach,RISE,upper_edge-.12))
		patrons.follow_route(g.root,frame.translated_local(Vector3.UP*.018)*route,seed,.84+.04*float(style))

static func _flight(g: SET, mesh: SET.BUILDER.MeshBuilder, frame: Transform3D, tread: Material,
		from: Vector3, to: Vector3) -> PackedVector3Array:
	var stride := absf(to.x-from.x)/float(FLIGHT_STEPS)
	var rise := (to.y-from.y)/float(FLIGHT_STEPS)
	var dir := signf(to.x-from.x)
	var footfalls := PackedVector3Array()
	for i in FLIGHT_STEPS:
		var z := from.z
		var x := from.x+dir*stride*(float(i)+.5)
		var y := from.y+float(i+1)*rise
		mesh.box(tread,Vector3(x,y-.081,z),Vector3(stride,.162,FLIGHT_WIDTH))
		# Register both edges of the tread so the crossing stays level between risers.
		var approach := stride*.50-.013
		footfalls.append(Vector3(x-dir*approach,y,z))
		footfalls.append(Vector3(x+dir*approach,y,z))
		if i%5==0 or i==FLIGHT_STEPS-1:
			_part(g,frame,"plant_sill",Vector3(x-dir*stride*.32,y+.006,z),Vector3(.051,.022,FLIGHT_WIDTH-.13))
	for side: float in [-1.0,1.0]:
		var rail := Vector3.BACK*side*(FLIGHT_WIDTH*.5-.055)
		_guard(g,frame,from+rail,to+rail)
		var lower := rail-Vector3.UP*.235
		_beam(g,frame,"signal_steel",from+lower,to+lower,.21,.36)
		if side>0.0:
			for t: float in [.24,.54,.84]:
				var mark := from.lerp(to,t)+lower+Vector3(0,.038,.119)
				_part(g,frame,"waymark",mark,Vector3(.23,.063,.054))
	return footfalls

static func _landing(mesh: SET.BUILDER.MeshBuilder, finish: Material, a: float, b: float,
		z_min: float, z_max: float, top: float) -> void:
	mesh.box(finish,Vector3((a+b)*.5,top-.127,(z_min+z_max)*.5),Vector3(absf(a-b),.254,z_max-z_min))

static func _bearing(g: SET, frame: Transform3D, x: float, deck: float, edge: float, drop: float) -> void:
	# The bearing and brace meet the tower's solid floor layers beside the arcade.
	var a := Vector3(x,deck-.291,-.39)
	var b := Vector3(x,deck-.291,edge+.05)
	var foot := Vector3(x,deck-drop,-.58)
	_beam(g,frame,"chase_steel",a,b,.31,.43)
	_beam(g,frame,"signal_steel",foot,b,.28,.30)
	_part(g,frame,"plant_oxide",foot+Vector3.BACK*.68,Vector3(.62,.79,.47))
	_part(g,frame,"plant_sill",b+Vector3(0,.127,-.17),Vector3(.53,.16,.54))

static func _cover(g: SET, frame: Transform3D, style: int, dir: float, center: Vector3,
		outer_edge: float, inner_edge: float) -> void:
	var cap := center+Vector3.UP*(3.18 if style==TRANSIT else 2.78)
	var span := outer_edge-inner_edge
	var color: Color = [Color("f6c184"),Color("ff9263"),Color("8ad0de"),Color("b9c8da")][style]
	var lens := "waymark" if style>=TRANSIT else "service_lens"
	var post_x := center.x+dir*.62
	for z: float in [inner_edge+.13,outer_edge-.13]:
		_part(g,frame,"plant_sill",Vector3(post_x,center.y+.08,z),Vector3(.35,.16,.39))
		_beam(g,frame,"signal_steel",Vector3(post_x,center.y+.14,z),Vector3(post_x,cap.y,z),.14,.16)
	var mount := Vector3(post_x,cap.y,center.z)
	_part(g,frame,"chase_steel",mount,Vector3(.29,.32,span+.28))
	if style!=OPEN_STEEL:
		var canopy := frame.translated_local(Vector3(center.x-dir*.33,cap.y+.186,(inner_edge+outer_edge)*.5))
		var skin: String = ["","tin_red_roof","roof_zinc","roof_roll"][style]
		canopy.basis *= Basis(Vector3.FORWARD,dir*(.135 if style==MARKET else .066))
		_part(g,canopy,skin,Vector3.ZERO,Vector3(2.78,.15,span+.42))
		_part(g,canopy,"roof_flashing",Vector3(dir*1.37,-.07,0),Vector3(.144,.22,span+.56))
	if style==MARKET:
		for z: float in [center.z-.82,center.z+.74]:
			g.globe("paper_lantern",frame*Vector3(post_x,cap.y-.39,z),Vector3(.29,.40,.29))
	elif style==TRANSIT or style==SERVICE:
		var trim := Vector3(post_x+.104*dir,center.y+1.65,outer_edge-.137)
		_part(g,frame,"chase_steel",trim,Vector3(.26,1.16,.37))
		_part(g,frame,lens,trim+Vector3(0,.27,.201),Vector3(.16,.37,.058))
	var source := Vector3(post_x,cap.y-.182,center.z)
	_part(g,frame,lens,source,Vector3(.169,.079,1.24 if style>=TRANSIT else .76))
	var lamp := LIGHTING._wash(g.root,"StairLandingLight",frame*(source-Vector3.UP*.095),
		frame*(center+Vector3(-dir*.91,-.37,.01)),color,11.7,9.85,52.0,1.12)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 83.0
	lamp.distance_fade_length = 29.0

static func _guard(g: SET, frame: Transform3D, a: Vector3, b: Vector3) -> void:
	g.rail(frame*a,frame*b,maxi(1,ceili(a.distance_to(b)/1.84)))

static func _beam(g: SET, frame: Transform3D, finish: String, a: Vector3, b: Vector3, w: float, h: float) -> void:
	var direction := b-a
	var up := Vector3.UP if absf(direction.normalized().y)<.97 else Vector3.RIGHT
	var beam := Transform3D(frame.basis*Basis.looking_at(direction.normalized(),up,true),frame*((a+b)*.5))
	_part(g,beam,finish,Vector3.ZERO,Vector3(w,h,direction.length()+.065))

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
