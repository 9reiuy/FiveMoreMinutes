extends Node3D

const Set := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")

const DOOR_DEPTH := 1.29
const REAR := 6.35
const RECESSED_END := DOOR_DEPTH+2.68
const HALF_WIDTH := 3.23
const HALF_OPENING := .84
const OPENING_HEIGHT := 2.09
const EAVE_HEIGHT := 2.60
const FLOOR_HEIGHT := .034

var door_open := 0.0
var door_leaves: Array[Node3D] = []
var roof: MeshInstance3D
var indicator: MeshInstance3D
var closed_light: Material
var open_light: Material

func build(palette: Dictionary, index: int, title: String, recessed := false) -> void:
	var room := Set.new(self,palette)
	var cladding := ["soot_plaster", "podium", "facade_concrete", "board_cast"][index] as String
	var trim := ["oxblood", "teal", "painted_rail", "iron"][index] as String
	if recessed:
		_recess(room,cladding)
	else:
		_shell(room,cladding,trim,index)
	_entrance(room,cladding,trim,index)
	_station_name(room,index,title,trim,recessed)
	_facade_details(room,index,trim)
	room.flush()

func threshold() -> Vector3:
	return to_global(Vector3(0,FLOOR_HEIGHT,DOOR_DEPTH))

func aisle() -> Vector3:
	return to_global(Vector3(0,FLOOR_HEIGHT,DOOR_DEPTH+1.04))

func waiting_spot() -> Vector3:
	return to_global(Vector3(-.86,FLOOR_HEIGHT,DOOR_DEPTH+1.93))

func arrival_spot() -> Vector3:
	return to_global(Vector3(1.03,FLOOR_HEIGHT,DOOR_DEPTH+2.00))

func set_door(value: float) -> void:
	door_open = value
	for i in door_leaves.size():
		var side := -1.0 if i==0 else 1.0
		door_leaves[i].position.x = side*(HALF_OPENING*.5+value*(HALF_OPENING+.055))
	var finish := open_light if value>.92 else closed_light
	if indicator.material_override!=finish:
		indicator.material_override = finish

func _recess(g: Set, wall: String) -> void:
	var depth := RECESSED_END-DOOR_DEPTH
	var mid := (DOOR_DEPTH+RECESSED_END)*.5
	g.box("podium",Vector3(0,-.041,mid),Vector3(HALF_WIDTH*2,.15,depth))
	g.box("chrome",Vector3(0,.016,DOOR_DEPTH),Vector3(HALF_OPENING*2,.044,.22))
	for side: float in [-1.0,1.0]:
		g.box(wall,Vector3(side*HALF_WIDTH,1.42,mid),Vector3(.22,2.84,depth))
	g.box(wall,Vector3(0,1.42,RECESSED_END),Vector3(HALF_WIDTH*2,2.84,.18))
	# The soffit is part of the existing gallery. Close the facade up to its lintel.
	g.box(wall,Vector3(0,3.21,DOOR_DEPTH+.04),Vector3(HALF_WIDTH*2+.22,1.54,.24))

