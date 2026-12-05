extends RefCounted

const Set := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const Egress := preload("res://scripts/preview/prologue_08_taxi/taxi_egress.gd")
const STREET_Y := -54.5
const SERVICE_WALKS := [
	Vector3(49.7,-39.8,1.8), Vector3(13.8,-34.7,-1.4), Vector3(-19.9,-37.9,2.4),
	Vector3(-51.8,-39.0,-2.9), Vector3(-84.3,-35.9,1.8), Vector3(-113.0,-37.4,-1.1),
	Vector3(-143.8,-34.6,2.2), Vector3(-176.9,-38.8,-2.2),
]

static func build(g: Set, north: Array, south: Array, tower_feet: float, west: float, east: float) -> void:
	var length := east-west
	var center_x := (west+east)*.5
	var lane_count := roundi(length/8.6)
	var court_count := roundi(length/21.7)
	g.box("asphalt_roof",Vector3(center_x,STREET_Y-.33,0),Vector3(length,.66,168.0))
	for side: float in [-1.0,1.0]:
		g.box("lower_precast",Vector3(center_x,STREET_Y+.13,side*10.8),Vector3(length,.26,13.8))
		g.box("podium",Vector3(center_x,STREET_Y+.23,side*3.93),Vector3(length,.30,.29))
		for lane_index in lane_count:
			var x := west+(float(lane_index)+.5)*length/float(lane_count)
			g.box("brass",Vector3(x,STREET_Y+.014,side*1.24),Vector3(2.46,.026,.106))
		for section in court_count:
			var court_x := west+(float(section)+.5)*length/float(court_count)
			_service_court(g,court_x,side,section)
	var spans := plan_service_walkways(north,south,tower_feet)
	var doors := PackedVector3Array()
	for span in spans:
		doors.append_array(span)
	for index in north.size():
		_foundation(g,north[index],1.0,tower_feet,index,doors)
	for index in south.size():
		_foundation(g,south[index],-1.0,tower_feet,index+3,doors)
	Egress.build(g,spans,[])

static func plan_service_walkways(north: Array, south: Array, tower_feet: float) -> Array[PackedVector3Array]:
	var spans: Array[PackedVector3Array] = []
	for site: Vector3 in SERVICE_WALKS:
		var a := _service_door_slot(north,0,site.x-site.z*.5,tower_feet)
		var b := _service_door_slot(south,3,site.x+site.z*.5,tower_feet)
		var floor_y := minf(site.y,minf(a.y,b.y)-Egress.DOOR_HEIGHT-.31)
		spans.append(PackedVector3Array([
			Vector3(a.x,floor_y,a.z),
			Vector3(b.x,floor_y,b.z),
		]))
	return spans

static func _service_door_slot(bank: Array, shift: int, requested: float, tower_feet: float) -> Vector3:
	var index := Egress.building_index(bank,requested)
	var site: Vector4 = bank[index]
	if site.y<11.0:
		return Vector3(clampf(requested,Egress.left_slot(site),Egress.right_slot(site)),tower_feet,
			site.z-signf(site.z)*.04)
	var annex := _annex_site(site,tower_feet,index+shift)
	# The annex is the outermost wall. Keep the bridge mouth between its two pillars.
	var inner := annex.y*.38-Egress.LANDING_WIDTH*.5-.32
	return Vector3(clampf(requested,annex.x-inner,annex.x+inner),annex.w,annex.z)

static func _annex_depth(variant: int) -> float:
	return 2.94+float(variant%4)*.61

static func _annex_site(site: Vector4, tower_feet: float, variant: int) -> Vector4:
	var width := site.y*(.47+float(variant%3)*.092)
	var x := site.x+(site.y-width)*(.31 if variant%2==0 else -.29)
	var front_z := site.z-signf(site.z)*(_annex_depth(variant)-.26)
	var roof := tower_feet-.94-float(variant%5)*1.37
	return Vector4(x,width,front_z,roof)

