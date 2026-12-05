extends RefCounted
## Inhabited roofs along the east side of the air street. All heights are relative to the diner.
const Set := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const Signs := preload("res://scripts/preview/rooftop_diner/shop_signs.gd")
const Elevated := preload("res://scripts/preview/elevated_street_art.gd")
const TEA_ROOF := Rect2(11.12,-10.50,7.2,9.78)
const LAUNDRY_ROOF := Rect2(12.66,2.58,8.75,8.62)
const NORTH_ROOF := Rect2(11.04,-24.6,8.45,10.4)
const TEA_LEVEL := -3.68
const LAUNDRY_LEVEL := -6.44
const NORTH_LEVEL := -1.55
const PASSAGE_WEST := Vector3(5.22,-6.41,-4.44)
const PASSAGE_EAST := Vector3(10.86,-6.41,-2.48)
const NORTH_AIRWAY := Rect2(1.42,-13.85,47.8,3.13)
const SOUTH_AIRWAY := Rect2(-44,6.49,92,2.80)
const MIST := preload("res://shaders/preview/rooftop_air_mist.gdshader")

static func build(g: Set, street_y: float) -> void:
	var tea := Vector3(14.59,TEA_LEVEL,-6.78)
	_shop(g,tea,4.8,"teal")
	Signs.tea_seal(g,tea+Vector3(-2.16,3.02,1.19))
	_terrace(g,TEA_ROOF,TEA_LEVEL)
	_table(g,Vector3(12.9,TEA_LEVEL,-2.71))
	_bench(g,Vector3(16.24,TEA_LEVEL,-1.55))
	_planter(g,Vector3(11.66,TEA_LEVEL,-4.74))
	_planter(g,Vector3(17.75,TEA_LEVEL,-2.88))
	var laundry := Vector3(15.63,LAUNDRY_LEVEL,7.48)
	_shop(g,laundry,4.72,"oxblood")
	Signs.laundry(g,laundry)
	_terrace(g,LAUNDRY_ROOF,LAUNDRY_LEVEL)
	_clothes_line(g,laundry+Vector3(-1.98,1.86,-3.59),laundry+Vector3(2.28,1.94,-3.59))
	# The bridge meets the tea terrace at grade and the laundry's upper landing across the alley.
	var landing := Vector3(15.38,TEA_LEVEL,3.82)
	g.box("iron",landing-Vector3.UP*0.09,Vector3(2.42,0.18,2.52))
	for x: float in [-0.96,0.96]:
		g.rod("iron",landing+Vector3(x,-2.76,0.85),landing+Vector3(x,0.0,0.85),0.13)
	g.box("slate",landing+Vector3(0,0.35,1.19),Vector3(2.42,0.70,0.13))
	_bridge(g,Vector3(15.38,TEA_LEVEL,-0.79),landing-Vector3.BACK*1.20)
	# An additional storey and an inhabited roof above it mark the opposite side of the junction.
	var north := Vector3(15.05,NORTH_LEVEL,-20.54)
	g.box("panel_wall",north+Vector3.UP*1.48,Vector3(5.35,2.96,4.54))
	for x: float in [-1.32,1.32]:
		g.window(Set.CASEMENT,north+Vector3(x,1.48,2.27),Vector2(1.77,1.42),0.0,Vector2(2.64,2.86))
	_shop(g,north+Vector3(0.40,2.99,-0.31),3.85,"slate")
	_terrace(g,NORTH_ROOF,NORTH_LEVEL)
	_clothes_line(g,north+Vector3(-2.8,1.76,3.55),north+Vector3(1.46,1.76,3.55))
	_planter(g,north+Vector3(-2.89,0,2.45))
	# A resident's roof just below the south railing gives the opposite view a near layer too.
	var south := Vector3(-3.50,-1.22,13.94)
	_shop(g,south,3.85,"slate")
	_clothes_line(g,south+Vector3(-2.20,1.43,-2.44),south+Vector3(1.69,1.53,-2.44))
	_planter(g,south+Vector3(2.50,0,-1.95))
	_street_front(g,TEA_ROOF,TEA_LEVEL,true)
	_street_front(g,LAUNDRY_ROOF,LAUNDRY_LEVEL,false)
	_street_front(g,NORTH_ROOF,NORTH_LEVEL,false)
	_lower_passage(g)
	_build_service_corner(g,street_y)
	_night_market(g)

