extends "res://scripts/levels/chapter_01/exterior_air_traffic.gd"

const CityFleet := preload("res://scripts/preview/rooftop_diner/diner_air_traffic.gd")
const Corridor := preload("res://scripts/preview/prologue_08_taxi/taxi_corridor_art.gd")
const EASTBOUND := [[CityFleet.CITY_CAR,21.65],[CityFleet.SUV,14.70],[CityFleet.SEDAN,7.92],[CityFleet.VAN,2.3]]
const WESTBOUND := [[CityFleet.FASTBACK,4.79],[CityFleet.PICKUP,10.74],[CityFleet.VAN,17.32],[CityFleet.SUV,22.85]]

var time := 0.0

func _ready() -> void:
	routes = []
	var east := Corridor.LOOP_EAST
	var west := Corridor.LOOP_WEST
	_add_lane(EASTBOUND,Vector3(west,-4.88,-2.95),Vector3(east,-4.88,-2.95),28.0)
	_add_lane(WESTBOUND,Vector3(east,-6.16,2.57),Vector3(west,-6.16,2.57),26.2)
	fleet_finish = null
	loop_routes = true
	trail_across_loop = true
	trail_seconds = .31
	lamp_sockets = {}
	for route: Array in routes:
		var body: ArrayMesh = route[0]
		lamp_sockets[body] = body.get_meta(&"rear_lamp")
	super()

func _add_lane(fleet: Array, start: Vector3, end: Vector3, duration: float) -> void:
	var bow := Vector3.BACK*.28
	for vehicle: Array in fleet:
		routes.append([vehicle[0],start,start.lerp(end,1.0/3.0)+bow,
			start.lerp(end,2.0/3.0)-bow,end,duration,vehicle[1]])

func _process(delta: float) -> void:
	time += delta
	set_time(time)

func set_time(seconds: float) -> void:
	super(seconds)
	var camera := get_viewport().get_camera_3d()
	if camera:
		var view_x := camera.global_position.x
		var half_lap := Corridor.LOOP_LENGTH*.5
		for craft in vehicles:
			craft.position.x = view_x+wrapf(craft.position.x-view_x,-half_lap,half_lap)
