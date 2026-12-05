extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const FRONTAGES := preload("res://scripts/levels/chapter_01/air_chase/chase_frontages.gd")
const BRIDGES := preload("res://scripts/levels/chapter_01/air_chase/chase_landmark_bridges.gd")

static func freight_arch(g: SET, frame: Transform3D, width: float, depth: float) -> void:
	var parts := _assembly(g,frame,"FreightArch")
	var mesh := SET.BUILDER.MeshBuilder.new()
	var centerline := PackedVector3Array()
	for i in 17:
		var t := float(i)/8.0-1.0
		centerline.append(Vector3(width*.50*t,-15.0+14.65*(1.0-t*t),0))
	for side: float in [-1.0,1.0]:
		var edge := side*depth*.40
		var rib := Transform3D(Basis.IDENTITY,Vector3.BACK*edge)*centerline
		BRIDGES._curved_chord(mesh,g.surfaces.tower_bronze,rib,1.04,1.81)
		BRIDGES._curved_chord(mesh,g.surfaces.signal_steel,
			Transform3D(Basis.IDENTITY,Vector3(0,-.76,side*.137))*rib,.93,.42)
		parts.box("chase_steel",Vector3(0,-.18,edge),Vector3(width+.22,.69,.60))
		parts.box("plant_sill",Vector3(0,.882,edge),Vector3(width+.15,.71,.38))
		for i: int in [1,3,5,11,13,15]:
			var inflection := rib[i]
			var tip := Vector3(inflection.x,-.16,edge)
			BRIDGES._beam(parts,"signal_steel",inflection,tip,.42,.61)
			parts.box("signal_steel",inflection,Vector3(1.22,.48,1.32))
			if i in [3,5,11,13]:
				var lamp := tip+Vector3(0,.51,side*.32)
				parts.box("plant_sill",lamp,Vector3(.89,.27,.20))
				parts.box("service_lens",lamp+Vector3(0,-.022,side*.121),Vector3(.71,.113,.054))
	for i: int in [2,4,6,8,10,12,14]:
		parts.box("signal_steel",centerline[i],Vector3(.58,.47,depth*.86))
		parts.box("chase_steel",Vector3(centerline[i].x,-.242,0),Vector3(.33,.37,depth*.89))
	for end: float in [-1.0,1.0]:
		var seat := Vector3(end*(width*.50-.47),-14.82,0)
		parts.box("tower_slate",seat,Vector3(3.24,2.55,depth*.96))
		parts.box("tower_bronze",seat+Vector3(0,1.20,0),Vector3(3.42,.48,depth*1.02))
		for side: float in [-1.0,1.0]:
			BRIDGES._beam(parts,"chase_steel",seat+Vector3(end*.76,-1.14,side*depth*.31),
				seat+Vector3(-end*2.46,2.43,side*depth*.31),.47,.72)
	parts.box("gallery_tread",Vector3(0,.018,0),Vector3(width+.21,.25,depth*.75))
	var chords := MeshInstance3D.new()
	chords.name = "ContinuousArchRibs"
	chords.mesh = mesh.bake()
	parts.root.add_child(chords)
	parts.flush()

