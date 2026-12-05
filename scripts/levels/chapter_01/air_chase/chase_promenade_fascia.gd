extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const DISTRICT := preload("res://scripts/levels/chapter_01/air_chase/chase_district_lighting.gd")
const STREET_BOUNCE := preload("res://scripts/levels/chapter_01/air_chase/chase_street_bounce.gd")

const HOUSINGS := ["tower_bronze","signal_steel","chase_steel","plant_sill"]
const FACE := ["fascia_ivory","waymark","fascia_ivory","service_lens"]
const SECONDARY := ["service_lens","service_lens","fascia_teal","waymark"]
const CELL_LENGTHS := [3.86,5.27,3.21,4.48]
const LIT_CELLS := [2,1,3,2]

enum { WALKWAY, LINK, CROSSING }

static func add_finishes(g: SET) -> void:
	var ivory := (g.surfaces.service_lens as StandardMaterial3D).duplicate() as StandardMaterial3D
	ivory.albedo_color = Color("c6d3ce")
	ivory.emission = Color("e9dec7")
	ivory.emission_energy_multiplier = 1.36
	g.surfaces.fascia_ivory = ivory
	var teal := ivory.duplicate() as StandardMaterial3D
	teal.albedo_color = Color("5d999a")
	teal.emission = Color("80c8c6")
	teal.emission_energy_multiplier = 1.18
	g.surfaces.fascia_teal = teal
	var tungsten := ivory.duplicate() as StandardMaterial3D
	tungsten.albedo_color = Color("b8936b")
	tungsten.emission = Color("f6c48e")
	tungsten.emission_energy_multiplier = 1.04
	g.surfaces.fascia_tungsten = tungsten

static func frontage(g: SET, wall: Transform3D, width: float, rim: float, gap: Vector2,
		sector: int, bank: float, seed: int, wash: Dictionary) -> void:
	var face := wall.translated_local(Vector3(0,0,rim))
	var edge := Vector2(-width*.50+.10,width*.50-.10)
	var kind: int = DISTRICT.SECTORS[sector]
	var commercial := DISTRICT.commercial_bank(sector,bank)
	var spans: Array[Vector2] = [edge]
	if gap!=Vector2.INF:
		spans = [Vector2(edge.x,maxf(edge.x,gap.x-.22)),Vector2(minf(edge.y,gap.y+.22),edge.y)]
	var long_run := Vector2.ZERO
	var wash_seed := seed
	for i in spans.size():
		var run := spans[i]
		var run_seed := seed+i*3
		_strip(g,face,run,kind,run_seed,WALKWAY,commercial)
		if run.y-run.x>long_run.y-long_run.x:
			long_run = run
			wash_seed = run_seed
	if (commercial or not wash.is_empty()) and long_run.y-long_run.x>4.0:
		var x := lerpf(long_run.x,long_run.y,_light_center(wash_seed))
		var scheme := DISTRICT.look(sector) if wash.is_empty() else wash
		_wall_wash(g,face,x,scheme,wash_seed%2==0,commercial,long_run.y-long_run.x)

static func link(g: SET, from: Vector3, to: Vector3, bank: float, sector: int, seed: int,
		next_sector := -1) -> void:
	var length := from.distance_to(to)
	var frame := Transform3D(Basis.looking_at(from.direction_to(to),Vector3.UP,true),(from+to)*.50)
	var side := -signf(frame.basis.x.x*bank)
	var commercial := DISTRICT.commercial_bank(sector,bank) \
		and (next_sector<0 or DISTRICT.commercial_bank(next_sector,bank))
	_bridge_edge(g,frame,side,.758,length,DISTRICT.SECTORS[sector],seed,.60,LINK,commercial)

static func crossing(g: SET, frame: Transform3D, width: float, length: float, sector: int) -> void:
	# The approach side carries the public light panels. The other side retains the existing guardrail.
	var kind: int = DISTRICT.SECTORS[sector]
	_bridge_edge(g,frame,-1.0,width*.50-.028,length,kind,sector*3+13,.83,CROSSING)

static func terrace(g: SET, a: Vector3, b: Vector3, c: Vector3, d: Vector3, sector: int, bank: float) -> void:
	# Follow the actual chamfered terrace lip, including the two short returns.
	var corners := [a,b,c,d]
	for part in 3:
		var from: Vector3 = corners[part]
		var to: Vector3 = corners[part+1]
		var tangent := from.direction_to(to)
		var face := Transform3D(Basis(tangent,Vector3.UP,tangent.cross(Vector3.UP)),
			(from+to)*.50)
		face.basis = face.basis.scaled_local(Vector3(1,.48,1))
		var half := from.distance_to(to)*.50-.14
		_strip(g,face,Vector2(-half,half),DISTRICT.SECTORS[sector],sector*3+part,LINK,
			DISTRICT.commercial_bank(sector,bank))

static func _bridge_edge(g: SET, frame: Transform3D, side: float, offset: float, length: float,
		kind: int, seed: int, scale_y: float, use: int, commercial := false) -> void:
	var basis := Basis(-frame.basis.z*side,frame.basis.y,frame.basis.x*side)
	basis = basis.scaled_local(Vector3(1,scale_y,1))
	var face := Transform3D(basis,frame*Vector3(side*offset,-.019,0))
	var limit := length*.50-.16
	_strip(g,face,Vector2(-limit,limit),kind,seed,use,commercial)

