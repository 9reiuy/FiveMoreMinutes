extends RefCounted

const Set := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const Finishes := preload("res://scripts/preview/rooftop_diner/saloon_finishes.gd")
const Signs := preload("res://scripts/preview/rooftop_diner/shop_signs.gd")
const Manager := preload("res://scripts/preview/rooftop_diner/bar_manager.gd")
# The terrace storefront uses the building shell. The dining room is inset at the west wall.
const SHELL_SIZE := Vector3(10.88,4.40,10.88)
const EAST_WALL_X := SHELL_SIZE.x*0.5-0.17
const WEST_WALL_INSET := 1.55
const WEST_WALL_X := -EAST_WALL_X+WEST_WALL_INSET
const ROOM_CENTER_X := (WEST_WALL_X+EAST_WALL_X)*0.5
const ROOM_WIDTH := EAST_WALL_X-WEST_WALL_X
const BAR_ORIGIN := Vector3(WEST_WALL_INSET-0.12,0,1.52)
const BAR_Z := -1.72
const BAR_HALF_DEPTH := 0.75
const PREP_LENGTH := 4.90
const DOOR := Vector3(EAST_WALL_X-1.65,0,5.30)
const HALF_OPENING := 0.86
const OPENING_HEIGHT := 2.44
const SPAWN := DOOR+Vector3.FORWARD*1.27
const LEFT_BOOTH := Vector2(WEST_WALL_X+1.55,-3.56)
const RIGHT_BACK_BOOTH := Vector2(EAST_WALL_X-1.47,-3.52)
const RIGHT_FRONT_BOOTH := Vector2(RIGHT_BACK_BOOTH.x,-0.65)
const BAR_SURFACE := 0.985
const BOOTH_SURFACE := 0.69
const INDOOR_FILL_LAYER := 1<<17
enum Booth { BREAKFAST, CLEARED, DESSERT }

static func build(room: Node3D, palette: Dictionary) -> Node3D:
	var g := Set.new(room,Finishes.make(palette))
	_shell(g)
	var rotor := _bar_area(g)
	_booth(g,LEFT_BOOTH,Booth.CLEARED,2.13)
	_booth(g,RIGHT_BACK_BOOTH,Booth.BREAKFAST,2.12)
	_booth(g,RIGHT_FRONT_BOOTH,Booth.DESSERT,1.98)
	_jukebox(g,Vector3(1.99,0,-4.62))
	_pictures(g)
	_ceiling_shadow(g)
	_wall_details(g)
	_lighting(g)
	g.flush()
	for part in room.find_children("*","GeometryInstance3D",true,false):
		(part as GeometryInstance3D).layers |= INDOOR_FILL_LAYER
	return rotor

static func _bar_area(g: Set) -> Node3D:
	# The prep cabinet meets the west wall. Guests approach from the east.
	var area := Node3D.new()
	area.name = "BarArea"
	area.position = BAR_ORIGIN
	area.rotation.y = PI*0.5
	g.root.add_child(area)
	var bar := Set.new(area,g.surfaces)
	_bar(bar)
	_backbar(bar)
	_counter_details(bar)
	_bar_lighting(bar)
	var rotor := _ceiling_fan(bar)
	bar.flush()
	var manager := Manager.new()
	manager.name = "BarManager"
	manager.position = Vector3(-0.40, 0.012, BAR_Z - BAR_HALF_DEPTH - 0.63)
	area.add_child(manager)
	return rotor

