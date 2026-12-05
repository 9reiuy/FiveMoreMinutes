extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")

enum Use { COOLING, DISPATCH, REPAIR }

# District, bank and parcel. The openings start above the street arcade.
const SITES := {
	Vector3i(5,1,1): Use.COOLING,
	Vector3i(9,-1,1): Use.DISPATCH,
	Vector3i(13,1,1): Use.REPAIR,
}
const SECTIONS := [
	Vector3(-3.91,20.35,.57),
	Vector3(-3.78,17.40,.54),
	Vector3(-3.90,19.13,.51),
]

static func opening(edge: float, depth: float, bank: float, start: float, frontage: float, use: Use) -> AABB:
	var section: Vector3 = SECTIONS[use]
	var inset := minf(10.35,frontage*section.z)
	var width := depth*(.575 if use==Use.COOLING else .525)
	var x := edge+bank*(depth*.132+width*.50)
	return AABB(Vector3(x-width*.50,section.x,-start-inset),Vector3(width,section.y-section.x,inset))

static func floor_height(use: Use) -> float:
	return [7.70,5.38,6.83][use]

static func stair_landings(volume: AABB, bank: float) -> PackedVector3Array:
	var face := _face(volume)
	var width := volume.size.x
	return PackedVector3Array([face+Vector3(-bank*width*.406,.15,-1.62),
		face+Vector3(bank*width*.065,floor_height(Use.DISPATCH)+.15,-1.62)])

static func build(g: SET, volume: AABB, bank: float, use: Use) -> void:
	var face := _face(volume)
	var width := volume.size.x
	var height := volume.size.y
	var depth := volume.size.z
	var mid := floor_height(use)
	_box(g,face,"arcade_paving",Vector3(0,.055,-depth*.50),Vector3(width+.13,.16,depth-.03))
	_box(g,face,"tower_bronze",Vector3(0,-.12,-.27),Vector3(width+.52,.43,.81))
	g.rail(face+Vector3(-width*.483,.14,-.26),face+Vector3(width*.483,.14,-.26),ceili(width/2.43))
	_box(g,face,"signal_steel",Vector3(0,height-.52,-.24),Vector3(width+.51,1.07,1.31))
	for side: float in [-1.0,1.0]:
		var end := side*(width*.50+.088)
		_box(g,face,"tower_bronze",Vector3(end,height*.50,-.28),Vector3(.51,height+.18,1.11))
		_box(g,face,"chase_steel",Vector3(end-side*.216,height*.50,.21),Vector3(.13,height-.76,.17))
		g.rod("signal_steel",face+Vector3(end,height-3.11,-.48),
			face+Vector3(end-side*2.71,height-.66,-.48),.54)
	var z_front := 1.52 if use==Use.COOLING else (2.18 if use==Use.DISPATCH else .68)
	var outer := Vector2(0.0,width) if use==Use.COOLING else Vector2(bank*width*.269,width*.49)
	var rear := -depth*.43 if use==Use.COOLING else -depth+.24
	_catwalk(g,face,outer,mid,Vector2(rear,z_front),bank)
	if use!=Use.COOLING:
		var inside := outer.x-bank*(outer.y*.50-.083)
		var rim := face+Vector3(inside,mid+.143,0)
		if use==Use.DISPATCH:
			g.rail(rim+Vector3.BACK*rear,rim+Vector3.BACK*-2.37,2)
			g.rail(rim+Vector3.BACK*-.88,rim+Vector3.BACK*(z_front-.14),2)
		else:
			g.rail(rim+Vector3.BACK*rear,rim+Vector3.BACK*(z_front-.14),ceili((z_front-rear)/2.4))
	_wash(g,face,Vector3(outer.x-bank*outer.y*.22,mid-.17,rear*.64),
		Vector3(bank*width*.06,.94,-depth*.63),Color("f0b67e") if use!=Use.DISPATCH else Color("b3c9de"),true)
	match use:
		Use.COOLING:
			_cooling(g,face,width,depth,height,mid,bank)
		Use.DISPATCH:
			_dispatch(g,face,width,depth,height,mid,bank)
		Use.REPAIR:
			_repair(g,face,width,depth,height,mid,bank)

