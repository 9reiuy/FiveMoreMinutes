extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const SKYLINE := preload("res://scripts/levels/chapter_01/air_chase/chase_skyline_facades.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")

enum { SPLIT, TERRACES, COURT, WEDGE, WIND_GATE, STEPPED_GALLERIES, FOLDED_TOWER }

# Sector, bank and plot. Each base elevation is above that site's existing bridge seat.
const SITES := {
	Vector3i(0,-1,0): Vector2(32.0,COURT),
	Vector3i(1,-1,1): Vector2(35.1,TERRACES),
	Vector3i(1,1,0): Vector2(27.1,WIND_GATE),
	Vector3i(2,-1,1): Vector2(27.3,COURT),
	Vector3i(3,-1,1): Vector2(36.5,WEDGE),
	Vector3i(3,1,0): Vector2(25.9,SPLIT),
	Vector3i(3,1,1): Vector2(36.7,TERRACES),
	Vector3i(4,1,1): Vector2(33.8,WEDGE),
	Vector3i(5,-1,0): Vector2(32.5,TERRACES),
	Vector3i(5,1,0): Vector2(33.2,TERRACES),
	Vector3i(6,-1,1): Vector2(35.5,STEPPED_GALLERIES),
	Vector3i(6,1,0): Vector2(26.4,COURT),
	Vector3i(7,-1,0): Vector2(40.8,WEDGE),
	Vector3i(7,-1,1): Vector2(22.6,WIND_GATE),
	Vector3i(9,-1,1): Vector2(32.8,STEPPED_GALLERIES),
	Vector3i(10,-1,0): Vector2(34.8,COURT),
	Vector3i(10,1,0): Vector2(35.1,COURT),
	Vector3i(10,1,1): Vector2(36.2,WEDGE),
	Vector3i(11,1,0): Vector2(22.8,TERRACES),
	Vector3i(12,-1,1): Vector2(32.3,WIND_GATE),
	Vector3i(12,1,0): Vector2(35.8,WIND_GATE),
	Vector3i(12,1,1): Vector2(26.4,STEPPED_GALLERIES),
}

static func build(g: SET, shell: Mesh, at: Vector3, size: Vector2, band: Vector2,
		bank: float, use: int, material: String, seed: int) -> void:
	match use:
		SPLIT:
			_split(g,shell,at,size,band,bank,material,seed)
		TERRACES:
			_terraces(g,shell,at,size,band,bank,material,seed)
		COURT:
			_court(g,shell,at,size,band,bank,material,seed)
		WEDGE:
			_wedge(g,at,size,band,bank,material,seed)
		WIND_GATE:
			_wind_gate(g,at,size,band,bank,material,seed)
		STEPPED_GALLERIES:
			_stepped_galleries(g,at,size,band,bank,material,seed)
		FOLDED_TOWER:
			_folded_tower(g,at,size,band,bank,material,seed)