static func _shell(g: Set) -> void:
	# Keep the slab below the tiles separate from the above-floor wood batches.
	g.surfaces["floor_base"] = g.surfaces["darkwood"]
	g.box("floor_base",Vector3(ROOM_CENTER_X,-0.23,-0.07),Vector3(ROOM_WIDTH+0.16,0.44,SHELL_SIZE.z))
	g.box("checker",Vector3(ROOM_CENTER_X,-0.045,-0.07),Vector3(ROOM_WIDTH-0.32,0.09,10.46))
	g.blocker(Vector3(ROOM_CENTER_X,-0.15,-0.07),Vector3(ROOM_WIDTH,0.30,10.76)).name = "DiningFloor"
	for x: float in [WEST_WALL_X+0.16,EAST_WALL_X-0.16]:
		g.box("brass",Vector3(x,0.012,-0.07),Vector3(0.052,0.02,10.5))
	g.box("brass",Vector3(ROOM_CENTER_X,0.012,-5.22),Vector3(ROOM_WIDTH-0.32,0.02,0.052))
	g.capped_box("NorthWall","wood",Vector3(ROOM_CENTER_X,SHELL_SIZE.y*0.5,-5.4),Vector3(ROOM_WIDTH+0.14,SHELL_SIZE.y,0.32))
	g.capped_box("WestWall","wood",Vector3(WEST_WALL_X,2.20,-0.08),Vector3(0.30,4.40,10.58))
	g.box("darkwood",Vector3(EAST_WALL_X,0.55,-0.08),Vector3(0.34,1.1,10.6))
	g.capped_box("EastWallHead","darkwood",Vector3(EAST_WALL_X,3.64,-0.08),Vector3(0.34,1.52,10.6))
	g.blocker(Vector3(WEST_WALL_X,1.8,0),Vector3(0.28,3.6,10.72)).name = "WestWall"
	g.blocker(Vector3(EAST_WALL_X,1.8,0),Vector3(0.28,3.6,10.72)).name = "EastWall"
	g.blocker(Vector3(ROOM_CENTER_X,1.8,-5.32),Vector3(ROOM_WIDTH,3.6,0.24))
	# Walnut panels, a chair rail and a tiled frieze wrap both public walls.
	var seam_count := roundi((ROOM_WIDTH-0.56)/0.71)+1
	for i in seam_count:
		var x := lerpf(WEST_WALL_X+0.28,EAST_WALL_X-0.28,float(i)/(seam_count-1))
		g.box("darkwood",Vector3(x,2.04,-5.20),Vector3(0.035,4.04,0.07))
	for x: float in [WEST_WALL_X+0.20,EAST_WALL_X-0.20]:
		for i in 14:
			g.box("darkwood",Vector3(x,0.53,-4.89+i*0.73),Vector3(0.07,1.03,0.04))
	for y: float in [0.16,1.02,3.68,4.14]:
		g.box("darkwood",Vector3(ROOM_CENTER_X,y,-5.15),Vector3(ROOM_WIDTH-0.10,0.14,0.14))
		for x: float in [WEST_WALL_X+0.24,EAST_WALL_X-0.24]:
			g.box("darkwood",Vector3(x,y,-0.04),Vector3(0.14,0.14,10.42))
	g.box("cream",Vector3(ROOM_CENTER_X,3.46,-5.17),Vector3(ROOM_WIDTH-0.10,0.24,0.075))
	var frieze_tiles := floori(ROOM_WIDTH/0.325)
	for i in frieze_tiles:
		var x := ROOM_CENTER_X+(i-(frieze_tiles-1)*0.5)*0.325
		g.box("teal",Vector3(x,3.46,-5.115),Vector3(0.14,0.19,0.033))
	# Continuous booth windows open onto a strip of distant occupied towers.
	for i in 6:
		var z := -5.04+i*2.02
		g.box("wood",Vector3(EAST_WALL_X,2.02,z),Vector3(0.38,1.95,0.20))
		if i < 5:
			g.box("brass",Vector3(EAST_WALL_X-0.15,2.25,z+1.01),Vector3(0.10,0.036,1.88))
			g.box("brass",Vector3(EAST_WALL_X-0.15,2.03,z+1.01),Vector3(0.08,1.76,0.048))
			g.box("wood",Vector3(EAST_WALL_X-0.29,1.08,z+1.01),Vector3(0.44,0.14,1.99))
	_south_entrance(g)

static func _south_entrance(g: Set) -> void:
	# Split the actual wall, floor border and cutaway around the same clear opening.
	var leaf_depth := HALF_OPENING-0.025
	var leaf_z := DOOR.z-leaf_depth*0.5+0.018
	for side: float in [-1.0,1.0]:
		var jamb := DOOR.x+side*HALF_OPENING
		var outer := WEST_WALL_X-0.10 if side<0 else EAST_WALL_X+0.10
		var mid := (outer+jamb)*0.5
		var span := absf(outer-jamb)
		g.capped_box("SouthCutaway" if side<0 else "SouthCutawayEast","darkwood",Vector3(mid,0.24,DOOR.z),Vector3(span,0.48,0.22))
		g.blocker(Vector3(mid,1.25,DOOR.z),Vector3(span,2.50,0.22))
		g.box("brass",Vector3(mid,0.012,5.10),Vector3(span,0.02,0.052))
		# Both leaves open into the room, behind the concrete reveal.
		var x := jamb+side*0.080
		g.box("brass",Vector3(x,OPENING_HEIGHT*0.5,DOOR.z),Vector3(0.14,OPENING_HEIGHT,0.14))
		g.box("tube_gold",Vector3(x,OPENING_HEIGHT*0.5,DOOR.z+0.077),Vector3(0.045,OPENING_HEIGHT-0.22,0.025))
		g.box("teal",Vector3(x,0.355,leaf_z),Vector3(0.085,0.69,leaf_depth))
		g.box("showcase_glass",Vector3(x,1.50,leaf_z),Vector3(0.048,1.61,leaf_depth-0.085))
		g.box("teal",Vector3(x,2.32,leaf_z),Vector3(0.090,0.081,leaf_depth))
		var free_edge := leaf_z-leaf_depth*0.5+0.04
		g.box("brass",Vector3(x,1.18,free_edge),Vector3(0.09,2.36,0.070))
		g.rod("brass",Vector3(x-side*0.061,0.88,free_edge+0.09),Vector3(x-side*0.061,1.16,free_edge+0.09),0.041)
		g.blocker(Vector3(x,1.18,leaf_z),Vector3(0.145,2.36,leaf_depth))
	g.box("iron",DOOR+Vector3(0,-0.053,0.22),Vector3(HALF_OPENING*2,0.13,1.40))
	g.blocker(DOOR+Vector3(0,-0.15,0.22),Vector3(HALF_OPENING*2,0.30,1.40))
	g.box("brass",DOOR+Vector3.UP*0.013,Vector3(HALF_OPENING*2,0.024,0.11))
	var mat := DOOR+Vector3(0,0.014,-1.06)
	g.box("tar",mat,Vector3(HALF_OPENING*2-0.28,0.024,0.68))
	for side: float in [-1.0,1.0]:
		g.box("teal",mat+Vector3(0,0.014,side*0.28),Vector3(HALF_OPENING*2-0.42,0.008,0.021))
	var legend := g.lettering("TERRACE",mat+Vector3.UP*0.025,0.13,Color("a6b5a9"),0,true)
	legend.rotation.x = -PI*0.5

