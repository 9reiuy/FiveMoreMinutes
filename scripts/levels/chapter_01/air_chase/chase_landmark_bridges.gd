extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const CABLES := preload("res://scripts/levels/chapter_01/air_chase/chase_signage.gd")

enum Use { EXHAUST, CONCOURSE, FREIGHT }
const SITES := {2:Use.EXHAUST,4:Use.CONCOURSE,7:Use.FREIGHT,10:Use.EXHAUST,11:Use.FREIGHT}
# Longitudinal offsets give the hanging decks separate sightlines from the crossings that carry them.
const SUSPENSIONS := {2:Vector2(3.80,9.0),7:Vector2(11.30,-8.0),11:Vector2(10.20,-9.0)}

static func build(g: SET, frame: Transform3D, width: float, depth: float, sector: int) -> void:
	if not SITES.has(sector):
		return
	var support := Node3D.new()
	support.name = "LandmarkBridge"
	var placement: Vector2 = SUSPENSIONS.get(sector,Vector2.ZERO)
	support.transform = frame.translated(Vector3(0,-placement.x,placement.y))
	g.root.add_child(support)
	var parts := SET.new(support,g.surfaces)
	var use: Use = SITES[sector]
	match use:
		Use.EXHAUST:
			_exhaust(parts,width,depth,sector==10)
		Use.CONCOURSE:
			_concourse(parts,width,depth)
		Use.FREIGHT:
			_freight(parts,width,depth,sector==11)
	if placement.x>0.0:
		var upper := frame.basis.inverse()*(frame.origin-support.position)
		_suspended_deck(parts,width,depth,upper,use==Use.FREIGHT)
	parts.flush()

static func _suspended_deck(g: SET, width: float, depth: float, upper: Vector3, freight: bool) -> void:
	var top := .95 if freight else -1.10
	var edge := depth*(.40 if freight else .46)
	var foot_y := -.05 if freight else -.85
	for side: float in [-1.0,1.0]:
		var z := edge*side
		g.box("signal_steel",Vector3(0,foot_y,z),Vector3(width*.928,.46,.56))
		for end: float in [-1.0,1.0]:
			var saddle := Vector3(width*.442*end,foot_y,z)
			var anchor := Vector3(saddle.x+end*.37,top,z)+upper
			var pivot := saddle+Vector3.UP*4.32 if freight else saddle
			if freight:
				_beam(g,"tower_slate",saddle,pivot,.96,1.11)
				g.box("tower_bronze",pivot,Vector3(1.12,.60,1.08))
			_beam(g,"tower_slate",pivot,anchor,.96,1.11)
			g.box("tower_bronze",anchor,Vector3(1.32,.71,1.22))
			var knee := saddle+Vector3(-end*2.64,.07,0)
			var brace := pivot if freight else anchor-Vector3.UP*1.18
			_beam(g,"chase_steel",brace,knee,.54,.59)
			g.box("plant_sill",knee,Vector3(.87,.54,.71))
	for x: float in [-.355,.346]:
		g.box("plant_sill",Vector3(width*x,foot_y-.14,0),Vector3(.69,.38,edge*2.0+.40))

