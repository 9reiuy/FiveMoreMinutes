extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")

enum Use { NONE, TRANSFER, PUMP_HOUSE, WORKSHOP }

# Sector, bank and parcel. These approach faces are visible from the chase camera.
const SITES := {
	Vector3i(0,-1,0): Use.WORKSHOP,
	Vector3i(0,1,1): Use.PUMP_HOUSE,
	Vector3i(1,-1,0): Use.TRANSFER,
	Vector3i(2,1,0): Use.PUMP_HOUSE,
	Vector3i(3,1,0): Use.WORKSHOP,
	Vector3i(3,-1,1): Use.TRANSFER,
	Vector3i(5,1,1): Use.WORKSHOP,
	Vector3i(7,-1,0): Use.TRANSFER,
	Vector3i(7,1,1): Use.PUMP_HOUSE,
	Vector3i(8,-1,0): Use.PUMP_HOUSE,
	Vector3i(9,-1,0): Use.TRANSFER,
	Vector3i(10,1,0): Use.WORKSHOP,
}
const SECTION := {
	Use.TRANSFER: Vector3(-21.6,-10.62,4.75),
	Use.PUMP_HOUSE: Vector3(-22.72,-11.05,5.46),
	Use.WORKSHOP: Vector3(-21.95,-11.46,4.19),
}

static func opening(canyon_edge: float, lot_depth: float, bank: float, start: float, use: Use) -> AABB:
	var section: Vector3 = SECTION[use]
	var span := clampf(lot_depth*.412,9.1,13.25)
	var center := canyon_edge+bank*lot_depth*.358
	return AABB(Vector3(center-span*.50,section.x,-start-section.z),
		Vector3(span,section.y-section.x,section.z))

static func build(g: SET, opening_volume: AABB, use: Use, bank: float, seed: int) -> void:
	var size := opening_volume.size
	var end := opening_volume.end
	var face := Vector3(opening_volume.get_center().x,opening_volume.position.y,end.z)
	var sill := face+Vector3(0,.081,-size.z*.50)
	var warm := use!=Use.PUMP_HOUSE
	var color := Color("f8b67e") if warm else Color("9fc7d7")
	_box(g,face,"arcade_paving",sill-face,Vector3(size.x+.06,.165,size.z-.034))
	_box(g,face,"tower_bronze",Vector3(0,-.12,-.186),Vector3(size.x+.42,.39,.67))
	_box(g,face,"chase_steel",Vector3(0,size.y-.09,-.291),Vector3(size.x+.68,.53,.88))
	_box(g,face,"signal_steel",Vector3(0,size.y-.39,-.13),Vector3(size.x*.82,.24,.33))
	for side: float in [-1.0,1.0]:
		var jamb := Vector3(size.x*side*.5,size.y*.51,-.37)
		_box(g,face,"tower_bronze",jamb,Vector3(.43,size.y+.20,.91))
		_box(g,face,"chase_steel",jamb-Vector3.RIGHT*side*.21,Vector3(.20,size.y*.93,.42))
		var knee := face+Vector3(side*(size.x*.50-.23),size.y-2.26,-.91)
		g.rod("signal_steel",knee,knee+Vector3(-side*.98,2.31,.17),.37)
	g.rail(face+Vector3(-size.x*.489,.164,-.33),face+Vector3(size.x*.489,.164,-.33),ceili(size.x/2.15))
	_power_feed(g,face,size,bank)
	match use:
		Use.TRANSFER:
			_transfer(g,face,size,bank,seed)
		Use.PUMP_HOUSE:
			_pump_house(g,face,size,bank,seed)
		Use.WORKSHOP:
			_workshop(g,face,size,bank,seed)
	var lamp_at := Vector3(size.x*.183*bank,size.y-.83,-.79)
	_box(g,face,"plant_sill",lamp_at+Vector3.UP*.10,Vector3(2.12,.29,.72))
	_box(g,face,"service_lens" if warm else "waymark",lamp_at,Vector3(1.87,.073,.47))
	var intensity: float = [0.0,37.8,32.0,28.6][use]
	var wash := LIGHTING._wash(g.root,"CornerFrontageWash",face+lamp_at-Vector3.UP*.102,
		face+Vector3(-size.x*.16*bank,1.75,-size.z*.64),color,intensity,18.5,51.0,.74)
	wash.distance_fade_enabled = true
	wash.distance_fade_begin = 101.0
	wash.distance_fade_length = 45.0

