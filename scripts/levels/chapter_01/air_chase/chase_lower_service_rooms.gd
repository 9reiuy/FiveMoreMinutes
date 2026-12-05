extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")

enum Use { PUMPS, FREIGHT, EXHAUST, SWITCHGEAR }
const BANDS := [Vector2(-23.72,-17.28),Vector2(-24.60,-19.22),Vector2(-24.82,-20.67),Vector2(-22.86,-18.04)]
const DEPTHS := [5.08,5.48,4.67,4.29]
const LIGHTS := [Color("a2c1d4"),Color("efb57d"),Color("a9cbd7"),Color("dbad8a")]

# Sector, bank, parcel. Elevation band, frontage centre fraction, opening width, equipment.
const SITES := {
	Vector3i(0,-1,1):[0,0.0,10.2,Use.SWITCHGEAR],
	Vector3i(1,1,0):[0,.10,12.4,Use.PUMPS],
	Vector3i(2,-1,0):[2,.19,10.2,Use.SWITCHGEAR],
	Vector3i(2,-1,1):[0,0.0,12.4,Use.FREIGHT],
	Vector3i(3,1,1):[0,-.10,12.4,Use.EXHAUST],
	Vector3i(4,-1,0):[1,.10,8.2,Use.FREIGHT],
	Vector3i(4,1,0):[0,-.286,6.6,Use.SWITCHGEAR],
	Vector3i(5,-1,0):[0,.19,12.4,Use.EXHAUST],
	Vector3i(5,1,0):[0,.10,12.4,Use.SWITCHGEAR],
	Vector3i(6,-1,0):[3,.19,6.6,Use.PUMPS],
	Vector3i(6,1,0):[3,.10,12.4,Use.FREIGHT],
	Vector3i(7,-1,1):[0,0.0,12.4,Use.PUMPS],
	Vector3i(7,1,0):[1,.19,10.2,Use.EXHAUST],
	Vector3i(8,1,0):[1,.10,12.4,Use.SWITCHGEAR],
	Vector3i(9,-1,1):[0,0.0,12.4,Use.SWITCHGEAR],
	Vector3i(9,1,1):[1,-.19,8.2,Use.EXHAUST],
	Vector3i(10,-1,1):[3,-.10,12.4,Use.FREIGHT],
	Vector3i(11,-1,0):[0,.19,5.4,Use.SWITCHGEAR],
	Vector3i(11,1,0):[2,-.286,6.6,Use.PUMPS],
	Vector3i(12,-1,0):[1,.19,10.2,Use.EXHAUST],
	Vector3i(12,1,0):[1,.10,12.4,Use.FREIGHT],
	Vector3i(13,-1,0):[2,.286,6.6,Use.SWITCHGEAR],
	Vector3i(13,1,0):[1,0.0,12.4,Use.PUMPS],
}

static func build(g: SET, frame: Transform3D, width: float, height: float, use: int) -> SpotLight3D:
	var depth: float = DEPTHS[use]
	var edge := width*.50-.26
	_part(g,frame,"gallery_tread",Vector3(0,.079,-depth*.48),Vector3(width-.20,.138,depth-.04))
	_part(g,frame,"tower_bronze",Vector3(0,.04,.041),Vector3(width+.16,.27,.47))
	_part(g,frame,"signal_steel",Vector3(0,height-.31,-.061),Vector3(width+.14,.44,.66))
	_part(g,frame,"chase_steel",Vector3(0,height-.58,-depth*.48),Vector3(.28,.49,depth+.06))
	for side: float in [-1.0,1.0]:
		var x := edge*side
		_part(g,frame,"tower_bronze",Vector3(x,height*.5,-.07),Vector3(.44,height-.17,.54))
		_part(g,frame,"plant_sill",Vector3(x,.23,.094),Vector3(.55,.31,.59))
		var from := Vector3(x,height-.22,-.23)
		var to := Vector3(x-side*1.17,height-1.37,-.39)
		g.rod("chase_steel",frame*from,frame*to,.23)
		# The jamb also carries the short, protected conduit to the service lamp.
		_part(g,frame,"chase_steel",Vector3(x-side*.32,height*.62,-.238),Vector3(.16,height*.67,.21))
	var end := edge if use!=Use.FREIGHT else -width*.08
	g.rail(frame*Vector3(-edge,.15,-.23),frame*Vector3(end,.15,-.23),maxi(2,ceili((end+edge)/2.5)))
	match use:
		Use.PUMPS:
			_pumps(g,frame,width,height,depth)
		Use.FREIGHT:
			_freight(g,frame,width,height,depth)
		Use.EXHAUST:
			_extract(g,frame,width,height,depth)
		Use.SWITCHGEAR:
			_switchgear(g,frame,width,height,depth)
	return _lamp(g,frame,width,height,depth,use)

