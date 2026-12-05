extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const SKYLINE := preload("res://scripts/levels/chapter_01/air_chase/chase_skyline_facades.gd")
const PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")

enum { CONCOURSE, RELAY, COOLING, DISTRIBUTION, HOIST }

# Rear podiums visible through bends or the openings between the first row of towers.
const SITES := {
	Vector3i(0,1,0): CONCOURSE,
	Vector3i(0,1,1): DISTRIBUTION,
	Vector3i(5,1,1): HOIST,
	Vector3i(6,1,0): COOLING,
	Vector3i(7,1,1): DISTRIBUTION,
	Vector3i(8,1,0): RELAY,
	Vector3i(10,-1,0): CONCOURSE,
	Vector3i(12,-1,0): RELAY,
	Vector3i(13,1,0): HOIST,
	Vector3i(13,1,1): COOLING,
}

static func build(g: SET, shell: Mesh, at: Vector3, size: Vector2, bank: float,
		levels: Vector2, finish: String, use: int, seed: int) -> void:
	if use>=COOLING:
		_plant_hall(g,shell,at,size,bank,levels,finish,use,seed)
		return
	var sill := 5.17 if use==CONCOURSE else 7.12
	var soffit := levels.y-4.38
	var front := Transform3D(Basis(Vector3.UP,-bank*PI*.50),
		at-Vector3.RIGHT*bank*size.x*.50)
	var depth := size.x
	var length := size.y
	var bay := depth*.46
	var column_width := maxf(2.12,depth*.114)
	var column_length := length*.121
	var middle_depth := (column_width+bay)*.50
	var clear_depth := bay-column_width
	# Carry the upper core on a full-height rear spine and three street-side piers.
	_mass(g,shell,finish,at,size,Vector2(levels.x,sill))
	var band := Vector2(sill-.09,soffit+.08)
	_mass(g,shell,"tower_slate",front*Vector3(0,0,-(depth+bay)*.50),
		Vector2(depth-bay,length),band)
	for offset: float in [-.42,-.051,.39]:
		_mass(g,shell,finish,front*Vector3(length*offset,0,-column_width*.50),
			Vector2(column_width,column_length),band)
		_part(g,front,"tower_bronze",Vector3(length*offset,soffit-.54,-column_width*.50),
			Vector3(column_length+.32,1.10,column_width+.33))
	_mass(g,shell,finish,at,size,Vector2(soffit,levels.y))
	var glass_type := SKYLINE.APARTMENTS if use==CONCOURSE else SKYLINE.MECHANICAL
	SKYLINE.build(g,front,length,Vector2(-34.7,sill-1.28),glass_type,seed)
	var arrival := Transform3D(Basis.IDENTITY,at+Vector3.BACK*length*.50)
	SKYLINE.build(g,arrival,depth,Vector2(-33.4,sill-1.32),glass_type,seed+7)
	var floor := Vector3(0,sill+.027,-middle_depth)
	_part(g,front,"gallery_tread",floor,Vector3(length-.20,.081,clear_depth+.052))
	var beam := Vector3(0,soffit-.51,-column_width*.55)
	_part(g,front,"signal_steel",beam,Vector3(length-.17,1.11,.92))
	for offset: float in [-.42,-.051,.39]:
		var stud := Vector3(length*offset,soffit-.46,-middle_depth)
		_part(g,front,"chase_steel",stud,Vector3(.58,.89,clear_depth+.25))
		for end: float in [-1.0,1.0]:
			var head := beam+Vector3.RIGHT*(offset*length+end*length*.097)
			var footing := beam+Vector3(length*offset,-minf(3.16,clear_depth*.39),0)
			g.rod("tower_bronze",front*footing,front*head,.43)
	# Open sides carry maintenance guards below the roof and preserve the sightline over them.
	var guard := floor+Vector3(0,.043,middle_depth-1.14)
	for run: Vector2 in [Vector2(-.351,-.119),Vector2(.015,.321)]:
		g.rail(front*(guard+Vector3.RIGHT*length*run.x),
			front*(guard+Vector3.RIGHT*length*run.y),maxi(2,roundi(length*(run.y-run.x)/2.0)))
	for end: float in [-1.0,1.0]:
		var edge := Vector3(length*.472*end,sill+.032,-column_width-.17)
		g.rail(front*edge,front*Vector3(edge.x,edge.y,-bay+.28),maxi(2,roundi(clear_depth/1.9)))
	var far_bay := Transform3D(front.basis,front*Vector3(0,0,-bay))
	SKYLINE.build(g,far_bay,length-.38,Vector2(sill+1.67,soffit-1.0),glass_type,seed+21)
	var lens := "service_lens" if use==CONCOURSE else "waymark"
	match use:
		CONCOURSE:
			_concourse(g,front,length,bay,sill)
		RELAY:
			_services(g,front,length,bay,Vector2(sill,soffit))
	_fixture(g,front,Vector3(length*.239,soffit-.32,-middle_depth),Vector3(-length*.229,sill+.2,-bay-.12),
		lens,use==CONCOURSE)