static func _bar(g: Set) -> void:
	# A single D-shaped counter with a real rounded end; its fascia follows the same curve.
	var x0 := -2.55
	var end_x := 1.62
	var z := BAR_Z
	for band: Array in [["tar",0.108,0.216,0.55],["wood",0.483,0.65,0.62],
			["brass",0.29,0.04,0.64],["oxblood",0.835,0.11,0.64],
			["brass",0.905,0.055,0.73],["laminate",BAR_SURFACE-0.039,0.078,BAR_HALF_DEPTH]]:
		var radius: float = band[3]
		var y: float = band[1]
		var thick: float = band[2]
		var builder := Set.BUILDER.MeshBuilder.new()
		var mat: Material = g.surfaces[band[0]]
		var outline: Array[Vector3] = [Vector3(x0,y,z-radius)]
		for i in 21:
			var a := -PI*0.5 + PI*i/20.0
			outline.append(Vector3(end_x+cos(a)*radius,y,z+sin(a)*radius))
		outline.append(Vector3(x0,y,z+radius))
		var mid := Vector3((x0+end_x)*0.5,y,z)
		var rise := Vector3.UP*thick*0.5
		for i in outline.size():
			var a := outline[i]
			var b := outline[(i+1)%outline.size()]
			var n := Vector3.UP.cross(b-a).normalized()
			builder.quad(mat,a-rise,b-rise,b+rise,a+rise,n)
			builder.quad(mat,mid+rise,a+rise,b+rise,mid+rise,Vector3.UP)
			builder.quad(mat,mid-rise,b-rise,a-rise,mid-rise,Vector3.DOWN)
		var section := MeshInstance3D.new()
		section.mesh = builder.bake()
		g.root.add_child(section)
	g.blocker(Vector3((x0+end_x)*0.5,BAR_SURFACE*0.5,z),Vector3(end_x-x0,BAR_SURFACE,BAR_HALF_DEPTH*2)).name = "CounterFront"
	g.blocker(Vector3(end_x+0.25,BAR_SURFACE*0.5,z),Vector3(0.50,BAR_SURFACE,1.12))
	g.blocker(Vector3(end_x+0.60,BAR_SURFACE*0.5,z),Vector3(0.20,BAR_SURFACE,0.54))
	g.rod("chrome",Vector3(x0+0.04,0.22,z+0.90),Vector3(end_x,0.22,z+0.90),0.068)
	for j in 18:
		g.box("darkwood",Vector3(x0+0.12+j*0.228,0.53,z+0.631),Vector3(0.023,0.48,0.030))
	for x: float in [-2.04,-0.92,0.20,1.32]:
		_stool(g,Vector3(x,0,z+1.30))
	for x: float in [x0+0.26,0.0,end_x-0.16]:
		g.rod("chrome",Vector3(x,0.14,z+0.63),Vector3(x,0.21,z+0.91),0.045)
	var coffee := Vector3(-0.84,BAR_SURFACE,z+0.18)
	g.mug(coffee,0.8)
	g.piece(g.shade_mesh,"chrome",coffee+Vector3(0.24,0.077,-0.10),Vector3(0.13,0.154,0.13))
	g.ellipse("chrome",coffee+Vector3(0.315,0.083,-0.10),Vector3.RIGHT*0.038,Vector3.UP*0.047,0.014)
	var order := Vector3(0.49,BAR_SURFACE,z+0.27)
	g.box("oxblood",order+Vector3.UP*0.016,Vector3(0.18,0.032,0.26),-0.21)
	g.box("paper",order+Vector3.UP*0.034,Vector3(0.15,0.006,0.23),-0.21)
	g.rod("brass",order+Vector3(0.10,0.010,-0.064),order+Vector3(0.18,0.010,0.084),0.014)
	g.box("teal",Vector3(end_x,BAR_SURFACE+0.095,z-0.17),Vector3(0.47,0.19,0.37))
	g.piece(g.box_mesh,"tar",Vector3(end_x+0.02,BAR_SURFACE+0.30,z-0.18),Vector3(0.39,0.32,0.08),Basis(Vector3.RIGHT,-0.32))
	g.box("cream",Vector3(x0+0.33,BAR_SURFACE+0.042,z+0.12),Vector3(0.32,0.084,0.21))
	g.globe("brass",Vector3(x0+0.33,BAR_SURFACE+0.11,z+0.12),Vector3(0.17,0.13,0.17))