static func _strip(g: SET, face: Transform3D, run: Vector2, kind: int, seed: int, use: int,
		commercial: bool) -> void:
	var width := run.y-run.x
	if width<.75:
		return
	var length: float = CELL_LENGTHS[kind]
	var cells := maxi(1,roundi(width/length))
	var pitch := width/float(cells)
	var mid := (run.x+run.y)*.50
	var lit := mini(LIT_CELLS[kind],cells)
	var first := clampi(roundi(float(cells)*_light_center(seed)-float(lit)*.50),0,cells-lit)
	_part(g,face,"chase_steel",Vector3(mid,-.50,-.056),Vector3(width,.65,.253))
	_part(g,face,"tower_bronze",Vector3(mid,-.794,.055),Vector3(width,.126,.18))
	for cell in cells:
		var center := run.x+pitch*(float(cell)+.5)
		var mode := posmod(seed+cell*3,7)
		var name: String = HOUSINGS[kind]
		_part(g,face,name,Vector3(center,-.466,.086),Vector3(pitch-.13,.563,.169))
		var accent := cell>=first and cell<first+lit
		if commercial and (use==LINK or mode!=5):
			_commercial_cell(g,face,center,pitch,kind,mode)
		elif (use==WALKWAY and accent) or (use==CROSSING and (cells<=2 or mode!=2)):
			_light_cells(g,face,center,pitch,kind,mode)
		else:
			_vent(g,face,center,pitch,accent or mode==6)
		if cell>0:
			var splice := center-pitch*.50
			_part(g,face,"plant_sill",Vector3(splice,-.518,.082),Vector3(.075,.575,.21))

static func _light_center(seed: int) -> float:
	return .43 if seed%2==0 else .61

static func _commercial_cell(g: SET, face: Transform3D, x: float, pitch: float, kind: int, mode: int) -> void:
	var span := pitch-.31
	var body := Vector3(x,-.465,.176)
	_part(g,face,"signal_steel",body,Vector3(span+.04,.397,.119))
	var glass := body+Vector3(0,.046,.075)
	var height := [.168,.107,.184,.128][kind] as float
	if kind==DISTRICT.EXCHANGE or mode in [1,6]:
		var gap := minf(span*.084,.27)
		var panel := (span-gap)*.50
		for side: float in [-1.0,1.0]:
			_part(g,face,"fascia_tungsten",glass+Vector3(side*(panel+gap)*.50,0,0),
				Vector3(panel,height,.049))
	else:
		_part(g,face,"fascia_tungsten",glass,Vector3(span,height,.049))
	var drip := body+Vector3(0,-.181,.088)
	_part(g,face,"tower_bronze",drip,Vector3(span+.09,.067,.067))

static func _light_cells(g: SET, face: Transform3D, x: float, pitch: float, kind: int, mode: int) -> void:
	var width := pitch-.35
	var left := x-width*.50
	var wide := width*(.68 if mode%2==0 else .45)
	var z := .198
	var tall := .218 if kind==DISTRICT.EXCHANGE else .167
	_part(g,face,"signal_steel",Vector3(x,-.434,.171),Vector3(width+.075,.413,.086))
	_part(g,face,FACE[kind],Vector3(left+wide*.50,-.350,z+.027),Vector3(wide,tall,.041))
	var tail := width-wide-.13
	if tail>.16:
		_part(g,face,SECONDARY[kind],Vector3(x+(wide+.13)*.50,-.350,z+.024),
			Vector3(tail*(.93 if mode<4 else .58),.117,.038))
	if kind!=DISTRICT.FREIGHT or mode<2:
		var lower := width*(.27 if mode in [1,5] else .58)
		_part(g,face,SECONDARY[kind],Vector3(x+width*.18,-.557,z+.024),Vector3(lower,.096,.037))

static func _vent(g: SET, face: Transform3D, x: float, pitch: float, marked: bool) -> void:
	var width := pitch*.69
	_part(g,face,"signal_steel",Vector3(x,-.466,.181),Vector3(width,.394,.059))
	for i in 3:
		var blade := Vector3(x,-.588+float(i)*.092,.221)
		_part(g,face,"plant_sill",blade,Vector3(width-.07,.041,.044))
	if marked:
		_part(g,face,"warm_window",Vector3(x+pitch*.40,-.342,.187),
			Vector3(minf(pitch*.11,.20),.061,.048))

static func _wall_wash(g: SET, face: Transform3D, x: float, lighting: Dictionary, left: bool,
		commercial: bool, length: float) -> void:
	var mount := Vector3(x,-.817,.031)
	_part(g,face,"chase_steel",mount,Vector3(.93,.185,.31))
	var lens: String = "fascia_tungsten" if commercial else lighting["fascia_lens"]
	_part(g,face,lens,mount+Vector3(0,-.108,.047),Vector3(.74,.052,.229))
	var tint: Color = DISTRICT.COMMERCIAL_TINT if commercial else lighting["street_tint"]
	var gain: float = 1.17 if commercial else lighting["street_gain"]
	var target := face*Vector3(x+(-2.6 if left else 2.6),-6.3,-1.32)
	var light := LIGHTING._wash(g.root,"PromenadeFasciaWash",face*(mount+Vector3(0,-.182,.038)),target,
		tint,31.0*gain,17.4,49.0,1.47*gain)
	var spread := Vector2(clampf(length*.54,9.0,15.9),5.6) if commercial else Vector2(10.2,5.8)
	STREET_BOUNCE.mark(light,target,spread,(.59 if commercial else .43)*gain)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 131.0
	light.distance_fade_length = 42.0

static func _part(g: SET, face: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,face*at,size,face.basis)