static func _plant_hall(g: SET, shell: Mesh, at: Vector3, size: Vector2, bank: float,
		levels: Vector2, finish: String, use: int, seed: int) -> void:
	var width := size.y
	var inset := size.x*.45
	var floor: float = [-23.8,-11.2,-20.2][use-COOLING]
	var roof: float = minf(levels.y-3.42,[24.1,19.8,26.5][use-COOLING])
	var rise := roof-floor
	var frame := Transform3D(Basis(Vector3.UP,-bank*PI*.50),
		at+Vector3(-bank*size.x*.50,floor,0))
	var tiers := Vector2(floor-.08,roof+.095)
	var back_depth := size.x-inset
	var abutment := width*.198
	# Three load paths carry the upper floors. The recessed corner is exposed on both street faces.
	_mass(g,shell,finish,at,size,Vector2(levels.x,floor))
	_mass(g,shell,"tower_slate",frame*Vector3(0,0,-inset-back_depth*.50),
		Vector2(back_depth,width),tiers)
	_mass(g,shell,finish,frame*Vector3(-bank*(width-abutment)*.50,0,-inset*.50),
		Vector2(inset,abutment),tiers)
	var upright := Vector3(bank*width*.384,0,-2.26)
	_mass(g,shell,finish,frame*upright,Vector2(3.14,2.84),tiers)
	_mass(g,shell,finish,at,size,Vector2(roof,levels.y))
	var approach := Transform3D(Basis.IDENTITY,at+Vector3.BACK*width*.50)
	SKYLINE.build(g,approach,size.x,Vector2(-37.8,floor-.94),SKYLINE.MECHANICAL,seed+23)
	SKYLINE.build(g,frame,width,Vector2(-38.4,floor-.94),SKYLINE.MECHANICAL,seed)

	var rig := Node3D.new()
	rig.name = ["RearCoolingPlant","RearDistributionHall","RearFreightHoist"][use-COOLING]
	rig.transform = frame
	g.root.add_child(rig)
	var parts := SET.new(rig,g.surfaces)
	var inner_width := width-abutment
	var center := bank*abutment*.50
	parts.box("gallery_tread",Vector3(center,.057,-inset*.50),Vector3(inner_width,.116,inset))
	parts.box("tower_bronze",Vector3(center,-.38,.052),Vector3(inner_width,.69,.41))
	parts.box("chase_steel",Vector3(center,rise-.64,-.48),Vector3(inner_width+.14,1.32,.93))
	parts.box("signal_steel",upright+Vector3(0,rise-.37,0),Vector3(3.51,.84,3.18))
	parts.rail(Vector3(-bank*(width*.50-abutment)+bank*.18,.114,-.44),
		Vector3(bank*(width*.50-.34),.114,-.44),ceili(inner_width/2.60))
	parts.rail(Vector3(bank*(width*.50-.34),.114,-.44),
		Vector3(bank*(width*.50-.34),.114,-inset+.12),ceili(inset/2.60))
	for y: float in [rise*.18,rise*.52,rise*.83]:
		parts.box("tower_bronze",upright+Vector3.UP*y,Vector3(3.37,.37,3.12))
		var joint := upright+Vector3(0,y,-1.56)
		parts.rod("chase_steel",joint,Vector3(joint.x,y-.61,-inset-.12),.49)
	match use:
		COOLING:
			_cooling_bank(parts,width,inset,rise,bank)
		DISTRIBUTION:
			_distribution_hall(parts,width,inset,rise,bank)
		HOIST:
			_freight_lift(parts,width,inset,rise,bank)
	var tint := ["98bad8","b1d6df","f1b77c"][use-COOLING] as String
	var lens := "service_lens" if use==HOIST else "waymark"
	var head := Vector3(bank*width*.26,rise-.83,-inset*.40)
	parts.box("signal_steel",head,Vector3(width*.39,.51,1.22))
	parts.box(lens,head+Vector3.DOWN*.292,Vector3(width*.33,.096,.83))
	var wash := LIGHTING._wash(rig,"PlantHallLight",head+Vector3.DOWN*.369,
		Vector3(bank*width*.09,rise*.37,-inset*.76),Color(tint),44.0,42.0,41.0,.89)
	wash.distance_fade_enabled = true
	wash.distance_fade_begin = 178.0
	wash.distance_fade_length = 62.0
	parts.flush()
	if rig.has_node("ServicePipes"):
		(rig.get_node("ServicePipes") as PIPES).bake()

