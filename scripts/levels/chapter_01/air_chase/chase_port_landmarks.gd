extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const TOWERS := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const DISTRICT := preload("res://scripts/levels/chapter_01/air_chase/chase_district_study.gd")
const FOUNDATIONS := preload("res://scripts/levels/chapter_01/air_chase/chase_market_foundation.gd")
const FRONTAGES := preload("res://scripts/levels/chapter_01/air_chase/chase_frontages.gd")
const FORMS := preload("res://scripts/levels/chapter_01/air_chase/chase_overhead_equipment.gd")

const CABINET := DISTRICT.Cabinet
# Cabinet format, main campaign, alternate, companion format, companion campaign, and yaw.
const GALLERIES := {
	0: [CABINET.WIDE,5,10,CABINET.CLASSIC,1,22.0],
	2: [CABINET.WIDE,4,1,CABINET.POSTER,6,27.0],
	5: [CABINET.WIDE,2,0,CABINET.WIDE,10,23.0],
	8: [CABINET.WIDE,5,0,CABINET.NARROW,9,21.0],
	9: [CABINET.WIDE,10,11,CABINET.WIDE,8,26.0],
	13: [CABINET.CLASSIC,2,5,CABINET.CLASSIC,10,24.0],
}
# Programme banks directly below the main promenade, alternating across the shipping channel.
const PROMENADE_GALLERIES := {
	0: [CABINET.WIDE,4,0,CABINET.PORTRAIT,6,16.0],
	3: [CABINET.CLASSIC,3,5,CABINET.POSTER,7,19.0],
	4: [CABINET.WIDE,10,11,CABINET.PORTRAIT,7,15.0],
	7: [CABINET.CLASSIC,1,4,CABINET.PORTRAIT,7,19.0],
	8: [CABINET.WIDE,10,3,CABINET.POSTER,13,17.0],
	11: [CABINET.WIDE,5,1,CABINET.PORTRAIT,12,16.0],
	13: [CABINET.CLASSIC,3,11,CABINET.POSTER,13,19.0],
}
# Address inside the widened well, bank, overall height, number of return ducts.
const EXCHANGERS := {
	0: Vector4(42.4,1,20.7,3),
	2: Vector4(16.1,-1,24.6,2),
	5: Vector4(14.4,1,21.9,3),
	8: Vector4(41.0,-1,19.4,2),
	12: Vector4(54.3,-1,25.3,3),
}
const EXCHANGER_TOP := -31.0
const DUCT_BRACE_LEVELS := [.24,.51,.78]
enum Head { INTAKE, VALVES, DISTRIBUTION }
const EXCHANGER_HEADS := {0:Head.INTAKE,2:Head.VALVES,5:Head.DISTRIBUTION,
	8:Head.VALVES,12:Head.INTAKE}