static func _folded_tower(g: SET, at: Vector3, size: Vector2, band: Vector2, bank: float,
		material: String, seed: int) -> void:
	var mesh := SET.BUILDER.MeshBuilder.new()
	var foot := _ring(at,size*Vector2(.985,.974),bank,Vector4(.082,.055,.121,.162))
	# The approaching corner folds away from the flight lane. A second shaft sits
	# on the outer half of the transfer slab, leaving a real roof terrace below it.
	var base_spine := at+Vector3(bank*size.x*.127,0,-size.y*.117)
	var base_size := size*Vector2(.681,.749)
	var shoulder := _ring(base_spine,base_size,bank,Vector4(.111,.061,.106,.467))
	var crown_spine := base_spine+Vector3(bank*size.x*.106,0,-size.y*.085)
	var crown_size := size*Vector2(.423,.492)
	var crown := _ring(crown_spine,crown_size,bank,Vector4(.053,.115,.095,.275))
	var transfer := band.x+minf(9.65,(band.y-band.x)*.204)
	var terrace := lerpf(band.x,band.y,.51)
	_exit_course(g,mesh,foot,shoulder,Vector2(band.x-.065,transfer),material,"roof_cast")
	_exit_course(g,mesh,shoulder,shoulder,Vector2(transfer,terrace),"tower_slate","roof_roll")
	_exit_course(g,mesh,crown,crown,Vector2(terrace-.047,band.y),"tower_bronze","roof_zinc")
	_face_panels(g,shoulder,Vector2(transfer+.86,terrace-.77),bank,SKYLINE.APARTMENTS,seed)
	_face_panels(g,crown,Vector2(terrace+1.26,band.y-1.48),bank,SKYLINE.FINNED,seed+18)
	_ramp_buttresses(g,foot,shoulder,Vector2(band.x+.07,transfer))
	_roof_plant(g,crown_spine,crown_size*Vector2(.75,.72),band.y,bank,seed+24)
	for end: int in [4,5]:
		var edge := shoulder[end].lerp(base_spine,.045)+Vector3.UP*(terrace+.064)
		var next := shoulder[end+1].lerp(base_spine,.045)+Vector3.UP*(terrace+.064)
		g.rail(edge,next,maxi(2,ceili(edge.distance_to(next)/2.8)))
	var deck := shoulder[5].lerp(shoulder[6],.37)
	var wall := deck.lerp(base_spine,.16)
	g.box("signal_steel",wall+Vector3.UP*(terrace+.32),Vector3(1.31,.60,2.23))
	g.box("plant_sill",wall+Vector3.UP*(terrace+.84),Vector3(.89,.51,1.93))
	var spine := shoulder[5].lerp(shoulder[6],.68)
	var heel := foot[5].lerp(foot[6],.68)
	var mount := spine+Vector3.UP*(transfer-.38)
	g.box("chase_steel",mount,Vector3(1.41,.63,1.19))
	g.box("service_lens",mount-Vector3.UP*.342,Vector3(.92,.089,.77))
	_inspection_light(g,"TransferTerraceLight",mount-Vector3.UP*.46,
		heel.lerp(spine,.39)+Vector3.UP*(band.x+(transfer-band.x)*.39),Color("e2ad82"),22.7,22.9)
	_install_shell(g,mesh,"FoldedTower")

static func _wedge(g: SET, at: Vector3, size: Vector2, band: Vector2, bank: float,
		material: String, seed: int) -> void:
	var mesh := SET.BUILDER.MeshBuilder.new()
	var foot := _ring(at,size*Vector2(.962,.953),bank,Vector4(.064,.055,.091,.105))
	var shoulder_at := at+Vector3(bank*size.x*.121,0,-size.y*.106)
	var shoulder := _ring(shoulder_at,size*Vector2(.720,.707),bank,Vector4(.095,.087,.079,.280))
	var stalk_at := shoulder_at+Vector3(-bank*size.x*.047,0,size.y*.046)
	var stalk := _ring(stalk_at,size*Vector2(.525,.516),bank,Vector4(.103,.044,.10,.223))
	var narrow := _ring(stalk_at+Vector3(bank*size.x*.073,0,-size.y*.045),
		size*Vector2(.356,.429),bank,Vector4(.148,.060,.103,.256))
	var taper := lerpf(band.x,band.y,.27)
	var equipment := lerpf(band.x,band.y,.62)
	var crown := lerpf(band.x,band.y,.883)
	_exit_course(g,mesh,foot,shoulder,Vector2(band.x-.05,taper),material,"roof_cast")
	_exit_course(g,mesh,shoulder,shoulder,Vector2(taper,equipment),"tower_slate","roof_roll")
	_exit_course(g,mesh,stalk,stalk,Vector2(equipment,crown),"tower_sandstone","roof_roll")
	_exit_course(g,mesh,stalk,narrow,Vector2(crown,band.y),"tower_slate","roof_zinc")
	_face_panels(g,shoulder,Vector2(taper+1.03,equipment-.83),bank,SKYLINE.MECHANICAL,seed)
	_face_panels(g,stalk,Vector2(equipment+1.14,crown-.75),bank,SKYLINE.FINNED,seed+13)
	_ramp_buttresses(g,foot,shoulder,Vector2(band.x+.09,taper))
	var upper_end := shoulder[4].lerp(shoulder[5],.46)+Vector3.UP*taper
	var toe := foot[4].lerp(foot[5],.46)+Vector3.UP*band.x
	var sill := upper_end+Vector3(0,-.26,.196)
	# The cased lamp is fixed to the upper ramp edge and follows the concrete incline.
	var beam_width := shoulder[4].distance_to(shoulder[5])*.62
	g.box("signal_steel",sill,Vector3(beam_width,.51,.68))
	g.box("service_lens",sill+Vector3(0,-.218,.26),Vector3(beam_width*.77,.085,.19))
	_inspection_light(g,"RampInspectionLight",sill+Vector3(0,-.31,.39),
		upper_end.lerp(toe,.64)+Vector3.BACK*.12,Color("efb37f"),34.4,32.7)
	_roof_plant(g,stalk_at,size*Vector2(.29,.29),band.y,bank,seed)
	_install_shell(g,mesh,"WedgeTower")