static func _build_service_corner(g: Set, street_y: float) -> void:
	# The tea terrace occupies the podium of this attached apartment stair core.
	var footprint := Rect2(17.18,-10.47,3.38,3.73)
	var cap := 7.0
	var center := footprint.get_center()
	var height := cap-street_y
	g.box("panel_wall",Vector3(center.x,street_y+height*.5,center.y),Vector3(footprint.size.x,height,footprint.size.y))
	g.roof_surface(footprint.grow(-.09),cap,"cast_roof")
	g.box("iron",Vector3(center.x,cap-.13,center.y),Vector3(footprint.size.x+.17,.32,footprint.size.y+.15))
	var machine := Vector3(center.x+.38,cap,center.y-.45)
	g.box("slate",machine+Vector3.UP*.43,Vector3(1.82,.86,1.77))
	for grille in 5:
		g.box("painted_rail",machine+Vector3(0,.20+float(grille)*.113,.91),Vector3(1.51,.038,.09))
	for row in 4:
		var y := cap-1.58-float(row)*2.58
		g.window(Set.DOUBLE_WINDOW,Vector3(center.x,y,footprint.end.y+.007),
			Vector2(2.25,1.08),0.0,Vector2(2.77,2.58),"panel_wall")
		g.window(Set.NARROW_WINDOW,Vector3(footprint.position.x-.007,y,center.y),
			Vector2(1.67,1.35),-PI*.5,Vector2(2.68,2.58),"panel_wall")
		g.box("iron",Vector3(center.x,y-.84,footprint.end.y+.18),Vector3(3.22,.11,.39))
	var drop := Vector3(footprint.position.x-.18,cap-.20,footprint.position.y+.30)
	g.rod("iron",drop,Vector3(drop.x,TEA_LEVEL+.13,drop.z),.19)

	# This switchgear core rises from the facilities beneath the cross street.
	var substation := Rect2(7.80,-10.54,2.32,3.82)
	var service_roof := -6.16
	var service_center := substation.get_center()
	var service_height := service_roof-street_y
	g.box("panel_wall",Vector3(service_center.x,street_y+service_height*.5,service_center.y),
		Vector3(substation.size.x,service_height,substation.size.y))
	g.roof_surface(substation.grow(-.10),service_roof,"asphalt_roof")
	var hatch := Vector3(service_center.x,service_roof+.40,service_center.y-.37)
	g.box("slate",hatch,Vector3(1.60,.79,2.29))
	for rib in 5:
		g.box("zinc",hatch+Vector3((float(rib)-2.0)*.29,.398,0),Vector3(.037,.030,2.12))
	for row in 3:
		var level := service_roof-1.39-float(row)*2.84
		g.window(Set.NARROW_WINDOW,Vector3(service_center.x,level,substation.end.y+.006),Vector2(1.28,1.06))
		g.box("iron",Vector3(service_center.x,level-1.16,substation.end.y+.10),Vector3(2.31,.18,.28))
	g.lamp(Vector3(service_center.x,service_roof-1.06,substation.end.y+.49),Color("dda877"),1.53,4.4)

	# Utility feeds drop below the residents' passage and run from wall to wall.
	Elevated.utility_span(g,Vector3(4.84,-9.75,-4.01),Vector3(TEA_ROOF.position.x,-9.75,-3.08),.57,.78)
	Elevated.utility_span(g,Vector3(4.84,-13.70,-1.72),Vector3(TEA_ROOF.position.x,-13.70,-2.40),.43,.61)
	Elevated.cable_bundle(g,Vector3(4.85,-8.10,-3.31),Vector3(TEA_ROOF.position.x,-7.73,-1.32),.70)
	Elevated.picture_screen(g,Transform3D(Basis.IDENTITY,Vector3(12.9,-7.82,TEA_ROOF.end.y)),
		Elevated.Campaign.OCTANT,3.30,.31)
	var wall := Basis(Vector3.UP,-PI*.5)
	Elevated.picture_screen(g,Transform3D(wall,Vector3(LAUNDRY_ROOF.position.x,-14.10,5.81)),
		Elevated.Campaign.BAMBOO,1.73,.21)