static func gallery(g: SET, lot: TOWERS.Parcel, projection: float, top: float, bottom: float,
		plan: Array, name: String, wing_first := false) -> DISTRICT.BillboardProgram:
	lot.has_screen_gallery = true
	var width := lot.frontage()*.75
	var height := top-bottom-.52
	var size := DISTRICT.cabinet_size(plan[0],width*.66,height)
	var second := DISTRICT.cabinet_size(plan[3],width*.29,height-.23)
	var angle: float = plan[5]
	var yaw := lot.bank*deg_to_rad(angle)
	var join := .69
	var span := size.x+second.x+join
	var wall := lot.frontage_frame(top,lot.along())
	var order := -lot.bank if wing_first else lot.bank
	var main := wall.translated_local(Vector3(order*(second.x+join)*.5,-size.y*.5-.21,0))
	var wing := wall.translated_local(Vector3(-order*(size.x+join)*.5,-second.y*.5-.36,0))
	var clearance := projection+.24
	var cabinet := main.translated_local(Vector3(0,0,clearance+size.x*.5*sin(absf(yaw))))
	cabinet.basis = wall.basis.rotated(Vector3.UP,yaw)
	var program := DISTRICT.illuminated_display(g,main,size,plan[1],clearance,yaw,plan[2],.82)
	program.surface.resource_name = name
	var wing_yaw := lot.bank*deg_to_rad(clampf(angle+7.0,23.0,31.0))
	var companion := wing.translated_local(Vector3(0,0,clearance+second.x*.5*sin(absf(wing_yaw))))
	companion.basis = wall.basis.rotated(Vector3.UP,wing_yaw)
	_part(g,companion,"tower_slate",Vector3(0,0,.23),Vector3(second.x+.32,second.y+.25,.51))
	_part(g,companion,"plant_sill",Vector3(0,0,.51),Vector3(second.x+.14,second.y+.12,.092))
	g.piece(g.pane_mesh,DISTRICT.display_finish(g,plan[4],second,companion.origin.y),companion*Vector3(0,0,.565),
		Vector3(second.x,second.y,1.0),companion.basis)
	_gallery_brackets(g,main,cabinet,size,yaw)
	_gallery_brackets(g,wing,companion,second,wing_yaw)
	# The podium fascia reads as a single gallery from the arriving lane.
	_part(g,wall,"chase_steel",Vector3(0,.26,projection+.12),Vector3(span+.86,.48,.81))
	_part(g,wall,"tower_bronze",Vector3(0,.461,projection+.36),Vector3(span+.92,.159,.62))
	# The continuous service feed is clamped to the fascia at the panel divide.
	var divide := order*(second.x-size.x)*.50
	var feed := wall*Vector3(divide,-.18,projection+.47)
	g.rod("plant_oxide",wall*Vector3(-span*.49,-.18,projection+.47),
		wall*Vector3(span*.49,-.18,projection+.47),.103)
	_part(g,wall,"signal_steel",Vector3(divide,-.22,projection+.42),Vector3(.60,.62,.71))
	g.rod("plant_sill",feed,companion*Vector3(order*second.x*.26,second.y*.50+.07,.19),.112)
	for band: float in [-.43,-.12,.16,.42]:
		var post := Vector3(span*band,-.22,projection+.25)
		_part(g,wall,"signal_steel",post,Vector3(.57,1.27,1.03))
		_part(g,wall,"waymark",post+Vector3(-.045,.12,.56),Vector3(.32,.072,.093))
	return program

static func _gallery_brackets(g: SET, wall: Transform3D, cabinet: Transform3D, size: Vector2,
		yaw: float) -> void:
	for side: float in [-1.0,1.0]:
		var x := size.x*side*.389
		var foot := wall*Vector3(x*cos(yaw),-size.y*.50+.18,-.52)
		var mount := cabinet*Vector3(x,-size.y*.50-.21,.224)
		_beam(g,"tower_slate",foot,mount,.70,.47)
		_beam(g,"chase_steel",foot-Vector3.UP*minf(1.65,size.y*.32),mount,.37,.32)
		_part(g,cabinet,"plant_sill",Vector3(x,-size.y*.50-.159,.19),Vector3(1.02,.22,1.18))
		var cable := cabinet*Vector3(x,-size.y*.36,-.007)
		var port := wall*Vector3(x*cos(yaw),-size.y*.32,-.16)
		g.rod("signal_steel",cable,port,.149)
	_part(g,cabinet,"signal_steel",Vector3(0,size.y*.5+.25,.31),Vector3(size.x+.49,.21,1.02))
	_part(g,cabinet,"tower_bronze",Vector3(0,-size.y*.5-.40,.18),Vector3(size.x+.35,.25,.69))