static func _stool(g: Set, p: Vector3) -> void:
	g.drum("tar",p+Vector3.UP*0.030,Vector3(0.43,0.060,0.43))
	g.piece(g.shade_mesh,"chrome",p+Vector3.UP*0.10,Vector3(0.41,0.13,0.41))
	g.drum("chrome",p+Vector3.UP*0.315,Vector3(0.094,0.39,0.094))
	g.ellipse("chrome",p+Vector3.UP*0.22,Vector3.RIGHT*0.20,Vector3.BACK*0.20,0.027)
	g.drum("chrome",p+Vector3.UP*0.502,Vector3(0.45,0.064,0.45))
	g.drum("oxblood",p+Vector3.UP*0.545,Vector3(0.46,0.055,0.46))
	g.globe("vinyl",p+Vector3.UP*0.558,Vector3(0.47,0.105,0.47))
	g.blocker(p+Vector3.UP*0.30,Vector3(0.45,0.60,0.45))

static func _backbar(g: Set) -> void:
	g.box("wood",Vector3(0,0.52,-4.44),Vector3(PREP_LENGTH-0.10,1.04,1.06))
	# The dark joint and eased edge break up the grazing light across the three stone slabs.
	g.box("iron",Vector3(0,1.057,-4.42),Vector3(PREP_LENGTH,0.12,1.16))
	var slab_width := PREP_LENGTH/3.0
	for i in 3:
		g.cushion("prep_stone",Vector3((i-1)*slab_width,1.096,-4.42),Vector3(slab_width-0.015,0.088,1.17),0.021)
	g.rod("chrome",Vector3(-PREP_LENGTH*0.5,1.047,-3.832),Vector3(PREP_LENGTH*0.5,1.047,-3.832),.029)
	g.blocker(Vector3(0,0.57,-4.42),Vector3(PREP_LENGTH,1.14,1.17)).name = "PrepCounter"
	for i in 6:
		var x := (i-2.5)*0.78
		g.box("darkwood",Vector3(x,0.51,-3.89),Vector3(0.69,0.82,0.042))
		g.box("brass",Vector3(x,0.79,-3.85),Vector3(0.21,0.035,0.05))
	# Low bottle trays keep the foreground open to the gameplay camera.
	var finishes := ["bottle","amber","glass"]
	for x: float in [-1.82,1.82]:
		g.box("darkwood",Vector3(x,1.184,-4.77),Vector3(1.18,0.09,0.33))
		g.rod("brass",Vector3(x-0.58,1.24,-4.61),Vector3(x+0.58,1.24,-4.61),0.028)
		for i in 4:
			var h := 0.24+0.085*absf(sin(x*2.0+i*1.6))
			g.bottle(Vector3(x-0.43+i*0.28,1.23,-4.77),finishes[i%3],h)
	_coffee_station(g)

static func _diner_sign(g: Set) -> void:
	var center := Vector3(-0.08,2.08,-5.05)
	g.box("oxblood",center,Vector3(2.60,1.44,0.15))
	for y: float in [-0.70, 0.70]:
		g.box("brass", center + Vector3(0.0, y, 0.08), Vector3(2.62, 0.05, 0.04))
		g.rod("tube_red", center + Vector3(-1.27, y, 0.102), center + Vector3(1.27, y, 0.102), 0.036)
	for x: float in [-1.28, 1.28]:
		g.box("brass", center + Vector3(x, 0.0, 0.08), Vector3(0.05, 1.44, 0.04))
	Signs.place_saloon_art(g, 0, center + Vector3(0.0, 0.0, 0.084), Vector2(2.44, 1.24))
	var lamp := g.lamp(center+Vector3.BACK*0.73,Color("ff866b"),0.48,2.50)
	var widths := [0.24, 0.30, 0.20]
	for side: float in [-1.0,1.0]:
		for j in 3:
			var w: float = widths[j]
			var at := center + Vector3(side * (1.32 + w * 0.5), -0.10 + j * 0.10, 0.095)
			var size := Vector3(w, 0.032, 0.035)
			if side > 0.0 and j == 1:
				var lens := g.fixture_lens(g.box_mesh,"tube_red",at,size)
				Set.OPTICS.mark_fixture(lens, lamp, [lens], -INF, Vector3.BACK)
			else:
				g.box("tube_red",at,size)

