extends "res://scripts/levels/chapter_01/exterior_air_traffic.gd"
## Port traffic shares the city's metre-scale bodies, steering and lamp sockets.
## Each passage starts and finishes beyond the sides of the shore camera.

const HARBOR_FINISH := preload("res://art/story/chapter1/red_sea/air_traffic.tres")

func _ready() -> void:
	routes = []
	# The lower approaches climb across the estuary to the quays. Cars leaving
	# town descend on the opposite side of the fairway, closer to the water.
	_lane(Vector3(-177,26,-116), Vector3(-86,33.33,-122), Vector3(18,54.67,-165), Vector3(309,98,-247),
		33.6, [CAB,SALOON,PANEL_VAN,CAB], [.10,.31,.58,.88])
	_lane(Vector3(320,76,-226), Vector3(42,54,-170), Vector3(-57,37,-143), Vector3(-222,29,-136),
		37.5, [PANEL_VAN,SALOON,CAB], [.15,.52,.80])
	# A higher tier serves the seaward faces of the city. A few longer buses
	# make its scale readable beside the compact cabs on the lower approaches.
	_lane(Vector3(-315,71,-276), Vector3(-87,76,-296.67), Vector3(67,82,-315.33), Vector3(490,99,-329),
		51.4, [PANEL_VAN,CITY_BUS,CAB,SALOON], [.08,.34,.55,.81])
	_lane(Vector3(522,110,-358), Vector3(108,108,-310), Vector3(-64,99,-274), Vector3(-370,84,-234),
		49.8, [SALOON,CAB,PANEL_VAN,CITY_BUS], [.16,.37,.63,.92])
	# These two cross-city routes change depth and pass behind the harbor
	# towers, connecting the outer view to traffic deeper in the city.
	_lane(Vector3(-890,102,-736), Vector3(-257,114,-669), Vector3(32,126,-577), Vector3(683,115,-428),
		83.7, [CITY_BUS,PANEL_VAN,SALOON,CITY_BUS,CAB], [.02,.19,.48,.64,.87])
	_lane(Vector3(830,157,-661), Vector3(257,155,-595), Vector3(-69,137,-536), Vector3(-640,101,-571),
		77.1, [PANEL_VAN,CITY_BUS,CAB,SALOON], [.13,.34,.59,.86])

	loop_routes = true
	trail_seconds = .24
	var lights := TAIL_LIGHT.duplicate() as ShaderMaterial
	lights.set_shader_parameter(&"ribbon_energy", .51)
	lights.set_shader_parameter(&"ribbon_width", .78)
	ribbon_finish = lights
	fleet_finish = HARBOR_FINISH
	super()
	for ship in vehicles:
		ship.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _lane(start:Vector3, first_bend:Vector3, second_bend:Vector3, end:Vector3,
		duration:float, bodies:Array, phases:Array) -> void:
	for i in bodies.size():
		var paint := fmod(.23 + routes.size()*.357,1.)
		routes.append([bodies[i],start,first_bend,second_bend,end,duration,float(phases[i])*duration,paint])
