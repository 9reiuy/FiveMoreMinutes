extends RefCounted

const LIFT := preload("res://scripts/levels/chapter_01/inclined_lift.gd")
const FINISH := preload("res://scripts/levels/chapter_01/upper_dock/upper_dock_finishes.gd")
const MIST := preload("res://scripts/levels/chapter_01/upper_dock/upper_dock_mist.gdshader")
const W := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const M := preload("res://scripts/levels/prologue/level_01/maintenance_environment.gd")
const OPTICS := preload("res://scripts/dream/office_light_optics.gd")
const SIGN_FONT := preload("res://assets/fonts/noto_serif_sc/NotoSerifSC-Variable.ttf")
const BACK_WALL := -29.2
const DOOR_PLANE := BACK_WALL + .58
const DOOR_WIDTH := 12.1
const DOOR_HEIGHT := 5.64
const HALF_WIDTH := 19.5
const DOCK_GAP := .38
const SHAFT_INNER_X := 16.24
const SHAFT_JOIN_Z := 6.4
const SHAFT_END_Z := 51.2
const APRON_OUTER_X := 15.34
const LANDING_INNER_X := APRON_OUTER_X + .06
const RISE_RUN := 22.7
const LOCK_MARK := Vector3(-.63,.016,-3.1)
const WALL_SPOT_ENERGY := 38.0
const BAY_FLOOD_ENERGY := 17.4
const REAR_FLOOD_ENERGY := 12.7

var steel := FINISH.steel(Color("434e52"), .86, .10)
var edge := FINISH.steel(Color("697674"), .74, .08)
var frame := FINISH.steel(Color("292f32"), .89, .10)
var ochre := FINISH.steel(Color("b18b39"), .81, .61)
var deck_paint := FINISH.steel(Color("8b9993"), .91, .66)
var exit_glass := _emissive(Color("64ebb0"),.96)
var amber_glass := _emissive(Color("ffc16a"),1.42)
var light_panel := _emissive(Color("cdeafa"),0.0)
var monitor := _emissive(Color("467f91"),0.0)
var spot_lens := _emissive(Color("d6eaff"),0.0)
var shaft_lights: Array[OmniLight3D] = []
var floods: Array[SpotLight3D] = []
var bridge: Node3D
var gates: Array[Node3D] = []
var wall_spots: Array[SpotLight3D] = []
var transfer_door: MeshInstance3D

func build(parent: Node3D) -> void:
	var shell := W.MeshBuilder.new()
	var wall := FINISH.wall()
	var floor_finish := FINISH.hall_floor()
	var size := Vector3(HALF_WIDTH*2.0,.46,-BACK_WALL-DOCK_GAP)
	shell.box(floor_finish,Vector3(0,-.23,(BACK_WALL-DOCK_GAP)*.5),size)
	var hall_span := SHAFT_JOIN_Z-BACK_WALL
	var hall_center := (SHAFT_JOIN_Z+BACK_WALL)*.5
	shell.box(frame,Vector3(0,17.21,hall_center),Vector3(40.62,.50,hall_span+.58))
	for x: float in [-13.2,-4.6,4.6,13.2]:
		shell.box(steel,Vector3(x,16.85,-14.3),Vector3(.45,.23,29.1))
	_side_walls(shell,wall,floor_finish)
	_rear_wall(shell,wall,floor_finish,parent)
	_floor_details(shell)
	_mesh(parent,"UpperTransferHall",shell)
	_shaft(parent,FINISH.wall(LIFT.GUIDE_GRADE))
	_landing(parent)
	_lights(parent)
	_air(parent)

func finish_carriage(lift: LIFT) -> void:
	var deck := lift.get_node("OnePieceBattleDeck") as MeshInstance3D
	deck.material_override = FINISH.carriage(LIFT.PLAN.ARENA_DECK.size)
	var surfaces := {
		lift.rim_material: steel,
		lift.guide_material: edge,
		lift.frame_material: frame,
		lift.carriage_paint: ochre,
		lift.handrail_material: FINISH.steel(Color("b56040"), .77, .48),
	}
	for piece: MeshInstance3D in lift.find_children("*","MeshInstance3D",true,false):
		if piece == deck or piece.mesh == null:
			continue
		var override := piece.material_override
		if surfaces.has(override):
			piece.material_override = surfaces[override]
		elif override == null:
			for index in piece.mesh.get_surface_count():
				var active := piece.get_active_material(index)
				if surfaces.has(active):
					piece.set_surface_override_material(index,surfaces[active])