static func _exhaust(g: SET, width: float, depth: float, reverse: bool) -> void:
	var bias := -1.0 if reverse else 1.0
	var crown := 11.42 if reverse else 13.28
	var profile := PackedVector2Array([Vector2(-width*.451,1.55),Vector2(-width*.348,5.40),
		Vector2(-width*.215,9.54),Vector2(width*.045,crown),Vector2(width*.246,crown-1.0),
		Vector2(width*.362,7.11),Vector2(width*.453,1.63)])
	for i in profile.size():
		profile[i].x *= bias
	var mesh := SET.BUILDER.MeshBuilder.new()
	var load_points := PackedVector3Array()
	for z: float in [-depth*.46,depth*.46]:
		var chord := PackedVector3Array()
		for p in profile:
			chord.append(Vector3(p.x,p.y,z))
		_curved_chord(mesh,g.surfaces.tower_slate,chord,1.91,1.56)
		for point: Vector3 in chord:
			if point.y>4.0:
				if z>0.0:
					_beam(g,"signal_steel",point,point-Vector3.BACK*z*2.0,.61,.54)
			else:
				g.box("tower_bronze",point-Vector3.UP*.41,Vector3(2.45,1.20,1.81))
				g.box("signal_steel",Vector3(point.x,.18,z),Vector3(1.31,2.78,1.24))
		load_points.append(chord[2])
		load_points.append(chord[4])
		if z>0.0:
			for i in [1,3,4]:
				var marker := chord[i].lerp(chord[i+1],.67)+Vector3.BACK*1.03
				g.box("chase_steel",marker,Vector3(.75,.39,.20))
				g.box("service_lens",marker+Vector3.BACK*.117,Vector3(.49,.118,.065))
	var shroud := MeshInstance3D.new()
	shroud.name = "ExhaustArches"
	shroud.mesh = mesh.bake()
	g.root.add_child(shroud)

	var half := width*.105
	var machinery := Vector3(width*.097*bias,7.28,-.37)
	g.box("chase_steel",machinery,Vector3(half*2.0,4.82,depth*.79))
	g.box("roof_zinc",machinery+Vector3.UP*2.48,Vector3(half*2.0+.34,.29,depth*.88))
	var face := machinery+Vector3(0,-.13,depth*.423)
	g.box("plant_sill",face,Vector3(half*1.85,3.37,.29))
	for i in 5:
		var x := (float(i)-2.0)*half*.367
		g.box("signal_steel",face+Vector3(x,0,.177),Vector3(.33,3.31,.31))
		g.box("service_lens",face+Vector3(x,-1.42,.36),Vector3(.16,.37,.052))
	for i in load_points.size():
		var strut := load_points[i]
		var joint := machinery+Vector3(signf(strut.x)*half*.89,1.84,strut.z*.61)
		_beam(g,"chase_steel",strut,joint,.83,.92)
		_beam(g,"plant_sill",strut-Vector3.UP*.72,joint-Vector3.UP*.38,.41,.38)
	var head := machinery+Vector3(half*.66,-2.67,depth*.32)
	for offset: float in [-.37,.39]:
		var duct := Vector3(machinery.x+half*offset,3.91,machinery.z-.91)
		g.rod("signal_steel",duct,duct+Vector3.UP*1.26,1.23)
		g.rod("plant_sill",duct,duct+Vector3.UP*.27,1.55)
	_sconce(g,head,Vector3(width*-.31*bias,-9.6,5.9),Color("c6dde6"),"waymark")

