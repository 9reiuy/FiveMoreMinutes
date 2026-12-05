extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")

enum { INTAKE, SWITCHGEAR, SERVICE_LOGGIA }

const REVEAL_DEPTH := 2.39
const OPENING_LEVELS := [Vector2(1.28,8.72),Vector2(2.08,9.84),Vector2(1.65,10.64)]
const LIGHT_TINT := [Color("aebfce"),Color("e9b384"),Color("f2c799")]

static func build(g: SET, shell: Mesh, front: Transform3D, footprint: Vector2,
		levels: Vector2, seed: int) -> void:
	var use := posmod(seed,OPENING_LEVELS.size())
	var opening: Vector2 = OPENING_LEVELS[use]+Vector2.ONE*levels.x
	var half := footprint.x*.5
	var near := signf(front.basis.x.z)
	var wall := "tower_limestone"
	var center := (opening.x+opening.y)*.50
	var lintel := opening.y-opening.x
	# The rear web carries both slabs. Its end is recessed behind the corner gallery.
	for band: Vector2 in [Vector2(levels.x,opening.x),Vector2(opening.y,levels.y)]:
		var at := Vector3(0,(band.x+band.y)*.50,-footprint.y*.50)
		g.piece(shell,wall,front*at,Vector3(footprint.x,band.y-band.x,footprint.y),front.basis)
	var return_depth := footprint.y-.57
	var lip := minf(1.08,footprint.x*.185)
	_part(g,front,wall,Vector3(0,center,-footprint.y+.285),Vector3(footprint.x,lintel,.57))
	_part(g,front,wall,Vector3(-near*lip*.50,center,-(return_depth+REVEAL_DEPTH)*.50),
		Vector3(footprint.x-lip,lintel,return_depth-REVEAL_DEPTH))
	var access := front.translated_local(Vector3(near*(half-lip),opening.x,-(return_depth+REVEAL_DEPTH)*.50))
	access.basis *= Basis(Vector3.UP,near*PI*.50)
	_access_panel(g,access,lintel,use)
	var pier := footprint.x*(.26 if use==INTAKE else .21)
	_part(g,front,wall,Vector3(-near*(half-pier*.50),center,-REVEAL_DEPTH*.50),
		Vector3(pier,lintel,REVEAL_DEPTH))
	var room_width := footprint.x-pier
	var bay := front.translated_local(Vector3(near*pier*.50,opening.x,0))
	_part(g,bay,"gallery_tread",Vector3(0,.051,-REVEAL_DEPTH*.50),
		Vector3(room_width-.04,.10,REVEAL_DEPTH-.11))
	_part(g,bay,"chase_steel",Vector3(0,lintel-.18,-.31),
		Vector3(room_width-.028,.35,.49))
	var curb := room_width*.50-.093
	g.rail(bay*Vector3(-curb,.106,-.22),bay*Vector3(curb,.106,-.22),maxi(2,ceili(room_width/2.2)))
	var end := curb*near
	_guard_return(g,bay,Vector3(end,.106,-.22),Vector3(end,.106,-REVEAL_DEPTH+.24))
	var brace := Vector3(end-near*.23,lintel*.50,-.58)
	_part(g,bay,"tower_bronze",brace,Vector3(.34,lintel+.022,.43))
	for y: float in [.28,lintel-.29]:
		_part(g,bay,"plant_sill",Vector3(brace.x,y,brace.z),Vector3(.56,.23,.58))
	match use:
		INTAKE:
			_intake(g,bay,room_width,lintel,near)
		SWITCHGEAR:
			_switchgear(g,bay,room_width,lintel,near)
		SERVICE_LOGGIA:
			_loggia(g,bay,room_width,lintel,near)
	var fixture := Vector3(near*room_width*.23,lintel-.49,-.64)
	_part(g,bay,"signal_steel",fixture+Vector3.UP*.16,Vector3(1.29,.34,.51))
	_part(g,bay,"waymark" if use==INTAKE else "service_lens",fixture,Vector3(1.07,.074,.37))
	var target := Vector3(-near*room_width*.27,lintel*.31,-REVEAL_DEPTH+.28)
	var lamp := LIGHTING._wash(g.root,"VentilationEndLight",bay*(fixture-Vector3.UP*.10),
		bay*target,LIGHT_TINT[use],19.8,11.4,49.0,.21)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 119.0
	lamp.distance_fade_length = 39.0