func _side_walls(m: W.MeshBuilder, wall: Material, floor_finish: Material) -> void:
	var hall_span := SHAFT_JOIN_Z-BACK_WALL
	var hall_center := (SHAFT_JOIN_Z+BACK_WALL)*.5
	var return_base := rail_axis(0.0,SHAFT_JOIN_Z).y-2.7
	for side: float in [-1.0,1.0]:
		var inner := HALF_WIDTH*side
		m.box(wall,Vector3(inner+side*.36,8.5,hall_center),Vector3(.72,17.0,hall_span+.18))
		m.box(frame,Vector3(inner-side*.21,14.92,-14.5),Vector3(1.13,.52,30.0))
		m.box(steel,Vector3(inner-side*.26,3.12,-14.5),Vector3(.61,.31,29.7))
		var landing_x := side*(LANDING_INNER_X+HALF_WIDTH)*.5
		var landing_width := HALF_WIDTH-LANDING_INNER_X
		m.box(floor_finish,Vector3(landing_x,-.24,(SHAFT_JOIN_Z-DOCK_GAP)*.5),
			Vector3(landing_width,.48,SHAFT_JOIN_Z+DOCK_GAP))
		m.box(frame,Vector3(landing_x,(return_base-.24)*.5,SHAFT_JOIN_Z-.19),
			Vector3(landing_width,-return_base+.21,.38))
		var join_x := side*(SHAFT_INNER_X+HALF_WIDTH)*.5
		m.box(wall,Vector3(join_x,(17.0+return_base)*.5,SHAFT_JOIN_Z),
			Vector3(HALF_WIDTH-SHAFT_INNER_X+.04,17.0-return_base,.44))
		for bay in 5:
			var z := -2.7-float(bay)*5.55
			m.bar(frame,Vector3(inner-side*2.07,.25,z),Vector3(inner-side*.37,10.6,z),.94)
			m.bar(edge,Vector3(inner-side*2.48,.48,z+.43),Vector3(inner-side*.78,10.4,z+.43),.113)
			m.box(steel,Vector3(inner-side*.49,2.18,z-1.77),Vector3(.59,3.61,2.48))
			m.box(frame,Vector3(inner-side*.84,1.35,z-1.77),Vector3(.15,1.67,2.00))
			for fin in 5:
				var y := .79+float(fin)*.24
				m.box(edge,Vector3(inner-side*.94,y,z-1.77),Vector3(.052,.071,1.83))
			m.box(frame,Vector3(inner-side*1.16,8.21,z-2.3),Vector3(1.5,.36,5.40))
			m.box(steel,Vector3(inner-side*.38,11.53,z-1.14),Vector3(.54,3.10,3.62))
			m.box(frame,Vector3(inner-side*.68,11.63,z-1.14),Vector3(.08,2.47,3.05))
			for strip in 4:
				var y := 10.72+float(strip)*.53
				m.box(edge,Vector3(inner-side*.734,y,z-1.14),Vector3(.067,.073,2.94))
			var rail_x := inner-side*1.84
			m.bar(edge,Vector3(rail_x,9.22,z-4.9),Vector3(rail_x,9.22,z+.36),.071)
			for post in 3:
				var at := Vector3(rail_x,8.39,z+.30-float(post)*2.59)
				m.bar(edge,at,at+Vector3.UP*.83,.068)
		for z: float in [-2.3,-15.1,-25.85]:
			var x := side*(16.3+(1.08 if z<-4.0 else .58))
			_cargo(m,Vector3(x,0,z),Vector3(2.19,1.48,1.73))
			_cargo(m,Vector3(x+side*.40,0,z-2.27),Vector3(1.77,1.16,1.62))
			if z<-20.0:
				_cargo(m,Vector3(x,1.48,z),Vector3(1.95,.91,1.70))
	for z: float in [-7.1,-18.1,-27.1]:
		m.box(frame,Vector3(0,15.92,z),Vector3(39.68,.52,.73))
		m.box(steel,Vector3(0,15.71,z+.35),Vector3(38.5,.14,.26))
		for x: float in [-12.77,0.0,12.77]:
			m.box(frame,Vector3(x,15.64,z),Vector3(1.83,.37,.89))
		m.box(light_panel,Vector3(0,15.422,z),Vector3(1.63,.071,.54))