static func _catwalk(g: SET, face: Vector3, strip: Vector2, y: float, run: Vector2, bank: float) -> void:
	var center := Vector3(strip.x,y,(run.x+run.y)*.50)
	var span := run.y-run.x
	_box(g,face,"gallery_tread",center+Vector3.UP*.049,Vector3(strip.y,.19,span))
	_box(g,face,"signal_steel",Vector3(strip.x,y-.28,run.y-.16),Vector3(strip.y+.13,.53,.38))
	_box(g,face,"tower_bronze",Vector3(strip.x,y-.43,run.y-.414),Vector3(strip.y+.02,.25,.24))
	var a := Vector3(strip.x-strip.y*.50+.09,y+.145,run.y-.098)
	var b := a+Vector3.RIGHT*(strip.y-.18)
	g.rail(face+a,face+b,maxi(2,ceili(strip.y/2.35)))
	if run.y>.05:
		var bearings := [-1.0,1.0] if is_zero_approx(strip.x) else [bank]
		for side: float in bearings:
			var edge := strip.x+side*strip.y*.50
			# These triangular brackets seat behind the opening's masonry jamb.
			var foot := Vector3(edge+side*.43,y-2.24,-.36)
			var tip := Vector3(edge-side*.68,y-.30,run.y-.18)
			g.rod("chase_steel",face+foot,face+tip,.39)
			g.rod("plant_sill",face+foot+Vector3.UP*.59,face+tip,.21)
			_box(g,face,"signal_steel",foot,Vector3(1.06,.83,.68))
			var return_end := a if side<0.0 else b
			g.rail(face+return_end,face+Vector3(return_end.x,y+.145,-.055),2)
	_box(g,face,"waymark",Vector3(strip.x,y-.125,run.y+.037),Vector3(strip.y*.235,.081,.092))

static func _cooling(g: SET, face: Vector3, width: float, depth: float, height: float,
		mid: float, bank: float) -> void:
	var wall := -depth+.92
	_box(g,face,"plant_enamel",Vector3(-bank*width*.241,4.12,wall),Vector3(width*.38,7.54,1.22))
	_box(g,face,"signal_steel",Vector3(-bank*width*.241,.23,wall),Vector3(width*.391,.35,1.30))
	for side: float in [-.114,.114]:
		var turbine := Vector3((-bank*.241+side)*width,3.93,wall+.718)
		var rotor := Basis(Vector3.RIGHT,PI*.50)
		g.piece(g.drum_mesh,"chase_steel",face+turbine,Vector3(2.77,.36,2.77),rotor)
		g.piece(g.drum_mesh,"plant_sill",face+turbine+Vector3.BACK*.219,Vector3(2.23,.22,2.23),rotor)
		for vane in 5:
			var guard := Basis(Vector3.BACK,TAU*float(vane)/5.0)
			var offset := guard*Vector3.UP*.51
			g.piece(g.box_mesh,"tower_bronze",face+turbine+offset+Vector3.BACK*.368,
				Vector3(.19,1.06,.12),guard)
		g.box("plant_oxide",face+turbine+Vector3.BACK*.402,Vector3(.29,.29,.20))
	var pipes := PIPES.for_section(g.root)
	var frame := Transform3D(Basis.IDENTITY,face)
	for run in 3:
		var x := bank*(width*.06+1.68*float(run))
		var line := wall+2.53-float(run)*.56
		var up := height-3.25-float(run)*1.04
		var diameter := 1.28-float(run)*.17
		pipes.add_pipe(PackedVector3Array([Vector3(x,-.39,line),Vector3(x,up,line),
			Vector3(x,up,-depth-.35)]),frame,g.surfaces["chase_steel" if run!=1 else "plant_oxide"],diameter)
		for y: float in [1.27,mid+1.25,up-2.40]:
			_box(g,face,"tower_bronze",Vector3(x,y,line),Vector3(diameter+.33,.25,diameter+.30))
			g.rod("plant_sill",face+Vector3(x,y,line),face+Vector3(x,y,-depth-.17),.18)
	var header := Vector3(-bank*width*.26,mid+4.64,-depth+.58)
	_box(g,face,"signal_steel",header,Vector3(width*.52,2.36,1.79))
	_box(g,face,"plant_sill",header+Vector3(0,-1.03,.91),Vector3(width*.485,.20,.27))
	for section in 4:
		var seam := header+Vector3((float(section)-1.5)*width*.122,0,.953)
		_box(g,face,"tower_bronze",seam,Vector3(.11,2.26,.28))
		_box(g,face,"plant_enamel",seam+Vector3(width*.04,.25,.056),Vector3(width*.061,1.18,.118))
	var return_width := width*.202
	var walk_range := Vector2(-depth+.19,-depth*.43+.15)
	_box(g,face,"gallery_tread",Vector3(bank*width*.397,mid+.049,(walk_range.x+walk_range.y)*.50),
		Vector3(return_width,.19,walk_range.y-walk_range.x))
	var inner := bank*(width*.397-return_width*.50+.085)
	g.rail(face+Vector3(inner,mid+.145,walk_range.x),face+Vector3(inner,mid+.145,walk_range.y),2)
	_box(g,face,"signal_steel",Vector3(0,height-5.11,wall+.63),Vector3(width*.77,.81,2.16))
	_wash(g,face,Vector3(-bank*width*.29,height-5.59,wall+1.27),
		Vector3(bank*width*.16,mid+2.2,wall+2.21),Color("9cc7df"),false)
	_service_door(g,face,Vector3(bank*width*.39,mid,wall-.365),"passage_glass_ice")