static func _cooling_bank(g: SET, width: float, inset: float, rise: float, bank: float) -> void:
	var grid := PIPES.for_section(g.root) as PIPES
	for index in 3:
		var x := bank*width*(-.13+float(index)*.192)
		var z := -inset*(.39+float(index%2)*.27)
		var height := rise*(.85-float(index)*.113)
		var bore := [1.48,2.10,1.72][index] as float
		var path := PackedVector3Array([Vector3(x,-.19,z),Vector3(x,height,z),
			Vector3(x,height,-inset-.39)])
		grid.add_pipe(path,Transform3D.IDENTITY,g.surfaces.chase_steel if index==1 else g.surfaces.tower_bronze,bore)
		g.box("tower_limestone",Vector3(x,.23,z),Vector3(bore+.72,.45,bore+.69))
		for ratio: float in [.18,.47,.75]:
			var collar := Vector3(x,height*ratio,z)
			g.rod("plant_sill",collar-Vector3.UP*.19,collar+Vector3.UP*.19,bore+.34)
			g.box("signal_steel",Vector3(x,collar.y,(z-inset)*.50),Vector3(.43,.33,inset+z+.19))
	for lift: float in [.21,.39]:
		var grille := Vector3(bank*width*.278,rise*lift,-inset+.43)
		g.box("chase_steel",grille,Vector3(4.61,4.50,1.20))
		g.rod("plant_sill",grille+Vector3.BACK*.38,grille+Vector3.BACK*.79,3.89)
		g.rod("black",grille+Vector3.BACK*.79,grille+Vector3.BACK*.86,3.51)
		for vane in 5:
			var row := grille+Vector3(0,(float(vane)-2.0)*.53,.94)
			g.piece(g.box_mesh,"signal_steel",row,Vector3(3.13,.12,.27),Basis(Vector3.RIGHT,-.25))
		g.box("waymark",grille+Vector3(.71,-1.98,.68),Vector3(.65,.14,.14))

static func _distribution_hall(g: SET, width: float, inset: float, rise: float, bank: float) -> void:
	var face := Vector3(bank*width*.077,0,-inset+.94)
	var span := width*.62
	for level: float in [.29,.67]:
		var y := rise*level
		var berth := face+Vector3.UP*y
		g.box("gallery_tread",berth+Vector3.BACK*.74,Vector3(span,.48,3.45))
		g.box("plant_sill",berth+Vector3(0,-.32,2.48),Vector3(span,.29,.43))
		g.rail(berth+Vector3(-span*.50,.25,2.38),berth+Vector3(span*.50,.25,2.38),5)
		for ratio: float in [-.37,.34]:
			var heel := berth+Vector3(span*ratio,-2.71,-1.08)
			g.rod("chase_steel",heel,heel+Vector3(0,2.43,3.24),.60)
		g.box("signal_steel",berth+Vector3(0,.68,-.30),Vector3(span*.87,2.89,1.26))
		for offset: float in [-.274,-.056,.242]:
			var conduit := berth+Vector3(span*offset,.56,1.61)
			g.rod("plant_oxide",conduit-Vector3.UP*2.55,conduit+Vector3.UP*2.08,1.19)
			g.box("tower_bronze",conduit,Vector3(1.59,.80,1.64))
			g.box("waymark",conduit+Vector3(.14,.17,.864),Vector3(.37,.15,.078))
		g.box("service_lens",berth+Vector3(-span*.19,2.22,.62),Vector3(span*.43,.15,.19))

