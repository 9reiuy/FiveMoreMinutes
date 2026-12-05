extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const PATRONS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_patrons.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const FINISH := preload("res://scripts/levels/chapter_01/air_chase/chase_finishes.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const DISTRICT_LIGHTING := preload("res://scripts/levels/chapter_01/air_chase/chase_district_lighting.gd")
const WINDOWS := preload("res://scripts/levels/chapter_01/air_chase/chase_tower_windows.gdshader")
const MASONRY := preload("res://scripts/levels/chapter_01/air_chase/chase_tower_masonry.gdshader")
const RELIEF := preload("res://scripts/levels/chapter_01/air_chase/chase_facade_relief.gd")
const SKYLINE := preload("res://scripts/levels/chapter_01/air_chase/chase_skyline_facades.gd")
const PIPE_NETWORK := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")
const CORNERS := preload("res://scripts/levels/chapter_01/air_chase/chase_corner_frontages.gd")
const APPROACH_GALLERIES := preload("res://scripts/levels/chapter_01/air_chase/chase_approach_galleries.gd")
const LONG_VIEW_FRONTAGES := preload("res://scripts/levels/chapter_01/air_chase/chase_long_view_frontages.gd")
const BACKSTREET := preload("res://scripts/levels/chapter_01/air_chase/chase_backstreet_links.gd")
const SIDE_CONCOURSES := preload("res://scripts/levels/chapter_01/air_chase/chase_side_concourses.gd")
const REAR_GALLERIES := preload("res://scripts/levels/chapter_01/air_chase/chase_rear_galleries.gd")
const SHOULDERS := preload("res://scripts/levels/chapter_01/air_chase/chase_canyon_shoulders.gd")
const PODIUM_GALLERIES := preload("res://scripts/levels/chapter_01/air_chase/chase_podium_galleries.gd")
const LOWER_ROOMS := preload("res://scripts/levels/chapter_01/air_chase/chase_lower_service_rooms.gd")
const STAGGERED := preload("res://scripts/levels/chapter_01/air_chase/chase_staggered_towers.gd")
const INFILL_FRONTAGES := preload("res://scripts/levels/chapter_01/air_chase/chase_infill_frontages.gd")
const VENTILATION_BAYS := preload("res://scripts/levels/chapter_01/air_chase/chase_ventilation_bays.gd")

# Bank, parcel, type of upper opening. The cut starts above every bridge bearing.
const SKYLINE_OPENINGS := {
	0: Vector3i(-1,1,0), 2: Vector3i(1,0,1), 5: Vector3i(1,1,0),
	8: Vector3i(-1,1,1), 11: Vector3i(1,1,0), 13: Vector3i(-1,1,1),
}

enum RecessUse { CONCOURSE, TERRACE, VENTILATION }
# Bank, parcel, use. These shoulders are clear of the upper bridge bearings.
const STREETWARD_RECESSES := {
	1: Vector3i(-1,0,RecessUse.TERRACE),
	3: Vector3i(-1,0,RecessUse.CONCOURSE),
	4: Vector3i(-1,0,RecessUse.VENTILATION),
	5: Vector3i(1,1,RecessUse.TERRACE),
	6: Vector3i(-1,0,RecessUse.VENTILATION),
	7: Vector3i(1,1,RecessUse.CONCOURSE),
	8: Vector3i(1,0,RecessUse.CONCOURSE),
	9: Vector3i(-1,0,RecessUse.TERRACE),
	10: Vector3i(-1,1,RecessUse.VENTILATION),
	11: Vector3i(-1,0,RecessUse.TERRACE),
	13: Vector3i(-1,0,RecessUse.CONCOURSE),
}

enum ArrivalUse { DISPATCH, EXCHANGER, MAINTENANCE }
# First-tier faces seen down the canyon. The crossing bearings use the other parcel.
const ARRIVAL_GALLERIES := {
	1: Vector3i(-1,0,ArrivalUse.DISPATCH),
	5: Vector3i(1,1,ArrivalUse.EXCHANGER),
	8: Vector3i(-1,0,ArrivalUse.MAINTENANCE),
	9: Vector3i(-1,0,ArrivalUse.DISPATCH),
}
# Upper plant floors visible from the flight lane. Each entry gives the bank and parcel.
const UPPER_PLANT_GALLERIES := {
	4: Vector2i(1,0), 7: Vector2i(1,0), 12: Vector2i(-1,0), 13: Vector2i(1,0),
}

# Industrial silhouettes close to the main flight lane. The occupied lower floors and
# railway openings carry each upper form at the same elevations as the original podium.
const JUNCTION_CROWNS := {
	Vector2i(2,1): Vector2i(53,STAGGERED.STEPPED_GALLERIES),
	Vector2i(5,-1): Vector2i(66,STAGGERED.WEDGE),
	Vector2i(6,1): Vector2i(71,STAGGERED.WIND_GATE),
	Vector2i(8,1): Vector2i(60,STAGGERED.WEDGE),
	Vector2i(13,-1): Vector2i(78,STAGGERED.WIND_GATE),
}

# These upper masses start above the street decks and on the parcels clear of the high crossings.
const OPEN_SHOULDERS := {
	Vector3i(1,-1,0): Vector2(26.3,STAGGERED.FOLDED_TOWER),
	Vector3i(3,1,0): Vector2(22.8,STAGGERED.WIND_GATE),
	Vector3i(6,-1,1): Vector2(33.2,STAGGERED.STEPPED_GALLERIES),
	Vector3i(7,1,1): Vector2(42.0,STAGGERED.FOLDED_TOWER),
	Vector3i(8,1,0): Vector2(26.2,STAGGERED.WIND_GATE),
	Vector3i(12,-1,1): Vector2(33.2,STAGGERED.FOLDED_TOWER),
	Vector3i(13,-1,0): Vector2(21.7,STAGGERED.STEPPED_GALLERIES),
}

enum { STEPPED, ATRIUM, SERVICE, HOTEL, ROTUNDA, TERRACES }
const FOUNDATION := -76.0
const DEEP_FOUNDATION := -132.0
const STREET_LEVEL := -8.55
const STREET_CEILING := -4.24
const STREET_ARCADE := Vector2(STREET_LEVEL,STREET_CEILING)
const UPPER_ARCADE := Vector2(-.58,3.42)
const RETAIL_HALL := Vector2(6.95,12.36)
const ARCADE_RECESS := 2.86
const RETAIL_BALCONY_EDGE := -.58
const PLANT_GALLERY_RECESS := 4.56
const ATRIUM_SILL := -8.94
const ATRIUM_STORY := 3.78
const SIDE_STREETS := {0:1.0,3:-1.0,5:1.0,7:1.0,9:-1.0,11:-1.0,13:1.0}

enum CommercialUse { DINING, EXCHANGE, WORKSHOP }
# District and bank, floor and roof, frontage fractions, depth, use and tenant.
const COMMERCIAL_ROOMS := {
	Vector2i(0,-1): [Vector2(4.86,12.12),Vector2(-.325,.348),5.98,CommercialUse.DINING,"潮聲食廊"],
	Vector2i(3,-1): [Vector2(9.43,15.77),Vector2(-.191,.378),5.33,CommercialUse.EXCHANGE,"西岸寄賣"],
	Vector2i(6,1): [Vector2(4.91,11.49),Vector2(-.374,.219),5.59,CommercialUse.WORKSHOP,"港機修理"],
	Vector2i(8,1): [Vector2(9.41,16.75),Vector2(-.319,.375),6.34,CommercialUse.DINING,"燻雨茶市"],
	Vector2i(10,-1): [Vector2(5.69,12.15),Vector2(-.381,.246),5.82,CommercialUse.EXCHANGE,"南坡夜場"],
	Vector2i(13,-1): [Vector2(12.83,18.26),Vector2(-.373,.104),5.28,CommercialUse.WORKSHOP,"BRUMA"],
}

enum CourtUse { COOLING, TRANSFER, RELAY }
# Each mouth opens to the near end and the canyon. Recess, longitudinal run, floor, roof.
const LOWER_COURTS := {
	1:[Vector4(10.3,11.6,-22.72,-10.43),CourtUse.COOLING],
	4:[Vector4(11.8,13.5,-22.34,-10.26),CourtUse.TRANSFER],
	6:[Vector4(9.4,10.7,-20.65,-10.71),CourtUse.RELAY],
	8:[Vector4(10.8,12.3,-23.15,-11.02),CourtUse.COOLING],
	11:[Vector4(9.6,11.25,-22.19,-10.52),CourtUse.TRANSFER],
	12:[Vector4(11.25,11.9,-23.35,-10.64),CourtUse.RELAY],
}
const COURT_TITLES := ["回流機房","下層聯絡站","通訊井"]
const COURT_LAMPS := ["waymark","service_lens","neon_rose"]
const COURT_SPILL := [Color("8cbbe7"),Color("f5ae79"),Color("c987b5")]

enum RetailUse { CANTEEN, WORKSHOP, TEA_PAVILION }
const RETAIL_COURTS := {
	0: [1.0,Vector2(-.30,.136),RetailUse.CANTEEN],
	1: [-1.0,Vector2(.027,.405),RetailUse.CANTEEN],
	2: [-1.0,Vector2(-.093,.345),RetailUse.WORKSHOP],
	3: [-1.0,Vector2(-.306,.113),RetailUse.TEA_PAVILION],
	4: [-1.0,Vector2(-.401,.047),RetailUse.WORKSHOP],
	6: [1.0,Vector2(-.395,.060),RetailUse.TEA_PAVILION],
	7: [1.0,Vector2(-.163,.296),RetailUse.TEA_PAVILION],
	8: [1.0,Vector2(-.313,.115),RetailUse.CANTEEN],
	9: [-1.0,Vector2(-.038,.353),RetailUse.WORKSHOP],
	11: [1.0,Vector2(-.331,.071),RetailUse.CANTEEN],
	13: [1.0,Vector2(-.097,.347),RetailUse.CANTEEN],
}

# Metres from the entrance of each sector, inner setback, building depth, roof elevation, use.
# The second parcels beside side streets leave a wider opening at the approaching end.
const PLANS := [
	[[[1.6,33.0,15.6,34,117,STEPPED],[40.5,69.8,23.4,34,82,SERVICE]], [[2.5,28.6,24.7,38,75,TERRACES],[51.9,70.4,19.8,31,111,ATRIUM]]],
	[[[2.2,38.9,18.4,35,99,HOTEL],[42.3,70.7,16.7,28,137,STEPPED]], [[1.8,30.6,16.1,28,115,ROTUNDA],[36.1,70.6,23.6,39,87,SERVICE]]],
	[[[1.5,29.6,22.2,33,94,ATRIUM],[36.0,69.7,19.2,30,125,ROTUNDA]], [[3.1,41.4,19.5,34,121,STEPPED],[45.8,70.5,25.2,27,66,HOTEL]]],
	[[[2.6,31.1,19.8,42,79,TERRACES],[51.9,70.3,19.3,29,106,HOTEL]], [[1.7,30.3,17.1,28,118,SERVICE],[35.6,70.1,17.8,40,129,ATRIUM]]],
	[[[2.7,27.1,16.5,32,141,STEPPED],[34.7,69.5,20.1,35,104,ATRIUM]], [[1.7,35.8,23.2,34,91,ROTUNDA],[41.5,69.8,18.2,23,118,HOTEL]]],
	[[[1.8,38.2,15.9,28,93,ROTUNDA],[43.0,70.2,22.4,35,85,TERRACES]], [[2.3,30.1,17.8,39,119,SERVICE],[51.9,70.6,21.9,32,151,STEPPED]]],
	[[[1.8,30.4,24.3,36,86,SERVICE],[38.4,70.5,17.8,34,132,ATRIUM]], [[3.4,37.7,19.0,32,99,HOTEL],[44.7,70.8,16.1,27,127,ROTUNDA]]],
	[[[2.9,39.1,15.3,39,136,STEPPED],[45.4,70.3,19.3,32,72,TERRACES]], [[2.1,27.6,23.7,37,77,ATRIUM],[49.8,69.4,20.2,36,113,SERVICE]]],
	[[[2.2,35.2,18.4,27,108,HOTEL],[40.9,68.7,24.5,32,124,SERVICE]], [[1.7,38.0,15.8,34,143,STEPPED],[48.7,70.3,20.1,26,77,TERRACES]]],
	[[[2.1,29.0,19.1,33,122,ATRIUM],[50.7,70.6,20.4,29,102,ROTUNDA]], [[1.8,29.8,17.1,30,132,HOTEL],[35.5,68.6,23.8,42,81,SERVICE]]],
	[[[2.7,39.8,23.0,41,78,TERRACES],[44.8,70.2,17.2,29,134,STEPPED]], [[3.1,35.9,16.6,33,116,ROTUNDA],[39.2,69.8,18.5,35,98,ATRIUM]]],
	[[[1.6,27.2,16.9,31,130,SERVICE],[48.6,69.6,23.6,39,90,HOTEL]], [[2.3,41.8,24.3,36,73,TERRACES],[46.0,69.7,18.1,28,142,STEPPED]]],
	[[[1.7,31.8,15.7,28,124,ROTUNDA],[40.4,70.5,22.3,33,99,ATRIUM]], [[3.7,29.6,17.5,40,138,SERVICE],[35.2,70.6,18.4,29,92,HOTEL]]],
	[[[2.4,38.7,20.6,33,72,TERRACES],[45.0,70.4,17.6,33,129,ATRIUM]], [[1.9,28.4,16.3,34,138,STEPPED],[51.8,70.4,23.7,34,91,ROTUNDA]]],
]

# Height fraction, depth fraction, frontage fraction, lateral offset along the street.
const PROFILE := [
	[Vector4(.53,.91,.91,-.01),Vector4(.27,.73,.73,.01),Vector4(.14,.48,.51,.05),Vector4(.06,.25,.28,.05)],
	[Vector4(.41,.87,.79,.065),Vector4(.39,.78,.70,.072),Vector4(.20,.52,.53,.042)],
	[Vector4(.67,.87,.89,-.006),Vector4(.25,.77,.77,-.028),Vector4(.08,.65,.63,-.026)],
	[Vector4(.31,.85,.91,.019),Vector4(.56,.68,.71,.067),Vector4(.13,.50,.63,.073)],
	[Vector4(.49,.85,.83,-.014),Vector4(.35,.71,.68,.025),Vector4(.16,.43,.46,.029)],
	[Vector4(.34,.91,.92,.003),Vector4(.26,.75,.77,.057),Vector4(.23,.58,.63,.101),Vector4(.17,.45,.50,.122)],
]
const WALLS := ["tower_limestone","tower_sandstone","tower_slate","tower_limestone","tower_slate","tower_sandstone"]
const WINDOW_GROUPS := ["tower_vertical","tower_office","tower_service","tower_domestic","tower_vertical","tower_domestic"]
const RELIEF_STYLES := [RELIEF.PRECAST,RELIEF.CLERESTORY,RELIEF.PLANT,RELIEF.LODGING,RELIEF.PRECAST,RELIEF.LODGING]
const SKYLINE_STYLES := [SKYLINE.FINNED,SKYLINE.RIBBON,SKYLINE.MECHANICAL,SKYLINE.APARTMENTS,SKYLINE.RIBBON,SKYLINE.APARTMENTS]
const BASE_COURSES := [24.0,31.0,20.0,24.5,26.0,19.0]
# Floor elevation, height and reveal depth for workshops, concourses, control rooms and flats.
const OCCUPIED_STOREYS := [
	Vector3(6.12,4.65,2.18),Vector3(9.04,5.70,2.79),Vector3(13.31,4.86,2.20),
	Vector3(4.91,3.80,1.84),Vector3.ZERO,Vector3(6.13,4.12,2.56),
]
const TENANT_SIGNS := ["雨巷工房","晴海連絡所","圧力制御","STILLWATER","", "MÉRIDA"]
enum TenantBay { WINDOWS, SHUTTER, LOBBY }
const TENANT_BAYS := [
	[Vector2(.24,TenantBay.SHUTTER),Vector2(.47,TenantBay.LOBBY),Vector2(.29,TenantBay.WINDOWS)],
	[Vector2(.16,TenantBay.WINDOWS),Vector2(.57,TenantBay.LOBBY),Vector2(.27,TenantBay.WINDOWS)],
	[Vector2(.44,TenantBay.WINDOWS),Vector2(.56,TenantBay.SHUTTER)],
	[Vector2(.22,TenantBay.WINDOWS),Vector2(.32,TenantBay.LOBBY),Vector2(.46,TenantBay.WINDOWS)],
	[],
	[Vector2(.29,TenantBay.SHUTTER),Vector2(.42,TenantBay.WINDOWS),Vector2(.29,TenantBay.LOBBY)],
]
# Position these entrances beside the existing transfer frames and projecting display rack.
const TENANT_ENTRY_PLANS := {
	Vector3i(6,-1,1): [Vector2(.29,TenantBay.LOBBY),Vector2(.41,TenantBay.WINDOWS),Vector2(.30,TenantBay.SHUTTER)],
	Vector3i(10,1,1): [Vector2(.244,TenantBay.LOBBY),Vector2(.506,TenantBay.WINDOWS),Vector2(.25,TenantBay.SHUTTER)],
	Vector3i(11,1,0): [Vector2(.28,TenantBay.LOBBY),Vector2(.19,TenantBay.SHUTTER),Vector2(.53,TenantBay.WINDOWS)],
	Vector3i(13,-1,1): [Vector2(.255,TenantBay.LOBBY),Vector2(.22,TenantBay.SHUTTER),Vector2(.525,TenantBay.WINDOWS)],
}

class Parcel:
	var start: float
	var end: float
	var bank: float
	var edge: float
	var depth: float
	var summit: float
	var type: int
	var lower_court := Vector4.ZERO
	var court_use: CourtUse
	var retail_court := Vector2.ZERO
	var retail_use: RetailUse
	var late_gallery := false
	var commercial_band := Vector2.ZERO
	var commercial_span := Vector2.ZERO
	var commercial_depth := 0.0
	var commercial_use: CommercialUse
	var commercial_name: String
	var rail_portal := AABB()
	var has_guideway := false
	var has_screen_gallery := false
	var corner_use: CORNERS.Use = CORNERS.Use.NONE
	var corner_opening := AABB()
	var approach_gallery := AABB()
	var approach_use: APPROACH_GALLERIES.Use
	var approach_tenant := Vector3i.ZERO
	var corner_setback := AABB()
	var podium_gallery: Array = []
	var lower_room: Array = []

	func frontage() -> float:
		return end-start

	func along() -> float:
		return (start+end)*.50

	func frontage_frame(y: float, along_at: float) -> Transform3D:
		return Transform3D(Basis(Vector3.UP,-bank*PI*.5),Vector3(edge,y,-along_at))

	func bridge_end(distance: float, level: float, margin: float, inset := 0.0) -> Vector3:
		var half_face := .436*frontage()-margin
		var center := along()
		var address := clampf(distance,center-half_face,center+half_face)
		return Vector3(edge+bank*inset,level,-address)

	func tier_center(profile: Vector4) -> Vector3:
		return Vector3(edge+bank*depth*(.50+.30*(1.0-profile.y)),0,-along()+frontage()*profile.w)

	func upper_bearing(distance: float, level: float, margin: float, inset: float) -> Vector3:
		var podium: float = BASE_COURSES[type]
		if level<=podium:
			return bridge_end(distance,level,margin,inset)
		var ceiling := podium
		for profile: Vector4 in PROFILE[type]:
			ceiling += (summit-podium)*profile.x
			if level>ceiling:
				continue
			var center := tier_center(profile)
			var half_face := maxf(0.0,.436*frontage()*profile.z-margin)
			var z := clampf(-distance,center.z-half_face,center.z+half_face)
			return Vector3(center.x-bank*(depth*profile.y*.50-inset),level,z)
		return Vector3.INF

var _shell: ArrayMesh
var _cylinder := CylinderMesh.new()
var patrons: PATRONS

func _init() -> void:
	_shell = _chamfered_shell()
	_cylinder.height = 1.0
	_cylinder.radial_segments = 16
	_cylinder.rings = 0

static func add_finishes(g: SET) -> void:
	for entry: Array in [
		["tower_limestone","8c9194",FINISH.PRECAST,FINISH.PRECAST_ROUGH,Vector2(.17,.24),FINISH.PRECAST_NORMAL,.53,Vector2(5.85,4.68),.82],
		["tower_sandstone","7d8083",FINISH.CONCRETE,FINISH.CONCRETE_ROUGH,Vector2(.24,.20),FINISH.CONCRETE_NORMAL,.90,Vector2(7.60,5.45),.57],
		["tower_slate","61676d",FINISH.PLASTER,FINISH.PLASTER_ROUGH,Vector2(.19,.265),FINISH.PLASTER_NORMAL,.68,Vector2(9.88,7.40),.20],
	]:
		var finish := ShaderMaterial.new()
		finish.shader = MASONRY
		finish.set_shader_parameter(&"masonry_color",entry[2])
		finish.set_shader_parameter(&"masonry_roughness",entry[3])
		finish.set_shader_parameter(&"tint",Color(entry[1]))
		finish.set_shader_parameter(&"texture_scale",entry[4])
		finish.set_shader_parameter(&"masonry_normal",entry[5])
		finish.set_shader_parameter(&"porosity",entry[6])
		finish.set_shader_parameter(&"formwork_bay",entry[7])
		finish.set_shader_parameter(&"formwork_weight",entry[8])
		finish.set_shader_parameter(&"circuit_length",ROUTE.LOOP_LENGTH)
		g.surfaces[entry[0]] = finish
	var bronze := (g.surfaces.roof_flashing as ShaderMaterial).duplicate() as ShaderMaterial
	bronze.set_shader_parameter(&"paint",Color("555a64"))
	bronze.set_shader_parameter(&"exposed",Color("747981"))
	bronze.set_shader_parameter(&"panel_size",Vector2(5.4,11.9))
	g.surfaces.tower_bronze = bronze
	for entry: Array in [
		["tower_vertical","bbbfc4",4.45,.26,2,true,3],
		["tower_office","c5cbd1",4.10,.28,3,false,0],
		["tower_service","8b979e",6.35,.18,1,true,1],
		["tower_domestic","dbd1bf",3.83,.33,2,false,2],
		["tower_atrium","aab8be",ATRIUM_STORY,.69,1,true,3],
	]:
		var glazing := ShaderMaterial.new()
		glazing.shader = WINDOWS
		glazing.set_shader_parameter(&"glass_tint",Color(entry[1]))
		glazing.set_shader_parameter(&"story_height",entry[2])
		glazing.set_shader_parameter(&"occupancy",entry[3])
		glazing.set_shader_parameter(&"sash_count",entry[4])
		glazing.set_shader_parameter(&"tall_windows",entry[5])
		glazing.set_shader_parameter(&"tenant_family",entry[6])
		glazing.set_shader_parameter(&"night_rooms",FINISH.TENANT_FACES)
		if entry[0]=="tower_atrium":
			glazing.set_shader_parameter(&"shared_floors",true)
			glazing.set_shader_parameter(&"floor_origin",ATRIUM_SILL)
		glazing.set_shader_parameter(&"circuit_length",ROUTE.LOOP_LENGTH)
		g.surfaces[entry[0]] = glazing
	SKYLINE.add_finishes(g, ROUTE.LOOP_LENGTH)

static func parcels(sector: int, bank: float) -> Array[Parcel]:
	var plan: Array = PLANS[sector][0 if bank<0 else 1]
	var result: Array[Parcel] = []
	for row: Array in plan:
		var lot := Parcel.new()
		lot.start = sector*ROUTE.SECTOR_LENGTH+float(row[0])
		lot.end = sector*ROUTE.SECTOR_LENGTH+float(row[1])
		lot.bank = bank
		lot.depth = row[3]
		lot.summit = row[4]
		lot.type = row[5]
		if not result.is_empty() and lot.type not in [SERVICE,ROTUNDA]:
			lot.late_gallery = DISTRICT_LIGHTING.SECTORS[sector]!=DISTRICT_LIGHTING.FREIGHT \
				or DISTRICT_LIGHTING.commercial_bank(sector,bank)
		var envelope := -INF
		for sample in range(ceili(lot.frontage())+1):
			var along := minf(lot.start+float(sample),lot.end)
			envelope = maxf(envelope,bank*ROUTE.axis(along,true))
		lot.edge = bank*(envelope+float(row[2]))
		if not result.is_empty() and (bank<0.0)==(sector%2==0) and LOWER_COURTS.has(sector):
			lot.lower_court = LOWER_COURTS[sector][0]
			lot.court_use = LOWER_COURTS[sector][1]
		if result.is_empty() and RETAIL_COURTS.has(sector) and RETAIL_COURTS[sector][0]==bank:
			lot.retail_court = RETAIL_COURTS[sector][1]*lot.frontage()
			lot.retail_use = RETAIL_COURTS[sector][2]
		var room := Vector2i(sector,int(bank))
		if result.is_empty() and COMMERCIAL_ROOMS.has(room):
			var room_plan: Array = COMMERCIAL_ROOMS[room]
			lot.commercial_band = room_plan[0]
			lot.commercial_span = room_plan[1]*lot.frontage()
			lot.commercial_depth = room_plan[2]
			lot.commercial_use = room_plan[3]
			lot.commercial_name = room_plan[4]
		if lot.lower_court==Vector4.ZERO:
			lot.corner_use = CORNERS.SITES.get(Vector3i(sector,int(bank),result.size()),CORNERS.Use.NONE)
			if lot.corner_use!=CORNERS.Use.NONE:
				lot.corner_opening = CORNERS.opening(lot.edge,lot.depth,lot.bank,lot.start,lot.corner_use)
		var site := Vector3i(sector,int(bank),result.size())
		lot.podium_gallery = PODIUM_GALLERIES.PLANS.get(site,[])
		lot.lower_room = LOWER_ROOMS.SITES.get(site,[])
		if LONG_VIEW_FRONTAGES.SITES.has(site):
			lot.approach_tenant = site
			lot.approach_gallery = LONG_VIEW_FRONTAGES.opening(
				lot.edge,lot.depth,lot.bank,lot.start,site,lot.type==ROTUNDA,lot.commercial_depth)
		elif APPROACH_GALLERIES.SITES.has(site):
			lot.approach_use = APPROACH_GALLERIES.SITES[site]
			lot.approach_gallery = APPROACH_GALLERIES.opening(lot.edge,lot.depth,lot.bank,
				lot.start,lot.frontage(),lot.approach_use)
		if result.size()==1 and SIDE_STREETS.get(sector,0.0)==bank:
			# Keep the end galleries and their bridge bearings below the open upper corner.
			var foot := maxf(14.24,lot.approach_gallery.end.y+.33)
			var roof := float(BASE_COURSES[lot.type])-.78
			var line := lot.edge+bank*lot.depth*.49
			var back := lot.edge+bank*lot.depth
			var run := minf(lot.frontage()*.61,15.8)
			lot.corner_setback = AABB(Vector3(minf(line,back),foot,-lot.start-run),
				Vector3(absf(back-line),roof-foot,run))
		result.append(lot)
	return result

static func lower_facade_projection(lot: Parcel, bridge_landing: bool) -> float:
	match lot.type:
		SERVICE:
			return .81
		STEPPED, HOTEL, TERRACES:
			if not bridge_landing:
				return 2.48 if lot.type==STEPPED else 2.23
	return .78

func build(g: SET, lot: Parcel, arcade_levels: Array[Vector2], bridge_landing: bool,
		upper_display: bool, upper_sign: bool, occupied_roof := false) -> void:
	var finish := WALLS[lot.type] as String
	var footing := Vector3(lot.edge+lot.bank*lot.depth*.5,0,-lot.along())
	var podium_top := BASE_COURSES[lot.type] as float
	var base_size := Vector2(lot.depth,lot.frontage())
	# The canyon has no street-level slab. Each main podium continues into its own foundation.
	_block(g,footing+Vector3.RIGHT*lot.bank*.62,base_size-Vector2(1.5,1.98),DEEP_FOUNDATION,FOUNDATION+.14,"tower_slate")
	_build_podium(g,lot,footing,base_size,podium_top,finish,arcade_levels,upper_display,upper_sign)
	_cornice(g,footing,base_size,podium_top,.69)
	if lot.type==ROTUNDA:
		_block(g,footing,base_size+Vector2(.55,.62),podium_top-5.4,podium_top-4.63,"tower_bronze")
	var side_frame := lot.frontage_frame(0,lot.along())
	var seed := roundi(lot.start*4.0)+int(lot.bank>0.0)*7
	var end_center := footing+Vector3.RIGHT*lot.bank*ARCADE_RECESS*.5
	var end_width := base_size.x-ARCADE_RECESS
	var front := Transform3D(Basis.IDENTITY,end_center+Vector3.BACK*base_size.y*.50)
	var solid_lower_top := lot.lower_court.z-.31 if lot.lower_court!=Vector4.ZERO else -9.5
	if lot.approach_gallery.has_volume():
		var lower := -42.0
		if lot.corner_opening.has_volume():
			_lower_end_facade(g,lot,front,end_width,Vector2(lower,solid_lower_top))
			lower = solid_lower_top+.36
		_approach_podium(g,lot,front,end_width,Vector2(lower,podium_top-.91),seed)
	elif lot.type==ATRIUM:
		_lower_end_facade(g,lot,front,end_width,Vector2(-44.0,solid_lower_top))
		_arch(g,front.translated_local(Vector3(0,ATRIUM_SILL,0)),end_width*.72,21.6)
		_approach_skin(g,lot,front,end_width,Vector2(15.8,podium_top-.92),seed,15.8)
	elif lot.lower_court!=Vector4.ZERO:
		_facade(g,front,end_width,-42.0,solid_lower_top,lot.type)
		_approach_skin(g,lot,front,end_width,Vector2(lot.lower_court.w+.24,podium_top-.91),seed,STREET_CEILING+.47)
	elif lot.corner_opening.has_volume():
		_lower_end_facade(g,lot,front,end_width,Vector2(-42.0,solid_lower_top))
		_approach_skin(g,lot,front,end_width,Vector2(solid_lower_top+.36,podium_top-.91),
			seed,STREET_CEILING+.47)
	else:
		_approach_skin(g,lot,front,end_width,Vector2(-42.0,podium_top-.91),seed,STREET_CEILING+.47)
	if lot.corner_setback.has_volume():
		_side_setback_details(g,lot)
	if lot.corner_opening.has_volume():
		CORNERS.build(g,lot.corner_opening,lot.corner_use,lot.bank,seed)
	var rear := Transform3D(Basis(Vector3.UP,PI),end_center+Vector3.FORWARD*base_size.y*.50)
	_facade(g,rear,end_width,-41.0,podium_top-1.10,lot.type)
	if lot.type==ROTUNDA:
		_corner_tower(g,lot)
	elif lot.type==SERVICE:
		_service_pipes(g,side_frame,base_size.y)
	elif not bridge_landing and not lot.rail_portal.has_volume() and lot.type in [STEPPED,HOTEL,TERRACES]:
		_lower_wings(g,lot)
	if occupied_roof:
		g.roof_surface(Rect2(footing.x-base_size.x*.5+.53,footing.z-base_size.y*.5+.53,
			base_size.x-1.06,base_size.y-1.06),podium_top,"cast_roof")
		return
	var sector := floori(lot.start/ROUTE.SECTOR_LENGTH)
	var opening: Vector3i = SKYLINE_OPENINGS.get(sector,Vector3i.ZERO)
	var recess: Vector3i = STREETWARD_RECESSES.get(sector,Vector3i.ZERO)
	var arrival: Vector3i = ARRIVAL_GALLERIES.get(sector,Vector3i.ZERO)
	var parcel := int(lot.along()-float(sector)*ROUTE.SECTOR_LENGTH>35.0)
	var has_opening := opening.x==int(lot.bank) and opening.y==parcel
	var has_recess := recess.x==int(lot.bank) and recess.y==parcel
	var has_arrival := arrival.x==int(lot.bank) and arrival.y==parcel
	var plant_gallery: bool = UPPER_PLANT_GALLERIES.get(sector,Vector2i.ZERO)==Vector2i(int(lot.bank),parcel)
	var site := Vector3i(sector,int(lot.bank),parcel)
	var shoulder: Vector4 = SHOULDERS.SITES.get(site,Vector4.ZERO)
	var staggered: Vector2 = STAGGERED.SITES.get(site,Vector2.ZERO)
	if OPEN_SHOULDERS.has(site):
		var layout: Vector2 = OPEN_SHOULDERS[site]
		var first_tier: Vector4 = PROFILE[lot.type][0]
		var lower_recess := recess.z if has_recess and layout.x>=podium_top+16.0 else -1
		_staggered_tower(g,lot,lot.tier_center(first_tier),base_size*Vector2(first_tier.y,first_tier.z),
			Vector2(podium_top,layout.x),finish,int(layout.y),seed,lower_recess)
		return
	var low := podium_top
	for section: Vector4 in PROFILE[lot.type]:
		var size := base_size*Vector2(section.y,section.z)
		var at := lot.tier_center(section)
		var high := low+(lot.summit-podium_top)*section.x
		if low==podium_top and has_arrival:
			_arrival_gallery(g,lot,at,size,Vector2(low,high),finish,arrival.z,seed)
			_cornice(g,at,size,high,.63)
			low = high
			continue
		if low==podium_top and has_recess:
			_streetward_recess(g,lot,at,size,Vector2(low,high),finish,recess.z,seed)
			_cornice(g,at,size,high,.63)
			low = high
			continue
		if low==podium_top and has_opening and high>maxf(42.0,low+5.2)+15.4:
			_open_upper_tier(g,lot,at,size,Vector2(low,high),finish,opening.z,seed)
			_cornice(g,at,size,high,.63)
			low = high
			continue
		if low==podium_top and staggered.x>low:
			_staggered_tower(g,lot,at,size,Vector2(low,staggered.x),finish,int(staggered.y),seed)
			return
		_cornice(g,at,size,high,.46 if size.y<19.0 else .63)
		var side := Transform3D(side_frame.basis,at-Vector3.RIGHT*lot.bank*size.x*.50)
		var approach := Transform3D(Basis.IDENTITY,at+Vector3.BACK*size.y*.50)
		var stories := Vector2(low+.48,high-.76)
		var contains_plant := low==podium_top and plant_gallery
		if contains_plant:
			_upper_plant_gallery(g,at,size,Vector2(low,high),lot.bank,finish,SKYLINE_STYLES[lot.type],seed)
		else:
			_block(g,at,size,low-.12,high,finish)
			SKYLINE.build(g,approach,size.x,stories,SKYLINE_STYLES[lot.type],seed+29)
		var detailed := Vector2(stories.x,minf(stories.y,46.8))
		_layered_facade(g,side,size.y,detailed,lot.type,seed+11,detailed.x)
		SKYLINE.build(g,side,size.y,Vector2(maxf(stories.x,47.05),stories.y),SKYLINE_STYLES[lot.type],seed+11)
		if not contains_plant:
			_inner_corner(g,at,size,lot.bank,stories,lot.type,seed)
		if low==podium_top and shoulder!=Vector4.ZERO:
			SHOULDERS.build(g,side,size.y,Vector2(low,high),absf(lot.edge-side.origin.x),shoulder,seed)
		low = high
	if lot.type in [STEPPED,SERVICE]:
		var offset := Vector3(lot.bank*lot.depth*.21,lot.summit-.02,lot.frontage()*.048)
		g.rod("tower_bronze",footing+offset,footing+offset+Vector3.UP*(8.0 if lot.type==STEPPED else 5.0),.31)
		g.globe("ad_coral",footing+offset+Vector3.UP*(8.14 if lot.type==STEPPED else 5.14),Vector3.ONE*.265)

func _staggered_tower(g: SET, lot: Parcel, at: Vector3, size: Vector2, band: Vector2,
		finish: String, use: int, seed: int, lower_recess := -1) -> void:
	# Keep the street podium and the original bridge bearing section under the new upper massing.
	if lower_recess>=0:
		_streetward_recess(g,lot,at,size,band,finish,lower_recess,seed)
	else:
		_block(g,at,size,band.x-.12,band.y,finish)
		var facing_lane := lot.frontage_frame(0.0,lot.along())
		facing_lane.origin = at-Vector3.RIGHT*lot.bank*size.x*.50
		var approach := Transform3D(Basis.IDENTITY,at+Vector3.BACK*size.y*.50)
		var floors := Vector2(band.x+.48,band.y-.72)
		_layered_facade(g,facing_lane,size.y,floors,lot.type,seed+11,floors.x)
		SKYLINE.build(g,approach,size.x,floors,SKYLINE_STYLES[lot.type],seed+29)
		_inner_corner(g,at,size,lot.bank,floors,lot.type,seed)
	_cornice(g,at,size,band.y,.53)
	STAGGERED.build(g,_shell,at,size,Vector2(band.y,lot.summit),lot.bank,use,finish,seed)

func _upper_plant_gallery(g: SET, at: Vector3, size: Vector2, tier: Vector2,
		bank: float, finish: String, kind: int, seed: int) -> void:
	var nose := at.z+size.y*.50
	var depth := minf(9.8,size.y*.36)
	var width := size.x*(.55+float(posmod(seed,3))*.032)
	var center := at.x-bank*size.x*.087
	var sill := tier.x+1.53+float(posmod(seed,4))*.52
	var lintel := minf(tier.y-3.83,sill+11.2+float(posmod(seed,3))*1.28)
	_block(g,at,size,tier.x-.12,sill,finish)
	_block(g,at,size,lintel,tier.y,finish)
	var mid := (sill+lintel)*.50
	var rise := lintel-sill
	# The piers bear the upper tier. The intake has side and rear walls behind its opening.
	g.box(finish,Vector3(at.x,mid,at.z-depth*.50),Vector3(size.x,rise,size.y-depth))
	for pier: Vector2 in [Vector2(at.x-size.x*.50,center-width*.50),Vector2(center+width*.50,at.x+size.x*.50)]:
		g.box(finish,Vector3((pier.x+pier.y)*.50,mid,nose-depth*.5),Vector3(pier.y-pier.x,rise,depth))
	var mouth := Transform3D(Basis.IDENTITY,Vector3(center,sill,nose))
	SKYLINE.plant_gallery(g,mouth,Vector3(width,rise,depth),seed)
	var tint := Color("efb57c") if kind in [SKYLINE.APARTMENTS,SKYLINE.RIBBON] else Color("9fc4d2")
	var wash := LIGHTING._wash(g.root,"UpperIntakeWash",mouth*Vector3(0,rise-1.13,-.81),
		mouth*Vector3(width*.11,rise*.33,-depth*.72),tint,16.0,depth*1.77,46.0,.66)
	wash.distance_fade_enabled = true
	wash.distance_fade_begin = 138.0
	wash.distance_fade_length = 51.0
	var end := Transform3D(Basis.IDENTITY,Vector3(at.x,0,nose))
	SKYLINE.build(g,end,size.x,Vector2(tier.x+.48,sill-.62),kind,seed+29)
	SKYLINE.build(g,end,size.x,Vector2(lintel+.62,tier.y-.76),kind,seed+29)

func _approach_podium(g: SET, lot: Parcel, frame: Transform3D, width: float, band: Vector2, seed: int) -> void:
	var mouth := lot.approach_gallery
	for bounds: Vector2 in [Vector2(band.x,mouth.position.y-.18),Vector2(mouth.end.y+.22,band.y)]:
		_approach_skin(g,lot,frame,width,bounds,seed,STREET_CEILING+.47)
	var left := frame.origin.x-width*.50
	var right := frame.origin.x+width*.50
	for side: Vector2 in [Vector2(left,mouth.position.x),Vector2(mouth.end.x,right)]:
		var span := side.y-side.x
		if span<1.2:
			continue
		var pier := Transform3D(frame.basis,Vector3((side.x+side.y)*.50,0,frame.origin.z))
		_layered_facade(g,pier,span,Vector2(mouth.position.y+.32,mouth.end.y-.37),lot.type,seed,0.0)
	if lot.approach_tenant!=Vector3i.ZERO:
		LONG_VIEW_FRONTAGES.build(g,mouth,lot.approach_tenant,lot.type==ROTUNDA,patrons)
		return
	APPROACH_GALLERIES.build(g,mouth,lot.bank,lot.approach_use)
	if lot.approach_use==APPROACH_GALLERIES.Use.DISPATCH:
		var landing := APPROACH_GALLERIES.stair_landings(mouth,lot.bank)
		_rear_stair(g,landing[0],landing[1],1.28)

static func _approach_skin(g: SET, lot: Parcel, frame: Transform3D, width: float,
		bounds: Vector2, seed: int, detail_floor: float) -> void:
	var court := lot.corner_setback
	var floor := maxf(bounds.x,court.position.y)
	var head := minf(bounds.y,court.end.y)
	if not court.has_volume() or floor>=head:
		_layered_facade(g,frame,width,bounds,lot.type,seed,detail_floor)
		return
	_layered_facade(g,frame,width,Vector2(bounds.x,floor-.30),lot.type,seed,detail_floor)
	_layered_facade(g,frame,width,Vector2(head+.34,bounds.y),lot.type,seed+7,detail_floor)
	var corner := court.position.x if lot.bank>0.0 else court.end.x
	var remainder := absf(frame.origin.x-lot.bank*width*.50-corner)
	var inner := frame.origin.x-lot.bank*(width-remainder)*.50
	var supported := Transform3D(frame.basis,Vector3(inner,frame.origin.y,frame.origin.z))
	_layered_facade(g,supported,remainder-.28,Vector2(floor+.24,head-.28),lot.type,seed+14,detail_floor)

static func _side_setback_details(g: SET, lot: Parcel) -> void:
	var court := lot.corner_setback
	var inner := court.position.x if lot.bank>0.0 else court.end.x
	var face := Transform3D(Basis(Vector3.UP,lot.bank*PI*.5),
		Vector3(inner,court.position.y,court.get_center().z))
	var width := court.size.z
	var height := court.size.y
	var rim := court.get_center()+Vector3(0,-height*.50+.026,0)
	g.box("arcade_paving",rim,Vector3(court.size.x-.08,.081,width-.14))
	for z: float in [-.42,.23]:
		var joint := Vector3(width*z,height*.49,.25)
		_part(g,face,"plant_sill",joint,Vector3(.49,height,.52))
		_part(g,face,"tower_bronze",joint-Vector3.UP*(height*.44),Vector3(.83,.50,.73))
		_part(g,face,"signal_steel",joint+Vector3.UP*(height*.41),Vector3(.87,.62,.76))
	_glass_bays(g,face,width*.77,.96,height-.56,4,
		"tower_service" if lot.type==SERVICE else "tower_office",true,.93)
	var rail := court.get_center()+Vector3(0,-height*.50+.125,width*.50-.22)
	g.rail(rail-Vector3.RIGHT*(court.size.x*.485),rail+Vector3.RIGHT*(court.size.x*.485),4)
	var lip := rim+Vector3(lot.bank*(court.size.x*.50-.23),.071,0)
	g.rail(lip-Vector3.BACK*(width*.49),lip+Vector3.BACK*(width*.49),maxi(3,ceili(width/2.8)))
	var pivot := face*Vector3(-width*.20,height-.58,1.68)
	var target := face*Vector3(width*.25,.47,.51)
	_part(g,face,"plant_sill",Vector3(-width*.20,height-.31,1.68),Vector3(1.38,.69,.56))
	_part(g,face,"service_lens",Vector3(-width*.20,height-.671,1.68),Vector3(1.06,.068,.32))
	var amber := lot.type in [HOTEL,ATRIUM,ROTUNDA]
	var light := LIGHTING._wash(g.root,"SetbackMezzanineLight",pivot-Vector3.UP*.25,target,
		Color("e2b086") if amber else Color("acd1dc"),23.5,18.2,56.0,.98)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 131.0
	light.distance_fade_length = 38.0

func _arrival_gallery(g: SET, lot: Parcel, at: Vector3, size: Vector2, band: Vector2,
		finish: String, use: ArrivalUse, seed: int) -> void:
	var lower := band.x+1.08
	var upper := minf(band.y-2.22,lower+(15.22 if use==ArrivalUse.EXCHANGER else 13.47))
	var nose := at.z+size.y*.50
	var depth := clampf(size.y*.36,5.9,9.1)
	var width := size.x*(.56 if use==ArrivalUse.DISPATCH else .51)
	var center := at.x-lot.bank*size.x*.103
	_block(g,at,size,band.x-.12,lower,finish)
	_block(g,at,size,upper,band.y,finish)
	_block(g,at+Vector3.FORWARD*depth*.50,Vector2(size.x,size.y-depth),lower-.075,upper+.08,finish)
	var behind := nose-depth
	# A full rear core and two piers carry the tier above the short-end opening.
	for span: Vector2 in [Vector2(at.x-size.x*.50,center-width*.50),Vector2(center+width*.50,at.x+size.x*.50)]:
		var wing := (span.x+span.y)*.50
		var wide := span.y-span.x
		g.box(finish,Vector3(wing,(upper+lower)*.50,nose-depth*.50),
			Vector3(wide,upper-lower+.13,depth+.027))
		_facade(g,Transform3D(Basis.IDENTITY,Vector3(wing,0,nose)),wide-.42,lower+.39,upper-.40,lot.type)
	var front := Transform3D(Basis.IDENTITY,Vector3(at.x,0,nose))
	var side := Transform3D(lot.frontage_frame(0.0,lot.along()).basis,at-Vector3.RIGHT*lot.bank*size.x*.50)
	var courses := [Vector2(band.x+.45,lower-.48),Vector2(upper+.54,band.y-.84)]
	for course: Vector2 in courses:
		_layered_facade(g,front,size.x,course,lot.type,seed+21,course.x)
		_layered_facade(g,side,size.y,course,lot.type,seed+11,course.x)
	_layered_facade(g,side,size.y,Vector2(lower+.37,upper-.43),lot.type,seed+31,lower)
	var at_face := Vector3(center,lower,nose)
	var rise := upper-lower
	var rear := Transform3D(Basis.IDENTITY,Vector3(center,lower,behind+.089))
	g.box("gallery_tread",at_face+Vector3(0,.062,-depth*.50),Vector3(width+.14,.17,depth+.10))
	g.box("tower_bronze",at_face+Vector3(0,rise-.28,-.42),Vector3(width+2.16,.69,1.18))
	g.box("chase_steel",at_face+Vector3(0,-.14,-.24),Vector3(width+1.00,.38,.68))
	g.rail(at_face+Vector3(-width*.491,.11,-.36),at_face+Vector3(width*.491,.11,-.36),ceili(width/2.6))
	var trim := "waymark" if use==ArrivalUse.EXCHANGER else "service_lens"
	for shoulder: float in [-1.0,1.0]:
		var pier := at_face+Vector3(width*.492*shoulder,rise*.46,-.36)
		g.box("tower_bronze",pier,Vector3(.71,rise*.93,.77))
		var foot := at_face+Vector3(width*.538*shoulder,rise-3.04,-.54)
		var head := at_face+Vector3(width*.305*shoulder,rise-.32,-.46)
		g.rod("chase_steel",foot,head,.68)
		g.box(trim,at_face+Vector3(width*.393*shoulder,rise-.69,-.59),Vector3(width*.159,.125,.38))
	match use:
		ArrivalUse.DISPATCH:
			_arrival_dispatch(g,rear,at_face,width,depth,rise,lot.bank)
		ArrivalUse.EXCHANGER:
			var plant := PIPE_NETWORK.for_section(g.root) as PIPE_NETWORK
			for i in 3:
				var x := (float(i)-1.0)*width*.286
				var line := PackedVector3Array([Vector3(x,-.38,depth*.57),Vector3(x,rise*(.49+.125*float(i)),depth*.57),
					Vector3(x,rise*(.49+.125*float(i)),-.35)])
				plant.add_pipe(line,rear,g.surfaces.tower_bronze,1.10-.15*float(i))
				_part(g,rear,"plant_sill",Vector3(x,2.05,depth*.57),Vector3(1.34,.27,1.34))
				_part(g,rear,"signal_steel",Vector3(x,2.05,depth*.287),Vector3(.49,.30,depth*.61))
			_part(g,rear,"signal_steel",Vector3(0,rise*.80,.66),Vector3(width*.88,rise*.31,1.51))
			for blade in 8:
				var row := rise*(.685+float(blade)*.031)
				_part(g,rear,"plant_sill",Vector3(0,row,1.51),Vector3(width*.81,.18,.38))
		ArrivalUse.MAINTENANCE:
			var siding := rear.translated_local(Vector3(width*.08,0,.83))
			_glass_bays(g,siding,width*.64,.94,rise*.38,2,"upper_glass_ice",true,.77)
			_part(g,siding,"signal_steel",Vector3(0,rise*.71,.63),Vector3(width*.74,rise*.40,.47))
			for bay: float in [-.28,0,.29]:
				var grating := Vector3(width*bay,rise*.71,.97)
				_part(g,siding,"tin_gray",grating,Vector3(width*.18,rise*.28,.27))
			var runway := at_face+Vector3(0,rise*.58,-depth*.49)
			g.box("gallery_tread",runway,Vector3(width+.08,.47,depth*.94))
			g.rail(runway+Vector3(-width*.474,.22,depth*.427),
				runway+Vector3(width*.474,.22,depth*.427),ceili(width/3.0))
	var source := at_face+Vector3(width*lot.bank*.23,rise-1.21,-1.27)
	g.box("chase_steel",source+Vector3.UP*.15,Vector3(width*.292,.34,.74))
	for support: float in [-.093,.093]:
		var clamp_at := source+Vector3(width*support,.25,-.13)
		g.rod("chase_steel",clamp_at,clamp_at+Vector3.UP*1.06,.145)
	g.box(trim,source,Vector3(width*.258,.082,.49))
	var color := Color("8fbccf") if use==ArrivalUse.EXCHANGER else Color("e1b288")
	var wash := LIGHTING._wash(g.root,"ArrivalGalleryWash",source-Vector3.UP*.102,
		at_face+Vector3(-width*lot.bank*.15,rise*.29,-depth*.71),color,41.6,23.5,47.0,.83)
	wash.distance_fade_enabled = true
	wash.distance_fade_begin = 154.0
	wash.distance_fade_length = 51.0

static func _arrival_dispatch(g: SET, rear: Transform3D, at: Vector3, width: float,
		depth: float, rise: float, bank: float) -> void:
	var deck := rise*.48
	_glass_bays(g,rear,width*.83,.84,deck-.62,3,"upper_glass_ice",true,.83)
	var cabin := rear.translated_local(Vector3(width*.113*bank,0,depth*.39))
	_part(g,cabin,"tower_slate",Vector3(0,deck+rise*.20,-.74),Vector3(width*.64,rise*.38,1.72))
	_glass_bays(g,cabin,width*.61,deck+.98,rise*.84,3,"passage_glass_amber",true,.82)
	var floor := at+Vector3(0,deck,-depth*.51)
	g.box("gallery_tread",floor,Vector3(width+.17,.50,depth*.99))
	g.box("tower_bronze",floor+Vector3(0,-.26,depth*.438),Vector3(width+.23,.64,.27))
	g.rail(floor+Vector3(-width*.48,.247,depth*.442),
		floor+Vector3(width*.48,.247,depth*.442),ceili(width/2.89))
	for hand: float in [-.34,.34]:
		var heel := rear*Vector3(width*hand,deck-2.65,.12)
		var flange := floor+Vector3(width*hand,-.27,depth*.428)
		g.rod("chase_steel",heel,flange,.48)

func _streetward_recess(g: SET, lot: Parcel, at: Vector3, size: Vector2, band: Vector2,
		finish: String, use: int, seed: int) -> void:
	var rises: Array[Vector2] = [Vector2(2.90,16.40),Vector2(5.30,13.15),Vector2(3.63,18.32)]
	var sill := band.x+rises[use].x
	var crown := minf(band.y-2.85,sill+rises[use].y)
	var setbacks: Array[float] = [.42,.35,.39]
	var depth := size.x*setbacks[use]
	var width := size.y*(.63 if use==RecessUse.VENTILATION else .71)
	var bank := lot.bank
	var face := Transform3D(lot.frontage_frame(0.0,lot.along()).basis,at-Vector3.RIGHT*bank*size.x*.50)
	var approach := Transform3D(Basis.IDENTITY,at+Vector3.BACK*size.y*.50)
	var rear := face.translated_local(Vector3(0,0,-depth-.025))
	_block(g,at,size,band.x-.12,sill,finish)
	_block(g,at,size,crown,band.y,finish)
	for stories: Vector2 in [Vector2(band.x+.46,sill-.63),Vector2(crown+.48,band.y-.76)]:
		_layered_facade(g,face,size.y,stories,lot.type,seed+11,stories.x)
		_layered_facade(g,approach,size.x,stories,lot.type,seed+29,stories.x)
	# The rear core carries the full length. Two piers and knee braces carry the front edge.
	_block(g,at+Vector3.RIGHT*bank*depth*.50,Vector2(size.x-depth,size.y),sill-.075,crown+.08,"tower_slate")
	var inner := at-Vector3.RIGHT*bank*(size.x-depth)*.50
	var wing := (size.y-width)*.50
	for side: float in [-1.0,1.0]:
		var return_depth := depth*(.36 if side>0.0 else 1.0)
		var center := inner+Vector3(bank*(depth-return_depth)*.50,0,side*(width+wing)*.50)
		_block(g,center,Vector2(return_depth,wing+.18),sill-.11,crown+.09,finish)
		var pier := face*Vector3(side*bank*width*.50,crown-1.82,-depth*.845)
		var knee := face*Vector3(side*bank*width*.36,crown-.49,-.66)
		var span := knee-pier
		var beam := Basis.looking_at(span.normalized(),Vector3.UP,true)
		g.piece(g.box_mesh,"chase_steel",(pier+knee)*.50,Vector3(1.18,1.03,span.length()+.37),beam)
		g.box("tower_bronze",pier,Vector3(1.70,1.61,1.48))
	_part(g,face,"tower_slate",Vector3(0,crown-.57,-.61),Vector3(width+2.76,1.30,1.66))
	_part(g,face,"chase_steel",Vector3(0,sill-.29,-.42),Vector3(width+1.58,.63,1.19))
	_part(g,face,"gallery_tread",Vector3(0,sill+.061,-depth*.49),Vector3(width+.4,.122,depth*.98))
	var passage := maxf(2.92,minf(4.82,depth*.39))
	match use:
		RecessUse.CONCOURSE:
			var middle := lerpf(sill,crown,.52)
			var deck := rear.translated_local(Vector3(0,middle-.18,passage*.47))
			_part(g,deck,"gallery_tread",Vector3.ZERO,Vector3(width,.41,passage+.14))
			_part(g,deck,"tower_bronze",Vector3(0,-.19,passage*.51),Vector3(width+.22,.49,.46))
			for x: float in [-.37,.37]:
				g.rod("chase_steel",rear*Vector3(width*x,middle-2.16,.20),
					deck*Vector3(width*x,-.26,passage*.51),.42)
			_glass_bays(g,rear,width*.78,sill+.75,middle-.64,3,"upper_glass_ice",true,.81)
			_glass_bays(g,rear,width*.89,middle+.72,crown-1.17,4,"upper_glass_amber",true,.88)
			g.rail(rear*Vector3(-width*.47,middle+.06,passage-.16),
				rear*Vector3(width*.47,middle+.06,passage-.16),ceili(width/3.48))
			for x: float in [-.33,0,.33]:
				_part(g,rear,"waymark",Vector3(width*x,middle-.42,passage-.16),Vector3(width*.19,.084,.19))
		RecessUse.TERRACE:
			_glass_bays(g,rear,width*.76,sill+.62,minf(crown-1.12,sill+6.92),3,"upper_glass_amber",true,.84)
			var roof := rear.translated_local(Vector3(width*.104,sill+6.79,passage*.36))
			roof.basis *= Basis(Vector3.RIGHT,.155)
			_part(g,roof,"roof_zinc",Vector3.ZERO,Vector3(width*.78,.35,passage*.84))
			for side: float in [-1.0,1.0]:
				_part(g,rear,"tower_bronze",Vector3(width*(.104+side*.355),sill+3.61,passage*.66),
					Vector3(.34,6.99,.45))
			var service_side := -.33
			_part(g,rear,"tower_bronze",Vector3(width*service_side,sill+.65,passage*.72),
				Vector3(width*.22,1.27,1.15))
			_part(g,rear,"tin_gray",Vector3(width*service_side,sill+1.33,passage*.72),
				Vector3(width*.234,.11,1.26))
			for rib in 4:
				_part(g,rear,"plant_sill",Vector3(width*service_side,sill+.31+float(rib)*.24,passage*.72+.59),
					Vector3(width*.18,.089,.105))
		RecessUse.VENTILATION:
			var clearance := crown-sill
			for bay in 3:
				var x := width*(float(bay)-1.0)*.29
				var y := sill+clearance*(.43+.06*float(bay%2))
				_part(g,rear,"signal_steel",Vector3(x,y,.24),Vector3(width*.234,clearance*.67,1.06))
				for vane in 6:
					var row := y+clearance*(float(vane)-2.5)*.088
					_part(g,rear,"plant_sill",Vector3(x,row,.86),Vector3(width*.205,.27,.68))
				_part(g,rear,"waymark",Vector3(x,y-clearance*.357,.87),Vector3(width*.113,.098,.06))
			g.rod("tower_bronze",rear*Vector3(-width*.489,sill+1.67,1.81),
				rear*Vector3(width*.489,sill+1.67,1.81),.92)
			for ratio: float in [-.31,.34]:
				_part(g,rear,"chase_steel",Vector3(width*ratio,sill+1.67,.91),Vector3(.45,.61,2.14))
			var mains := PIPE_NETWORK.for_section(g.root) as PIPE_NETWORK
			for riser in 2:
				var x := width*(.33+float(riser)*.084)*bank
				var inset := -depth*(.44+float(riser)*.077)
				var inlet := sill+clearance*(.33+float(riser)*.19)
				var diameter := .88 if riser==0 else .57
				mains.add_pipe(PackedVector3Array([Vector3(x,sill-.47,inset),Vector3(x,inlet,inset),
					Vector3(x,inlet,-depth-.37)]),face,g.surfaces.tower_bronze,diameter)
				for y: float in [sill+.49,inlet-1.27]:
					_part(g,face,"chase_steel",Vector3(x,y,inset),Vector3(diameter+.31,.20,diameter+.24))
	var rail := -depth*.275
	g.rail(face*Vector3(-width*.46,sill+.13,rail),face*Vector3(width*.46,sill+.13,rail),ceili(width/3.0))
	var lens := Vector3(bank*width*.29,crown-1.11,-depth*.32)
	_part(g,face,"signal_steel",lens+Vector3.UP*.15,Vector3(width*.28,.38,.72))
	_part(g,face,"waymark" if use==RecessUse.VENTILATION else "service_lens",lens,Vector3(width*.24,.08,.47))
	var tint := Color("91bcd0") if use==RecessUse.VENTILATION else Color("ebb780")
	var lamp := LIGHTING._wash(g.root,"ElevatedRecessLight",face*(lens-Vector3.UP*.078),
		rear*Vector3(bank*width*.17,sill+2.18,1.42),tint,40.0,26.6,48.0,.83)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 132.0
	lamp.distance_fade_length = 47.0

func _open_upper_tier(g: SET, lot: Parcel, at: Vector3, size: Vector2, band: Vector2,
		finish: String, kind: int, seed: int) -> void:
	var sill := maxf(42.0,band.x+5.2)
	var crown := minf(band.y-4.3,sill+(16.8 if kind==0 else 20.6))
	_block(g,at,size,band.x-.12,sill,finish)
	_block(g,at,size,crown,band.y,finish)
	var approach := Transform3D(Basis.IDENTITY,at+Vector3.BACK*size.y*.5)
	var bank_frame := Transform3D(lot.frontage_frame(0,lot.along()).basis,at-Vector3.RIGHT*lot.bank*size.x*.50)
	for bounds: Vector2 in [Vector2(band.x+.48,sill-.63),Vector2(crown+.66,band.y-.78)]:
		_layered_facade(g,approach,size.x,bounds,lot.type,seed+29,bounds.x)
		_layered_facade(g,bank_frame,size.y,bounds,lot.type,seed+11,bounds.x)
	# Open atriums show the districts behind them. Service terraces retain a full rear core.
	var clear := size.x*(.49 if kind==0 else .39)
	var center := at.x+lot.bank*size.x*(.036 if kind==0 else -.22)
	var left := at.x-size.x*.5
	var right := left+size.x
	var walls := [Vector2(left,center-clear*.5),Vector2(center+clear*.5,right)]
	for span: Vector2 in walls:
		var width := span.y-span.x
		var wall := Vector3((span.x+span.y)*.5,0,at.z)
		_block(g,wall,Vector2(width,size.y),sill-.05,crown+.04,finish)
		var face := Transform3D(Basis.IDENTITY,wall+Vector3.BACK*size.y*.5)
		_facade(g,face,width,sill+.65,crown-.72,lot.type)
	var basin := Vector3(center,(sill+crown)*.5,at.z)
	var truss := "tower_bronze" if kind==0 else "chase_steel"
	if kind==1:
		var back := basin+Vector3.FORWARD*size.y*.346
		_block(g,back,Vector2(clear+.22,size.y*.31),sill-.12,crown+.10,"tower_slate")
		_facade(g,Transform3D(Basis.IDENTITY,back+Vector3.BACK*size.y*.155),clear,sill+.25,crown-.29,SERVICE)
	# Paired front and back header girders tie the full shell to both wings.
	for lip: float in [-.46,.46]:
		var z := at.z+size.y*lip
		g.box(truss,Vector3(center,crown-.66,z),Vector3(clear+.66,1.44,.81))
		g.box("plant_sill",Vector3(center,sill+.27,z),Vector3(clear+.44,.54,.62))
		for side: float in [-1,1]:
			var arm := Vector3(center+clear*side*.46,crown-.48,z)
			var plate := Vector3(center+clear*side*.52,crown-4.12,z)
			g.rod("signal_steel",plate,arm,.60)
			g.box("tower_bronze",plate+Vector3(0,.54,.07),Vector3(.85,1.24,.96))
	for strip: float in [-.22,.22]:
		var beam := Vector3(center+clear*strip,crown-.84,at.z+size.y*.32)
		for support: float in [-1.28,1.28]:
			var foot := beam+Vector3.BACK*support
			g.rod("plant_sill",foot+Vector3.UP*.21,foot+Vector3.UP*.93,.137)
		g.box("chase_steel",beam,Vector3(.57,.51,3.56))
		g.box("waymark" if kind==0 else "service_lens",beam+Vector3.DOWN*.26,Vector3(.24,.089,2.71))
	var lens := Vector3(center,crown-1.07,at.z+size.y*.24)
	var target := Vector3(center+lot.bank*clear*.36,sill+1.48,at.z+size.y*.46)
	var wash := LIGHTING._wash(g.root,"SkylineAtriumLight",lens,target,
		Color("8ba7c6") if kind==0 else Color("edaf76"),34.0,26.8,42.0,1.17)
	wash.distance_fade_enabled = true
	wash.distance_fade_begin = 154.0
	wash.distance_fade_length = 43.0

func _build_podium(g: SET, lot: Parcel, at: Vector3, size: Vector2, top: float,
		finish: String, arcade_levels: Array[Vector2], upper_display: bool, upper_sign: bool) -> void:
	var face := lot.frontage_frame(0.0,lot.along())
	var back := at+Vector3.RIGHT*lot.bank*ARCADE_RECESS*.5
	var core := Vector2(size.x-ARCADE_RECESS,size.y)
	var floor := FOUNDATION
	var detail_floor := .58
	# Blade signs and screen mounts sit outside the shallower window reveals.
	var projection := .55 if upper_display or upper_sign else 1.0
	if lot.type==SERVICE:
		detail_floor = maxf(detail_floor,15.90)
	elif lot.type==ROTUNDA:
		detail_floor = 23.91
	var seed := roundi(lot.start*4.0)+int(lot.bank>0.0)*5
	for gap: Vector2 in arcade_levels:
		if floor==FOUNDATION and lot.rail_portal.has_volume():
			_rail_podium(g,lot,at,size,gap.x,finish)
		elif floor==FOUNDATION and lot.lower_court!=Vector4.ZERO:
			_lower_court(g,lot,at,size,gap.x,finish)
		elif floor==FOUNDATION and not lot.podium_gallery.is_empty():
			var gallery_span: Vector2 = lot.podium_gallery[0]*size.y
			var band := PODIUM_GALLERIES.elevation(lot.podium_gallery)
			var support_floor := floor
			if not lot.lower_room.is_empty():
				support_floor = band.x
				_lower_service_room(g,lot,face,at,size,support_floor,finish)
			else:
				_facade(g,face,size.y,-44.0,band.x-.24,lot.type)
			_build_gallery_wall(g,face,Vector2(-size.y*.5,size.y*.5),Vector2(support_floor,gap.x),
				gallery_span,band,size.x,finish)
			_gallery_flank_windows(g,lot,face,Vector2(-size.y*.5,size.y*.5),band,gallery_span)
		elif floor==FOUNDATION and not lot.lower_room.is_empty():
			_lower_service_room(g,lot,face,at,size,gap.x,finish)
		elif gap==UPPER_ARCADE and lot.retail_court!=Vector2.ZERO:
			# The two arcades share an opening through the front of the intervening floor.
			_approach_course(g,lot,back,core,Vector2(floor,gap.x),finish)
			for flank: Vector2 in [Vector2(-size.y*.50+.20,lot.retail_court.x),
					Vector2(lot.retail_court.y,size.y*.50-.20)]:
				var width := flank.y-flank.x
				var center := (flank.x+flank.y)*.50
				_part(g,face,finish,Vector3(center,(floor+gap.x)*.50,-ARCADE_RECESS*.50),
					Vector3(width,gap.x-floor,ARCADE_RECESS+.025))
				_facade(g,face.translated_local(Vector3(center,0,0)),width-.26,floor+.27,gap.x-.27,lot.type)
		else:
			var opening := lot.corner_opening
			if floor==FOUNDATION and opening.has_volume():
				_podium_opening(g,at,size,Vector2(floor,gap.x),opening,finish)
			else:
				_approach_course(g,lot,at,size,Vector2(floor,gap.x),finish)
			var stories := Vector2(maxf(floor+.24,-44.0),gap.x-.52)
			_layered_facade(g,face,size.y,stories,lot.type,seed,detail_floor,projection)
			_podium_corner(g,lot,at,size,stories,seed)
		if floor==FOUNDATION and not lot.podium_gallery.is_empty():
			var plan := lot.podium_gallery
			var span: Vector2 = plan[0]*size.y
			var base := PODIUM_GALLERIES.elevation(plan).x
			var room := face.translated_local(Vector3((span.x+span.y)*.5,base,0))
			PODIUM_GALLERIES.build(g,room,span.y-span.x,floori(lot.start/ROUTE.SECTOR_LENGTH),plan[1],plan[2])
		if gap==lot.commercial_band:
			_commercial_recess(g,lot,face,at,size,finish)
			floor = gap.y
			continue
		if lot.approach_tenant!=Vector3i.ZERO:
			_approach_course(g,lot,back,core,gap,finish)
		else:
			_block(g,back,core,gap.x,gap.y,finish)
		if gap==STREET_ARCADE and lot.retail_court!=Vector2.ZERO:
			for flank: Vector2 in [Vector2(-size.y*.50+.31,lot.retail_court.x),
					Vector2(lot.retail_court.y,size.y*.50-.31)]:
				_part(g,face,"tower_bronze",Vector3((flank.x+flank.y)*.50,gap.y-.14,.115),
					Vector3(flank.y-flank.x,.29,.32))
		else:
			_part(g,face,"tower_bronze",Vector3(0,gap.y-.14,.115),Vector3(size.y-.65,.29,.32))
		floor = gap.y
	if lot.type==SERVICE:
		var plant_floor := .32
		var plant_roof := 12.18
		_approach_course(g,lot,at,size,Vector2(floor,plant_floor),finish)
		_facade(g,face,size.y,floor+.37,plant_floor-.50,lot.type)
		_ventilation_gallery(g,lot,at,size,plant_floor,plant_roof)
		floor = plant_roof
	if _occupied_podium(g,lot,at,size,Vector2(floor,top),finish,upper_display,upper_sign,detail_floor,projection):
		return
	_podium_course(g,lot,at,size,Vector2(floor,top),finish)
	if lot.type==ROTUNDA:
		_rotunda_podium_skin(g,lot,face,Vector2(floor+.38,top-.92),seed)
	else:
		_layered_facade(g,face,size.y,Vector2(floor+.38,top-.92),lot.type,seed,detail_floor,projection)
	_podium_corner(g,lot,at,size,Vector2(floor+.38,top-.92),seed+8)

func _commercial_recess(g: SET, lot: Parcel, face: Transform3D, at: Vector3,
		size: Vector2, finish: String) -> void:
	var heights := lot.commercial_band
	var depth := lot.commercial_depth
	var span := lot.commercial_span
	var core := at+Vector3.RIGHT*lot.bank*depth*.50
	_approach_course(g,lot,core,Vector2(size.x-depth,size.y),heights,finish)
	for wing: Vector2 in [Vector2(-size.y*.50+.18,span.x),Vector2(span.y,size.y*.50-.18)]:
		var width := wing.y-wing.x
		var center := (wing.x+wing.y)*.50
		var pier := face.translated_local(Vector3(center,0,0))
		_part(g,pier,finish,Vector3(0,(heights.x+heights.y)*.50,-depth*.50),
			Vector3(width,heights.y-heights.x,depth+.13))
		_facade(g,pier,width-.35,heights.x+.25,heights.y-.38,lot.type)
	_part(g,face,"tower_bronze",Vector3((span.x+span.y)*.50,heights.y-.165,-.09),
		Vector3(span.y-span.x+.41,.42,.78))

func _podium_course(g: SET, lot: Parcel, at: Vector3, size: Vector2, bounds: Vector2, finish: String) -> void:
	var court := lot.corner_setback
	var lower := maxf(bounds.x,court.position.y)
	var upper := minf(bounds.y,court.end.y)
	if not court.has_volume() or lower>=upper:
		_approach_course(g,lot,at,size,bounds,finish)
		return
	_approach_course(g,lot,at,size,Vector2(bounds.x,lower),finish)
	_approach_course(g,lot,at,size,Vector2(upper,bounds.y),finish)
	# The corner needs two faces open. The inboard web and the rear return carry the slab.
	var band := (lower+upper)*.50
	var left := at.x-size.x*.50
	var right := at.x+size.x*.50
	var line := court.position.x if lot.bank>0.0 else court.end.x
	var web := Vector2(left,line) if lot.bank>0.0 else Vector2(line,right)
	g.box(finish,Vector3((web.x+web.y)*.50,band,at.z),Vector3(web.y-web.x,upper-lower,size.y))
	var outboard := Vector2(line,right) if lot.bank>0.0 else Vector2(left,line)
	var rear := at.z-size.y*.50
	g.box(finish,Vector3((outboard.x+outboard.y)*.50,band,(court.position.z+rear)*.50),
		Vector3(outboard.y-outboard.x,upper-lower,court.position.z-rear))

func _rail_podium(g: SET, lot: Parcel, at: Vector3, size: Vector2, top: float, finish: String) -> void:
	var bore := lot.rail_portal
	var side := lot.frontage_frame(0.0,-bore.get_center().z)
	var back := bore.end.x if lot.bank>0.0 else bore.position.x
	var web_depth := size.x-bore.size.x
	var web := Vector3(back+lot.bank*web_depth*.50,bore.get_center().y,bore.get_center().z)
	g.box(finish,web,Vector3(web_depth,bore.size.y,bore.size.z))
	var pier := Vector3(at.x,0,bore.get_center().z)
	_block(g,pier,Vector2(size.x,bore.size.z),FOUNDATION,bore.position.y,finish)
	_block(g,pier,Vector2(size.x,bore.size.z),bore.end.y,top,finish)
	_facade(g,side,bore.size.z,-44.0,bore.position.y-.27,lot.type)
	_facade(g,side,bore.size.z,bore.end.y+.27,top-.52,lot.type)
	var bounds := Vector2(FOUNDATION,top)
	var corner := lot.corner_opening
	for span: Vector2 in [Vector2(at.z-size.y*.50,bore.position.z),Vector2(bore.end.z,at.z+size.y*.50)]:
		var center := (span.x+span.y)*.50
		var dimension := Vector2(size.x,span.y-span.x)
		var footing := Vector3(at.x,0,center)
		if corner.has_volume() and corner.position.z>=span.x and corner.end.z<=span.y+.24:
			_podium_opening(g,footing,dimension,bounds,corner,finish)
		else:
			_approach_course(g,lot,footing,dimension,bounds,finish)
		_facade(g,lot.frontage_frame(0.0,-center),dimension.y,-44.0,top-.52,lot.type)

func _approach_course(g: SET, lot: Parcel, at: Vector3, size: Vector2, bounds: Vector2, finish: String) -> void:
	if bounds.y-bounds.x<.001:
		return
	var opening := lot.approach_gallery
	var lower := maxf(bounds.x,opening.position.y)
	var upper := minf(bounds.y,opening.end.y)
	if not opening.has_volume() or lower>=upper:
		_block(g,at,size,bounds.x,bounds.y,finish)
		return
	opening.position.y = lower
	opening.size.y = upper-lower
	_podium_opening(g,at,size,bounds,opening,finish)

func _podium_opening(g: SET, at: Vector3, size: Vector2, bounds: Vector2,
		opening: AABB, finish: String) -> void:
	# The opening is built into the end of the podium. Both jambs bear on the foundation.
	if opening.position.y>bounds.x+.001:
		_block(g,at,size,bounds.x,opening.position.y,finish)
	if opening.end.y<bounds.y-.001:
		_block(g,at,size,opening.end.y,bounds.y,finish)
	var floor := opening.position.y
	var height := opening.size.y
	var left := at.x-size.x*.50
	var right := at.x+size.x*.50
	var rear := at.z-size.y*.50
	for span: Vector2 in [Vector2(left,opening.position.x),Vector2(opening.end.x,right)]:
		g.box(finish,Vector3((span.x+span.y)*.50,floor+height*.50,at.z),
			Vector3(span.y-span.x,height,size.y))
	var back := opening.position.z
	g.box(finish,Vector3(opening.get_center().x,floor+height*.50,(back+rear)*.50),
		Vector3(opening.size.x,height,back-rear))

static func _lower_end_facade(g: SET, lot: Parcel, face: Transform3D, width: float, bounds: Vector2) -> void:
	var opening := lot.corner_opening
	if not opening.has_volume():
		_facade(g,face,width,bounds.x,bounds.y,lot.type)
		return
	_facade(g,face,width,bounds.x,opening.position.y-.31,lot.type)
	_facade(g,face,width,opening.end.y+.31,bounds.y,lot.type)
	var left := face.origin.x-width*.50
	var right := face.origin.x+width*.50
	for span: Vector2 in [Vector2(left,opening.position.x),Vector2(opening.end.x,right)]:
		var span_width := span.y-span.x
		if span_width>3.4:
			var wing := face.translated(Vector3((span.x+span.y)*.50-face.origin.x,0,0))
			_facade(g,wing,span_width-.74,opening.position.y+.34,opening.end.y-.32,lot.type)

func _lower_court(g: SET, lot: Parcel, at: Vector3, size: Vector2, upper: float, finish: String) -> void:
	var opening := lot.lower_court
	var inset := opening.x
	var run := opening.y
	var low := opening.z
	var high := opening.w
	var bank := lot.bank
	var lower := lot.frontage_frame(0.0,lot.along())
	_block(g,at,size,FOUNDATION,low,finish)
	# The two vertical cores carry the storeys above the two-sided opening.
	var core := at+Vector3.RIGHT*bank*inset*.50
	_block(g,core,Vector2(size.x-inset,size.y),low-.04,high+.04,finish)
	var back := Vector3(lot.edge+bank*inset*.50,0,at.z-run*.50)
	if lot.podium_gallery.is_empty():
		_block(g,at,size,high,upper,finish)
		_block(g,back,Vector2(inset+.16,size.y-run),low-.04,high+.04,finish)
		var return_face := lot.frontage_frame(0.0,lot.along()+run*.50)
		_glass_bays(g,return_face,(size.y-run)*.81,low+.98,high-.54,3,WINDOW_GROUPS[lot.type],true,.60)
	else:
		var span: Vector2 = lot.podium_gallery[0]*size.y
		var band := PODIUM_GALLERIES.elevation(lot.podium_gallery)
		var full := Vector2(-size.y*.5,size.y*.5)
		var remaining := Vector2(full.x+run,full.y) if bank<0.0 else Vector2(full.x,full.y-run)
		_build_gallery_wall(g,lower,full,Vector2(high,upper),span,band,size.x,finish)
		_build_gallery_wall(g,lower,remaining,Vector2(low,high),span,band,inset+.16,finish)
		_gallery_flank_windows(g,lot,lower,remaining,Vector2(low+.82,high-.36),span)
	_facade(g,lower,size.y,-43.7,low-.43,lot.type)
	var middle := Vector3(lot.edge+bank*inset*.50,low,-lot.start-run*.50)
	var face := Transform3D(Basis(Vector3.UP,-bank*PI*.5),middle)
	var lip := inset*.50-.29
	var rise := high-low
	_part(g,face,"gallery_tread",Vector3(0,.057,0),Vector3(run-.34,.134,inset-.31))
	_part(g,face,"signal_steel",Vector3(0,rise-.31,lip-.17),Vector3(run+.56,.62,.76))
	var edge := run*.50-.28
	g.rail(face*Vector3(-edge,.14,lip),face*Vector3(edge,.14,lip),ceili(run/2.45))
	var foot := face*Vector3(bank*edge,.14,lip)
	g.rail(foot,face*Vector3(bank*edge,.14,-lip),ceili(inset/2.45))
	var sill := Vector3(bank*run*.366,1.15,lip-.35)
	var shoulder := Vector3(bank*run*.417,rise-.62,lip-.18)
	# Raked cheek frame, kept narrow so both directions into the well remain open.
	g.rod("signal_steel",face*sill,face*shoulder,.95)
	g.rod("tower_bronze",face*(sill+Vector3(0,0,.51)),face*(shoulder+Vector3(0,0,.51)),.24)
	_part(g,face,"plant_sill",sill-Vector3.UP*1.07,Vector3(1.49,.37,1.38))
	_part(g,face,"tower_bronze",shoulder+Vector3.UP*.53,Vector3(1.44,.51,1.51))
	var wall := face.translated_local(Vector3(0,0,-inset*.50))
	_court_equipment(g,wall,run,rise,lot.court_use)
	_court_lighting(g,lot,face,inset,run,rise)

func _lower_service_room(g: SET, lot: Parcel, face: Transform3D, at: Vector3,
		size: Vector2, upper: float, finish: String) -> void:
	var plan := lot.lower_room
	var band: Vector2 = LOWER_ROOMS.BANDS[plan[0]]
	var center := float(plan[1])*size.y
	var width: float = plan[2]
	var use: int = plan[3]
	var mouth := Vector2(center-width*.5,center+width*.5)
	var wall := Vector2(-size.y*.5,size.y*.5)
	var depth: float = LOWER_ROOMS.DEPTHS[use]
	_block(g,at,size,FOUNDATION,band.x,finish)
	_block(g,at,size,band.y,upper,finish)
	_build_gallery_wall(g,face,wall,band,mouth,band,size.x,finish,depth)
	_facade(g,face,size.y,-44.0,band.x-.25,lot.type)
	_facade(g,face,size.y,band.y+.23,upper-.52,lot.type)
	_gallery_flank_windows(g,lot,face,wall,band,mouth)
	LOWER_ROOMS.build(g,face.translated_local(Vector3(center,band.x,0)),width,band.y-band.x,use)

func _build_gallery_wall(g: SET, face: Transform3D, span: Vector2, bounds: Vector2,
		aperture: Vector2, band: Vector2, depth: float, finish: String, inset := PODIUM_GALLERIES.DEPTH) -> void:
	var low := maxf(bounds.x,band.x)
	var high := minf(bounds.y,band.y)
	if high<=low:
		_gallery_masonry(g,face,span,bounds,Vector2(-depth,0),finish)
		return
	# The back core and both jambs carry the podium above the recess.
	_gallery_masonry(g,face,span,Vector2(bounds.x,low),Vector2(-depth,0),finish)
	_gallery_masonry(g,face,span,Vector2(high,bounds.y),Vector2(-depth,0),finish)
	_gallery_masonry(g,face,span,Vector2(low,high),Vector2(-depth,-inset),finish)
	for jamb: Vector2 in [Vector2(span.x,aperture.x),Vector2(aperture.y,span.y)]:
		_gallery_masonry(g,face,jamb,Vector2(low,high),Vector2(-inset,0),finish)

static func _gallery_masonry(g: SET, face: Transform3D, span: Vector2, band: Vector2,
		recede: Vector2, finish: String) -> void:
	var size := Vector3(span.y-span.x,band.y-band.x,recede.y-recede.x)
	if size.x>.01 and size.y>.01 and size.z>.01:
		_part(g,face,finish,Vector3(span.x,band.x,recede.x)+size*.5,size)

static func _gallery_flank_windows(g: SET, lot: Parcel, face: Transform3D, span: Vector2,
		bounds: Vector2, aperture: Vector2) -> void:
	for flank: Vector2 in [Vector2(span.x,aperture.x-.31),Vector2(aperture.y+.31,span.y)]:
		var width := flank.y-flank.x
		if width>=3.4:
			var wall := face.translated_local(Vector3((flank.x+flank.y)*.5,0,0))
			_facade(g,wall,width,bounds.x,bounds.y,lot.type)

static func _court_equipment(g: SET, wall: Transform3D, length: float, height: float, use: CourtUse) -> void:
	var landing := height*(.35 if use==CourtUse.COOLING else .52)
	var ledge := length*.67
	var depth := 2.82 if use==CourtUse.TRANSFER else 2.09
	_part(g,wall,"signal_steel",Vector3(0,landing-.23,depth*.50),Vector3(ledge+.13,.52,depth+.23))
	_part(g,wall,"gallery_tread",Vector3(0,landing+.073,depth*.50),Vector3(ledge,.105,depth))
	g.rail(wall*Vector3(-ledge*.495,landing+.12,depth),wall*Vector3(ledge*.495,landing+.12,depth),ceili(ledge/2.10))
	for side: float in [-1.0,1.0]:
		var end := ledge*.49*side
		g.rail(wall*Vector3(end,landing+.12,.12),wall*Vector3(end,landing+.12,depth),1)
		g.rod("chase_steel",wall*Vector3(end,landing-2.41,-.18),wall*Vector3(end,landing-.37,depth*.94),.31)
		_part(g,wall,"tower_bronze",Vector3(end,landing-1.85,.119),Vector3(.42,1.94,.43))
	var window_y := landing+1.52
	var panel := Vector3(0,window_y,.17)
	_part(g,wall,"plant_oxide",panel,Vector3(4.30,2.58,.41))
	for bay in 3:
		var x := (float(bay)-1.0)*1.30
		var glass := "passage_glass_amber" if use==CourtUse.TRANSFER else "passage_glass_ice"
		g.piece(g.pane_mesh,glass,wall*(panel+Vector3(x,.16,.218)),Vector3(1.19,1.42,1.0),wall.basis)
		_part(g,wall,"plant_sill",panel+Vector3(x,1.11,.225),Vector3(1.23,.105,.14))
	var entry := Vector3(ledge*.337,1.35,.19)
	_part(g,wall,"plant_sill",entry,Vector3(1.63,2.73,.28))
	_part(g,wall,"tin_gray",entry+Vector3(0,-.08,.166),Vector3(1.39,2.46,.079))
	_part(g,wall,"service_lens",entry+Vector3(0,1.48,.28),Vector3(1.17,.10,.19))
	for column in (3 if use==CourtUse.COOLING else 2):
		var x := -ledge*.67+float(column)*.79
		var y := height*(.70+float(column)*.055)
		var diameter := .82+float(column)*.17 if use==CourtUse.COOLING else .44+float(column)*.13
		var elbow := Vector3(x,y,.94+float(column)*.28)
		var base := Vector3(x,.31,elbow.z)
		g.rod("chase_steel",wall*base,wall*elbow,diameter)
		g.rod("chase_steel",wall*elbow,wall*Vector3(x,y,-.25),diameter)
		g.globe("plant_oxide",wall*elbow,Vector3.ONE*diameter)
		for clamp_height: float in [1.73,y-.76]:
			var collar := Vector3(x,clamp_height,elbow.z)
			g.rod("plant_sill",wall*(collar-Vector3.UP*.13),wall*(collar+Vector3.UP*.13),diameter+.20)
			g.rod("tower_bronze",wall*Vector3(x,clamp_height,-.21),wall*collar,.24)
	if use==CourtUse.RELAY:
		for tier in 2:
			var rack := Vector3(ledge*.68,.75+float(tier)*2.28,.67)
			_part(g,wall,"signal_steel",rack,Vector3(1.59,1.21,1.54))
			for vent in 4:
				_part(g,wall,"plant_sill",rack+Vector3(0,(float(vent)-1.50)*.22,.798),Vector3(1.22,.09,.113))
			_part(g,wall,"waymark",rack+Vector3(.40,.47,.831),Vector3(.30,.08,.053))
	_part(g,wall,"signal_steel",Vector3(0,window_y+1.93,.236),Vector3(4.04,1.18,.38))
	STREET_SIGNS.place_face(g,wall,Vector3(0,window_y+1.93,.436),Vector2(3.86,1.04),"h",int(use)+roundi(absf(wall.origin.z)))

static func _court_lighting(g: SET, lot: Parcel, face: Transform3D, inset: float, run: float, height: float) -> void:
	var use := lot.court_use
	var fixture: String = COURT_LAMPS[use]
	var ceiling := Vector3(-lot.bank*run*.194,height-.70,inset*.374)
	_part(g,face,"signal_steel",ceiling+Vector3.UP*.217,Vector3(2.76,.43,1.25))
	_part(g,face,fixture,ceiling-Vector3.UP*.061,Vector3(2.47,.124,1.02))
	var source := face*(ceiling-Vector3.UP*.21)
	var into_court := face*Vector3(run*.14,2.81,-inset*.42)
	LIGHTING._wash(g.root,"CourtEquipmentLight",source,into_court,Color("f3c5a1"),
		22.0,18.6,57.0,.88)
	var aim_address := lot.start+run*.50+27.5
	var aim := Vector3(ROUTE.axis(aim_address,true)-lot.bank*5.40,-30.0,-aim_address)
	var tint: Color = COURT_SPILL[use]
	var power := 48.0 if use==CourtUse.COOLING else 38.0
	var light := LIGHTING._wash(g.root,"CourtNeonScatter",source+face.basis.z*.561,aim,tint,power,54.0,43.0,2.95)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 163.0
	light.distance_fade_length = 52.0
	var air := LIGHTING._fog(g.root,"CourtAirPocket",source.lerp(aim,.51)-Vector3.UP*1.16,
		Vector3(25.5,23.4,41.0),.023,Color("c6d1dd"),Color.BLACK,Vector3(.44,.51,.47))
	(air.material as ShaderMaterial).set_shader_parameter(&"world_repeat_z",ROUTE.LOOP_LENGTH)

func _occupied_podium(g: SET, lot: Parcel, at: Vector3, size: Vector2, bounds: Vector2,
		finish: String, upper_display: bool, upper_sign: bool, detail_floor: float, projection: float) -> bool:
	var profile: Vector3 = OCCUPIED_STOREYS[lot.type]
	if profile==Vector3.ZERO:
		return false
	var seed := roundi(lot.start)+int(lot.bank>0.0)*3
	var floor := maxf(profile.x+float(seed%3)*.43,bounds.x+.69)
	if upper_display:
		floor = maxf(floor,16.17)
	var ceiling := minf(floor+profile.y,bounds.y-.93)
	var height := ceiling-floor
	if height<2.32:
		return false
	var along := Vector2(.475,.91) if upper_sign else Vector2(.14+float(seed%3)*.035,.87)
	var mouth := Vector2(-lot.bank*(along.x-.5),-lot.bank*(along.y-.5))*size.y
	var opening := Vector2(minf(mouth.x,mouth.y),maxf(mouth.x,mouth.y))
	var facade := lot.frontage_frame(0,lot.along())
	var inset := profile.z
	var wall_core := Vector2(size.x-inset,size.y)
	_podium_course(g,lot,at,size,Vector2(bounds.x,floor),finish)
	_podium_course(g,lot,at,size,Vector2(ceiling,bounds.y),finish)
	var overlap := .0 if lot.approach_gallery.has_volume() else .045
	_podium_course(g,lot,at+Vector3.RIGHT*lot.bank*inset*.50,wall_core,
		Vector2(floor-overlap,ceiling+overlap),finish)
	_layered_facade(g,facade,size.y,Vector2(bounds.x+.38,floor-.28),lot.type,seed+17,detail_floor,projection)
	_layered_facade(g,facade,size.y,Vector2(ceiling+.31,bounds.y-.72),lot.type,seed+39,detail_floor,projection)
	_podium_corner(g,lot,at,size,Vector2(bounds.x+.38,floor-.29),seed+17)
	_podium_corner(g,lot,at,size,Vector2(ceiling+.34,bounds.y-.80),seed+39)
	for span: Vector2 in [Vector2(-size.y*.437,opening.x),Vector2(opening.y,size.y*.437)]:
		var interval := span.y-span.x
		var center := (span.x+span.y)*.50
		_part(g,facade,finish,Vector3(center,(floor+ceiling)*.50,-inset*.50-.024),
			Vector3(interval+.025,height+.025,inset+.12))
		if interval>3.25:
			var solid := facade.translated_local(Vector3(center,0,0))
			_glass_bays(g,solid,interval*.70,floor+.42,ceiling-.37,
				maxi(1,roundi(interval/4.25)),WINDOW_GROUPS[lot.type],false,.53)
	var frame := facade.translated_local(Vector3((opening.x+opening.y)*.50,floor,0))
	var sector := floori(lot.start/ROUTE.SECTOR_LENGTH)
	var slot := int(lot.along()-float(sector)*ROUTE.SECTOR_LENGTH>35.0)
	_tenant_frontage(g,frame,opening.y-opening.x,height,inset,lot.type,seed,Vector3i(sector,int(lot.bank),slot))
	return true

static func _tenant_frontage(g: SET, frame: Transform3D, width: float, height: float,
		inset: float, kind: int, seed: int, site: Vector3i) -> void:
	# The frontage sits back on the same floor and ceiling volumes as the rest of the podium.
	var public := kind in [STEPPED,ATRIUM,SERVICE]
	var facing: String = ["tin_gray","plant_enamel","signal_steel","tower_limestone","tower_slate","tin_teal"][kind]
	var lintel := "tower_bronze" if public else "plant_sill"
	var cool := kind in [ATRIUM,SERVICE] or (seed%5==0 and kind!=HOTEL)
	var paint := "waymark" if cool else "service_lens"
	var floor_finish := "gallery_tread" if kind==SERVICE else "arcade_paving"
	_part(g,frame,floor_finish,Vector3(0,.051,-inset*.50),Vector3(width+.078,.16,inset-.066))
	_part(g,frame,lintel,Vector3(0,.12,-.137),Vector3(width+.39,.31,.43))
	_part(g,frame,lintel,Vector3(0,height-.12,-.12),Vector3(width+.42,.34,.49))
	for side: float in [-1.0,1.0]:
		var rib := Vector3(side*width*.50,height*.50,-.29)
		_part(g,frame,"tower_slate",rib,Vector3(.44,height-.07,.76))
		_part(g,frame,"plant_sill",rib+Vector3(-side*.189,0,.365),Vector3(.12,height-.14,.13))
	var layout: Array = TENANT_ENTRY_PLANS.get(site,TENANT_BAYS[kind]).duplicate()
	if seed%2==1:
		layout.reverse()
	var left := -width*.50+.27
	var source_x := -width*.22 if seed%2==0 else width*.18
	for bay in layout.size():
		var program: Vector2 = layout[bay]
		var pitch := (width-.54)*program.x
		var center := left+pitch*.50
		var bay_frame := frame.translated_local(Vector3(center,0,0))
		var use := int(program.y)
		if use==TenantBay.LOBBY and pitch>=2.65 and height>=3.06:
			_tenant_lobby(g,bay_frame,pitch,height,inset,cool)
			source_x = center
		else:
			_tenant_bay(g,bay_frame,pitch,height,inset,kind,seed+bay*3,cool,
				use==TenantBay.SHUTTER or pitch<1.78)
		left += pitch
	var route := Vector3(-width*.41,height-.43,-.178)
	var end := Vector3(width*.412,height-.43,-.178)
	g.rod("plant_sill",frame*route,frame*end,.074)
	for t: float in [.09,.37,.69,.93]:
		var feed := route.lerp(end,t)
		_part(g,frame,"chase_steel",feed,Vector3(.176,.097,.135))
	var terminal := route+Vector3.RIGHT*.18
	_part(g,frame,facing,terminal-Vector3.UP*.215,Vector3(.39,.37,.248))
	var drop := terminal-Vector3.UP*(height-.81)
	g.rod("plant_oxide",frame*(terminal-Vector3.UP*.39),frame*drop,.133)
	if public or seed%3==1:
		var source := Vector3(source_x,height-.52,-.41)
		_part(g,frame,"chase_steel",source+Vector3.UP*.086,Vector3(1.13,.212,.42))
		_part(g,frame,paint,source-Vector3.UP*.039,Vector3(.91,.069,.28))
		var tint := Color("8fbfcf") if cool else Color("f6b780")
		var lamp := LIGHTING._wash(g.root,"TenantWorkLight",frame*(source-Vector3.UP*.13),
			frame*Vector3(-source.x*.44,-.56,.28),tint,12.4 if public else 8.8,10.7,57.0,.82)
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 81.0
		lamp.distance_fade_length = 32.0
	if (kind in [ATRIUM,STEPPED,SERVICE,TERRACES] and seed%3==0) or height>5.2:
		var sign := Vector3(width*.16,height-.72,-.46)
		var place := minf(width*.49,4.25)
		_part(g,frame,facing,sign,Vector3(place,.57,.20))
		STREET_SIGNS.place_face(g,frame,sign+Vector3(0,.01,.112),Vector2(place-.12,.48),"s",int(kind)+seed)

static func _tenant_lobby(g: SET, frame: Transform3D, width: float, height: float,
		inset: float, cool: bool) -> void:
	var clear := width-.60
	var room := height-.72
	var jamb := .23 if width<4.0 else .41
	var threshold := -inset+.29
	var hood := Vector3(0,room-.075,-inset*.33)
	var trim := "chase_steel" if cool else "tower_bronze"
	_part(g,frame,"old_sootwall",Vector3(0,height*.50,threshold-.19),Vector3(clear+.19,height,.28))
	_part(g,frame,trim,hood,Vector3(clear+.36,.28,inset*.75))
	_part(g,frame,"plant_sill",hood+Vector3(0,-.135,inset*.339),Vector3(clear+.44,.18,.17))
	_part(g,frame,"waymark" if cool else "service_lens",hood+Vector3(0,-.227,inset*.241),
		Vector3(clear*.54,.080,.22))
	var doors := minf(2.42,clear*.58)
	var door_y := minf(room*.82,2.61)
	var glass := "upper_glass_ice" if cool else "upper_glass_amber"
	_part(g,frame,"plant_sill",Vector3(0,door_y*.51,threshold+.054),
		Vector3(doors+.27,door_y+.22,.211))
	for flank: float in [-1.0,1.0]:
		var x := flank*doors*.25
		g.piece(g.pane_mesh,glass,frame*Vector3(x,door_y*.52,threshold+.169),
			Vector3(doors*.50-.105,door_y-.16,1.0),frame.basis)
		_part(g,frame,"signal_steel",Vector3(flank*.123,door_y*.39,threshold+.198),
			Vector3(.105,.32,.143))
		var jamb_x := flank*(clear*.50-jamb*.50)
		_part(g,frame,trim,Vector3(jamb_x,room*.50,-inset*.415),
			Vector3(jamb,room,inset*.83))
		_part(g,frame,"tower_slate",Vector3(jamb_x,room*.33,-.083),Vector3(jamb+.087,room*.64,.193))
		var wing := (clear-doors)*.50-jamb
		if wing>.39:
			var wing_x := flank*(doors*.50+wing*.50+.085)
			var back := Vector3(wing_x,room*.53,threshold+.135)
			_part(g,frame,trim,back,Vector3(wing+.072,room*.79,.234))
			g.piece(g.pane_mesh,"plant_glass",frame*(back+Vector3.BACK*.126),
				Vector3(wing-.115,room*.70,1.0),frame.basis)
			_part(g,frame,"tower_bronze",back+Vector3(0,-room*.267,.171),
				Vector3(wing,.128,.216))
	var step := Vector3(0,.092,-inset*.67)
	_part(g,frame,"gallery_tread",step,Vector3(clear+.14,.172,inset*.415))
	_part(g,frame,"tower_bronze",step+Vector3(0,-.031,inset*.211),Vector3(clear+.16,.102,.097))

static func _tenant_bay(g: SET, frame: Transform3D, width: float, height: float, inset: float,
		kind: int, seed: int, cool: bool, shuttered: bool) -> void:
	var public := kind in [STEPPED,ATRIUM,SERVICE]
	var room_width := width-.48
	var frame_z := -inset*.58-.14+float(seed%3)*.093
	var head := height-(.85 if public else .63)
	var sill := .74 if public else 1.06+float(seed%3)*.12
	var glass_height := maxf(.82,head-sill)
	var middle := sill+glass_height*.50
	var frame_finish := "plant_sill" if public else "chase_steel"
	var glass := ("upper_glass_ice" if cool else "upper_glass_amber") if seed%5!=3 else "plant_glass"
	if frame.origin.y>4.1 and posmod(seed+floori(frame.origin.y*.31),7) in [1,2]:
		glass = "closed_upper_glass"
	var reveal := -inset*.24-.06
	_part(g,frame,"old_sootwall",Vector3(0,height*.50,(frame_z-inset)*.50),
		Vector3(room_width+.08,height+.071,inset+frame_z+.16))
	_part(g,frame,"tower_limestone",Vector3(width*.50-.073,height*.50,reveal),
		Vector3(.34,height+.04,.57 if public else .79))
	_part(g,frame,"tower_slate",Vector3(0,sill*.50,frame_z+.23),Vector3(room_width,sill,.59))
	_part(g,frame,frame_finish,Vector3(0,sill-.02,frame_z+.37),Vector3(room_width+.16,.096,.42))
	if shuttered:
		# The shuttered bay supplies a dark interval and a service opening below the upper windows.
		_part(g,frame,"tin_gray",Vector3(0,middle,frame_z+.088),Vector3(room_width,glass_height,.22))
		_part(g,frame,"plant_sill",Vector3(0,head-.18,frame_z+.238),Vector3(room_width+.05,.31,.42))
		for handle: float in [-.17,.17]:
			_part(g,frame,"signal_steel",Vector3(room_width*handle,sill+.26,frame_z+.26),Vector3(.25,.07,.10))
	else:
		var panes := clampi(roundi(room_width/(2.02 if public else 1.21)),2,5)
		var pitch := room_width/float(panes)
		for pane in panes:
			var x := -room_width*.50+(float(pane)+.50)*pitch
			g.piece(g.pane_mesh,glass,frame*Vector3(x,middle,frame_z+.145),
				Vector3(pitch-.101,glass_height-.132,1.0),frame.basis)
			_part(g,frame,frame_finish,Vector3(x-pitch*.50,middle,frame_z+.19),Vector3(.10,glass_height,.21))
			if not public and (seed+pane)%4==1:
				_part(g,frame,"tower_bronze",Vector3(x,middle-.14,frame_z+.212),Vector3(pitch-.095,.08,.11))
		_part(g,frame,frame_finish,Vector3(room_width*.50,middle,frame_z+.20),Vector3(.102,glass_height,.238))
		_part(g,frame,frame_finish,Vector3(0,head,frame_z+.19),Vector3(room_width+.15,.17,.29))
	if kind in [HOTEL,TERRACES] and seed%2==0:
		var condenser := Vector3(room_width*.28,.47,-.40)
		_part(g,frame,"plant_oxide",condenser,Vector3(.71,.51,.57))
		_part(g,frame,"chase_steel",condenser+Vector3.BACK*.30,Vector3(.47,.34,.069))
		for slit in 3:
			_part(g,frame,"plant_sill",condenser+Vector3(0,(float(slit)-1.0)*.11,.35),Vector3(.49,.028,.067))
	elif public and seed%3==1:
		_part(g,frame,"tower_bronze",Vector3(-room_width*.24,sill-.27,frame_z+.58),
			Vector3(room_width*.41,.29,.32))
		_part(g,frame,"waymark" if cool else "ad_coral",Vector3(-room_width*.24,sill-.22,frame_z+.76),
			Vector3(room_width*.35,.088,.06))
func _ventilation_gallery(g: SET, lot: Parcel, at: Vector3, size: Vector2, floor: float, roof: float) -> void:
	var backset := PLANT_GALLERY_RECESS
	var mouth := size.y*.50
	var wing := (size.y-mouth)*.50
	var center_x := lot.edge+lot.bank*backset*.50
	var mid := floor+(roof-floor)*.5
	var sector := floori(lot.start/ROUTE.SECTOR_LENGTH)
	var opens_to_side_street := is_equal_approx(float(SIDE_STREETS.get(sector,0.0)),lot.bank)
	var seed := roundi(lot.start)+int(lot.bank>0.0)
	var core := at+Vector3.RIGHT*lot.bank*backset*.50
	_approach_course(g,lot,core,Vector2(size.x-backset,size.y),Vector2(floor,roof),"tower_slate")
	for side: float in [-1.0,1.0]:
		var bearing := Vector3(center_x,0,at.z+side*(mouth+wing)*.50)
		if side>0.0 or opens_to_side_street:
			var cheek := lot.frontage_frame(0.0,-bearing.z)
			VENTILATION_BAYS.build(g,_shell,cheek,Vector2(wing,backset),Vector2(floor,roof),seed+2*int(side<0.0))
		else:
			_block(g,bearing,Vector2(backset,wing),floor,roof,"tower_limestone")
	var frame := lot.frontage_frame(0.0,lot.along())
	var width := mouth-.22
	_part(g,frame,"signal_steel",Vector3(0,floor+.24,-1.94),Vector3(width,.49,4.61))
	_part(g,frame,"plant_sill",Vector3(0,floor+.42,-.22),Vector3(width,.31,.55))
	_part(g,frame,"tower_bronze",Vector3(0,roof-.22,-.36),Vector3(width+.88,.46,.87))
	_part(g,frame,"old_mineralwall",Vector3(0,mid,-4.39),Vector3(width,roof-floor,.32))
	for side: float in [-1.0,1.0]:
		var offset := side*width*.43
		_part(g,frame,"plant_sill",Vector3(offset,mid,-.29),Vector3(.32,roof-floor,.63))
		var motor := Vector3(side*width*.261,floor+2.44,-1.91)
		_part(g,frame,"plant_oxide",motor,Vector3(2.45,3.63,2.02))
		_part(g,frame,"signal_steel",motor+Vector3(.11,-1.93,.14),Vector3(2.72,.25,2.37))
		var rotor := motor+Vector3(0,.38,1.036)
		var flange := frame.basis*Basis(Vector3.RIGHT,PI*.50)
		g.piece(g.drum_mesh,"chase_steel",frame*rotor,Vector3(1.66,.23,1.66),flange)
		g.piece(g.drum_mesh,"black",frame*(rotor+Vector3.BACK*.134),Vector3(1.35,.047,1.35),flange)
		for slat in 6:
			var bar := float(slat)-2.5
			var span := sqrt(1.0-pow(bar/3.21,2.0))*1.34
			_part(g,frame,"plant_sill",rotor+Vector3(0,bar*.197,.176),Vector3(span,.061,.069))
		var crown := Vector3(motor.x,roof-.16,-2.93)
		g.rod("tower_bronze",frame*(motor+Vector3(0,1.79,-1.02)),frame*crown,1.09 if side<0.0 else .78)
		g.rod("plant_oxide",frame*(crown-Vector3.UP*1.33),frame*(crown-Vector3.UP*.98),1.28 if side<0.0 else .97)
		var lamp := Vector3(side*width*.34,roof-1.09,-.42)
		_part(g,frame,"signal_steel",lamp+Vector3.UP*.13,Vector3(1.28,.29,.42))
		_part(g,frame,"service_lens" if side<0.0 else "waymark",lamp,Vector3(1.04,.072,.29))
		LIGHTING._wash(g.root,"VentilationServiceLight",frame*(lamp-Vector3.UP*.09),
			frame*Vector3(motor.x,motor.y+.4,-2.27),Color("f0af7c") if side<0.0 else Color("9bbccf"),
			22.1,16.5,54.0,1.36)
	var walkway_y := floor+5.23
	_part(g,frame,"gallery_tread",Vector3(0,walkway_y,-.72),Vector3(width,.23,1.38))
	_part(g,frame,"signal_steel",Vector3(0,walkway_y-.242,-.57),Vector3(width+.17,.23,.62))
	g.rail(frame*Vector3(-width*.50,walkway_y+.12,-.10),frame*Vector3(width*.50,walkway_y+.12,-.10),
		ceili(width/2.35))
	for post: float in [-.38,0.0,.38]:
		_part(g,frame,"waymark",Vector3(post*width,walkway_y-.26,-.245),Vector3(.87,.069,.081))

func infill(g: SET, first: Parcel, second: Parcel, seed: int, junction: bool,
		covered_transfer := false) -> void:
	var frontage := second.start-first.end-1.2
	if frontage<3.2:
		return
	if junction:
		_junction_tower(g,first,second,frontage,seed,covered_transfer)
		return
	var bank := first.bank
	var edge := bank*(maxf(first.edge*bank,second.edge*bank)+.62+float(seed%3)*.92)
	var y: float = [-3.6,14.9,22.0,32.8][seed%4]
	var depth := 8.2+float(seed%3)*1.36
	var address := (first.end+second.start)*.5
	var at := Vector3(edge+bank*depth*.5,0,-address)
	var base := Vector2(depth,frontage)
	var shop := seed%3==1
	var finish := "tower_limestone" if shop else "tower_slate"
	var upper_base := minf(4.45,y-17.4)
	var face := Transform3D(Basis(Vector3.UP,-bank*PI*.5),Vector3(edge,0,-address))
	_block(g,at,base,DEEP_FOUNDATION,upper_base,finish)
	INFILL_FRONTAGES.build(g,face,Vector2(frontage,depth),Vector2(upper_base,y),finish,
		posmod(seed+1,3),seed)
	_cornice(g,at,base,y,.42)
	var cap := base*Vector2(.71,.79)
	var head := at+Vector3.RIGHT*bank*.62
	_block(g,head,cap,y+.08,y+3.3,"signal_steel")
	_cornice(g,head,cap,y+3.3,.25)
	if shop:
		_glass_bays(g,face,frontage*.79,-27.3,upper_base-1.02,1,"tower_domestic",true,.89)
		_part(g,face,"chase_steel",Vector3(0,minf(-14.8,upper_base-.39),.43),Vector3(frontage*.84,.19,.91))
	else:
		var rail_levels := [-35.4,-25.0,minf(upper_base-.92,-9.38)]
		for level: float in rail_levels:
			_part(g,face,"tower_bronze",Vector3(0,level,.16),Vector3(frontage*.83,1.74,.38))
			for slat in 4:
				_part(g,face,"chase_steel",Vector3(0,level+(float(slat)-1.5)*.345,.38),
					Vector3(frontage*.73,.099,.18))
		g.rod("plant_sill",face*Vector3(-frontage*.34,-39,.144),
		face*Vector3(-frontage*.34,upper_base+.10,.144),.229)

func _junction_tower(g: SET, first: Parcel, second: Parcel, frontage: float, seed: int,
		covered_transfer: bool) -> void:
	var bank := first.bank
	var address := (first.end+second.start)*.50
	var outer_edge := maxf(first.edge*bank,second.edge*bank)+1.14
	var lane_edge := maxf(bank*ROUTE.axis(first.end,true),maxf(bank*ROUTE.axis(address,true),bank*ROUTE.axis(second.start,true)))
	var edge := minf(outer_edge-2.5,lane_edge+11.25+float(seed%4)*.79)
	var rear := outer_edge+7.62
	var depth := rear-edge
	var at := Vector3(bank*(edge+rear)*.50,0,-address)
	var y := 38.0+float(seed%5)*8.5
	var district := floori(first.start/ROUTE.SECTOR_LENGTH)
	var form: Vector2i = JUNCTION_CROWNS.get(Vector2i(district,int(bank)),Vector2i.ZERO)
	var finish := "tower_limestone" if seed%3==0 else "tower_slate"
	var footprint := Vector2(depth,frontage)
	var lower_wall_top := -20.57 if covered_transfer else STREET_LEVEL-1.01
	_block(g,at,footprint,DEEP_FOUNDATION,lower_wall_top,finish)
	# The lower stories step back from the flight lane under a supported overhang.
	var recess := maxf(edge+5.2,outer_edge-.25)
	var soffit := 7.8+float(seed%3)*1.05
	var core := Vector3(bank*(recess+rear)*.50,0,-address)
	var core_foot := lower_wall_top-.06
	_block(g,core,Vector2(rear-recess,frontage),core_foot,soffit+.06,finish)
	var inner := first.frontage_frame(0.0,address)
	inner.origin.x = bank*edge
	var use := INFILL_FRONTAGES.COMMERCIAL if frontage<4.30 and seed%2==1 else posmod(seed,3)
	var shoulder := y if form==Vector2i.ZERO else soffit+15.4+float(district%3)*1.67
	INFILL_FRONTAGES.build(g,inner,Vector2(frontage,depth),Vector2(soffit,shoulder),finish,use,seed)
	if covered_transfer:
		# The podium continues below the link. A recessed core carries the
		# upper block while the gallery occupies the void beside it.
		_block(g,at,footprint+Vector2(.25,0),lower_wall_top-.52,lower_wall_top+.10,"chase_steel")
		# Keep the lintel on the recessed wall so it cannot read as a branch across the tracks.
		var transfer_lintel := Vector3(bank*(recess-.11),-9.91,-address)
		g.box("signal_steel",transfer_lintel,Vector3(.68,.63,frontage*.88))
		var reveal := Transform3D(Basis(Vector3.UP,-bank*PI*.50),core-Vector3.RIGHT*bank*(rear-recess)*.50)
		_glass_bays(g,reveal,frontage*.74,-18.86,-12.21,maxi(1,roundi(frontage/3.0)),"tower_service",true,.70)
	var overhang := Vector3(bank*(edge+recess)*.50,0,-address)
	_block(g,overhang,Vector2(recess-edge+.18,frontage*.855),soffit-.48,soffit+.12,"signal_steel")
	for offset: float in [-.27,.27]:
		var z := -address+frontage*offset
		var bearing := Vector3(recess*bank,soffit-3.24,z)
		var nose := Vector3((edge+1.0)*bank,soffit-.28,z)
		g.box("tower_bronze",bearing+Vector3.RIGHT*bank*.135,Vector3(.54,1.06,.77))
		g.rod("chase_steel",bearing,nose,.58)
		g.box("chase_steel",nose,Vector3(1.3,.56,.91))
	var setback := first.frontage_frame(0.0,address)
	setback.origin.x = recess*bank
	_glass_bays(g,setback,frontage*.76,STREET_CEILING+.31,soffit-1.05,
		clampi(roundi(frontage/2.7),1,5),"tower_service",true,.65)
	_part(g,setback,"tower_bronze",Vector3(0,soffit-1.17,.21),Vector3(frontage*.85,.32,.62))
	_cornice(g,at,footprint,shoulder,.76)
	if form==Vector2i.ZERO:
		var cap := Vector2(depth*(.62 if seed%2==0 else .81),frontage*.75)
		var head := at+Vector3(bank*depth*.105,0,-frontage*.058)
		_block(g,head,cap,y-.12,y+12.2,"signal_steel")
		_cornice(g,head,cap,y+12.2,.51)
	else:
		STAGGERED.build(g,_shell,at,footprint,Vector2(shoulder,float(form.x)),bank,form.y,finish,seed)
	var approach := Transform3D(Basis.IDENTITY,at+Vector3.BACK*frontage*.50)
	var bays := clampi(roundi(depth/4.4),3,6)
	var lower_windows_top := lower_wall_top-.67 if covered_transfer else STREET_LEVEL-1.46
	_glass_bays(g,approach,depth*.82,-26.7,lower_windows_top,bays,"tower_office",true,.71)
	var intake := frontage*.28
	var intake_top := lower_wall_top-.66 if covered_transfer else STREET_LEVEL-2.67
	var path := PackedVector3Array([Vector3(intake,-33.8,-.23),Vector3(intake,-33.8,.65),
		Vector3(intake,intake_top,.65),Vector3(intake,intake_top,-.17)])
	# Lower air intake rises up to the street soffit without crossing the pedestrian cutout.
	for i in range(1,path.size()):
		g.rod("plant_oxide",inner*path[i-1],inner*path[i],.51)

func side_street(g: SET, first: Parcel, second: Parcel, landing: Vector3, sector: int) -> Vector3:
	var bank := first.bank
	var gap := second.start-first.end
	var wall := maxf(first.edge*bank,second.edge*bank)
	if SIDE_CONCOURSES.SITES.has(sector):
		return _angled_concourse(g,first,second,landing,sector,wall)
	var facade := wall+12.1+float(sector%3)*2.8
	var width := gap*.63
	var depth := 13.6+float(sector%3)*2.45
	var offset := -2.16 if sector%2==0 else -1.45
	var inward := Vector3(bank*facade,0,landing.z+offset)
	var at := inward+Vector3.RIGHT*bank*depth*.50
	var frame := Transform3D(Basis(Vector3.UP,-bank*PI*.5),inward)
	var finish := WALLS[posmod(sector+2,WALLS.size())] as String
	var podium := 23.7+float(sector%3)*3.45
	var roof := 52.8+float(sector%5)*7.4
	var base := Vector2(depth,width)
	_block(g,at,base,DEEP_FOUNDATION,STREET_LEVEL,finish)
	_side_street_atrium(g,frame,at,base,podium,finish,sector)
	var depth_in := 2.9
	_block(g,at+Vector3.RIGHT*bank*depth_in*.50,Vector2(depth-depth_in,width),
		STREET_LEVEL,STREET_CEILING,finish)
	var entry_width := 3.46
	var pier := (width-entry_width)*.50
	for side: float in [-1.0,1.0]:
		var support := inward+Vector3(bank*depth_in*.50,0,side*(entry_width+pier)*.50)
		_block(g,support,Vector2(depth_in,pier),STREET_LEVEL,STREET_CEILING,"tower_limestone")
		_part(g,frame,"plant_oxide",Vector3(side*entry_width*.50,STREET_LEVEL+2.12,-.54),Vector3(.29,4.13,.91))
	var access := Vector3(0,STREET_LEVEL+1.52,-2.74)
	_part(g,frame,"signal_steel",access,Vector3(2.78,3.04,.39))
	g.piece(g.pane_mesh,"arcade_glass_amber",frame*(access+Vector3.BACK*.206),Vector3(2.45,2.74,1.0),frame.basis)
	_part(g,frame,"plant_sill",access+Vector3.BACK*.258,Vector3(.11,2.8,.084))
	var lens := Vector3(0,STREET_CEILING-.22,-.72)
	_part(g,frame,"chase_steel",lens+Vector3.UP*.113,Vector3(2.81,.21,.47))
	_part(g,frame,"service_lens",lens,Vector3(2.47,.069,.26))
	LIGHTING._wash(g.root,"SidePassageLight",frame*(lens-Vector3.UP*.09),
		frame*Vector3(.45,STREET_LEVEL+.22,.90),Color("f9ba7c"),18.4,13.1,61.0,1.02)
	_facade(g,frame,width,-37.4,STREET_LEVEL-1.1,SERVICE)
	_cornice(g,at,base,podium,.62)
	_side_street_upper(g,frame,at,base,Vector2(podium,roof),finish,sector)
	var near_end := Transform3D(Basis.IDENTITY,at+Vector3.BACK*width*.50)
	_glass_bays(g,near_end,depth*.71,9.0,podium-.76,3,"tower_domestic",true,.76)
	_side_street_pipes(g,first,second,frame,width,landing)
	_side_street_link(g,first,second,sector)
	var outer := maxf(facade+depth,_rear_edge([first,second],bank))
	var rear := _build_rear_district(g,sector,bank,outer,true)
	var atrium_threshold := frame*Vector3(0,_side_street_floor(sector)+.061,-depth+.20)
	_rear_connection(g,atrium_threshold,rear,outer,bank,sector)
	return frame*Vector3(0,landing.y,-2.41)

func _angled_concourse(g: SET, first: Parcel, second: Parcel, landing: Vector3,
		sector: int, wall: float) -> Vector3:
	var bank := first.bank
	var gate := SIDE_CONCOURSES.survey(Vector2(first.end,second.start),wall,bank,sector)
	var finish: String = WALLS[posmod(sector+2,WALLS.size())]
	SIDE_CONCOURSES.build(g,_shell,gate,sector,finish)
	_side_street_pipes(g,first,second,gate.frame,gate.width,landing)
	var clearance := gate.outer_edge()+float(BACKSTREET.WIDTHS[BACKSTREET.SIDE_STREETS[sector]])*.5+.37
	_side_street_link(g,first,second,sector,clearance)
	var outer := maxf(gate.outer_edge(),_rear_edge([first,second],bank))
	var rear := _build_rear_district(g,sector,bank,outer,true)
	_rear_connection(g,gate.far_landing(),rear,outer,bank,sector)
	return gate.entrance()

static func _side_street_link(g: SET, first: Parcel, second: Parcel, sector: int,
		clear_from := -INF) -> void:
	var bank := first.bank
	var edge := maxf(first.edge*bank,second.edge*bank)
	var inner := edge+5.38
	var outer := minf(first.edge*bank+first.depth,second.edge*bank+second.depth)-3.62
	var use := BACKSTREET.SIDE_STREETS[sector] as int
	if second.approach_gallery.has_volume():
		# Land on a solid jamb beside the recessed machinery, with the approach left open.
		var mouth := second.approach_gallery
		var margin := float(BACKSTREET.WIDTHS[use])*.50+.24
		var outward := maxf(mouth.position.x*bank,mouth.end.x*bank)+margin
		if outward<=outer:
			inner = maxf(inner,outward)
		else:
			inner = edge+margin
			outer = minf(outer,minf(mouth.position.x*bank,mouth.end.x*bank)-margin)
	inner = maxf(inner,clear_from)
	if inner>outer:
		return
	var x := bank*lerpf(inner,outer,.33+float(sector%3)*.13)
	var height := 7.0+float(sector%4)*1.33
	var start := Vector3(x,height,-first.end+.28)
	var end := Vector3(x,height,-second.start-.28)
	BACKSTREET.build(g,start,end,use,sector,false)

static func _side_street_floor(sector: int) -> float:
	return -.91+float(sector%3)*.29

func _side_street_atrium(g: SET, frame: Transform3D, at: Vector3, footprint: Vector2,
		podium: float, finish: String, sector: int) -> void:
	var bottom := _side_street_floor(sector)
	var top := podium-3.42
	var bank: float = SIDE_STREETS[sector]
	var spine := footprint.y*.218
	var jamb := footprint.y*.105
	var opening := footprint.y-spine-jamb
	var center := -bank*(spine-jamb)*.50
	var passage := frame.translated_local(Vector3(center,0,0))
	_block(g,at,footprint,STREET_CEILING,bottom,finish)
	_block(g,at,footprint,top,podium,finish)
	var solid_side := bank*(footprint.y-spine)*.50
	var spine_at := frame*Vector3(solid_side,0,-footprint.x*.50)
	_block(g,spine_at,Vector2(footprint.x,spine),bottom-.06,top+.07,finish)
	# The far cheek is supported by two jambs. The gaps between them expose the next block.
	for setback: float in [.24,.84]:
		var footing := frame*Vector3(-bank*(footprint.y-jamb)*.50,0,-footprint.x*setback)
		_block(g,footing,Vector2(footprint.x*.238,jamb),bottom-.045,top+.10,"tower_limestone")
	var crown_y := top-.32
	for offset: float in [.15,.46,.79]:
		_part(g,passage,"signal_steel",Vector3(0,crown_y,-footprint.x*offset),
			Vector3(opening+.31,.63,.58))
		var cove := Vector3(bank*opening*.32,crown_y-.38,-footprint.x*offset)
		_part(g,passage,"service_lens" if sector%3==0 else "waymark",cove,Vector3(1.38,.075,.23))
	for side: float in [-1.0,1.0]:
		var rib := Vector3(side*opening*.50,(bottom+top)*.50,-footprint.x*.10)
		_part(g,passage,"tower_bronze",rib,Vector3(.29,top-bottom+.24,.57))
		var near := passage*Vector3(side*(opening*.50-.085),bottom+.042,-.17)
		var far := passage*Vector3(side*(opening*.50-.085),bottom+.042,-footprint.x+.17)
		g.rail(near,far,ceili(footprint.x/3.0))
	var fixture := Vector3(bank*opening*.345,top-.56,-footprint.x*.79)
	_part(g,passage,"chase_steel",fixture+Vector3.UP*.29,Vector3(.88,.70,1.41))
	_part(g,passage,"waymark",fixture,Vector3(.62,.106,1.10))
	var lamp := LIGHTING._wash(g.root,"RearAtriumLamp",passage*(fixture-Vector3.UP*.21),
		passage*Vector3(-bank*opening*.30,bottom+.70,-footprint.x-6.30),Color("a5c4de"),27.0,31.0,49.0,1.10)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 119.0
	lamp.distance_fade_length = 41.0
	_part(g,passage,"arcade_paving",Vector3(0,bottom+.026,-footprint.x*.50),
		Vector3(opening+.04,.082,footprint.x-.17))
	var front := Vector3(opening*.50-.08,bottom+.056,-.19)
	g.rail(passage*(front-Vector3.RIGHT*(opening-.16)),passage*front,maxi(2,ceili(opening/2.4)))
	_glass_bays(g,frame,footprint.y*.76,STREET_CEILING+.33,bottom-.47,3,"tower_office",true,.78)
	_glass_bays(g,frame,footprint.y*.81,top+.27,podium-.59,4,"tower_office",true,.88)
	_atrium_service_deck(g,passage,opening,footprint.x,Vector2(bottom,top),sector,bank)

func _side_street_upper(g: SET, frame: Transform3D, at: Vector3, footprint: Vector2,
		levels: Vector2, finish: String, sector: int) -> void:
	var bank: float = SIDE_STREETS[sector]
	var use: int = BACKSTREET.SIDE_STREETS[sector]
	var width := footprint.y
	# Put the upper load over the solid cheek. The other half steps down to the podium roof.
	var crown := footprint*Vector2(.72 if use==BACKSTREET.PLANT else .67,.49)
	var tower := at+Vector3(bank*footprint.x*.13,0,(width-crown.y)*.50-.11)
	var shoulder := lerpf(levels.x,levels.y,.72 if use==BACKSTREET.CONCOURSE else .63)
	_block(g,tower,crown,levels.x-.12,shoulder,finish)
	_cornice(g,tower,crown,shoulder,.63)
	var face := Transform3D(frame.basis,tower-Vector3.RIGHT*bank*crown.x*.50)
	var end := Transform3D(Basis.IDENTITY,tower+Vector3.BACK*crown.y*.50)
	var window_use := SKYLINE.MECHANICAL if use==BACKSTREET.PLANT else SKYLINE.RIBBON
	SKYLINE.build(g,face,crown.y,Vector2(levels.x+.61,shoulder-.75),window_use,sector+41)
	SKYLINE.build(g,end,crown.x,Vector2(levels.x+.61,shoulder-.75),SKYLINE.FINNED,sector+59)
	var slab := crown*Vector2(.79,.82)
	var cap := tower+Vector3.RIGHT*bank*crown.x*.088+Vector3.BACK*crown.y*.06
	_block(g,cap,slab,shoulder-.10,levels.y,finish)
	_cornice(g,cap,slab,levels.y,.63)
	var sill := Transform3D(frame.basis,cap-Vector3.RIGHT*bank*slab.x*.50)
	SKYLINE.build(g,sill,slab.y,Vector2(shoulder+.67,levels.y-1.10),SKYLINE.FINNED,sector+71)
	var yard := at+Vector3(-bank*footprint.x*.14,levels.x+.214,-width*.26)
	g.box("roof_roll",yard,Vector3(footprint.x*.44,.084,width*.43))
	var edge := yard+Vector3.FORWARD*width*.211+Vector3.UP*.042
	g.rail(edge-Vector3.RIGHT*footprint.x*.208,edge+Vector3.RIGHT*footprint.x*.208,3)

static func _atrium_service_deck(g: SET, frame: Transform3D, opening: float, depth: float,
		bounds: Vector2, sector: int, bank: float) -> void:
	var level := lerpf(bounds.x,bounds.y,.66 if sector%2==0 else .71)
	var z := -depth*(.54 if sector%2==0 else .67)
	var width := opening+.64
	var walk_depth := minf(3.12,depth*.263)
	var floor := Vector3(0,level,z)
	_part(g,frame,"signal_steel",floor-Vector3.UP*.242,Vector3(width,.48,walk_depth))
	_part(g,frame,"gallery_tread",floor+Vector3.UP*.023,Vector3(width-.07,.056,walk_depth-.097))
	# Transfer the deck load into the two jambs on the open side of the atrium.
	_part(g,frame,"chase_steel",Vector3(-bank*(opening*.50+.22),level-.62,-depth*.54),
		Vector3(.79,.66,depth*.69))
	for rail: float in [-.45,.45]:
		var guard := floor+Vector3(0,.057,walk_depth*rail)
		var edge := Vector3.RIGHT*(opening*.50-.09)
		g.rail(frame*(guard-edge),frame*(guard+edge),maxi(2,ceili(opening/2.58)))
		var girder := guard-Vector3.UP*.62
		_part(g,frame,"tower_bronze",girder,Vector3(width+.18,.32,.24))
		for side: float in [-1.0,1.0]:
			var toe := girder+Vector3(side*(opening*.50+.12),-1.31,0)
			var neck := girder+Vector3(side*opening*.292,.033,0)
			g.rod("chase_steel",frame*toe,frame*neck,.243)
	for side: float in [-1.0,1.0]:
		var mouth := floor+Vector3(side*(opening*.50-.063),1.34,0)
		_part(g,frame,"plant_sill",mouth,Vector3(.43,2.72,walk_depth*.63))
		_part(g,frame,"signal_steel",mouth-Vector3.RIGHT*side*.244,Vector3(.09,2.32,walk_depth*.48))
		_part(g,frame,"service_lens",mouth+Vector3(-side*.292,1.33,0),Vector3(.116,.13,walk_depth*.53))
		var port := floor+Vector3(side*(opening*.50+.21),-1.56,-walk_depth*.34)
		var bend := floor+Vector3(side*(opening*.31),-1.56,-walk_depth*.34)
		var pin := floor+Vector3(side*(opening*.31),-.36,-walk_depth*.34)
		g.rod("plant_oxide",frame*port,frame*bend,.42)
		g.rod("plant_oxide",frame*bend,frame*pin,.42)
		g.globe("plant_oxide",frame*bend,Vector3.ONE*.43)
		g.rod("plant_sill",frame*(bend+Vector3.UP*.23),frame*(bend+Vector3.UP*.40),.56)
	var light_mount := floor+Vector3(-opening*.13,-.319,walk_depth*.34)
	_part(g,frame,"plant_sill",light_mount,Vector3(1.45,.219,.41))
	_part(g,frame,"waymark",light_mount-Vector3.UP*.114,Vector3(1.11,.077,.26))
	var target := frame*Vector3(opening*.445,bounds.x+.67,z+walk_depth*.33)
	var light := LIGHTING._wash(g.root,"AtriumDeckLamp",frame*(light_mount-Vector3.UP*.168),
		target,Color("aed3e1") if sector%3==2 else Color("e0b58e"),15.8,14.0,56.0,1.20)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 112.0
	light.distance_fade_length = 40.0

static func _side_street_pipes(g: SET, first: Parcel, second: Parcel, frame: Transform3D,
		width: float, landing: Vector3) -> void:
	var bank := first.bank
	for i in 2:
		var y := -18.3-float(i)*6.45
		var at := frame*Vector3(width*(.29 if i==0 else -.26),y,-.44)
		var wall_x := first.edge+first.depth*.44*bank if i==0 else second.edge+second.depth*.51*bank
		var wall_z := -first.end+.46 if i==0 else -second.start-.41
		var elbow := Vector3(wall_x,y,at.z)
		var bearing := Vector3(wall_x,y+2.9+float(i)*1.3,wall_z)
		var diameter := 1.83 if i==0 else 1.21
		g.rod("signal_steel",at,elbow,diameter)
		g.rod("signal_steel",elbow,bearing,diameter)
		g.globe("signal_steel",elbow,Vector3.ONE*diameter)
		var toward := (elbow-at).normalized()
		for join: float in [.16,.59,.91]:
			var fastener := at.lerp(elbow,join)
			g.rod("plant_sill",fastener-toward*.17,fastener+toward*.17,diameter+.27)
		var stanchion := landing.lerp(frame*Vector3(0,landing.y,-2.41),.64)
		g.rod("chase_steel",bearing,bearing+Vector3.UP*2.81,.41)
		g.rod("tower_bronze",bearing+Vector3.UP*2.81,elbow,.31)
		g.box("plant_sill",elbow+Vector3.UP*.29,Vector3(.70,.53,.72))
		g.box("waymark",elbow+Vector3.UP*.59,Vector3(.33,.11,.34))
		g.rod("chase_steel",stanchion+Vector3.DOWN*.16,at.lerp(elbow,.35)+Vector3.UP*diameter*.44,.32)

func backdrop(g: SET, sector: int, bank: float, near_plots: Array[Parcel]) -> void:
	_build_rear_district(g,sector,bank,_rear_edge(near_plots,bank),false)

static func _rear_edge(plots: Array[Parcel], bank: float) -> float:
	var outer := -INF
	for lot in plots:
		outer = maxf(outer,lot.edge*bank+lot.depth)
	return outer

func _build_rear_district(g: SET, sector: int, bank: float, outer: float, side_street: bool) -> Vector3:
	var address := sector*ROUTE.SECTOR_LENGTH
	var passage := Vector2(bank*(outer+29.5),4.2+float(sector%4)*2.18)
	var inner_plots: Array[Rect2] = []
	var upper_footings: Array[Rect2] = []
	for row in 2:
		for slot in 2:
			var seed := sector*19+row*31+slot*11+int(bank)*3
			var start := (3.6 if slot==0 else 40.8)+float(posmod(seed,5))*.81+float(row)*2.2
			var end := (31.9 if slot==0 else 68.8)+float(posmod(seed,7)-3)*.56+float(row)*.92
			var inset := outer+12.5+float(posmod(seed,9))*.78+float(row)*49.5
			var depth := 23.0+float(posmod(seed*3,11))*.91
			if row==1:
				# Break the alignment with the first lane so that the branch
				# turns around a second building instead of ending in a gap.
				var shift := 7.8+float(sector%4)*.94
				if posmod(sector+int(bank>0.0),3)==0:
					shift *= -1.0
				start = clampf(start+shift,1.35,65.0)
				end = clampf(end+shift,28.0,70.45)
				inset += -2.6+float(posmod(sector+slot*3,6))*1.35
				depth += 2.07 if slot==0 else -1.89
			# X is measured outwards from the flight lane. Y is the address along the circuit.
			var plot := Rect2(inset,address+start,depth,end-start)
			var profile := [STEPPED,SERVICE,HOTEL,TERRACES][posmod(sector+row*2+slot*3+int(bank>0.0),4)] as int
			var roof := 82.0+float(posmod(seed*17,84))+float(row)*46.0
			var works := (row==1 or not side_street) and posmod(seed,4) in [0,1]
			var twins := row==1 and posmod(seed+sector,5) in [1,4]
			var gallery := -1 if row!=0 else int(REAR_GALLERIES.SITES.get(Vector3i(sector,int(bank),slot),-1))
			var first_tier := _rear_tower(g,plot,bank,roof,profile,works,twins,seed,gallery)
			if row==0:
				inner_plots.append(plot)
				upper_footings.append(first_tier)
				if side_street:
					_rear_door(g,passage,-(plot.end.y if slot==0 else plot.position.y),slot==0)
	var link: Vector2i = BACKSTREET.REAR_LINKS.get(sector,Vector2i.ZERO)
	if is_equal_approx(bank,float(link.x)):
		_rear_tier_link(g,upper_footings,bank,sector,link.y)
	if not side_street:
		return Vector3.INF
	var near: float = inner_plots[0].end.y
	var far: float = inner_plots[1].position.y
	_rear_walkway(g,passage,far,near,bank)
	return Vector3(passage.x-bank*1.14,passage.y+.031,-(near+far)*.50)

static func _rear_tier_link(g: SET, footings: Array[Rect2], bank: float, sector: int, use: int) -> void:
	var shared_front := maxf(footings[0].position.x,footings[1].position.x)+2.75
	var shared_back := minf(footings[0].end.x,footings[1].end.x)-2.75
	var x := bank*lerpf(shared_front,shared_back,.33 if sector%2==0 else .49)
	var height := 33.4+float(sector%3)*.62
	var start := Vector3(x,height,-footings[0].end.y+.25)
	var end := Vector3(x,height,-footings[1].position.y-.25)
	BACKSTREET.build(g,start,end,use,sector,true)

func _rear_tower(g: SET, plot: Rect2, bank: float, roof: float, profile: int,
		works: bool, twins: bool, seed: int, gallery: int) -> Rect2:
	var at := Vector3(bank*plot.get_center().x,0,-plot.get_center().y)
	var base := plot.size
	var finish := WALLS[profile] as String
	var podium := 19.3+float(posmod(int(roof),13))
	var face := Transform3D(Basis(Vector3.UP,-bank*PI*.50),at-Vector3.RIGHT*bank*base.x*.50)
	var arrival := Transform3D(Basis.IDENTITY,at+Vector3.BACK*base.y*.50)
	var kind := SKYLINE_STYLES[profile] as int
	if gallery>=0:
		REAR_GALLERIES.build(g,_shell,at,base,bank,Vector2(DEEP_FOUNDATION,podium),finish,gallery,seed)
	elif works:
		_rear_service_podium(g,at,base,podium,bank,finish)
		SKYLINE.build(g,arrival,base.x,Vector2(-35.0,podium-1.62),SKYLINE.MECHANICAL,seed+7)
	else:
		_block(g,at,base,DEEP_FOUNDATION,podium,finish)
		SKYLINE.build(g,face,base.y,Vector2(-38.0,podium-1.62),kind,seed)
		SKYLINE.build(g,arrival,base.x,Vector2(-36.0,podium-1.62),kind,seed+7)
		_part(g,face,"tower_bronze",Vector3(0,-7.07,.24),Vector3(base.y*.89,1.03,.58))
	_cornice(g,at,base,podium,.79)
	if twins:
		_rear_twin_spires(g,at,base,bank,Vector2(podium,roof),finish,seed)
		return Rect2()
	var footings := Rect2()
	var level := podium
	for stage: Vector4 in PROFILE[profile]:
		var height := (roof-podium)*stage.x
		var size := base*Vector2(stage.y,stage.z)
		var shoulder := at+Vector3(bank*base.x*(1.0-stage.y)*.245,0,base.y*stage.w)
		if level==podium:
			footings = Rect2(Vector2(shoulder.x*bank,-shoulder.z)-size*.50,size)
		_block(g,shoulder,size,level-.075,level+height,finish)
		var ledge := Transform3D(face.basis,shoulder-Vector3.RIGHT*bank*size.x*.50)
		var end := Transform3D(Basis.IDENTITY,shoulder+Vector3.BACK*size.y*.50)
		var stories := Vector2(level+.74,level+height-.95)
		SKYLINE.build(g,ledge,size.y,stories,kind,seed)
		SKYLINE.build(g,end,size.x,stories,kind,seed+7)
		_cornice(g,shoulder,size,level+height,.46)
		level += height
	return footings

func _rear_service_podium(g: SET, at: Vector3, size: Vector2, podium: float,
		bank: float, finish: String) -> void:
	var intake_floor := -24.2
	var intake_top := 12.8
	var recess := size.x*.27
	var piers := size.y*.242
	_block(g,at,size,DEEP_FOUNDATION,intake_floor,finish)
	_block(g,at,size,intake_top,podium,finish)
	_block(g,at+Vector3.RIGHT*bank*recess*.5,Vector2(size.x-recess,size.y),
		intake_floor-.03,intake_top+.03,"tower_slate")
	for side: float in [-1.0,1.0]:
		var bearing := at+Vector3(-bank*(size.x-recess)*.5,0,side*(size.y-piers)*.5)
		_block(g,bearing,Vector2(recess+.22,piers),intake_floor-.03,intake_top+.07,finish)
		var outward := bearing+Vector3.RIGHT*(-bank*recess*.50)
		g.box("tower_bronze",Vector3(outward.x,-5.62,bearing.z),Vector3(.64,35.8,piers*.46))
	var reveal := at-Vector3.RIGHT*bank*(size.x*.5-recess)
	var face := Transform3D(Basis(Vector3.UP,-bank*PI*.5),reveal)
	# The air intakes sit behind the load-bearing piers, with visible horizontal returns.
	_glass_bays(g,face,size.y*.43,-20.6,-12.1,3,"tower_service",true,.63)
	for level: float in [-8.8,6.9]:
		_part(g,face,"signal_steel",Vector3(0,level,.57),Vector3(size.y*.53,1.51,1.09))
		_part(g,face,"plant_oxide",Vector3(0,level-.96,.79),Vector3(size.y*.50,.38,.59))
		_part(g,face,"waymark",Vector3(size.y*.159,level,1.15),Vector3(1.2,.10,.081))

func _rear_twin_spires(g: SET, at: Vector3, base: Vector2, bank: float,
		levels: Vector2, finish: String, seed: int) -> void:
	var foot := levels.x
	var rise := levels.y-foot
	for side: float in [-1.0,1.0]:
		var center := at+Vector3(bank*base.x*(.02 if side<0.0 else .15),0,side*base.y*.234)
		var width := base*Vector2(.66 if side<0.0 else .57,.334)
		var shoulder := foot+rise*(.71 if side<0.0 else .55)
		var top := foot+rise*(1.0 if side<0.0 else .79)
		_block(g,center,width,foot-.06,shoulder,finish)
		_cornice(g,center,width,shoulder,.56)
		var face := Transform3D(Basis(Vector3.UP,-bank*PI*.5),center-Vector3.RIGHT*bank*width.x*.5)
		var end := Transform3D(Basis.IDENTITY,center+Vector3.BACK*width.y*.50)
		var stories := Vector2(foot+1.11,shoulder-1.3)
		SKYLINE.build(g,face,width.y,stories,SKYLINE.FINNED,seed)
		SKYLINE.build(g,end,width.x,stories,SKYLINE.RIBBON,seed+7)
		var crown := width*Vector2(.69,.83)
		var cap := center+Vector3(bank*width.x*.07,0,side*width.y*.042)
		_block(g,cap,crown,shoulder-.06,top,"tower_bronze")
		_cornice(g,cap,crown,top,.54)

static func _rear_door(g: SET, passage: Vector2, z: float, faces_back: bool) -> void:
	var frame := Transform3D(Basis(Vector3.UP,PI if faces_back else 0.0),Vector3(passage.x,passage.y,z))
	_part(g,frame,"tower_bronze",Vector3(0,1.45,.18),Vector3(3.01,2.90,.48))
	_part(g,frame,"plant_sill",Vector3(0,1.39,.43),Vector3(2.60,2.73,.24))
	_part(g,frame,"waymark",Vector3(0,2.99,.512),Vector3(1.95,.13,.28))

static func _rear_walkway(g: SET, passage: Vector2, start: float, end: float, bank: float) -> void:
	var middle := Vector3(passage.x,passage.y,-(start+end)*.50)
	var half := (start-end)*.50
	g.box("chase_steel",middle-Vector3.UP*.23,Vector3(2.93,.46,(start-end)+.56))
	g.box("arcade_paving",middle+Vector3.UP*.014,Vector3(2.73,.038,start-end))
	for side: float in [-1.0,1.0]:
		var edge := middle+Vector3.RIGHT*side*1.34
		var a := edge+Vector3.FORWARD*half
		var b := edge+Vector3.BACK*half
		var bays := ceili((start-end)/2.3)
		if side==-bank:
			g.rail(a,edge+Vector3.FORWARD*1.29,maxi(1,bays/2))
			g.rail(edge+Vector3.BACK*1.29,b,maxi(1,bays/2))
		else:
			g.rail(a,b,bays)
		g.rod("tower_bronze",a-Vector3.UP*1.55,b-Vector3.UP*1.55,.18)
		for i in bays:
			var p := a.lerp(b,float(i)/bays)
			var q := a.lerp(b,float(i+1)/bays)
			g.rod("chase_steel",p-Vector3.UP*.36,q-Vector3.UP*1.55,.17)
			g.rod("chase_steel",p-Vector3.UP*1.55,q-Vector3.UP*.36,.17)
		g.rod("chase_steel",a-Vector3.UP*2.72+Vector3.FORWARD*.19,a.lerp(b,.28)-Vector3.UP*.41,.24)
		g.rod("chase_steel",b-Vector3.UP*2.72+Vector3.BACK*.19,b.lerp(a,.28)-Vector3.UP*.41,.24)
	var fixture := middle+Vector3(1.35,2.35,-half*.43)
	g.rod("plant_sill",fixture-Vector3.UP*2.36,fixture,.19)
	g.box("signal_steel",fixture+Vector3(-.25,.03,0),Vector3(.75,.17,.35))
	g.box("service_lens",fixture+Vector3(-.25,-.085,0),Vector3(.51,.084,.22))
	LIGHTING._wash(g.root,"RearWalkwayLamp",fixture+Vector3(-.25,-.18,0),
		middle+Vector3(-1.1,-.57,half*.48),Color("f5be8d"),10.0,13.1,45.0,.74)

func _rear_connection(g: SET, from: Vector3, to: Vector3, outer: float, bank: float, sector: int) -> void:
	var middle := Vector3(bank*(outer+8.44),lerpf(from.y,to.y,.492),to.z)
	_rear_stair(g,from,middle-Vector3.RIGHT*bank*1.29,2.34)
	_rear_stair(g,middle+Vector3.RIGHT*bank*1.29,to,2.34)
	g.box("gallery_tread",middle-Vector3.UP*.16,Vector3(3.05,.33,2.43))
	var shaft := Vector3(middle.x,0,middle.z)
	_block(g,shaft,Vector2(2.68,2.35),DEEP_FOUNDATION,middle.y-.30,"tower_slate")
	_block(g,shaft,Vector2(2.93,2.51),middle.y-5.4,middle.y-4.91,"tower_bronze")
	_block(g,shaft,Vector2(2.84,2.44),middle.y-17.9,middle.y-17.28,"tower_bronze")
	var face := Transform3D(Basis(Vector3.UP,-bank*PI*.5),middle-Vector3.RIGHT*bank*1.34)
	_part(g,face,"signal_steel",Vector3(.21,-2.59,.11),Vector3(1.64,3.15,.31))
	for vane in 5:
		var y := -3.57+float(vane)*.43
		_part(g,face,"plant_sill",Vector3(.21,y,.317),Vector3(1.49,.104,.19))
	var near := middle+Vector3.BACK*1.166
	g.rail(near-Vector3.RIGHT*1.43,near+Vector3.RIGHT*1.43,2)
	var far := middle+Vector3.FORWARD*1.166
	g.rail(far-Vector3.RIGHT*1.43,far+Vector3.RIGHT*1.43,2)
	var cap := far+Vector3.UP*2.20
	g.rod("tower_bronze",far,cap,.159)
	g.box("chase_steel",cap+Vector3.BACK*.18,Vector3(.39,.22,.61))
	g.box("service_lens",cap+Vector3(0,-.129,.216),Vector3(.31,.062,.42))
	var tint := Color("ffc584") if sector%2==1 else Color("9fc8df")
	var light := LIGHTING._wash(g.root,"RearLandingLamp",cap+Vector3(0,-.20,.19),from.lerp(middle,.80),
		tint,10.8,14.5,41.0,.90)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 102.0
	light.distance_fade_length = 34.0

static func _rear_stair(g: SET, from: Vector3, to: Vector3, width: float) -> void:
	var rise := to.y-from.y
	var direction := Vector3(to.x-from.x,0,to.z-from.z)
	var length := direction.length()
	var horizontal := Basis.looking_at(direction.normalized(),Vector3.UP,true)
	var frame := Transform3D(horizontal,from)
	var treads := maxi(1,ceili(rise/.184))
	var pitch := length/float(treads)
	var stride := rise/float(treads)
	var slab := .25+stride
	for tread in treads:
		var front := Vector3(0,(float(tread)+1.0)*stride,(float(tread)+.5)*pitch)
		_part(g,frame,"gallery_tread",front-Vector3.UP*slab*.50,Vector3(width,slab,pitch+.013))
		if tread%3==0:
			var edge := front-Vector3.BACK*(pitch*.50-.05)
			_part(g,frame,"plant_sill",edge+Vector3.UP*.011,Vector3(width-.15,.027,.10))
	var rise_along := to-from
	for side: float in [-1.0,1.0]:
		var rim := horizontal.x*side*(width*.50-.054)
		var rail_a := from+rim+Vector3.UP*.032
		var rail_b := to+rim+Vector3.UP*.032
		g.rail(rail_a,rail_b,maxi(2,roundi(length/2.59)))
		var beam := (rail_a+rail_b)*.50-Vector3.UP*.54
		g.piece(g.box_mesh,"tower_bronze",beam,Vector3(.25,.62,rise_along.length()+.44),
			Basis.looking_at(rise_along.normalized(),Vector3.UP,true))
		g.rod("chase_steel",rail_a-Vector3.UP*.83,rail_b-Vector3.UP*.83,.21)

func _lower_wings(g: SET, lot: Parcel) -> void:
	var footprint := lot.frontage()
	if lot.type==STEPPED:
		for flank: float in [-.338,.298]:
			if lot.lower_court!=Vector4.ZERO and flank>0.0:
				continue
			var at := Vector3(lot.edge-lot.bank*.49,0,-lot.along()+footprint*flank)
			var size := Vector2(3.28,footprint*.154)
			var high := STREET_LEVEL-(1.21 if flank>0.0 else 2.75)
			_block(g,at,size,-76.0,high,"tower_limestone")
			_cornice(g,at,size,high,.59)
			var lip := at-Vector3.RIGHT*lot.bank*size.x*.50
			var frame := Transform3D(Basis(Vector3.UP,-lot.bank*PI*.5),lip)
			_glass_bays(g,frame,size.y*.72,-22.0,high-2.8,1,"tower_vertical",true)
	else:
		var along_at := lot.along()+footprint*(.105 if lot.type==HOTEL else -.114)
		var at := Vector3(lot.edge-lot.bank*.35,0,-along_at)
		var size := Vector2(3.10,footprint*(.47 if lot.type==HOTEL else .64))
		var high := STREET_LEVEL-1.22
		_block(g,at,size,-76.0,high,WALLS[lot.type])
		_cornice(g,at,size,high,.67)
		var edge := at-Vector3.RIGHT*lot.bank*size.x*.5
		var frame := Transform3D(Basis(Vector3.UP,-lot.bank*PI*.5),edge)
		_glass_bays(g,frame,size.y*.86,-26.0,high-1.7,4,"tower_domestic",true)

func _block(g: SET, at: Vector3, dim: Vector2, low: float, high: float, finish: String) -> void:
	g.piece(_shell,finish,Vector3(at.x,(low+high)*.50,at.z),Vector3(dim.x,high-low,dim.y))

func _cornice(g: SET, at: Vector3, dim: Vector2, y: float, height: float) -> void:
	_block(g,at,dim+Vector2.ONE*.82,y-height,y+.036,"tower_bronze")
	_block(g,at,dim+Vector2.ONE*.98,y+.042,y+.184,"roof_roll")

static func _layered_facade(g: SET, frame: Transform3D, extent: float, bounds: Vector2,
		use: int, seed: int, start: float, projection := 1.0) -> void:
	var low := maxf(bounds.x,start)
	var high := minf(bounds.y,46.8)
	if high-low<2.87:
		_facade(g,frame,extent,bounds.x,bounds.y,use)
		return
	_facade(g,frame,extent,bounds.x,low-.21,use)
	var shallow := Transform3D(frame.basis.scaled_local(Vector3(1.0,1.0,projection)),frame.origin)
	RELIEF.build(g,shallow,extent,Vector2(low,high),RELIEF_STYLES[use],seed)
	_facade(g,frame,extent,high+.21,bounds.y,use)

static func _inner_corner(g: SET, at: Vector3, size: Vector2, bank: float, bounds: Vector2,
		use: int, seed: int, practical := false) -> void:
	var stories := Vector2(bounds.x,minf(bounds.y,46.8))
	if stories.y-stories.x<3.4:
		return
	var end_of_side := at+Vector3(-bank*size.x*.50,0,size.y*.436)
	var end_of_front := at+Vector3(-bank*size.x*.436,0,size.y*.50)
	var width := end_of_side.distance_to(end_of_front)-.20
	if width<1.78:
		return
	var outward := Vector3(-bank*size.y,0,size.x).normalized()
	var frame := Transform3D(Basis.looking_at(outward,Vector3.UP,true),(end_of_side+end_of_front)*.50)
	RELIEF.corner(g,frame,width,stories,RELIEF_STYLES[use],seed,practical)

static func _podium_corner(g: SET, lot: Parcel, at: Vector3, size: Vector2, bounds: Vector2, seed: int) -> void:
	# A separate balcony volume takes the inner corner on the curved podiums.
	if lot.type==ROTUNDA:
		return
	var stories := Vector2(maxf(bounds.x,STREET_CEILING+.55),bounds.y)
	var practical := stories.x<8.0 and stories.y-stories.x>4.3 and seed%4==2
	_inner_corner(g,at,size,lot.bank,stories,lot.type,seed,practical)

static func _facade(g: SET, frame: Transform3D, extent: float, low: float, high: float, use: int) -> void:
	if high-low<2.20:
		return
	var clear := extent*.849
	var bay_width := [4.34,3.71,5.6,3.37,4.15,4.86][use] as float
	var bands := clampi(roundi(clear/bay_width),3,11)
	if use==SERVICE:
		for flank: float in [-.29,.28]:
			var bay := frame.translated_local(Vector3(clear*flank,0,0))
			_glass_bays(g,bay,clear*.26,low+1.38,high-1.01,2,"tower_service",true,.44)
		var support := Vector3(0,(low+high)*.50,.23)
		_part(g,frame,"signal_steel",support,Vector3(clear*.214,high-low,.54))
		_part(g,frame,"plant_sill",support+Vector3.BACK*.334,Vector3(.122,high-low-.31,.109))
	else:
		var coverage := [.47,.71,.40,.61,.44,.78][use] as float
		_glass_bays(g,frame,clear,low,high,bands,WINDOW_GROUPS[use],true,coverage)
	var pilaster := .52 if use in [STEPPED,ATRIUM] else .35
	for side: float in [-1.0,1.0]:
		var spine := side*(clear*.50+.39)
		_part(g,frame,WALLS[use],Vector3(spine,(low+high)*.50,.253),Vector3(pilaster+.34,high-low,.73))
		_part(g,frame,"tower_bronze",Vector3(spine,(low+high)*.50,.647),Vector3(.175,high-low-.06,.108))
	if use in [HOTEL,TERRACES] and high-low>11.0:
		var sill := lerpf(low,high,.39 if use==HOTEL else .63)
		_part(g,frame,"tower_bronze",Vector3(clear*.08,sill,.33),Vector3(clear*.80,.33,.89))
		_part(g,frame,"plant_sill",Vector3(clear*.08,sill+.18,.42),Vector3(clear*.80,.061,.76))
	elif use==STEPPED and high-low>24.0:
		var binding := lerpf(low,high,.46)
		_part(g,frame,"tower_limestone",Vector3(0,binding,.214),Vector3(clear+.67,1.22,.58))
		_part(g,frame,"tower_bronze",Vector3(0,binding+.54,.519),Vector3(clear+.78,.198,.091))

static func _glass_bays(g: SET, frame: Transform3D, width: float, low: float, high: float,
		bays: int, glass: String, trim: bool, coverage := .71) -> void:
	var pitch := width/float(bays)
	var height := high-low
	var center := (high+low)*.5
	for bay in bays:
		var x := (float(bay)+.50-float(bays)*.50)*pitch
		var inset := clampf(pitch*coverage-.14,.69,3.37)
		_part(g,frame,"black",Vector3(x,center,.058),Vector3(inset+.24,height,.123))
		g.piece(g.pane_mesh,glass,frame*Vector3(x,center,.128),Vector3(inset,height-.168,1.0),frame.basis)
		if trim:
			var rib := x+inset*.50+.09
			_part(g,frame,"tower_bronze",Vector3(rib,center,.207),Vector3(.176,height,.401))
			_part(g,frame,"plant_sill",Vector3(x,low+.10,.199),Vector3(inset+.08,.197,.388))
			_part(g,frame,"plant_sill",Vector3(x,high-.12,.244),Vector3(inset+.16,.232,.489))

static func _arch(g: SET, frame: Transform3D, width: float, height: float) -> void:
	var shoulder := height*.56
	var span := width*.5
	var segments := 9
	for bay in segments:
		var x := lerpf(-span,span,(float(bay)+.5)/float(segments))
		var top := shoulder+(height-shoulder)*sqrt(maxf(0.0,1.0-pow(x/span,2.0)))
		var size := Vector3(width/float(segments)-.125,top-.94,1.0)
		_part(g,frame,"chase_steel",Vector3(x,top*.50,.230),Vector3(size.x+.09,top,.45))
		g.piece(g.pane_mesh,"tower_atrium",frame*Vector3(x,top*.50,.467),size,frame.basis)
		_part(g,frame,"tower_bronze",Vector3(x-width/float(segments)*.50,top*.50,.494),Vector3(.24,top,.462))
	for story in range(1,ceili(height/ATRIUM_STORY)):
		var level := float(story)*ATRIUM_STORY
		var rise := maxf(0.0,(level-shoulder)/(height-shoulder))
		var transom := width*sqrt(maxf(0.0,1.0-rise*rise))
		_part(g,frame,"chase_steel",Vector3(0,level,.495),Vector3(transom,.16,.46))
	for radius: float in [1.0,.923]:
		var left := frame*Vector3(-span*radius,shoulder,.701)
		g.rod("tower_bronze",left,left-Vector3.UP*(shoulder-.13),.34)
		for segment in range(1,15):
			var phase := PI*float(segment)/14.0
			var next := frame*Vector3(-span*radius*cos(phase),shoulder+(height-shoulder)*radius*sin(phase),.701)
			g.rod("tower_bronze",left,next,.34 if radius==1.0 else .25)
			left = next
		g.rod("tower_bronze",left,left-Vector3.UP*(shoulder-.13),.34)
	_part(g,frame,"plant_sill",Vector3(0,.34,.47),Vector3(width+.73,.61,.96))
	_part(g,frame,"tower_bronze",Vector3(0,shoulder+.12,.54),Vector3(width*.95,.26,.56))

static func _rotunda_podium_skin(g: SET, lot: Parcel, frame: Transform3D, bounds: Vector2, seed: int) -> void:
	var half := lot.frontage()*.436
	var drum := lot.bank*lot.frontage()*.245
	var open_bays := [Vector2(-half,drum-4.46),Vector2(drum+4.46,half)]
	for span: Vector2 in open_bays:
		var width := span.y-span.x
		if width<3.5:
			continue
		var wall := frame.translated_local(Vector3((span.x+span.y)*.50,0,0))
		_layered_facade(g,wall,width,bounds,lot.type,seed,.33,.55)

func _corner_tower(g: SET, lot: Parcel) -> void:
	var radius := 5.20
	var foot := Vector3(lot.edge+lot.bank*3.85,STREET_CEILING+.09,-lot.along()+lot.frontage()*.245)
	var length := 22.0-foot.y
	var center := foot+Vector3.UP*length*.50
	g.piece(_cylinder,"tower_slate",center,Vector3(radius*2.0,length,radius*2.0))
	for y: float in [.34,8.4,17.9,length-.15]:
		g.piece(_cylinder,"tower_bronze",foot+Vector3.UP*y,Vector3(2.0*radius+.37,.59,2.0*radius+.37))
	for section in 16:
		var angle := TAU*(float(section)+.5)/16.0
		var normal := Vector3(sin(angle),0,cos(angle))
		if normal.x*lot.bank>.14:
			continue
		var mount := Transform3D(Basis(Vector3.UP,angle),foot+normal*(radius*cos(PI/16.0)+.004))
		RELIEF.rotunda_bay(g,mount,1.79,length,posmod(section+roundi(lot.start),9))
	g.piece(_cylinder,"tower_bronze",foot+Vector3.UP*(length+.71),Vector3(8.2,1.52,8.2))
	g.piece(_cylinder,"roof_roll",foot+Vector3.UP*(length+1.55),Vector3(7.43,.23,7.43))

static func _service_pipes(g: SET, frame: Transform3D, width: float) -> void:
	for i in 2:
		var x := width*(.32+float(i)*.052)
		var low := frame*Vector3(x,STREET_CEILING+.48,.72+float(i)*.13)
		var cap := frame*Vector3(x,15.2-float(i)*2.3,.72+float(i)*.13)
		g.rod("tower_bronze",low,cap,.56 if i==0 else .38)
		g.rod("plant_oxide",cap,cap+Vector3.UP*.25-frame.basis.z*.91,.56 if i==0 else .38)
		for y: float in [-1.5,5.6,10.5]:
			_part(g,frame,"signal_steel",Vector3(x,y,.423),Vector3(.77,.303,1.13))

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, dim: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,dim,frame.basis)