static func build_exchanger(g: SET, sector: int) -> void:
	if not EXCHANGERS.has(sector):
		return
	var plan: Vector4 = EXCHANGERS[sector]
	var address := sector*ROUTE.SECTOR_LENGTH+plan.x
	var bank := plan.y
	var height := plan.z
	var axles := int(plan.w)
	var width := 4.25 if axles==2 else 5.55
	var wall := FOUNDATIONS.wall_frame(address,EXCHANGER_TOP,bank)
	var frame := wall.translated_local(Vector3(0,0,2.52))
	# The return ducts meet a cast plenum at each end, with four sockets into the retaining wall.
	var upper := Vector3(0,-1.06,.21)
	var lower := Vector3(0,-height+.83,.41)
	_part(g,frame,"chase_steel",upper,Vector3(width+1.0,2.47,1.98))
	_part(g,frame,"tower_limestone",lower,Vector3(width+.86,2.0,2.41))
	_part(g,frame,"roof_flashing",upper+Vector3.UP*1.31,Vector3(width+1.23,.334,2.21))
	_part(g,frame,"plant_sill",lower+Vector3.UP*1.06,Vector3(width+1.01,.318,2.59))
	for end: float in [-1.0,1.0]:
		var x := end*width*.469
		for y: float in [upper.y,lower.y]:
			var pin := frame*Vector3(x,y,.33)
			var socket := FOUNDATIONS.wall_frame(-pin.z,pin.y,bank)
			var anchor := socket*Vector3(0,0,-.40)
			_beam(g,"tower_slate",anchor,pin,1.02,.89)
		_part(g,frame,"signal_steel",Vector3(x,-height*.5,-.115),Vector3(.272,height-2.0,.338))
	for fraction: float in DUCT_BRACE_LEVELS:
		var tie_y := lerpf(upper.y-2.12,-height+2.66,fraction)
		_part(g,frame,"signal_steel",Vector3(0,tie_y,-.115),Vector3(width,.24,.34))
	for duct in axles:
		var x := (float(duct)-float(axles-1)*.5)*width*.28
		var reach := 1.02+float(duct%2)*.65
		var offset := (float(duct)-float(axles-1)*.5)*.30
		var start := Vector3(x,upper.y-.43,.91)
		var first := Vector3(x,upper.y-2.12-offset,reach)
		var end := Vector3(x,-height+2.66-offset,reach)
		var socket := Vector3(x,lower.y+.21,1.02)
		var diameter := 1.02 if axles==2 else .817+float(duct%2)*.21
		var route := PackedVector3Array([start,first,end,socket])
		FRONTAGES._bent_pipe(g,frame,route,"chase_steel" if duct==1 else "signal_steel",diameter)
		for fraction: float in DUCT_BRACE_LEVELS:
			var ring := Vector3(x,lerpf(first.y,end.y,fraction),reach)
			g.rod("tower_bronze",frame*(ring+Vector3.DOWN*.118),frame*(ring+Vector3.UP*.118),diameter+.254)
			var tie := Vector3(x,ring.y+offset,-.115)
			g.rod("plant_sill",frame*ring,frame*tie,.27)
	_exchanger_head(g,frame,width,sector,axles)
	_deep_returns(g,frame,plan,width,lower)
	# Hide the light source behind the lower lip and throw it past the ducts into the open shaft.
	var lip := upper+Vector3(0,-1.08,1.04)
	_part(g,frame,"signal_steel",lip,Vector3(width*.71,.42,.75))
	var lens := frame*(lip+Vector3(0,-.24,.14))
	_part(g,frame,"waymark",lip+Vector3(0,-.202,.14),Vector3(width*.63,.083,.29))
	var aim := lens+Vector3(-bank*13.4,-17.4,-7.2 if bank<0.0 else 5.4)
	var beam := LIGHTING._wash(g.root,"ExchangerShaftLight",lens,aim,Color("88b5e1"),50.5,39.2,41.0,2.37)
	beam.distance_fade_enabled = true
	beam.distance_fade_begin = 161.0
	beam.distance_fade_length = 42.0
	var mist := LIGHTING._fog(g.root,"ExchangerLitAir",lens.lerp(aim,.48),Vector3(15.4,23.0,26.9),
		.027,Color("becfdf"),Color.BLACK,Vector3(.53,.45,.51),.081)
	(mist.material as ShaderMaterial).set_shader_parameter(&"world_repeat_z",ROUTE.LOOP_LENGTH)

