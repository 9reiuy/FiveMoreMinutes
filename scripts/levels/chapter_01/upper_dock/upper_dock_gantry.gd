extends "res://scripts/levels/chapter_01/upper_dock/upper_dock_art.gd"
## Gantry 07: an exposed freight landing off the outer skin of the arcology.
const EDGE_X := 21.6
const LANE := -8.25
const DISTRICT = preload("res://scripts/levels/chapter_01/upper_dock/upper_dock_harbour.gd")
var district := DISTRICT.new()
var guide := _emissive(Color("96f5e9"),2.3)
var cherry := _emissive(Color("ff4931"),3.2)
var cadmium := _emissive(Color("ffbb5c"),2.8)
var palladium := FINISH.steel(Color("aab6bc"),.39,.4)
var beam := FINISH.steel(Color("374342"),.48,.34)
var brass := FINISH.steel(Color("9c6231"),.54,.47)
var balcony: Array[SpotLight3D] = []
var wake: Array[OmniLight3D] = []
var lip: SpotLight3D
var down: SpotLight3D
var apron: Node3D
var numbers = []
var counterweight: Node3D

func build(parent:Node3D) -> void:
	super.build(parent)
	var m = W.MeshBuilder.new()
	_gantry(m,parent)
	_decks(m,parent)
	_skin(m,parent)
	_mesh(parent,"DryDock_07",m)
	for i in wall_spots.size():
		var lamp = wall_spots[i]
		lamp.look_at(Vector3(3.05,.45,LANE))
		lamp.spot_angle=6.7 if i==0 else 8.5
		lamp.spot_range=39.
		var housing = parent.get_node_or_null("SearchlightHousing")
		if i==0 and housing:housing.basis=lamp.basis
	# The side opened to the lower city. Remove the two unmounted service lamps.
	for node in parent.get_children():
		if node is Node3D and node.position.x>16. and node.position.z>-12. and node.position.z< -2. and (str(node.name).contains("Sconce") or (node is OmniLight3D and absf(node.position.z+3.2)<.1) or (node is MeshInstance3D and absf(node.position.z+3.2)<.1 and node.position.y>1.9)):
			node.hide()
	district.install(parent)
	_air_lighting(parent)
	

func _side_walls(m: W.MeshBuilder, wall: Material, floor_finish: Material) -> void:
	var hall_span := SHAFT_JOIN_Z-BACK_WALL
	var hall_center := (SHAFT_JOIN_Z+BACK_WALL)*.5
	var return_base := rail_axis(0.0,SHAFT_JOIN_Z).y-2.7
	for side: float in [-1.0,1.0]:
		var inner := HALF_WIDTH*side
		if side < 0.0:
			m.box(wall,Vector3(inner+side*.36,8.5,hall_center),Vector3(.72,17.0,hall_span+.18))
		else:
			for span in [Vector2(BACK_WALL,-14.65),Vector2(-.38,SHAFT_JOIN_Z)]:
				m.box(wall,Vector3(19.86,8.50,(span.x+span.y)*.5),Vector3(.72,17.,span.y-span.x))
			m.box(wall,Vector3(19.86,14.25,-8.22),Vector3(.72,5.5,16.2))
		m.box(frame,Vector3(inner-side*.21,14.92,-14.5),Vector3(1.13,.52,30.0))
		if side<0.0:m.box(steel,Vector3(inner-side*.26,3.12,-14.5),Vector3(.61,.31,29.7))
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
			if side>0. and bay<3: continue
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
			if side>0. and z>-18.0: continue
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

func _rail(m, a:Vector3,b:Vector3,count:int,bright:bool=false):
	for i in count+1:
		var p = a.lerp(b,float(i)/count)
		m.bar(beam,p,p+Vector3.UP*1.08,.092)
		m.box(frame,p+Vector3.UP*.12,Vector3(.19,.21,.19))
	for pair in [[.18,frame,.13],[.59,steel,.041],[1.04,brass if bright else edge,.087]]:
		var offset = Vector3.UP*float(pair[0])
		m.bar(pair[1],a+offset,b+offset,pair[2])

