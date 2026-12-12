extends Node3D
## The bridge feeder runs from the breaker desk to the red lift pit.
## Use the same painted steel, hardware and camera feeds as the dispatch office.
const SIGNAL := preload("res://scripts/levels/chapter_01/equipment_signal.gd")
const HUB := preload("res://scripts/levels/chapter_01/logistics_hub_art.gd")
const WH := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
var shutter := Node3D.new()
var side_light: OmniLight3D
var desk_light: OmniLight3D
var rim: OmniLight3D
var status: MeshInstance3D
var conduit: Array[MeshInstance3D] = []
var reserve: Array[MeshInstance3D] = []
var canopy: Array[MeshInstance3D] = []
var m: Dictionary
var previous := -1
var last_lit := -1
var last_charge := -1

# Most of the equipment is assembled in switchroom coordinates. The cable
# trench and bridge drum positions are measured from the hangar datum.
func _fixture(h, label: String, r: Rect2) -> void:
	h._fixture_body(label,Rect2(r.position+Vector2(position.x,position.z),r.size))

func build(bridge) -> void:
	position = Vector3(bridge.ROOM_X,0.,bridge.ROOM_Z)
	var h = bridge.area
	var kit = h.m
	m = HUB.materials()
	var b := WH.MeshBuilder.new()
	var passage := Rect2(-5.65,16.25,.20,4.5)
	passage.position += Vector2(position.x,position.z)
	bridge.obstacle("WestLeaf",passage)
	# Enclosed staff pocket. Both leaves and side returns have actual bounds.
	for z in [16.13,20.87]:
		_fixture(h,"Return",Rect2(-8.08,z-.11,2.62,.22))
		b.box(m.slate_mid,Vector3(-6.78,1.32,z),Vector3(2.65,2.64,.22))
		b.box(m.rack_orange,Vector3(-5.52,1.46,z),Vector3(.26,2.92,.24))
		for y in [.23,.55,.87]:
			b.box(m.hazard,Vector3(-5.37,y,z),Vector3(.06,.16,.28))
	b.box(h.cutout.top_black,Vector3(-6.97,2.85,18.5),Vector3(2.24,.25,4.86))
	b.box(m.trench_steel,Vector3(-5.57,2.89,18.5),Vector3(.59,.53,4.99))
	b.box(m.hazard,Vector3(-5.26,2.78,18.5),Vector3(.045,.19,4.54))
	add_child(shutter)
	shutter.position = Vector3(-5.56,2.65,18.5)
	kit.box(shutter,"Slats",Vector3(.15,2.64,4.5),Vector3(0.,-1.32,0.),m.corrugated)
	kit.box(shutter,"Sill",Vector3(.24,.13,4.52),Vector3(0.,-2.58,0.),m.safety_yellow)
	for i in 8:
		b.box(m.safety_yellow,Vector3(-5.08,.033,16.52+i*.56),Vector3(.72,.018,.195))
	side_light = SIGNAL.local_spill(bridge.light(position+Vector3(-5.,2.32,18.55),SIGNAL.STOP,.26,2.8))
	side_light.shadow_enabled = false
	# A solid island with escape lanes at either end, a lit duty desk to the west.
	var island := Rect2(-1.4,17.85,3.7,1.62)
	_fixture(h,"Generator",island)
	WH._add_floor_corner_brackets(b,m.safety_yellow,island.get_center(),island.size+Vector2(.42,.42),.034)
	b.box(m.charcoal,Vector3(.45,.14,18.66),Vector3(3.72,.28,1.68))
	for j in 2:
		var x := -.43+1.76*j
		b.box(m.sage_green,Vector3(x,.79,18.66),Vector3(1.68,1.06,1.42))
		b.box(m.slate_mid,Vector3(x,1.35,18.66),Vector3(1.72,.09,1.49))
		b.cylinder(m.charcoal,Vector3(x,1.4,18.66),.61,.055)
		b.cylinder(m.steel_mid,Vector3(x,1.455,18.66),.48,.034)
		for k in range(-4,5):
			b.box(m.steel_dark,Vector3(x+k*.10,1.51,18.66),Vector3(.052,.05,1.04-abs(k)*.075))
			b.box(m.charcoal,Vector3(x+k*.115,.87,19.38),Vector3(.07,.64,.024))
		b.box(m.hazard,Vector3(x,.37,19.39),Vector3(1.51,.13,.025))
	# Breakers, trunking and an insulating mat on the safe side of the console.
	for z in [15.05,16.25]:
		b.box(m.charcoal,Vector3(6.9,1.08,z),Vector3(.46,2.14,1.1))
		b.box(m.sage_green,Vector3(6.64,1.16,z),Vector3(.08,1.76,.98))
		b.box(m.enamel,Vector3(6.59,1.59,z),Vector3(.03,.24,.54))
		for k in 6:
			b.box(m.steel_dark,Vector3(6.58,.43+.071*k,z),Vector3(.036,.035,.68))
	_fixture(h,"SwitchGear",Rect2(6.55,14.47,.58,2.34))
	b.box(m.charcoal,Vector3(5.15,.025,20.08),Vector3(2.92,.034,1.30))
	for k in 21:
		b.box(m.trench_steel,Vector3(3.8+.134*k,.05,20.08),Vector3(.04,.017,1.25))
	for x in [3.65,6.61]:
		b.box(m.hazard,Vector3(x,.045,20.05),Vector3(.16,.027,1.32))
	var work := Rect2(-5.14,14.33,3.11,1.02)
	_fixture(h,"WatchDesk",work)
	HUB._build_industrial_desk(kit,self,"DutyDesk",work,m.desk_top_dark,m.sage_green,m)
	HUB._build_crt_monitor(kit,self,Vector3(-4.54,.81,14.72),0,8.,m)
	HUB._build_crt_monitor(kit,self,Vector3(-3.52,.81,14.72),1,-8.,m)
	HUB._build_gooseneck_lamp(h,self,Vector3(-2.37,.81,14.8),m)
	for i in 5:
		b.box(m.paper,Vector3(-2.68,.814+.016*i,14.97),Vector3(.42,.014,.29))
	# The heavy lift drums and pipes are visible through the shaft while the span is down.
	for i in 3:
		var x := 8.43+i*2.17
		kit.pipe(bridge,Vector3(x,-2.25,9.54),Vector3(x,-2.25,13.99),.39,m.pipe_rusted)
		for z in [10.18,12.89]:
			kit.pipe(bridge,Vector3(x,-2.25,z),Vector3(x,-2.25,z+.21),.46,m.rail_metal)
	# Jambs, lane edge, cable runs and louvres give the room a continuous service side.
	# Keep the small flush bezels out of the room-wide shadow caster.
	var covers := WH.MeshBuilder.new()
	for i in 25:
		var x := -11.9+i*1.4
		if x<2.2 or x>14.:
			b.box(m.steel_dark,Vector3(x-position.x,.015,10.05-position.z),Vector3(1.38,.023,.25))
			b.box(m.safety_yellow,Vector3(x-position.x,.031,10.15-position.z),Vector3(.92,.012,.065))
			b.box(m.safety_yellow,Vector3(x-position.x,.024,13.55-position.z),Vector3(1.21,.024,.068))
	for j in 3:
		var line := [m.cable_black,m.rack_orange,m.charcoal][j] as Material
		var x := 6.53+.18*j
		HUB._cable_chain(h,self,[Vector3(6.31,.74,21.34),Vector3(x,.16,21.92),Vector3(x,.11,20.5),Vector3(x,.11,14.65),Vector3(x,.115,12.03+.15*j),Vector3(14.44,.115,12.03+.15*j)],.066,line)
	for i in 9:
		var z := 20.64-i*.85
		b.box(m.steel_mid,Vector3(6.72,.15,z),Vector3(.63,.095,.12))
		conduit.append(WH.indicator(self,"Pilot",Vector3(.24,.085,.155),Vector3(6.32,.13,z),m.steel_dark,Vector3.UP,covers))
	# A recessed feeder follows both corners of the service corridor. No cabinet or
	# barricade shares an edge with the 1-2 landing.
	var path := [Vector2(position.x+6.71,position.z+12.18),Vector2(-19.5,19.68),Vector2(-19.5,12.18),Vector2(7.1,12.18)]
	for segment in path.size()-1:
		var start: Vector2 = path[segment]
		var span: Vector2 = path[segment+1]-start
		var count := ceili(span.length()/1.28)
		var axis := span.normalized().abs()
		for i in count:
			var p: Vector2 = start+span*((i+.5)/count)-Vector2(position.x,position.z)
			var mid := Vector3(p.x,.023,p.y)
			var along := Vector3(axis.x,0.,axis.y)
			var across := Vector3(axis.y,0.,axis.x)
			b.box(m.trench_steel,mid,along*(span.length()/count-.015)+across*.59+Vector3.UP*.043)
			b.box(m.brushed_iron_prop,mid+Vector3.UP*.021-along*.49,along*.075+across*.55+Vector3.UP*.04)
			if p.x<25.:
				for side: float in [-1.,1.]:
					b.box(m.safety_yellow,mid+across*side*.39,along*1.01+across*.075+Vector3.UP*.012)
			conduit.append(WH.indicator(self,"Feeder",along*.46+across*.12+Vector3.UP*.04,mid+Vector3.UP*.042,m.steel_dark,Vector3.UP,covers))
	for i in 4:
		var at := Vector3(-21.84,.91,12.39+i*1.44)-position
		b.box(m.steel_dark,at,Vector3(.21,1.78,1.21))
		b.box(m.hazard,at+Vector3(.114,.61,0),Vector3(.05,.19,1.12))
		b.box(m.amber_led,at+Vector3(.115,.28,0),Vector3(.06,.09,.88))
	for y in [1.98,2.25]:
		kit.pipe(self,Vector3(-21.9,y,11.5)-position,Vector3(-21.9,y,17.52)-position,.108,m.pipe_rusted)
	h._fixture_body("CableTray",Rect2(-22.2,11.69,.5,5.72))
	bridge.light(Vector3(-17.82,3.55,13.27),Color("ffe0a2"),3.3,7.1).shadow_enabled = false
	bridge.light(Vector3(-19.94,3.64,19.57),Color("a6def2"),3.1,7.4).shadow_enabled = false
	for x in [7.52,9.68,11.85,13.73,15.82,17.92,20.02]:
		conduit.append(WH.indicator(self,"RailPilot",Vector3(.49,.13,.085),Vector3(x-position.x,.38,9.64-position.z),m.steel_dark,Vector3.BACK,covers))
	var bezels := HUB._commit_mb(h,self,"ConduitBezels",covers,Vector3.ZERO,false)
	bezels.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 4:
		var x := -7.23+i*1.37
		b.box(m.charcoal,Vector3(x,.66,22.98),Vector3(1.34,1.32,.82))
		b.box(m.slate_light,Vector3(x,1.33,22.98),Vector3(1.31,.05,.79))
		for k in 7: b.box(m.steel_dark,Vector3(x,1.37,22.7+k*.076),Vector3(.89,.026,.043))
	_fixture(h,"Auxiliaries",Rect2(-7.96,22.54,5.56,.92))
	# Broad sheathed switchboard. Charge bars are visible even during the blackout.
	b.box(m.sage_green,Vector3(5.25,.42,21.33),Vector3(3.14,.84,1.02))
	for x in [3.83,6.67]:
		b.box(m.rack_orange,Vector3(x,1.,21.32),Vector3(.18,.58,1.05))
	b.box(m.charcoal,Vector3(5.25,1.39,21.62),Vector3(2.82,.38,.35))
	for i in 3:
		reserve.append(WH.indicator(self,"Charge",Vector3(.47,.078,.156),Vector3(4.56+i*.69,1.615,21.61),m.green_led,Vector3.UP,b))
	status = WH.indicator(self,"Reset",Vector3(.52,.15,.265),Vector3(5.25,1.331,20.986),m.beacon_red,Vector3.UP,b)
	for index in 2:
		var z := 10.31+index*3.03
		for x in [7.1,14.22]:
			b.box(m.hazard,Vector3(x-position.x,.043,z-position.z),Vector3(.26,.032,.85))
	for z in [14.38,22.56]:
		b.box(m.safety_yellow,Vector3(3.06,.02,z),Vector3(6.6,.025,.062))
	for x in [-4.,.64,5.55]:
		var at := Vector3(x,2.59,14.28) if x<0. else Vector3(x,2.08,9.71)
		b.box(m.slate_mid,at,Vector3(2.7,.24,.32))
		canopy.append(WH.indicator(self,"Tube",Vector3(1.56,.124,.088),at+Vector3(0.,-.032,.19),m.enamel,Vector3.BACK,b))
	# Two transformer banks define cover with a clear flanking lane. The east
	# aisle is aligned with the apron rather than running across the rear gate.
	for offset: Vector2 in [Vector2(9.82,16.8),Vector2(-.19,10.41)]:
		var c := Vector3(offset.x,0.,offset.y)
		_fixture(h,"Transformer",Rect2(offset-Vector2(1.87,.77),Vector2(3.74,1.54)))
		b.box(m.charcoal,c+Vector3.UP*.21,Vector3(3.74,.42,1.54))
		for unit in [-1.,1.]:
			var q := c+Vector3(unit*.91,0.,0.)
			b.box(m.sage_green,q+Vector3.UP*1.04,Vector3(1.72,1.36,1.38))
			b.box(m.slate_mid,q+Vector3.UP*1.75,Vector3(1.81,.16,1.49))
			b.box(m.hazard,q+Vector3(0.,1.52,.705),Vector3(1.56,.115,.036))
			for i in 9:
				b.box(m.steel_dark,q+Vector3((i-4)*.172,.94,.726),Vector3(.071,.8,.079))
				b.box(m.charcoal,q+Vector3((i-4)*.15,1.841,0),Vector3(.061,.031,.92))
			WH.fixed_indicator(b,q+Vector3(.59,1.5,.744),Vector3(.16,.107,.05),m.green_led,Vector3.BACK)
		WH._add_floor_corner_brackets(b,m.safety_yellow,offset,Vector2(4.3,2.08),.03)
	for i in 8:
		var q := Vector3(-6.55+i*2.76,0,9.73)
		b.box(m.trench_steel,q+Vector3.UP*1.56,Vector3(.22,3.12,.28))
		b.box(m.rack_orange,q+Vector3.UP*.67,Vector3(.263,1.09,.311))
		b.box(m.safety_yellow,q+Vector3.UP*1.26,Vector3(.265,.11,.33))
	for y in [2.26,2.63]:
		kit.pipe(self,Vector3(-8.05,y,9.94),Vector3(14.14,y,9.94),.132,m.pipe_rusted if y>2.5 else m.rail_metal)
	for x in [5.23,12.02]:
		b.box(m.safety_yellow,Vector3(x,1.38,9.78),Vector3(2.14,1.17,.14))
		h.fittings.stencil(self,"P1" if x<8. else "P2",Vector3(x,1.37,9.88),.77)
	# The southern cabinets form a continuous bank behind the main breaker.
	for i in 5:
		var q := Vector3(8.02+i*1.39,0.,23.72)
		b.box(m.slate_mid,q+Vector3.UP*.67,Vector3(1.31,1.34,1.13))
		b.box(m.charcoal,q+Vector3.UP*1.36,Vector3(1.34,.096,1.13))
		for j in 8:
			b.box(m.steel_mid,q+Vector3((j-3.5)*.133,1.424,0),Vector3(.071,.055,.83))
	_fixture(h,"PowerReturn",Rect2(7.35,23.13,6.95,1.15))
	HUB._commit_mb(h,self,"SwitchroomSteel",b,Vector3.ZERO,false)
	bridge.light(position+Vector3(9.7,4.25,13.72),Color("99d7ed"),3.15,8.3)
	bridge.light(position+Vector3(11.81,3.7,20.42),Color("ffb766"),2.13,7.5).shadow_enabled = false
	bridge.light(position+Vector3(3.87,3.86,11.69),Color("ffc889"),2.35,7.).shadow_enabled = false
	bridge.light(Vector3(-6.42,3.74,11.79),Color("a2d8f5"),2.32,8.2).shadow_enabled = false
	desk_light = bridge.light(position+Vector3(-3.32,3.2,15.45),Color("ffe5b5"),3.55,7.)
	rim = bridge.light(position+Vector3(.35,4.07,20.44),Color("97cde1"),3.6,8.)
	bridge.light(position+Vector3(-5.6,2.9,21.87),Color("e7a669"),1.62,5.).shadow_enabled = false
	bridge.light(position+Vector3(-5.,4.2,11.07),Color("bbd5ed"),2.6,8.).shadow_enabled = false