static func _coffee_station(g: Set) -> void:
	var base := Vector3(1.08,1.14,-4.38)
	g.cushion("iron",base+Vector3(0,.050,.040),Vector3(.92,.10,.62),.035)
	g.cushion("chrome",base+Vector3(0,.31,-.102),Vector3(.84,.52,.32),.055)
	g.cushion("shade_enamel",base+Vector3(0,.454,.030),Vector3(.92,.218,.31),.061)
	g.cushion("chrome",base+Vector3(0,.56,-.006),Vector3(.87,.048,.38),.016)
	# Drip pan, slatted warming rack, group heads and their black handles.
	g.box("tar",base+Vector3(0,.102,.178),Vector3(.74,.010,.257))
	for i in 11:
		g.box("chrome",base+Vector3(-.336+i*.067,.111,.178),Vector3(.028,.016,.245))
	for i in 6:
		g.box("iron",base+Vector3(-.258+i*.103,.590,-.01),Vector3(.023,.010,.208))
	for side: float in [-1.0,1.0]:
		var group := base+Vector3(side*.224,.305,.115)
		g.drum("brass",group,Vector3(.16,.135,.16))
		g.rod("tar",group+Vector3(0,-.036,.055),group+Vector3(side*.062,-.055,.231),.037)
		g.mug(base+Vector3(side*.223,.121,.171))
	var gauge := base+Vector3(0,.462,.196)
	var face := Basis(Vector3.RIGHT,PI*.48)
	g.piece(g.drum_mesh,"brass",gauge,Vector3(.145,.035,.145),face)
	g.piece(g.drum_mesh,"ivory",gauge+Vector3.BACK*.021,Vector3(.117,.008,.117),face)
	g.rod("tar",gauge+Vector3(0,-.019,.032),gauge+Vector3(.029,.026,.032),.011)
	g.rod("chrome",base+Vector3(.420,.369,.018),base+Vector3(.50,.158,.152),.029)
	# Clear bean hopper on a separate grinder, a sugar crock and a steel shaker.
	var grinder := Vector3(-1.29,1.14,-4.36)
	g.cushion("oxblood",grinder+Vector3.UP*.090,Vector3(.39,.18,.37),.045)
	g.drum("chrome",grinder+Vector3.UP*.235,Vector3(.208,.14,.208))
	g.piece(g.shade_mesh,"showcase_glass",grinder+Vector3.UP*.423,Vector3(.37,.245,.37),Basis(Vector3.RIGHT,PI))
	g.piece(g.shade_mesh,"darkwood",grinder+Vector3.UP*.393,Vector3(.303,.174,.303),Basis(Vector3.RIGHT,PI))
	g.drum("iron",grinder+Vector3.UP*.554,Vector3(.366,.037,.366))
	var crock := Vector3(-0.68,1.14,-4.14)
	g.globe("enamel",crock+Vector3.UP*.127,Vector3(.29,.253,.29))
	g.drum("ivory",crock+Vector3.UP*.237,Vector3(.234,.033,.234))
	g.globe("brass",crock+Vector3.UP*.273,Vector3(.054,.062,.054))
	var shaker := Vector3(-0.32,1.14,-4.20)
	g.drum("chrome",shaker+Vector3.UP*.139,Vector3(.189,.278,.189))
	g.globe("chrome",shaker+Vector3.UP*.271,Vector3(.194,.063,.194))
	for k in 5:
		var a := k*TAU/5.0
		g.drum("tar",shaker+Vector3(.044*cos(a),.301,.044*sin(a)),Vector3(.019,.005,.019))