func _decks(m,parent):
	# A second line of guards stands on the real observation catwalk.
	for pair in [[Vector3(.0,4.67,-22.7),Vector3(38.85,.66,3.3)],[Vector3(-14.70,4.67,-11.7),Vector3(3.2,.66,18.7)]]:
		var p = pair[0]
		var s = pair[1]
		m.box(frame,p,s)
		m.box(steel,p-Vector3.UP*.20,s+Vector3(.09,-.52,.08))
		m.box(beam,p+Vector3.UP*.22,s+Vector3(.10,-.51,.12))
	_rail(m,Vector3(-15,5,-21.18),Vector3(18.,5,-21.18),15,true)
	_rail(m,Vector3(-13.26,5,-21.2),Vector3(-13.26,5,-2.6),9,true)
	for x in [-15.,-9.,-3.,3.,9.,15.]:
		m.box(beam,Vector3(x,2.08,-23.4),Vector3(.56,4.22,.7))
		m.bar(steel,Vector3(x,2.32,-23.4),Vector3(x,4.53,-21.37),.31)
		m.box(steel,Vector3(x,4.4,-21.01),Vector3(1.6,.41,.28))
		m.box(guide,Vector3(x,4.37,-20.84),Vector3(1.24,.043,.06))
		m.box(monitor,Vector3(x,3.1,-23.),Vector3(.1,1.47,.12))
		var l = _spot(parent,"ObservationPool",Vector3(x,4.24,-21.55),Vector3(x,0,-18.5),Color("8bdfdc"),34.,11.)
		l.light_volumetric_fog_energy=.32
		balcony.append(l)
	# Suspended operations booth, recessed windows, steel sash, consoles and split blinds.
	var smoke = FINISH.steel(Color("193336"),.23)
	for x in [-11.6,11.6]:
		m.box(beam,Vector3(x,7.7,-26.19),Vector3(9.95,5.8,4.02))
		m.box(frame,Vector3(x,7.47,-24.1),Vector3(9.82,3.84,.45))
		for index in 7:
			var c = x+(index-3)*1.35
			m.box(smoke,Vector3(c,7.65,-23.82),Vector3(1.29,2.83,.15))
			m.box(amber_glass if index not in [0,5] else monitor,Vector3(c,8.0,-23.723),Vector3(1.18,1.98,.035))
			m.box(beam,Vector3(c,7.36,-23.62),Vector3(.75,.56,.18))
			m.box(guide,Vector3(c,7.39,-23.516),Vector3(.57,.26,.048))
			for i in 4:
				m.box(steel,Vector3(c,8.99-i*.153,-23.61),Vector3(1.32,.048,.26))
			m.box(palladium,Vector3(c-.65,7.52,-23.71),Vector3(.074,3.25,.31))
		m.box(steel,Vector3(x,9.61,-23.87),Vector3(10.19,.41,1.61))
		m.box(ochre,Vector3(x,6.52,-23.71),Vector3(9.57,.06,.13))
		_omni(parent,"ControlRoomSpill",Vector3(x,7.25,-22.84),Color("ffd29a"),2.2,6.4)
	for i in 4:
		var z = -3.-5.6*i
		m.box(beam,Vector3(-15.4,2.25,z),Vector3(.47,4.53,.56))
		m.bar(steel,Vector3(-15.4,2,z),Vector3(-13.4,4.44,z),.24)
		m.box(cadmium,Vector3(-13.08,4.7,z),Vector3(.045,.073,1.48))
	for x in [-6.9,6.9]:
		m.box(beam,Vector3(x,9.17,-24.2),Vector3(.57,8.26,.58))
		m.box(cherry,Vector3(x,10.7,-23.86),Vector3(.068,.83,.056))
	# Worn loading rectangle in the main floor.
	for x in [-9.3,11.1]:
		m.box(ochre,Vector3(x,.014,-11.85),Vector3(.094,.018,20.7))
	for j in 21:
		var x = -9.0+float(j)*.98
		m.box(ochre,Vector3(x,.011,-1.5),Vector3(.56,.016,.123))
	for x in [3.5,6.45,9.4,12.35,15.3]:
		for side in [-1,1]:
			var p = Vector3(x,.023,LANE+side*2.88)
			_floor_line(m,deck_paint,p+Vector3(-.54,0,side*.40),p,.125)
			_floor_line(m,deck_paint,p+Vector3(-.54,0,-side*.40),p,.125)