static func _chamfered_shell() -> ArrayMesh:
	var outline := PackedVector2Array([
		Vector2(-.436,-.5),Vector2(.436,-.5),Vector2(.50,-.436),Vector2(.50,.436),
		Vector2(.436,.50),Vector2(-.436,.50),Vector2(-.50,.436),Vector2(-.50,-.436),
	])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stops := [0.0,.092,.908,1.0]
	for face in outline.size():
		var a := outline[face]
		var b := outline[(face+1)%outline.size()]
		var normal := Vector3(b.y-a.y,0,a.x-b.x).normalized()
		for u in 3:
			for v in 3:
				for corner: Vector2i in [Vector2i(0,0),Vector2i(1,1),Vector2i(0,1),
						Vector2i(0,0),Vector2i(1,0),Vector2i(1,1)]:
					var us := stops[u+corner.x] as float
					var ys := stops[v+corner.y] as float
					var p := a.lerp(b,us)
					var shade := (.81 if us==0.0 or us==1.0 else 1.0)*(.71 if ys==0.0 else (.88 if ys==1.0 else 1.0))
					surface.set_normal(normal)
					surface.set_color(Color(shade,shade,shade,1.0))
					surface.set_uv(Vector2(us,ys))
					surface.add_vertex(Vector3(p.x,ys-.5,p.y))
	for side: float in [-1.0,1.0]:
		for face in outline.size():
			var b := outline[face]
			var c := outline[(face+1)%outline.size()]
			for point: Vector2 in [Vector2.ZERO,b,c] if side>0.0 else [Vector2.ZERO,c,b]:
				surface.set_normal(Vector3.UP*side)
				surface.set_color(Color(.88,.88,.88,1.0))
				surface.set_uv(point+Vector2.ONE*.5)
				surface.add_vertex(Vector3(point.x,.5*side,point.y))
	return surface.commit()
