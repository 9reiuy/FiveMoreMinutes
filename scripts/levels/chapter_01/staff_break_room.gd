extends RefCounted
## Clinic, night shift booths, crane controls and emergency vehicle lane.
const HUB := preload("res://scripts/levels/chapter_01/logistics_hub_art.gd")
const WH := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const FX := preload("res://scripts/dream/scene_atmosphere_fx.gd")
const KENNEY := "res://art/Dream/office_lowpoly/kenney/"

static func _place(h, parent, label: String, at: Vector3, extent: Vector3, angle := Vector3.ZERO) -> Node3D:
	return h.fittings.fit(parent,KENNEY+label+".glb",at,extent,angle)

static func _bench(b, m: Dictionary, mid: Vector3, side: float) -> void:
	b.box(m.charcoal,mid+Vector3(0,.19,0),Vector3(.76,.37,2.74))
	b.box(m.walnut,mid+Vector3(0,.39,0),Vector3(.83,.11,2.78))
	for i in 3:
		var center := mid+Vector3(0,0,(i-1)*.89)
		b.box(m.worn_fabric,center+Vector3(0,.52,0),Vector3(.76,.16,.86))
		b.box(m.worn_fabric,center+Vector3(side*.334,.83,0),Vector3(.19,.55,.86))
	b.box(m.walnut,mid+Vector3(side*.365,1.13,0),Vector3(.18,.075,2.81))