func _gantry(m,parent):
	# Side portal, suspension track and jacking gear above the loading lip.
	for z in [-14.67,.21]:
		var p = Vector3(19.13,0,z)
		m.box(frame,p+Vector3.UP*5.75,Vector3(1.7,11.51,1.04))
		for dz in [-.46,.46]:
			m.box(steel,p+Vector3(0,5.8,dz),Vector3(1.98,11.58,.18))
			m.box(ochre,p+Vector3(-.97,2.03,dz),Vector3(.16,4.06,.23))
		for y in 7:
			m.box(beam,p+Vector3(-.89,1.4+y*1.49,0),Vector3(.17,1.31,.76))
			m.box(edge,p+Vector3(-1.,1.9+y*1.49,0),Vector3(.087,.061,.67))
		for y in [1.6,5.2,8.8]:
			m.box(cherry,p+Vector3(-1.,y,0),Vector3(.14,.13,.43))
		_omni(parent,"DockBeacon",p+Vector3(-1.18,1.73,0),Color("ff481b"),1.8,3.4)
		m.bar(brass,p+Vector3(-.1,4.0,0),p+Vector3(-3.6,11.7,0),.43)
		var j = Vector3(18.95,.0,(-11.78 if z< -7. else -1.54))
		m.box(frame,j+Vector3.UP*.36,Vector3(3.86,.72,.75))
		for i in 6:
			m.box(ochre,j+Vector3(-1.55+i*.63,.72,0),Vector3(.33,.045,.77))
		m.box(guide,j+Vector3(-1.94,.47,0),Vector3(.065,.119,.61))
		if z<0.:_rail(m,j+Vector3(1.28,.0,0),j+Vector3(1.28,0,signf(z+8.)*2.36),2,true)
	for z in [-12.3,-4.15]:
		var a = Vector3(14.,11.35,z)
		m.box(beam,a,Vector3(24.,.78,.82))
		for y in [-.43,.43]:m.box(palladium,a+Vector3.UP*y,Vector3(24.,.16,1.08))
		m.box(ochre,a+Vector3(0,0,.46),Vector3(23.,.12,.06))
		for i in 6:m.box(amber_glass,a+Vector3(-10+i*4.0,-.54,0),Vector3(.64,.08,.23))
	counterweight=Node3D.new()
	counterweight.name="RetractableSpreader"
	parent.add_child(counterweight)
	var b = W.MeshBuilder.new()
	for z in [-12.35,-4.17]:
		b.box(ochre,Vector3(0,10.82,z),Vector3(3.3,1.42,1.51))
		for sign_x in [-1,1]:
			b.bar(frame,Vector3(sign_x*.69,10.23,z),Vector3(sign_x*.69,7.05,z),.055)
			b.box(frame,Vector3(sign_x*1.4,10.81,z+.79),Vector3(.15,1.07,.1))
	b.box(brass,Vector3(0,7.12,LANE),Vector3(1.89,.58,8.47))
	for z in [-11.6,-4.85]:
		b.box(guide,Vector3(-.97,7.15,z),Vector3(.12,.12,.85))
	_mesh(counterweight,"Spreader",b)
	counterweight.position.x=22.2