static func _wind_gate(g: SET, at: Vector3, size: Vector2, band: Vector2, bank: float,
		material: String, seed: int) -> void:
	var mesh := SET.BUILDER.MeshBuilder.new()
	var first_width := size.x*.324
	var far_width := size.x*.383
	var gap := size.x-first_width-far_width
	var inner := at+Vector3(-bank*(size.x-first_width)*.50,0,size.y*.025)
	var outer := at+Vector3(bank*(size.x-far_width)*.50,0,-size.y*.070)
	var low_edge := inner.x+bank*first_width*.50
	var split_top := lerpf(band.x,band.y,.431)
	var upper_ledge := lerpf(band.x,band.y,.73)
	var inner_ring := _ring(inner,Vector2(first_width,size.y*.907),bank,Vector4(.127,.052,.133,.137))
	var outer_ring := _ring(outer,Vector2(far_width,size.y*.816),bank,Vector4(.060,.12,.110,.127))
	var crown := _ring(outer+Vector3(bank*far_width*.081,0,-size.y*.052),
		Vector2(far_width*.80,size.y*.662),bank,Vector4(.07,.04,.175,.206))
	_exit_course(g,mesh,inner_ring,inner_ring,Vector2(band.x-.06,split_top),material,"roof_cast")
	_exit_course(g,mesh,outer_ring,outer_ring,Vector2(band.x-.06,upper_ledge),"tower_slate","roof_roll")
	_exit_course(g,mesh,outer_ring,crown,Vector2(upper_ledge,band.y),"tower_bronze","roof_zinc")
	_face_panels(g,inner_ring,Vector2(band.x+.94,split_top-.87),bank,SKYLINE.APARTMENTS,seed)
	_face_panels(g,outer_ring,Vector2(band.x+1.12,upper_ledge-1.25),bank,SKYLINE.FINNED,seed+6)
	_roof_plant(g,inner,Vector2(first_width*.83,size.y*.74),split_top,bank,seed+4)
	var bridge_y := band.x+minf(9.95,(split_top-band.x)*.46)
	var bridge := Vector3(low_edge,bridge_y,at.z+size.y*.129)
	# The metal walk goes into the two shafts. The space above it stays open to the second row.
	_slot_bridge(g,bridge,gap,bank,seed)
	var bracket := bridge+Vector3(bank*.091,2.04,-.62)
	g.box("chase_steel",bracket,Vector3(.46,.76,.67))
	g.box("waymark",bracket+Vector3(bank*.244,.16,0),Vector3(.075,.29,.46))
	_inspection_light(g,"WindGateInspectionLight",bracket+Vector3(bank*.35,.28,0),
		bridge+Vector3(bank*gap*.98,7.34,.42),Color("9bbbd3"),26.6,24.3)
	for fraction: float in [.28,.71]:
		var start := bridge+Vector3(bank*gap*fraction,-.34,-.93)
		var bearing := Vector3(low_edge+(0.13 if fraction<.50 else gap-.13)*bank,bridge_y-3.7,bridge.z-.93)
		g.rod("chase_steel",start,bearing,.44)
	_install_shell(g,mesh,"WindGateTowers")