static func _power_feed(g: SET, face: Vector3, size: Vector3, bank: float) -> void:
	var entry := Vector3(size.x*.38*bank,size.y-.26,-size.z+.19)
	var terminal := Vector3(size.x*.382*bank,size.y-.33,-.63)
	g.rod("plant_oxide",face+entry,face+terminal,.163)
	var branch := terminal-Vector3.RIGHT*size.x*.728*bank
	g.rod("signal_steel",face+terminal,face+branch,.143)
	for fraction: float in [.09,.47,.86]:
		var bracket := terminal.lerp(branch,fraction)
		_box(g,face,"tower_bronze",bracket,Vector3(.41,.25,.21))
		_box(g,face,"plant_sill",bracket+Vector3.UP*.22,Vector3(.27,.43,.26))

static func _transfer(g: SET, face: Vector3, size: Vector3, bank: float, seed: int) -> void:
	var rear := -size.z+.15
	var dispatch := seed%3==2
	var deck := size.y*(.49 if dispatch else .46)
	var active := size.x*.217*bank
	_box(g,face,"gallery_tread",Vector3(0,deck,-size.z*.633),Vector3(size.x+.08,.48,size.z*.82))
	_box(g,face,"tower_bronze",Vector3(0,deck-.11,-size.z*.245),Vector3(size.x+.36,.53,.44))
	g.rail(face+Vector3(-size.x*.433,deck+.233,-size.z*.23),
		face+Vector3(size.x*.433,deck+.233,-size.z*.23),ceili(size.x/2.28))
	var glass := "passage_glass_amber" if seed%3==1 else "passage_glass_ice"
	if dispatch:
		var kiosk := Vector3(size.x*.329*bank,deck+1.90,rear+1.16)
		_box(g,face,"tower_bronze",kiosk,Vector3(size.x*.245,3.33,2.41))
		_window(g,face,kiosk+Vector3(0,.24,1.221),Vector2(size.x*.211,1.57),glass)
		for bay in 2:
			var x := (-.291+float(bay)*.263)*size.x*bank
			_window(g,face,Vector3(x,deck+2.32,rear+.07),Vector2(size.x*.236,2.81),glass)
	else:
		for bay in 3:
			var x := (float(bay)-1.0)*size.x*.276
			_window(g,face,Vector3(x,deck+2.36,rear+.07),Vector2(size.x*.243,3.06),glass)
	_box(g,face,"tower_slate",Vector3(active,2.41,rear+.24),Vector3(size.x*.397,4.27,.92))
	_window(g,face,Vector3(active,2.48,rear+.738),Vector2(size.x*.31,3.83),"passage_glass_amber")
	_box(g,face,"chase_steel",Vector3(active,2.55,rear+.87),Vector3(.105,3.77,.23))
	var rack := Vector3(-active*1.08,1.27,rear+.84)
	_box(g,face,"signal_steel",rack,Vector3(1.01,2.32,.92))
	_box(g,face,"tower_bronze",rack+Vector3(1.42*bank,-.80,.34),Vector3(1.46,.68,.97))
	_box(g,face,"waymark",rack+Vector3(0,.59,.466),Vector3(.51,.25,.069))
	var head := Vector3(-active*.58,deck+.445,-size.z*.155)
	for side: float in [-.232,.232]:
		var x := head.x+size.x*side
		g.rod("chase_steel",face+Vector3(x,deck-.08,-size.z*.236),
			face+Vector3(x,head.y-.18,head.z-.108),.182)
	_headboard(g,face+head,
		"下層轉乘  ·  LINK" if seed%2==0 else "浮橋聯絡  ·  LINK",Color("acd6d8"),size.x*.72)

static func _pump_house(g: SET, face: Vector3, size: Vector3, bank: float, seed: int) -> void:
	var plant := size.x*.123*bank
	var rear := -size.z+.27
	var stacked := seed%3!=1
	var rows := 2 if stacked else 1
	for tier in rows:
		var at := Vector3(-plant*1.91,size.y*(.29+.40*float(tier) if stacked else .473),rear+.75)
		var height := size.y*(.36 if stacked else .73)
		_box(g,face,"plant_sill",at,Vector3(size.x*.475,height,1.67))
		_box(g,face,"signal_steel",at+Vector3.BACK*.85,Vector3(size.x*.412,height*.854,.17))
		var slats := 7 if stacked else 11
		for vane in slats:
			var y := (float(vane)+.5-float(slats)*.50)*height*.846/float(slats)
			_box(g,face,"tin_gray",at+Vector3(0,y,.975),
				Vector3(size.x*.379,.18,.39))
		_box(g,face,"waymark",at+Vector3(size.x*.205*bank,-height*.40,.872),Vector3(.27,.092,.081))
	var mains := PIPES.for_section(g.root) as PIPES
	for line in 2:
		var x := size.x*bank*(.112+.221*float(line))
		var y := size.y*(.54+.18*float(line))
		var z := -size.z*(.29+.106*float(line))
		var diameter := .82 if line==0 else 1.14
		var run := PackedVector3Array([Vector3(x,-.43,z),Vector3(x,y,z),
			Vector3(x,y,rear-.40)])
		mains.add_pipe(run,Transform3D(Basis.IDENTITY,face),g.surfaces.tower_bronze,diameter)
		_box(g,face,"plant_sill",Vector3(x,.18,z),Vector3(diameter+.48,.43,diameter+.47))
		for rise: float in [.96,y*.60]:
			_box(g,face,"chase_steel",Vector3(x,rise,z),Vector3(diameter+.28,.24,diameter+.22))
			g.rod("signal_steel",face+Vector3(x,rise,z-.08),face+Vector3(x,rise,rear-.24),.28)
		_box(g,face,"plant_sill",Vector3(x,y,rear+.21),Vector3(diameter+.43,diameter+.41,.52))
	_box(g,face,"tower_slate",Vector3(plant,size.y-.94,-size.z*.58),Vector3(size.x*.47,1.02,size.z*.69))
	_headboard(g,face+Vector3(-plant*.51,size.y-.61,-.081),"回流機房  ·  PUMPS",Color("a9c4d0"),size.x*.79)