func _rear_wall(m: W.MeshBuilder, wall: Material, floor_finish: Material, parent: Node3D) -> void:
	var back := BACK_WALL+.11
	var wing_width := (40.3-DOOR_WIDTH)*.5
	m.box(wall,Vector3(0,(17.0+DOOR_HEIGHT)*.5,BACK_WALL-.44),Vector3(DOOR_WIDTH,17.0-DOOR_HEIGHT,.88))
	m.box(frame,Vector3(0,11.38,back+.39),Vector3(38.9,.55,.88))
	m.box(steel,Vector3(0,10.98,back+.88),Vector3(38.11,.104,.14))
	var door_panels := W.MeshBuilder.new()
	for side: float in [-1.0,1.0]:
		m.box(wall,Vector3(side*(DOOR_WIDTH+wing_width)*.5,8.5,BACK_WALL-.44),Vector3(wing_width,17.0,.88))
		m.box(frame,Vector3(side*6.39,3.37,back+.12),Vector3(.68,6.79,.54))
		door_panels.box(steel,Vector3(side*3.06,2.82,DOOR_PLANE),Vector3(5.99,DOOR_HEIGHT,.33))
		for joint in 8:
			var y := .38+float(joint)*.641
			door_panels.box(frame,Vector3(side*3.06,y,DOOR_PLANE+.22),Vector3(5.84,.055,.075))
		m.box(ochre,Vector3(side*6.39,2.86,back+.47),Vector3(.39,5.72,.46))
		var exit_x := side*14.5
		var door := Vector3(exit_x,1.23,back+.25)
		m.box(frame,door,Vector3(2.58,2.56,.34))
		m.box(steel,door+Vector3.BACK*.24,Vector3(2.04,2.29,.18))
		m.box(edge,door+Vector3(-side*.63,-.21,.36),Vector3(.32,.08,.075))
		m.box(frame,door+Vector3(0,1.62,.17),Vector3(2.72,.49,.24))
		m.box(exit_glass,door+Vector3(0,1.62,.31),Vector3(2.61,.388,.034))
		_label(parent,"安全出口 ▸",door+Vector3(0,1.626,.337),.319,Color("102c24"))
		_omni(parent,"ExitGuide",door+Vector3(0,1.38,.58),Color("72dfa6"),1.16,2.85)
		for i in 3:
			var x := exit_x+side*(float(i)-1.0)*2.22
			m.box(steel,Vector3(x,7.73,back+.48),Vector3(2.12,1.13,.75))
			m.box(frame,Vector3(x,7.76,back+.89),Vector3(1.86,.82,.09))
			m.box(monitor,Vector3(x,7.81,back+.948),Vector3(1.69,.38,.033))
			m.box(edge,Vector3(x,7.30,back+.91),Vector3(2.04,.079,.18))
			m.box(steel,Vector3(x,7.76,back+.972),Vector3(.070,.82,.045))
	m.box(steel,Vector3(0,6.08,back+.53),Vector3(13.1,.81,.53))
	_label(parent,"上层卸载区",Vector3(0,6.11,back+.83),.62,Color("879799"),true)
	door_panels.box(frame,Vector3(0,DOOR_HEIGHT*.5,DOOR_PLANE-.086),Vector3(.155,DOOR_HEIGHT,.22))
	transfer_door = _mesh(parent,"TransferDoor",door_panels)
	_service_tunnel(m,wall,floor_finish,parent)

func _service_tunnel(m: W.MeshBuilder, wall: Material, floor_finish: Material, parent: Node3D) -> void:
	const END := -49.0
	var middle := (BACK_WALL+END)*.5
	var span := BACK_WALL-END
	m.box(floor_finish,Vector3(0,-.23,middle),Vector3(12.9,.46,span))
	m.box(frame,Vector3(0,6.0,middle),Vector3(12.9,.72,span))
	m.box(wall,Vector3(0,2.85,END),Vector3(12.9,5.7,.65))
	for side: float in [-1.0,1.0]:
		m.box(wall,Vector3(side*6.38,2.85,middle),Vector3(.66,5.7,span))
		m.box(ochre,Vector3(side*4.64,.013,middle),Vector3(.085,.018,span-.45))
		for depth: float in [-32.6,-38.7,-44.8]:
			m.box(frame,Vector3(side*5.94,2.77,depth),Vector3(.32,5.55,.35))
			m.box(amber_glass,Vector3(side*5.77,3.7,depth),Vector3(.073,.126,.43))
			_omni(parent,"ServiceMarker",Vector3(side*5.62,3.65,depth),Color("ffae62"),.88,3.15)