func set_door(amount: float) -> void:
	shutter.scale.y = maxf(.01,1.-amount)
	shutter.visible = amount<.995

func refresh(bridge) -> void:
	var phase: int = bridge.phase
	var live: bool = phase==bridge.Phase.OPEN or phase==bridge.Phase.LIFT
	var blocked: bool = phase==bridge.Phase.CUT or phase==bridge.Phase.FLANK
	var energy: float = 1. if phase==bridge.Phase.STANDBY else (float(bridge.reserve_left)/bridge.RESERVE_SECONDS if blocked else float(bridge.area.world.staff_story.reserve_power))
	var charged := ceili(energy*3.)
	if charged!=last_charge:
		for i in reserve.size(): reserve[i].material_override = m.green_led if i<charged else SIGNAL.lens(SIGNAL.DARK,0.)
		last_charge = charged
	var count := conduit.size() if phase==bridge.Phase.OPEN else (mini(conduit.size(),int(bridge.phase_age*23.)) if live else 0)
	if count!=last_lit:
		# The leading contact steps along the cable. Leave spaced markers behind it.
		for i in conduit.size():
			var lit := i<count and (i%2==0 or i==count-1)
			conduit[i].material_override = SIGNAL.lens(SIGNAL.READY,.53) if lit else SIGNAL.lens(SIGNAL.DARK,0.)
		last_lit = count
	if previous!=phase:
		previous = phase
		var ready: bool = phase==bridge.Phase.SWITCH
		status.material_override = m.beacon_green if live else (SIGNAL.lens(SIGNAL.WAIT) if ready else m.beacon_red)
		bridge.indicator.light_color = SIGNAL.READY if live else (SIGNAL.WAIT if ready else SIGNAL.STOP)
		for tube in canopy: tube.material_override = m.beacon_red if blocked else m.green_led
		desk_light.light_energy = 1.45 if blocked else 2.15
		rim.light_energy = 2.55 if blocked else 3.7
		side_light.light_color = SIGNAL.STOP if blocked else Color("8ac7d5")
	var cue := 1.-smoothstep(.0,.46,float(bridge.phase_age))
	bridge.indicator.light_energy = (.22 if live else .34)+cue*.24
	side_light.light_energy = .35+cue*.45 if phase==bridge.Phase.FLANK else .16
	if not live: bridge.crossing_light.light_energy = .61+.24*sin(bridge.age*7.)
	elif bridge.crossing<0.: bridge.crossing_light.light_energy = 4.
