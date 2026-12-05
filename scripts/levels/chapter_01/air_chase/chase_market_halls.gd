extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const MARKET := preload("res://scripts/levels/chapter_01/air_chase/chase_market.gd")
const FRONTAGES := preload("res://scripts/levels/chapter_01/air_chase/chase_frontages.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")

# Lot along each bank. The narrow east apron in district 4 stays an open street market.
const SITES := [
	Vector2i(1,0), Vector2i(0,1), Vector2i(0,1), Vector2i(0,-1),
	Vector2i(1,0), Vector2i(1,0), Vector2i(0,0), Vector2i(1,0),
	Vector2i(1,0), Vector2i(0,1), Vector2i(0,1), Vector2i(1,0),
	Vector2i(1,1), Vector2i(0,1),
]
enum { FOOD, REPAIR, PRODUCE, SUPPLY }
const NAMES := ["魚湯小集","MORI 電機","海層果市","PORT 夜班補給"]
const INKS := [Color("ffc187"),Color("8cd2df"),Color("ffdc9c"),Color("ff9273")]
const LENSES := ["service_lens","waymark","warm_window","ad_coral"]
const FRAME_FINISHES := ["plant_oxide","signal_steel","tower_bronze","chase_steel"]
const MIN_DEPTH := 5.25

static func build(g: SET, market: MARKET, frame: Transform3D, extent: Vector2, sector: int, bank: float) -> void:
	var roof := SET.BUILDER.MeshBuilder.new()
	var seed := sector*3+int(bank>0.0)*2
	var swap := -1.0 if seed%2==0 else 1.0
	# The two wings leave a cross passage from the shaft-side walk to the tower frontage.
	var passage := maxf(1.48,extent.x*.082)
	_wing(g,market,roof,frame,Vector2(-extent.x*.46,-passage)*swap,extent.y,seed%4,seed,false)
	_wing(g,market,roof,frame,Vector2(passage,extent.x*.457)*swap,extent.y,posmod(seed+1+sector%2,4),seed+1,true)
	var canopy := MeshInstance3D.new()
	canopy.name = "MarketHallWest" if bank<0.0 else "MarketHallEast"
	canopy.transform = frame
	canopy.mesh = roof.bake()
	g.root.add_child(canopy)

static func _wing(g: SET, market: MARKET, mesh: SET.BUILDER.MeshBuilder, hall: Transform3D,
		limits: Vector2, depth: float, kind: int, seed: int, short_roof: bool) -> void:
	var width := absf(limits.y-limits.x)
	var x := (limits.x+limits.y)*.5
	var rear := .54 if short_roof else .39
	var front := minf(depth-1.58,5.98 if short_roof else 7.94)
	var span := front-rear
	var eave := (3.04 if kind==PRODUCE else 3.22)+.06*float(seed%3)
	var frame := hall.translated_local(Vector3(x,0,0))
	_roof(g,mesh,frame,x,width,Vector2(rear,front),eave,kind)
	for edge: float in [-1.0,1.0]:
		var p := Vector3(edge*(width*.50-.22),0,0)
		for z: float in [rear+.21,front-.31]:
			var foot := p+Vector3.BACK*z
			_part(g,frame,"market_base",foot+Vector3.UP*.062,Vector3(.61,.193,.58))
			_part(g,frame,FRAME_FINISHES[kind],foot+Vector3.UP*(eave*.50),Vector3(.18,eave,.215))
			_part(g,frame,"plant_sill",foot+Vector3.UP*.27,Vector3(.27,.09,.29))
		_part(g,frame,"signal_steel",p+Vector3(0,eave-.14,(rear+front)*.5),Vector3(.19,.33,span))
		var angle := p+Vector3(0,eave-.89,front-.31)
		g.rod("chase_steel",frame*angle,frame*(angle+Vector3(-edge*.79,.74,0)),.10)
	for z: float in [rear+.21,lerpf(rear,front,.53),front-.31]:
		_part(g,frame,"tower_bronze",Vector3(0,eave-.17,z),Vector3(width,.27,.16))
	_part(g,frame,"arcade_paving",Vector3(0,-.033,(rear+front)*.5),Vector3(width+.09,.118,span+.065))
	var work_z := front-1.11
	var booth_width := (width-1.29)*.50
	var booth_depth := minf(2.44,span*.49)
	for booth in 2:
		var at := Vector3((float(booth)-.5)*(booth_width+.38),.028,work_z+(float(booth)-.5)*.31)
		var shop := [0,4,3,2,1,4,2,3][kind*2+booth] as int
		market.stall(g,frame.translated_local(at),Vector2(booth_width,booth_depth),shop,seed*7+booth,true)
	var pallet := Vector3(width*.28,.153,rear+.89)
	if work_z-.155-booth_depth>=pallet.z+.51:
		_part(g,frame,"plant_sill",pallet-Vector3.UP*.09,Vector3(1.27,.13,.87))
		_part(g,frame,"market_crate",pallet+Vector3.UP*.24,Vector3(1.05,.51,.73))
		_part(g,frame,"market_crate",pallet+Vector3(.217,.66,-.151),Vector3(.61,.39,.48))
	if depth-front>2.75:
		var crates := frame.translated_local(Vector3(-width*.25,.008,front+1.89))
		market._produce(g,crates,Vector2(minf(width*.4,3.31),1.48),seed)
	market._passersby(g,frame*Vector3(-width*.24,.033,front+.54),seed)
	_eaves(g,frame,width,front,eave,kind,seed)