static func _dining(h, parent: Node3D, b, m: Dictionary) -> void:
	# A late shift left two trays, one drink tipped and a kettle still hot.
	for z in [46.18,49.82]:
		var table := Vector3(14.44,0,z)
		b.box(m.cable_black,table+Vector3(0,.046,0),Vector3(3.68,.072,3.24))
		for s in [-1.,1.]:
			_bench(b,m,table+Vector3(1.36*s,0,0),s)
			b.cylinder(m.brushed_iron_prop,table+Vector3(0,.04,.77*s),.125,.81)
		b.box(m.slate_mid,table+Vector3(0,.833,0),Vector3(1.22,.11,2.81))
		b.box(m.walnut,table+Vector3(0,.906,0),Vector3(1.21,.075,2.78))
		for i in (2 if z<49. else 1):
			var tray := table+Vector3(.19 if i==0 else -.19,.966,-.55 if i==0 else .63)
			b.box(m.sage_green,tray,Vector3(.63,.04,.89))
			b.cylinder(m.enamel,tray+Vector3(0,.021,-.085),.242,.052)
			b.cylinder(m.timber,tray+Vector3(0,.077,-.085),.15,.026)
			b.cylinder(m.can_red,tray+Vector3(.162,.022,.304),.082,.226)
			b.cylinder(m.steel_bright,tray+Vector3(.162,.249,.304),.077,.012)
			for sign_x in [-.239,-.202]:
				b.box(m.walnut,tray+Vector3(sign_x,.054,.17),Vector3(.016,.016,.42))
		b.box(m.manual_teal,table+Vector3(-.1,1.,-1.19),Vector3(.41,.12,.25))
		b.box(m.paper,table+Vector3(-.1,1.097,-1.19),Vector3(.19,.12,.012))
	var board := Vector3(14.78,1.94,21.03)
	b.box(m.walnut,board,Vector3(3.35,1.75,.19))
	b.box(m.cork,board+Vector3(0,0,.1),Vector3(3.13,1.51,.034))
	for i in 7:
		var p := board+Vector3((i%4-1.5)*.72,.32 if i<4 else -.35,.138)
		b.box([m.paper,m.enamel,m.manual_teal,m.paper][i%4],p,Vector3(.49,.57,.017))
		b.box(m.can_red,p+Vector3(0,.24,.03),Vector3(.068,.068,.06))
		for j in 4:
			b.box(m.slate_light,p+Vector3(0,.115-.075*j,.017),Vector3(.31-.038*j,.024,.005))
	b.box(m.charcoal,board+Vector3(0,1.02,.23),Vector3(3.21,.19,.48))
	b.box(m.amber_led,board+Vector3(0,.945,.48),Vector3(2.85,.086,.07))
	HUB._build_wall_clock(h,parent,Vector3(17.34,2.22,21.07),m)
	var chair := _place(h,parent,"chair",Vector3(16.92,.35,47.14),Vector3(.76,1.15,.7),Vector3(0,21,90))
	HUB._paint_surface(chair,"wood",m.walnut_prop)
	h.m.pipe(parent,Vector3(16.63,.109,46.45),Vector3(16.94,.109,46.67),.109,m.can_red)
	h.m.quad(parent,"Spill",Vector2(1.53,.96),Vector3(16.52,.025,46.49),h.m.decal_oil_stain,Vector3(-90,27,0))
	# A lit, glass-fronted drinks cabinet on the route from the clinic.
	# Keep a visible strip of floor between the cabinet and the raised sofa backs.
	var machine := Vector3(28.93,0,47.32)
	h._fixture_body("DrinksCabinet",Rect2(machine.x-1.40,machine.z-.79,2.80,1.46))
	b.box(m.can_red,machine+Vector3(0,1.26,0),Vector3(2.42,2.52,1.34))
	b.box(m.charcoal,machine+Vector3(0,2.535,0),Vector3(2.36,.048,1.28))
	for i in 2:
		for j in 7:
			b.box(m.slate_mid,machine+Vector3(-.93+i*1.04+.136*j,2.572,0),Vector3(.063,.033,.86))
	for x in [-1.,1.]:
		b.box(m.steel_dark,machine+Vector3(1.21*x,1.26,0),Vector3(.06,2.26,1.22))
		b.box(m.amber_led,machine+Vector3(1.25*x,2.197,0),Vector3(.055,.19,.96))
		for i in 3:
			for j in 4:
				b.cylinder([m.enamel,m.can_red,m.sage_green,m.rack_orange][(i+j)%4],machine+Vector3(1.28*x,.81+i*.43,(j-1.5)*.265),.092,.24)
			b.box(m.steel_bright,machine+Vector3(1.275*x,.79+i*.43,0),Vector3(.22,.043,1.12))
		b.box(m.glass,machine+Vector3(1.388*x,1.5,0),Vector3(.016,1.47,1.17))
		b.box(m.cable_black,machine+Vector3(1.28*x,.36,0),Vector3(.17,.29,.9))
	b.box(m.enamel,machine+Vector3(0,1.74,-.69),Vector3(2.2,.86,.038))
	b.box(m.can_red,machine+Vector3(0,1.73,-.73),Vector3(1.82,.43,.042))
	b.box(m.amber_led,machine+Vector3(0,2.36,-.74),Vector3(2.22,.14,.093))
	var first_seat := 50.40
	h._fixture_body("BreakSofa",Rect2(27.91,first_seat-1.36,2.63,5.46))
	# Kenney calls the upholstery "carpet". Keep its coral tint local to these seats.
	var upholstery := m.worn_fabric_prop.duplicate() as ShaderMaterial
	upholstery.set_shader_parameter(&"finish_colour",Color("f8a39e"))
	for z in [first_seat,first_seat+2.74]:
		var seat := _place(h,parent,"loungeSofa",Vector3(28.61,.635,z),Vector3(2.58,1.27,1.4),Vector3(0,-90,0))
		HUB._paint_surface(seat,"carpet",upholstery)
		HUB._paint_surface(seat,"wood",m.walnut_prop)
		b.box(m.walnut,Vector3(30.,.77,z),Vector3(1.,1.54,2.7))
		b.box(m.sage_green,Vector3(30.,1.59,z),Vector3(1.08,.1,2.72))
	_place(h,parent,"pottedPlant",Vector3(30.01,2.07,53.27),Vector3(.82,.87,.82))
	var bin := Vector3(27.40,.49,53.85)
	h._fixture_body("BreakBin",Rect2(bin.x-.37,bin.z-.37,.74,.74))
	var can := _place(h,parent,"trashcan",bin,Vector3(.73,.98,.73))
	HUB._paint_surface(can,"metal",m.brushed_iron_prop)
	HUB._paint_surface(can,"metalDark",m.charcoal_prop)