static func _guard_return(g: SET, bay: Transform3D, corner: Vector3, foot: Vector3) -> void:
	# The corner post belongs to the front guardrail.
	var paint := "painted_rail" if g.surfaces.has("painted_rail") else "iron"
	for rail: Array in [[paint,1.04,.085],["iron",.55,.045],["tar",.15,.10]]:
		var offset := Vector3.UP*float(rail[1])
		g.rod(rail[0],bay*(corner+offset),bay*(foot+offset),rail[2])
	_part(g,bay,"tar",foot+Vector3.UP*.05,Vector3(.23,.10,.23))
	g.rod(paint,bay*foot,bay*(foot+Vector3.UP*1.04),.085)

static func _access_panel(g: SET, face: Transform3D, height: float, use: int) -> void:
	var width := 1.33
	var panel := Vector3(0,height*.54,.148)
	_part(g,face,"tower_bronze",panel,Vector3(width+.12,height*.91,.34))
	if use!=INTAKE:
		_window(g,face,panel+Vector3(0,height*.17,.21),Vector2(width-.20,height*.29),
			"passage_glass_ice" if use==SWITCHGEAR else "passage_glass_amber")
	var louver := Vector3(0,height*.32,.343)
	var grille := height*(.43 if use==INTAKE else .28)
	_part(g,face,"signal_steel",louver,Vector3(width-.12,grille+.19,.19))
	_part(g,face,"black",louver+Vector3.BACK*.12,Vector3(width-.24,grille,.063))
	for row in 6:
		var y := (float(row)-2.50)*grille*.162
		_part(g,face,"plant_sill",louver+Vector3(0,y,.203),Vector3(width-.23,.127,.21),
			Basis(Vector3.RIGHT,-.28))
	_part(g,face,"tower_bronze",Vector3(0,.30,.39),Vector3(width+.20,.31,.82))

static func _intake(g: SET, bay: Transform3D, width: float, height: float, near: float) -> void:
	var shaft := Vector3(-near*width*.13,height*.46,-1.63)
	var casing := Vector3(width*.65,height*.85,1.04)
	_part(g,bay,"signal_steel",shaft,casing)
	_part(g,bay,"black",shaft+Vector3.BACK*.54,Vector3(casing.x-.24,casing.y-.37,.082))
	for slat in 10:
		var y := (float(slat)-4.50)*casing.y*.089
		_part(g,bay,"plant_sill",shaft+Vector3(0,y,.637),Vector3(casing.x-.28,.20,.31),
			Basis(Vector3.RIGHT,-.32))
	_part(g,bay,"chase_steel",shaft+Vector3(0,casing.y*.5-.08,.26),
		Vector3(casing.x+.14,.24,.78))
	var x := near*width*.30
	var pipe := PackedVector3Array([Vector3(x,.01,-1.52),Vector3(x,height*.72,-1.52),
		Vector3(x,height*.72,-REVEAL_DEPTH-.14)])
	PIPES.for_section(g.root).add_pipe(pipe,bay,g.surfaces.plant_oxide,.51)
	for y: float in [height*.31,height*.61]:
		_part(g,bay,"signal_steel",Vector3(x,y,-1.98),Vector3(.62,.158,.85))
		g.rod("tower_bronze",bay*Vector3(x,y-.12,-1.52),bay*Vector3(x,y+.12,-1.52),.64)
	_part(g,bay,"plant_sill",Vector3(x,height*.72,-REVEAL_DEPTH+.045),Vector3(.77,.77,.16))