static func _concourse(g: SET, width: float, depth: float) -> void:
	var clear := width*.36
	var deck := Vector3(width*.051,5.34,-.38)
	# Two braced cores bear the inhabited deck. Between them the canyon is visible through the arcades.
	for side: float in [-1.0,1.0]:
		var base := Vector3(side*width*.425,1.51,-.28)
		var shoulder := Vector3(side*width*.198,10.78,depth*.11)
		_beam(g,"tower_bronze",base,shoulder,depth*.90,2.84)
		g.box("chase_steel",base-Vector3.UP*1.57,Vector3(1.72,2.62,depth*.96))
		_beam(g,"chase_steel",base+Vector3.BACK*depth*.43,shoulder+Vector3.BACK*depth*.43,.75,1.03)
		var core := base.lerp(shoulder,.63)
		g.box("tower_slate",core+Vector3(0,-.14,-.20),Vector3(3.58,5.12,depth*.69))
		var seat := deck+Vector3(side*clear*.43,-.14,depth*.24)
		var brace := base.lerp(shoulder,.35)
		_beam(g,"tower_bronze",brace,seat,1.26,.86)
		_beam(g,"chase_steel",brace-Vector3.UP*1.36,seat+Vector3(0,-.26,-depth*.24),.63,.69)
		for light: float in [-.70,.72]:
			var at := core+Vector3(light,-1.4,depth*.47)
			g.box("plant_sill",at,Vector3(.43,2.26,.25))
			g.box("warm_window",at+Vector3.BACK*.158,Vector3(.182,1.17,.073))
		g.box("tower_bronze",shoulder+Vector3.UP*.28,Vector3(3.39,1.28,depth*.93))
		CABLES._cable(g,base+Vector3(0,.70,depth*.52),seat+Vector3(0,-.39,depth*.19),.83,.18)
	g.box("tower_slate",deck+Vector3.UP*.26,Vector3(clear+1.0,1.01,depth*.91))
	var room := deck+Vector3(0,1.99,depth*.18)
	g.box("chase_steel",room,Vector3(clear,3.23,depth*.64))
	_ribbon_windows(g,room+Vector3(0,-.081,depth*.334),clear*.90,1.93,6,"passage_glass_amber")
	var roof := deck+Vector3(width*.026,4.23,-depth*.006)
	g.box("roof_zinc",roof,Vector3(clear*1.11,.72,depth*.85),-.05)
	g.box("tower_bronze",roof+Vector3(-.51,.54,.68),Vector3(clear*.83,.48,depth*.691))
	var upper := Vector3(0,10.68,.17)
	g.box("chase_steel",upper,Vector3(width*.435,1.26,depth*.84))
	g.box("plant_sill",upper+Vector3(0,.703,depth*.37),Vector3(width*.427,.195,.29))
	_sconce(g,deck+Vector3(clear*.30,-.27,depth*.20),Vector3(width*.36,-11.6,8.4),
		Color("eda675"),"service_lens")

static func _freight(g: SET, width: float, depth: float, reverse: bool) -> void:
	var bias := -1.0 if reverse else 1.0
	for side: float in [-1.0,1.0]:
		var roof := side==bias
		var run := width*(.29 if roof else .225)
		var lift := 10.64 if roof else 7.71
		var center := Vector3(side*width*(.306 if roof else .350),5.99,-depth*.077*side)
		var edge := depth*(.415 if roof else .378)
		g.box("tower_bronze",center-Vector3.UP*1.99,Vector3(run+.82,.68,edge*2.0+.79))
		# The terminal deck rests on both girders, leaving the rail clearance below it.
		var foot_depth := depth*.40
		for end: float in [-.31,.32]:
			var x := center.x+end*run
			for z: float in [-foot_depth,foot_depth]:
				var foot := Vector3(x,.85,z)
				var head := Vector3(x+.71*side,3.83,z)
				_beam(g,"chase_steel",foot,head,.72,.77)
				g.box("plant_sill",foot-Vector3.UP*.32,Vector3(1.32,1.20,.88))
		g.box("tower_slate",center-Vector3.UP*.17,Vector3(run,2.94,edge*2.0))
		if roof:
			_loading_doors(g,center+Vector3(0,-.18,edge+.03),run)
		else:
			_ribbon_windows(g,center+Vector3(.0,.291,edge+.03),run*.89,1.44,4,"passage_glass_amber")
		var room := Vector3(center.x+side*run*.10,(lift+7.12)*.50,center.z-.44*side)
		g.box("signal_steel",room,Vector3(run*.72,lift-7.12,edge*1.77))
		g.box("roof_roll",Vector3(room.x,lift+.224,room.z),Vector3(run*.78,.46,edge*1.94),side*.042)
		for brace: float in [-.34,.32]:
			var x := center.x+brace*run
			_beam(g,"chase_steel",Vector3(x,4.14,center.z-edge*.87),
				Vector3(x,lift-.44,center.z+edge*.83),.66,.61)
		if roof:
			for fan in 3:
				var vent := Vector3(room.x+run*(float(fan)-1)*.23,lift+.55,room.z)
				g.box("chase_steel",vent,Vector3(.98,.67,1.60))
				g.rod("plant_sill",vent+Vector3.UP*.297,vent+Vector3.UP*.505,.81)
		var pin := center+Vector3(-side*run*.512,2.57,edge-.21)
		var key := center+Vector3(-side*run*.572,-1.96,edge+.45)
		_beam(g,"tower_bronze",pin,key,.81,.69)
	var at := Vector3(width*.18*bias,3.64,depth*.42)
	_sconce(g,at,Vector3(width*.33*bias,-15.0,6.1),Color("d5b286"),"service_lens")

