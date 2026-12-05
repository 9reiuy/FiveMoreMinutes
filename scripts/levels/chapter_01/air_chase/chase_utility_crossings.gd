extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const TOWERS := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const DISTRICT_LIGHT := preload("res://scripts/levels/chapter_01/air_chase/chase_district_lighting.gd")

enum Use { WATER, POWER, VENTILATION }

# Index of the parcel on each bank, west and east addresses, height, utility carried.
const SITES := {
	0:[1,61.08,66.08,-18.23,Use.POWER],
	1:[0,21.00,25.84,-18.72,Use.WATER],
	2:[0,9.35,14.35,-18.23,Use.VENTILATION],
	3:[1,58.50,50.00,-18.48,Use.POWER],
	5:[0,12.58,20.15,-18.72,Use.VENTILATION],
	6:[0,9.73,10.65,-19.05,Use.POWER],
	7:[1,51.35,59.65,-18.72,Use.WATER],
	10:[1,61.80,64.65,-18.72,Use.WATER],
	11:[0,8.31,7.75,-18.23,Use.POWER],
	12:[0,9.86,11.86,-18.48,Use.WATER],
}

static func endpoints(west: Array[TOWERS.Parcel], east: Array[TOWERS.Parcel], sector: int) -> PackedVector3Array:
	var spec: Array = SITES[sector]
	var first := sector*ROUTE.SECTOR_LENGTH
	return PackedVector3Array([
		west[spec[0]].bridge_end(first+float(spec[1]),spec[3],2.92,.38),
		east[spec[0]].bridge_end(first+float(spec[2]),spec[3],2.92,.38),
	])

static func build(g: SET, west: Array[TOWERS.Parcel], east: Array[TOWERS.Parcel], sector: int) -> void:
	var ends := endpoints(west,east,sector)
	var direction := ends[0].direction_to(ends[1])
	var pose := Transform3D(Basis(direction,Vector3.UP,direction.cross(Vector3.UP)),ends[0].lerp(ends[1],.50))
	var length := ends[0].distance_to(ends[1])
	var use: int = SITES[sector][4]
	for side: float in [-1.0,1.0]:
		var x := side*(length*.50-.14)
		# The receivers overlap the podium core. The pipe and cable ends enter through them.
		_part(g,pose,"tower_slate",Vector3(x,-.011,0),Vector3(1.63,2.48,2.28))
		_part(g,pose,"signal_steel",Vector3(x-side*.821,0,0),Vector3(.24,2.29,2.17))
		_part(g,pose,"plant_sill",Vector3(x-side*.62,-.89,.95),Vector3(.58,.28,.31))
	match use:
		Use.WATER:
			_water(g,pose,length)
		Use.POWER:
			_power(g,pose,length,sector)
		Use.VENTILATION:
			_ventilation(g,pose,length)
	_spill(g,pose,length,sector,use)

static func _water(g: SET, pose: Transform3D, length: float) -> void:
	var half := length*.50
	var supports := [-.39,-.183,.11,.37]
	for pipe: Vector3 in [Vector3(1.23,.30,.34),Vector3(.73,-.64,-.43)]:
		var at := Vector3(0,pipe.y,pipe.z)
		g.rod("tower_bronze",pose*(at-Vector3.RIGHT*half),pose*(at+Vector3.RIGHT*half),pipe.x)
		for joint: float in supports:
			var collar := at+Vector3.RIGHT*(joint*length)
			g.rod("plant_sill",pose*(collar-Vector3.RIGHT*.19),pose*(collar+Vector3.RIGHT*.19),pipe.x+.22)
			var hanger := Vector3(collar.x,1.09,collar.z)
			g.rod("signal_steel",pose*(collar+Vector3.UP*pipe.x*.49),pose*hanger,.222)
	_part(g,pose,"chase_steel",Vector3(0,-1.11,-.08),Vector3(length,.29,1.81))
	for brace: float in supports:
		var x := brace*length
		_part(g,pose,"signal_steel",Vector3(x,1.09,-.12),Vector3(.47,.23,2.09))
		for side: float in [-1.0,1.0]:
			var heel := Vector3(x-.79,-1.08,side*.76)
			var pin := Vector3(x,1.08,side*.91)
			g.rod("chase_steel",pose*heel,pose*pin,.20)