static func _lockers(h, b, m: Dictionary, at: Vector3, count: int) -> void:
	h._fixture_body("ShiftLocker",Rect2(at.x-.365,at.z-.4,count*.73,.91))
	for i in count:
		var c := at+Vector3(i*.73,0,0)
		b.box(m.charcoal,c+Vector3(0,1.06,0),Vector3(.727,2.12,.72))
		b.box(m.sage_green if i%3 else m.slate_mid,c+Vector3(0,1.13,.392),Vector3(.687,1.93,.067))
		b.box(m.slate_light,c+Vector3(0,2.15,0),Vector3(.721,.055,.79))
		b.box(m.enamel,c+Vector3(0,1.68,.442),Vector3(.3,.145,.03))
		b.box(m.brushed_iron_prop,c+Vector3(-.236,1.07,.48),Vector3(.044,.24,.08))
		for y in [1.82,1.88,1.94,.37,.43,.49]:
			b.box(m.steel_dark,c+Vector3(0,y,.432),Vector3(.44,.029,.025))
		if i%4==1:
			b.cylinder(m.safety_yellow,c+Vector3(0,2.19,0),.28,.067)
			b.cylinder(m.safety_yellow,c+Vector3(0,2.26,0),.216,.175)

static func furnish(yard, h) -> void:
	var m := HUB.materials()
	var root := Node3D.new()
	root.name = "NightShift"
	yard.add_child(root)
	var b := WH.MeshBuilder.new()
	_dining(h,root,b,m)
	h._fixture_body("ClinicScreen",Rect2(26.2,31.35,2.92,.32))
	_lockers(h,b,m,Vector3(43.26,0,30.77),5)
	# Keep both sides of the clinic return gate clear on a loaded rescue.
	_lockers(h,b,m,Vector3(32.75,0,30.76),4)
	# Injection stand, paper divider and clean linen on the clinic side.
	for x in [26.35,28.98]:
		b.cylinder(m.steel_bright,Vector3(x,0,31.46),.043,2.15)
		b.cylinder(m.charcoal,Vector3(x,0,31.46),.24,.12)
	for i in 20:
		b.box(m.worn_fabric if i%2 else m.sage_green,Vector3(26.45+i*.125,1.22,31.5+.042*(i%2)),Vector3(.132,1.68,.079))
	b.box(m.enamel,Vector3(27.66,2.12,31.48),Vector3(2.72,.12,.14))
	b.box(m.enamel,Vector3(27.48,2.34,31.47),Vector3(1.04,.31,.095))
	for size in [Vector3(.71,.18,.1),Vector3(.18,.71,.1)]:
		b.box(m.beacon_red,Vector3(27.49,1.28,31.64),size)
	for i in 5:
		var p := Vector3(36.+i*.3,.056,36.42+i*.184)
		b.box(m.paper,p,Vector3(.237,.012,.328))
		b.box(m.manual_teal,p+Vector3(.016,.01,-.095),Vector3(.19,.01,.062))
	WH._add_floor_corner_brackets(b,m.safety_yellow,Vector2(40.95,41.95),Vector2(3.4,2.41),.041)
	HUB._commit_mb(h,root,"ShiftFurniture",b,Vector3.ZERO,false)
	yard.light(Vector3(14.65,2.85,49.31),Color("ffcd8d"),1.55,4.52).shadow_enabled = false
	WH.SIGNAL.local_spill(yard.light(Vector3(27.3,2.1,46.79),WH.SIGNAL.STOP,.51,2.45)).shadow_enabled = false
	yard.light(Vector3(15.1,2.87,22.43),Color("ffdc98"),2.32,4.9).shadow_enabled = false
	yard.light(Vector3(27.5,2.52,33.01),Color("86d7ed"),1.8,4.).shadow_enabled = false
	FX.add_lit_dust_volume(root,&"CafeDust",Vector3(17.,1.45,49.26),Vector3(15.,2.8,7.),45,Color(.94,.78,.56),814,.72,.18)
	FX.add_steam_plume(root,&"Cup",Vector3(14.81,1.12,45.92),Vector2(.16,.19),.61,5,Color(.83,.88,.94,.13),.22,.18,.18,142)