static func _foundation(g: Set, site: Vector4, toward: float, tower_feet: float, variant: int, entrances: PackedVector3Array) -> void:
	var depth := 7.0+float(variant%3)*1.65
	var front_z := site.z+toward*.04
	var thickness := tower_feet-STREET_Y
	var cladding := "lower_precast" if variant%3==1 else "podium"
	var doors := Egress.openings_on(entrances,Vector4(site.x,site.y,front_z,site.w))
	var left := site.x-site.y*.5
	Egress.wall(g,cladding,Rect2(left,STREET_Y-.03,site.y,thickness+.06),front_z,toward,depth,doors)
	var band := Vector3(site.x,tower_feet-.22,front_z+toward*.13)
	g.box("iron",band,Vector3(site.y+.13,.26,.44))
	var service_lamp := band+Vector3(site.y*.21,-.70-float(variant%4)*.37,toward*.11)
	g.box("iron",service_lamp,Vector3(.96,.22,.29))
	g.box("table_light" if variant%3==0 else "tube_mint",service_lamp+Vector3.BACK*toward*.154,
		Vector3(.69,.09,.075))
	if variant%5==1:
		g.lamp(service_lamp+Vector3(0,-.36,toward*.77),Color("c29a72"),1.42,4.6)
	var orientation := Basis(Vector3.UP,0.0 if toward>0 else PI)
	var bays := maxi(1,floori(site.y/3.11))
	var pitch := site.y/float(bays)
	for floor_index in 5:
		var y := tower_feet-2.00-float(floor_index)*3.92
		Egress.trimmed_wall(g,cladding,Rect2(left-.035,y-1.445,site.y+.07,.29),front_z+toward*.16,.48,doors)
		for bay in bays:
			var x := site.x+(float(bay)+.5-float(bays)*.5)*pitch
			if Egress.covers_opening(doors,Rect2(x-.85,y-.46,1.70,.92)):
				continue
			var vent := Vector3(x,y,front_z+toward*.088)
			g.box("iron",vent,Vector3(1.64,.85,.18))
			if (bay+floor_index*2+variant)%4==0:
				g.piece(g.pane_mesh,"room_glass",vent+Vector3.BACK*toward*.098,Vector3(1.42,.67,1.0),orientation)
			else:
				for slat in 3:
					var rib := vent+Vector3(0,(float(slat)-1.0)*.172,toward*.114)
					g.box("black",rib,Vector3(1.38,.082,.082))
	if site.y>=11.0:
		_loading_annex(g,site,toward,_annex_site(site,tower_feet,variant),variant,entrances)

static func _loading_annex(g: Set, site: Vector4, toward: float, annex: Vector4, variant: int,
		entrances: PackedVector3Array) -> void:
	var width := annex.y
	var depth := _annex_depth(variant)
	var x := annex.x
	var level := annex.w
	var face_z := annex.z
	var center_z := face_z-toward*depth*.5
	var footprint := Rect2(x-width*.5,center_z-depth*.5,width,depth)
	var doors := Egress.openings_on(entrances,annex)
	Egress.wall(g,"podium",Rect2(footprint.position.x,STREET_Y,width,level-STREET_Y),face_z,toward,depth,doors)
	g.roof_surface(footprint.grow(-.09),level,"cast_roof" if variant%3==0 else "adjacent_roof")
	g.box("iron",Vector3(x,level-.14,face_z),Vector3(width+.12,.33,.53))
	for side: float in [-1.0,1.0]:
		var support := Vector3(x+side*width*.38,(level+STREET_Y)*.5,face_z+toward*.15)
		g.box("lower_precast",support,Vector3(.53,level-STREET_Y,.50))
	var lip := Vector3(x,level+.035,face_z-toward*.13)
	g.rail(lip-Vector3.RIGHT*width*.47,lip+Vector3.RIGHT*width*.47,maxi(2,ceili(width/2.17)))
	var vent := Vector3(x+width*.18,level+.38,center_z-toward*.47)
	g.box("painted_rail",vent,Vector3(1.31,.70,.98))
	for rib in 5:
		g.box("black",vent+Vector3(.49-float(rib)*.24,.357,0),Vector3(.094,.038,.77))
	g.rod("iron",vent-Vector3(0,.18,toward*.58),Vector3(vent.x,level-.49,site.z),.24)
	var door := Vector3(x,STREET_Y+1.64,face_z+toward*.027)
	g.box("soot_plaster",door,Vector3(2.51,3.28,.17))
	for slat in 7:
		g.box("painted_rail",door+Vector3(0,-1.25+float(slat)*.42,toward*.092),Vector3(2.38,.14,.075))
	var light := Vector3(x-width*.15,level-.68,face_z+toward*.115)
	g.box("table_light" if variant%3==0 else "tube_mint",light,Vector3(.55,.10,.19))
	if variant%4==1:
		g.lamp(lip+Vector3(-width*.19,1.21,-toward*.72),Color("dabc93"),1.54,5.5)

static func _service_court(g: Set, x: float, side: float, index: int) -> void:
	var height := 5.6+float(index%5)*1.55
	var z := side*(23.0+float(index%3)*6.1)
	var width := 10.7+float(index%4)*1.17
	var roof := STREET_Y+height
	g.box("podium",Vector3(x,STREET_Y+height*.5,z),Vector3(width,height,10.6))
	g.roof_surface(Rect2(x-width*.5+.08,z-5.18,width-.16,10.36),roof,"asphalt_roof")
	g.box("lower_precast",Vector3(x+width*.19,roof+.57,z-side*1.59),Vector3(width*.42,1.14,3.75))
	var yard := Vector3(x-width*.3,STREET_Y+.071,z-side*6.83)
	g.box("cast_roof",yard,Vector3(width*.61,.14,2.82))
	g.box("tube_gold",Vector3(x+width*.35,roof-.63,z-side*5.37),Vector3(.84,.095,.20))

