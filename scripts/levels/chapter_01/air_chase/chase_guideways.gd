extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const HIGHRISES := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")

# Address within each district, rail deck height, and the time the train crosses mid-span.
const SERVICES := {3:Vector3(27.1,-22.95,8.0), 9:Vector3(24.8,-22.18,25.2)}
const BORE_DEPTH := 16.4
const BORE_HALF_WIDTH := 2.18
const BORE_HEIGHT := 3.97
const RAIL_GAUGE := .66
const RAIL_TOP := .37
const TERMINAL_STOP := 10.60
const TRAIN_CYCLE := 19.4

class Run:
	var train: Node3D
	var stops: Vector2
	var portals: Vector2
	var crossing_time: float
	var enclosed := false
	var speed_ratio := 0.0
	var exposure := 0.0

var _services: Array[Run] = []
var _car: ArrayMesh

static func reserve(west: HIGHRISES.Parcel, east: HIGHRISES.Parcel, index: int) -> void:
	var site: Vector3 = SERVICES[index]
	var z := -float(index)*ROUTE.SECTOR_LENGTH-site.x
	for lot: HIGHRISES.Parcel in [west,east]:
		var inner := minf(lot.edge,lot.edge+lot.bank*BORE_DEPTH)
		lot.rail_portal = AABB(Vector3(inner,site.y-.34,z-BORE_HALF_WIDTH),
			Vector3(BORE_DEPTH,BORE_HEIGHT+.34,BORE_HALF_WIDTH*2.0))
		lot.has_guideway = true

static func add_finishes(g: SET) -> void:
	var rail := (g.surfaces.chase_steel as ShaderMaterial).duplicate() as ShaderMaterial
	rail.set_shader_parameter(&"paint",Color("8b9190"))
	rail.set_shader_parameter(&"exposed",Color("71706a"))
	rail.set_shader_parameter(&"oxidation",.21)
	g.surfaces.guideway_rail_head = rail

func build(g: SET, west: HIGHRISES.Parcel, east: HIGHRISES.Parcel, index: int) -> void:
	var plan: Vector3 = SERVICES[index]
	var z := west.rail_portal.get_center().z
	var y := plan.y
	var street_width := east.edge-west.edge
	var center := Vector3((east.edge+west.edge)*.50,y,z)
	var rail_span := street_width+(BORE_DEPTH-.12)*2.0
	var bridge := SET.BUILDER.MeshBuilder.new()
	bridge.box(g.surfaces.signal_steel,center+Vector3.DOWN*.19,Vector3(rail_span,.38,3.79))
	for side: float in [-1.0,1.0]:
		var rail := center+Vector3(0,RAIL_TOP-.058,side*RAIL_GAUGE)
		bridge.box(g.surfaces.guideway_rail_head,rail,Vector3(rail_span,.116,.104))
		var edge := center+Vector3(0,-.42,side*1.78)
		bridge.box(g.surfaces.chase_steel,edge,Vector3(street_width+.27,.79,.27))
		var curb := center+Vector3(0,.25,side*1.86)
		bridge.box(g.surfaces.plant_sill,curb,Vector3(street_width+.06,.54,.23))
		var bays := ceili(street_width/4.3)
		for bay in bays:
			var a := lerpf(west.edge,east.edge,float(bay)/float(bays))
			var b := lerpf(west.edge,east.edge,float(bay+1)/float(bays))
			var knee := Vector3((a+b)*.50,y-1.32,z+side*1.37)
			g.rod("chase_steel",Vector3(a,y-.48,z+side*1.78),knee,.24)
			g.rod("chase_steel",knee,Vector3(b,y-.48,z+side*1.78),.24)
	var sleepers := floori(rail_span/.62)
	for sleeper in sleepers:
		var x := ((float(sleeper)+.50)/float(sleepers)-.50)*rail_span
		bridge.box(g.surfaces.plant_oxide,center+Vector3(x,.131,0),Vector3(.227,.159,1.78))
	var deck := MeshInstance3D.new()
	deck.name = "LowerMetroTrack"
	deck.mesh = bridge.bake()
	g.root.add_child(deck)
	for lot: HIGHRISES.Parcel in [west,east]:
		_portal(g,lot,Vector3(lot.edge,y,z))
	if _car==null:
		_car = _metro_car(g)
	var train := MeshInstance3D.new()
	train.name = "LowerMetroPassenger%d" % index
	train.mesh = _car
	train.rotation.y = PI*.50
	train.position = center
	train.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.root.add_child(train)
	var service := Run.new()
	service.train = train
	service.portals = Vector2(west.edge, east.edge)
	service.stops = service.portals + Vector2(-TERMINAL_STOP, TERMINAL_STOP)
	service.crossing_time = plan.z
	_services.append(service)