static func _stepped_galleries(g: SET, at: Vector3, size: Vector2, band: Vector2, bank: float,
		material: String, seed: int) -> void:
	var mesh := SET.BUILDER.MeshBuilder.new()
	var current: float = band.x-.05
	var names := [material,"tower_sandstone","tower_slate"]
	var setbacks := [Vector4(.024,.009,.943,.948),Vector4(.046,-.113,.727,.692),
		Vector4(.102,-.197,.476,.519)]
	for index in setbacks.size():
		var form: Vector4 = setbacks[index]
		var site := at+Vector3(bank*size.x*form.x,0,size.y*form.y)
		var extent := size*Vector2(form.z,form.w)
		var rim := _ring(site,extent,bank,Vector4(.077,.041,.081,.225+index*.051))
		var roof := lerpf(band.x,band.y,[.165,.397,1.0][index])
		_exit_course(g,mesh,rim,rim,Vector2(current,roof),names[index],
			"roof_zinc" if index==1 else "roof_cast")
		_face_panels(g,rim,Vector2(current+1.18,roof-1.00),bank,
			SKYLINE.FINNED if index==2 else SKYLINE.APARTMENTS,seed+11*index)
		if index<2:
			var ledge := rim[4].lerp(rim[5],.44)
			var plant := ledge.lerp(site,.14)
			_roof_plant(g,plant,Vector2(minf(extent.x*.36,7.4),extent.y*.31),roof,bank,seed+index)
			for edge in [4,5]:
				var a := rim[edge].lerp(site,.052)+Vector3.UP*(roof+.06)
				var b := rim[(edge+1)%rim.size()].lerp(site,.052)+Vector3.UP*(roof+.06)
				g.rail(a,b,maxi(2,ceili(a.distance_to(b)/3.03)))
			if index==0 and extent.y>4.0:
				var anchor := rim[4].lerp(rim[5],.16).lerp(site,.083)+Vector3.UP*roof
				var canopy := anchor+Vector3(0,2.46,-.19)
				g.rod("plant_sill",anchor,canopy,.23)
				g.box("signal_steel",canopy,Vector3(.96,.27,.73))
				g.box("service_lens",canopy-Vector3.UP*.14,Vector3(.72,.084,.56))
				_inspection_light(g,"SetbackGalleryLight",canopy-Vector3.UP*.24,
					plant+Vector3.UP*(roof+.04),Color("efc49a"),18.4,15.6)
		current = roof
	_install_shell(g,mesh,"SteppedGalleryTower")

static func _ring(center: Vector3, size: Vector2, bank: float, cut: Vector4) -> PackedVector3Array:
	var corners := PackedVector2Array([Vector2(-.5+cut.x,-.5),Vector2(.5-cut.y,-.5),
		Vector2(.5,-.5+cut.y),Vector2(.5,.5-cut.z),Vector2(.5-cut.z,.5),
		Vector2(-.5+cut.w,.5),Vector2(-.5,.5-cut.w),Vector2(-.5,-.5+cut.x)])
	var points := PackedVector3Array()
	for corner: Vector2 in corners:
		points.append(center+Vector3(bank*corner.x*size.x,0,corner.y*size.y))
	return points

static func _exit_course(g: SET, mesh: SET.BUILDER.MeshBuilder, foot: PackedVector3Array,
		head: PackedVector3Array, height: Vector2, wall: String, deck: String) -> void:
	var lowest := Vector3.UP*height.x
	var highest := Vector3.UP*height.y
	var center := (head[0]+head[4])*.50
	for i in foot.size():
		var next := (i+1)%foot.size()
		var a := foot[i]+lowest
		var b := foot[next]+lowest
		var c := head[next]+highest
		var d := head[i]+highest
		var normal := (b-a).cross(d-a).normalized()
		if normal.dot((foot[i]+foot[next])*.50-(foot[0]+foot[4])*.50)<0.0:
			normal = -normal
		mesh.quad(g.surfaces[wall],a,b,c,d,normal)
		mesh._tri(g.surfaces[deck],center+highest,d,c,Vector3.UP,Vector2.INF,Vector2.INF,Vector2.INF)
		mesh._tri(g.surfaces[wall],(foot[0]+foot[4])*.50+lowest,a,b,
			Vector3.DOWN,Vector2.INF,Vector2.INF,Vector2.INF)