static func _freight_lift(g: SET, width: float, inset: float, rise: float, bank: float) -> void:
	var shaft := Vector3(bank*width*.217,0,-inset*.64)
	var rail_span := minf(width*.23,5.31)
	var stop := rise*.417
	var platform := shaft+Vector3.UP*stop
	g.box("tower_limestone",shaft+Vector3.UP*.24,Vector3(rail_span+1.58,.48,4.63))
	g.box("signal_steel",platform,Vector3(rail_span+.84,.74,4.05))
	g.box("gallery_tread",platform+Vector3.UP*.414,Vector3(rail_span+.58,.112,3.78))
	g.rail(platform+Vector3(-rail_span*.50,.47,1.85),platform+Vector3(rail_span*.50,.47,1.85),3)
	g.box("plant_oxide",platform+Vector3(-rail_span*.15,1.37,-.19),Vector3(rail_span*.60,1.75,1.99))
	for flank: float in [-1.0,1.0]:
		var rail := shaft+Vector3(flank*rail_span*.50,0,-.47)
		g.box("chase_steel",rail+Vector3.UP*rise*.50,Vector3(.53,rise,.66))
		g.rod("tower_bronze",rail+Vector3(0,stop+.44,-.41),rail+Vector3(0,rise-.19,-.41),.17)
		for tie: float in [.13,.58,.76,.92]:
			var brace := rail+Vector3.UP*(tie*rise)
			g.rod("plant_sill",brace,Vector3(brace.x,brace.y-.23,-inset-.12),.39)
		g.box("service_lens",rail+Vector3(0,stop+.14,.38),Vector3(.26,.63,.13))
	var head := shaft+Vector3.UP*(rise-.81)
	g.box("signal_steel",head,Vector3(rail_span+1.04,1.66,2.57))
	g.box("tower_bronze",head+Vector3(0,-.75,1.27),Vector3(rail_span+.66,.43,.66))
	g.box("service_lens",head+Vector3(0,-.79,1.63),Vector3(rail_span*.55,.17,.081))

static func _concourse(g: SET, front: Transform3D, length: float, bay: float, floor: float) -> void:
	for i in 3:
		var stop := Vector3(length*(-.265+float(i)*.275),floor+1.24,-bay+1.05)
		_part(g,front,"tower_bronze",stop,Vector3(length*.141,2.49,1.10))
		_part(g,front,"tin_gray",stop+Vector3(0,-.073,.562),Vector3(length*.116,2.19,.128))
		_part(g,front,"service_lens",stop+Vector3(0,1.16,.667),Vector3(length*.105,.13,.29))
		_part(g,front,"plant_sill",stop+Vector3(length*.074,-.49,.62),Vector3(.36,1.54,.32))

static func _services(g: SET, front: Transform3D, length: float, bay: float,
		levels: Vector2) -> void:
	var grid := PIPES.for_section(g.root) as PIPES
	for line in 2:
		var x := length*(-.368+.186*float(line))
		var y := lerpf(levels.x,levels.y,.686+.084*float(line))
		var diameter := .74+.17*float(line)
		var pipe := PackedVector3Array([
			Vector3(x,levels.x-.22,-bay+1.97),Vector3(x,y-1.42,-bay+1.97),
			Vector3(x+.47,y,-bay+1.97),Vector3(x+2.16,y+.20,-bay+1.55),
			Vector3(x+2.31,y+.20,-bay-.50),
		])
		grid.add_pipe(pipe,front,g.surfaces.plant_oxide if line%2==0 else g.surfaces.signal_steel,diameter)
		for ratio: float in [.22,.59]:
			var pin := pipe[0].lerp(pipe[1],ratio)
			_part(g,front,"chase_steel",pin-Vector3.BACK*.98,Vector3(diameter+.11,.39,2.04))
			g.rod("tower_bronze",front*(pin-Vector3.UP*.16),front*(pin+Vector3.UP*.16),diameter+.27)
	var cabinet := Vector3(length*.247,levels.x+2.14,-bay+1.17)
	_part(g,front,"signal_steel",cabinet,Vector3(length*.183,4.32,2.07))
	for i in 4:
		var vent := cabinet+Vector3(length*(-.072+.046*float(i)),.13,1.07)
		_part(g,front,"tower_bronze",vent,Vector3(.21,3.29,.161))
		_part(g,front,"waymark",vent+Vector3(0,1.47,.095),Vector3(.12,.093,.051))

static func _fixture(g: SET, frame: Transform3D, source: Vector3, target: Vector3,
		lens: String,warm: bool) -> void:
	_part(g,frame,"chase_steel",source+Vector3.UP*.18,Vector3(1.67,.53,.91))
	_part(g,frame,lens,source-Vector3.UP*.12,Vector3(1.33,.092,.63))
	var lamp := LIGHTING._wash(g.root,"RearGalleryLight",frame*(source-Vector3.UP*.23),frame*target,
		Color("dfb690") if warm else Color("a8c9eb"),23.1,31.5,36.0,.90)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 154.0
	lamp.distance_fade_length = 46.0

static func _mass(g: SET, mesh: Mesh, finish: String, at: Vector3, size: Vector2, heights: Vector2) -> void:
	var center := Vector3(at.x,(heights.x+heights.y)*.50,at.z)
	g.piece(mesh,finish,center,Vector3(size.x,heights.y-heights.x,size.y))

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