static func _pumps(g: SET, frame: Transform3D, width: float, height: float, depth: float) -> void:
	var line := Vector3(0,1.46,-depth*.42)
	var end := Vector3(width*.50+.13,0,0)
	g.rod("tower_bronze",frame*(line-end),frame*(line+end),1.04)
	var network := PIPES.for_section(g.root) as PIPES
	# The return is reachable from the sill and loops into both ends of the pump header.
	var terminal := Vector3.RIGHT*width*.392
	var stand := Vector3.BACK*(.98-line.z)
	network.add_pipe(PackedVector3Array([line-terminal,line-terminal+stand,line+terminal+stand,line+terminal]),
		frame,g.surfaces.tower_bronze,.79)
	for flank: float in [-1.0,1.0]:
		var at := Vector3(flank*width*.29,line.y,.98)
		var bearing := Vector3(flank*(width*.50-.31),.29,-.24)
		g.rod("plant_sill",frame*(at-Vector3.RIGHT*.162),frame*(at+Vector3.RIGHT*.162),1.01)
		g.rod("chase_steel",frame*bearing,frame*(at-Vector3.UP*.38),.29)
	for fraction: float in [-.30,.08,.30]:
		var x := width*fraction
		var start := line+Vector3.RIGHT*x
		var head := Vector3(x,height*(.69 if fraction>.0 else .76),line.z)
		var end_feed := Vector3(x,head.y,-depth-.18)
		var bore := .66 if fraction>.25 else .88
		network.add_pipe(PackedVector3Array([start,head,end_feed]),frame,g.surfaces.chase_steel,bore)
		g.rod("plant_sill",frame*(start+Vector3.LEFT*.15),frame*(start+Vector3.RIGHT*.15),1.24)
		g.rod("tower_bronze",frame*(end_feed+Vector3.BACK*.19),frame*(end_feed+Vector3.BACK*.61),bore+.37)
		_part(g,frame,"tower_sandstone",Vector3(x,.33,line.z),Vector3(1.36,.54,1.55))
		_part(g,frame,"plant_sill",Vector3(x,.755,line.z),Vector3(.235,.39,1.14))
		var check := start+Vector3(0,.60,.53)
		g.rod("signal_steel",frame*(check+Vector3.FORWARD*.27),frame*check,.66)
		g.rod("plant_oxide",frame*check,frame*(check+Vector3.BACK*.10),.79)
		_part(g,frame,"service_lens",check+Vector3(.12,.15,.11),Vector3(.17,.072,.03))
	var cable := Vector3(0,height-.93,-depth+.24)
	_part(g,frame,"plant_sill",cable,Vector3(width-.28,.16,.28))