static func _exchanger_head(g: SET, frame: Transform3D, width: float, sector: int, axles: int) -> void:
	var head := Node3D.new()
	head.name = "ExchangerHead"
	head.transform = frame
	g.root.add_child(head)
	var parts := SET.new(head,g.surfaces)
	var kind: Head = EXCHANGER_HEADS[sector]
	var spurs := PackedFloat32Array()
	for end: float in [-1.0,1.0]:
		var x := end*width*.457
		parts.box("chase_steel",Vector3(x,1.60,.16),Vector3(.58,3.33,1.60))
		parts.box("tower_bronze",Vector3(x,.28,.16),Vector3(.84,.68,1.82))
		parts.box("plant_sill",Vector3(x,2.93,.18),Vector3(.67,.44,1.72))
	# The two jambs land on the cast inlet plenum below the coping.
	parts.box("signal_steel",Vector3(0,3.15,.26),Vector3(width+.60,.46,1.94))
	for duct in axles:
		var x := (float(duct)-float(axles-1)*.5)*width*.28
		spurs.append(x)
		parts.rod("tower_bronze",Vector3(x,-.12,.29),Vector3(x,3.40,.29),.66+.16*float(duct%2))
		parts.rod("plant_sill",Vector3(x,1.26,.29),Vector3(x,1.58,.29),.92+.14*float(duct%2))
		parts.rod("plant_sill",Vector3(x,2.82,.29),Vector3(x,3.10,.29),.93+.14*float(duct%2))
	match kind:
		Head.INTAKE:
			_intake_head(parts,width,sector==12)
		Head.VALVES:
			_valve_head(parts,width,spurs,sector==8)
		Head.DISTRIBUTION:
			_distribution_head(parts,width)
	_head_service_light(parts,width,kind)
	parts.flush()

static func _intake_head(g: SET, width: float, twin: bool) -> void:
	var mesh := SET.BUILDER.MeshBuilder.new()
	var hood := PackedVector2Array([Vector2(-width*.50,-1.18),Vector2(-width*.50,.30),
		Vector2(-width*.35,1.17),Vector2(width*.43,1.17),Vector2(width*.53,.67),Vector2(width*.49,-1.18)])
	FORMS._housing(mesh,g.surfaces.roof_zinc,hood,1.02,Vector3(0,4.55,.26))
	FORMS._mount_mesh(g,Transform3D.IDENTITY,mesh,&"IntakeHood")
	var inset := Vector3(.12,4.55,1.28)
	g.box("plant_sill",inset,Vector3(width*.86,1.82,.196))
	g.box("black",inset+Vector3.BACK*.112,Vector3(width*.79,1.62,.09))
	for row in 6:
		var slat := inset+Vector3(-.047,.65-float(row)*.254,.25)
		var length := width*.766
		if twin:
			for x: float in [-.245,.245]:
				g.box("signal_steel",slat+Vector3.RIGHT*(x*length),Vector3(length*.461,.103,.35),.012*x)
		else:
			g.box("signal_steel",slat,Vector3(length,.113,.37))
	g.box("tower_bronze",inset+Vector3(-.17,-.973,.177),Vector3(width*.90,.23,.435))
	g.box("chase_steel",Vector3(width*.49,4.55,.55),Vector3(.145,1.82,1.36))
	for z: float in [-.18,.70]:
		var end := Vector3(width*.517,4.33,z)
		g.box("plant_sill",end,Vector3(.192,.72,.35))
		g.box("service_lens",end+Vector3.RIGHT*.116,Vector3(.054,.51,.22))

static func _valve_head(g: SET, width: float, spurs: PackedFloat32Array, reverse: bool) -> void:
	var direction := -1.0 if reverse else 1.0
	var gauge_y := 5.88
	g.rod("signal_steel",Vector3(-width*.49,gauge_y,.28),Vector3(width*.49,gauge_y,.28),.65)
	for end: float in [-1.0,1.0]:
		g.box("chase_steel",Vector3(end*width*.458,4.75,.22),Vector3(.428,2.84,1.92))
		g.box("roof_flashing",Vector3(end*width*.458,6.02,.22),Vector3(.65,.28,1.72))
	for duct in spurs.size():
		var x := spurs[duct]
		var riser := Vector3(x,3.37,.28)
		var height := 2.02+direction*.41*(float(duct)-.50)
		var diameter := 1.13+float(duct)*.28
		g.rod("tower_bronze",riser,riser+Vector3.UP*height,diameter)
		for joint: float in [.22,.76]:
			var clamp_at := riser+Vector3.UP*(height*joint)
			g.rod("plant_sill",clamp_at-Vector3.UP*.14,clamp_at+Vector3.UP*.14,diameter+.315)
		var valve := riser+Vector3.UP*height
		g.rod("signal_steel",valve,valve+Vector3.UP*(gauge_y-valve.y+.10),diameter*.57)
		g.rod("signal_steel",valve-Vector3.BACK*.18,valve+Vector3.BACK*.88,diameter*.61)
		g.rod("plant_sill",valve+Vector3.BACK*.85,valve+Vector3.BACK*1.04,diameter*.80)
		g.rod("service_lens",valve+Vector3.BACK*1.044,valve+Vector3.BACK*1.078,diameter*.355)
		g.box("waymark",Vector3(x,3.67,1.13),Vector3(.57,.08,.11))

