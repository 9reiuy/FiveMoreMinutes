extends RefCounted
## Street-facing section of the block. The exterior stair is scenery.

const Set := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const Saloon := preload("res://scripts/preview/rooftop_diner/saloon.gd")
const FRONT_Z := -4.14
const EAST_X := 1.35
const FRONT_X := EAST_X-Saloon.SHELL_SIZE.x*0.5
# The dining room opens onto the deck from the front of this floor plate.
const SERVICE_DEPTH := 5.18
const BUILDING_DEPTH := Saloon.SHELL_SIZE.z+SERVICE_DEPTH
const FOOTPRINT := Rect2(EAST_X-Saloon.SHELL_SIZE.x,FRONT_Z-BUILDING_DEPTH,Saloon.SHELL_SIZE.x,BUILDING_DEPTH)
const DINING_ORIGIN := Vector3(FRONT_X,0,FRONT_Z-Saloon.DOOR.z)
const DINING_THRESHOLD := DINING_ORIGIN+Saloon.DOOR
const EAST_WING := Rect2(EAST_X, FOOTPRINT.position.y, 5.92, -9.72-FOOTPRINT.position.y)
const WEST_WING := Rect2(FOOTPRINT.position.x-4.65, FOOTPRINT.position.y, 4.65, FRONT_Z-FOOTPRINT.position.y)
const PLATFORM_WEST_X := -9.04
const WEST_TOWER := Rect2(PLATFORM_WEST_X-6.55,FRONT_Z,6.55,10.37)
const WEST_LEDGE_HEIGHT := 4.72
const WEST_SETBACK := 1.62
const UPPER_GATE := Vector3(3.13, 0, -4.52)
const HALF_STAIR := 0.93

static func build(g: Set, roof: Set, street_y: float) -> void:
	var back := FOOTPRINT.position.y
	var crown := Rect2(FOOTPRINT.position.x,back,FOOTPRINT.size.x,-6.35-back)
	_mass(g,FOOTPRINT,street_y,-0.44,"slate","DinerFoundation")
	var floor_y := Saloon.SHELL_SIZE.y
	roof.capped_box("UpperApartmentsWalls","plaster",
		Vector3(crown.get_center().x,(floor_y+19.1)*0.5,crown.get_center().y),Vector3(crown.size.x,19.1-floor_y,crown.size.y))
	_mass(g,EAST_WING,street_y,13.7,"panel_wall","EastAnnex")
	_mass(g,WEST_WING,street_y,11.6,"panel_wall","WestAnnex")
	_mass(g,WEST_TOWER,street_y,17.4,"panel_wall","WestTerraceTower")
	_annex_roof(g,EAST_WING,13.7,"asphalt_roof")
	_annex_roof(g,WEST_WING,11.6,"cast_roof")
	var west_upper := Rect2(WEST_TOWER.position,WEST_TOWER.size-Vector2(WEST_SETBACK,0))
	_annex_roof(g,west_upper,17.4,"cast_roof")
	var west_ledge := Rect2(west_upper.end.x+0.045,WEST_TOWER.position.y+0.09,WEST_SETBACK-0.13,WEST_TOWER.size.y-0.18)
	g.roof_surface(west_ledge,WEST_LEDGE_HEIGHT,"adjacent_roof")
	var ledge_pipe_x := west_ledge.position.x+0.20
	for y: float in [WEST_LEDGE_HEIGHT+0.17,WEST_LEDGE_HEIGHT+0.35]:
		g.rod("iron",Vector3(ledge_pipe_x,y,west_ledge.position.y+0.44),Vector3(ledge_pipe_x,y,west_ledge.end.y-0.34),0.105)
	for z: float in [west_ledge.position.y+0.65,west_ledge.end.y-0.65]:
		g.box("zinc",Vector3(ledge_pipe_x,WEST_LEDGE_HEIGHT+0.15,z),Vector3(0.32,0.30,0.37))
	_residential_front(roof,crown,7.1,4,"plaster")
	_residential_front(g,WEST_WING,2.55,3)
	_residential_front(g,EAST_WING,5.5,3)
	_annex_bay(g,EAST_WING)
	_west_frontage(g)
	_street_stairs(g)