static func _booth(g: Set, at: Vector2, style: Booth, width: float) -> void:
	var x := at.x
	var z := at.y
	var bench := width+0.25
	for side: float in [-1.0,1.0]:
		var bz := z+0.78*side
		g.box("darkwood",Vector3(x,0.111,bz),Vector3(bench-0.08,0.222,0.53))
		g.box("oxblood",Vector3(x,0.265,bz),Vector3(bench,0.10,0.54))
		g.cushion("vinyl",Vector3(x,0.36,bz),Vector3(bench,0.11,0.55),0.050)
		var turn := Basis(Vector3.RIGHT,0.075*side)
		g.cushion("oxblood",Vector3(x,0.64,bz+side*0.235),Vector3(bench+0.06,0.70,0.19),0.077,turn)
		for k in 7:
			var rib := Vector3(x+bench*((k+0.5)/7.0-0.5),0.685,bz+side*0.139)
			g.cushion("vinyl",rib,Vector3(bench/7.0-0.011,0.49,0.10),0.045,turn)
		g.rod("cream",Vector3(x-bench*0.48,0.974,bz+side*0.212),Vector3(x+bench*0.48,0.974,bz+side*0.212),0.034)
		g.blocker(Vector3(x,0.21,bz),Vector3(bench,0.42,0.54))
		g.blocker(Vector3(x,0.68,bz+side*0.23),Vector3(bench,0.61,0.18))
	var top := Vector3(x,BOOTH_SURFACE,z)
	for dx: float in [-0.52,0.52]:
		g.box("chrome",Vector3(x+dx,0.045,z),Vector3(0.30,0.09,0.40))
		g.drum("chrome",Vector3(x+dx,0.352,z),Vector3(0.078,0.56,0.078))
	var rim: String = ["chrome","darkwood","brass"][style]
	var finish: String = ["enamel","laminate","stone"][style]
	g.cushion(rim,top-Vector3.UP*0.038,Vector3(width,0.062,0.74),0.029)
	g.cushion(finish,top-Vector3.UP*0.013,Vector3(width-0.030,0.026,0.71),0.011)
	g.blocker(Vector3(x,BOOTH_SURFACE*0.5,z),Vector3(width,BOOTH_SURFACE,0.74))
	match style:
		Booth.BREAKFAST:
			var plate := top+Vector3(0.35,0,0.055)
			g.drum("ivory",plate+Vector3.UP*0.014,Vector3(0.34,0.028,0.28))
			g.cushion("crust",plate+Vector3(-0.057,0.045,-0.036),Vector3(0.14,0.033,0.13),0.014,Basis(Vector3.UP,0.26))
			g.globe("ivory",plate+Vector3(0.052,0.040,0.028),Vector3(0.159,0.028,0.126))
			g.globe("yolk",plate+Vector3(0.055,0.059,0.030),Vector3(0.059,0.031,0.054))
			g.mug(top+Vector3(-0.24,0,-0.11),PI)
		Booth.CLEARED:
			# A freshly wiped table with the glasses upside down at the wall end.
			g.box("paper",top+Vector3(-0.55,0.011,-0.065),Vector3(0.31,0.022,0.23),-0.11)
			for offset: Vector2 in [Vector2(-0.47,-0.10),Vector2(-0.62,-0.025)]:
				var glass_at := top+Vector3(offset.x,0.024,offset.y)
				g.drum("glass",glass_at+Vector3.UP*0.068,Vector3(0.095,0.136,0.095))
				g.drum("chrome",glass_at+Vector3.UP*0.137,Vector3(0.073,0.008,0.073))
		Booth.DESSERT:
			var sundae := top+Vector3(-0.35,0,0.024)
			g.drum("chrome",sundae+Vector3.UP*0.013,Vector3(0.118,0.026,0.118))
			g.drum("glass",sundae+Vector3.UP*0.054,Vector3(0.041,0.076,0.041))
			g.piece(g.shade_mesh,"glass",sundae+Vector3.UP*0.132,Vector3(0.175,0.094,0.175),Basis(Vector3.RIGHT,PI))
			g.globe("sorbet",sundae+Vector3.UP*0.190,Vector3(0.147,0.118,0.147))
			g.globe("ivory",sundae+Vector3(0.019,0.223,-0.009),Vector3(0.084,0.076,0.084))
			g.globe("coral",sundae+Vector3(0.030,0.264,-0.014),Vector3.ONE*0.033)
			g.rod("chrome",sundae+Vector3(0.14,0.009,-0.06),sundae+Vector3(0.21,0.010,0.10),0.014)
			g.globe("chrome",sundae+Vector3(0.21,0.012,0.10),Vector3(0.035,0.013,0.048))

static func _jukebox(g: Set, at: Vector3) -> void:
	g.box("darkwood",at+Vector3.UP*0.70,Vector3(1.02,1.40,0.53))
	g.globe("wood",at+Vector3.UP*1.36,Vector3(1.02,0.97,0.52))
	g.box("oxblood",at+Vector3(0,0.68,0.29),Vector3(0.88,1.16,0.07))
	var lamp := g.lamp(Vector3(1.99,1.48,-3.89),Color("ff9477"),0.44,2.65)
	for band in 2:
		var r := 0.44-band*0.09
		var material := "tube_red" if band == 0 else "tube_gold"
		var last := at+Vector3(r,1.28,0.32)
		for i in range(1,17):
			var pt := at+Vector3(cos(PI*i/16)*r,1.28+sin(PI*i/16)*r,0.32)
			g.rod(material,last,pt,0.057)
			last = pt
		for side in [-1,1]:
			var bottom := at+Vector3(r*side,.25,.32)
			if band == 1 and side == -1:
				var lens := g.fixture_lens(g.drum_mesh,material,bottom+Vector3.UP*.515,Vector3(.055,1.03,.055))
				Set.OPTICS.mark_fixture(lens, lamp, [lens], -INF, Vector3.BACK)
			else:
				g.rod(material,bottom,bottom+Vector3.UP*1.03,.055)
	for i in 5:
		g.box("brass",at+Vector3(0,0.36+i*0.105,0.34),Vector3(0.54,0.043,0.056))
	g.box("cream",at+Vector3(0,1.12,0.32),Vector3(0.47,0.18,0.06))
	g.blocker(at+Vector3.UP*0.87,Vector3(1.08,1.74,0.65))

static func _pictures(g: Set) -> void:
	for i in 3:
		var x := 2.18+i*1.24
		g.box("brass",Vector3(x,2.20,-5.08),Vector3(1.11,1.44,0.12))
		g.box("cream",Vector3(x,2.20,-5.006),Vector3(1.02,1.32,0.042))
		Signs.place_saloon_art(g, 3 + i, Vector3(x, 2.20, -4.976), Vector2(0.93, 1.16))