func _floor_details(m: W.MeshBuilder) -> void:
	for side: float in [-1.0,1.0]:
		m.box(deck_paint,Vector3(side*11.48,.008,-14.75),Vector3(.079,.014,25.1))
		m.box(frame,Vector3(side*14.87,.004,-14.65),Vector3(1.19,.009,27.4))
		for segment in 15:
			var z := -1.6-float(segment)*1.9
			_floor_line(m,ochre,Vector3(side*14.36,.016,z-.48),Vector3(side*15.37,.016,z+.45),.23)
		for segment in 8:
			var z := -2.4-float(segment)*3.31
			m.box(frame,Vector3(side*17.09,.004,z),Vector3(.68,.008,1.36))
			for inset in 7:
				m.box(edge,Vector3(side*17.09,.010,z+(float(inset)-3.0)*.161),Vector3(.58,.009,.041))
		for z: float in [-.56,-7.48,-13.8,-22.7,-27.8]:
			m.box(amber_glass,Vector3(side*8.13,.016,z),Vector3(.088,.033,.39))
	for i in 10:
		var x := (float(i)-4.5)*.527
		_floor_line(m,ochre,Vector3(x-.16,.016,-.94),Vector3(x+.16,.016,-.49),.145)
	for i in 40:
		var a := TAU*float(i)/40.0
		var b := TAU*float(i+1)/40.0
		var p := Vector3(cos(a)*8.3,.017,-11.9+sin(a)*5.95)
		var q := Vector3(cos(b)*8.3,.017,-11.9+sin(b)*5.95)
		_floor_line(m,deck_paint,p,q,.067)
	for at: Vector3 in [Vector3(-4.45,0.0,-2.35),Vector3(8.2,0.0,-16.9)]:
		m.box(frame,at+Vector3.UP*.005,Vector3(1.38,.010,.94))
		m.box(steel,at+Vector3.UP*.013,Vector3(1.28,.012,.84))
		m.box(frame,at+Vector3.UP*.023,Vector3(.36,.008,.14))
		m.box(edge,at+Vector3.UP*.028,Vector3(.235,.012,.042))
		for offset: Vector2 in [Vector2(-.55,-.33),Vector2(.55,-.33),Vector2(-.55,.33),Vector2(.55,.33)]:
			m.box(edge,at+Vector3(offset.x,.022,offset.y),Vector3(.069,.008,.069))

static func _floor_line(m: W.MeshBuilder, paint: Material, a: Vector3, b: Vector3, width: float) -> void:
	var offset := (b-a).normalized().cross(Vector3.UP)*width*.5
	m.quad(paint,a-offset,a+offset,b+offset,b-offset,Vector3.UP)

func _cargo(m: W.MeshBuilder, at: Vector3, size: Vector3) -> void:
	var mid := at+Vector3.UP*size.y*.5
	m.box(steel,mid,size)
	for x: float in [-.43,.43]:
		m.box(frame,mid+Vector3(x*size.x,0,0),Vector3(.117,size.y+.044,size.z+.07))
	for side: float in [-1.0,1.0]:
		m.box(frame,mid+Vector3(0,side*size.y*.43,0),Vector3(size.x+.055,.094,size.z+.070))
		m.box(edge,mid+Vector3(side*.33*size.x,.22,size.z*.5+.015),Vector3(.14,.34,.046))
		m.box(ochre,mid+Vector3(side*.29*size.x,-.27,size.z*.5+.017),Vector3(.15,.14,.042))