static func _dispatch(g: SET, face: Vector3, width: float, depth: float, height: float,
		mid: float, bank: float) -> void:
	var wall := -depth+.67
	var booth := Vector3(bank*width*.288,mid+2.06,-depth*.435)
	var booth_width := width*.354
	_box(g,face,"plant_enamel",booth,Vector3(booth_width,3.81,2.94))
	_box(g,face,"signal_steel",booth+Vector3(0,1.975,.54),Vector3(booth_width+.32,.36,2.16))
	_box(g,face,"tower_bronze",booth+Vector3(0,-1.62,1.493),Vector3(booth_width+.12,.32,.29))
	for index in 3:
		var panel := booth+Vector3((float(index)-1.0)*booth_width*.29,.36,1.493)
		_box(g,face,"plant_sill",panel,Vector3(booth_width*.264,2.02,.17))
		var tint := "passage_glass_amber" if index!=1 else "passage_glass_ice"
		g.piece(g.pane_mesh,tint,face+panel+Vector3.BACK*.104,Vector3(booth_width*.237,1.75,1))
		_box(g,face,"tower_bronze",panel+Vector3(0,-.37,.139),Vector3(booth_width*.239,.11,.094))
	_box(g,face,"service_lens",booth+Vector3(-bank*booth_width*.16,1.74,1.655),Vector3(booth_width*.52,.105,.094))
	var level := height*.558
	_catwalk(g,face,Vector2(-bank*width*.077,width*.71),level,Vector2(-depth-.12,-depth*.39),bank)
	var taller := Vector3(-bank*width*.125,level+1.33,wall+.48)
	_box(g,face,"signal_steel",taller,Vector3(width*.47,2.43,1.54))
	_box(g,face,"plant_oxide",taller+Vector3(0,.22,.79),Vector3(width*.396,.51,.18))
	_box(g,face,"waymark",taller+Vector3(0,.41,.91),Vector3(width*.362,.091,.06))
	_service_door(g,face,Vector3(bank*width*.29,mid,wall-.44),"passage_glass_amber")
	_service_door(g,face,Vector3(-bank*width*.31,.15,wall-.44),"passage_glass_ice")
	_wash(g,face,Vector3(0,height-1.21,-.24),
		booth+Vector3(-bank*.36,1.51,1.52),Color("a9c4df"),false)
	_box(g,face,"tower_bronze",Vector3(bank*width*.38,.81,-1.73),Vector3(width*.148,1.32,1.49))