static func _annex_roof(g: Set, area: Rect2, level: float, finish: String) -> void:
	g.roof_surface(area.grow(-0.09),level,finish)
	var mid := area.get_center()
	for side: float in [-1.0,1.0]:
		var x := mid.x+side*(area.size.x*.5-.14)
		g.box("slate",Vector3(x,level+.19,mid.y),Vector3(.20,.37,area.size.y-.14))
		g.box("zinc",Vector3(x,level+.389,mid.y),Vector3(.29,.057,area.size.y-.11))
	var plant := Vector3(mid.x-.16,level,mid.y+area.size.y*.23)
	g.box("zinc",plant+Vector3.UP*.58,Vector3(1.64,1.10,1.48))
	g.box("painted_rail",plant+Vector3.UP*1.16,Vector3(1.73,.13,1.57))
	for i in 5:
		g.box("tar",plant+Vector3(0,.28+i*.128,.747),Vector3(1.33,.044,.031))
	g.rod("iron",plant+Vector3(.80,.32,.30),plant+Vector3(1.63,.32,.30),0.19)
	g.rod("iron",plant+Vector3(1.63,.13,.30),plant+Vector3(1.63,.775,.30),0.19)

static func _mass(g: Set, lot: Rect2, bottom: float, top: float, finish: String, label: String) -> void:
	var at := Vector3(lot.get_center().x,(bottom+top)*0.5,lot.get_center().y)
	var size := Vector3(lot.size.x,top-bottom,lot.size.y)
	if lot==EAST_WING:
		# The vehicle bay is an actual opening from one side of the annex to the other.
		var ceiling := -3.29
		var sill := -6.42
		var upper := Vector3(at.x,(top+ceiling)*0.5,at.z)
		var slab := Vector3(size.x,top-ceiling,size.z)
		g.capped_box(label+"Walls",finish,upper,slab)
		g.blocker(upper,slab).name = label
		var lower := Vector3(at.x,(sill+bottom)*0.5,at.z)
		g.box(finish,lower,Vector3(size.x,sill-bottom,size.z))
		g.blocker(lower,Vector3(size.x,sill-bottom,size.z))
		for span: Vector2 in [Vector2(lot.position.y,-13.90),Vector2(-10.64,lot.end.y)]:
			var jamb := Vector3(at.x,(sill+ceiling)*0.5,(span.x+span.y)*0.5)
			var dims := Vector3(size.x,ceiling-sill,span.y-span.x)
			g.box(finish,jamb,dims)
			g.blocker(jamb,dims)
		var lip := Vector3(lot.end.x+0.58,ceiling,-12.28)
		g.box("iron",lip,Vector3(1.32,0.19,3.61))
		g.box("neon_amber",lip+Vector3(0.67,-0.025,0),Vector3(0.037,0.055,3.31))
		return
	if lot==WEST_TOWER:
		var lower_height := WEST_LEDGE_HEIGHT-bottom
		g.capped_box("WestCutaway",finish,Vector3(at.x,bottom+lower_height*0.5,at.z),Vector3(size.x,lower_height,size.z))
		var upper_height := top-WEST_LEDGE_HEIGHT
		var upper := Vector3(at.x-WEST_SETBACK*0.5,WEST_LEDGE_HEIGHT+upper_height*0.5,at.z)
		g.capped_box("WestUpperFloors",finish,upper,Vector3(size.x-WEST_SETBACK,upper_height,size.z))
	else:
		g.capped_box(label+"Walls",finish,at,size)
	g.blocker(at,size).name = label