func _shaft(parent: Node3D, wall: Material) -> void:
	var rails := W.MeshBuilder.new()
	var normal := Vector3(0,1,LIFT.GUIDE_GRADE).normalized()
	rails.box(frame,Vector3(0,17.21,(SHAFT_JOIN_Z+SHAFT_END_Z)*.5),
		Vector3((SHAFT_INNER_X+.56)*2.0,.50,SHAFT_END_Z-SHAFT_JOIN_Z+.18))
	for side: float in [-1.0,1.0]:
		var near := rail_axis(side*SHAFT_INNER_X,SHAFT_JOIN_Z)-Vector3.UP*2.7
		var far := rail_axis(side*SHAFT_INNER_X,SHAFT_END_Z)-Vector3.UP*2.7
		rails.quad(wall,near,far,Vector3(far.x,17.0,far.z),Vector3(near.x,17.0,near.z),Vector3.LEFT*side)
		var strip := rail_axis(side*LANDING_INNER_X,SHAFT_JOIN_Z-.04)+Vector3.UP*.72
		var tail := rail_axis(side*LANDING_INNER_X,SHAFT_END_Z)+Vector3.UP*.72
		var strip_width := Vector3.RIGHT*side*(SHAFT_INNER_X-LANDING_INNER_X+.02)
		rails.quad(steel,strip,strip+strip_width,tail+strip_width,tail,normal)
		rails.bar(frame,strip-Vector3.UP*.105,tail-Vector3.UP*.105,.19)
		for rail: Vector2 in [Vector2(LIFT.RAIL_HALF_GAUGE,0),Vector2(LIFT.WALL_GUIDE_X,LIFT.WALL_GUIDE_RISE)]:
			var a := rail_axis(side*rail.x,-.48)+normal*(rail.y+.225)
			var b := rail_axis(side*rail.x,SHAFT_END_Z-.44)+normal*(rail.y+.225)
			rails.bar(edge,a,b,LIFT.RAIL_HEAD_WIDTH)
			var foot := normal*.46
			rails.bar(frame,a-foot,b-foot,.62)
		for index in 8:
			var z := SHAFT_JOIN_Z+2.18+float(index)*5.75
			var axis := rail_axis(side*SHAFT_INNER_X,z)
			rails.box(frame,axis+Vector3(-side*.14,7.56,0),Vector3(.30,18.0,.45))
			rails.box(edge,axis+Vector3(-side*.309,4.97,0),Vector3(.045,8.54,.29))
			var lamp := axis+Vector3(-side*.22,5.25,1.43)
			rails.box(frame,lamp,Vector3(.44,.66,1.40))
			var lens_position := lamp-Vector3.RIGHT*side*.239
			var lens_size := Vector3(.078,.259,1.18)
			if index in [1,3,5,7]:
				var lens := M.box(parent,"GuideLampLens",lens_size,lens_position,amber_glass)
				var guide := _omni(parent,"GuideLamp",lamp-Vector3.RIGHT*side*.83,Color("f0b46d"),4.8,12.5)
				guide.light_volumetric_fog_energy = .84
				OPTICS.mark_fixture(lens, guide, [lens], -INF, Vector3.LEFT*side)
				shaft_lights.append(guide)
			else:
				rails.box(amber_glass,lens_position,lens_size)
	for index in 25:
		var z := 1.23+float(index)*1.95
		var at := rail_axis(0,z)-normal*.69
		rails.box(frame,at,Vector3(32.3,.22,.42))
		for side: float in [-1.0,1.0]:
			rails.box(ochre,rail_axis(side*LIFT.RAIL_HALF_GAUGE,z)-normal*.19,Vector3(1.1,.142,.39))
	var top := rail_axis(-SHAFT_INNER_X-.035,-.21)-normal*.89
	var bottom := rail_axis(-SHAFT_INNER_X-.035,SHAFT_END_Z+.46)-normal*.89
	var bed_width := Vector3.RIGHT*(SHAFT_INNER_X*2.0+.07)
	rails.quad(FINISH.guide_bed(),top,top+bed_width,bottom+bed_width,bottom,normal)
	_mesh(parent,"ContinuousInclinedGuide",rails)

static func rail_axis(x: float, z: float) -> Vector3:
	return Vector3(x,LIFT.FRONT_RAIL_LEVEL-z*LIFT.GUIDE_GRADE,z)

