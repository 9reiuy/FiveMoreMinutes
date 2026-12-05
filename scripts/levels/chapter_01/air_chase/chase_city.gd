extends RefCounted

const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const CORRIDOR := preload("res://scripts/preview/prologue_08_taxi/taxi_corridor_art.gd")
const ADS := preload("res://scripts/preview/prologue_08_taxi/taxi_billboards.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const FINISH := preload("res://scripts/levels/chapter_01/air_chase/chase_finishes.gd")
const FREIGHT := preload("res://scripts/levels/chapter_01/freight_art.gd")
const NIGHT_MARKET := preload("res://scripts/levels/chapter_01/air_chase/chase_market.gd")
const PATRONS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_patrons.gd")
const TRADE_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_trade_signs.gd")
const NEON := preload("res://scripts/levels/chapter_01/air_chase/chase_neon.gd")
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
const DISTRICT_VIEW_DISTANCE := 446.0
const SECTOR := ROUTE.SECTOR_LENGTH
const FOUNDATION_Y := -49.0
const MARKET := -23.75
const RESIDENTIAL_DISTRICT := 10
const RETAIL_DISTRICT := 12
const WORKSHOP_DISTRICT := 16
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
const NAMES := ["浮港百貨","SORA","夜市","光環商場","ターミナル","制冷工房","電器修理","HARBOR","空艇用品","雨棚小吃","NOVA","港區旅社"]
const GALLERY_SHOPS := ["浮橋茶社","夜班飯堂","寄賣舊物","風扇修理"]
const TUBES := FINISH.TUBES
const GLOWS := FINISH.GLOWS
const SHEETS := FINISH.SHEETS
const WALLS := FINISH.WALLS
const DISTRICT_LIGHTS := [Color("8eb4ca"),Color("edaf7c"),Color("8bbfb6")]

var include_tourists := false
var _palette: Dictionary
var _windows: ShaderMaterial
var _grates: Array[ShaderMaterial] = []
var _corrugated_roof: ArrayMesh
var _market: NIGHT_MARKET
var _skywalk_visitors: PATRONS
var _sections: Array[Node3D] = []
var _broadcasts: Array[DISTRICT_STUDY.BillboardProgram] = []
var _swimming_koi: Array[NIVALIS_ADS.SwimmingKoi] = []
var _side_street_entries := PackedVector2Array()
var _atmosphere := Node3D.new()
var _district_study := false
var _highrises: HIGHRISES
var _guideways: GUIDEWAYS
var _rooftop_parcel := Vector3i(-1,0,-1)
var _boarding_frontages: Dictionary[Vector3i,Vector2] = {}

func build(host: Node3D, use_district_study := false, districts := PackedInt32Array(),
		rooftop_parcel := Vector3i(-1,0,-1), boarding_frontages: Dictionary[Vector3i,Vector2] = {}) -> Environment:
	_district_study = use_district_study
	_rooftop_parcel = rooftop_parcel
	_boarding_frontages = boarding_frontages
	_guideways = GUIDEWAYS.new()
	if _district_study:
		_highrises = HIGHRISES.new()
	_palette = FINISH.build()
	(_palette.room_glass as ShaderMaterial).set_shader_parameter(&"varied_treatments",true)
	if _district_study:
		(_palette.room_glass as ShaderMaterial).set_shader_parameter(&"layered_night",true)
		(_palette.plant_glass as ShaderMaterial).set_shader_parameter(&"layered_night",true)
		(_palette.plant_glass as ShaderMaterial).set_shader_parameter(&"furnished",true)
		(_palette.plant_glass as ShaderMaterial).set_shader_parameter(&"night_rooms",FINISH.TENANT_FACES)
	_set_repeating_surfaces()
	_corrugated_roof = _build_corrugated_roof(_palette.tin_gray_roof)
	_market = NIGHT_MARKET.new(_palette,_corrugated_roof,_district_study)
	if _market.patrons!=null:
		_palette.street_patron = _market.patrons.material
		_highrises.patrons = _market.patrons
		if include_tourists:
			_market.patrons.enable_tourists()
	elif include_tourists:
		_skywalk_visitors = PATRONS.new()
		_skywalk_visitors.enable_tourists()
	for span in 3:
		var grate := FREIGHT.make_grate_material(true,Vector2(2.6+float(span)*.39,2.45),0.0,false)
		grate.set_shader_parameter(&"steel_base",Color("556166"))
		grate.set_shader_parameter(&"frame_base",Color("464c51"))
		_grates.append(grate)
	_windows = ShaderMaterial.new()
	_windows.shader = CORRIDOR.CITY_SURFACE
	_windows.set_shader_parameter(&"city_paint",CORRIDOR.CITY_FINISH.get_shader_parameter(&"city_paint"))
	_windows.set_shader_parameter(&"city_grain",CORRIDOR.CITY_FINISH.get_shader_parameter(&"city_grain"))

	for index in ROUTE.SECTOR_COUNT:
		var section := Node3D.new()
		section.name = "District%02d" % (index+1)
		host.add_child(section)
		_sections.append(section)
		if districts.is_empty() or index in districts:
			_build_sector(SET.new(section,_palette),index)
	if _district_study:
		STREET_BOUNCE.bake(host,_palette)
	_atmosphere.name = "RouteAtmosphere"
	host.add_child(_atmosphere)
	return _night(host)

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
	if _district_study:
		_atmosphere.position.x = ROUTE.axis(distance+37.0,true)

func present_street_activity(elapsed: float, distance: float) -> void:
	for program in _broadcasts:
		program.present(elapsed)
	for koi in _swimming_koi:
		koi.present(distance,elapsed)
	if _market.patrons!=null:
		_market.patrons.present(elapsed)
	if _skywalk_visitors != null:
		_skywalk_visitors.present(elapsed)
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
	var distance := SECTOR*float(index)+SECTOR*.5
	var zone := posmod(index/3,DISTRICT_LIGHTS.size())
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
	if _district_study:
		if not _palette.has("tower_slate"):
			DISTRICT_STUDY.add_finishes(g)
			HIGHRISES.add_finishes(g)
			FRONTAGES.add_finishes(g)
			GUIDEWAYS.add_finishes(g)
			NIGHT_MARKET.add_wear_finishes(g)
			_set_repeating_surfaces()
		_build_highrise_district(g,index)
		return
	var nivalis_anchors: Array[Dictionary] = []
	var random := RandomNumberGenerator.new()
	random.seed = index+9127
	var ground_x := ROUTE.axis(distance)
	g.box("market_base",Vector3(ground_x,FOUNDATION_Y-.25,-distance),Vector3(139.0,.50,SECTOR))
	for plot in 3:
		var along := SECTOR*float(index)+10.5+23.9*float(plot)
		var district := (index+1)*3+plot
		var west := _plot(g,along,-1.0,district,random,nivalis_anchors)
		var east := _plot(g,along+random.randf_range(-2.3,2.3),1.0,district+3,random,nivalis_anchors)
		var elevation := [-8.5,-17.5,-12.9][posmod(district,3)] as float
		var has_visitors := include_tourists and plot == 0 and index in PROMENADE_SPANS
		_skywalk(g,Vector3(west,elevation,-along-3.3),Vector3(east,elevation,-along+2.8),district,true,has_visitors)
		if plot==1:
			_skywalk(g,Vector3(west,MARKET-1.05,-along+6.9),Vector3(east,MARKET-1.05,-along+5.4),district+1)
			var lamp_side := -1.0 if index%2==0 else 1.0
			var facade_x := west if lamp_side<0.0 else east
			_district_fixture(g,Vector3(facade_x,-5.9,-along+5.6),lamp_side,zone)
			if index in [1,4,7]:
				_utility_span(g,west,east,-along-6.5,zone)
	for side: float in [-1.0,1.0]:
		_market_row(g,index,side,zone,random)
		for rank in 2:
			for i in 2:
				var along := index*SECTOR+12.0+float(i)*35.5+float(rank)*9.3
				var site := Vector3(ROUTE.axis(along)+side*(48.0+float(rank)*31.0+random.randf_range(-4,4)),FOUNDATION_Y,-along)
				var size := Vector3(random.randf_range(13.5,22),random.randf_range(56,110),random.randf_range(16.0,26.0))
				_tower(g,site,size,posmod((index+1)*3+i+rank,4),float(index*7+rank+i),.62)
	_market.build(g,SECTOR*float(index),index,zone)
	if _skywalk_visitors != null:
		_skywalk_visitors.flush(g.root)
	if GUIDEWAYS.SERVICES.has(index):
		_guideways.add_enclosed_service(g.root, index, MARKET - 5.0)
	NIVALIS_ADS.build_air_chase_sector(g,index,nivalis_anchors)
	TRADE_SIGNS.flush(g)
	g.flush()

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

func _utility_span(g: SET, west: float, east: float, z: float, zone: int) -> void:
	# The signals hang overhead, well clear of the taxi's flight layer.
	var y := 9.4
	var width := east-west
	var mid := (west+east)*.5
	for side: float in [-1.0,1.0]:
		var x := west+.23 if side<0.0 else east-.23
		g.box("signal_steel",Vector3(x,1.20,z),Vector3(.64,16.7,1.12))
		for bolt_y: float in [-6.3,-2.83,2.48]:
			g.box("plant_sill",Vector3(x+side*.29,bolt_y,z),Vector3(.91,.25,.96))
		g.rod("iron",Vector3(x,y-2.2,z),Vector3(x-side*2.7,y-.37,z),.204)
	for rail_z: float in [z-.295,z+.295]:
		g.box("signal_steel",Vector3(mid,y,rail_z),Vector3(width+.42,.38,.224))
		g.box("signal_steel",Vector3(mid,y+.234,rail_z),Vector3(width+.50,.104,.28))
	for joint in range(1,7):
		g.box("plant_sill",Vector3(lerpf(west,east,float(joint)/7.0),y-.174,z),Vector3(.25,.09,.76))
	g.rod("black",Vector3(west,y-.305,z-.16),Vector3(east,y-.305,z-.16),.054)
	for x: float in [west+width*.28,east-width*.28]:
		var lamp := Vector3(x,y-.58,z+.295)
		g.box("plant_oxide",lamp,Vector3(.51,.98,.263))
		g.globe("neon_jade" if zone!=1 else "neon_amber",lamp+Vector3(0,.215,.147),Vector3(.253,.253,.06))
		g.globe("oxblood",lamp+Vector3(0,-.10,.147),Vector3(.253,.253,.06))
		g.box("service_lens",lamp+Vector3(0,-.455,.10),Vector3(.214,.041,.088))

func _district_fixture(g: SET, support: Vector3, side: float, zone: int) -> void:
	# A single high fixture ties the upper wall to its lower service landing.
	var lens := support+Vector3(-side*1.48,.11,0)
	g.box("plant_sill",support,Vector3(.36,.96,.69))
	g.rod("chase_steel",support,lens,.23)
	g.rod("chase_steel",support-Vector3.UP*.39,lens,.12)
	g.box("chase_steel",lens,Vector3(.69,.28,.85))
	g.box("service_lens" if zone==1 else "waymark",lens-Vector3.UP*.147,Vector3(.53,.063,.67))
	var focus := lens+Vector3(-side*4.4,-17.2,-3.74)
	var tint := DISTRICT_LIGHTS[zone] as Color
	LIGHTING._wash(g.root,"DistrictDownlight",lens-Vector3.UP*.21,focus,tint,18.5,29.0,36.0,1.28)
	LIGHTING._fog(g.root,"LowerCanyonAir",focus+Vector3(0,-1.3,0),Vector3(25,27,37),
		.013,Color("9baeb8"),Color("0a1116"),Vector3(.42,.50,.39))

func _plot(g: SET, along: float, side: float, district: int, random: RandomNumberGenerator,
		anchors: Array[Dictionary] = []) -> float:
	var inner := ROUTE.axis(along)+side*random.randf_range(12.4,16.25)
	var width := random.randf_range(15.5,22.0)
	var frontage := random.randf_range(19.3,22.1)
	var podium_top := random.randf_range(-3.2,3.0)
	anchors.append({"along": along, "inner_x": inner, "podium_top": podium_top, "side": side, "width": width, "frontage": frontage})
	var base_point := Vector3(inner+side*width*.5,FOUNDATION_Y,-along)
	var podium_height := podium_top-FOUNDATION_Y
	var wall := WALLS[district%WALLS.size()] as String
	g.box(wall,base_point+Vector3.UP*podium_height*.5,Vector3(width,podium_height,frontage))
	_podium_roof(g,Vector3(base_point.x,podium_top,base_point.z),Vector2(width,frontage),side,district)
	g.box("chase_steel",Vector3(inner-side*.13,podium_top+.12,-along),Vector3(.22,.31,frontage+.20))
	var roof_height := random.randf_range(14.0,36.0) if district%4!=2 else random.randf_range(4.0,8.0)
	var tower_foot := Vector3(base_point.x+side*1.4,podium_top+.19,base_point.z+random.randf_range(-.8,.8))
	var crown := Vector3(width-3.1,roof_height,frontage-3.25)
	if district%4==2:
		_roof_plant(g,tower_foot,crown,side,district)
	else:
		_tower(g,tower_foot,crown,district%4,along*.33+side,.85)

	var yaw := -side*PI*.5
	var inward := Vector3(-side,0,0)
	var retail := side>0.0 and district==RETAIL_DISTRICT
	var workshop := side<0.0 and district==WORKSHOP_DISTRICT
	var gallery_bands := PackedVector2Array()
	for seam: float in [-.43,-.22,.24,.43]:
		var panel_edge := Vector3(inner-side*.031,(podium_top+FOUNDATION_Y)*.5,-along+frontage*seam)
		g.box("chase_steel",panel_edge,Vector3(.063,podium_height-.54,.095 if absf(seam)<.3 else .202))
	for tier in 8:
		var y := -42.5+float(tier)*6.23
		if y+1.2>podium_top:
			break
		var retail_floor := retail and tier==5
		var workshop_floor := workshop and tier==6
		if not retail_floor:
			for span in range(2 if workshop_floor else 0,4):
				var z := -along+(float(span)-1.5)*4.53
				if (district+tier*2+span)%8!=0:
					g.window(posmod(district+tier+span*2,7),Vector3(inner,y,z),Vector2(2.85,1.84),yaw,Vector2(3.22,2.32),wall)
		var ledge := Vector3(inner,y-1.6,-along)+inward*.23
		g.box("iron",ledge,Vector3(.62,.37,frontage-.48))
		var gallery := (tier+district)%3==0
		if gallery:
			_bay_gallery(g,inner,side,y-1.45,-along,frontage-.5)
			gallery_bands.append(Vector2(y-1.68,y+(1.24 if tier in [4,5] else -.10)))
		if retail_floor:
			_retail_front(g,Transform3D(Basis(Vector3.UP,yaw),Vector3(inner,y,-along)),frontage*.76)
			gallery_bands.append(Vector2(y-1.31,y+1.33))
		elif workshop_floor:
			var bay := Transform3D(Basis(Vector3.UP,yaw),Vector3(inner,y,-along-4.53)+inward*.14)
			_workshop_grille(g,bay,Vector2(7.46,1.82))
			var intake := bay*Vector3(2.47,1.0,.48)
			g.rod("plant_oxide",intake,intake+Vector3.UP*1.47,.39)
			g.rod("roof_flashing",intake+Vector3.UP*1.47,intake+Vector3.UP*1.47-inward*.66,.39)
			gallery_bands.append(Vector2(y-1.02,y+2.67))
		elif gallery and tier in [4,5]:
			_gallery_shop(g,Vector3(inner,y-1.26,-along+frontage*.19),side,district)
		elif tier==5 or (tier==6 and district%2==0):
			_storefront_band(g,Vector3(inner,y,-along-4.3),side,frontage*.48,district)
	for z: float in [-along-frontage*.43,-along+frontage*.43]:
		for i in 2:
			var pipe := Vector3(inner-side*(.42+float(i)*.30),-31.7,z-float(i)*.31)
			g.rod("zinc",pipe-Vector3.UP*14.3,pipe+Vector3.UP*22.4,.21+float(i)*.06)
			for y: float in [-34.5,-22.0,-6.5]:
				g.box("iron",Vector3(pipe.x,y,pipe.z),Vector3(.52,.22,.57))

	var style := posmod(district,4)
	var mount := Vector3(inner,random.randf_range(-3.2,3.0),-along+4.6)
	_commercial_sign(g,mount,side,district,style)
	_commercial_sign(g,Vector3(inner,-20.1,-along-5.7),side,district+5,2+(district%2))
	var approach := Vector3(base_point.x,0,base_point.z+frontage*.5)
	_approach_wall(g,approach,width,podium_top,side,district,wall)
	NEON.add_frontage(g,Vector3(inner,podium_top,-along),approach,side,frontage,width,district,gallery_bands)
	if district%2==0:
		# A second face is aimed down the corridor so the artwork reads at approach distance.
		var end_face := Vector3(inner+side*4.6,-7.0,approach.z+.17)
		var trim := "neon_rose" if style==0 else "neon_blue"
		_ad_panel(g,Transform3D(Basis.IDENTITY,end_face),Vector2(5.5,7.5),district%6,trim)
		if district%3!=1:
			LIGHTING._wash(g.root,"BillboardBounce",end_face+Vector3(-side*2.1,-1.1,3.4),
				end_face+Vector3(side*.30,-4.3,0),Color("d47b91") if style==0 else Color("6aadc2"),
				4.0,11.8,47.0,.30)
	return inner

func _podium_roof(g: SET, at: Vector3, size: Vector2, side: float, district: int) -> void:
	var style := posmod(district+floori(float(district)/3.0)+(1 if side>0.0 else 0),FINISH.ROOFS.size())
	var skin := FINISH.ROOFS[style] as String
	g.box(skin,at+Vector3.UP*.11,Vector3(size.x+.28,.26,size.y+.27))
	var surface := at+Vector3.UP*.242
	var exposure_x := -side*(size.x*.5-1.10)
	var detail_z := size.y*(.25 if district%2==0 else -.26)
	match style:
		0:
			# Rolled membrane overlaps in one direction. Only the serviced corner has a patch.
			for offset: float in [-.36,.9,2.56]:
				var x := exposure_x+side*offset
				g.box("roof_patch",surface+Vector3(x,.007,0),Vector3(.079,.014,size.y+.02))
			g.box("roof_patch",surface+Vector3(exposure_x+.27,.017,detail_z),Vector3(1.04,.028,2.61),.085*side)
		1:
			# Poured roof, with broad expansion breaks and an inset drain by the edge.
			for offset: float in [-.283,.16]:
				g.box("signal_steel",surface+Vector3(0,.003,size.y*offset),Vector3(size.x+.056,.009,.046))
			var drain := surface+Vector3(exposure_x,0,detail_z)
			g.box("plant_sill",drain+Vector3.UP*.018,Vector3(.62,.031,.72))
			g.box("black",drain+Vector3.UP*.038,Vector3(.49,.015,.59))
			for bar in 3:
				g.box("roof_flashing",drain+Vector3(0,.052,(float(bar)-1.0)*.152),Vector3(.50,.036,.038))
		2:
			# Standing seam roof. The raised folds follow the run of the sheet.
			for panel in range(1,10):
				var x := (float(panel)/10.0-.5)*size.x+side*.12
				g.box("roof_flashing",surface+Vector3(x,.043,0),Vector3(.074,.090,size.y+.059))
			g.box("plant_sill",surface+Vector3(exposure_x,.16,detail_z),Vector3(.79,.29,1.18))
			g.box("roof_zinc",surface+Vector3(exposure_x,.335,detail_z),Vector3(.88,.089,1.28))
	for edge: float in [-1.0,1.0]:
		g.box("roof_flashing",surface+Vector3(0,.019,edge*(size.y*.5+.09)),Vector3(size.x+.27,.071,.072))

func _approach_wall(g: SET, at: Vector3, width: float, top: float, side: float, district: int, finish: String) -> void:
	var frame := Transform3D(Basis.IDENTITY,at)
	var has_billboard := district%2==0
	var service := district%3==1
	var workshop := side<0.0 and district==WORKSHOP_DISTRICT
	var bottom := -39.0
	# The end of each podium has deeper load-bearing edges and a different layout from the street-facing windows.
	for edge: float in [-1.0,1.0]:
		var x := edge*(width*.5-.50)
		_panel_box(g,frame,finish,Vector3(x,(top+bottom)*.5,.18),Vector3(.97,top-bottom,.51))
		_panel_box(g,frame,"plant_sill",Vector3(x,top-.68,.47),Vector3(.88,.20,.121))
	_panel_box(g,frame,"plant_sill",Vector3(0,top-.38,.17),Vector3(width+.17,.31,.52))

	for level in 5:
		var y := top-4.0-float(level)*6.24
		_panel_box(g,frame,finish,Vector3(0,y-1.52,.079),Vector3(width-.60,.32,.36))
		for group in 2:
			var x := side*width*(.255 if group==0 else -.212)
			if group==1 and has_billboard and absf(y+7.0)<5.15:
				continue
			var span := Vector2(width*(.249 if group==0 else .213),1.52)
			var bay := frame.translated_local(Vector3(x,y,.39))
			_panel_box(g,bay,"chase_steel",Vector3(0,0,-.323),Vector3(span.x+.32,span.y+.31,.12))
			if workshop and group==0 and level<2:
				_workshop_grille(g,bay,span)
			else:
				_plant_opening(g,bay,span,service and group==0 and level%2==0)
	if service:
		var duct := at+Vector3(side*width*(.10 if workshop else -.045),top-1.05,.57)
		g.rod("plant_oxide",duct,Vector3(duct.x,bottom+.52,duct.z),.39)
		for offset: float in [5.25,12.80,23.60,32.3]:
			g.box("iron",duct-Vector3.UP*offset,Vector3(.68,.15,.58))
		if workshop:
			var riser := duct+Vector3(.76,1.12,.19)
			var upper := riser+Vector3.UP*1.24
			var elbow := upper+Vector3.FORWARD*1.17
			g.rod("plant_sill",upper,riser-Vector3.UP*16.3,.51)
			g.rod("roof_flashing",upper,elbow,.51)
			g.rod("plant_sill",elbow,elbow-Vector3.UP*1.06,.51)
			for offset: float in [4.8,10.1,15.2]:
				g.box("chase_steel",riser-Vector3.UP*offset-Vector3.BACK*.26,Vector3(.64,.15,1.16))
	var fixture := Vector3(side*width*.245,top-(2.74 if workshop else 3.0),1.28 if workshop else .57)
	if workshop:
		_panel_box(g,frame,"signal_steel",fixture-Vector3.BACK*.76,Vector3(.22,.18,1.43))
	_panel_box(g,frame,"chase_steel",fixture,Vector3(1.05,.19,.73))
	_panel_box(g,frame,"service_lens" if service else "waymark",fixture+Vector3(0,-.105,.13),Vector3(.83,.042,.47))
	LIGHTING._wash(g.root,"PodiumWorkLight",frame*(fixture+Vector3(0,-.17,.26)),
		frame*Vector3(fixture.x,top-8.2,.04),Color("f3ba86") if service else Color("89bcc6"),
		5.4,10.2,51.0,.15)

func _workshop_grille(g: SET, bay: Transform3D, size: Vector2) -> void:
	_panel_box(g,bay,"plant_oxide",Vector3(0,0,.32),Vector3(size.x+.30,size.y+.04,.75))
	_panel_box(g,bay,"black",Vector3(0,0,.715),Vector3(size.x-.27,size.y-.23,.045))
	for slat in 6:
		var y := (float(slat)-2.5)*(size.y-.29)/6.0
		_panel_box(g,bay,"plant_sill",Vector3(0,y,.763),Vector3(size.x-.24,.078,.12))
	_panel_box(g,bay,"roof_flashing",Vector3(0,size.y*.5+.011,.54),Vector3(size.x+.47,.14,1.13))

func _retail_front(g: SET, frame: Transform3D, width: float) -> void:
	_panel_box(g,frame,"storefront_wall",Vector3(0,0,.105),Vector3(width,2.42,.25))
	var bay := (width-.58)*.25
	for window in 4:
		var x := (float(window)-1.5)*bay
		var opening := Vector3(x,.104,.261)
		_panel_box(g,frame,"signal_steel",opening,Vector3(bay-.25,1.61,.13))
		if window==3:
			for slat in 7:
				_panel_box(g,frame,"plant_enamel",opening+Vector3(0,(float(slat)-3.0)*.18,.092),
					Vector3(bay-.32,.163,.105))
		else:
			g.piece(g.pane_mesh,"plant_glass",frame*(opening+Vector3.BACK*.083),
				Vector3(bay-.40,1.42,1),frame.basis)
			_panel_box(g,frame,"plant_sill",opening+Vector3(bay*.23,0,.105),Vector3(.080,1.48,.093))
		if window>0:
			_panel_box(g,frame,"old_mineralwall",Vector3(x-bay*.50,0,.273),Vector3(.28,2.32,.42))
	_panel_box(g,frame,"plant_sill",Vector3(0,-.91,.32),Vector3(width,.16,.63))
	_panel_box(g,frame,"roof_zinc",Vector3(0,1.19,.63),Vector3(width+.22,.17,1.39))
	_panel_box(g,frame,"roof_flashing",Vector3(0,1.12,1.30),Vector3(width+.20,.27,.13))
	_panel_box(g,frame,"service_lens",Vector3(-bay,.996,1.255),Vector3(bay*1.55,.058,.12))

func _storefront_band(g: SET, wall: Vector3, side: float, extent: float, district: int) -> void:
	var yaw := -side*PI*.5
	var face := Transform3D(Basis(Vector3.UP,yaw),wall+Vector3(-side*.27,-1.02,0))
	var strip := TUBES[district%4] as String
	_panel_box(g,face,"plant_sill",Vector3(0,0,0),Vector3(extent-.55,2.40,.51))
	var bay := (extent-.75)/4.0
	for i in 4:
		var span := (float(i)-1.5)*bay
		_panel_box(g,face,"black",Vector3(span,.04,.29),Vector3(bay-.22,1.87,.16))
		if (i+district)%5!=0:
			g.piece(g.pane_mesh,"plant_glass",face*Vector3(span,.16,.382),Vector3(bay-.39,1.43,1),face.basis)
			_panel_box(g,face,"plant_sill",Vector3(span-.12,.12,.42),Vector3(.082,1.53,.08))
	_panel_box(g,face,"chase_steel",Vector3(0,1.16,.28),Vector3(extent-.60,.23,.61))
	_panel_box(g,face,strip,Vector3(-extent*.30,1.15,.60),Vector3(extent*.19,.068,.036))

func _gallery_shop(g: SET, wall: Vector3, side: float, district: int) -> void:
	var style := posmod(district,4)
	var yaw := -side*PI*.5
	var frame := Transform3D(Basis(Vector3.UP,yaw),wall)
	var width := 5.84+float(style)*.47
	var finish := SHEETS[style] as String
	_panel_box(g,frame,"storefront_wall",Vector3(0,1.14,.43),Vector3(width,2.29,.92))
	_panel_box(g,frame,finish,Vector3(0,.43,.91),Vector3(width-.066,.85,.14))
	for bay in 3:
		var x := (float(bay)-1.0)*width*.308
		var size := Vector3(width*.272,1.044,1)
		_panel_box(g,frame,"black",Vector3(x,1.42,.916),Vector3(size.x+.14,1.18,.11))
		g.piece(g.pane_mesh,"plant_glass",frame*Vector3(x,1.423,.984),size,frame.basis)
		_panel_box(g,frame,"plant_sill",Vector3(x+size.x*.18,1.427,1.00),Vector3(.061,1.05,.058))
	_panel_box(g,frame,"plant_sill",Vector3(0,.924,1.005),Vector3(width-.07,.11,.27))
	var eaves := frame.translated_local(Vector3(0,2.292,.73))
	_panel_box(g,eaves,"signal_steel",Vector3.ZERO,Vector3(width+.18,.21,1.65))
	g.piece(_corrugated_roof,finish+"_roof",eaves*Vector3(0,.099,0),Vector3(width+.23,.19,1.71),eaves.basis)
	_panel_box(g,eaves,"signal_steel",Vector3(0,-.183,.846),Vector3(width*.56,.40,.078))
	STREET_SIGNS.place_face(g,eaves,Vector3(0,-.183,.895),Vector2(width*.52,.36),"s",district)
	_panel_box(g,eaves,"service_lens",Vector3(-width*.35,-.139,.62),Vector3(.55,.051,.14))
	LIGHTING._wash(g.root,"GalleryStoreLamp",eaves*Vector3(-width*.35,-.201,.76),
		frame*Vector3(-width*.24,.15,.86),Color("f9be8b"),5.0,5.6,52.0,.21)

func _tower(g: SET, footing: Vector3, extent: Vector3, form: int, variation: float, office: float) -> void:
	var tower := CORRIDOR._city_block(g,_windows,3 if form==2 else form,footing,extent)
	tower.set_instance_shader_parameter(&"variation",variation)
	tower.set_instance_shader_parameter(&"office",office*[.67,.88,.54,.73][form])
	tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.root.add_child(tower)

func _roof_plant(g: SET, at: Vector3, extent: Vector3, side: float, district: int) -> void:
	var size := Vector3(extent.x*.88,extent.y-.34,extent.z*.90)
	var roof := at+Vector3.UP*size.y
	var residential := side<0.0 and district==RESIDENTIAL_DISTRICT
	var facade := "old_sootwall" if residential else FINISH.PLANT_WALLS[district%3] as String
	g.box("plant_sill",at+Vector3.UP*.165,Vector3(size.x+.38,.34,size.z+.41))
	g.box("plant_sill",roof+Vector3.UP*.112,Vector3(size.x+.52,.28,size.z+.53))
	var cap := "roof_roll" if district%3==1 else ("roof_zinc" if district%3==2 else "roof_cast")
	g.box(cap,roof+Vector3.UP*.268,Vector3(size.x+.36,.10,size.z+.36))
	for rim: float in [-1.0,1.0]:
		g.box("plant_sill",roof+Vector3(rim*(size.x*.50+.14),.378,0),Vector3(.14,.16,size.z+.51))
		g.box("plant_sill",roof+Vector3(0,.378,rim*(size.z*.50+.14)),Vector3(size.x+.13,.16,.14))
	var hatch := roof+Vector3(-side*size.x*.20,.387,size.z*.16)
	g.box("roof_service",hatch,Vector3(2.48,.14,1.67))
	g.box("chase_steel",hatch+Vector3.UP*.086,Vector3(1.89,.071,1.18))
	g.box("iron",hatch+Vector3(.54,.136,.25),Vector3(.22,.07,.25))
	var fan := roof+Vector3(side*size.x*.19,.78,-size.z*.14)
	g.box("roof_service",fan-Vector3.UP*.33,Vector3(3.58,.34,2.19))
	g.box("plant_oxide",fan,Vector3(3.28,.74,1.96))
	g.box("plant_sill",fan+Vector3(0,.40,0),Vector3(3.33,.13,2.02))
	g.box("black",fan+Vector3(0,.015,.985),Vector3(2.96,.48,.043))
	for slat in 4:
		g.box("plant_sill",fan+Vector3(0,-.15+float(slat)*.115,1.011),Vector3(2.92,.047,.084))
	for outlet: float in [-.63,.66]:
		var exhaust := fan+Vector3(outlet,.61,-.17)
		g.drum("plant_sill",exhaust,Vector3(.54,.44,.54))
		g.drum("black",exhaust+Vector3.UP*.23,Vector3(.46,.025,.46))
	var duct_start := fan+Vector3(-side*1.58,.02,-.48)
	var duct_end := roof+Vector3(-side*size.x*.14,duct_start.y-roof.y,-size.z*.14-.48)
	g.rod("plant_sill",duct_start,duct_end,.41)
	g.rod("plant_sill",duct_end,duct_end-Vector3.UP*.46,.41)

	_plant_face(g,Transform3D(Basis(Vector3.UP,-side*PI*.5),at+Vector3(-side*size.x*.5,0,0)),
		size.z,size.y,facade,district,residential)
	_plant_face(g,Transform3D(Basis.IDENTITY,at+Vector3(0,0,size.z*.5)),
		size.x,size.y,facade,district+1,residential)
	g.box(facade,at+Vector3(side*(size.x*.5-.15),size.y*.5,0),Vector3(.30,size.y,size.z))
	g.box(facade,at+Vector3(0,size.y*.5,-size.z*.5+.15),Vector3(size.x,size.y,.30))

func _plant_face(g: SET, frame: Transform3D, width: float, height: float, facade: String, seed: int,
		residential: bool) -> void:
	# Solid spandrels and piers leave openings where the glazing sits behind the wall plane.
	var floors := 2 if height>=5.1 else 1
	var bays := clampi(roundi((width-1.3)/3.7),2,4)
	var pitch := (width-1.3)/float(bays)
	var opening_height := minf(2.01 if residential else 1.54,(height-.75)*(.69 if residential else .59)/float(floors))
	var lower := .31
	for band in floors:
		var y := height*.53 if floors==1 else height*(.28+float(band)*.45)
		var sill := y-opening_height*.5
		var head := y+opening_height*.5
		_plant_panel(g,frame,facade,-width*.5,width*.5,lower,sill)
		var previous := -width*.5
		for bay in bays:
			var x := (float(bay)+.5)*pitch-width*.5+.65
			var balcony := residential and posmod(seed+bay+band,2)==0
			var vent := not residential and posmod(seed+bay*2+band*3,7)==1
			var aperture := Vector2(pitch*(.62 if vent or (residential and not balcony) else .80),opening_height)
			_plant_panel(g,frame,facade,previous,x-aperture.x*.5,sill,head)
			_plant_opening(g,frame.translated_local(Vector3(x,y,0)),aperture,vent)
			if balcony:
				_roof_balcony(g,frame.translated_local(Vector3(x,sill-.13,0)),aperture)
			previous = x+aperture.x*.5
			if posmod(seed+band+bay,4)==0:
				g.piece(g.pane_mesh,"runoff",frame*Vector3(x,sill-.33,.008),Vector3(aperture.x*.86,.56,1),frame.basis)
		_plant_panel(g,frame,facade,previous,width*.5,sill,head)
		lower = head
	_plant_panel(g,frame,facade,-width*.5,width*.5,lower,height)
	for edge: float in [-1.0,1.0]:
		_panel_box(g,frame,"plant_sill",Vector3(edge*(width*.5-.135),height*.50,.013),Vector3(.19,height,.081))
	if seed%3!=2 and not residential:
		var fixture := Vector3(width*.16,height-.38,.27)
		_panel_box(g,frame,"chase_steel",fixture,Vector3(.69,.21,.52))
		_panel_box(g,frame,"service_lens",fixture+Vector3(0,-.12,.11),Vector3(.51,.049,.31))
		LIGHTING._wash(g.root,"PlantWorkLight",frame*(fixture+Vector3(0,-.177,.14)),
			frame*Vector3(fixture.x,height-2.6,-.017),Color("f0cca4"),3.6,5.2,42.0,.09)

func _roof_balcony(g: SET, frame: Transform3D, aperture: Vector2) -> void:
	var width := aperture.x+.35
	_panel_box(g,frame,"plant_cast",Vector3(0,0,.38),Vector3(width,.19,.87))
	_panel_box(g,frame,"roof_zinc",Vector3(0,aperture.y+.25,.31),Vector3(width+.09,.12,.68))
	var foot := Vector3(width*.5-.13,.11,.69)
	var left := Vector3(-foot.x,foot.y,foot.z)
	g.rail(frame*left,frame*foot,2)
	for edge: float in [-1.0,1.0]:
		var corner := Vector3(foot.x*edge,foot.y,foot.z)
		g.rail(frame*corner,frame*Vector3(corner.x,corner.y,.13),1)

static func _plant_panel(g: SET, frame: Transform3D, finish: String,
		left: float, right: float, low: float, high: float) -> void:
	_panel_box(g,frame,finish,Vector3((left+right)*.5,(low+high)*.5,-.15),Vector3(right-left,high-low,.30))

func _plant_opening(g: SET, frame: Transform3D, size: Vector2, vent: bool) -> void:
	for edge: float in [-1.0,1.0]:
		_panel_box(g,frame,"plant_sill",Vector3(edge*(size.x*.5-.051),0,-.11),Vector3(.102,size.y,.27))
		_panel_box(g,frame,"chase_steel",Vector3(0,edge*(size.y*.5-.052),-.12),Vector3(size.x-.202,.104,.251))
	_panel_box(g,frame,"plant_sill",Vector3(0,-size.y*.5-.043,-.067),Vector3(size.x+.19,.090,.48))
	if vent:
		_panel_box(g,frame,"black",Vector3(0,0,-.224),Vector3(size.x-.189,size.y-.192,.068))
		for slat in 5:
			var y := (float(slat)-2.0)*(size.y-.25)/5.0
			_panel_box(g,frame,"plant_sill",Vector3(0,y,-.154),Vector3(size.x-.226,.092,.11))
		return
	g.piece(g.pane_mesh,"plant_glass",frame*Vector3(0,0,-.205),Vector3(size.x-.187,size.y-.191,1),frame.basis)
	_panel_box(g,frame,"chase_steel",Vector3(-size.x*.095,0,-.175),Vector3(.071,size.y-.196,.078))
	_panel_box(g,frame,"plant_sill",Vector3(0,size.y*.24,-.18),Vector3(size.x-.187,.056,.071))

func _bay_gallery(g: SET, face: float, side: float, height: float, z: float, extent: float) -> void:
	var deck := Vector3(face-side*1.14,height,z)
	g.box("signal_steel",deck,Vector3(2.33,.38,extent))
	var walking := deck+Vector3(side*.113,.204,0)
	g.box("gallery_tread",walking,Vector3(1.81,.038,extent-.07))
	var gutter := deck+Vector3(-side*.929,.204,0)
	g.box("black",gutter,Vector3(.205,.039,extent-.126))
	g.box("roof_flashing",gutter+Vector3(-side*.112,.026,0),Vector3(.056,.071,extent-.067))
	for outlet in 3:
		var cover := gutter+Vector3(0,.033,(float(outlet)-1.0)*extent*.31)
		g.box("plant_sill",cover,Vector3(.192,.035,.78))
	var rail_x := face-side*2.28
	g.rail(Vector3(rail_x,height+.24,z-extent*.50),Vector3(rail_x,height+.24,z+extent*.50),5)
	for bay: float in [-.32,.32]:
		var end := Vector3(rail_x,height-.15,z+extent*bay)
		g.rod("iron",end,Vector3(face,height-1.60,end.z),.24)
	for mark: float in [-.37,0.0,.37]:
		g.box("waymark",Vector3(rail_x,height-.065,z+extent*mark),Vector3(.073,.050,.74))

func _skywalk(g: SET, left: Vector3, right: Vector3, variant: int, wall_portals := true,
		has_visitors := false) -> void:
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
	if _district_study:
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
	elif has_visitors:
		var frame := bridge.transform
		var span_at_center := minf(run*.23, 5.8)
		_skywalk_visitors.walk(g.root,frame*Vector3(-.36,.031,-span_at_center),
			frame*Vector3(-.36,.031,span_at_center),690+variant*19,.90,PATRONS.Outfit.TOURIST)
		_skywalk_visitors.idle(g.root,frame*Vector3(.52,.031,span_at_center*.28),
			928+variant*33,Vector3(-.28,0,1),PATRONS.Outfit.TOURIST_2)
	if wall_portals:
		_portal(g,left,-1.0,variant%4)
		_portal(g,right,1.0,variant%4)

static func _promenade_floodlight(g: SET, bridge: Transform3D, mount: Vector3, sector: int) -> void:
	# The girder carries a shielded lamp that throws light along the lower trusses.
	var downstream := -mount.z+(41.0 if sector in [6,12] else 34.0)
	var target := Vector3(ROUTE.market_axis(downstream,true),-30.4 if sector in [0,9] else -34.5,-downstream)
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

func _commercial_sign(g: SET, wall: Vector3, side: float, district: int, style: int) -> void:
	var yaw := -side*PI*.5
	var frame := Transform3D(Basis(Vector3.UP,yaw),wall)
	var display := NAMES[posmod(district,NAMES.size())] as String
	var tint := GLOWS[style] as Color
	var neon := TUBES[style] as String
	match style:
		0:
			_ad_panel(g,frame,Vector2(6.9,8.65),district%6,neon)
		1:
			_panel_box(g,frame,"iron",Vector3(0,0,.35),Vector3(2.14,7.18,.69))
			_panel_box(g,frame,"tin_red",Vector3(0,0,.725),Vector3(1.89,6.94,.115))
			for edge: float in [-.91,.91]:
				_panel_box(g,frame,neon,Vector3(edge,0,.802),Vector3(.055,6.72,.051))
			STREET_SIGNS.place_face(g,frame,Vector3(0,0,.792),Vector2(1.72,6.68),"v",district)
		2:
			_panel_box(g,frame,"tin_ochre",Vector3(0,0,.15),Vector3(6.1,1.66,.28))
			_panel_box(g,frame,neon,Vector3(0,-.74,.33),Vector3(5.85,.058,.07))
			STREET_SIGNS.place_face(g,frame,Vector3(0,.03,.305),Vector2(5.86,1.46),"h",district)
		_:
			_panel_box(g,frame,"iron",Vector3(0,0,.16),Vector3(3.88,1.46,.28))
			_panel_box(g,frame,neon,Vector3(0,-.68,.33),Vector3(3.56,.058,.07))
			STREET_SIGNS.place_face(g,frame,Vector3(0,.02,.315),Vector2(3.64,1.22),"s",district)
	if style==0 or (style==1 and district%3==0):
		var key_tint := Color("bc6b83") if district%3==0 else Color("7bbfb9")
		LIGHTING._wash(g.root,"AdvertWallWash",frame*Vector3(0,.49,3.16),wall+Vector3.DOWN*2.20,
			key_tint,6.25 if style==0 else 4.4,11.4,42.0,.34)

func _ad_panel(g: SET, frame: Transform3D, size: Vector2, campaign: int, trim: String) -> void:
	_panel_box(g,frame,"iron",Vector3(0,0,.19),Vector3(size.x+.32,size.y+.22,.42))
	g.piece(g.pane_mesh,ADS._art_finish(campaign),frame*Vector3(0,0,.423),Vector3(size.x,size.y,1),frame.basis)
	for side: float in [-1.0,1.0]:
		_panel_box(g,frame,trim,Vector3(side*(size.x*.5+.075),0,.467),Vector3(.055,size.y,.073))
	_panel_box(g,frame,"zinc",Vector3(0,-size.y*.5-.19,.18),Vector3(size.x+.30,.145,.66))

func _market_row(g: SET, index: int, side: float, zone: int, random: RandomNumberGenerator) -> void:
	for landing in 4:
		var distance := index*SECTOR+9.0+float(landing)*18.0
		var market_x := ROUTE.market_axis(distance)+side*8.55
		var deck := Vector3(market_x,MARKET-.40,-distance)
		g.box("canyon_deck",deck,Vector3(7.85,.80,17.20))
		var edge := market_x-side*3.84
		g.rail(Vector3(edge,MARKET,-distance-8.30),Vector3(edge,MARKET,-distance+8.25),6)
		for support: float in [-5.8,5.8]:
			var z := -distance+support
			g.rod("iron",Vector3(edge,MARKET-.52,z),Vector3(market_x+side*3.20,MARKET-3.8,z),.29)
		for offset: float in [-4.25,4.25]:
			var post := Vector3(edge+side*.52,MARKET+5.86,-distance+offset)
			var head := post+Vector3(side*1.04,0,0)
			g.rod("zinc",post,post-Vector3.UP*5.83,.135)
			g.rod("chase_steel",post,head,.106)
			g.box("chase_steel",head,Vector3(.43,.18,.62))
			g.box("warm_window",head-Vector3.UP*.10,Vector3(.35,.046,.51))
			var focus := Vector3(market_x+side*.48,MARKET+2.96,head.z)
			var tint := Color("ffc083") if zone==1 else Color("ffe0b4")
			if zone==2 and landing%2==0:
				tint = Color("ccd2b8")
			LIGHTING._wash(g.root,"StallRoofLamp",head-Vector3.UP*.16,focus,
				tint,10.6 if zone==1 else 9.8,8.55,62.0,.18)
	for stall in 11:
		var along := index*SECTOR+3.7+float(stall)*6.12
		var plot_mid := index*SECTOR+9.0+floorf((along-index*SECTOR)/18.0)*18.0
		var site := Vector3(ROUTE.market_axis(plot_mid)+side*random.randf_range(7.75,9.35),MARKET,-along)
		var width := random.randf_range(3.5,5.7)
		var depth := random.randf_range(3.5,5.65)
		var height := random.randf_range(2.27,3.55)
		var finish := SHEETS[posmod(stall+index+(0 if side>0.0 else 2),4)] as String
		var roof_turn := Basis(Vector3.FORWARD,side*random.randf_range(.05,.14))
		var yaw := -side*PI*.5
		if stall%4 in [0,3]:
			var shop := Transform3D(Basis(Vector3.UP,yaw),site+Vector3(-side*width*.44,0,0))
			_market.stall(g,shop,Vector2(depth,width*.80),1 if stall%4==0 else zone,stall+index*11)
			continue
		g.box("storefront_wall" if stall%3==1 else finish,site+Vector3.UP*height*.49,Vector3(width,height,depth))
		g.piece(g.box_mesh,"chase_steel",site+Vector3.UP*(height+.052),Vector3(width+.35,.18,depth+.38),roof_turn)
		g.piece(_corrugated_roof,finish+"_roof",site+Vector3.UP*(height+.14),Vector3(width+.55,.25,depth+.50),roof_turn)
		var seam := roof_turn*Vector3(0,.13,depth*.24)
		g.piece(g.box_mesh,"chase_steel",site+Vector3.UP*(height+.14)+seam,Vector3(width+.42,.045,.073),roof_turn)
		var face := site+Vector3(-side*(width*.5+.052),1.43,0)
		var counter := Transform3D(Basis(Vector3.UP,yaw),face)
		_panel_box(g,counter,"iron",Vector3(0,0,0),Vector3(depth*.81,1.73,.18))
		_panel_box(g,counter,"cold_window" if stall%4==0 else "warm_window",Vector3(0,.15,.104),Vector3(depth*.69,.94,.029))
		for mullion: float in [-.22,.15]:
			_panel_box(g,counter,"iron",Vector3(depth*mullion,.11,.14),Vector3(.09,1.15,.09))
		var awning := counter*Transform3D(Basis(Vector3.RIGHT,.19),Vector3(0,.91,.76))
		_panel_box(g,awning,finish,Vector3.ZERO,Vector3(depth*.94,.124,1.62))
		if stall%3==0:
			_panel_box(g,counter,"tin_gray",Vector3(0,1.34,.19),Vector3(depth*.84,.64,.27))
			STREET_SIGNS.place_face(g,counter,Vector3(0,1.34,.335),Vector2(depth*.78,.56),"s",stall+index)
		if stall%6==2:
			var glow := g.lamp(counter*Vector3(0,.4,1.15),Color("efae78"),1.65,4.85)
			glow.light_volumetric_fog_energy = .12
		g.drum("iron",site+Vector3(-side*(width*.50+.59),.53,depth*.44),Vector3(.76,1.06,.72))
		if stall%3==1:
			# Smaller patched rooms are wedged above the low awnings.
			g.box(finish,site+Vector3(side*.45,height+1.03,depth*.12),Vector3(width*.65,1.76,depth*.80))
			g.box("roof_roll",site+Vector3(side*.50,height+1.98,depth*.12),Vector3(width*.73,.17,depth*.88))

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
	env.background_color = Color("121929")
	env.ambient_light_color = Color("a3afb9")
	env.ambient_light_energy = .278
	env.fog_depth_begin = 28.0
	env.fog_depth_end = 166.0
	env.volumetric_fog_length = 97.0
	env.ssao_radius = .73
	env.ssao_intensity = 1.58
	env.glow_intensity = .93
	env.glow_bloom = .056
	env.glow_hdr_threshold = .88
	if _district_study:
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
	key.light_color = Color("c2c3ca") if _district_study else Color("9db4c9")
	key.light_energy = .30 if _district_study else .76
	key.light_volumetric_fog_energy = .105 if _district_study else .40
	key.shadow_enabled = true
	key.shadow_opacity = .82
	key.shadow_blur = 1.15
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 58.0
	host.add_child(key)
	var haze_frame := Transform3D(Basis(Vector3.UP,PI*.5),Vector3(0,-3.7,-34.0))
	LIGHTING.add_night_canyon_haze(_atmosphere,haze_frame,456.0,2.66 if _district_study else 1.68,
		.39 if _district_study else .49)
	var depth_haze := _atmosphere.get_node("CanyonDepthHaze") as FogVolume
	if _district_study:
		_shape_depth_haze(depth_haze)
		var flight_haze := _atmosphere.get_node("FlightLaneHaze") as FogVolume
		(flight_haze.material as ShaderMaterial).set_shader_parameter(&"concentration",.0027)
		var skyline_haze := _atmosphere.get_node("DistantBlueHaze") as FogVolume
		(skyline_haze.material as ShaderMaterial).set_shader_parameter(&"concentration",.0104)
		(skyline_haze.material as ShaderMaterial).set_shader_parameter(&"glow",Color("171c28"))
		(skyline_haze.material as ShaderMaterial).set_shader_parameter(&"scattering",Color("a6b6cd"))
	else:
		(depth_haze.material as ShaderMaterial).set_shader_parameter(&"world_repeat_z",ROUTE.LOOP_LENGTH)
	return env

static func _shape_depth_haze(volume: FogVolume) -> void:
	var samples := ROUTE.SECTOR_COUNT*NIGHT_MARKET.BAYS_PER_SECTION*2
	var channel := Image.create_empty(samples,3,false,Image.FORMAT_RGBAF)
	# Put the market bay joints on texel centers, including the first sample at the circuit join.
	for sample in samples:
		var distance := float(sample)*ROUTE.LOOP_LENGTH/float(samples)
		channel.set_pixel(sample,0,Color(ROUTE.axis(distance,true),NIGHT_MARKET.bank_axis(distance),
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