static func _shop(g: Set, p: Vector3, width: float, paint: String) -> void:
	var edge := width*0.5
	g.box("panel_wall",p+Vector3(0,1.19,-1.27),Vector3(width,2.38,0.15))
	for side: float in [-1.0,1.0]:
		g.box("plaster",p+Vector3(side*(edge-0.07),1.19,0),Vector3(0.14,2.38,2.62))
		g.box("iron",p+Vector3(side*edge,1.18,1.43),Vector3(0.075,2.36,0.075))
	# A solid sill, mullions and a shallow lit room survive a high viewing angle.
	g.box(paint,p+Vector3(0.45,0.45,1.23),Vector3(width-1.03,0.90,0.19))
	g.box("iron",p+Vector3(0.46,0.94,1.34),Vector3(width-0.92,0.08,0.33))
	for x: float in [-edge+1.01,0.50,edge-0.12]:
		g.box("iron",p+Vector3(x,1.47,1.23),Vector3(0.075,1.08,0.085))
	g.box("iron",p+Vector3(0.45,1.96,1.23),Vector3(width-0.94,0.07,0.13))
	g.window(Set.DOUBLE_WINDOW,p+Vector3(0.03,1.46,-1.16),Vector2(width-0.45,1.39),0.0,Vector2(width-0.04,2.35),"plaster")
	g.box("tar",p+Vector3(0.31,0.89,0.32),Vector3(width-1.18,0.12,0.73))
	if paint=="teal":
		for i in 3:
			g.drum("teal" if i==1 else "brass",p+Vector3(0.18+i*0.22,1.07,0.50),Vector3(0.16,0.22,0.16))
			g.drum("iron",p+Vector3(0.18+i*0.22,1.19,0.50),Vector3(0.17,0.026,0.17))
	elif paint=="oxblood":
		for i in 3:
			g.cushion("ivory" if i!=1 else "teal",p+Vector3(0.57+0.025*i,0.997+i*0.073,0.53),
				Vector3(0.39,0.079,0.28),0.035)
	# Capped roofs drain toward the metal gutter, with different coverings by shop.
	var pitch := Basis(Vector3.RIGHT,0.075)
	var roof := p+Vector3(0,2.49,-0.08)
	g.piece(g.box_mesh,"facade_concrete",roof-pitch*Vector3.UP*.023,Vector3(width+0.37,0.18,2.91),pitch)
	var covering := "asphalt_roof" if paint=="oxblood" else "cast_roof"
	g.piece(g.box_mesh,covering,roof+pitch*Vector3.UP*.073,Vector3(width+0.32,.055,2.87),pitch)
	for side: float in [-1.0,1.0]:
		g.piece(g.box_mesh,"painted_rail",roof+pitch*Vector3(side*(edge+.18),.079,0),Vector3(.087,.119,2.94),pitch)
	var gutter := roof+pitch*Vector3(0,.018,1.50)
	g.box("painted_rail",gutter,Vector3(width+.44,.13,.15))
	g.rod("iron",gutter-Vector3.RIGHT*(edge+.18),gutter+Vector3.RIGHT*(edge+.18),.073)
	var downspout := gutter+Vector3(edge+.12,0,.015)
	g.rod("zinc",downspout,downspout+Vector3(0.0,-2.15,-.18),.122)
	for drop: float in [.48,1.72]:
		g.box("iron",downspout+Vector3(0.0,-drop,-.05),Vector3(.17,.068,.20))
	var vent := roof+pitch*Vector3(-edge+.72,.09,-.77)
	g.box("iron",vent+Vector3.UP*.12,Vector3(.58,.27,.64))
	g.box("painted_rail",vent+Vector3(0,.14,.32),Vector3(.48,.16,.043))
	for slat in 3:
		g.box("zinc",vent+Vector3(0,.09+slat*.05,.349),Vector3(.46,.024,.035))
	g.piece(g.box_mesh,"zinc",vent+Vector3.UP*.273,Vector3(.74,.087,.81),pitch)
	g.box(paint,p+Vector3(0,2.18,1.56),Vector3(width+0.24,0.40,0.14))
	if paint=="teal":
		Signs.place_diner_face(g,4,p+Vector3(0,2.18,1.645),Vector2(width+0.10,0.36))
		g.box("neon_jade",p+Vector3(0,2.01,1.65),Vector3(width-1.27,0.023,0.029))
	elif paint=="oxblood":
		Signs.place_diner_face(g,5,p+Vector3(0,2.18,1.645),Vector2(width+0.10,0.36))
	if paint!="slate":
		g.lamp(p+Vector3(0,1.80,1.54),Color("ffd094"),1.55,3.4)
	g.drum("iron",roof+Vector3(edge-0.45,0.22,-0.77),Vector3(0.23,0.38,0.23))
	g.drum("slate",roof+Vector3(edge-0.45,0.44,-0.77),Vector3(0.38,0.09,0.38))