func add_carriage_aprons(carriage: Node3D) -> void:
	var m := W.MeshBuilder.new()
	var deck := LIFT.PLAN.ARENA_DECK.size
	var inner_x := deck.x*.5-.08
	var apron_width := APRON_OUTER_X-inner_x
	var span := deck.y-.12
	var panel_length := span/7.0
	for side: float in [-1.0,1.0]:
		var x := side*(inner_x+APRON_OUTER_X)*.5
		m.box(frame,Vector3(x,-.233,deck.y*.5),Vector3(apron_width,.33,span))
		m.box(edge,Vector3(side*(APRON_OUTER_X-.06),-.039,deck.y*.5),Vector3(.12,.11,span))
		for i in 7:
			var z := .06+(float(i)+.5)*panel_length
			m.box(steel,Vector3(x,-.066,z),Vector3(apron_width-.26,.069,panel_length-.033))
			for end: float in [-1.0,1.0]:
				m.box(edge,Vector3(side*(APRON_OUTER_X-.23),-.023,z+end*(panel_length*.5-.16)),
					Vector3(.10,.025,.092))
	_mesh(carriage,"SteelCarriageSideAprons",m)

func _landing(parent: Node3D) -> void:
	bridge = Node3D.new()
	bridge.name = "DockingTongue"
	parent.add_child(bridge)
	M.box(bridge,"BearingPlate",Vector3(LIFT.PLAN.BRIDGE_WIDTH,.182,.86),Vector3(0,-.078,0),edge)
	for side: float in [-1.0,1.0]:
		M.box(bridge,"DockLatch",Vector3(.21,.19,.72),Vector3(side*2.39,-.077,-.033),ochre)
		M.box(parent,"DockHousing",Vector3(1.24,.28,.64),Vector3(side*3.19,-.103,-.566),frame)
		M.box(parent,"DockGuide",Vector3(.13,.039,.45),Vector3(side*3.21,.052,-.56),amber_glass)

func add_safety_gates(carriage: Node3D) -> void:
	for side: float in [-1.0,1.0]:
		var gate := Node3D.new()
		gate.name = "UpperGateLeft" if side<0.0 else "UpperGateRight"
		carriage.add_child(gate)
		var m := W.MeshBuilder.new()
		m.box(ochre,Vector3(0,.95,.36),Vector3(2.57,.086,.088))
		m.box(frame,Vector3(0,.57,.36),Vector3(2.57,.060,.071))
		for x: float in [-1.219,-.443,.443,1.219]:
			m.box(frame,Vector3(x,.568,.36),Vector3(.068,.878,.078))
		_mesh(gate,"SlidingHandrail",m)
		gates.append(gate)

func _lights(parent: Node3D) -> void:
	for side: float in [-1.0,1.0]:
		for z: float in [-3.2,-16.7,-27.15]:
			var p := Vector3(side*17.16,2.22,z)
			var housing := M.box(parent,"ServiceSconce",Vector3(.34,.27,.62),p,frame)
			var lens := M.box(parent,"ServiceSconceLens",Vector3(.14,.08,.47),p+Vector3(-side*.207,-.073,0),amber_glass)
			var lamp := _omni(parent,"YellowMaintenanceLamp",p+Vector3(-side*.42,-.10,0),Color("ffe1a0"),1.8,4.7)
			OPTICS.mark_fixture(housing, lamp, [lens], -INF, Vector3.LEFT*side)
		for z: float in [-7.1,-18.1,-27.1]:
			var lamp := _spot(parent,"OverheadBayFlood",Vector3(side*12.77,15.39,z),
				Vector3(side*6.8,0,z+.52),Color("c8dee4"),37.0,36.0)
			lamp.shadow_enabled = z>-22.0
			lamp.light_volumetric_fog_energy = 1.30
			lamp.light_energy = BAY_FLOOD_ENERGY if lamp.shadow_enabled else REAR_FLOOD_ENERGY
			var lens := M.box(parent,"OverheadDiffuser",Vector3(1.63,.071,.54),Vector3(side*12.77,15.422,z),light_panel)
			OPTICS.mark_ceiling_fixture(lens, lamp, [lens], -INF, Vector3.DOWN)
			floods.append(lamp)
		_add_wall_spot(parent,side)