func add_enclosed_service(section: Node3D, index: int, height: float) -> void:
	var site: Vector3 = SERVICES[index]
	var address := index * ROUTE.SECTOR_LENGTH + site.x
	var center := ROUTE.axis(address)
	var emitter := Node3D.new()
	emitter.name = "EnclosedMetro%d" % index
	emitter.position = Vector3(center, height, -address)
	section.add_child(emitter)
	var service := Run.new()
	service.train = emitter
	service.stops = Vector2(center - 32.0, center + 32.0)
	service.crossing_time = site.z
	service.enclosed = true
	_services.append(service)

func rail_services() -> Array[Run]:
	return _services

func present(elapsed: float) -> void:
	for service in _services:
		# Both ends are fitted with cabs. The train reverses inside the two recessed terminals.
		var phase := (elapsed-service.crossing_time)*TAU/TRAIN_CYCLE
		var x := lerpf(service.stops.x, service.stops.y, .50+.50*sin(phase))
		service.train.position.x = x
		service.speed_ratio = absf(cos(phase))
		if not service.enclosed:
			var in_tunnel := maxf(service.portals.x - x, x - service.portals.y)
			service.exposure = 1.0 - smoothstep(0.0, 8.0, in_tunnel)

static func _portal(g: SET, lot: HIGHRISES.Parcel, mouth: Vector3) -> void:
	var bank := lot.bank
	for side: float in [-1.0,1.0]:
		var pier := mouth+Vector3(-bank*.22,BORE_HEIGHT*.50,side*(BORE_HALF_WIDTH+.17))
		g.box("plant_cast",pier,Vector3(.96,BORE_HEIGHT+.51,.42))
		g.box("signal_steel",pier+Vector3(-bank*.50,-.05,0),Vector3(.12,BORE_HEIGHT,.31))
		g.box("waymark",pier+Vector3(-bank*.57,-1.18,0),Vector3(.10,.24,.14))
	g.box("chase_steel",mouth+Vector3(-bank*.17,BORE_HEIGHT+.185,0),
		Vector3(1.02,.38,BORE_HALF_WIDTH*2.0+.86))
	g.box("plant_sill",mouth+Vector3(0,-.52,0),Vector3(1.35,.58,BORE_HALF_WIDTH*2.0+.91))
	for depth: float in [1.44,5.22,9.60,13.42]:
		var soffit := mouth+Vector3(bank*depth,BORE_HEIGHT-.08,0)
		g.box("signal_steel",soffit,Vector3(.45,.145,BORE_HALF_WIDTH*2.0-.10))
		g.box("warm_window",soffit+Vector3.DOWN*.073,Vector3(.21,.055,1.62))
	g.box("signal_steel",mouth+Vector3(bank*(BORE_DEPTH-.15),BORE_HEIGHT*.5,0),
		Vector3(.265,BORE_HEIGHT,BORE_HALF_WIDTH*2.0-.04))

static func _metro_car(g: SET) -> ArrayMesh:
	var mesh := SET.BUILDER.MeshBuilder.new()
	var panels := g.surfaces.tin_gray as Material
	var roof := g.surfaces.roof_zinc as Material
	var frame := g.surfaces.signal_steel as Material
	mesh.box(panels,Vector3(0,1.64,0),Vector3(2.79,1.93,9.96))
	mesh.box(roof,Vector3(0,2.65,0),Vector3(2.50,.36,9.89))
	mesh.box(roof,Vector3(-.21,2.94,-.63),Vector3(1.01,.21,3.63))
	mesh.box(frame,Vector3(0,.634,0),Vector3(2.55,.42,9.82))
	for end: float in [-1.0,1.0]:
		mesh.box(frame,Vector3(0,.592,end*2.89),Vector3(2.12,.47,1.18))
		mesh.box(panels,Vector3(0,1.57,end*5.059),Vector3(2.36,1.91,.254))
		mesh.box(frame,Vector3(0,1.99,end*5.186),Vector3(1.98,.70,.075))
		mesh.box(g.surfaces.cold_window,Vector3(0,2.013,end*5.231),Vector3(1.74,.43,.031))
		for side: float in [-1.0,1.0]:
			mesh.box(g.surfaces.service_lens,Vector3(side*.78,1.04,end*5.200),Vector3(.25,.131,.048))
			mesh.box(frame,Vector3(side*1.403,1.89,end*2.31),Vector3(.13,1.02,3.62))
			for pane: float in [.97,2.27,3.64]:
				var glow: Material = g.surfaces.warm_window if pane!=2.27 else g.surfaces.cold_window
				mesh.box(glow,Vector3(side*1.47,1.94,end*pane),Vector3(.025,.72,1.06))
			mesh.box(g.surfaces.plant_enamel,Vector3(side*1.412,1.12,end*2.40),Vector3(.059,.14,4.79))
	return mesh.bake()