# Two roller beds receive the cargo. The narrow middle strip stays open when
# the load is parked. Only the trolley, lifting drum and hook ride the beam.
static func _roller_beds(yard,h,m: Dictionary) -> void:
	var b := WH.MeshBuilder.new()
	var z: float = yard.CARGO.get_center().y
	for side: float in [-1.,1.]:
		var x: float = yard.HOOK_X+side*5.825
		var edge: float = yard.HOOK_X+side*8.45
		h._fixture_body("RollerBed",Rect2(x-3.175,z-1.275,6.35,2.55))
		b.box(m.trench_steel,Vector3(x,.35,z),Vector3(6.35,.7,2.55))
		for j in 18:
			var axis := x+(j-8.5)*.342
			b.box(m.brushed_iron_prop,Vector3(axis,.747,z),Vector3(.265,.12,2.29))
			b.box(m.steel_bright,Vector3(axis,.817,z),Vector3(.089,.031,2.28))
			if j%3==1:
				b.box(m.steel_dark,Vector3(axis,.856,z),Vector3(.24,.06,2.21))
		for s: float in [-1.,1.]:
			b.box(m.rack_orange,Vector3(x,.71,z+s*1.19),Vector3(6.31,.28,.16))
			b.box(m.hazard,Vector3(x,.864,z+s*1.19),Vector3(6.25,.034,.19))
			for i in 5:
				b.box(m.steel_mid,Vector3(x-2.61+i*1.3,.329,z+s*1.275),Vector3(.2,.64,.084))
				b.cylinder(m.steel_bright,Vector3(x-2.61+i*1.3,.89,z+s*1.19),.058,.049)
			b.box(m.steel_mid,Vector3(edge,.89,z+s*.84),Vector3(.32,.41,.48))
			b.box(m.amber_led,Vector3(edge,1.11,z+s*.84),Vector3(.235,.062,.36))
		b.box(m.hazard,Vector3(edge,1.46,z),Vector3(.38,.83,.42))
		b.bar(m.rack_orange,Vector3(edge,2.09,z),Vector3(edge-1.27*side,3.37,z),.152)
		for y in [1.09,1.92,3.13]:
			b.box(m.steel_dark,Vector3(edge,y,z),Vector3(.46,.14,.52))
	# Thin triangulated bracing leaves the player visible under the beam.
	for s: float in [-1.,1.]:
		b.box(m.rail_metal,Vector3(yard.HOOK_X,3.58,z+.195*s),Vector3(17.32,.085,.117))
	for i in 24:
		var a: float = yard.HOOK_X-8.4+i*.7
		b.bar(m.brushed_iron_prop,Vector3(a,3.61,z-.182),Vector3(a+.7,3.61,z+.182),.072)
		if i%3==0:
			b.box(m.safety_yellow,Vector3(a,3.68,z),Vector3(.186,.042,.55))
	HUB._commit_mb(h,yard,"GantryRails",b,Vector3.ZERO,false)
	var drum := WH.MeshBuilder.new()
	for s: float in [-1.,1.]:
		drum.box(m.rack_orange,Vector3(s*.73,.28,0),Vector3(.21,.54,.93))
		drum.box(m.charcoal,Vector3(s*.65,.59,0),Vector3(.48,.106,.91))
		drum.box(m.amber_led,Vector3(s*.65,.657,-.3),Vector3(.31,.057,.163))
		for dz in [-.34,.34]:
			drum.cylinder(m.steel_bright,Vector3(s*.78,.646,dz),.047,.044)
	for i in 9:
		var px := (i-4)*.094
		h.m.pipe(yard.hoist,Vector3(px-.043,.409,-.435),Vector3(px+.043,.409,-.435),.181 if i%2 else .199,m.cable_black if i%2 else m.steel_mid)
	drum.box(m.hazard,Vector3(0,.094,.338),Vector3(1.26,.23,.047))
	HUB._commit_mb(h,yard.hoist,"WindingDrum",drum,Vector3.ZERO,false)

