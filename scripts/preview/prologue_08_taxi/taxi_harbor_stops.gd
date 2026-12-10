extends RefCounted

const CityArt := preload("res://scripts/preview/prologue_08_taxi/taxi_corridor_art.gd")
const Set := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const Station := preload("res://scripts/preview/prologue_08_taxi/taxi_station.gd")
const Route := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const Highrises := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const Frontages := preload("res://scripts/levels/chapter_01/air_chase/chase_frontages.gd")
const DECK_Y := .18
const FLIGHT_FLOOR := Highrises.UPPER_ARCADE.x-DECK_Y
const HOVER_Y := 1.15
const RAIL_SETBACK := .48
const CURB_OUTSET := 6.85

# Native address, bank and parcel.
const BERTHS := [
	Vector3(22.0,1.0,0.0),
	Vector3(273.0,-1.0,1.0),
	Vector3(586.0,1.0,0.0),
	Vector3(849.0,-1.0,1.0),
]
const TITLES := ["星轨餐吧","夜市露台","旧港公寓","西岸换乘台"]

class Berth:
	var district_anchor: Node3D
	var station: Station
	var wall_z: float
	var curb_z: float
	var side: float

	func route_x(near_x: float) -> float:
		return -Route.nearest_copy(-station.position.x,-near_x)

static func boarding_frontages() -> Dictionary[Vector3i,Vector2]:
	var openings: Dictionary[Vector3i,Vector2] = {}
	for site: Vector3 in BERTHS:
		var sector := floori(site.x/Route.SECTOR_LENGTH)
		var lot := Highrises.parcels(sector,site.y)[int(site.z)]
		var center := -lot.bank*(site.x-lot.along())
		var side := Station.HALF_WIDTH+.11
		openings[Vector3i(sector,int(site.y),int(site.z))] = Vector2(center-side,center+side)
	return openings

static func build(host: Node3D) -> Array[Berth]:
	var finishes := CityArt.station_finishes()
	var result: Array[Berth] = []
	for index in BERTHS.size():
		result.append(_build_berth(host,index,finishes))
	return result

static func build_terminal(host: Node3D) -> Berth:
	return _build_berth(host,BERTHS.size()-1,CityArt.station_finishes())

static func _build_berth(host: Node3D, index: int, finishes: Dictionary) -> Berth:
	var layout: Vector3 = BERTHS[index]
	var sector := floori(layout.x/Route.SECTOR_LENGTH)
	var lot := Highrises.parcels(sector,layout.y)[int(layout.z)]
	var berth := Berth.new()
	berth.wall_z = -lot.edge
	berth.side = -lot.bank
	var front := berth.wall_z-berth.side*Station.DOOR_DEPTH
	berth.curb_z = berth.wall_z-berth.side*CURB_OUTSET
	var at := Vector3(-layout.x,DECK_Y,front)
	berth.district_anchor = Node3D.new()
	berth.district_anchor.name = "Landing%d" % (index+1)
	host.add_child(berth.district_anchor)
	berth.station = Station.new()
	berth.station.name = "GalleryStation%d" % (index+1)
	berth.station.position = at
	berth.station.rotation.y = PI if berth.side<0.0 else 0.0
	berth.district_anchor.add_child(berth.station)
	berth.station.build(finishes,index,TITLES[index],true)
	var landing := Set.new(berth.district_anchor,finishes)
	_landing(landing,at,berth,Frontages.upper_edge(lot,sector)-.07)
	landing.flush()
	return berth

static func _landing(g: Set, at: Vector3, berth: Berth, rail_line: float) -> void:
	var side := berth.side
	var half := Frontages.BOARDING_HALF_WIDTH
	var rear := berth.wall_z-side*.34
	var span := absf(rear-berth.curb_z)
	var center := (rear+berth.curb_z)*.5
	var deck := DECK_Y+.027
	g.box("podium",Vector3(at.x,deck-.145,center),Vector3(half*2+.16,.29,span))
	g.box("painted_rail",Vector3(at.x,deck-.194,berth.curb_z),Vector3(half*2+.20,.20,.15))
	g.box("zinc",Vector3(at.x,deck+.008,berth.curb_z+side*.075),Vector3(1.64,.033,.16))
	for edge: float in [-1.0,1.0]:
		var x := at.x+edge*half
		var out := Vector3(x,deck,berth.curb_z+side*RAIL_SETBACK)
		var join := Vector3(x,deck,berth.wall_z-side*rail_line)
		g.rail(out,join,3)
		g.rail(out,Vector3(at.x+edge*.79,out.y,out.z),1)
		g.box("iron",Vector3(x,deck-.333,center),Vector3(.155,.29,span+.16))
		var toe := Vector3(x,deck-.38,berth.curb_z+side*.78)
		var heel := Vector3(x,deck-2.05,berth.wall_z+side*(Highrises.ARCADE_RECESS+.14))
		var brace := toe-heel
		g.piece(g.box_mesh,"painted_rail",(toe+heel)*.5,Vector3(.23,.26,brace.length()),Basis.looking_at(brace,Vector3.UP,true))
		var lamp := out+Vector3(-edge*.32,-.20,side*.09)
		g.box("tube_mint",lamp,Vector3(.32,.062,.126))
