extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const STREET := preload("res://scripts/levels/chapter_01/air_chase/chase_frontages.gd")

enum Use { CRANE, HEAT, BEACON }

# Position along the bridge, drop below the deck and equipment type.
const SITES := {
	1: Vector3(-.14,10.4,Use.HEAT), 3: Vector3(-.16,13.1,Use.CRANE),
	4: Vector3(.15,9.7,Use.BEACON), 5: Vector3(.13,8.7,Use.HEAT),
	7: Vector3(.12,15.65,Use.CRANE), 10: Vector3(-.11,10.4,Use.HEAT),
	11: Vector3(-.073,14.5,Use.CRANE), 12: Vector3(.16,9.4,Use.BEACON),
}

static func build(g: SET, frame: Transform3D, width: float, depth: float, sector: int) -> Vector3:
	if not SITES.has(sector):
		return Vector3.INF
	var site: Vector3 = SITES[sector]
	var base := Vector3(width*site.x,-site.y,0.0)
	var mount := frame.translated_local(base)
	match int(site.z):
		Use.CRANE:
			return base+_crane(g,mount,site.y,depth,sector)
		Use.HEAT:
			return base+_heat_banks(g,mount,site.y,depth,sector)
		_:
			return base+_beacon(g,mount,site.y,depth,sector)

static func _crane(g: SET, frame: Transform3D, drop: float, depth: float, sector: int) -> Vector3:
	var width := 4.14 if sector!=7 else 4.84
	var cross := depth*.27
	var rig := SET.BUILDER.MeshBuilder.new()
	var outline := PackedVector2Array([Vector2(-width,1.08),Vector2(-width+.84,2.23),Vector2(width-.72,2.23),
		Vector2(width,1.08),Vector2(width-.62,-1.18),Vector2(width-1.42,-1.65),
		Vector2(-width+1.20,-1.65),Vector2(-width+.35,-.87)])
	_housing(rig,g.surfaces.signal_steel,outline,cross)
	_mount_mesh(g,frame,rig,"FreightCraneDrive")
	_piece(g,frame,"tower_bronze",Vector3(0,1.81,0),Vector3(width*1.79,.84,depth*.68))
	_piece(g,frame,"plant_oxide",Vector3(0,-.91,cross+.13),Vector3(width*1.59,.73,.27))
	_piece(g,frame,"tin_ochre",Vector3(0,1.47,cross+.103),Vector3(width*1.83,.24,.231))
	for side: float in [-1.0,1.0]:
		var fork := Vector3(side*width*.61,-1.40,0.0)
		_piece(g,frame,"tower_bronze",fork-Vector3.UP*.79,Vector3(1.07,2.14,depth*.82))
		_piece(g,frame,"chase_steel",fork+Vector3(0,-2.17,-.09),Vector3(1.42,.61,depth*.93))
		_piece(g,frame,"plant_sill",fork+Vector3(-side*.59,-2.45,-depth*.132),Vector3(1.69,.35,depth*.37))
		for z: float in [-1.0,1.0]:
			var pivot := Vector3(side*width*.67,drop+.13,z*depth*.40)
			var end := Vector3(side*width*.501,2.02,z*cross*.88)
			g.rod("tower_bronze",frame*pivot,frame*end,.34)
			_piece(g,frame,"plant_sill",pivot+Vector3(0,-.14,0),Vector3(.72,.70,.83))
			g.rod("chase_steel",frame*(pivot+Vector3(-side*1.73,-.07,0)),frame*end,.241)
		var face := fork+Vector3(0,-1.77,depth*.425)
		_piece(g,frame,"signal_steel",face,Vector3(.87,.43,.38))
		_piece(g,frame,"service_lens",face+Vector3.BACK*.216,Vector3(.53,.15,.07))
		for guard: float in [-.86,.92]:
			var bottom := fork+Vector3(0,-2.485,guard*depth*.31)
			_piece(g,frame,"plant_sill",bottom+Vector3.UP*.069,Vector3(.92,.144,.65))
			_piece(g,frame,"service_lens" if guard>0.0 else "ad_coral",bottom,Vector3(.73,.073,.47))
		for lens in 4:
			var at := Vector3(side*(.36+float(lens)*.45),.55,cross+.138)
			_piece(g,frame,"plant_sill",at-Vector3.BACK*.084,Vector3(.36,.64,.21))
			_piece(g,frame,"warm_window" if lens%3==0 else "ad_coral",at,Vector3(.26,.48,.068))
	_piece(g,frame,"chase_steel",Vector3(0,-1.84,-.34),Vector3(width*1.24,.48,depth*.38))
	_part_number(g,frame,"貨運 %02d" % (sector+1),Vector3(0,1.06,cross+.192),Color("ecc79b"),.46)
	return Vector3(0,-2.20,-.34)