static func _roof(g: SET, mesh: SET.BUILDER.MeshBuilder, frame: Transform3D, x: float,
		width: float, z: Vector2, eave: float, kind: int) -> void:
	var hx := width*.50+.13
	var half := Vector2(x-hx,x+hx)
	var rails := Vector2(z.x-.06,z.y+.12)
	var skin: Material = g.surfaces.roof_zinc
	match kind:
		FOOD:
			var middle := lerpf(rails.x,rails.y,.48)
			_skin(mesh,g.surfaces.tin_red_roof,half,Vector2(rails.x,middle),Vector2(eave,eave+.61))
			_skin(mesh,g.surfaces.roof_roll,half,Vector2(middle,rails.y),Vector2(eave+.61,eave))
			_part(g,frame,"roof_flashing",Vector3(0,eave+.63,middle),Vector3(width+.24,.125,.33))
			_extract(g,frame,Vector3(-width*.28,eave+.17,lerpf(rails.x,rails.y,.19)),.48)
		REPAIR:
			for bay in 3:
				var a := lerpf(rails.x,rails.y,float(bay)/3.0)
				var b := lerpf(rails.x,rails.y,float(bay+1)/3.0)
				_skin(mesh,skin,half,Vector2(a,b),Vector2(eave+.07,eave+.56))
				_part(g,frame,"signal_steel",Vector3(0,eave+.27,b-.092),Vector3(width+.23,.59,.24))
				_part(g,frame,"tower_bronze",Vector3(0,eave+.504,b-.06),Vector3(width+.29,.104,.24))
		PRODUCE:
			var joint := x+hx*.19
			_skin(mesh,g.surfaces.canvas_wheat,Vector2(half.x,joint-.06),rails,Vector2(eave+.51,eave))
			_skin(mesh,g.surfaces.canvas_russet,Vector2(joint,half.y),rails,Vector2(eave+.29,eave+.10))
			_part(g,frame,"tower_bronze",Vector3(-hx*.42,eave+.16,rails.x+.20),
				Vector3(hx*1.13,.55,.27))
			_part(g,frame,"signal_steel",Vector3(hx*.59,eave+.066,rails.x+.20),
				Vector3(hx*.81,.30,.27))
			var hem := Vector3(hx*.19,eave+.15,rails.y-.01)
			_part(g,frame,"tin_ochre",hem,Vector3(.149,.18,.158))
			g.rod("chase_steel",frame*Vector3(hx*.19,eave+.29,rails.x),frame*hem,.115)
		_:
			_skin(mesh,g.surfaces.roof_cast,half,rails,Vector2(eave+.21,eave+.105))
			_part(g,frame,"tower_bronze",Vector3(0,eave+.009,rails.x+.24),Vector3(width,.23,.32))
			var box := Vector3(width*.18,eave+.37,lerpf(rails.x,rails.y,.43))
			_part(g,frame,"roof_roll",box,Vector3(width*.41,.35,1.49))
			_part(g,frame,"chase_steel",box+Vector3.BACK*.745,Vector3(width*.37,.28,.115))
			for strip in 3:
				_part(g,frame,"plant_sill",box+Vector3(0,(float(strip)-1.0)*.071,.82),
					Vector3(width*.345,.03,.08))
	_part(g,frame,"roof_flashing",Vector3(0,eave-.03,rails.y),Vector3(width+.34,.17,.20))
	# Water leaves the canopy through a gutter tied to its front column.
	var corner := Vector3(hx-.32,0,rails.y-.19)
	FRONTAGES._bent_pipe(g,frame,PackedVector3Array([
		Vector3(-hx+.13,eave-.14,rails.y+.13),Vector3(corner.x,eave-.19,rails.y+.13),
		corner+Vector3.UP*(eave-.26),corner+Vector3.UP*.18,
	]),"roof_flashing",.119)