static func _loading_doors(g: SET, face: Vector3, width: float) -> void:
	var span := width*.267
	for bay in 3:
		var door := face+Vector3((float(bay)-1.0)*width*.304,0,0)
		g.box("chase_steel",door,Vector3(span+.20,2.34,.29))
		g.box("tin_gray",door+Vector3.BACK*.166,Vector3(span-.13,2.09,.141))
		g.box("plant_sill",door+Vector3(0,-.996,.27),Vector3(span-.11,.14,.22))
		var rail := door+Vector3(0,.973,.305)
		g.box("tower_bronze",rail,Vector3(span+.31,.26,.61))
		g.box("service_lens",rail+Vector3(0,-.15,.18),Vector3(span*.73,.084,.24))
		for line in 4:
			var y := -.64+float(line)*.418
			g.box("plant_sill",door+Vector3(0,y,.239),Vector3(span-.18,.09,.14))

static func _curved_chord(mesh: SET.BUILDER.MeshBuilder, material: Material,
		path: PackedVector3Array, depth: float, thickness: float) -> void:
	var rings: Array[PackedVector3Array] = []
	for i in path.size():
		var axis := (path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]).normalized()
		var normal := Vector3(-axis.y,axis.x,0)
		if normal.y<0.0:
			normal = -normal
		var along := normal*thickness*.5
		var edge := Vector3.BACK*depth*.5
		var p := path[i]
		rings.append(PackedVector3Array([p+along+edge,p-along+edge,p-along-edge,p+along-edge]))
	for i in range(1,rings.size()):
		var before := rings[i-1]
		var after := rings[i]
		for side in 4:
			var next := (side+1)%4
			var outward := (before[side]+before[next])*.5-path[i-1]
			mesh.quad(material,before[side],after[side],after[next],before[next],outward.normalized())
	for cap: int in [0,rings.size()-1]:
		var ring := rings[cap]
		var neighbor := 1 if cap==0 else cap-1
		mesh.quad(material,ring[0],ring[1],ring[2],ring[3],(path[cap]-path[neighbor]).normalized())

static func _ribbon_windows(g: SET, face: Vector3, width: float, height: float, bays: int, finish: String) -> void:
	var stride := width/float(bays)
	g.box("plant_sill",face-Vector3.BACK*.03,Vector3(width+.32,height+.31,.19))
	for bay in bays:
		var center := face+Vector3((float(bay)+.5)*stride-width*.50,0,.101)
		g.piece(g.pane_mesh,finish,center,Vector3(stride-.151,height,1))
		g.box("signal_steel",center+Vector3(stride*.49,0,.027),Vector3(.13,height+.21,.113))
	g.box("tower_bronze",face+Vector3(0,-height*.55,.118),Vector3(width+.22,.153,.30))

static func _sconce(g: SET, at: Vector3, target: Vector3, color: Color, lens: String) -> void:
	g.box("chase_steel",at+Vector3.UP*.21,Vector3(1.67,.62,1.10))
	g.box(lens,at-Vector3.UP*.139,Vector3(1.23,.097,.73))
	var wash := LIGHTING._wash(g.root,"BridgeWorkLight",at-Vector3.UP*.26,
		target,color,24.5,36.8,27.0,1.12)
	wash.distance_fade_enabled = true
	wash.distance_fade_begin = 124.0
	wash.distance_fade_length = 44.0

static func _beam(g: SET, finish: String, from: Vector3, to: Vector3, width: float, height: float) -> void:
	var axis := to-from
	var direction := axis.normalized()
	var up := Vector3.FORWARD if absf(direction.y)>.91 else Vector3.UP
	g.piece(g.box_mesh,finish,(from+to)*.5,Vector3(width,height,axis.length()+.12),
		Basis.looking_at(direction,up,true))