static func _face_panels(g: SET, rim: PackedVector3Array, heights: Vector2,
		bank: float, use: int, seed: int) -> void:
	for i: int in [2,3,4,5,6]:
		var edge := rim[(i+1)%rim.size()]-rim[i]
		var outward := edge.cross(Vector3.UP).normalized()*-bank
		var frame := Transform3D(Basis.looking_at(outward,Vector3.UP,true),rim[i]+edge*.50)
		SKYLINE.build(g,frame,edge.length()*.94,heights,use,seed+i*11)

static func _ramp_buttresses(g: SET, low: PackedVector3Array, high: PackedVector3Array, height: Vector2) -> void:
	for i: int in [4,5,6]:
		var next := (i+1)%low.size()
		var lower_edge := low[next]-low[i]
		var upper_edge := high[next]-high[i]
		for ramp: float in [.18,.62]:
			var low_point := low[i]+lower_edge*ramp+Vector3.UP*height.x
			var high_point := high[i]+upper_edge*ramp+Vector3.UP*height.y
			var front := (low[i].lerp(low[next],.5)-(low[0]+low[4])*.50).normalized()
			g.rod("tower_bronze",low_point+front*.16,high_point+front*.16,.56)
		var lip := high[i]+upper_edge*.18+Vector3.UP*(height.y-.21)
		g.rod("plant_sill",lip,lip+upper_edge*.64,.27)

static func _install_shell(g: SET, mesh: SET.BUILDER.MeshBuilder, title: String) -> void:
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = mesh.bake()
	g.root.add_child(node)

static func _inspection_light(g: SET, title: StringName, source: Vector3, target: Vector3,
		tint: Color, power: float, reach: float) -> void:
	var light := LIGHTING._wash(g.root,title,source,target,tint,power,reach,48.0,.58)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 163.0
	light.distance_fade_length = 53.0

static func _split(g: SET, shell: Mesh, at: Vector3, size: Vector2, band: Vector2,
		bank: float, material: String, seed: int) -> void:
	var rise := band.y-band.x
	var inner_width := size.x*(.34+float(posmod(seed,3))*.017)
	var gap := size.x*(.235+float(posmod(seed,4))*.017)
	var outer_width := size.x-inner_width-gap
	var inner := at+Vector3(-bank*(size.x-inner_width)*.5,0,size.y*.019)
	var outer := at+Vector3(bank*(size.x-outer_width)*.5,0,-size.y*.081)
	var inner_size := Vector2(inner_width,size.y*.912)
	var outer_size := Vector2(outer_width,size.y*.781)
	var inner_roof := band.x+rise*(.422+float(posmod(seed,4))*.052)
	_tower(g,shell,inner,inner_size,Vector2(band.x,inner_roof),bank,material,SKYLINE.APARTMENTS,seed)
	var crown := lerpf(band.x,band.y,.67)
	_tower(g,shell,outer,outer_size,Vector2(band.x,crown),bank,"tower_slate",SKYLINE.FINNED,seed+7)
	_tower(g,shell,outer+Vector3(-bank*outer_width*.024,0,-outer_size.y*.051),outer_size*Vector2(.81,.822),
		Vector2(crown,band.y),bank,"tower_sandstone",SKYLINE.RIBBON,seed+11)
	_roof_plant(g,inner,inner_size,inner_roof,bank,seed)
	if posmod(seed,4)!=0:
		_slot_bridge(g,Vector3(inner.x+bank*inner_width*.5,band.x+minf(9.8,rise*.15),at.z+size.y*.231),
			gap,bank,seed)
	var sconce := Vector3(outer.x-bank*outer_width*.50,band.x+minf(17.0,rise*.27),at.z+size.y*.129)
	g.box("signal_steel",sconce,Vector3(.51,2.41,.64))
	g.box("waymark",sconce+Vector3(-bank*.266,.16,0),Vector3(.059,1.82,.40))
	var wash := LIGHTING._wash(g.root,"TowerSlotLight",sconce+Vector3(-bank*.36,-.21,0),
		Vector3(inner.x+bank*inner_width*.50,sconce.y-6.73,at.z+size.y*.248),
		Color("b4c8d6"),16.8,24.1,42.0,.62)
	wash.distance_fade_enabled = true
	wash.distance_fade_begin = 161.0
	wash.distance_fade_length = 49.0