func _shell(g: Set, wall: String, trim: String, index: int) -> void:
	var mid := (DOOR_DEPTH+REAR)*.5
	var depth := REAR-DOOR_DEPTH
	g.box("podium",Vector3(0,-.105,mid),Vector3(HALF_WIDTH*2,.278,depth+.03))
	g.box("chrome",Vector3(0,.016,DOOR_DEPTH),Vector3(HALF_OPENING*2,.044,.22))
	for side: float in [-1.0,1.0]:
		var x := HALF_WIDTH*side
		g.box(wall,Vector3(x,EAVE_HEIGHT*.5,mid),Vector3(.19,EAVE_HEIGHT,depth))
		g.box(trim,Vector3(x,.656,mid),Vector3(.23,.15,depth))
		for z: float in [2.60,4.86]:
			g.window(Set.CASEMENT,Vector3(x+side*.099,1.50,z),Vector2(1.29,1.07),side*PI*.5,
				Vector2(1.58,1.41),wall)
		g.box(trim,Vector3(x,EAVE_HEIGHT-.02,mid),Vector3(.28,.23,depth+.26))
	g.box(wall,Vector3(0,EAVE_HEIGHT*.5,REAR),Vector3(HALF_WIDTH*2,EAVE_HEIGHT,.18))
	for x: float in [-2.10,0.0,2.10]:
		g.window(Set.DOUBLE_WINDOW,Vector3(x,1.44,REAR+.095),Vector2(1.43,1.16),0.0,
			Vector2(1.76,1.47),wall)
	var covering := ["adjacent_roof", "iron", "cast_roof", "asphalt_roof"][index] as String
	roof = _mesh_box(g,self,g.surfaces[covering],Vector3(0,EAVE_HEIGHT+.10,mid),Vector3(HALF_WIDTH*2+.30,.21,depth+.27))
	roof.name = "OpaqueRoof"
	for edge: float in [-1.0,1.0]:
		g.box(trim,Vector3(edge*(HALF_WIDTH+.08),EAVE_HEIGHT+.239,mid),Vector3(.122,.095,depth+.30))
		g.box(trim,Vector3(0,EAVE_HEIGHT+.229,mid+edge*(depth*.5+.095)),Vector3(HALF_WIDTH*2+.30,.072,.114))
	if index==1:
		for seam in 10:
			g.box("zinc",Vector3((float(seam)-4.5)*.62,EAVE_HEIGHT+.216,mid),Vector3(.036,.039,depth-.14))
	var vent := Vector3(2.15,EAVE_HEIGHT+.358,REAR-.82)
	g.box("painted_rail",vent,Vector3(1.19,.30,.76))
	for i in 5:
		g.box("iron",vent+Vector3(-.43+float(i)*.21,.16,0),Vector3(.060,.041,.57))
	g.rod("iron",vent+Vector3(-.59,.04,0),vent+Vector3(-1.86,.04,0),.14)

func _entrance(g: Set, wall: String, trim: String, index: int) -> void:
	var side_span := HALF_WIDTH-HALF_OPENING
	for side: float in [-1.0,1.0]:
		var x := side*(HALF_OPENING+side_span*.5)
		g.box(wall,Vector3(x,EAVE_HEIGHT*.5,DOOR_DEPTH),Vector3(side_span,EAVE_HEIGHT,.21))
		var window_layout := Set.DOUBLE_WINDOW if index<2 else Set.CASEMENT
		g.window(window_layout,Vector3(x,1.435,DOOR_DEPTH-.107),Vector2(1.73,1.15),PI,Vector2(2.01,1.46),wall)
		g.box(trim,Vector3(x,.675,DOOR_DEPTH-.02),Vector3(side_span,.14,.29))
		for upright: float in [HALF_OPENING+.065,2.06]:
			g.box("iron",Vector3(side*upright,1.27,DOOR_DEPTH),Vector3(.125,2.52,.22))
	g.box(wall,Vector3(0,2.309,DOOR_DEPTH),Vector3(HALF_WIDTH*2,.43,.28))
	g.box(trim,Vector3(0,EAVE_HEIGHT-.017,DOOR_DEPTH-.21),Vector3(HALF_WIDTH*2+.20,.22,.46))
	g.box("painted_rail",Vector3(0,OPENING_HEIGHT+.078,DOOR_DEPTH+.12),Vector3(3.58,.13,.29))
	g.box("tube_gold",Vector3(0,OPENING_HEIGHT+.135,DOOR_DEPTH-.092),Vector3(1.65,.037,.043))
	closed_light = g.surfaces.tube_gold
	open_light = g.surfaces.tube_mint
	indicator = _mesh_box(g,self,closed_light,Vector3(HALF_OPENING+.204,1.67,DOOR_DEPTH-.142),Vector3(.086,.22,.075))
	indicator.name = "DoorIndicator"
	for side: float in [-1.0,1.0]:
		var leaf := Node3D.new()
		leaf.name = "DoorLeft" if side<0.0 else "DoorRight"
		leaf.position.z = DOOR_DEPTH+.145
		add_child(leaf)
		door_leaves.append(leaf)
		var wide := HALF_OPENING-.021
		_mesh_box(g,leaf,g.surfaces.glass,Vector3(0,OPENING_HEIGHT*.5,0),
			Vector3(wide,OPENING_HEIGHT-.13,.070))
		for border: float in [-1.0,1.0]:
			_mesh_box(g,leaf,g.surfaces.painted_rail,Vector3(border*wide*.5,OPENING_HEIGHT*.5,0),
				Vector3(.052,OPENING_HEIGHT-.041,.16))
			var y := .5*OPENING_HEIGHT+border*(.5*OPENING_HEIGHT-.059)
			_mesh_box(g,leaf,g.surfaces.painted_rail,Vector3(0,y,0),Vector3(wide,.073,.16))
		_mesh_box(g,leaf,g.surfaces.chrome,Vector3(-side*.25,1.009,-.093),Vector3(.123,.065,.069))
	set_door(0.0)