static func _workshop(g: SET, face: Vector3, size: Vector3, bank: float, seed: int) -> void:
	var bay := Vector3(size.x*.109*bank,3.17,-size.z+.55)
	var gate := size.x*.59
	_box(g,face,"tower_bronze",bay,Vector3(gate+.53,6.37,1.34))
	_box(g,face,"signal_steel",bay+Vector3.BACK*.69,Vector3(gate,5.82,.21))
	for blade in 13:
		_box(g,face,"plant_sill",bay+Vector3(0,-2.56+float(blade)*.426,.847),Vector3(gate-.31,.31,.236))
	var service := Vector3(-size.x*.342*bank,2.17,-size.z+.632)
	_window(g,face,service,Vector2(size.x*.196,3.35),"passage_glass_amber")
	var shade := face+Vector3(0,6.66,-size.z*.53)
	var canopy := Transform3D(Basis(Vector3.RIGHT,.19),shade)
	g.piece(g.box_mesh,"tin_red_roof" if seed%2==0 else "roof_zinc",canopy.origin,
		Vector3(size.x*.87,.345,size.z*.82),canopy.basis)
	for side: float in [-1.0,1.0]:
		var lug := face+Vector3(side*size.x*.363,6.21,-size.z*.18)
		g.rod("tower_bronze",lug,face+Vector3(side*size.x*.363,4.81,-size.z+.04),.31)
	var store := Vector3(-size.x*.344*bank,.61,-size.z*.348)
	_box(g,face,"plant_oxide",store,Vector3(1.86,.88,1.28))
	_box(g,face,"roof_flashing",store+Vector3.UP*.485,Vector3(1.96,.116,1.39))
	_box(g,face,"chase_steel",store+Vector3(0,-.46,.05),Vector3(2.10,.21,1.56))
	var head := Vector3(bank*size.x*.10,7.48,-size.z*.156)
	for side: float in [-.218,.218]:
		var x := head.x+size.x*side
		g.rod("signal_steel",face+Vector3(x,6.46,-size.z*.30),
			face+Vector3(x,7.31,head.z-.095),.164)
	_headboard(g,face+head,
		"夜班修造" if seed%2==0 else "港區維修",Color("efc399"),size.x*.62)
	_window(g,face,Vector3(size.x*-.31*bank,size.y-.97,-size.z+.46),
		Vector2(size.x*.21,1.06),"upper_glass_amber")

static func _window(g: SET, face: Vector3, at: Vector3, size: Vector2, finish: String) -> void:
	_box(g,face,"chase_steel",at,Vector3(size.x+.22,size.y+.19,.28))
	g.piece(g.pane_mesh,finish,face+at+Vector3.BACK*.152,Vector3(size.x,size.y,1))
	_box(g,face,"plant_sill",at-Vector3.UP*(size.y*.50+.026)+Vector3.BACK*.16,Vector3(size.x+.24,.16,.45))

static func _headboard(g: SET, at: Vector3, title: String, tint: Color, width: float) -> void:
	g.box("signal_steel",at,Vector3(width,.63,.27))
	STREET_SIGNS.place_face(g,Transform3D(Basis.IDENTITY,at),Vector3(0,.01,.145),Vector2(width-.12,.54),"s",roundi(absf(at.x+at.z)))

static func _box(g: SET, face: Vector3, finish: String, at: Vector3, dimensions: Vector3) -> void:
	g.box(finish,face+at,dimensions)
