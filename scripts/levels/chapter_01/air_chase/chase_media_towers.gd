extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const TOWERS := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const DISPLAYS := preload("res://scripts/levels/chapter_01/air_chase/chase_district_study.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
const SKYLINE := preload("res://scripts/levels/chapter_01/air_chase/chase_skyline_facades.gd")

enum Use { CINEMA, PRINTWORKS, CONCOURSE }

const CABINET := DISPLAYS.Cabinet
# Bank, building use, main cabinet and campaigns, lower and end cabinet and campaign.
const SITES := {
	0: [-1.0,Use.CINEMA,Vector3i(CABINET.WIDE,11,1),Vector2i(CABINET.WIDE,8),Vector2i(CABINET.POSTER,12)],
	2: [-1.0,Use.PRINTWORKS,Vector3i(CABINET.WIDE,11,10),Vector2i(CABINET.PORTRAIT,7),Vector2i(CABINET.POSTER,13)],
	3: [1.0,Use.CONCOURSE,Vector3i(CABINET.CLASSIC,2,0),Vector2i(CABINET.WIDE,4),Vector2i(CABINET.POSTER,12)],
	4: [1.0,Use.PRINTWORKS,Vector3i(CABINET.POSTER,12,9),Vector2i(CABINET.WIDE,8),Vector2i(CABINET.CLASSIC,2)],
	6: [-1.0,Use.CONCOURSE,Vector3i(CABINET.WIDE,11,3),Vector2i(CABINET.CLASSIC,4),Vector2i(CABINET.PORTRAIT,7)],
	7: [-1.0,Use.CINEMA,Vector3i(CABINET.WIDE,8,0),Vector2i(CABINET.WIDE,5),Vector2i(CABINET.POSTER,13)],
	10: [-1.0,Use.PRINTWORKS,Vector3i(CABINET.POSTER,12,6),Vector2i(CABINET.WIDE,10),Vector2i(CABINET.WIDE,4)],
	11: [1.0,Use.CINEMA,Vector3i(CABINET.WIDE,8,3),Vector2i(CABINET.CLASSIC,11),Vector2i(CABINET.PORTRAIT,6)],
	12: [1.0,Use.CONCOURSE,Vector3i(CABINET.CLASSIC,5,2),Vector2i(CABINET.WIDE,4),Vector2i(CABINET.POSTER,12)],
}
const FASCIA := ["tin_red","signal_steel","tower_bronze"]
const LENS := ["ad_coral","service_lens","waymark"]
# Lower cross-galleries sit below the overhead truss on these approaches.
const LOW_GALLERIES := {2:Vector3(4.06,9.31,12.97),6:Vector3(3.73,9.63,12.73),12:Vector3(2.18,7.35,11.02)}

static func build(g: SET, first: TOWERS.Parcel, second: TOWERS.Parcel, sector: int) -> DISPLAYS.BillboardProgram:
	var plan: Array = SITES[sector]
	var use: int = plan[1]
	var bank := first.bank
	var address := first.end+1.0
	var gap := second.start-address-.81
	var envelope := -INF
	for i in range(ceili(gap)+1):
		envelope = maxf(envelope,ROUTE.axis(minf(address+float(i),second.start),true)*bank)
	var near_wall := maxf(envelope+13.9,minf(first.edge*bank,second.edge*bank)-1.05)
	var core_wall := maxf(near_wall+4.2,maxf(first.edge*bank,second.edge*bank)+1.46)
	var back_wall := maxf(core_wall+11.8,near_wall+23.0)
	var front := -address
	var cut := Vector2(10.4 if use==Use.CONCOURSE else 8.74,gap*.31)
	var foot := _outline(bank,near_wall+.20,back_wall,front,gap,cut)
	var core := _outline(bank,core_wall,back_wall,front,gap,Vector2(1.16,gap*.14))
	var shoulders := _outline(bank,near_wall,back_wall,front,gap,cut)
	var gallery := _outline(bank,near_wall,back_wall,front,gap,cut+Vector2(1.65,gap*.216))
	var soffit: float = [7.16,8.46,8.94][use]
	var lintel: float = [12.12,13.97,14.82][use]
	var crossing: Vector3 = LOW_GALLERIES.get(sector,Vector3.ZERO)
	if crossing!=Vector3.ZERO:
		soffit = crossing.x
		lintel = crossing.y
	var roof: float = [27.18,34.64,28.56][use]+float(sector%3)*.91
	var masonry: Material = g.surfaces.tower_slate
	var steel: Material = g.surfaces.tower_bronze
	var mesh := SET.BUILDER.MeshBuilder.new()
	_course(mesh,foot,Vector2(TOWERS.DEEP_FOUNDATION,-10.22),masonry,steel)
	# The back of the podium bears the tower across the public promenade.
	_course(mesh,core,Vector2(-10.22,soffit),masonry,steel)
	_course(mesh,shoulders,Vector2(soffit,soffit+1.20),steel,g.surfaces.gallery_tread)
	_course(mesh,gallery,Vector2(soffit+1.20,lintel),masonry,steel)
	_course(mesh,shoulders,Vector2(lintel,roof),masonry,g.surfaces.roof_cast)
	var tower := MeshInstance3D.new()
	tower.name = "MediaTower"
	tower.mesh = mesh.bake()
	g.root.add_child(tower)
	_crown(g,bank,near_wall,back_wall,front,gap,roof,use,sector)
	var face := _frontage(shoulders)
	var corner := shoulders[0].distance_to(shoulders[1])
	var rib: String = FASCIA[use]
	for bias: float in [-.42,.42]:
		var x := corner*bias
		var nose := face*Vector3(x,soffit-.12,-.33)
		var heel := Vector3(bank*(core_wall+.33),soffit-4.93,clampf(nose.z,front-gap+.29,front-.32))
		g.box("plant_sill",heel,Vector3(.72,1.44,.61))
		g.rod("chase_steel",heel,nose,.43 if use==Use.PRINTWORKS else .58)
		_box(g,face,"plant_sill",Vector3(x,soffit+.026,-.27),Vector3(.58,.59,.83))
		_box(g,face,rib,Vector3(x,lintel-.34,-.047),Vector3(.38,1.78,.33))
	var workface := _frontage(gallery)
	_galleries(g,face,workface,corner,gallery[0].distance_to(gallery[1]),Vector2(soffit+1.20,lintel),use,sector)
	_service_back(g,first,second,core_wall,front-gap*.50,soffit)
	var end_face := Transform3D(Basis.IDENTITY,shoulders[1].lerp(shoulders[2],.55))
	var end_width := shoulders[1].distance_to(shoulders[2])
	var main: Vector3i = plan[2]
	var sign := DISPLAYS.cabinet_size(main.x,corner-.91,roof-lintel-2.91)
	var screen_limit := Vector2(lintel+sign.y*.5+.72,roof-sign.y*.5-.88)
	var screen_y := lerpf(screen_limit.x,screen_limit.y,.41 if use==Use.PRINTWORKS else .31)
	if crossing!=Vector3.ZERO:
		screen_y = clampf(crossing.z,screen_limit.x,screen_limit.y)
	var screen_mount := face.translated_local(Vector3(0,screen_y,.014))
	var program := DISPLAYS.illuminated_display(g,screen_mount,sign,main.y,.064,0.0,main.z,.65)
	_corner_bands(g,face,corner,Vector2(lintel,roof),Vector2(screen_y,sign.y),use)
	var arrival: Vector2i = plan[4]
	var district_screen := DISPLAYS.cabinet_size(arrival.x,minf(end_width*.56,6.82),6.40)
	var corner_plate := end_face.translated_local(Vector3(0,roof-district_screen.y*.5-2.9,.022))
	_screen_panel(g,corner_plate,district_screen,arrival.y,rib)
	var lower := _frontage(foot)
	var poster: Vector2i = plan[3]
	var street_print := DISPLAYS.cabinet_size(poster.x,corner*.82,6.7)
	_screen_panel(g,lower.translated_local(Vector3(0,-11.86-street_print.y*.5,0)),street_print,poster.y,rib)
	TOWERS._glass_bays(g,end_face,end_width*.87,soffit+.90,roof-district_screen.y-3.7,
		clampi(roundi(end_width/3.1),2,5),"tower_domestic" if use==Use.CINEMA else "tower_office",true,.74)
	return program

static func _outline(bank: float, left: float, right: float, front: float, depth: float, cut: Vector2) -> PackedVector3Array:
	return PackedVector3Array([Vector3(bank*left,0,front-cut.y),Vector3(bank*(left+cut.x),0,front),
		Vector3(bank*right,0,front),Vector3(bank*right,0,front-depth),Vector3(bank*left,0,front-depth)])

static func _course(mesh: SET.BUILDER.MeshBuilder, points: PackedVector3Array, extent: Vector2,
		wall: Material, deck: Material) -> void:
	var center := Vector3.ZERO
	for point in points:
		center += point
	center /= float(points.size())
	var sill := Vector3.UP*extent.x
	var top := Vector3.UP*extent.y
	for i in points.size():
		var a := points[i]
		var b := points[(i+1)%points.size()]
		var normal := (b-a).cross(Vector3.UP)
		if normal.dot((a+b)*.50-center)<0.0:
			normal = -normal
		mesh.quad(wall,a+sill,b+sill,b+top,a+top,normal)
		mesh._tri(deck,center+top,a+top,b+top,Vector3.UP,Vector2.INF,Vector2.INF,Vector2.INF)
		mesh._tri(wall,center+sill,a+sill,b+sill,Vector3.DOWN,Vector2.INF,Vector2.INF,Vector2.INF)

static func _frontage(points: PackedVector3Array) -> Transform3D:
	var edge := points[1]-points[0]
	var forward := Vector3(-signf(edge.x)*edge.z,0,absf(edge.x)).normalized()
	return Transform3D(Basis.looking_at(forward,Vector3.UP,true),(points[0]+points[1])*.50)

static func _crown(g: SET, bank: float, edge: float, back: float,
		front: float, gap: float, roof: float, use: int, sector: int) -> void:
	var shell := SET.BUILDER.MeshBuilder.new()
	# Seat the upper masses inside the podium's chamfered roof and short of both plot lines.
	var seat := Rect2(edge+3.75,front-gap+.43,back-edge-4.20,gap*.77-.43)
	match use:
		Use.CINEMA:
			_projection_loft(g,shell,bank,seat,roof,sector)
		Use.PRINTWORKS:
			_extraction_towers(g,shell,bank,seat,roof,sector)
		Use.CONCOURSE:
			_dispatch_lantern(g,shell,bank,seat,roof,sector)
	var upper := MeshInstance3D.new()
	upper.name = ["ProjectionLoft","PrintworksChimneys","DispatchLantern"][use]
	upper.mesh = shell.bake()
	g.root.add_child(upper)

static func _projection_loft(g: SET, shell: SET.BUILDER.MeshBuilder, bank: float,
		seat: Rect2, roof: float, sector: int) -> void:
	var width := seat.size.x
	var low := Rect2(seat.position,Vector2(width*.435,seat.size.y))
	var tall := Rect2(seat.position+Vector2(width*.449,seat.size.y*.036),
		seat.size*Vector2(.551,.83))
	var balcony := roof+(8.15 if sector==7 else 11.9)
	var shoulder := roof+(32.6 if sector==11 else 25.8)
	var roofline := shoulder+(13.8 if sector==7 else 21.1)
	_stack(g,shell,bank,low,Vector2(roof,balcony),"tower_sandstone",SKYLINE.RIBBON,sector)
	_stack(g,shell,bank,tall,Vector2(roof,shoulder),"tower_slate",SKYLINE.APARTMENTS,sector+8)
	var loft := Rect2(tall.position+tall.size*Vector2(.199,.066),tall.size*Vector2(.711,.756))
	_stack(g,shell,bank,loft,Vector2(shoulder,roofline),"signal_steel",SKYLINE.FINNED,sector+21)
	_plant_box(g,bank,loft,roofline,false)
	var edge_z := low.end.y-.29
	var bevel := minf(low.size.x*.198,2.64)
	var a := Vector3(bank*(low.position.x+bevel+.16),balcony+.02,edge_z)
	var b := Vector3(bank*(low.end.x-.34),balcony+.02,edge_z)
	g.rail(a,b,maxi(2,roundi(a.distance_to(b)/2.65)))
	var hood := (a+b)*.50+Vector3(0,.29,.058)
	g.box("tower_bronze",hood+Vector3.DOWN*.38,Vector3(a.distance_to(b)*.98,.51,.53))
	g.box("service_lens",hood+Vector3(0,-.133,.299),Vector3(a.distance_to(b)*.48,.091,.11))
	_plant_box(g,bank,low,balcony,true)

static func _extraction_towers(g: SET, shell: SET.BUILDER.MeshBuilder, bank: float,
		seat: Rect2, roof: float, sector: int) -> void:
	var width := seat.size.x
	var inner := Rect2(seat.position,seat.size*Vector2(.354,.93))
	var outer := Rect2(seat.position+Vector2(width*.559,.09),seat.size*Vector2(.441,.83))
	var short_top := roof+float({2:25,4:20,10:31}.get(sector,25))
	var tall_top := roof+float({2:56,4:74,10:61}.get(sector,56))
	var step := minf(short_top-3.8,roof+19.35)
	_stack(g,shell,bank,inner,Vector2(roof,short_top),"tower_bronze",SKYLINE.MECHANICAL,sector)
	_stack(g,shell,bank,outer,Vector2(roof,step),"tower_slate",SKYLINE.MECHANICAL,sector+13)
	var flue := Rect2(outer.position+outer.size*Vector2(.132,.082),outer.size*Vector2(.787,.805))
	_stack(g,shell,bank,flue,Vector2(step,tall_top),"tower_slate",SKYLINE.FINNED,sector+31)
	_plant_box(g,bank,flue,tall_top,true)
	_plant_box(g,bank,inner,short_top,true)
	var walk_z := maxf(inner.position.y,outer.position.y)+minf(inner.size.y,outer.size.y)*.44
	var deck := Vector3(bank*(inner.end.x+outer.position.x)*.50,roof+7.25,walk_z)
	var gap := outer.position.x-inner.end.x
	var depth := minf(2.12,inner.size.y*.58)
	g.box("tower_bronze",deck,Vector3(gap+.35,.47,depth))
	for edge: float in [-1.0,1.0]:
		var rail := deck+Vector3(0,.25,edge*depth*.43)
		g.rail(rail-Vector3.RIGHT*gap*.50,rail+Vector3.RIGHT*gap*.50,maxi(2,roundi(gap/2.20)))
		var bearing := rail+Vector3(edge*gap*.50,-2.85,0)
		g.rod("chase_steel",bearing,rail+Vector3(-edge*gap*.12,-.45,0),.27)
	var hood := deck+Vector3(0,-.36,depth*.24)
	g.box("waymark",hood,Vector3(gap*.47,.080,.21))
	_exhaust_pipe(g,bank,inner,roof,short_top,.53)
	_exhaust_pipe(g,bank,outer,roof,step,.41)

static func _dispatch_lantern(g: SET, shell: SET.BUILDER.MeshBuilder, bank: float,
		seat: Rect2, roof: float, sector: int) -> void:
	var width := seat.size.x
	var tower_base := Rect2(seat.position,seat.size*Vector2(.281,.906))
	var wall_base := Rect2(seat.position+Vector2(width*.661,seat.size.y*.047),
		seat.size*Vector2(.339,.864))
	var bridge := roof+10.84+float(sector%4)*1.26
	var shoulder := bridge+12.75
	var top := shoulder+(26.4 if sector==3 else 17.2)
	_stack(g,shell,bank,tower_base,Vector2(roof,bridge),"tower_bronze",SKYLINE.FINNED,sector)
	_stack(g,shell,bank,wall_base,Vector2(roof,bridge),"tower_slate",SKYLINE.MECHANICAL,sector+15)
	var cab := Rect2(seat.position+seat.size*Vector2(.065,.061),seat.size*Vector2(.904,.813))
	_stack(g,shell,bank,cab,Vector2(bridge,shoulder),"tower_sandstone",SKYLINE.RIBBON,sector+30)
	var roof_house := Rect2(cab.position+cab.size*Vector2(.365,.120),cab.size*Vector2(.578,.677))
	_stack(g,shell,bank,roof_house,Vector2(shoulder,top),"tower_slate",SKYLINE.FINNED,sector+42)
	_plant_box(g,bank,roof_house,top,false)
	var cut_width := wall_base.position.x-tower_base.end.x
	var fascia := Vector3(bank*(tower_base.end.x+wall_base.position.x)*.50,bridge-.19,cab.end.y-.24)
	g.box("chase_steel",fascia,Vector3(cut_width+.37,.41,.68))
	g.box("waymark",fascia+Vector3(0,-.199,.342),Vector3(cut_width*.731,.079,.086))
	for side: float in [-1.0,1.0]:
		var foot := fascia+Vector3(side*cut_width*.52,-4.84,-.34)
		var head := fascia+Vector3(side*cut_width*.14,-.21,0)
		g.rod("plant_sill",foot,head,.41)
		g.box("signal_steel",foot,Vector3(.75,1.17,.53))
	var light := LIGHTING._wash(g.root,"DispatchVentLight",fascia+Vector3(0,-.377,.19),
		fascia+Vector3(bank*cut_width*.24,-8.6,-.98),Color("adcae0"),18.6,17.4,35.0,.63)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 139.0
	light.distance_fade_length = 38.0

static func _stack(g: SET, shell: SET.BUILDER.MeshBuilder, bank: float,
		site: Rect2, heights: Vector2, finish: String, glazing: int, seed: int) -> void:
	var bevel := Vector2(minf(site.size.x*.198,2.64),site.size.y*.172)
	var hull := _outline(bank,site.position.x,site.end.x,site.end.y,site.size.y,bevel)
	_course(shell,hull,heights,g.surfaces[finish],g.surfaces.roof_zinc)
	var cap := hull[1].lerp(hull[2],.50)+Vector3(0,heights.y-.29,-.08)
	g.box("tower_bronze",cap,Vector3(hull[1].distance_to(hull[2])*.82,.46,.57))
	var floors := heights+Vector2(.67,-.91)
	var end_face := Transform3D(Basis.IDENTITY,hull[1].lerp(hull[2],.50))
	SKYLINE.build(g,end_face,hull[1].distance_to(hull[2]),floors,glazing,seed)
	var facing_lane := Transform3D(Basis(Vector3.UP,-bank*PI*.50),hull[4].lerp(hull[0],.50))
	SKYLINE.build(g,facing_lane,hull[4].distance_to(hull[0]),floors,glazing,seed+5)

static func _plant_box(g: SET, bank: float, site: Rect2, roof: float, fan: bool) -> void:
	var at := Vector3(bank*site.get_center().x,roof,site.get_center().y)
	var size := Vector3(site.size.x*.45,2.45 if fan else 1.36,site.size.y*.56)
	var head := at+Vector3.UP*size.y
	g.box("signal_steel",at+Vector3.UP*size.y*.50,size)
	g.box("roof_flashing",head+Vector3.UP*.048,Vector3(size.x+.27,.14,size.z+.17))
	for slot in 3:
		var blade := at+Vector3(0,size.y*(.27+float(slot)*.21),size.z*.50+.056)
		g.box("tower_bronze",blade,Vector3(size.x*.79,.107,.14))
	var pole := at+Vector3(bank*size.x*.365,size.y-.083,-size.z*.22)
	g.rod("chase_steel",pole,pole+Vector3.UP*2.67,.171)
	g.globe("ad_coral",pole+Vector3.UP*2.70,Vector3.ONE*.19)

static func _exhaust_pipe(g: SET, bank: float, site: Rect2, roof: float, top: float, diameter: float) -> void:
	var lip := Vector3(bank*(site.position.x+site.size.x*.74),roof+1.80,site.end.y)
	var end := Vector3(lip.x,top-2.12,lip.z+.38)
	var pipe := PIPES.for_section(g.root) as PIPES
	pipe.add_pipe(PackedVector3Array([lip-Vector3.BACK*.09,lip+Vector3.BACK*.38,end,end-Vector3.BACK*.54]),
		Transform3D.IDENTITY,g.surfaces.tower_bronze,diameter)
	for fraction: float in [.23,.56,.78]:
		var foot := (lip+Vector3.BACK*.38).lerp(end,fraction)
		g.box("chase_steel",foot-Vector3.BACK*.177,Vector3(diameter+.23,.19,.44))

static func _galleries(g: SET, front: Transform3D, inner: Transform3D, width: float, inside_width: float,
		arcade: Vector2, use: int, sector: int) -> void:
	var tread := arcade.x
	var head := arcade.y-arcade.x
	var casing: String = FASCIA[use]
	var glass := "arcade_glass_ice" if use==Use.CONCOURSE else "arcade_glass_amber"
	var bays: int = [4,5,3][use]
	var pitch := inside_width*.88/float(bays)
	g.rail(front*Vector3(-width*.47,tread,.018),front*Vector3(width*.47,tread,.018),maxi(2,ceili(width/1.93)))
	for bay in bays:
		var x := (float(bay)+.50-float(bays)*.50)*pitch
		var y := tread+head*.54
		var pane := Vector3(x,y,.055)
		var bay_glass := "closed_upper_glass" if (bay+sector)%5==0 else glass
		_box(g,inner,"plant_sill",pane,Vector3(pitch-.064,head*.67,.14))
		g.piece(g.pane_mesh,bay_glass,inner*(pane+Vector3.BACK*.089),Vector3(pitch-.211,head*.60,1),inner.basis)
		if use==Use.PRINTWORKS:
			for louver: int in 4:
				_box(g,inner,"chase_steel",pane+Vector3(0,(float(louver)-1.5)*.31,.142),Vector3(pitch-.30,.103,.14))
		else:
			_box(g,inner,"tower_bronze",pane+Vector3(-pitch*.17,0,.15),Vector3(.096,head*.63,.18))
		_box(g,inner,casing,Vector3(x,arcade.y-.30,.186),Vector3(pitch-.21,.32,.41))
	for side: float in [-1.0,1.0]:
		var col := Vector3(side*width*.409,tread+head*.50,-.16)
		_box(g,front,"tower_bronze",col,Vector3(.42,head+.074,.54))
		_box(g,front,"plant_sill",col+Vector3.DOWN*(head*.50-.14),Vector3(.55,.26,.65))
	var cap := Vector3(width*.152,arcade.y-.164,.181)
	_box(g,front,"chase_steel",cap,Vector3(width*.58,.31,.41))
	_box(g,front,LENS[use],cap+Vector3(0,-.146,.085),Vector3(width*.47,.059,.27))
	var source := front*(cap+Vector3.DOWN*.216)
	var tint := Color("a5c5d7") if use==Use.CONCOURSE else Color("ffc48d")
	var light := LIGHTING._wash(g.root,"MediaGalleryLight",source,inner*Vector3(0,tread+.21,.13),tint,14.2,11.8,52.0,.52)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 102.0
	light.distance_fade_length = 38.0

static func _corner_bands(g: SET, frame: Transform3D, width: float, height: Vector2, sign: Vector2, use: int) -> void:
	var y := sign.x-sign.y*.5-.53
	var strip: String = LENS[use]
	_box(g,frame,"signal_steel",Vector3(0,y,.078),Vector3(width*.92,.28,.39))
	for i in range(7):
		var x := (float(i)-3.0)*width*.12
		if i in [0,3,6] or use==Use.CONCOURSE:
			_box(g,frame,strip,Vector3(x,y,.302),Vector3(width*(.069 if i%2==0 else .041),.074,.064))
	var rail := Vector3(-width*.47,(height.x+height.y)*.50,.081)
	_box(g,frame,"tower_bronze",rail,Vector3(.31,height.y-height.x-.128,.27))
	g.rod("plant_oxide",frame*(rail+Vector3(0,height.x-rail.y+.18,.27)),
		frame*(rail+Vector3(0,height.y-rail.y-.64,.27)),.124)

static func _screen_panel(g: SET, frame: Transform3D, size: Vector2, campaign: int, casing: String) -> void:
	_box(g,frame,"plant_sill",Vector3(0,0,.093),Vector3(size.x+.33,size.y+.41,.25))
	_box(g,frame,casing,Vector3(0,0,.231),Vector3(size.x+.201,size.y+.251,.074))
	g.piece(g.pane_mesh,DISPLAYS.display_finish(g,campaign,size,frame.origin.y),frame*Vector3(0,0,.28),
		Vector3(size.x,size.y,1),frame.basis)
	for x: float in [-.379,.379]:
		var anchor := Vector3(size.x*x,-size.y*.50-.212,.110)
		_box(g,frame,"chase_steel",anchor,Vector3(.32,.56,.37))

static func _service_back(g: SET, first: TOWERS.Parcel, second: TOWERS.Parcel, wall: float, z: float, top: float) -> void:
	var bank := first.bank
	var frame := first.frontage_frame(0,-z)
	frame.origin.x = bank*wall
	var span := second.start-first.end-2.0
	var pipe := PIPES.for_section(g.root) as PIPES
	var intake := Vector3(span*.275,-22.41,.16)
	pipe.add_pipe(PackedVector3Array([intake+Vector3.FORWARD*.34,intake+Vector3.BACK*.78,
		Vector3(intake.x,top-2.04,.94),Vector3(intake.x,top-2.04,-.086)]),frame,g.surfaces.plant_oxide,.36)
	for height: float in [-14.8,-3.55,top-2.04]:
		_box(g,frame,"chase_steel",Vector3(intake.x,height,.38),Vector3(.39,.27,.77))
	var control := Vector3(-span*.133,TOWERS.STREET_LEVEL+1.17,.158)
	_box(g,frame,"tower_bronze",control,Vector3(1.09,2.23,.42))
	_box(g,frame,"tin_gray",control+Vector3.BACK*.221,Vector3(.89,1.98,.093))
	_box(g,frame,"service_lens",control+Vector3(0,.37,.28),Vector3(.246,.112,.069))

static func _box(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