static func _terrace(g: Set, area: Rect2, y: float) -> void:
	var sw := Vector3(area.position.x+0.16,y,area.end.y-0.16)
	var nw := Vector3(sw.x,y,area.position.y+0.16)
	var se := Vector3(area.end.x-0.16,y,sw.z)
	g.rail(nw,sw,4)
	if area==TEA_ROOF:
		g.rail(sw,Vector3(14.51,y,sw.z),2)
		g.rail(Vector3(16.25,y,sw.z),se,1)
	else:
		g.rail(sw,se,3)
	g.box("slate",(nw+sw)*0.5+Vector3.UP*0.10,Vector3(0.15,0.20,sw.z-nw.z))

static func _bridge(g: Set, a: Vector3, b: Vector3) -> void:
	var center := (a+b)*0.5
	var length := a.distance_to(b)
	g.box("slate",center-Vector3.UP*0.10,Vector3(1.75,0.20,length))
	for side: float in [-0.85,0.85]:
		var offset := Vector3.RIGHT*side
		g.rail(a+offset,b+offset,3)
		g.rod("iron",a+offset-Vector3.UP*0.48,b+offset-Vector3.UP*0.48,0.09)
		for i in 3:
			var foot := a.lerp(b,i/3.0)+offset
			g.rod("iron",foot-Vector3.UP*0.45,foot+Vector3(0,-0.09,length/3.0),0.065)
		g.box("table_light",center+offset+Vector3.UP*0.77,Vector3(0.06,0.045,length*0.81))

static func _lower_passage(g: Set) -> void:
	# A residents' passage joins the lower diner floor to the tea house access gallery.
	var along := (PASSAGE_EAST-PASSAGE_WEST).normalized()
	var side := Vector3.UP.cross(along)
	var turn := Basis(side,Vector3.UP,along)
	var length := PASSAGE_WEST.distance_to(PASSAGE_EAST)
	var center := (PASSAGE_WEST+PASSAGE_EAST)*0.5
	g.piece(g.box_mesh,"slate",center-Vector3.UP*0.10,Vector3(1.48,0.20,length),turn)
	for hand: float in [-1.0,1.0]:
		var offset := side*hand*0.72
		var a := PASSAGE_WEST+offset
		var b := PASSAGE_EAST+offset
		g.rail(a,b,5)
		g.rod("iron",a-Vector3.UP*0.44,b-Vector3.UP*0.44,0.105)
		for bay in 5:
			g.rod("iron",a.lerp(b,bay/5.0)-Vector3.UP*0.42,a.lerp(b,(bay+1)/5.0)-Vector3.UP*0.09,0.058)
	for t: float in [0.17,0.80]:
		var foot := PASSAGE_WEST.lerp(PASSAGE_EAST,t)+side*0.69
		g.rod("iron",foot,foot+Vector3.UP*1.56,0.052)
		g.piece(g.box_mesh,"iron",foot+Vector3.UP*1.57,Vector3(0.24,0.10,0.37),turn)
		g.piece(g.box_mesh,"table_light",foot+Vector3.UP*1.50,Vector3(0.19,0.045,0.30),turn)
		g.lamp(foot+Vector3.UP*1.34,Color("ffbd80"),1.45,2.9)

static func _table(g: Set, p: Vector3) -> void:
	g.box("slate",p+Vector3.UP*0.055,Vector3(0.41,0.11,0.36))
	g.drum("iron",p+Vector3.UP*0.34,Vector3(0.093,0.57,0.093))
	g.cushion("oxblood",p+Vector3.UP*0.633,Vector3(0.93,0.07,0.70),0.030)
	g.tea_service(p+Vector3.UP*0.668)
	for hand: float in [-1.0,1.0]:
		var stool := p+Vector3(hand*0.89,0,0.11*hand)
		for offset: Vector2 in [Vector2(-0.13,0.12),Vector2(0.13,0.12),Vector2(0.0,-0.15)]:
			g.rod("wood",stool+Vector3(offset.x*1.10,0,offset.y*1.10),stool+Vector3(offset.x,0.34,offset.y),0.053)
		g.drum("darkwood",stool+Vector3.UP*0.351,Vector3(0.43,0.068,0.43))
		if hand<0: g.seat_contact("Tea",stool+Vector3(0.032,0.385,0.183),true)

