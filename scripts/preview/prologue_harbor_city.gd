extends Node3D
## Hosts the 1-8 street geometry in its native coordinates.

const City := preload("res://scripts/levels/chapter_01/air_chase/chase_city.gd")
const Route := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const Highrises := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const Fleet := preload("res://scripts/levels/chapter_01/air_chase/chase_fleet.gd")
const UpperTraffic := preload("res://scripts/levels/chapter_01/air_chase/chase_upper_traffic.gd")
const Lighting := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const RooftopPatrons := preload("res://shaders/preview/rooftop_patrons.gdshader")
const DINER_SITE := Vector3i(0,-1,1)
const DINER_DISTRICTS := [12,13,0,1,2,3]

var night: Environment
var day: Environment
var daytime := false
var _city := City.new()
var _fleet := Fleet.new()
var _upper := UpperTraffic.new()
var _night_lights: Array[Light3D] = []
var _sun: DirectionalLight3D
var _emissive: Dictionary[StandardMaterial3D, float] = {}

static func diner_placement() -> Transform3D:
	var lot := Highrises.parcels(DINER_SITE.x,float(DINER_SITE.y))[DINER_SITE.z]
	var deck := float(Highrises.BASE_COURSES[lot.type])+.225
	return Transform3D(Basis(Vector3.UP,PI*.5),Vector3(lot.edge-4.25,deck,-lot.along()-5.04))

func build(diner := false, boarding_frontages: Dictionary[Vector3i,Vector2] = {}) -> Environment:
	night = _city.build(self,PackedInt32Array(DINER_DISTRICTS) if diner else PackedInt32Array(),
		DINER_SITE if diner else Vector3i(-1,0,-1),boarding_frontages)
	var traffic := Node3D.new()
	traffic.name = "HarborAirTraffic"
	add_child(traffic)
	_fleet.build_civilian_streams(traffic)
	_upper.build(traffic)
	if diner:
		_city._market.patrons.set_shader(RooftopPatrons)
	else:
		_city.add_airway_rain()
		_prepare_daylight()
	return night

func present(distance: float, elapsed: float, origin := 0.0) -> void:
	_city.place_sections(distance,origin)
	_city.present_street_activity(elapsed,distance)
	_fleet.present_civilian_streams(distance,elapsed,origin)
	_upper.present(distance,elapsed,origin)
	if daytime:
		for koi in _city._swimming_koi:
			koi.hide()

func _prepare_daylight() -> void:
	day = Lighting.environment(true)
	day.background_color = Color("9aaeb9")
	day.fog_depth_begin = 104.0
	day.fog_depth_end = 409.0
	day.volumetric_fog_length = 112.0
	day.ssao_intensity = 1.52
	for node in find_children("*","Light3D",true,false):
		if node.visible:
			_night_lights.append(node as Light3D)
	for material: Material in _city._palette.values():
		var surface := material as StandardMaterial3D
		if surface and surface.emission_enabled:
			_emissive[surface] = surface.emission_energy_multiplier
	_sun = DirectionalLight3D.new()
	_sun.name = "HarborDaylight"
	_sun.rotation_degrees = Vector3(-56,-39,-4)
	_sun.light_color = Color("fff0dc")
	_sun.light_energy = 1.28
	_sun.light_volumetric_fog_energy = .37
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 86.0
	_sun.hide()
	add_child(_sun)

func switch_time() -> Environment:
	daytime = not daytime
	_sun.visible = daytime
	for light in _night_lights:
		light.visible = not daytime
	for material in _emissive:
		material.emission_energy_multiplier = _emissive[material]*(.16 if daytime else 1.0)
	_city._atmosphere.visible = not daytime
	return day if daytime else night
