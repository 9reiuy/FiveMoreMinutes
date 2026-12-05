extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")

enum Use { DISPATCH, FREIGHT, SERVICE }

# Sector, bank and parcel. Span is measured along the canyon-facing wall, in frontage fractions.
const PLANS := {
	Vector3i(1,1,1): [Vector2(-.386,.095),Use.DISPATCH,"東岸航空調度",-.91],
	Vector3i(2,-1,0): [Vector2(-.329,-.063),Use.FREIGHT,"搬入窓口"],
	Vector3i(4,-1,1): [Vector2(-.086,.069),Use.FREIGHT,"收發貨物"],
	Vector3i(5,-1,0): [Vector2(-.028,.244),Use.SERVICE,"PRESSURE 06"],
	Vector3i(6,-1,1): [Vector2(-.134,.148),Use.DISPATCH,"港區聯絡所"],
	Vector3i(7,-1,1): [Vector2(.167,.406),Use.FREIGHT,"深層交貨"],
	Vector3i(9,1,1): [Vector2(.109,.391),Use.FREIGHT,"HALLE 10"],
	Vector3i(11,-1,0): [Vector2(.111,.385),Use.SERVICE,"ACCESO TÉCNICO"],
	Vector3i(12,-1,0): [Vector2(-.340,-.109),Use.DISPATCH,"NORD QUAI"],
	Vector3i(13,1,1): [Vector2(.177,.384),Use.SERVICE,"環線機務"],
}
const BAND := Vector2(-14.86,-9.66)
const DEPTH := 3.15
const TINTS := [Color("a9d0e5"),Color("ffb37c"),Color("82bacc")]
const INKS := [Color("d4eff7"),Color("ffe5ba"),Color("c8e1dd")]

static func elevation(plan: Array) -> Vector2:
	return BAND+Vector2.ONE*float(plan[3]) if plan.size()>3 else BAND

static func build(g: SET, frame: Transform3D, width: float, sector: int, use: int, name: String) -> void:
	var gallery := Node3D.new()
	gallery.name = "PodiumGalleryWest" if frame.basis.z.x>0 else "PodiumGalleryEast"
	gallery.transform = frame
	g.root.add_child(gallery)
	var parts := SET.new(gallery,g.surfaces)
	var height := BAND.y-BAND.x
	var header := height-.56
	var lens := "waymark" if use==Use.SERVICE else "service_lens"
	parts.box("tower_slate",Vector3(0,.271,-DEPTH*.50),Vector3(width,.55,DEPTH+.12))
	parts.box("gallery_tread",Vector3(0,.564,-DEPTH*.50),Vector3(width-.16,.06,DEPTH-.10))
	parts.box("chase_steel",Vector3(0,height-.17,-DEPTH*.50),Vector3(width,.34,DEPTH+.14))
	parts.box("tower_bronze",Vector3(0,header,-.24),Vector3(width+.21,.96,.94))
	parts.box("roof_flashing",Vector3(0,header+.49,.06),Vector3(width+.21,.10,.47))
	parts.box("tower_bronze",Vector3(0,.28,.071),Vector3(width+.11,.35,.42))
	for side: float in [-1.0,1.0]:
		var x := side*(width*.50-.22)
		parts.box("tower_slate",Vector3(x,height*.45,-.22),Vector3(.44,height*.91,.86))
		parts.box("plant_sill",Vector3(x,.47,.106),Vector3(.51,.16,.34))
	var title_width := minf(4.86,width*.43)
	var sign_x := -width*.50+title_width*.50+.42
	parts.box("signal_steel",Vector3(sign_x,header+.025,.235),Vector3(title_width,.61,.12))
	STREET_SIGNS.place_face(parts,Transform3D(Basis.IDENTITY,Vector3(sign_x,header+.025,.302)),Vector3.ZERO,Vector2(title_width-.14,.52),"s",int(use)+sector)
	var sign_limit := sign_x+title_width*.5
	var lamp_span := width*.50-sign_limit-.44
	var x := sign_limit+.39
	# Spliced backlit panels leave room for the maintenance latches between inserts.
	var steps := maxi(2,roundi(lamp_span/1.50))
	var pitch := lamp_span/float(steps)
	for step in steps:
		var span := pitch*(.72 if (step+sector)%3==1 else .88)
		var at := Vector3(x+float(step)*pitch+span*.50,header+.017,.25)
		parts.box("signal_steel",at,Vector3(span+.08,.62,.18))
		parts.box(lens,at+Vector3(0,.103,.091),Vector3(span*.93,.209,.038))
		if (step+sector)%3!=2:
			parts.box("cold_window",at+Vector3(-span*.121,-.132,.092),Vector3(span*.68,.104,.032))
	match use:
		Use.DISPATCH:
			_dispatch(parts,width,sector)
		Use.FREIGHT:
			_loading(parts,width,sector)
		Use.SERVICE:
			_service(parts,width)
	var fixture := Vector3(width*.235,header-.49,-.45)
	parts.box("signal_steel",fixture,Vector3(1.31,.20,.69))
	parts.box(lens,fixture+Vector3(0,-.106,.1),Vector3(1.07,.071,.42))
	var color: Color = TINTS[use]
	var pool := LIGHTING._wash(gallery,"LowerGalleryLight",fixture+Vector3(0,-.163,.029),
		Vector3(fixture.x-width*.12,1.44,-1.77),color,20.0 if use==Use.FREIGHT else 16.0,17.8,53.0,.81)
	pool.distance_fade_enabled = true
	pool.distance_fade_begin = 143.0
	pool.distance_fade_length = 44.0
	if width>=6.60:
		var shoe := Vector3(-width*.29,.42,.245)
		parts.box("chase_steel",shoe,Vector3(1.41,.31,.46))
		parts.box(lens,shoe+Vector3(0,-.166,.127),Vector3(1.13,.046,.20))
		var throw := LIGHTING._wash(gallery,"PodiumWallWash",shoe+Vector3(0,-.204,.197),
			shoe+Vector3(width*.42,-5.95,.62),color,28.6 if use==Use.FREIGHT else 25.2,23.5,41.0,1.07)
		throw.distance_fade_enabled = true
		throw.distance_fade_begin = 149.0
		throw.distance_fade_length = 43.0
	parts.flush()