func _skin(m,parent):
	# Folded edge visible as the camera leaves the hall and crosses the facade.
	m.box(beam,Vector3(20.55,-.37,LANE),Vector3(2.1,.68,12.9))
	m.box(frame,Vector3(20.9,-1.2,LANE),Vector3(1.29,1.90,12.97))
	for i in 16:
		var z = LANE+(i-7.5)*.8
		m.box(palladium,Vector3(20.53,-.063,z),Vector3(2.03,.089,.788))
		m.box(ochre,Vector3(21.36,-.014,z),Vector3(.37,.06,.78))
		_floor_line(m,frame,Vector3(21.11,.032,z-.25),Vector3(21.58,.032,z+.25),.244)
		m.box(steel,Vector3(21.61,-.63,z),Vector3(.12,1.12,.12))
		m.box(cadmium if i%4==0 else frame,Vector3(21.62,-.38,z+.4),Vector3(.139,.087,.58))
	for y in [-.11,-1.22,-2.06]:m.box(edge,Vector3(21.54,y,LANE),Vector3(.22,.12,12.97))
	# Split the podium into a dock foundation and an outboard return.
	# Nothing from the facade may occupy the moving platform or its side guides.
	var cut = -DOCK_GAP-.48
	var side_x = SHAFT_INNER_X+.61
	var skin_x = 18.76
	m.box(frame,Vector3(11.76,-68.,(cut-31.80)*.5),Vector3(14.,133.4,31.80+cut))
	m.box(frame,Vector3((side_x+skin_x)*.5,-68.,(19.60+cut)*.5),Vector3(skin_x-side_x,133.4,19.60-cut))
	# Close the view under the docking plate without intruding on the rails.
	m.box(frame,Vector3(0,-3.56,-DOCK_GAP-.24),Vector3(2.*SHAFT_INNER_X,6.22,.48))
	for sign_x in [-1.,1.]:
		m.box(frame,Vector3(sign_x*(SHAFT_INNER_X+.22),-3.62,(SHAFT_JOIN_Z-DOCK_GAP)*.5),Vector3(.44,6.32,SHAFT_JOIN_Z+DOCK_GAP))
	for i in 15:
		var x = 2.08*(i-7)
		m.box(steel,Vector3(x,-1.15,-DOCK_GAP+.045),Vector3(.18,1.32,.10))
		m.box(edge,Vector3(x,-.65,-DOCK_GAP+.098),Vector3(.084,.22,.016))
	for i in 8:
		var z = -34+i*6.72
		m.box(steel,Vector3(19.15,-65.,z),Vector3(1.02,128.,5.84))
		m.box(beam,Vector3(19.73,-65.,z),Vector3(.34,128.,4.61))
		m.box(edge,Vector3(19.97,-66.,z-2.23),Vector3(.26,128.,.21))
		m.box(frame,Vector3(20.16,-66.,z+.96),Vector3(.54,128.,.47))
		m.box(brass,Vector3(20.19,-66.,z+1.49),Vector3(.27,128.,.36))
		for j in 15:
			var y = -4.-j*8.6
			m.box(steel,Vector3(20.2,y,z),Vector3(.55,.51,5.95))
			m.box(guide if (j+i)%4==0 else amber_glass,Vector3(20.51,y+.035,z),Vector3(.08,.14,1.05))
		if z< -12. or z> -4.:
			m.bar(steel,Vector3(20.,-7.1,z),Vector3(21.36,-1.2,z),.63)
	for j in 4:
		var y = -3.-j*9.
		_omni(parent,"VerticalGuide",Vector3(21.41,y,-10.4),Color("71cfff"),2.8,5.5)

func _air_lighting(parent):
	lip=_spot(parent,"HarbourSpill",Vector3(24,7,-9.9),Vector3(10,.1,-7.1),Color("8abfd6"),29.,26.)
	lip.light_energy=16.0
	lip.shadow_enabled=true
	lip.light_volumetric_fog_energy=.35
	down=_spot(parent,"DownwardPool",Vector3(22.6,-.21,-12.7),Vector3(26.25,-10.,-8.6),Color("b2e1eb"),31.,38.)
	down.light_energy=18.7
	down.light_volumetric_fog_energy=.57
	for i in 6:
		var l = _omni(parent,"ApproachLamp",Vector3(13.5+i*1.42,.56,-12.08),Color("ffae56"),1.45,2.39)
		wake.append(l)