static func split_maintenance_walks(g: SET, frame: Transform3D, width: float, depth: float,
		east_heel: float) -> void:
	var parts := _assembly(g,frame,"SplitMaintenanceWalks")
	for side: float in [-1.0,1.0]:
		var length := width*(.312 if side<0.0 else .237)
		var end := side*width*.50
		var tip := end-side*length
		var middle := (end+tip)*.50
		var z := -side*depth*.19
		var deck_depth := depth*(.84 if side<0.0 else .70)
		parts.box("chase_steel",Vector3(middle,-.43,z),Vector3(length+.18,.90,deck_depth))
		parts.box("gallery_tread",Vector3(middle,.042,z),Vector3(length,.127,deck_depth*.95))
		parts.box("tower_bronze",Vector3(end-side*.52,1.24,z),Vector3(2.87,2.50,deck_depth+1.04))
		var door := Vector3(end-side*2.00,1.22,z)
		parts.box("plant_sill",door,Vector3(.13,2.22,1.52))
		parts.box("tin_gray",door-Vector3.RIGHT*side*.071,Vector3(.067,2.05,1.30))
		parts.box("waymark",door+Vector3(-side*.12,1.07,0),Vector3(.099,.085,1.11))
		for flank: float in [-1.0,1.0]:
			var trim := z+flank*(deck_depth*.50-.17)
			var outer := Vector3(end,0,trim)
			var corner := Vector3(tip,0,trim)
			parts.rail(outer,corner,maxi(2,roundi(length/2.22)))
			var heel := -5.49 if side<0.0 else east_heel
			BRIDGES._beam(parts,"tower_bronze",outer+Vector3.UP*heel,
				outer.lerp(corner,.83)-Vector3.UP*.81,.56,.78)
			parts.box("tower_slate",outer+Vector3.UP*(heel+.13),Vector3(2.67,1.57,1.05))
			parts.box("plant_sill",outer.lerp(corner,.57)-Vector3.UP*.767,Vector3(.31,.41,.44))
		parts.rail(Vector3(tip,.013,z-deck_depth*.50+.16),Vector3(tip,.013,z+deck_depth*.50-.16),2)
		if side<0.0:
			_west_deck(parts,length,end,z,deck_depth)
		else:
			_east_deck(parts,length,end,z,deck_depth)
		var lamp := Vector3(lerpf(end,tip,.78),-.96,z+deck_depth*.27)
		parts.box("signal_steel",lamp+Vector3.UP*.14,Vector3(.94,.34,.65))
		parts.box("service_lens" if side<0.0 else "waymark",lamp-Vector3.UP*.045,Vector3(.72,.115,.49))
		var tint := Color("efb885") if side<0.0 else Color("a6c0da")
		var title := "MaintenanceDeckLightWest" if side<0.0 else "MaintenanceDeckLightEast"
		_wash(parts,title,lamp-Vector3.UP*.14,
			lamp+Vector3(side*5.7,-12.4,4.6),tint,19.5,25.5)
	parts.root.get_node("ServicePipes").bake()
	parts.flush()

static func _west_deck(g: SET, length: float, end: float, z: float, depth: float) -> void:
	var cabin := Vector3(end+length*.423,1.50,z-depth*.13)
	var w := length*.35
	g.box("tower_slate",cabin,Vector3(w,2.78,depth*.57))
	g.box("roof_zinc",cabin+Vector3(.092,1.50,-.053),Vector3(w+.66,.31,depth*.72))
	BRIDGES._ribbon_windows(g,cabin+Vector3(0,.21,depth*.295),w*.80,1.14,3,"passage_glass_amber")
	g.box("plant_sill",Vector3(cabin.x+w*.50+.118,1.09,cabin.z),Vector3(.27,2.04,1.02))
	g.box("service_lens",Vector3(cabin.x+w*.50+.32,2.18,cabin.z),Vector3(.15,.102,1.01))
	for i in 2:
		var x := end+length*(.69+.133*float(i))
		g.box("plant_oxide",Vector3(x,.438,z-depth*.20),Vector3(.78,.74,.86))
		g.box("tin_ochre",Vector3(x,.855,z-depth*.20),Vector3(.82,.151,.92))

static func _east_deck(g: SET, length: float, end: float, z: float, depth: float) -> void:
	var housing := Vector3(end-length*.43,1.12,z-depth*.103)
	var w := minf(4.24,length*.64)
	g.box("signal_steel",housing,Vector3(w,1.95,depth*.65))
	g.box("roof_flashing",housing+Vector3.UP*1.08,Vector3(w+.17,.31,depth*.77))
	for i in 7:
		var x := housing.x+w*(-.40+.134*float(i))
		g.box("plant_sill",Vector3(x,1.15,housing.z+depth*.334),Vector3(.23,1.38,.081))
	var points := PackedVector3Array([Vector3(end,3.91,housing.z),Vector3(housing.x+.98,3.91,housing.z),
		Vector3(housing.x+.14,3.50,housing.z),Vector3(housing.x-.21,2.46,housing.z),
		Vector3(housing.x-.21,2.04,housing.z)])
	FRONTAGES._bent_pipe(g,Transform3D.IDENTITY,points,"plant_oxide",.62)
	g.rod("tower_bronze",points[0]-Vector3.RIGHT*.14,points[0]+Vector3.RIGHT*.23,.89)
	g.rod("tower_bronze",points[1],points[1]+Vector3.RIGHT*.31,.86)