static func _bar_lighting(g: Set) -> void:
	for x: float in [-1.55,1.55]:
		var p := Vector3(x,2.65,BAR_Z-0.14)
		g.rod("tar",p+Vector3.UP*0.25,p+Vector3.UP*1.69,0.038)
		g.drum("iron",p+Vector3.UP*1.71,Vector3(0.18,0.07,0.18))
		# A spun bell, a raised crown and a rolled bare-metal lip catch three different highlights.
		g.piece(g.shade_mesh,"shade_enamel",p,Vector3(.70,.265,.70))
		g.globe("shade_enamel",p+Vector3.UP*.102,Vector3(.33,.171,.33))
		g.drum("brass",p+Vector3.UP*.202,Vector3(.118,.089,.118))
		g.drum("iron",p+Vector3.UP*.262,Vector3(.075,.054,.075))
		g.ellipse("chrome",p-Vector3.UP*.131,Vector3.RIGHT*.348,Vector3.BACK*.348,.025)
		g.ellipse("shade_enamel",p-Vector3.UP*.105,Vector3.RIGHT*.326,Vector3.BACK*.326,.016)
		g.drum("ivory",p-Vector3.UP*.136,Vector3(.646,.020,.646))
		g.globe("tube_gold",p-Vector3.UP*.151,Vector3(.201,.108,.201))
		_downlight(g,p-Vector3.UP*0.26,Color("ffdaa9"),2.35,4.55,56.0)
	g.lamp(Vector3(0,2.45,-3.67),Color("ff866b"),0.73,3.43)
	var service := _downlight(g,Vector3(1.69,2.56,-3.62),Color("b8dcce"),3.05,5.30,44.0)
	service.name = "BarServicePool"
	_aim_actor_pool(service,Vector3(-0.62,0.18,-3.02))

static func _lighting(g: Set) -> void:
	for booth: Vector2 in [LEFT_BOOTH,RIGHT_BACK_BOOTH,RIGHT_FRONT_BOOTH]:
		var side := signf(booth.x)
		var p := Vector3(booth.x+side*0.38,2.49,booth.y)
		var wall_x := WEST_WALL_X+0.16 if side<0.0 else EAST_WALL_X-0.16
		g.rod("brass",Vector3(wall_x,2.89,booth.y),p+Vector3.UP*0.18,0.052)
		g.piece(g.shade_mesh,"brass",p,Vector3(0.49,0.27,0.49))
		g.globe("table_light",p-Vector3.UP*0.115,Vector3(0.42,0.19,0.42))
		if booth == RIGHT_FRONT_BOOTH:
			var aisle := _downlight(g,p-Vector3.UP*0.24,Color("ffcfac"),3.20,6.25,52.0)
			aisle.name = "GuestAislePool"
			aisle.spot_attenuation = 0.92
			_aim_actor_pool(aisle,Vector3(1.25,0.35,1.70))
		else:
			_downlight(g,p-Vector3.UP*0.24,Color("ffcfac"),2.05,3.85,54.0)
	g.lamp(DOOR+Vector3(0,2.15,-0.52),Color("edaa74"),0.84,4.06)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-61,-156,0)
	fill.light_color = Color("f6d6b6")
	fill.light_energy = 0.13
	fill.light_cull_mask = INDOOR_FILL_LAYER
	g.root.add_child(fill)

static func _downlight(g: Set, source: Vector3, tint: Color, power: float, reach: float, angle: float) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.position = source
	light.rotation.x = -PI*0.5
	light.light_color = tint
	light.light_energy = power
	light.spot_range = reach
	light.spot_angle = angle
	light.spot_attenuation = 1.20
	light.shadow_enabled = true
	light.shadow_bias = 0.03
	light.shadow_normal_bias = 0.36
	g.root.add_child(light)
	return light

static func _aim_actor_pool(light: SpotLight3D, target: Vector3) -> void:
	light.basis = Basis.looking_at(target - light.position, Vector3.UP)
	light.shadow_normal_bias = 0.14
	light.shadow_blur = 0.55

static func _ceiling_shadow(g: Set) -> void:
	var ceiling := MeshInstance3D.new()
	ceiling.name = "CeilingShadow"
	var slab := BoxMesh.new()
	slab.size = Vector3(SHELL_SIZE.x-WEST_WALL_INSET,0.17,SHELL_SIZE.z)
	ceiling.mesh = slab
	ceiling.position = Vector3(ROOM_CENTER_X,SHELL_SIZE.y+0.085,-0.07)
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	g.root.add_child(ceiling)

