extends "res://scripts/levels/chapter_01/exterior_air_traffic.gd"
## Fixed cross streets. The north lane emerges from the annex, the south lane passes below the dining deck.

const SEDAN := preload("res://resources/preview/rooftop_diner/traffic/hover_sedan.res")
const TAXI := preload("res://resources/preview/rooftop_diner/traffic/flying_taxi.res")
const VAN := preload("res://resources/preview/rooftop_diner/traffic/hover_van.res")
const CITY_CAR := preload("res://resources/preview/rooftop_diner/traffic/hover_citycar.res")
const SUV := preload("res://resources/preview/rooftop_diner/traffic/hover_suv.res")
const FASTBACK := preload("res://resources/preview/rooftop_diner/traffic/hover_fastback.res")
const PICKUP := preload("res://resources/preview/rooftop_diner/traffic/hover_pickup.res")
const DISPATCH := {SEDAN:[SEDAN,CITY_CAR], TAXI:[TAXI,FASTBACK,PICKUP], VAN:[VAN,SUV]}
const STREET_LANES := [
	[SEDAN, Vector3(4.64,-4.85,-12.28), Vector3(13,-4.85,-12.28), Vector3(32,-4.85,-12.28), Vector3(46,-4.85,-12.28), 12.9,2.08],
	[TAXI, Vector3(44,-2.42,7.89), Vector3(24,-2.42,7.89), Vector3(-5,-2.42,7.89), Vector3(-40,-2.42,7.89), 18.4,9.05],
	[VAN, Vector3(4.64,-4.85,-12.28), Vector3(13,-4.85,-12.28), Vector3(32,-4.85,-12.28), Vector3(46,-4.85,-12.28), 12.9,8.65],
]
var elapsed := 0.0

func _ready() -> void:
	routes = STREET_LANES
	loop_routes = true
	fleet_finish = null
	var near_trail := TAIL_LIGHT.duplicate() as ShaderMaterial
	near_trail.set_shader_parameter(&"ribbon_width",.44)
	near_trail.set_shader_parameter(&"ribbon_energy",.51)
	ribbon_finish = near_trail
	trail_seconds = .36
	lamp_sockets = {}
	for pool: Array in DISPATCH.values():
		for model: ArrayMesh in pool:
			lamp_sockets[model] = model.get_meta(&"rear_lamp")
	super()

func _body_for_pass(route: Array, trip: int) -> Mesh:
	var pool: Array = DISPATCH[route[0]]
	return pool[posmod(trip,pool.size())]

func _process(delta: float) -> void:
	if is_visible_in_tree():
		elapsed += delta
		set_time(elapsed)