func _add_wall_spot(parent: Node3D, side: float) -> void:
	var at := Vector3(side*17.63,6.32,-13.4)
	var tint := Color("c8e8ff") if side<0.0 else Color("e6f1ff")
	var label := "WestWallSpotlight" if side<0.0 else "EastWallSpotlight"
	var lamp := _spot(parent,label,at,LOCK_MARK+Vector3.UP*.47,tint,5.7,29.5)
	lamp.shadow_enabled = true
	lamp.spot_attenuation = .96
	lamp.spot_angle_attenuation = 1.15
	lamp.light_volumetric_fog_energy = 2.5
	lamp.light_energy = WALL_SPOT_ENERGY
	wall_spots.append(lamp)
	var bracket := (at+Vector3(side*(HALF_WIDTH+.06),at.y,at.z))*.5
	M.box(parent,"SearchlightWallBracket",Vector3(HALF_WIDTH-absf(at.x)+.22,.24,.43),
		bracket-Vector3.UP*.26,frame)
	M.box(parent,"SearchlightBackplate",Vector3(.28,.88,.94),Vector3(side*19.38,at.y-.14,at.z),steel)
	var housing := Node3D.new()
	housing.name = "SearchlightHousing"
	housing.transform = lamp.transform
	parent.add_child(housing)
	M.box(housing,"SteelProjector",Vector3(.92,.71,1.09),Vector3(0,0,.61),steel)
	M.box(housing,"LensBezel",Vector3(.81,.66,.21),Vector3(0,0,.14),frame)
	var lens := M.box(housing,"FresnelLens",Vector3(.58,.44,.04),Vector3(0,0,.045),spot_lens)
	OPTICS.mark_fixture(housing, lamp, [lens], -INF, Vector3.FORWARD)

func _air(parent: Node3D) -> void:
	_fog(parent,"FloorServiceHaze",Vector3(0,2.34,-14.8),Vector3(38.6,5.20,29.0),.052,2.6,Color("a3b5be"))
	_fog(parent,"HallAir",Vector3(0,6.62,-14.9),Vector3(38.9,14.2,28.8),.024,.92,Color("a0b2bf"))
	var slope := atan(LIFT.GUIDE_GRADE)
	var lift_air := rail_axis(0,25.8)+Vector3(0,cos(slope),sin(slope))*3.55
	_fog(parent,"InclineServiceHaze",lift_air,Vector3(32.4,7.4,55.7),.048,1.7,Color("a9b6b3"),slope)

static func _fog(parent: Node3D, label: String, at: Vector3, size: Vector3, density: float,
		falloff: float, tint: Color, slope := 0.0) -> FogVolume:
	var volume := FogVolume.new()
	volume.name = label
	volume.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	volume.position = at
	volume.rotation.x = slope
	volume.size = size
	var material := ShaderMaterial.new()
	material.shader = MIST
	material.set_shader_parameter(&"concentration",density)
	material.set_shader_parameter(&"height_falloff",falloff)
	material.set_shader_parameter(&"scattering",tint)
	volume.material = material
	parent.add_child(volume)
	return volume

static func _label(parent: Node3D, words: String, at: Vector3, height: float, tint: Color, shaded := false) -> void:
	var lettering := Label3D.new()
	lettering.text = words
	lettering.font = SIGN_FONT
	lettering.font_size = 84
	lettering.pixel_size = height/84.0
	lettering.outline_size = 0
	lettering.modulate = tint
	lettering.position = at
	lettering.shaded = shaded
	lettering.double_sided = false
	parent.add_child(lettering)

static func _mesh(parent: Node3D, label: String, builder: W.MeshBuilder) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = label
	mesh.mesh = builder.bake()
	parent.add_child(mesh)
	return mesh

static func _emissive(tint: Color, brightness: float) -> StandardMaterial3D:
	var mat := M.metal(tint,.84)
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = brightness
	return mat

static func _spot(parent: Node3D, label: String, at: Vector3, target: Vector3, tint: Color,
		angle: float, reach: float) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.name = label
	light.transform = Transform3D(Basis.looking_at(target-at),at)
	light.light_color = tint
	light.light_energy = 0.0
	light.light_volumetric_fog_energy = .64
	light.spot_range = reach
	light.spot_angle = angle
	light.spot_attenuation = 1.03
	light.spot_angle_attenuation = .58
	parent.add_child(light)
	return light

static func _omni(parent: Node3D, label: String, at: Vector3, tint: Color, power: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = label
	light.position = at
	light.light_color = tint
	light.light_energy = power
	light.light_volumetric_fog_energy = .35
	light.omni_range = reach
	light.omni_attenuation = 1.17
	parent.add_child(light)
	return light