static func _heat_banks(g: SET, frame: Transform3D, drop: float, depth: float, sector: int) -> Vector3:
	var mesh := SET.BUILDER.MeshBuilder.new()
	var stagger := -1.0 if sector==5 else 1.0
	var cross := depth*.33
	for side: float in [-1.0,1.0]:
		var offset := side*stagger
		var at := Vector3(side*2.32,offset*.89,offset*.36)
		var half := 1.92 if offset>0.0 else 1.65
		var height := 2.37 if offset>0.0 else 2.93
		var outline := PackedVector2Array([Vector2(-half+.33,height),Vector2(half-.47,height),
			Vector2(half,height-.54),Vector2(half,-height+.56),Vector2(half-.41,-height),
			Vector2(-half+.49,-height),Vector2(-half,-height+.62),Vector2(-half,height-.48)])
		_housing(mesh,g.surfaces.plant_oxide,outline,cross,at)
		var front := at+Vector3.BACK*(cross+.123)
		_piece(g,frame,"signal_steel",front,Vector3(half*1.63,height*1.71,.25))
		_piece(g,frame,"plant_sill",front+Vector3.BACK*.12,Vector3(half*1.36,height*1.58,.105))
		for fin in range(-4,5):
			var edge := front+Vector3(0,float(fin)*height*.179,.214)
			_piece(g,frame,"chase_steel",edge,Vector3(half*1.27,.159,.22))
			if fin in [-3,0,3]:
				_piece(g,frame,"ad_aqua" if sector!=5 else "service_lens",edge+Vector3(half*.214,-.096,.116),
					Vector3(half*.68,.118,.066))
		for bearing: float in [-1.0,1.0]:
			var root := Vector3(at.x+bearing*half*.63,drop-1.03,bearing*depth*.46)
			var yoke := at+Vector3(bearing*half*.67,height-.13,bearing*cross*.71)
			g.rod("tower_bronze",frame*root,frame*yoke,.28)
			_piece(g,frame,"plant_sill",root+Vector3.UP*.19,Vector3(.63,.51,.58))
		var bend := at+Vector3(side*(half-.21),height-.48,0.0)
		var reach := at.x+side*(half+.71)
		var supply := drop+(.56 if side>0.0 else 1.63)
		STREET._bent_pipe(g,frame,PackedVector3Array([
			bend,Vector3(reach,bend.y,bend.z),Vector3(reach,supply,bend.z),
			Vector3(reach,supply,depth*.312*side),
		]),"tower_bronze",.82 if offset<0.0 else .62)
		_piece(g,frame,"chase_steel",at+Vector3(0,height-.08,0),Vector3(half*1.81,.31,cross*2.20))
		_piece(g,frame,"plant_sill",at+Vector3(0,-height+.07,0),Vector3(half*1.71,.31,cross*2.17))
		_piece(g,frame,"waymark" if sector!=5 else "service_lens",at+Vector3(0,-height-.112,cross*.54),
			Vector3(half*1.19,.083,.268))
	_mount_mesh(g,frame,mesh,"DistrictHeatBanks")
	var sill := Vector3(-2.32*stagger,-4.06,-.31)
	_piece(g,frame,"signal_steel",sill+Vector3.UP*.23,Vector3(1.82,.39,1.39))
	return sill