static func _terraces(g: SET, shell: Mesh, at: Vector3, size: Vector2, band: Vector2,
		bank: float, material: String, seed: int) -> void:
	var first := band.x+6.5+float(posmod(seed,4))*1.16
	var second := lerpf(first,band.y,.44+float(posmod(seed,5))*.031)
	var lower_size := size*Vector2(.969,.956)
	var lower := at+Vector3(bank*size.x*.008,0,-size.y*.014)
	var mid_size := size*Vector2(.615,.807)
	var middle := at+Vector3(bank*size.x*.162,0,-size.y*.070)
	var head_size := size*Vector2(.352,.565)
	var head := at+Vector3(bank*size.x*.243,0,-size.y*.135)
	_tower(g,shell,lower,lower_size,Vector2(band.x,first),bank,material,SKYLINE.RIBBON,seed)
	_tower(g,shell,middle,mid_size,Vector2(first,second),bank,"tower_sandstone",SKYLINE.APARTMENTS,seed+14)
	_tower(g,shell,head,head_size,Vector2(second,band.y),bank,"tower_slate",SKYLINE.FINNED,seed+24)
	var rim := lower.x-bank*lower_size.x*.46
	var left := Vector3(rim,first+.22,lower.z-lower_size.y*.432)
	var right := Vector3(rim,first+.22,lower.z+lower_size.y*.432)
	g.rail(left,right,maxi(3,roundi(lower_size.y/3.8)))
	var utility := Vector3(lerpf(rim,middle.x-bank*mid_size.x*.5,.52),first,lower.z+lower_size.y*.07)
	_roof_plant(g,utility,Vector2(size.x*.27,lower_size.y*.66),first,bank,seed)

static func _court(g: SET, shell: Mesh, at: Vector3, size: Vector2, band: Vector2,
		bank: float, material: String, seed: int) -> void:
	var rise := band.y-band.x
	var outer_width := size.x*.280
	var inner_width := size.x*.238
	var mouth := size.x-outer_width-inner_width
	var rear_depth := size.y*(.484+float(posmod(seed,3))*.042)
	var tall_size := Vector2(size.x*.91,rear_depth)
	var tall_center := at+Vector3(bank*size.x*.031,0,-(size.y-rear_depth)*.469)
	_tower(g,shell,tall_center,tall_size,band,bank,material,SKYLINE.FINNED,seed+28)
	var frontage := size.y-rear_depth+.105
	var low_roof := band.x+rise*.226
	var high_roof := band.x+rise*.351
	var inner := at+Vector3(-bank*(size.x-inner_width)*.5,0,rear_depth*.5)
	var outer := at+Vector3(bank*(size.x-outer_width)*.5,0,rear_depth*.5)
	_tower(g,shell,inner,Vector2(inner_width,frontage),Vector2(band.x,low_roof),
		bank,"tower_slate",SKYLINE.APARTMENTS,seed)
	_tower(g,shell,outer,Vector2(outer_width,frontage),Vector2(band.x,high_roof),
		bank,"tower_bronze",SKYLINE.RIBBON,seed+7)
	var court_x := at.x+bank*(inner_width-outer_width)*.5
	var z := at.z+size.y*.461
	g.box("gallery_tread",Vector3(court_x,band.x+.224,at.z+rear_depth*.50),Vector3(mouth-.22,.099,frontage-.39))
	g.rail(Vector3(court_x-mouth*.5+.24,band.x+.27,z),Vector3(court_x+mouth*.5-.24,band.x+.27,z),
		maxi(3,roundi(mouth/3.60)))
	_roof_plant(g,inner,Vector2(inner_width,frontage),low_roof,bank,seed+13)
	var fixture := Vector3(outer.x-bank*outer_width*.50,low_roof+.76,at.z+size.y*.214)
	g.box("chase_steel",fixture,Vector3(.43,.359,1.76))
	g.box("service_lens",fixture+Vector3(-bank*.20,-.19,0),Vector3(.24,.08,1.40))
	var spill := LIGHTING._wash(g.root,"UpperCourtSoffit",fixture+Vector3(-bank*.26,-.29,0),
		Vector3(court_x,band.x+.22,at.z+rear_depth*.32),Color("f1c695"),24.3,25.9,44.0,.72)
	spill.distance_fade_enabled = true
	spill.distance_fade_begin = 173.0
	spill.distance_fade_length = 54.0