static func _skin(mesh: SET.BUILDER.MeshBuilder, material: Material, x: Vector2, z: Vector2, y: Vector2) -> void:
	var a := Vector3(x.x,y.x,z.x)
	var b := Vector3(x.y,y.x,z.x)
	var c := Vector3(x.y,y.y,z.y)
	var d := Vector3(x.x,y.y,z.y)
	var top := (d-a).cross(b-a).normalized()
	var inset := Vector3.DOWN*.12
	mesh.quad(material,a,b,c,d,top)
	mesh.quad(material,a+inset,b+inset,c+inset,d+inset,-top)
	mesh.quad(material,a,d,d+inset,a+inset,Vector3.LEFT)
	mesh.quad(material,b,c,c+inset,b+inset,Vector3.RIGHT)
	mesh.quad(material,a,b,b+inset,a+inset,Vector3.FORWARD)
	mesh.quad(material,d,c,c+inset,d+inset,Vector3.BACK)

static func _extract(g: SET, frame: Transform3D, base: Vector3, size: float) -> void:
	var bend := base+Vector3.UP*.51
	var head := bend-Vector3.BACK*.82
	FRONTAGES._bent_pipe(g,frame,PackedVector3Array([base,bend,head]),"plant_oxide",size)
	g.rod("plant_sill",frame*(head+Vector3.BACK*.13),frame*head,size+.12)

static func _eaves(g: SET, frame: Transform3D, width: float, depth: float,
		eave: float, kind: int, seed: int) -> void:
	var finish: String = LENSES[kind]
	var tint: Color = INKS[kind]
	var header := Vector3(-width*.08,eave-.25,depth+.063)
	var board_width := minf(width*.62,5.1)
	_part(g,frame,FRAME_FINISHES[kind],header,Vector3(board_width,.49,.18))
	_part(g,frame,finish,header+Vector3(0,-.187,.11),Vector3(board_width*.84,.039,.029))
	STREET_SIGNS.place_face(g,frame,header+Vector3(0,.025,.102),Vector2(board_width-.18,.38),"h",kind+seed)
	if kind==FOOD or kind==PRODUCE:
		for hook: float in [-.39,.34]:
			var hanger := Vector3(width*hook,eave-.27,depth-.33)
			g.rod("chase_steel",frame*(hanger+Vector3.UP*.16),frame*(hanger-Vector3.UP*.149),.045)
			g.globe("paper_lantern",frame*(hanger-Vector3.UP*.278),Vector3(.279,.338,.283))
	var at := Vector3(width*(-.25 if seed%2==0 else .25),eave-.285,depth-.49)
	var target := Vector3(-at.x*.53,.27,depth-.21)
	_part(g,frame,"signal_steel",at+Vector3.UP*.084,Vector3(1.36,.19,.38))
	_part(g,frame,finish,at,Vector3(1.18,.082,.286))
	var light := LIGHTING._wash(g.root,"MarketHallSpill",frame*(at-Vector3.UP*.13),frame*target,
		tint,19.5 if kind!=REPAIR else 16.8,11.5,57.0,.94,seed%5==0)
	light.spot_attenuation = 1.25
	light.distance_fade_enabled = true
	light.distance_fade_begin = 85.0
	light.distance_fade_length = 34.0

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
