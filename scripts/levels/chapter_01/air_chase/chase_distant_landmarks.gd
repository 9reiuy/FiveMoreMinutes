extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const SKYLINE := preload("res://scripts/levels/chapter_01/air_chase/chase_skyline_facades.gd")
const PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")

enum { AIR_EXCHANGE, SIGNAL_OFFICE, LIFT_TERMINAL }

# Each narrow plot spans a side street on two foundations. X is relative to its flight district.
const SITES := {
	0: [Vector2(26.0,39.0), 20.4, 97.0, SIGNAL_OFFICE, [Vector2(2.30,-4.62),Vector2(2.30,4.62)]],
	5: [Vector2(26.0,39.0), 17.3, 105.0, AIR_EXCHANGE, [Vector2(1.15,-4.62),Vector2(1.15,4.62)]],
	11: [Vector2(-26.0,39.0), 18.9, 112.0, LIFT_TERMINAL, [Vector2(-3.45,-6.82),Vector2(0.0,4.62)]],
}
const FOOTPRINT := Vector2(10.6,12.3)
const PIER := Vector2(2.58,2.27)

static func build(g: SET, shell: Mesh, sector: int) -> void:
	if not SITES.has(sector):
		return
	var spec: Array = SITES[sector]
	var lot: Vector2 = spec[0]
	var road := ROUTE.SECTOR_LENGTH*float(sector)+lot.y
	var at := Vector3(ROUTE.axis(road,true)+lot.x,0,-road)
	var bearing := float(spec[1])
	var roof := float(spec[2])
	var use := int(spec[3])
	_foundations(g,shell,at,bearing,signf(lot.x),spec[4],use)
	match use:
		AIR_EXCHANGE:
			_exchange(g,shell,at,bearing,roof,sector)
		SIGNAL_OFFICE:
			_office(g,shell,at,bearing,roof,sector)
		LIFT_TERMINAL:
			_terminal(g,shell,at,bearing,roof,sector)

static func _foundations(g: SET, shell: Mesh, at: Vector3, deck: float, bank: float,
		footings: Array, use: int) -> void:
	# Transfer girders reach both pier heads while leaving the two existing concourses open below.
	for index in footings.size():
		var footing: Vector2 = footings[index]
		var pier := at+Vector3(footing.x,0,footing.y)
		var finish: String = ["tower_limestone","tower_slate","tower_sandstone"][use]
		_hull(g,shell,finish,pier,PIER,Vector2(-82.0,deck+.12))
		_pier_service(g,pier,deck,use,index)
		var seat_z := at.z+clampf(footing.y,-5.10,5.10)
		var girder := Vector3(at.x,deck-1.20,seat_z)
		g.box("tower_bronze",girder,Vector3(10.39,.69,1.04))
		var beam_joint := Vector3(pier.x,deck-1.17,seat_z)
		var bearing := pier+Vector3.UP*(deck-1.27)
		g.rod("chase_steel",beam_joint,bearing,1.04)
		g.rod("signal_steel",bearing-Vector3.UP*1.52,girder+Vector3.LEFT*bank*4.79,.58)
	g.box("signal_steel",Vector3(at.x,deck-.39,at.z),Vector3(10.57,1.18,12.28))
	var edge := at.x-bank*5.26
	g.box("tower_bronze",Vector3(edge,deck-.91,at.z),Vector3(.46,.46,12.34))
	var soffit := Transform3D(Basis.IDENTITY,Vector3(at.x,deck-1.0,at.z))
	for z: float in [-3.08, 1.87]:
		_part(g,soffit,"service_lens",Vector3(-bank*4.48,-.033,z),Vector3(.44,.085,1.93))