static func _dispatch(g: SET, width: float, sector: int) -> void:
	var count := 4 if width>14.5 else 3
	var pitch := (width-.88)/float(count)
	for bay in count:
		var x := (float(bay)+.5-float(count)*.50)*pitch
		var muted := (bay+sector)%4==2
		var span := pitch-.35
		g.box("plant_oxide",Vector3(x,1.06,-.92),Vector3(span,.85,.66))
		g.box("tower_bronze",Vector3(x,.95,-.52),Vector3(span+.06,.61,.22))
		var tint := "arcade_glass_ice" if muted else ("plant_glass" if bay%2==0 else "arcade_glass_amber")
		g.piece(g.pane_mesh,tint,Vector3(x,2.70,-.795),Vector3(span,2.66,1.0))
		g.box("chase_steel",Vector3(x+pitch*.50,2.62,-.72),Vector3(.28,2.98,.73))
		g.box("plant_sill",Vector3(x,2.17,-.671),Vector3(span,.129,.144))
		g.box("signal_steel",Vector3(x,3.98,-.591),Vector3(span,.21,.26))
		if muted:
			g.box("tin_gray",Vector3(x+span*.269,2.44,-.565),Vector3(span*.42,2.41,.19))

static func _loading(g: SET, width: float, sector: int) -> void:
	var count := 3 if width>12.5 else 2
	var pitch := (width-.98)/float(count)
	for bay in count:
		var x := (float(bay)+.5-float(count)*.50)*pitch
		var open := (sector+bay)%3!=1
		var level := 2.91 if open else .97
		var span := pitch-.67
		g.box("chase_steel",Vector3(x-pitch*.5,2.32,-.18),Vector3(.334,3.52,.56))
		g.box("tin_gray",Vector3(x,(4.12+level)*.50,-.43),Vector3(span,4.12-level,.22))
		g.box("plant_sill",Vector3(x,level,-.248),Vector3(span,.16,.17))
		if open:
			g.box("market_crate",Vector3(x+span*.24,1.06,-1.93),Vector3(1.22,.94,.83))
			g.box("plant_enamel",Vector3(x-span*.19,.93,-2.43),Vector3(1.06,.68,.81))
			g.box("tower_bronze",Vector3(x,1.35,-.10),Vector3(span-.05,.115,.15))
			g.box("plant_sill",Vector3(x-span*.16,3.30,-2.09),Vector3(span*.61,.16,.40))
			g.box("service_lens",Vector3(x-span*.16,3.216,-2.09),Vector3(span*.49,.054,.24))

static func _service(g: SET, width: float) -> void:
	var clear := width-1.04
	var cartridges := maxi(2,roundi(clear/2.18))
	var pitch := clear/float(cartridges)
	g.rod("plant_oxide",Vector3(-clear*.49,1.10,-1.64),Vector3(clear*.49,1.10,-1.64),.52)
	for bay in cartridges:
		var x := (float(bay)+.5-float(cartridges)*.50)*pitch
		g.box("tower_bronze",Vector3(x,2.34,-1.16),Vector3(pitch-.17,2.42,.34))
		g.box("signal_steel",Vector3(x,2.41,-.96),Vector3(pitch-.36,1.97,.10))
		for fin in 5:
			var y := 1.60+float(fin)*.329
			g.piece(g.box_mesh,"plant_sill",Vector3(x,y,-.838),Vector3(pitch-.46,.109,.31),
				Basis(Vector3.RIGHT,-.45))
		g.box("plant_enamel",Vector3(x,1.10,-1.64),Vector3(.236,.71,.81))
		if bay%3!=1:
			g.box("waymark",Vector3(x,3.65,-.951),Vector3(pitch*.54,.105,.071))