static func _repair(g: SET, face: Vector3, width: float, depth: float, height: float,
		mid: float, bank: float) -> void:
	var wall := -depth+.55
	var track := Vector3(0,height*.716,-depth*.215)
	_box(g,face,"signal_steel",track,Vector3(width+.36,.53,1.02))
	_box(g,face,"tower_bronze",track-Vector3.UP*.41,Vector3(width+.52,.31,1.28))
	var hoist := track+Vector3(bank*width*.143,-.80,0)
	_box(g,face,"plant_oxide",hoist,Vector3(1.63,.66,1.27))
	_box(g,face,"service_lens",hoist+Vector3(0,-.137,.682),Vector3(1.20,.118,.079))
	var bench := Vector3(hoist.x,1.04,hoist.z-.24)
	_box(g,face,"plant_sill",bench-Vector3.UP*.3,Vector3(width*.374,1.55,2.89))
	_box(g,face,"tower_bronze",bench+Vector3.UP*.53,Vector3(width*.403,.31,3.08))
	var load := Vector3(hoist.x,mid*.72,hoist.z)
	g.rod("chase_steel",face+hoist,face+load,.104)
	_box(g,face,"signal_steel",load,Vector3(width*.196,.44,1.15))
	for side: float in [-1.0,1.0]:
		var arm := load+Vector3(side*width*.091,-.77,0)
		_box(g,face,"tower_bronze",arm,Vector3(.28,1.18,.54))
		_box(g,face,"plant_oxide",arm+Vector3(-side*.20,-.61,0),Vector3(.53,.25,.53))
	var rack := Vector3(bank*width*.326,3.23,-depth*.565)
	_box(g,face,"signal_steel",rack,Vector3(width*.26,6.13,2.23))
	_box(g,face,"plant_oxide",rack+Vector3(0,.13,1.203),Vector3(width*.211,5.40,.18))
	for blade in 6:
		_box(g,face,"tin_gray",rack+Vector3(0,(float(blade)-2.5)*.71,1.368),
			Vector3(width*.181,.185,.26))
	_box(g,face,"plant_sill",rack-Vector3.UP*3.29,Vector3(width*.272,.40,2.34))
	_box(g,face,"service_lens",rack+Vector3(0,2.69,1.36),Vector3(width*.112,.107,.12))
	_service_door(g,face,Vector3(bank*width*.27,mid,wall-.23),"passage_glass_amber")
	_wash(g,face,track+Vector3(bank*2.12,-.53,.58),rack+Vector3(0,-.68,1.56),Color("dfae82"),true)

static func _service_door(g: SET, face: Vector3, at: Vector3, glass: String) -> void:
	_box(g,face,"signal_steel",at+Vector3.UP*1.50,Vector3(2.29,3.0,.51))
	g.piece(g.pane_mesh,glass,face+at+Vector3(0,1.49,.268),Vector3(1.62,2.41,1))
	_box(g,face,"tower_bronze",at+Vector3(0,1.49,.297),Vector3(.13,2.53,.13))
	_box(g,face,"waymark",at+Vector3(0,3.17,.31),Vector3(.85,.113,.16))

static func _wash(g: SET, face: Vector3, at: Vector3, target: Vector3, tint: Color, amber: bool) -> void:
	_box(g,face,"plant_sill",at+Vector3.UP*.093,Vector3(1.52,.23,.47))
	_box(g,face,"service_lens" if amber else "waymark",at,Vector3(1.28,.082,.32))
	var light := LIGHTING._wash(g.root,"ApproachGalleryWash",face+at-Vector3.UP*.13,face+target,
		tint,35.0 if amber else 29.0,22.4,49.0,1.03)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 117.0
	light.distance_fade_length = 39.0

static func _face(volume: AABB) -> Vector3:
	return Vector3(volume.get_center().x,volume.position.y,volume.end.z)

static func _box(g: SET, face: Vector3, finish: String, at: Vector3, size: Vector3) -> void:
	g.box(finish,face+at,size)