static func _freight(g: SET, frame: Transform3D, width: float, height: float, depth: float) -> void:
	var x := width*.127
	var opening := width*.59
	var loft := height*.28
	var z := -depth*.67
	# The cage runs in full-height rails beneath a hoist beam that bears on both walls.
	_part(g,frame,"tower_bronze",Vector3(0,height-.70,z),Vector3(width,.41,.68))
	_part(g,frame,"signal_steel",Vector3(x,loft-.076,z),Vector3(opening+.26,.31,2.24))
	_part(g,frame,"gallery_tread",Vector3(x,loft+.099,z),Vector3(opening,.055,2.08))
	_part(g,frame,"plant_sill",Vector3(x,loft+.83,z-1.05),Vector3(opening-.03,1.42,.21))
	var landing := Vector2(z+1.026,1.13)
	var center := Vector3(x,loft-.074,(landing.x+landing.y)*.50)
	var span := landing.y-landing.x
	_part(g,frame,"chase_steel",center,Vector3(opening+.12,.26,span))
	_part(g,frame,"gallery_tread",center+Vector3.UP*.172,Vector3(opening,.052,span))
	_part(g,frame,"tower_bronze",Vector3(x,loft-.105,landing.y+.043),Vector3(opening+.11,.281,.185))
	for flank: float in [-1.0,1.0]:
		var at := x+flank*(opening*.50-.18)
		g.rod("chase_steel",frame*Vector3(at,.067,-1.01),frame*Vector3(at,loft-.24,.95),.215)
		g.rail(frame*Vector3(at,loft+.116,.20),frame*Vector3(at,loft+.116,1.05),1)
		_part(g,frame,"service_lens",Vector3(at,loft-.094,landing.y+.142),Vector3(.34,.078,.058))
	for side: float in [-1.0,1.0]:
		var at := x+side*opening*.52
		_part(g,frame,"chase_steel",Vector3(at,height*.48,z+.70),Vector3(.26,height*.91,.30))
		_part(g,frame,"plant_sill",Vector3(at+.108,height*.48,z+.467),Vector3(.073,height*.89,.16))
		_part(g,frame,"plant_oxide",Vector3(at,loft+.41,z+.96),Vector3(.54,.71,.31))
		g.rod("chase_steel",frame*Vector3(at,loft+.52,z+.12),frame*Vector3(at,height-.72,z+.12),.10)
	var cab := Vector3(x-opening*.17,loft+.63,z-.49)
	_part(g,frame,"market_crate",cab,Vector3(opening*.38,1.07,.95))
	_part(g,frame,"tower_bronze",cab+Vector3.BACK*.50,Vector3(opening*.38,.16,.087))
	var gate := Vector3(-width*.322,(height-.76)*.50,-depth+.241)
	_part(g,frame,"plant_oxide",gate,Vector3(width*.237,height-.79,.32))
	_part(g,frame,"tin_gray",gate+Vector3.BACK*.192,Vector3(width*.204,height-1.06,.11))
	_part(g,frame,"service_lens",gate+Vector3(0,.27*(height-.7),.26),Vector3(width*.132,.11,.09))

static func _extract(g: SET, frame: Transform3D, width: float, height: float, depth: float) -> void:
	var diameter := minf(width*.29,height*.64)
	var y := height*.487
	var seat := -depth*.61
	var housing := seat+depth+.14
	_part(g,frame,"signal_steel",Vector3(-width*.115,y,seat-housing*.50),Vector3(width*.72,height*.75,housing))
	for fraction: float in [-.285,.062]:
		var at := Vector3(width*fraction,y+.061,seat)
		g.rod("chase_steel",frame*(at+Vector3.FORWARD),frame*(at+Vector3.BACK*.39),diameter+.35)
		g.rod("black",frame*(at+Vector3.BACK*.37),frame*(at+Vector3.BACK*.466),diameter-.077)
		g.rod("plant_sill",frame*(at+Vector3.BACK*.46),frame*(at+Vector3.BACK*.57),diameter*.198)
		for blade in 6:
			var spin := Basis(Vector3.BACK,float(blade)*TAU/6.0+.22)
			var arm := spin*Vector3(0,diameter*.244,.501)
			var tilt := spin*Basis(Vector3.BACK,.35)
			g.piece(g.box_mesh,"tower_bronze",frame*(at+arm),Vector3(diameter*.150,diameter*.355,.098),frame.basis*tilt)
		g.rod("signal_steel",frame*(at+Vector3.BACK*.55-Vector3.RIGHT*diameter*.42),
			frame*(at+Vector3.BACK*.55+Vector3.RIGHT*diameter*.42),.105)
	var outlet := Vector3(width*.35,height*.47,.75)
	var duct_depth := depth+.81
	_part(g,frame,"plant_sill",outlet-Vector3.BACK*duct_depth*.50,Vector3(width*.202,height*.72,duct_depth))
	_part(g,frame,"plant_oxide",outlet,Vector3(width*.189,height*.65,.14))
	_part(g,frame,"roof_flashing",outlet+Vector3(0,height*.361,-.33),Vector3(width*.218,.091,.87))
	g.rod("chase_steel",frame*(outlet+Vector3(height*.024,-height*.41,-.96)),
		frame*(outlet+Vector3(0,-height*.348,-.08)),.225)
	for slat in 7:
		var at := outlet+Vector3(0,(float(slat)-3.0)*height*.081,.11)
		g.piece(g.box_mesh,"chase_steel",frame*at,Vector3(width*.167,.11,.31),frame.basis*Basis(Vector3.RIGHT,-.38))