func _mesh_box(g: Set, parent: Node3D, finish: Material, at: Vector3, size: Vector3) -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	prop.mesh = g.box_mesh
	prop.material_override = finish
	prop.position = at
	prop.scale = size
	parent.add_child(prop)
	return prop

func _station_name(g: Set, index: int, title: String, trim: String, recessed: bool) -> void:
	var tube := "neon_amber" if index<2 else "neon_jade"
	var raked := Basis(Vector3.RIGHT,-.34)
	var front := Transform3D(Basis(Vector3.UP,PI)*raked,Vector3(0,2.561,DOOR_DEPTH-.524))
	_nameplate(g,front,title,trim,tube)
	if not recessed and position.z>0.0:
		var back := Transform3D(raked,Vector3(0,2.63,REAR+.207))
		_nameplate(g,back,title,trim,tube)

func _nameplate(g: Set, face: Transform3D, title: String, trim: String, tube: String) -> void:
	g.piece(g.box_mesh,trim,face.origin,Vector3(4.80,.556,.24),face.basis)
	g.piece(g.box_mesh,tube,face*Vector3(0,-.211,.126),Vector3(4.59,.031,.065),face.basis)
	var label := g.lettering(title,face*Vector3(0,.012,.137),.456,Color("fff2d8"),0.0,true)
	label.basis = face.basis

func _facade_details(g: Set, index: int, trim: String) -> void:
	var tint := [Color("ffd1a1"),Color("f0ba83"),Color("ceddca"),Color("c7eae2")][index] as Color
	var porch := Vector3(0,2.13,DOOR_DEPTH-.32)
	g.box("iron",porch+Vector3.UP*.072,Vector3(1.86,.125,.29))
	var lens := g.fixture_lens(g.box_mesh,"table_light" if index<2 else "tube_mint",porch,Vector3(1.45,.062,.14))
	var door_lamp := g.lamp(porch+Vector3(0,-.26,-.45),tint,2.34,4.73,index==0)
	door_lamp.light_volumetric_fog_energy = .14
	Set.OPTICS.mark_fixture(lens, door_lamp, [lens], -INF, Vector3.FORWARD)
	if index<2:
		var awning := Vector3(-2.11,1.993,DOOR_DEPTH-.31)
		var pitch := Basis(Vector3.RIGHT,-.16)
		g.piece(g.box_mesh,"iron",awning,Vector3(1.94,.082,.48),pitch)
		for stripe in 6:
			var panel := awning+Vector3(-.817+float(stripe)*.32,.047,-.012)
			var finish := trim if stripe%2==0 else "enamel"
			g.piece(g.box_mesh,finish,panel,Vector3(.322,.026,.493),pitch)
		g.box("brass",awning+Vector3(0,-.022,-.242),Vector3(1.99,.068,.070))
	else:
		var reader := Vector3(1.087,1.205,DOOR_DEPTH-.122)
		g.box("iron",reader,Vector3(.235,.382,.122))
		g.box("black",reader+Vector3(0,.086,-.070),Vector3(.163,.131,.031))
		g.box("tube_mint",reader+Vector3(0,-.066,-.070),Vector3(.123,.047,.042))