static func dispatch_crossing(g: SET, frame: Transform3D, width: float, depth: float) -> void:
	var parts := _assembly(g,frame,"DispatchCrossing")
	parts.box("signal_steel",Vector3(0,-.37,0),Vector3(width+.23,.94,depth*.94))
	parts.box("gallery_tread",Vector3(0,.145,0),Vector3(width+.25,.19,depth*.91))
	var hub := Vector3(-width*.266,1.86,-depth*.093)
	var upper_width := width*.39
	parts.box("tower_bronze",hub,Vector3(upper_width,3.22,depth*.79))
	parts.box("roof_flashing",hub+Vector3.UP*1.69,Vector3(upper_width+.49,.37,depth*.93))
	BRIDGES._ribbon_windows(parts,hub+Vector3(0,.166,depth*.40),upper_width*.91,1.66,6,"passage_glass_ice")
	parts.box("plant_sill",hub+Vector3(upper_width*.50+.133,-.324,.0),Vector3(.267,2.48,1.38))
	var tip := Vector3(width*.50,.24,0)
	for side: float in [-1.0,1.0]:
		var rail := Vector3(0,0,side*depth*.437)
		parts.rail(Vector3(-width*.067,.24,0)+rail,tip+rail,10)
		var z := -side*depth*.393
		parts.box("chase_steel",Vector3(0,-.923,z),Vector3(width+.12,.36,.42))
		for end: float in [-1.0,1.0]:
			var base := Vector3(end*(width*.50+.10),-4.01,z)
			parts.box("tower_slate",base,Vector3(2.16,1.09,.96))
			BRIDGES._beam(parts,"tower_bronze",base,Vector3(end*width*.366,-.805,z),.55,.77)
	var room := Vector3(width*.148,-6.92,depth*.59)
	var room_width := width*.355
	var room_depth := depth*.89
	parts.box("tower_slate",room+Vector3(0,-1.63,0),Vector3(room_width+.71,.61,room_depth+.14))
	parts.box("signal_steel",room,Vector3(room_width,2.86,room_depth))
	parts.box("tower_bronze",room+Vector3.UP*1.56,Vector3(room_width+.47,.42,room_depth+.37))
	BRIDGES._ribbon_windows(parts,room+Vector3(0,.135,room_depth*.502),room_width*.86,1.56,5,"passage_glass_amber")
	# The dispatch room connects to the open right-hand deck by a service hoist.
	var shaft_low := room.y+1.17
	var shaft_top := 2.89
	var shaft := Vector3(room.x+room_width*.138,(shaft_low+shaft_top)*.50,room.z-room_depth*.28)
	parts.box("tower_bronze",shaft,Vector3(1.85,shaft_top-shaft_low,1.64))
	parts.box("signal_steel",Vector3(shaft.x,shaft_top,shaft.z),Vector3(2.10,.23,1.91))
	var landing := Vector3(shaft.x,1.43,shaft.z-.831)
	parts.box("plant_sill",landing,Vector3(1.30,2.35,.118))
	parts.box("tin_gray",landing-Vector3.BACK*.078,Vector3(1.12,2.15,.077))
	parts.box("waymark",landing+Vector3(0,1.14,-.152),Vector3(1.01,.081,.093))
	for side: float in [-1.0,1.0]:
		var x := room.x+side*room_width*.402
		var top := Vector3(x+side*.85,-.49,0)
		parts.box("tower_bronze",top,Vector3(1.03,.62,depth*1.03))
		for flank: float in [-1.0,1.0]:
			var head := top+Vector3.BACK*flank*depth*.39
			var saddle := Vector3(x,room.y-1.81,room.z+flank*room_depth*.42)
			BRIDGES._beam(parts,"chase_steel",head,saddle,.61,.68)
			BRIDGES._beam(parts,"signal_steel",head-Vector3.UP*.19,
				Vector3(x-side*2.28,room.y+1.14,room.z+flank*room_depth*.44),.38,.44)
			parts.box("plant_sill",saddle,Vector3(1.03,.44,.81))
		parts.box("plant_sill",Vector3(x,room.y-1.944,room.z),Vector3(.48,.34,room_depth+.45))
	var lamp := room+Vector3(room_width*.29,-2.01,room_depth*.29)
	parts.box("signal_steel",lamp+Vector3.UP*.18,Vector3(1.62,.39,.86))
	parts.box("service_lens",lamp,Vector3(1.23,.13,.63))
	_wash(parts,"DispatchWorkLight",lamp-Vector3.UP*.19,
		lamp+Vector3(width*.24,-20.0,7.3),Color("edb38a"),24.5,38.4)
	parts.flush()

static func _assembly(g: SET, frame: Transform3D, title: String) -> SET:
	var node := Node3D.new()
	node.name = title
	node.transform = frame
	g.root.add_child(node)
	return SET.new(node,g.surfaces)

static func _wash(g: SET, title: String, at: Vector3, target: Vector3, color: Color,
		energy: float, distance: float) -> void:
	var wash := LIGHTING._wash(g.root,title,at,target,color,energy,distance,26.0,.94)
	wash.distance_fade_enabled = true
	wash.distance_fade_begin = 128.0
	wash.distance_fade_length = 48.0