static func _beacon(g: SET, frame: Transform3D, drop: float, depth: float, sector: int) -> Vector3:
	var panel := SET.BUILDER.MeshBuilder.new()
	var outer := 3.54 if sector==4 else 3.91
	var inner := outer*.64
	var thickness := depth*.224
	var count := 10 if sector==4 else 8
	var profile := Vector2(1.0,1.147)
	for i in count:
		var a := Vector2.from_angle((float(i)+.5)*TAU/float(count))*profile
		var b := Vector2.from_angle((float(i)+1.5)*TAU/float(count))*profile
		var o := Vector3(a.x*outer,a.y*outer,0)
		var p := Vector3(b.x*outer,b.y*outer,0)
		var q := Vector3(a.x*inner,a.y*inner,0)
		var r := Vector3(b.x*inner,b.y*inner,0)
		var edge := Vector3.BACK*thickness
		var normal := (o+p).normalized()
		panel.quad(g.surfaces.tower_bronze,o+edge,p+edge,r+edge,q+edge,Vector3.BACK)
		panel.quad(g.surfaces.chase_steel,o-edge,p-edge,r-edge,q-edge,Vector3.FORWARD)
		panel.quad(g.surfaces.signal_steel,o-edge,p-edge,p+edge,o+edge,normal)
		panel.quad(g.surfaces.plant_sill,q-edge,r-edge,r+edge,q+edge,-normal)
		if i in [0,1,3,5,7] and i<count-1:
			var inside := edge-normal*.28
			var from := o.lerp(p,.12)+inside+Vector3.BACK*.116
			var to := o.lerp(p,.88)+inside+Vector3.BACK*.116
			g.rod("chase_steel",frame*(from-Vector3.BACK*.051),frame*(to-Vector3.BACK*.051),.46)
			g.rod("service_lens" if i in [0,5] else "ad_aqua",
				frame*(from+Vector3.BACK*.157),frame*(to+Vector3.BACK*.157),.224)
	_mount_mesh(g,frame,panel,"AirTrafficBeacon")
	for side: float in [-1.0,1.0]:
		var yoke := Vector3(side*outer*.67,outer*.725,0)
		var bearing := Vector3(side*(outer*.67+1.12),drop-1.1,0)
		_piece(g,frame,"tower_bronze",yoke,Vector3(1.29,1.02,thickness*2.18))
		for face: float in [-1.0,1.0]:
			var root := bearing+Vector3.BACK*(face*depth*.46)
			g.rod("signal_steel",frame*root,frame*(yoke+Vector3.BACK*face*thickness*.77),.38)
			_piece(g,frame,"plant_sill",root,Vector3(.76,.71,.62))
	var bridge := Vector3(0,-outer*.817,-thickness*.15)
	_piece(g,frame,"signal_steel",bridge,Vector3(outer*1.10,1.31,thickness*2.00))
	_piece(g,frame,"plant_sill",bridge+Vector3(0,0,thickness*1.11),Vector3(outer*.83,.49,.23))
	_part_number(g,frame,"航標 %02d" % (sector+1),bridge+Vector3(0,.03,thickness*1.25),Color("a6dfdd"),.43)
	return Vector3(0,-outer*profile.y-.09,bridge.z)

static func _housing(mesh: SET.BUILDER.MeshBuilder, finish: Material, profile: PackedVector2Array,
		cross: float, center := Vector3.ZERO) -> void:
	var edge := Vector3.BACK*cross
	for i in profile.size():
		var a := Vector3(profile[i].x,profile[i].y,0)+center
		var j := (i+1)%profile.size()
		var b := Vector3(profile[j].x,profile[j].y,0)+center
		var outside := (a-center+b-center).normalized()
		mesh.quad(finish,a+edge,b+edge,b-edge,a-edge,outside)
		mesh._tri(finish,a+edge,b+edge,center+edge,Vector3.BACK,Vector2.INF,Vector2.INF,Vector2.INF)
		mesh._tri(finish,a-edge,b-edge,center-edge,Vector3.FORWARD,Vector2.INF,Vector2.INF,Vector2.INF)

static func _mount_mesh(g: SET, frame: Transform3D, mesh: SET.BUILDER.MeshBuilder, title: StringName) -> void:
	var body := MeshInstance3D.new()
	body.name = title
	body.transform = frame
	body.mesh = mesh.bake()
	g.root.add_child(body)

static func _part_number(g: SET, frame: Transform3D, name: String, at: Vector3, color: Color, height: float) -> void:
	var label := g.lettering(name,frame*at,height,color,frame.basis.get_euler().y,true,"dotgothic",4)
	label.visibility_range_end = 136.0
	label.visibility_range_end_margin = 24.0

static func _piece(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