static func _bench(g: Set, p: Vector3) -> void:
	for i in 3:
		g.box("teal",p+Vector3(0,0.354,(i-1)*0.145),Vector3(1.35,0.069,0.131))
	for x: float in [-0.49,0.49]:
		g.box("iron",p+Vector3(x,0.18,0),Vector3(0.063,0.36,0.36))
		g.rod("iron",p+Vector3(x,0.26,-0.19),p+Vector3(x,0.72,-0.23),0.048)
	g.box("teal",p+Vector3(0,0.63,-0.22),Vector3(1.35,0.17,0.055))
	g.seat_contact("Bench",p+Vector3(-0.17,0.3885,0.178),false)

static func _planter(g: Set, p: Vector3) -> void:
	g.box("slate",p+Vector3.UP*0.23,Vector3(0.65,0.46,1.18))
	for i in 5:
		var crown := p+Vector3(0.09*cos(i*2.2),0.57+0.04*(i%2),-0.43+0.21*i)
		g.globe("leaf",crown,Vector3(0.31,0.45,0.33))

static func _clothes_line(g: Set, a: Vector3, b: Vector3) -> void:
	for end: Vector3 in [a,b]:
		g.rod("iron",end-Vector3.UP*1.46,end+Vector3.UP*0.07,0.053)
	var middle := (a+b)*0.5-Vector3.UP*0.19
	g.rod("tar",a,middle,0.027)
	g.rod("tar",middle,b,0.027)
	var lengths := [0.63,0.91,0.56,0.81]
	var fabrics := ["teal","paper","vinyl","ivory"]
	for i in lengths.size():
		var t := 0.16+i*0.19
		var clip := a.lerp(b,t)-Vector3.UP*(0.19*(1.0-absf(2.0*t-1.0)))
		var h: float = lengths[i]
		var cloth: String = fabrics[i]
		g.piece(g.box_mesh,cloth,clip-Vector3.UP*h*0.51,Vector3(0.42+0.065*(i%2),h,0.035),Basis(Vector3.RIGHT,0.12*cos(i*2.3)))

static func _street_front(g: Set, lot: Rect2, roof: float, arcade: bool) -> void:
	var x := lot.position.x
	var center_z := lot.get_center().y
	for row in 4:
		var y := roof-1.55-row*3.08
		for bay in 4:
			if lot==LAUNDRY_ROOF and row==2 and bay==1:
				continue # These bays carry the picture screens, with solid masonry behind their mounts.
			var z := lot.position.y+(bay+0.5)*lot.size.y/4.0
			g.window(Set.DOUBLE_WINDOW if (bay+row)%3==0 else Set.CASEMENT,Vector3(x-0.012,y,z),
				Vector2(1.72,1.46),-PI*0.5,Vector2(lot.size.y/4.0,3.08),"slate")
		if row%2==0:
			g.box("iron",Vector3(x-0.34,y-1.23,center_z),Vector3(0.74,0.13,lot.size.y))
			var start := Vector3(x-0.66,y-1.16,lot.position.y+0.17)
			g.rail(start,start+Vector3.BACK*(lot.size.y-0.34),4)
	if arcade:
		# The awning shelters the gallery one floor below the tea terrace.
		var hood := Vector3(x-0.54,roof-1.03,center_z+1.2)
		g.piece(g.box_mesh,"oxblood",hood,Vector3(1.14,0.11,3.3),Basis(Vector3.BACK,0.13))
		g.box("neon_cherry",hood+Vector3(-0.58,-0.11,0),Vector3(0.042,0.045,3.25))
		g.lamp(hood+Vector3(-0.52,-0.42,0),Color("fc5272"),2.8,4.85)

static func _mist(root: Node3D, label: String, at: Vector3, extent: Vector3, density: float) -> void:
	var fog := FogVolume.new()
	fog.name = label
	fog.size = extent
	fog.position = at
	var material := ShaderMaterial.new()
	material.shader = MIST
	material.set_shader_parameter("concentration",density)
	fog.material = material
	root.add_child(fog)