static func _tower(g: SET, shell: Mesh, at: Vector3, size: Vector2, band: Vector2, bank: float,
		material: String, glazing: int, seed: int) -> void:
	var rise := band.y-band.x
	g.piece(shell,material,at+Vector3.UP*(band.x+rise*.50-.04),Vector3(size.x,rise+.081,size.y))
	g.piece(shell,"tower_bronze",at+Vector3.UP*(band.y-.211),Vector3(size.x+.27,.49,size.y+.28))
	g.piece(shell,"roof_roll",at+Vector3.UP*(band.y+.105),Vector3(size.x+.34,.161,size.y+.33))
	var floors := Vector2(band.x+.52,band.y-.68)
	var approach := Transform3D(Basis.IDENTITY,at+Vector3.BACK*size.y*.50)
	var inward := Transform3D(Basis(Vector3.UP,-bank*PI*.50),at-Vector3.RIGHT*bank*size.x*.50)
	var outward := Transform3D(Basis(Vector3.UP,bank*PI*.50),at+Vector3.RIGHT*bank*size.x*.50)
	SKYLINE.build(g,approach,size.x,floors,glazing,seed)
	SKYLINE.build(g,inward,size.y,floors,glazing,seed+13)
	SKYLINE.build(g,outward,size.y,floors,SKYLINE.MECHANICAL,seed+30)

static func _roof_plant(g: SET, at: Vector3, size: Vector2, roof: float, bank: float, seed: int) -> void:
	var vent := Vector3(at.x+bank*size.x*.12,roof+.81,at.z-size.y*.17)
	var width := minf(3.60,size.x*.54)
	var length := minf(5.30,size.y*.40)
	g.box("signal_steel",vent,Vector3(width,1.61,length))
	g.box("roof_flashing",vent+Vector3.UP*.83,Vector3(width+.23,.165,length+.30))
	for i in 3:
		var rib := vent+Vector3(0,-.38+float(i)*.29,length*.50+.039)
		g.box("plant_sill",rib,Vector3(width*.73,.088,.103))
	var tower := Vector3(at.x-bank*size.x*.14,roof+.22,at.z+size.y*.17)
	var height := 1.63+float(posmod(seed,3))*.63
	g.rod("tower_bronze",tower,tower+Vector3.UP*height,.34)
	g.globe("warm_window",tower+Vector3.UP*(height+.06),Vector3.ONE*.16)

static func _slot_bridge(g: SET, edge: Vector3, gap: float, bank: float, seed: int) -> void:
	var deck := edge+Vector3.RIGHT*bank*gap*.50
	g.box("chase_steel",deck,Vector3(gap+.41,.61,2.13))
	g.box("gallery_tread",deck+Vector3.UP*.32,Vector3(gap+.32,.075,1.97))
	for side: float in [-1.0,1.0]:
		var z := side*.91
		var left := deck+Vector3(-gap*.50,.36,z)
		var right := deck+Vector3(gap*.50,.36,z)
		g.rail(left,right,maxi(3,roundi(gap/2.25)))
		g.rod("tower_bronze",left-Vector3.UP*.93,right-Vector3.UP*.93,.29)
		g.rod("signal_steel",left-Vector3.UP*.86,right-Vector3.UP*.26,.24)
		var door := deck+Vector3(side*(gap*.50-.071),1.63,0)
		g.box("plant_sill",door,Vector3(.224,2.32,1.78))
		g.box("signal_steel",door-Vector3.RIGHT*side*.123,Vector3(.052,2.01,1.44))
		g.box("waymark",door+Vector3(-side*.152,1.09,0),Vector3(.072,.096,1.23))
	g.box("waymark" if seed%2==0 else "service_lens",deck+Vector3(0,-.09,1.08),Vector3(gap*.59,.14,.074))