static func _pier_service(g: SET, pier: Vector3, deck: float, use: int, index: int) -> void:
	var face := Transform3D(Basis.IDENTITY,pier+Vector3.BACK*PIER.y*.50)
	var hand := -1.0 if index==0 else 1.0
	var toe := deck-(24.9 if index==0 else 28.8)
	var head := deck-2.31
	# The top collar bears against the transfer deck. The other bands cover construction joints.
	g.box("tower_bronze",pier+Vector3.UP*(deck-.60),Vector3(PIER.x+.29,.83,PIER.y+.26))
	for y: float in [toe-11.40,toe,deck-12.3]:
		_part(g,face,"chase_steel",Vector3(0,y,.055),Vector3(PIER.x-.19,.27,.29))
		for x: float in [-.89,.89]:
			_part(g,face,"plant_sill",Vector3(x,y,.216),Vector3(.19,.14,.129))
	var race := face.translated_local(Vector3(hand*.39,toe,0))
	var height := head-toe
	match use:
		AIR_EXCHANGE:
			_exchange_pier(g,race,height,hand)
		SIGNAL_OFFICE:
			_signal_pier(g,race,height,hand)
		LIFT_TERMINAL:
			_lift_pier(g,race,height,hand)
	var mount := Vector3(-hand*.68,head-.77,.31)
	_part(g,face,"signal_steel",mount+Vector3.UP*.12,Vector3(.56,.30,.65))
	_part(g,face,"service_lens" if index==1 else "waymark",mount,Vector3(.37,.072,.47))
	var tint := Color("dbb98c") if index==1 else Color("9cb3c7")
	var lamp := LIGHTING._wash(g.root,"PierInspectionLight",face*(mount+Vector3(0,-.072,.21)),
		face*Vector3(hand*.28,head-6.4,.05),tint,16.9,13.6,36.0,.25)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 126.0
	lamp.distance_fade_length = 38.0

static func _exchange_pier(g: SET, race: Transform3D, height: float, hand: float) -> void:
	var network := PIPES.for_section(g.root)
	for index in 2:
		var x := -hand*(.22+float(index)*.66)
		var diameter := .43 if index==0 else .32
		var reach := .49 if index==0 else .40
		var top := height-1.48*float(index)
		var base := .90*float(index)
		var finish := "plant_sill" if index==0 else "tower_bronze"
		network.add_pipe(PackedVector3Array([Vector3(x,base,-.12),Vector3(x,base,reach),
			Vector3(x,top,reach),Vector3(x,top,-.14)]),race,g.surfaces[finish],diameter)
		for y: float in [base,top]:
			_part(g,race,"plant_oxide",Vector3(x,y,.018),Vector3(diameter+.21,diameter+.23,.16))
		for level: float in [.19,.46,.72,.89]:
			var y := lerpf(base,top,level)
			_part(g,race,"signal_steel",Vector3(x,y,.23),Vector3(diameter+.22,.19,.51))
			g.rod("tower_bronze",race*Vector3(x,y-.12,reach),
				race*Vector3(x,y+.12,reach),diameter+.11)
		var tap := Vector3(x,base+(top-base)*.335,reach)
		g.rod("plant_sill",race*tap,race*(tap+Vector3.BACK*.31),.21)
		g.ellipse("tower_bronze",race*(tap+Vector3.BACK*.316),race.basis.x*.253,Vector3.UP*.253,.058)

static func _signal_pier(g: SET, race: Transform3D, height: float, hand: float) -> void:
	var x := -hand*.36
	_part(g,race,"chase_steel",Vector3(x,height*.50,.023),Vector3(.96,height,.17))
	for rib: float in [-.42,.42]:
		_part(g,race,"plant_sill",Vector3(x+rib,height*.50,.151),Vector3(.095,height,.13))
	for level: float in [.12,.25,.50,.75,.876]:
		_part(g,race,"tower_bronze",Vector3(x,height*level,.235),Vector3(.95,.19,.20))
	for level: float in [.26,.73]:
		var junction := Vector3(hand*.35,height*level,.159)
		_part(g,race,"plant_oxide",junction,Vector3(.79,1.51,.422))
		_part(g,race,"tower_bronze",junction+Vector3.BACK*.25,Vector3(.69,1.31,.092))
		_part(g,race,"service_lens",junction+Vector3(.22,.45,.30),Vector3(.098,.072,.046))
		var cable := PackedVector3Array([junction+Vector3(0,-.78,.062),
			Vector3(junction.x,junction.y-1.32,.221),Vector3(x,junction.y-1.32,.221)])
		PIPES.for_section(g.root).add_pipe(cable,race,g.surfaces.plant_sill,.105)