static func _distribution_head(g: SET, width: float) -> void:
	var mesh := SET.BUILDER.MeshBuilder.new()
	var top := PackedVector2Array([Vector2(-width*.52,-.93),Vector2(-width*.52,.42),
		Vector2(-width*.38,.98),Vector2(width*.27,1.30),Vector2(width*.56,.53),Vector2(width*.56,-.93)])
	FORMS._housing(mesh,g.surfaces.chase_steel,top,.86,Vector3(0,4.59,.29))
	FORMS._mount_mesh(g,Transform3D.IDENTITY,mesh,&"DistributionCabinet")
	for bay in 3:
		var x := width*(float(bay)-1.0)*.270
		var at := Vector3(x,4.56,.995)
		g.box("plant_oxide",at,Vector3(width*.25,1.69,.429))
		g.box("tower_bronze",at+Vector3.BACK*.24,Vector3(width*.221,1.45,.073))
		for insert in range(3 if bay==0 else 5):
			var mark := at+Vector3(0,-.51+float(insert)*.22,.305)
			g.box("plant_sill",mark,Vector3(width*.19,.103,.105))
			if insert==bay+1:
				g.box("waymark",mark+Vector3(-width*.045,0,.064),Vector3(width*.084,.071,.049))
	var brace := Vector3(-width*.511,3.40,.25)
	g.rod("plant_sill",brace,brace+Vector3(0,1.75,.68),.31)
	g.box("roof_flashing",Vector3(-width*.34,5.72,.12),Vector3(width*.34,.16,1.80))

static func _head_service_light(g: SET, width: float, kind: Head) -> void:
	var front := Vector3(-width*.125,3.44,1.35)
	var finish := "waymark" if kind==Head.VALVES else "service_lens"
	var color := Color("a9d5e6") if kind==Head.VALVES else Color("f4ba8c")
	g.box("chase_steel",front+Vector3.UP*.10,Vector3(width*.661,.29,.57))
	g.box(finish,front,Vector3(width*.581,.096,.42))
	var light := LIGHTING._wash(g.root,"HeadServiceWash",front+Vector3(0,-.16,.14),
		Vector3(-width*.38,-3.65,1.80),color,12.0,11.8,44.0,.52)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 96.0
	light.distance_fade_length = 34.0

static func _deep_returns(g: SET, frame: Transform3D, plan: Vector4, width: float, lower: Vector3) -> void:
	var side := 1.0 if plan.y>0.0 else -1.0
	var inlet := frame*(lower+Vector3(width*side*.278,-.64,.72))
	var elbow := inlet+Vector3.DOWN*(8.72+plan.w*1.35)
	var wall := FOUNDATIONS.wall_frame(-elbow.z+1.18,elbow.y,plan.y)
	var diameter := .83 if plan.w==2.0 else 1.04
	FRONTAGES._bent_pipe(g,Transform3D.IDENTITY,
		PackedVector3Array([inlet,elbow,wall*Vector3(0,0,-.39)]),"tower_bronze",diameter)
	for fraction: float in [.26,.66]:
		var collar := inlet.lerp(elbow,fraction)
		var socket := FOUNDATIONS.wall_frame(-collar.z,collar.y,plan.y)
		g.rod("plant_sill",collar-Vector3.UP*.17,collar+Vector3.UP*.17,diameter+.251)
		_beam(g,"signal_steel",socket*Vector3(0,0,-.28),collar,.45,.36)

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, extent: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,extent,frame.basis)

static func _beam(g: SET, finish: String, from: Vector3, to: Vector3, width: float, height: float) -> void:
	var span := to-from
	g.piece(g.box_mesh,finish,(from+to)*.5,Vector3(width,height,span.length()+.18),
		Basis.looking_at(span.normalized(),Vector3.UP,true))