static func _controls(yard,h,m: Dictionary) -> void:
	var b := WH.MeshBuilder.new()
	var c := Vector3(yard.DESK.x,0.,yard.DESK.y)
	var post := Vector3(yard.HOOK_X+8.45,.09,yard.CARGO.get_center().y)
	b.box(m.steel_dark,c+Vector3(0,.08,0),Vector3(1.36,.16,.82))
	b.box(m.rack_orange,c+Vector3(0,.59,0),Vector3(1.16,.99,.68))
	b.box(m.hazard,c+Vector3(0,.83,0),Vector3(1.18,.23,.71))
	b.box(m.charcoal,c+Vector3(0,1.08,0),Vector3(1.35,.14,.84))
	for i in 6:
		b.box(m.steel_dark,c+Vector3(-.38+i*.15,.46,-.35),Vector3(.076,.23,.035))
	for side: float in [-1.,1.]:
		var k := c+Vector3(side*.41,1.157,-.05)
		b.cylinder(m.steel_mid,k,.174,.046)
		yard.buttons.append(WH.indicator(yard,"ControlKey",Vector3(.235,.085,.21),k+Vector3.UP*.061,WH.SIGNAL.lens(WH.SIGNAL.WAIT,.57),Vector3.UP,b))
		for t: float in [-1.,1.]:
			b.bar(m.enamel,k+Vector3(side*.207,.012,0),k+Vector3(side*.125,.012,t*.105),.035)
	b.cylinder(m.charcoal,c+Vector3(0,1.11,0),.17,.14)
	yard.add_child(yard.lever)
	yard.lever.position = c+Vector3(0,1.18,0)
	h.m.box(yard.lever,"Stick",Vector3(.076,.42,.079),Vector3(0,.21,0),m.steel_bright)
	h.m.box(yard.lever,"Grip",Vector3(.211,.19,.2),Vector3(0,.45,0),m.can_red)
	for i in 2:
		var wire: Material = m.cable_black if i==0 else m.safety_yellow
		HUB._cable_chain(h,yard,[c+Vector3(.46,.61,-.23),c+Vector3(.81,.09,-.36),
			Vector3(25.63,.08,43.92+i*.104),Vector3(post.x+i*.13,.08,43.92+i*.104),
			post+Vector3(i*.13,0,.22),post+Vector3(i*.13,3.15,.22)],.045,wire)
	WH._add_floor_corner_brackets(b,m.safety_yellow,yard.DESK,Vector2(1.99,1.24),.043)
	WH._add_floor_corner_brackets(b,m.safety_yellow,yard.FORK,Vector2(2.76,4.15),.046)
	# Stop lines at both bends and two separate lanes through the loading cross-aisle.
	for side: float in [-1.,1.]:
		for i in 10:
			b.box(m.safety_yellow,Vector3(yard.FORK.x+side*1.83,.032,27.15+i*1.4),Vector3(.117,.019,.82))
		for i in 14:
			var x := 25.4+i*1.69
			b.box(m.safety_yellow,Vector3(x,.034,61.27+side*5.21),Vector3(.99,.022,.105))
			if side>0.: b.box(m.enamel,Vector3(x,.034,61.27),Vector3(.66,.023,.078))
		for i in 6:
			var p := Vector3(40.45+side*2.09,.038,40.3+i*1.45)
			b.box(m.safety_yellow,p,Vector3(.123,.022,.92))
			if i%2==0:
				b.box(m.trench_steel,p+Vector3(0,0,.71),Vector3(.29,.04,.43))
				b.box(m.amber_led,p+Vector3(0,.025,.71),Vector3(.14,.026,.32))
	for i in 3:
		var p := Vector3(12.4+i*.147,0,23.41)
		b.cylinder(m.pipe_rusted if i==1 else m.rail_metal,p,.105,3.16)
		for y in [.35,1.7,2.7]:
			b.cylinder(m.steel_dark,p+Vector3.UP*y,.128,.146)
	for i in 4:
		var p := Vector3(24.24,0.,25.84+i*3.92)
		b.box(m.steel_mid,p+Vector3.UP*1.52,Vector3(.41,3.04,.38))
		b.box(m.hazard,p+Vector3.UP*.7,Vector3(.43,.43,.42))
		b.box(m.amber_led,p+Vector3(-.21,1.49,0),Vector3(.085,.77,.29))
	# Charging cabinet, bumper and coil at the head of the parking space.
	var head := Vector3(yard.FORK.x,0.,21.3)
	b.box(m.sage_green,head+Vector3.UP*.88,Vector3(2.28,1.76,.9))
	b.box(m.charcoal,head+Vector3.UP*1.82,Vector3(2.42,.14,.96))
	for i in 3:
		WH.fixed_indicator(b,head+Vector3(-.68+i*.68,1.39,.48),Vector3(.39,.15,.07),m.green_led,Vector3.BACK)
	for i in 10:
		b.box(m.brushed_iron_prop,head+Vector3(-.91+.2*i,.65,.49),Vector3(.09,.76,.07))
	HUB._commit_mb(h,yard,"ForkliftDock",b,Vector3.ZERO,false)
	h.m.quad(yard,"Oil",Vector2(2.18,1.14),Vector3(20.71,.026,24.32),h.m.decal_oil_stain,Vector3(-90,22,0))
	FX.add_steam_plume(yard,&"PipeSteam",Vector3(12.85,1.35,23.41),Vector2(.53,.46),1.6,9,Color(.78,.86,.91,.2),.31,.44,.18,800)

static func rig(yard,h) -> void:
	var m := HUB.materials()
	_roller_beds(yard,h,m)
	_controls(yard,h,m)