static func _lift_pier(g: SET, race: Transform3D, height: float, hand: float) -> void:
	var x := -hand*.37
	_part(g,race,"signal_steel",Vector3(x,height*.50,.03),Vector3(1.12,height,.19))
	for jamb: float in [-.48,.48]:
		_part(g,race,"tower_bronze",Vector3(x+jamb,height*.50,.21),Vector3(.19,height,.36))
	for level: float in [.08,.34,.60,.87]:
		var latch := Vector3(x,height*level,.273)
		_part(g,race,"plant_sill",latch,Vector3(1.24,.28,.36))
		_part(g,race,"tower_bronze",latch+Vector3.DOWN*.47,Vector3(.94,.63,.18))
		_part(g,race,"waymark",latch+Vector3(-hand*.30,-.45,.104),Vector3(.093,.066,.050))

static func _exchange(g: SET, shell: Mesh, at: Vector3, bearing: float, roof: float, seed: int) -> void:
	var sill := bearing+27.48
	var crown := sill+17.28
	_hull(g,shell,"tower_slate",at,FOOTPRINT,Vector2(bearing,sill))
	_clad(g,at,FOOTPRINT,Vector2(bearing+1.28,sill-.86),SKYLINE.MECHANICAL,seed)
	var side_width := 3.19
	for flank: float in [-1.0,1.0]:
		var cheek := at+Vector3.RIGHT*flank*(FOOTPRINT.x-side_width)*.50
		_hull(g,shell,"tower_bronze",cheek,Vector2(side_width,FOOTPRINT.y),Vector2(sill-.08,crown+.08))
		var inlet := Vector3(cheek.x-flank*(side_width*.50+.37),sill,at.z+4.17)
		_riser(g,inlet,crown-sill)
	var back := at+Vector3.FORWARD*3.62
	_hull(g,shell,"signal_steel",back,Vector2(4.68,5.10),Vector2(sill-.08,crown+.08))
	for floor_y: float in [sill+.61,sill+7.37,crown-.74]:
		g.box("chase_steel",Vector3(at.x,floor_y,at.z+2.63),Vector3(5.05,.64,5.6))
		g.box("waymark",Vector3(at.x-1.19,floor_y-.35,at.z+5.29),Vector3(1.91,.105,.32))
	var head := at+Vector3(.12,0,-.49)
	var body := Vector2(10.36,11.32)
	_hull(g,shell,"tower_slate",head,body,Vector2(crown-.10,roof-8.6))
	_clad(g,head,body,Vector2(crown+.62,roof-9.68),SKYLINE.FINNED,seed+21)
	_cap(g,shell,head,body,roof-8.58)
	var exhaust := head+Vector3(-1.76,0,.22)
	_hull(g,shell,"signal_steel",exhaust,Vector2(3.98,7.88),Vector2(roof-8.45,roof))
	_cap(g,shell,exhaust,Vector2(4.15,8.04),roof)
	_setback_light(g,Vector3(at.x,crown-1.10,at.z+4.65),Vector3(at.x-.76,sill-3.6,at.z+6.72),false)

static func _riser(g: SET, at: Vector3, height: float) -> void:
	var a := at+Vector3.UP*.15
	var b := at+Vector3.UP*(height-1.9)
	g.rod("plant_sill",a,b,.77)
	for band: float in [.15,.53,.82]:
		var center := a.lerp(b,band)
		g.rod("tower_bronze",center-Vector3.UP*.24,center+Vector3.UP*.24,1.05)

static func _office(g: SET, shell: Mesh, at: Vector3, bearing: float, roof: float, seed: int) -> void:
	var plinth := bearing+16.8
	_hull(g,shell,"tower_sandstone",at,FOOTPRINT,Vector2(bearing,plinth))
	_clad(g,at,FOOTPRINT,Vector2(bearing+.87,plinth-1.13),SKYLINE.RIBBON,seed)
	var y := plinth
	for stage in 3:
		var part := Vector2(9.58-float(stage)*1.58,10.85-float(stage)*1.42)
		var shoulder := at+Vector3(float(stage)*.38,0,-float(stage)*.62)
		var top := lerpf(plinth,roof,[.39,.73,1.0][stage])
		_hull(g,shell,"tower_slate",shoulder,part,Vector2(y-.07,top))
		_clad(g,shoulder,part,Vector2(y+1.17,top-.98),SKYLINE.RIBBON,seed+stage*9)
		_cap(g,shell,shoulder,part,top)
		var near := Vector3(shoulder.x,top-.67,shoulder.z+part.y*.50)
		for x: float in [-.24,.14,.34]:
			g.box("service_lens",near+Vector3(part.x*x,0,.155),Vector3(part.x*.15,.14,.20))
		y=top
	_setback_light(g,at+Vector3(-4.86,plinth+1.47,4.10),at+Vector3(-5.15,plinth-10.44,5.84),true)