static func _switchgear(g: SET, frame: Transform3D, width: float, height: float, depth: float) -> void:
	var count := 3 if width<8.0 else 4
	var pitch := (width-1.10)/float(count)
	var z := -depth+.68
	for cabinet in count:
		var x := (float(cabinet)+.50-float(count)*.50)*pitch
		var top := (height-.80)*(1.0 if cabinet%3!=1 else .80)
		var tone := "plant_enamel" if cabinet==count-1 else "plant_oxide"
		_part(g,frame,"tower_slate",Vector3(x,.28,z),Vector3(pitch,.41,1.18))
		_part(g,frame,tone,Vector3(x,(top+.49)*.50,z),Vector3(pitch-.17,top-.49,.95))
		_part(g,frame,"signal_steel",Vector3(x,top*.68,z+.49),Vector3(pitch-.48,top*.25,.14))
		_part(g,frame,"cold_window",Vector3(x-pitch*.161,top*.708,z+.57),Vector3(pitch*.32,.151,.054))
		_part(g,frame,"service_lens",Vector3(x+pitch*.22,top*.708,z+.57),Vector3(.13,.099,.054))
		var riser := Vector3(x-pitch*.24,top,z-.31)
		g.rod("chase_steel",frame*riser,frame*(riser+Vector3.UP*(height-top-.47)),.18)
		for vent in 4:
			_part(g,frame,"plant_sill",Vector3(x,.84+float(vent)*.189,z+.48),Vector3(pitch*.54,.068,.080))
	var tray := Vector3(0,height-.48,-depth+.372)
	_part(g,frame,"chase_steel",tray,Vector3(width+.02,.18,.63))
	for cable: float in [-.19,.16]:
		var a := Vector3(-width*.48,height-.56,-depth+.33+cable)
		var b := Vector3(width*.46,height-.48,-depth+.36+cable)
		var mid := a.lerp(b,.45)+Vector3(0,-.34,.42)
		g.rod("plant_oxide",frame*a,frame*mid,.09)
		g.rod("plant_oxide",frame*mid,frame*b,.09)

static func _lamp(g: SET, frame: Transform3D, width: float, height: float, depth: float, use: int) -> SpotLight3D:
	var cold := use in [Use.PUMPS,Use.EXHAUST]
	var fixture := Vector3(width*(.15 if cold else -.12),height-.57,-.54)
	_part(g,frame,"chase_steel",fixture,Vector3(width*.49,.25,.55))
	var lens := "waymark" if cold else "service_lens"
	_part(g,frame,lens,fixture+Vector3(0,-.137,.02),Vector3(width*.42,.048,.33))
	var light := LIGHTING._wash(g.root,"LowerServiceRoomLamp",frame*(fixture+Vector3.DOWN*.19),
		frame*Vector3(-fixture.x*.81,height*.20,-depth*.68),LIGHTS[use],24.6 if cold else 21.8,15.2,58.0,.58)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 116.0
	light.distance_fade_length = 34.0
	return light

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