static func _shaft(g: Set, at: Vector3, target: Vector3, tint: Color, hot: String, reach: float) -> SpotLight3D:
	g.box("iron",at+Vector3.UP*0.11,Vector3(0.51,0.22,0.34))
	g.box(hot,at,Vector3(0.37,0.055,0.23))
	var beam := SpotLight3D.new()
	g.root.add_child(beam)
	beam.position = at-Vector3.UP*0.07
	beam.look_at(target,Vector3.UP)
	beam.light_color = tint
	beam.light_energy = 6.5
	beam.spot_angle = 29
	beam.spot_range = reach
	beam.spot_attenuation = 0.85
	beam.light_volumetric_fog_energy = 2.8
	return beam

static func _night_market(g: Set) -> void:
	_mist(g.root,"AirStreetMist",Vector3(10.4,-6.9,-2.5),Vector3(11.2,15.1,48),0.039)
	_mist(g.root,"LowerDistrictMist",Vector3(9,-18.2,-3),Vector3(60,24,62),0.077)
	_mist(g.root,"SouthCrossingMist",Vector3(-0.5,-5.4,8.9),Vector3(48,11.5,11),0.035)
	_shaft(g,Vector3(11.25,-2.58,-2.04),Vector3(7.5,-9.8,-6.0),Color("48dacb"),"neon_jade",13)
	var laundry_wash := _shaft(g,Vector3(13.0,-4.61,4.55),Vector3(9.1,-12.8,2.0),Color("ef7a6b"),"neon_cherry",12)
	laundry_wash.light_volumetric_fog_energy = 1.10
	_shaft(g,Vector3(6.95,2.78,-10.12),Vector3(10.9,-5.2,-13.7),Color("ffc27d"),"neon_amber",13)
	_shaft(g,Vector3(-1.24,-0.58,4.74),Vector3(2.05,-6.9,9.9),Color("ff944f"),"neon_amber",11)
	# Fixed service lights from the two parapets rake the original car paint as it crosses the gap.
	for ends: Array in [[Vector3(4.72,1.32,5.29),Vector3(5.20,-2.43,7.89)],
			[Vector3(12.1,-.63,-14.32),Vector3(8.72,-4.85,-12.28)]]:
		var mount: Vector3 = ends[0]
		g.rod("iron",mount-Vector3.UP*.98,mount+Vector3.UP*.10,.068)
		var crossing := _shaft(g,mount,ends[1],Color("f3eee1"),"table_light",11.6)
		crossing.spot_angle = 56
		crossing.spot_attenuation = .62
		crossing.light_energy = 2.8
		crossing.light_specular = .42
		crossing.light_volumetric_fog_energy = .08
	g.lamp(Vector3(14.74,-1.66,-4.24),Color("3ce3c8"),2.15,4.95).light_volumetric_fog_energy = 1.35
	g.lamp(Vector3(15.76,-3.98,9.30),Color("ff5070"),3.9,6.2).light_volumetric_fog_energy = 2.0
	g.lamp(Vector3(15.21,-3.24,1.07),Color("ffd99a"),1.95,4.8)
	# Keep each projecting sign attached to its tenant. Different heights layer retail and transit.
	Signs.noodle_lantern(g,Vector3(11.10,-3.94,0.42))
	Signs.guesthouse(g,Vector3(11.10,-3.86,-6.97))
	g.rod("iron",Vector3(7.29,-2.06,-11.97),Vector3(7.89,-2.06,-11.97),0.075)
	g.lightbox("transit_sign",Vector3(7.80,-2.69,-11.97),Vector2(0.81,1.22),0.12)
	Signs.transit_arrow(g,Vector3(3.92,-0.84,5.07))
	g.lamp(Vector3(10.03,-4.66,-6.58),Color("d3a185"),1.46,3.6)
	# Shallow brass shades keep the counter lights below the painted tea sign.
	for x: float in [13.80,16.23]:
		var p := Vector3(x,-1.46,-4.85)
		g.rod("iron",p+Vector3.UP*0.32,p,0.035)
		g.piece(g.shade_mesh,"brass",p-Vector3.UP*0.086,Vector3(0.37,0.19,0.37))
		g.globe("table_light",p-Vector3.UP*0.174,Vector3(0.24,0.13,0.24))
	for i in 3:
		var a := Vector3(6.84,3.12+i*0.14,-10.02-i*0.26)
		var b := Vector3(15.05,0.77+i*0.16,-10.48-i*0.21)
		var mid := a.lerp(b,0.54)-Vector3.UP*(0.57+0.16*i)
		g.rod("tar",a,mid,0.028)
		g.rod("tar",mid,b,0.028)
