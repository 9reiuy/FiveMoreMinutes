extends RefCounted

const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const ADS := preload("res://scripts/preview/prologue_08_taxi/taxi_billboards.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const FINISH := preload("res://scripts/levels/chapter_01/air_chase/chase_finishes.gd")
const FREIGHT := preload("res://scripts/levels/chapter_01/freight_art.gd")
const NIGHT_MARKET := preload("res://scripts/levels/chapter_01/air_chase/chase_market.gd")
const PATRONS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_patrons.gd")
const TRADE_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_trade_signs.gd")
const DISTRICT_STUDY := preload("res://scripts/levels/chapter_01/air_chase/chase_district_study.gd")
const HIGHRISES := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const FRONTAGES := preload("res://scripts/levels/chapter_01/air_chase/chase_frontages.gd")
const NIVALIS_ADS := preload("res://scripts/levels/chapter_01/air_chase/chase_nivalis_ads.gd")
const SIGNAGE := preload("res://scripts/levels/chapter_01/air_chase/chase_signage.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")
const UNDERCROFT := preload("res://scripts/levels/chapter_01/air_chase/chase_undercroft.gd")
const SHAFT_SERVICES := preload("res://scripts/levels/chapter_01/air_chase/chase_shaft_services.gd")
const DISTANT_LANDMARKS := preload("res://scripts/levels/chapter_01/air_chase/chase_distant_landmarks.gd")
const DEPTH_GALLERIES := preload("res://scripts/levels/chapter_01/air_chase/chase_depth_galleries.gd")
const MARKET_FOUNDATION := preload("res://scripts/levels/chapter_01/air_chase/chase_market_foundation.gd")
const MARKET_HALLS := preload("res://scripts/levels/chapter_01/air_chase/chase_market_halls.gd")
const MARKET_TERRACES := preload("res://scripts/levels/chapter_01/air_chase/chase_market_terraces.gd")
const NIGHT_ARCADES := preload("res://scripts/levels/chapter_01/air_chase/chase_night_arcades.gd")
const GUIDEWAYS := preload("res://scripts/levels/chapter_01/air_chase/chase_guideways.gd")
const INTERCHANGES := preload("res://scripts/levels/chapter_01/air_chase/chase_interchanges.gd")
const UPPER_WORKS := preload("res://scripts/levels/chapter_01/air_chase/chase_upper_works.gd")
const HIGH_SERVICE_LINKS := preload("res://scripts/levels/chapter_01/air_chase/chase_high_service_links.gd")
const TRANSFER_LINKS := preload("res://scripts/levels/chapter_01/air_chase/chase_transfer_links.gd")
const PORT_LANDMARKS := preload("res://scripts/levels/chapter_01/air_chase/chase_port_landmarks.gd")
const MEDIA_TOWERS := preload("res://scripts/levels/chapter_01/air_chase/chase_media_towers.gd")
const DEPTH_HAZE := preload("res://scripts/levels/chapter_01/air_chase/chase_depth_haze.gdshader")
const DISTRICT_LIGHTING := preload("res://scripts/levels/chapter_01/air_chase/chase_district_lighting.gd")
const STREET_BOUNCE := preload("res://scripts/levels/chapter_01/air_chase/chase_street_bounce.gd")
const WEATHER := preload("res://scripts/dream/scene_atmosphere_fx.gd")
const DISTRICT_VIEW_DISTANCE := 446.0
const SECTOR := ROUTE.SECTOR_LENGTH
const LOW_SKYWALKS := {0:-18.2,3:-15.2,7:-15.2,10:-21.48,13:-21.48}
const OPEN_LOWER_JUNCTIONS := [1,6,8,10,13]
const PROMENADE_SPANS := [0,3,6,9,12]
const TRANSFER_SPANS := [1,6,11]
const UTILITY_SPANS := [2,5,8,12]
const SERVICE_MAINS := [1,4,6,8,11,12]
const OVERHEAD_TRUSSES := [0,2,5,7,10,13]
const EXTRA_RETAIL_HALLS := [0,1,6,8,9]
const CABINET := DISTRICT_STUDY.Cabinet
# Cabinet format and campaign. Galleries also have an alternate campaign.
# Assign across sightlines between districts, including the end-to-start handoff.
const DECK_DISPLAYS := {
	1:Vector2i(CABINET.WIDE,2),2:Vector2i(CABINET.PORTRAIT,6),5:Vector2i(CABINET.CLASSIC,0),
	6:Vector2i(CABINET.WIDE,5),9:Vector2i(CABINET.CLASSIC,1),10:Vector2i(CABINET.CLASSIC,3),
	12:Vector2i(CABINET.CLASSIC,0),
}
const UPPER_DISPLAYS := {
	0:Vector2i(CABINET.PORTRAIT,7),1:Vector2i(CABINET.WIDE,8),3:Vector2i(CABINET.NARROW,13),
	4:Vector2i(CABINET.PORTRAIT,7),6:Vector2i(CABINET.WIDE,11),7:Vector2i(CABINET.PORTRAIT,6),
	9:Vector2i(CABINET.PORTRAIT,7),10:Vector2i(CABINET.NARROW,9),12:Vector2i(CABINET.PORTRAIT,9),
	13:Vector2i(CABINET.PORTRAIT,12),
}
const LOWER_DISPLAYS := {
	1:Vector3i(CABINET.CLASSIC,0,4),3:Vector3i(CABINET.WIDE,1,0),4:Vector3i(CABINET.NARROW,9,6),
	6:Vector3i(CABINET.CLASSIC,1,2),7:Vector3i(CABINET.WIDE,4,1),10:Vector3i(CABINET.CLASSIC,2,0),
	11:Vector3i(CABINET.NARROW,9,7),12:Vector3i(CABINET.WIDE,8,10),
}

var include_tourists := false
var _palette: Dictionary
var _grates: Array[ShaderMaterial] = []
var _corrugated_roof: ArrayMesh
var _market: NIGHT_MARKET
var _sections: Array[Node3D] = []
var _broadcasts: Array[DISTRICT_STUDY.BillboardProgram] = []
var _swimming_koi: Array[NIVALIS_ADS.SwimmingKoi] = []
var _side_street_entries := PackedVector2Array()
var _atmosphere := Node3D.new()
var _highrises: HIGHRISES
var _guideways: GUIDEWAYS
var _rooftop_parcel := Vector3i(-1,0,-1)
var _boarding_frontages: Dictionary[Vector3i,Vector2] = {}

func build(host: Node3D, districts := PackedInt32Array(),
		rooftop_parcel := Vector3i(-1,0,-1), boarding_frontages: Dictionary[Vector3i,Vector2] = {}) -> Environment:
	_rooftop_parcel = rooftop_parcel
	_boarding_frontages = boarding_frontages
	_guideways = GUIDEWAYS.new()
	_highrises = HIGHRISES.new()
	_palette = FINISH.build()
	(_palette.room_glass as ShaderMaterial).set_shader_parameter(&"varied_treatments",true)
	(_palette.room_glass as ShaderMaterial).set_shader_parameter(&"layered_night",true)
	(_palette.plant_glass as ShaderMaterial).set_shader_parameter(&"layered_night",true)
	(_palette.plant_glass as ShaderMaterial).set_shader_parameter(&"furnished",true)
	(_palette.plant_glass as ShaderMaterial).set_shader_parameter(&"night_rooms",FINISH.TENANT_FACES)
	_set_repeating_surfaces()
	_corrugated_roof = _build_corrugated_roof(_palette.tin_gray_roof)
	_market = NIGHT_MARKET.new(_palette,_corrugated_roof)
	_palette.street_patron = _market.patrons.material
	_highrises.patrons = _market.patrons
	if include_tourists:
		_market.patrons.enable_tourists()
	for span in 3:
		var grate := FREIGHT.make_grate_material(true,Vector2(2.6+float(span)*.39,2.45),0.0,false)
		grate.set_shader_parameter(&"steel_base",Color("556166"))
		grate.set_shader_parameter(&"frame_base",Color("464c51"))
		_grates.append(grate)

	for index in ROUTE.SECTOR_COUNT:
		var section := Node3D.new()
		section.name = "District%02d" % (index+1)
		host.add_child(section)
		_sections.append(section)
		if districts.is_empty() or index in districts:
			_build_sector(SET.new(section,_palette),index)
	STREET_BOUNCE.bake(host,_palette)
	_atmosphere.name = "RouteAtmosphere"
	host.add_child(_atmosphere)
	return _night(host)

func add_airway_rain() -> void:
	# The open slots at the block joins and between the two crossing assemblies
	# see the sky. The covered bridge and boarding addresses stay dry.
	for index in _sections.size():
		var start := float(index) * SECTOR
		var join := start + 3.5 + float(index % 3) * 0.8
		var cross_street := start + 38.5 + sin(float(index) * 2.4) * 1.2
		var shop_bank := float(DISTRICT_LIGHTING.COMMERCIAL_BANKS[index])
		if shop_bank == 0.0:
			shop_bank = 1.0 if index % 2 == 0 else -1.0
		# The two banks catch the shop lights at different depths. Their inner
		# edges clear the outside driving lanes even on the sweeping bends.
		_add_airway_rain_pocket(index, &"CornerRain", join, -shop_bank * 12.1, 1.0,
			Vector3(4.0, 16.0, 10.2), 100, 0.45, 0.022, 5311 + index)
		_add_airway_rain_pocket(index, &"ShopfrontRain", cross_street, shop_bank * 12.5, 0.4,
			Vector3(5.0, 18.0, 11.5), 148, 0.53, 0.025, 5431 + index)
		# Rain in the open shaft remains below the traffic. Lamps on the lower
		# promenade pick it up behind the taxi and the railings.
		_add_airway_rain_pocket(index, &"StreetWellRain", cross_street - 0.7, -shop_bank * 2.8, -9.2,
			Vector3(16.0, 9.0, 10.0), 125, 0.57, 0.024, 5573 + index)

func _add_airway_rain_pocket(index: int, label: StringName, address: float, offset: float,
		height: float, size: Vector3, count: int, length_m: float, width_m: float, seed_val: int) -> void:
	var at := Vector3(ROUTE.axis(address) + offset, height, -address)
	var field := WEATHER.add_world_rain(_sections[index], label, at, size, count, length_m, width_m, seed_val)
	var heading := ROUTE.heading(address)
	field.basis = Basis.looking_at(Vector3(heading.x, 0.0, heading.z).normalized())
	field.visibility_range_end = 115.0
	field.visibility_range_end_margin = 14.0
	field.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

func _set_repeating_surfaces() -> void:
	for key: String in _palette:
		var material: Material = _palette[key]
		var surface := material as StandardMaterial3D
		if surface and surface.uv1_world_triplanar:
			surface.uv1_scale.z = roundf(surface.uv1_scale.z*ROUTE.LOOP_LENGTH)/ROUTE.LOOP_LENGTH
		var shader := material as ShaderMaterial
		if shader and (key=="room_glass" or shader.shader in [FINISH.SHEET,FINISH.CANVAS,FINISH.GLAZING]):
			shader.set_shader_parameter(&"world_repeat_z",ROUTE.LOOP_LENGTH)

func place_sections(distance: float, origin_at: float) -> void:
	for index in _sections.size():
		var center := (float(index)+.5)*SECTOR
		var lap := roundf((distance-center)/ROUTE.LOOP_LENGTH)
		var world_z := origin_at-lap*ROUTE.LOOP_LENGTH
		var section := _sections[index]
		if section.position.z!=world_z:
			section.position.z = world_z
			section.reset_physics_interpolation()
	_atmosphere.position.z = origin_at-distance
	_atmosphere.position.x = ROUTE.axis(distance+37.0)

func present_street_activity(elapsed: float, distance: float) -> void:
	for program in _broadcasts:
		program.present(elapsed)
	for koi in _swimming_koi:
		koi.present(distance,elapsed)
	_market.patrons.present(elapsed)
	_guideways.present(elapsed)

func rail_services() -> Array[GUIDEWAYS.Run]:
	return _guideways.rail_services()

func side_street_view(camera_distance: float) -> float:
	var view := 0.0
	for entry in _side_street_entries:
		var ahead := ROUTE.nearest_copy(entry.x,camera_distance)-camera_distance
		var approach := smoothstep(-4.0,16.0,ahead)*(1.0-smoothstep(24.0,49.0,ahead))
		view += entry.y*approach
	return clampf(view,-1.0,1.0)

static func lower_well_view(shaft_distance: float) -> float:
	var additional_width := NIGHT_MARKET.shaft_setback(shaft_distance,-1.0) \
		+NIGHT_MARKET.shaft_setback(shaft_distance,1.0)
	return smoothstep(2.9,7.1,additional_width)

func _build_sector(g: SET, index: int) -> void:
	STREET_SIGNS.add_finishes(g)
	if not _palette.has(ADS._art_finish(0)):
		ADS._add_finishes(g)
		for campaign in 6:
			var ad := _palette[ADS._art_finish(campaign)] as ShaderMaterial
			ad.set_shader_parameter(&"backlight",float(ad.get_shader_parameter(&"backlight"))*.80)
	if not _sections[0].has_meta(&"_ps_cache"):
		NIVALIS_ADS.add_finishes(g)
		if index!=0:
			_sections[0].set_meta(&"_ps_cache",g.root.get_meta(&"_ps_cache"))
	else:
		# Share the loaded sign meshes. Transforms and batches belong to each moving section.
		var sign_assets: Dictionary = _sections[0].get_meta(&"_ps_cache")
		var local_signs := sign_assets.duplicate()
		local_signs["batches"] = {}
		g.root.set_meta(&"_ps_cache",local_signs)
	if not _palette.has("tower_slate"):
		DISTRICT_STUDY.add_finishes(g)
		HIGHRISES.add_finishes(g)
		FRONTAGES.add_finishes(g)
		GUIDEWAYS.add_finishes(g)
		NIGHT_MARKET.add_wear_finishes(g)
		_set_repeating_surfaces()
	_build_highrise_district(g,index)

func _build_highrise_district(g: SET,index: int) -> void:
	var start := ROUTE.SECTOR_LENGTH*index
	var west := HIGHRISES.parcels(index,-1.0)
	var east := HIGHRISES.parcels(index,1.0)
	if GUIDEWAYS.SERVICES.has(index):
		GUIDEWAYS.reserve(west[0],east[0],index)
	var aisle := PackedVector3Array()
	var display_bank := -1.0 if index%2==0 else 1.0
	var service_bank := 1.0 if index%4 in [0,1] else -1.0
	for bank: Array[HIGHRISES.Parcel] in [west,east]:
		var walks: Array[FRONTAGES.Walkway] = []
		var market_terraces: Array[Rect2] = []
		var junction := index%4!=3 and bank[0].bank!=display_bank
		var side_street: bool = HIGHRISES.SIDE_STREETS.get(index,0.0)==bank[0].bank
		if not side_street:
			var covered_transfer := bank[0].bank!=display_bank and index in OPEN_LOWER_JUNCTIONS
			if MEDIA_TOWERS.SITES.has(index) and MEDIA_TOWERS.SITES[index][0]==bank[0].bank and not covered_transfer:
				_broadcasts.append(MEDIA_TOWERS.build(g,bank[0],bank[1],index))
			else:
				_highrises.infill(g,bank[0],bank[1],index+int(bank[0].bank>0.0)*2,junction,covered_transfer)
		for slot in bank.size():
			var lot := bank[slot]
			var parcel := Vector3i(index,int(lot.bank),slot)
			var boarding_bay: Vector2 = _boarding_frontages.get(parcel,Vector2.INF)
			var has_berth := boarding_bay!=Vector2.INF
			if has_berth and lot.retail_court!=Vector2.ZERO and boarding_bay.x<lot.retail_court.y and boarding_bay.y>lot.retail_court.x:
				lot.retail_court = Vector2.ZERO
			var lower_display := slot==0 and lot.bank==display_bank
			var gallery_display := slot==1 and lot.bank!=display_bank
			var upper_display := slot==1 and lot.bank!=display_bank and index%3!=2
			var service_sign := slot==0 and lot.bank==service_bank
			var trade_sign := slot==1 and lot.bank==display_bank and lot.type!=HIGHRISES.SERVICE
			var landing := index in LOW_SKYWALKS if slot==1 else index in TRANSFER_SPANS or index in UTILITY_SPANS
			var arcade_levels: Array[Vector2] = [HIGHRISES.STREET_ARCADE]
			var late_gallery := lot.late_gallery or has_berth
			if late_gallery or not upper_display and lot.type not in [HIGHRISES.SERVICE,HIGHRISES.ROTUNDA] \
					and (slot==0 or index%3==1):
				arcade_levels.append(HIGHRISES.UPPER_ARCADE)
			if not upper_display and lot.type not in [HIGHRISES.SERVICE,HIGHRISES.ROTUNDA]:
				if lot.commercial_band!=Vector2.ZERO:
					arcade_levels.append(lot.commercial_band)
				elif slot==0 and (lot.bank==display_bank or index%4==3 or index in EXTRA_RETAIL_HALLS):
					arcade_levels.append(HIGHRISES.RETAIL_HALL)
			var occupied_roof := parcel==_rooftop_parcel
			_highrises.build(g,lot,arcade_levels,landing,upper_display,service_sign or trade_sign,occupied_roof)
			var facade_projection := HIGHRISES.lower_facade_projection(lot,landing)
			var terrace := _lower_market(g,lot,index,slot,facade_projection)
			if terrace.has_area():
				market_terraces.append(terrace)
			if slot==1 and lot.bank!=display_bank and index in SERVICE_MAINS:
				DISTRICT_STUDY.suspended_main(g,lot,index)
			var walk := FRONTAGES.walkway(lot)
			walks.append(walk)
			var bridge_entry := Vector3.INF
			if slot==0 and index in PROMENADE_SPANS:
				bridge_entry = walk.landing(start+(24.5 if lot.bank<0.0 else 23.1))
				aisle.append(bridge_entry)
			FRONTAGES.build(g,_market,walk,index,slot,arcade_levels,bridge_entry,gallery_display,boarding_bay)
			SIGNAGE.frontage(g,walk,index,slot,lower_display or gallery_display,facade_projection)
			if service_sign:
				SIGNAGE.upper_service_signs(g,lot,index)
			if trade_sign:
				SIGNAGE.upper_service_signs(g,lot,index,true)
			if lower_display:
				var programme := _promenade_display(g,lot,index,facade_projection)
				if programme!=null:
					_broadcasts.append(programme)
			if gallery_display:
				_broadcasts.append(_lower_gallery_display(g,lot,index,facade_projection))
			if upper_display:
				var display: Vector2i = UPPER_DISPLAYS[index]
				var margin := .14
				var width_ratio := .39
				if lot.type==HIGHRISES.SERVICE:
					margin = .36
					width_ratio = .202
				elif lot.type==HIGHRISES.ROTUNDA:
					margin = .24
					width_ratio = .32
				var top := 12.2 if index in OVERHEAD_TRUSSES else 15.4
				var height := minf(10.2,top-HIGHRISES.UPPER_ARCADE.y-.68) if late_gallery else 10.2
				var size := DISTRICT_STUDY.cabinet_size(display.x,lot.frontage()*width_ratio,height)
				var frame := lot.frontage_frame(top-size.y*.50,lot.along()+lot.frontage()*margin)
				DISTRICT_STUDY.illuminated_display(g,frame,size,display.y,.63)
		_market_courts(g,bank,market_terraces,index,junction and not side_street)
		var from := walks[0].end_point(false)
		var landing := walks[1].end_point(true)
		var connection := Vector2i(index,int(bank[0].bank))
		if side_street:
			var branch := from.lerp(landing,.50)
			var entrance := _highrises.side_street(g,bank[0],bank[1],branch,index)
			FRONTAGES.link(g,from,landing,(entrance-branch).normalized())
			FRONTAGES.link(g,branch,entrance)
			DISTRICT_STUDY.bridge_harness(g,from,landing)
			_side_street_entries.append(Vector2(-branch.z,bank[0].bank))
			_market.patrons.walk(g.root,branch.lerp(entrance,.16)+Vector3.UP*.033,
				branch.lerp(entrance,.85)+Vector3.UP*.033,index*37+491,.91)
		elif NIGHT_ARCADES.SITES.has(connection):
			NIGHT_ARCADES.build(g,_market,from,landing,connection)
		else:
			FRONTAGES.link(g,from,landing)
		FRONTAGES.FASCIA.link(g,from,landing,bank[0].bank,index,index*7+int(bank[0].bank))
		var next_index := (index+1)%ROUTE.SECTOR_COUNT
		var next_lot := HIGHRISES.parcels(next_index,bank[0].bank)[0]
		var join := FRONTAGES.walkway(next_lot).end_point(true)
		if next_index==0:
			join.z -= ROUTE.LOOP_LENGTH
		var departure := walks[1].end_point(false)
		FRONTAGES.link(g,departure,join)
		FRONTAGES.FASCIA.link(g,departure,join,bank[0].bank,index,index*11-int(bank[0].bank),next_index)
		if not side_street:
			_highrises.backdrop(g,index,bank[0].bank,bank)
	if GUIDEWAYS.SERVICES.has(index):
		_guideways.build(g,west[0],east[0],index)
	if aisle.size()==2:
		_skywalk(g,aisle[0],aisle[1],index+1,false)
		DISTRICT_STUDY.bridge_harness(g,aisle[0],aisle[1])
	if index in LOW_SKYWALKS:
		# Connect inside the two second parcels, with no shop deck crossing either door.
		var along := start+(54.4 if index%2==0 else 58.9)
		var level: float = LOW_SKYWALKS[index]
		var left := west[1].bridge_end(along,level,1.96)
		var right := east[1].bridge_end(along+1.72,level,1.96)
		_skywalk(g,left,right,index+3)
		DISTRICT_STUDY.bridge_harness(g,left,right)
	elif index in TRANSFER_SPANS and UPPER_WORKS.SPANS[index][0]!=UPPER_WORKS.SPLIT_MAINTENANCE:
		var along := start+22.7
		var left := west[0].bridge_end(along,16.2,3.64,.57)
		var right := east[0].bridge_end(along+2.4,16.2,3.64,.57)
		if index==1:
			DISTRICT_STUDY.exchange(g,left,right)
		else:
			DISTRICT_STUDY.transfer_station(g,left,right,false)
	elif index in UTILITY_SPANS:
		var along := start+21.4
		var left := west[0].bridge_end(along,17.84,1.65,.46)
		var right := east[0].bridge_end(along-1.9,17.84,1.65,.46)
		DISTRICT_STUDY.pipe_crossing(g,left,right,false)
	if index in [0,4,9,12]:
		var along := start+(14.7 if index%2==0 else 23.6)
		var top := minf(HIGHRISES.BASE_COURSES[west[0].type],HIGHRISES.BASE_COURSES[east[0].type])
		var elevation := minf(18.4+float(index%3)*1.76,top-1.10)
		var left := west[0].bridge_end(along,elevation,1.65,.38)
		var right := east[0].bridge_end(along+2.2,elevation,1.65,.38)
		DISTRICT_STUDY.pipe_crossing(g,left,right,index%2==1)
	if index in OVERHEAD_TRUSSES:
		var along := start+(53.1 if index%2==0 else 56.8)
		var elevation := 13.9+float(index%3)*.83
		var left := west[1].bridge_end(along,elevation,2.46,.49)
		var right := east[1].bridge_end(along+2.45,elevation,2.46,.49)
		if INTERCHANGES.STATIONS.has(index):
			INTERCHANGES.build(g,left,right,index)
		else:
			DISTRICT_STUDY.service_span(g,left,right,index%3==1)
			SIGNAGE.bridge_cables(g,left,right,1.83,true,index)
	var upper := UPPER_WORKS.build(g,west,east,index)
	if upper!=null:
		_broadcasts.append(upper)
	UPPER_WORKS.high_plants(g,index)
	HIGH_SERVICE_LINKS.build(g,index)
	TRANSFER_LINKS.build(g,west,east,index,_grates[index%_grates.size()],_market.patrons)
	_market.build_banks(g,start,index)
	MARKET_FOUNDATION.build(g,index)
	DISTRICT_STUDY.deep_utilities(g,west,east,index)
	UNDERCROFT.build(g,west,east,index)
	SHAFT_SERVICES.build(g,index)
	DISTANT_LANDMARKS.build(g,_highrises._shell,index)
	DEPTH_GALLERIES.build(g,west,east,index)
	PORT_LANDMARKS.build_exchanger(g,index)
	var koi := NIVALIS_ADS.build_district_study_sector(g,index,west,east)
	if koi!=null:
		_swimming_koi.append(koi)
	g.root.get_node("ServicePipes").bake()
	TRADE_SIGNS.flush(g)
	_market.patrons.flush(g.root)
	g.flush()

static func _promenade_display(g: SET, lot: HIGHRISES.Parcel, district: int,
		projection: float) -> DISTRICT_STUDY.BillboardProgram:
	if PORT_LANDMARKS.PROMENADE_GALLERIES.has(district):
		var top := HIGHRISES.STREET_LEVEL-1.58
		var bottom := -19.45
		if district in UTILITY_SPANS:
			bottom = -18.75
		return PORT_LANDMARKS.gallery(g,lot,projection,top,bottom,
			PORT_LANDMARKS.PROMENADE_GALLERIES[district],"PromenadeGallery%d" % district,district in [0,8])
	var display: Vector2i = DECK_DISPLAYS[district]
	# Keep the display above the low return pipe and to the side of the closest riser.
	var width := minf(lot.frontage()*(.44 if lot.bank<0.0 else .39),16.5)
	var size := DISTRICT_STUDY.cabinet_size(display.x,width,10.0)
	var height := HIGHRISES.STREET_LEVEL-1.27-size.y*.50
	var address := lot.along()+lot.frontage()*(.18 if lot.bank<0.0 else -.15)
	return DISTRICT_STUDY.illuminated_display(g,lot.frontage_frame(height,address),size,display.y,projection)

static func _lower_gallery_display(g: SET, lot: HIGHRISES.Parcel, district: int,
		projection: float) -> DISTRICT_STUDY.BillboardProgram:
	var top := HIGHRISES.STREET_LEVEL-1.64
	var bottom := -20.45
	if district in SERVICE_MAINS:
		bottom = -14.95
	if district in LOW_SKYWALKS:
		bottom = maxf(bottom,float(LOW_SKYWALKS[district])+2.36)
	if PORT_LANDMARKS.GALLERIES.has(district):
		return PORT_LANDMARKS.gallery(g,lot,projection,top,bottom,
			PORT_LANDMARKS.GALLERIES[district],"PortGallery%d" % district,district in [8,13])
	var display: Vector3i = LOWER_DISPLAYS[district]
	var limit := minf(lot.frontage()*.65,15.15)
	var size := DISTRICT_STUDY.cabinet_size(display.x,limit,top-bottom)
	var address := lot.start+lot.frontage()*(.526+float(district%3)*.025)
	var frame := lot.frontage_frame(top-size.y*.50,address)
	var angle := lot.bank*deg_to_rad(9.0 if district%3!=2 else 5.0)
	return DISTRICT_STUDY.illuminated_display(g,frame,size,display.y,projection+.04,angle,display.z)

func _lower_market(g: SET, lot: HIGHRISES.Parcel, district: int, slot_index: int, facade_projection: float) -> Rect2:
	var width := lot.frontage()*.78
	var along := lot.along()
	var market_edge := -INF
	for sample in 9:
		var distance := along+width*(float(sample)*.125-.50)
		market_edge = maxf(market_edge,lot.bank*_market_edge(distance,lot.bank))
	var bank := lot.bank
	var inner_x := bank*(market_edge+1.46)
	var rear_x := lot.edge-bank*facade_projection
	var depth := (rear_x-inner_x)*bank
	if depth<4.2:
		inner_x = bank*(market_edge+.40)
		depth = (rear_x-inner_x)*bank
	if depth<3.5:
		return Rect2()
	# The stalls and workshops sit on the same apron that runs into the tower foundations.
	var level := MARKET_FOUNDATION.APRON_Y+.006
	var footprint := Rect2(inner_x*bank,along-width*.50,depth+facade_projection,width)
	var site := Vector3i(district,int(bank),slot_index)
	if MARKET_TERRACES.SITES.has(site) and width>=MARKET_TERRACES.MIN_WIDTH and depth>=MARKET_TERRACES.MIN_DEPTH:
		var front := lot.frontage_frame(level,along)
		front.origin.x = rear_x
		MARKET_TERRACES.build(g,_market,front,Vector2(width,depth),site)
		return footprint
	var covered_lots: Vector2i = MARKET_HALLS.SITES[district]
	if slot_index==covered_lots[int(bank>0.0)] and depth>=MARKET_HALLS.MIN_DEPTH:
		var front := lot.frontage_frame(level,along)
		front.origin.x = rear_x
		MARKET_HALLS.build(g,_market,front,Vector2(width,depth),district,bank)
		return footprint
	var center := Vector3(inner_x+bank*depth*.50,level,-along)
	var shed_depth := depth-9.86
	var market_depth := 9.86 if shed_depth>=2.46 else depth
	var booth_depth := minf(2.49,market_depth*.45 if market_depth<3.75 else market_depth*.49)
	var counter_x := inner_x+bank*(market_depth-booth_depth-.41)
	var yaw := -bank*PI*.5
	if shed_depth>=2.46:
		_market_service_rooms(g,lot,inner_x+bank*market_depth,shed_depth,level,
			center.z,width)
	for slot in 3:
		var z := center.z+width*(float(slot)-1.0)*.297
		var stand := Transform3D(Basis(Vector3.UP,yaw),Vector3(counter_x,level,z))
		_market.stall(g,stand,Vector2(minf(4.59,width*.276),booth_depth),
			posmod(district+lot.type+slot*2,5),district*9+lot.type*2+slot)
	if market_depth>=8.25:
		var produce_x := inner_x+bank*2.51
		for side: float in [-1.0,1.0]:
			var stand := Transform3D(Basis(Vector3.UP,yaw+PI),
				Vector3(produce_x,level,center.z+width*.346*side))
			_market._produce(g,stand,Vector2(minf(3.72,width*.242),1.67),district+lot.type*5+int(side))
	var light_frame := lot.frontage_frame(level+(3.05 if shed_depth>=2.46 else 3.95),along)
	light_frame.origin.x = inner_x+bank*market_depth if shed_depth>=2.46 else lot.edge
	var fixture := light_frame*Vector3(width*.18,0,.47)
	g.rod("plant_sill",light_frame*Vector3(width*.18,0,-.15),fixture,.116)
	g.box("chase_steel",fixture,Vector3(.37,.24,.81),yaw)
	g.box("service_lens",fixture-Vector3.UP*.135,Vector3(.27,.056,.69),yaw)
	var tint := Color("ffbc87") if posmod(district+lot.type,4)<3 else Color("a5cbe7")
	LIGHTING._wash(g.root,"MarketTerraceLight",fixture-Vector3.UP*.183,
		Vector3(counter_x-bank*1.46,level+.15,fixture.z-1.86),tint,15.0,16.0,56.0,.30)
	return footprint

func _market_courts(g: SET, bank: Array[HIGHRISES.Parcel], occupied: Array[Rect2],
		sector: int, junction: bool) -> void:
	var side := bank[0].bank
	var start := float(sector)*SECTOR
	var floor_y := MARKET_FOUNDATION.APRON_Y+.036
	for bay in NIGHT_MARKET.BAYS_PER_SECTION:
		var seed := sector*NIGHT_MARKET.BAYS_PER_SECTION+bay+int(side>0.0)*13
		var address := start+float(bay)*NIGHT_MARKET.BAY_LENGTH
		for row in 3:
			var center := address+lerpf(2.58,6.1,float((seed+row*2)%7)/6.0)
			var width := 3.25+float((seed+row*2)%5)*.19
			var depth := 1.74+float((seed+row)%4)*.21
			var half_width := width*.50+.27
			var near_edge := maxf(side*_market_edge(center-half_width,side),
				side*_market_edge(center+half_width,side))
			var setback := .79+float(row)*3.48
			var front := near_edge+setback
			var footprint := Rect2(front-.34,center-half_width,depth+.72,half_width*2.0)
			if junction and footprint.end.y>bank[0].end-.24 and footprint.position.y<bank[1].start+.24:
				continue
			if _market_court_blocked(footprint,bank,occupied):
				continue
			occupied.append(footprint)
			var stall := Transform3D(Basis(Vector3.UP,-side*PI*.50),Vector3(side*front,floor_y,-center))
			var kind := posmod(seed*3+row*2,5)
			_market.stall(g,stall,Vector2(width,depth),kind,seed*2+row)
			var footing := stall*Vector3(0,-.018,-depth*.46)
			g.box("market_base",footing,Vector3(depth+.51,.16,width+.61))
			if (seed+row)%2==0:
				NIGHT_MARKET._bank_stall_light(g,stall,width,kind,seed)
			if row==0 and seed%3==1:
				g.box("plant_sill",stall*Vector3(-width*.64,.22,-depth*.66),Vector3(.65,.43,1.07))
				g.box("market_crate",stall*Vector3(-width*.63,.60,-depth*.68),Vector3(.54,.32,.82))

static func _market_court_blocked(footprint: Rect2, bank: Array[HIGHRISES.Parcel],
		occupied: Array[Rect2]) -> bool:
	for existing: Rect2 in occupied:
		if footprint.intersects(existing.grow(.66)):
			return true
	for lot: HIGHRISES.Parcel in bank:
		var along := lot.along()
		if footprint.end.y>along-2.45 and footprint.position.y<along+2.45:
			return true # Clear a passage from the market walk into the courtyard.
		var alongside_building := footprint.end.y>lot.start-.29 and footprint.position.y<lot.end+.29
		if alongside_building and footprint.end.x>lot.edge*lot.bank-5.85:
			return true
	return false

func _market_service_rooms(g: SET, lot: HIGHRISES.Parcel, near_x: float, depth: float,
		level: float, z: float, width: float) -> void:
	var yaw := -lot.bank*PI*.5
	var frame := Transform3D(Basis(Vector3.UP,yaw),Vector3(near_x,level,z))
	for room in 2:
		var x := width*(-.228 if room==0 else .251)
		var span := width*(.413 if room==0 else .379)
		var height := 2.65 if room==0 else 3.43
		_panel_box(g,frame,"tower_slate",Vector3(x,height*.50,-depth*.50),Vector3(span,height,depth+.31))
		var roof := frame.translated_local(Vector3(x,height+.114,-depth*.50+.078))
		roof.basis *= Basis(Vector3.RIGHT,.083 if room==0 else .043)
		_panel_box(g,roof,"roof_zinc" if room==0 else "roof_roll",Vector3.ZERO,Vector3(span+.48,.18,depth+.51))
		for notch: float in [-.26,.27]:
			_panel_box(g,roof,"plant_oxide",Vector3(span*notch,.142,-depth*.17),Vector3(.11,.13,depth*.72))
		var face := frame*Vector3(x,height*.57,.218)
		g.window(SET.DOUBLE_WINDOW if room==0 else SET.NARROW_WINDOW,face,Vector2(span*.49,1.14),yaw,
			Vector2(span*.57,1.46),"tower_slate")
		_panel_box(g,frame,"plant_sill",Vector3(x,height*.21,.308),Vector3(span*.64,.157,.335))

static func _market_edge(along: float, bank: float) -> float:
	return NIGHT_MARKET.shaft_point(along,bank,NIGHT_MARKET.BANK_OUTER_WIDTH).x

func _skywalk(g: SET, left: Vector3, right: Vector3, variant: int, wall_portals := true) -> void:
	var span := right-left
	var width := 2.6+float(variant%3)*.39
	var run := span.length()
	var bridge := Node3D.new()
	bridge.name = "FreightSkywalk"
	bridge.transform = Transform3D(Basis.looking_at(span.normalized(),Vector3.UP,true),(left+right)*.5)
	g.root.add_child(bridge,true)
	FREIGHT.build_grate_deck_mesh(bridge,"IronGrating",Rect2(-width*.5,-run*.5,width,run),
		_grates[variant%3],0.0,false,false)
	var fittings := FREIGHT.materials()
	if not wall_portals:
		fittings = fittings.duplicate()
		fittings.safety_yellow = fittings.rail_metal
	var rails := SET.BUILDER.MeshBuilder.new()
	var bays := maxi(1,roundi(run/3.15))
	var spacing := run/float(bays)
	for side: float in [-1.0,1.0]:
		var x := side*width*.5
		rails.box(fittings.trench_steel,Vector3(x,-.29,0),Vector3(.23,.32,run))
		for bay in bays:
			var z := -run*.5+float(bay)*spacing
			FREIGHT._emit_guardrail_module(rails,fittings,
				Vector2(x,z+.058),Vector2(x,z+spacing-.058),Vector2(side,0),1.08,4)
			rails.bar(fittings.steel_mid,Vector3(x,-.10,z+.052),Vector3(x,-.63,z+spacing-.052),.11)
	for index in range(1,bays):
		var z := -run*.5+float(index)*spacing
		rails.box(fittings.steel_mid,Vector3(0,-.41,z),Vector3(width+.32,.19,.26))
	var framing := MeshInstance3D.new()
	framing.name = "FreightRailsAndGirders"
	framing.mesh = rails.bake()
	bridge.add_child(framing)
	var frame := bridge.transform
	var distance := run*.37
	var pace := .96+float(variant%4)*.074
	var outfit := PATRONS.Outfit.TOURIST if include_tourists and not wall_portals else PATRONS.Outfit.WORKER
	_market.patrons.walk(g.root,frame*Vector3(-.36,.031,-distance),
		frame*Vector3(-.36,.031,distance),690+variant*19,pace,outfit)
	if not wall_portals:
		var other := PATRONS.Outfit.TOURIST_2 if include_tourists else PATRONS.Outfit.WORKER
		_market.patrons.walk(g.root,frame*Vector3(.52,.031,distance*.86),
			frame*Vector3(.52,.031,-distance*.85),928+variant*33,.86,other)
	SIGNAGE.bridge_cables(g,left,right,width*.50,false,variant)
	var mount := frame*Vector3(-width*.5-.18,-.48,run*.08)
	if wall_portals:
		for offset: float in [-.41,-.34,-.22,-.095,.072,.16,.265,.38]:
			var lens := Vector3(-width*.5-.13,-.28,run*offset)
			g.piece(g.box_mesh,"waymark",frame*lens,Vector3(.035,.094,clampf(run*.040,.62,1.48)),frame.basis)
		LIGHTING._wash(g.root,"SkywalkServiceLight",mount,
			frame*Vector3(-width*.5-3.8,-9.7,run*.08),Color("9dc8e8"),13.0,17.0,46.0,.76)
	else:
		FRONTAGES.FASCIA.crossing(g,frame,width,run,variant-1)
		_promenade_floodlight(g,frame,mount,variant-1)
	if wall_portals:
		_portal(g,left,-1.0,variant%4)
		_portal(g,right,1.0,variant%4)

static func _promenade_floodlight(g: SET, bridge: Transform3D, mount: Vector3, sector: int) -> void:
	# The girder carries a shielded lamp that throws light along the lower trusses.
	var downstream := -mount.z+(41.0 if sector in [6,12] else 34.0)
	var target := Vector3(ROUTE.market_axis(downstream),-30.4 if sector in [0,9] else -34.5,-downstream)
	var direction := mount.direction_to(target)
	var lamp := Transform3D(Basis.looking_at(direction,Vector3.UP,true),mount)
	_panel_box(g,bridge,"signal_steel",bridge.affine_inverse()*(mount+Vector3.UP*.16),Vector3(.61,.42,.82))
	_panel_box(g,lamp,"plant_sill",Vector3(0,0,-.14),Vector3(1.41,.70,.62))
	_panel_box(g,lamp,"chase_steel",Vector3(0,0,.19),Vector3(1.55,.79,.19))
	_panel_box(g,lamp,"waymark",Vector3(0,-.034,.295),Vector3(1.18,.49,.047))
	_panel_box(g,lamp,"plant_sill",Vector3(0,.308,.322),Vector3(1.47,.11,.39))
	for side: float in [-1.0,1.0]:
		_panel_box(g,lamp,"chase_steel",Vector3(side*.706,-.014,.314),Vector3(.126,.66,.36))
	var district := DISTRICT_LIGHTING.look(sector)
	var tint := Color("9dbfe4").lerp(district["structure_tint"],.64)
	var gain: float = district["structure_gain"]
	var wash := LIGHTING._wash(g.root,"SkywalkServiceLight",lamp*Vector3(0,-.034,.391),target,tint,
		43.5*gain,63.0,41.0,2.52*gain)
	wash.distance_fade_enabled = true
	wash.distance_fade_begin = 146.0
	wash.distance_fade_length = 56.0

func _portal(g: SET, at: Vector3, side: float, style: int) -> void:
	var yaw := -side*PI*.5
	var frame := Transform3D(Basis(Vector3.UP,yaw),at+Vector3.UP*1.41)
	_panel_box(g,frame,"plant_sill",Vector3(0,0,.055),Vector3(2.59,2.86,.22))
	_panel_box(g,frame,"black",Vector3(0,-.02,.193),Vector3(2.25,2.55,.085))
	_panel_box(g,frame,"chase_steel",Vector3(0,1.26,.38),Vector3(.92,.23,.38))
	_panel_box(g,frame,"service_lens" if style%2==0 else "waymark",Vector3(0,1.13,.43),Vector3(.71,.051,.23))
	_panel_box(g,frame,"plant_sill",Vector3(0,-.11,.258),Vector3(.086,1.83,.059))
	if style%2==0 and side<0.0:
		LIGHTING._wash(g.root,"LandingWorkLight",frame*Vector3(0,1.07,.51),frame*Vector3(0,-1.43,2.25),
			Color("f6cb98"),4.7,6.1,48.0,.08)

static func _build_corrugated_roof(finish: Material) -> ArrayMesh:
	var roof := SET.BUILDER.MeshBuilder.new()
	const RIBS := 13
	const PROFILE := [Vector2(0,0),Vector2(.23,0),Vector2(.43,.34),Vector2(.67,.34),Vector2(.92,0),Vector2(1,0)]
	for rib in RIBS:
		for edge in range(1,PROFILE.size()):
			var start: Vector2 = PROFILE[edge-1]
			var end: Vector2 = PROFILE[edge]
			var a := Vector3(-.5,start.y,(float(rib)+start.x)/RIBS-.5)
			var b := Vector3(-.5,end.y,(float(rib)+end.x)/RIBS-.5)
			var along := Vector3.RIGHT
			var normal := along.cross(b-a).normalized()
			roof.quad(finish,a,a+along,b+along,b,-normal)
			for side: float in [-1.0,1.0]:
				var lip := Vector3.RIGHT if side>0.0 else Vector3.ZERO
				var la := a+lip
				var lb := b+lip
				roof.quad(finish,la,lb,Vector3(lb.x,-.19,lb.z),Vector3(la.x,-.19,la.z),Vector3.RIGHT*side)
	return roof.bake()

func _night(host: Node3D) -> Environment:
	var env := LIGHTING.environment(false)
	env.ssao_radius = .73
	env.ssao_intensity = 1.58
	env.glow_intensity = .93
	env.background_color = Color("10131a")
	env.ambient_light_color = Color("b8b8bc")
	env.ambient_light_energy = .113
	env.fog_light_color = Color("485767")
	env.fog_light_energy = .43
	env.fog_depth_begin = 64.0
	env.fog_depth_end = DISTRICT_VIEW_DISTANCE
	env.fog_depth_curve = 1.49
	env.volumetric_fog_density = .00179
	env.volumetric_fog_albedo = Color("c4d1dc")
	env.volumetric_fog_ambient_inject = .087
	env.volumetric_fog_anisotropy = .43
	env.volumetric_fog_length = 272.0
	env.glow_bloom = .040
	env.glow_hdr_threshold = .91
	env.ssil_enabled = true
	env.ssil_radius = 2.3
	env.ssil_intensity = 1.20
	env.ssil_normal_rejection = .91
	env.ssr_enabled = true
	env.ssr_max_steps = 32
	env.ssr_fade_out = 1.7
	env.ssr_depth_tolerance = .27
	for lens in 7:
		env.set_glow_level(lens,[.14,.37,.73,.62,.29,.071,.0][lens])
	var key := DirectionalLight3D.new()
	key.name = "NightOvercast"
	key.rotation_degrees = Vector3(-36.0,-44.0,-8.0)
	key.light_color = Color("c2c3ca")
	key.light_energy = .30
	key.light_volumetric_fog_energy = .105
	key.shadow_enabled = true
	key.shadow_opacity = .82
	key.shadow_blur = 1.15
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 58.0
	host.add_child(key)
	var haze_frame := Transform3D(Basis(Vector3.UP,PI*.5),Vector3(0,-3.7,-34.0))
	LIGHTING.add_night_canyon_haze(_atmosphere,haze_frame,456.0,2.66,.39)
	var depth_haze := _atmosphere.get_node("CanyonDepthHaze") as FogVolume
	_shape_depth_haze(depth_haze)
	var flight_haze := _atmosphere.get_node("FlightLaneHaze") as FogVolume
	(flight_haze.material as ShaderMaterial).set_shader_parameter(&"concentration",.0027)
	var skyline_haze := _atmosphere.get_node("DistantBlueHaze") as FogVolume
	(skyline_haze.material as ShaderMaterial).set_shader_parameter(&"concentration",.0104)
	(skyline_haze.material as ShaderMaterial).set_shader_parameter(&"glow",Color("171c28"))
	(skyline_haze.material as ShaderMaterial).set_shader_parameter(&"scattering",Color("a6b6cd"))
	return env

static func _shape_depth_haze(volume: FogVolume) -> void:
	var samples := ROUTE.SECTOR_COUNT*NIGHT_MARKET.BAYS_PER_SECTION*2
	var channel := Image.create_empty(samples,3,false,Image.FORMAT_RGBAF)
	# Put the market bay joints on texel centers, including the first sample at the circuit join.
	for sample in samples:
		var distance := float(sample)*ROUTE.LOOP_LENGTH/float(samples)
		channel.set_pixel(sample,0,Color(ROUTE.axis(distance),NIGHT_MARKET.bank_axis(distance),
			NIGHT_MARKET.shaft_setback(distance,-1.0),NIGHT_MARKET.shaft_setback(distance,1.0)))
		channel.set_pixel(sample,1,_span_air(distance))
		channel.set_pixel(sample,2,Color(MARKET_FOUNDATION.lower_recess(distance,-1.0),
			MARKET_FOUNDATION.lower_recess(distance,1.0),0.0,0.0))
	var material := ShaderMaterial.new()
	material.shader = DEPTH_HAZE
	material.set_shader_parameter(&"channel_profile",ImageTexture.create_from_image(channel))
	material.set_shader_parameter(&"district_light",DISTRICT_LIGHTING.profile())
	material.set_shader_parameter(&"circuit_length",ROUTE.LOOP_LENGTH)
	material.set_shader_parameter(&"scattering",Color("a5bed4"))
	material.set_shader_parameter(&"upper_airlight",Color("586d83"))
	material.set_shader_parameter(&"lower_airlight",Color("6f89a6"))
	material.set_shader_parameter(&"street_airlight",Color("879fb7"))
	material.set_shader_parameter(&"well_airlight",Color("9ab7d1"))
	volume.position = Vector3(0,-20.95,-61.0)
	volume.size = Vector3(534.0,166.3,196.0)
	volume.material = material

static func _span_air(address: float) -> Color:
	var current := floori(address/ROUTE.SECTOR_LENGTH)
	var shelter := 0.0
	var exposure := 0.0
	var weighted_height := 0.0
	var weighted_offset := 0.0
	for sector in range(current-1,current+2):
		var zone := posmod(sector,ROUTE.SECTOR_COUNT)
		var span: Array = UPPER_WORKS.SPANS[zone]
		var crossing := (float(span[2])+float(span[3]))*.5
		var relative := address-(sector*ROUTE.SECTOR_LENGTH+crossing)
		var half_cover := float(span[5])*.50+absf(float(span[2])-float(span[3]))*.25
		var cover := .52 if span[0] in [UPPER_WORKS.FREIGHT_RAIL,UPPER_WORKS.FREIGHT_ARCH] else .88
		if span[0]==UPPER_WORKS.SPLIT_MAINTENANCE:
			cover = .22
		shelter = maxf(shelter,cover*(1.0-smoothstep(half_cover,half_cover+12.5,absf(relative-.5))))
		var lit := smoothstep(6.0,20.0,relative)*(1.0-smoothstep(28.0,48.5,relative))
		lit *= .78+float(posmod(zone*3+2,5))*.055
		exposure += lit
		weighted_height += lit*clampf(float(span[4])*.55-12.0,-4.2,7.0)
		weighted_offset += lit*(5.8+float(zone%3)*.78)*(-1.0 if zone%2==0 else 1.0)
	var weight := maxf(exposure,.001)
	return Color(shelter,minf(exposure,1.0),weighted_height/weight,weighted_offset/weight)

static func _panel_box(g: SET, frame: Transform3D, finish: String, offset: Vector3, extent: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*offset,extent,frame.basis)