static func _switchgear(g: SET, bay: Transform3D, width: float, height: float, near: float) -> void:
	var housing := Vector3(-near*width*.18,1.38,-1.59)
	var size := Vector3(width*.58,2.65,1.17)
	_part(g,bay,"plant_enamel",housing,size)
	_part(g,bay,"tower_bronze",housing+Vector3(0,-1.28,.051),Vector3(size.x+.20,.18,1.34))
	for side: float in [-1.0,1.0]:
		var door := housing+Vector3(side*size.x*.25,.084,.637)
		_part(g,bay,"signal_steel",door,Vector3(size.x*.47,size.y*.91,.11))
		_part(g,bay,"plant_sill",door+Vector3(side*size.x*.15,-.12,.084),Vector3(.092,.45,.094))
		_part(g,bay,"waymark",door+Vector3(-side*size.x*.12,.66,.081),Vector3(.22,.093,.067))
		for slot in 5:
			_part(g,bay,"plant_sill",door+Vector3(0,-.69+float(slot)*.087,.069),
				Vector3(size.x*.29,.027,.098))
	var room := Vector3(near*width*.07,height*.64,-REVEAL_DEPTH+.23)
	_window(g,bay,room,Vector2(width*.80,2.47),"passage_glass_ice")
	_part(g,bay,"chase_steel",Vector3(room.x,room.y-1.44,-1.91),Vector3(width*.84,.25,.86))
	var drain := Vector3(near*width*.302,3.11,-1.20)
	_part(g,bay,"plant_oxide",drain-Vector3.UP*1.49,Vector3(.73,2.98,.48))
	g.rod("tower_bronze",bay*drain,bay*(drain+Vector3(0,.92,-1.40)),.226)

static func _loggia(g: SET, bay: Transform3D, width: float, height: float, near: float) -> void:
	var mezzanine := 3.28
	_part(g,bay,"chase_steel",Vector3(0,mezzanine-.16,-1.47),Vector3(width-.11,.37,1.82))
	_part(g,bay,"gallery_tread",Vector3(0,mezzanine+.039,-1.46),Vector3(width-.19,.084,1.75))
	g.rail(bay*Vector3(-width*.5+.15,mezzanine+.086,-.61),
		bay*Vector3(width*.5-.15,mezzanine+.086,-.61),maxi(2,ceili(width/2.03)))
	for x: float in [-width*.30,width*.30]:
		g.rod("tower_bronze",bay*Vector3(x,mezzanine-1.19,-2.43),
			bay*Vector3(x,mezzanine-.25,-.76),.195)
	var window := Vector3(-near*width*.14,mezzanine+1.63,-REVEAL_DEPTH+.18)
	_window(g,bay,window,Vector2(width*.63,2.81),"passage_glass_amber")
	var door := Vector3(near*width*.34,mezzanine+1.52,-REVEAL_DEPTH+.20)
	_part(g,bay,"plant_oxide",door,Vector3(width*.23,2.95,.41))
	_part(g,bay,"service_lens",door+Vector3(0,1.40,.22),Vector3(width*.16,.088,.10))
	var elbow := Vector3(near*width*.20,height*.79,-1.43)
	PIPES.for_section(g.root).add_pipe(PackedVector3Array([Vector3(elbow.x,mezzanine-.08,elbow.z),
		elbow,Vector3(elbow.x,elbow.y,-REVEAL_DEPTH-.10)]),bay,g.surfaces.tower_bronze,.38)
	_part(g,bay,"chase_steel",Vector3(elbow.x,elbow.y,-REVEAL_DEPTH+.02),Vector3(.56,.58,.15))
	_part(g,bay,"plant_oxide",Vector3(-near*width*.21,1.32,-1.81),Vector3(width*.48,2.46,.72))
	for y: float in [.66,1.02,1.38,1.74,2.10]:
		_part(g,bay,"tower_bronze",Vector3(-near*width*.21,y,-1.415),Vector3(width*.42,.16,.15))

static func _window(g: SET, bay: Transform3D, at: Vector3, size: Vector2, finish: String) -> void:
	_part(g,bay,"tower_bronze",at-Vector3.BACK*.035,Vector3(size.x+.21,size.y+.18,.17))
	g.piece(g.pane_mesh,finish,bay*(at+Vector3.BACK*.055),Vector3(size.x,size.y,1),bay.basis)
	for division: float in [-.20,.19]:
		_part(g,bay,"plant_sill",at+Vector3(size.x*division,0,.083),Vector3(.105,size.y,.086))
	_part(g,bay,"plant_sill",at+Vector3(0,-size.y*.36,.094),Vector3(size.x+.16,.142,.16))

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3,
		tilt := Basis.IDENTITY) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis*tilt)