static func _power(g: SET, pose: Transform3D, length: float, sector: int) -> void:
	var bays := clampi(roundi(length/4.8),7,13)
	var pitch := length/float(bays)
	var inner := length*.50
	_part(g,pose,"signal_steel",Vector3(0,-.70,0),Vector3(length,.21,1.27))
	for cable: float in [-.41,-.18,.05,.28,.50]:
		g.rod("plant_oxide",pose*Vector3(-inner,-.51,cable),pose*Vector3(inner,-.51,cable),.185)
	for side: float in [-1.0,1.0]:
		var edge := side*.97
		for y: float in [-1.12,1.10]:
			_part(g,pose,"chase_steel",Vector3(0,y,edge),Vector3(length,.29,.26))
		for bay in bays:
			var a := -inner+float(bay)*pitch
			var b := a+pitch
			var incline := (bay+sector)%2==0
			g.rod("tower_bronze",pose*Vector3(a if incline else b,-1.07,edge),
				pose*Vector3(b if incline else a,1.06,edge),.237)
			_part(g,pose,"signal_steel",Vector3(a,0,edge),Vector3(.23,2.23,.20))
			if (bay+sector)%3!=1:
				_part(g,pose,"waymark",Vector3(a+pitch*.50,-1.11,edge+side*.149),Vector3(pitch*.46,.099,.043))
	for fraction: float in [-.427,-.185,.072,.315]:
		_part(g,pose,"plant_sill",Vector3(length*fraction,-.881,0),Vector3(.34,.29,2.23))

static func _ventilation(g: SET, pose: Transform3D, length: float) -> void:
	_part(g,pose,"chase_steel",Vector3(0,-.83,.018),Vector3(length,.54,1.96))
	_part(g,pose,"tower_bronze",Vector3(0,.16,-.05),Vector3(length,1.49,1.83))
	_part(g,pose,"roof_flashing",Vector3(0,.93,-.05),Vector3(length,.165,1.92))
	var groups := maxi(5,roundi(length/5.57))
	var pitch := length/float(groups)
	for group in groups:
		var x := pitch*(float(group)+.50-float(groups)*.50)
		_part(g,pose,"signal_steel",Vector3(x+pitch*.50,.14,0),Vector3(.19,1.69,2.09))
		_part(g,pose,"plant_oxide",Vector3(x,.219,.884),Vector3(pitch*.74,1.08,.14))
		for slat in 4:
			var at := Vector3(x,.218+(float(slat)-1.5)*.225,.984)
			g.piece(g.box_mesh,"signal_steel",pose*at,Vector3(pitch*.68,.079,.183),pose.basis*Basis(Vector3.RIGHT,-.43))
		if group%2==0:
			_part(g,pose,"service_lens",Vector3(x,-.92,1.011),Vector3(pitch*.19,.086,.073))

static func _spill(g: SET, pose: Transform3D, length: float, sector: int, use: int) -> void:
	var side := -1.0 if sector%2==0 else 1.0
	var x := length*side*(.271 if use==Use.WATER else .179)
	var bracket := Vector3(x,-.99,-.54)
	_part(g,pose,"signal_steel",bracket,Vector3(.71,.29,.89))
	_part(g,pose,"waymark",bracket+Vector3(0,-.149,-.082),Vector3(.58,.083,.66))
	var at := pose*(bracket+Vector3(0,-.25,-.324))
	var downstream := -at.z+24.0
	var target := Vector3(ROUTE.market_axis(downstream,true),at.y-10.2,-downstream)
	var colors := DISTRICT_LIGHT.look(sector)
	var tint: Color = colors["structure_tint"]
	var lamp := LIGHTING._wash(g.root,"UtilityCrossingLamp",at,target,tint,27.5,37.0,34.0,1.12)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 158.0
	lamp.distance_fade_length = 46.0

static func _part(g: SET, pose: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,pose*at,size,pose.basis)