static func _residential_front(g: Set, lot: Rect2, first_y: float, floors: int, cladding := "panel_wall") -> void:
	var bays := maxi(2,roundi(lot.size.x/2.45))
	var z := lot.end.y
	for row in floors:
		var y := first_y+row*3.28
		g.box("iron",Vector3(lot.get_center().x,y-1.59,z+0.19),Vector3(lot.size.x,0.075,0.12))
		for i in bays:
			var x := lot.position.x+(i+0.5)*lot.size.x/bays
			var p := Vector3(x,y,z+0.003)
			# The protruding upper bay owns its own openings.
			if lot==EAST_WING and i==bays-1:
				continue
			var double_bay := (i+floori(absf(lot.position.x)))%3==0
			g.window(Set.DOUBLE_WINDOW if double_bay else Set.CASEMENT,p,Vector2(1.88 if double_bay else 1.63,1.64),0.0,Vector2(lot.size.x/bays,3.28),cladding)
			if (i+row)%4==1:
				g.box("iron",p+Vector3(-0.27,-1.02,0.29),Vector3(0.75,0.40,0.38))
				for k in 3:
					g.box("tar",p+Vector3(-0.27,-1.10+k*0.071,0.49),Vector3(0.52,0.026,0.022))
	for x: float in [lot.position.x+0.19,lot.end.x-0.30]:
		var high := first_y+(floors-1)*3.28+1.48
		g.rod("iron",Vector3(x,first_y-1.5,z+0.18),Vector3(x,high,z+0.18),0.105)
		for row in floors:
			g.drum("brass",Vector3(x,first_y-0.5+row*3.28,z+0.18),Vector3(0.15,0.075,0.15))

static func _annex_bay(g: Set, lot: Rect2) -> void:
	# A projecting bay and its rain hoods turn the corner toward the open street.
	var x := lot.end.x-1.26
	var z := lot.end.y
	for y: float in [2.2,5.48,8.76,12.04]:
		g.box("slate",Vector3(x,y,z+0.36),Vector3(2.44,2.72,0.78))
		g.window(Set.DOUBLE_WINDOW,Vector3(x,y+0.05,z+0.76),Vector2(2.06,1.72),0.0,Vector2(2.44,2.62),"slate")
		g.box("iron",Vector3(x,y+1.38,z+0.48),Vector3(2.70,0.14,1.21))
		var side := Vector3(lot.end.x+0.04,y,lot.end.y-2.2)
		g.window(Set.CASEMENT,side,Vector2(2.05,2.00),PI*0.5)
	var pipe_z := z+0.30
	for y: float in [3.52,3.82]:
		g.rod("iron",Vector3(EAST_X-0.20,y,pipe_z),Vector3(x-1.34,y,pipe_z),0.14)
		g.rod("iron",Vector3(x-1.34,y,pipe_z),Vector3(x-1.34,y+0.54,pipe_z),0.14)

static func _west_frontage(g: Set) -> void:
	var x := PLATFORM_WEST_X
	var z := WEST_TOWER.get_center().y
	# This elevation faces into the terrace. Show its windows, drain stacks and maintenance ledges.
	for row in range(-3,5):
		var y := 1.86+row*3.25
		var wall_x := x-WEST_SETBACK if y>WEST_LEDGE_HEIGHT else x
		g.box("iron",Vector3(wall_x+0.07,y-1.16,z),Vector3(0.20,0.17,WEST_TOWER.size.y))
		for i in 3:
			var p := Vector3(wall_x,y,-2.54+i*3.22)
			g.window(Set.DOUBLE_WINDOW if i==1 else Set.CASEMENT,p,Vector2(2.20 if i==1 else 1.78,1.62),PI*0.5,Vector2(3.22,3.25),"panel_wall")
	for at_z: float in [-3.84,2.19,5.92]:
		g.rod("iron",Vector3(x+0.12,-6.4,at_z),Vector3(x+0.12,WEST_LEDGE_HEIGHT-0.13,at_z),0.11)
		g.rod("iron",Vector3(x-WEST_SETBACK+0.12,WEST_LEDGE_HEIGHT,at_z),Vector3(x-WEST_SETBACK+0.12,16.9,at_z),0.11)
	g.box("slate",Vector3(x+0.06,0.31,z),Vector3(0.19,0.62,WEST_TOWER.size.y))
	# Continue the same building around the corner seen at the bottom left of the frame.
	_residential_front(g,WEST_TOWER,-3.75,3)
	_residential_front(g,Rect2(WEST_TOWER.position,WEST_TOWER.size-Vector2(WEST_SETBACK,0)),6.1,3)