static func _ceiling_fan(g: Set) -> Node3D:
	var hub := Vector3(0.65,3.56,BAR_Z+0.31)
	g.rod("brass",hub,Vector3(hub.x,4.37,hub.z),0.10)
	g.drum("iron",hub,Vector3(.44,.194,.44))
	g.globe("brass",hub+Vector3.UP*.088,Vector3(.428,.140,.428))
	g.drum("iron",hub+Vector3.UP*.163,Vector3(.212,.046,.212))
	for i in 12:
		var a := i*TAU/12.0
		g.box("tar",hub+Vector3(sin(a)*.162,.135,cos(a)*.162),Vector3(.020,.010,.053),a)
	g.globe("table_light",hub-Vector3.UP*0.14,Vector3(0.32,0.24,0.32))
	g.lamp(hub-Vector3.UP*0.28,Color("ffd4a7"),0.81,4.52)
	var fixture := Node3D.new()
	fixture.name = "CeilingFan"
	fixture.position = hub
	g.root.add_child(fixture)
	var rotor := Node3D.new()
	rotor.name = "Rotor"
	fixture.add_child(rotor)
	var paddle := _fan_paddle(g)
	for i in 4:
		var blade := MeshInstance3D.new()
		blade.name = "Paddle%d" % (i+1)
		blade.mesh = paddle
		blade.basis = Basis(Vector3.UP,PI*.5*i+.35)*Basis(Vector3.FORWARD,.11)
		rotor.add_child(blade)
	return rotor

static func _fan_paddle(g: Set) -> ArrayMesh:
	var builder := Set.BUILDER.MeshBuilder.new()
	var plan := PackedVector2Array([Vector2(-.065,.267),Vector2(.073,.267),Vector2(.133,.477),
		Vector2(.170,.903),Vector2(.129,1.032),Vector2(-.063,1.087),Vector2(-.144,1.012),Vector2(-.132,.493)])
	var middle := Vector3(0,.05,.65)
	var rise := Vector3.UP*.019
	for i in plan.size():
		var a := Vector3(plan[i].x,.05,plan[i].y)
		var next := plan[(i+1)%plan.size()]
		var b := Vector3(next.x,.05,next.y)
		builder.quad(g.surfaces.fan_blade,middle+rise,a+rise,b+rise,middle+rise,Vector3.UP)
		builder.quad(g.surfaces.fan_blade,middle-rise,b-rise,a-rise,middle-rise,Vector3.DOWN)
		builder.quad(g.surfaces.darkwood,a-rise,b-rise,b+rise,a+rise,Vector3.UP.cross(b-a))
	builder.box(g.surfaces.brass,Vector3(0,.060,.237),Vector3(.099,.065,.264))
	builder.box(g.surfaces.brass,Vector3(0,.081,.339),Vector3(.172,.023,.119))
	for x: float in [-.048,.048]:
		builder.cylinder(g.surfaces.iron,Vector3(x,.094,.341),.019,.008)
	return builder.bake()

static func _wall_details(g: Set) -> void:
	_diner_sign(g)
	_menu_board(g, 2, Vector3(WEST_WALL_X+0.24,2.16,0.82), PI*0.5)
	_menu_board(g, 1, Vector3(-2.42,2.16,-5.04), 0.0)
	var clock := Vector3(WEST_WALL_X+0.33,3.0,2.73)
	g.piece(g.drum_mesh,"brass",clock,Vector3(0.72,0.10,0.72),Basis(Vector3.BACK,PI*0.5))
	g.piece(g.drum_mesh,"ivory",clock+Vector3.RIGHT*0.07,Vector3(0.64,0.05,0.64),Basis(Vector3.BACK,PI*0.5))
	g.rod("tar",clock+Vector3.RIGHT*0.11,clock+Vector3(0.11,0.18,0.10),0.031)
	g.rod("tar",clock+Vector3.RIGHT*0.11,clock+Vector3(0.11,-0.11,-0.16),0.042)

static func _menu_board(g: Set, art_index: int, at: Vector3, yaw: float) -> void:
	var face := Vector3.BACK.rotated(Vector3.UP,yaw)
	g.box("brass",at,Vector3(1.40,1.36,0.14),yaw)
	g.box("slate",at+face*0.09,Vector3(1.26,1.22,0.05),yaw)
	Signs.place_saloon_art(g, art_index, at + face * 0.124, Vector2(1.24, 1.20), Basis(Vector3.UP, yaw))

static func _counter_details(g: Set) -> void:
	for i in 2:
		var p := Vector3(0.99-i*2.25,0.58,BAR_Z+0.646)
		g.box("brass",p,Vector3(0.74,0.39,0.028))
		Signs.place_saloon_art(g, 6 + i, p + Vector3.BACK * 0.020, Vector2(0.67, 0.32))
	var p := Vector3(-1.58,BAR_SURFACE,BAR_Z+0.06)
	g.drum("chrome",p+Vector3.UP*0.04,Vector3(0.53,0.07,0.53))
	g.drum("brass",p+Vector3.UP*0.13,Vector3(0.40,0.12,0.40))
	for j in 6:
		var a := j*TAU/6.0
		g.globe("oxblood",p+Vector3(cos(a)*0.115,0.205,sin(a)*0.115),Vector3(0.11,0.075,0.11))
	for i in 4:
		g.drum("ivory",Vector3(-0.08,BAR_SURFACE+0.011+i*0.021,BAR_Z-0.25),Vector3(0.31,0.022,0.31))