static func _terminal(g: SET, shell: Mesh, at: Vector3, bearing: float, roof: float, seed: int) -> void:
	var plinth := bearing+21.71
	_hull(g,shell,"tower_slate",at,FOOTPRINT,Vector2(bearing,plinth))
	_clad(g,at,FOOTPRINT,Vector2(bearing+1.04,plinth-.88),SKYLINE.APARTMENTS,seed)
	for flank: float in [-1.0,1.0]:
		var pier := at+Vector3(flank*3.18,0,flank*.61)
		var mass := Vector2(4.06,10.50)
		var top := roof-(10.2 if flank>0.0 else 0.0)
		_hull(g,shell,"tower_slate",pier,mass,Vector2(plinth-.11,top))
		_clad(g,pier,mass,Vector2(plinth+2.3,top-2.55),SKYLINE.FINNED,seed+int(flank))
		_cap(g,shell,pier,mass,top)
	var well := at+Vector3.FORWARD*2.38
	var back := Vector2(2.73,4.7)
	_hull(g,shell,"tower_bronze",well,back,Vector2(plinth-.11,roof-10.26))
	_clad(g,well,back,Vector2(plinth+1.62,roof-11.1),SKYLINE.MECHANICAL,seed+31)
	for y: float in [plinth+11.36,plinth+27.72,roof-14.62]:
		g.box("signal_steel",Vector3(at.x,y,at.z+3.94),Vector3(3.24,.74,1.75))
		g.box("passage_glass_ice",Vector3(at.x,y+.82,at.z+4.321),Vector3(2.98,1.21,.046))
		g.box("tower_bronze",Vector3(at.x,y+1.471,at.z+4.08),Vector3(3.18,.28,1.37))
		g.box("waymark",Vector3(at.x-.47,y-.18,at.z+4.824),Vector3(1.21,.168,.13))
	_setback_light(g,at+Vector3(-.09,plinth+21.64,4.58),at+Vector3(.24,plinth+4.46,2.32),false)

static func _clad(g: SET, at: Vector3, base: Vector2, band: Vector2, finish: int, seed: int) -> void:
	for direction in 4:
		var angle := float(direction)*PI*.50
		var basis := Basis(Vector3.UP,angle)
		var compass := direction%2==0
		var offset := base.y if compass else base.x
		var width := base.x if compass else base.y
		var face := Transform3D(basis,at+basis.z*offset*.50)
		SKYLINE.build(g,face,width,band,finish,seed+direction*7)

static func _cap(g: SET, mesh: Mesh, at: Vector3, base: Vector2, y: float) -> void:
	_hull(g,mesh,"tower_bronze",at,base+Vector2(.20,.20),Vector2(y-.42,y+.07))
	_hull(g,mesh,"roof_roll",at,base+Vector2(.31,.31),Vector2(y+.075,y+.19))

static func _hull(g: SET, mesh: Mesh, finish: String, at: Vector3, footprint: Vector2, band: Vector2) -> void:
	g.piece(mesh,finish,at+Vector3.UP*(band.x+band.y)*.50,Vector3(footprint.x,band.y-band.x,footprint.y))

static func _setback_light(g: SET, at: Vector3, target: Vector3, warm: bool) -> void:
	g.box("signal_steel",at+Vector3.UP*.14,Vector3(.39,.58,1.19))
	g.box("service_lens" if warm else "waymark",at-Vector3.UP*.18,Vector3(.36,.09,.98))
	var light := LIGHTING._wash(g.root,"DistanceTowerLight",at-Vector3.UP*.32,target,
		Color("e9ae7e") if warm else Color("9db9d6"),23.0,27.0,43.0,1.13)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 205.0
	light.distance_fade_length = 74.0

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