static func edge(g: Set, a: Vector3, b: Vector3) -> void:
	var span := b-a
	g.rail(a,b,maxi(1,ceili(span.length()/1.8)))
	g.blocker((a+b)*0.5+Vector3.UP*0.61,Vector3(0.14,1.22,span.length()+0.035),atan2(span.x,span.z))

static func _gate(g: Set, at: Vector3, across: Vector3) -> void:
	var a := at-across*HALF_STAIR
	var b := at+across*HALF_STAIR
	for foot: Vector3 in [a,b]:
		g.box("tar",foot+Vector3.UP*0.59,Vector3(0.13,1.18,0.13))
	for y: float in [0.19,0.91,1.12]:
		g.rod("iron",a+Vector3.UP*y,b+Vector3.UP*y,0.073)
	for i in range(1,8):
		var foot := a.lerp(b,i/8.0)
		g.rod("iron",foot+Vector3.UP*0.20,foot+Vector3.UP*0.91,0.044)
	g.rod("brass",a+across*0.10+Vector3.UP*0.23,b-across*0.10+Vector3.UP*0.88,0.072)
	var lock := b-across*0.16+Vector3.UP*0.82
	g.box("brass",lock,Vector3(0.15,0.19,0.15))
	g.blocker(at+Vector3.UP*0.67,Vector3(HALF_STAIR*2.0+0.05,1.34,0.16),atan2(-across.z,across.x))

static func _steps(g: Set, foot: Vector3, head: Vector3, count: int) -> void:
	var flat := Vector3(head.x-foot.x,0,head.z-foot.z)
	var forward := flat.normalized()
	var across := Vector3.UP.cross(forward)
	var yaw := atan2(forward.x,forward.z)
	var rise := (head.y-foot.y)/count
	var run := flat.length()/count
	for i in count:
		var at := foot.lerp(head,(i+0.5)/count)
		g.box("iron",at-Vector3.UP*rise*0.5,Vector3(HALF_STAIR*2.0,rise,run+0.015),yaw)
		var lip := at-forward*(run*0.5-0.02)
		g.box("caution_paint" if g.surfaces.has("caution_paint") else "brass",lip+Vector3.UP*0.008,Vector3(HALF_STAIR*2.0-0.08,0.021,0.038),yaw)
	for side: float in [-1.0,1.0]:
		var a := foot+across*HALF_STAIR*side
		var b := head+across*HALF_STAIR*side
		g.rail(a,b,3)
		g.rod("iron",a-Vector3.UP*0.18,b-Vector3.UP*0.18,0.16)

static func _street_stairs(g: Set) -> void:
	_gate(g,UPPER_GATE,Vector3.RIGHT)
	var landing := Vector3(UPPER_GATE.x,2.26,-8.95)
	_steps(g,UPPER_GATE,landing,14)
	g.box("iron",landing+Vector3(0,-0.10,-0.40),Vector3(HALF_STAIR*2.0,0.20,0.84))
	for side: float in [-1.0,1.0]:
		var p := landing+Vector3.RIGHT*HALF_STAIR*side
		g.rail(p,p+Vector3.FORWARD*0.76,1)
	g.box("iron",Vector3(landing.x,3.17,-9.62),Vector3(1.15,1.80,0.13))
	g.box("slate",Vector3(landing.x,3.17,-9.53),Vector3(0.97,1.60,0.060))
	g.box("brass",Vector3(landing.x,4.20,-9.47),Vector3(0.61,0.12,0.28))
	g.globe("table_light",Vector3(landing.x,4.13,-9.43),Vector3(0.23,0.13,0.16))
	g.lamp(Vector3(landing.x,3.98,-9.07),Color("ffc085"),2.6,4.9)
