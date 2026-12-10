extends RefCounted
## Buildings use the exterior camera's fixed city coordinates, in metres.
## The terraces and crossings share the same parcels as their support towers.

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const FINISH := preload("res://scripts/levels/chapter_01/air_chase/chase_finishes.gd")
const HIGHRISES := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const SKYLINE := preload("res://scripts/levels/chapter_01/air_chase/chase_skyline_facades.gd")
const FORMS := preload("res://scripts/levels/chapter_01/air_chase/chase_staggered_towers.gd")
const DISTRICT_LIGHT := preload("res://scripts/levels/chapter_01/air_chase/chase_district_lighting.gd")
const CROSSINGS := preload("res://scripts/levels/chapter_01/air_chase/chase_skyline_structures.gd")
const PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
const SIGNAGE := preload("res://scripts/levels/chapter_01/air_chase/chase_signage.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")
const DISPLAYS := preload("res://scripts/levels/chapter_01/air_chase/chase_district_study.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const TRAFFIC := preload("res://scripts/levels/chapter_01/exterior_air_traffic.gd")
const SERVICE_CROSSING_WEST := Vector3(-8.0, -49.0, -171.0)
const SERVICE_CROSSING_EAST := Vector3(13.0, -49.0, -171.0)
const SURFACES := preload("res://art/h06_lift_exterior/harbor_surfaces.tres")
const CITY_SURFACE := preload("res://art/h06_lift_exterior/lift_city_surface.tres")
const ART := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const WORKS_CLADDING := preload("res://art/h06_lift_exterior/exchange_cladding.gdshader")
const WORKS_SCANS := preload("res://art/h06_lift_exterior/envelope_surfaces.res")
const WORKS_ROOMS := preload("res://art/chapter18_air_chase/night_window_rooms.png")
const CONCRETE_PANELS := "res://art/h06_lift_exterior/concrete_panels.res"
const TERMINAL_FOOTPRINT := Rect2(-91.0,-576.5,86.0,57.0)
const TERMINAL_DECK_HEIGHT := 31.0

enum { WAREHOUSE_WALL = -4, TRANSFER_TOWER = -3, CURVED_GALLERIES = -2, CANTED_CROWN = -1 }

# Footprint (X/Z), base/terrace/crown elevations, upper form, frontage and masonry.
const BLOCKS := {
	&"Switchyard": [Rect2(4,-86,16,19), Vector3(-91.2,-66,-36), FORMS.TERRACES, SKYLINE.APARTMENTS, "tower_slate"],
	&"BoilerHouse": [Rect2(44,-67,17,16), Vector3(-91.2,-38,-15), FORMS.FOLDED_TOWER, SKYLINE.MECHANICAL, "tower_slate"],
	&"Converter": [Rect2(73,-130,48,33), Vector3(-91.2,-43,36), WAREHOUSE_WALL, SKYLINE.MECHANICAL, "converter_concrete"],
	&"SwitchingExchange": [Rect2(-43,-191,35,38), Vector3(-91.2,-36,-3), CURVED_GALLERIES, SKYLINE.RIBBON, "tower_slate"],
	&"RelayCourt": [Rect2(13,-194,31,35), Vector3(-91.2,-38,-30), FORMS.COURT, SKYLINE.APARTMENTS, "tower_sandstone"],
	&"TransitExchange": [Rect2(56,-201,34,39), Vector3(-91.2,-41,-19), FORMS.STEPPED_GALLERIES, SKYLINE.RIBBON, "tower_slate"],
	&"CanalOffices": [Rect2(105,-202,19,48), Vector3(-91.2,-51,-8), FORMS.TERRACES, SKYLINE.FINNED, "tower_limestone"],
	&"TransmissionYard": [Rect2(-78,-312,52,59), Vector3(-91.2,-18,39), TRANSFER_TOWER, SKYLINE.MECHANICAL, "tower_slate"],
	&"DataBank": [Rect2(-5,-285,31,55), Vector3(-91.2,-27,25), CANTED_CROWN, SKYLINE.RIBBON, "tower_sandstone"],
	&"AirfreightHouse": [Rect2(44,-253,36,38), Vector3(-91.2,-23,-8), FORMS.TERRACES, SKYLINE.MECHANICAL, "tower_sandstone"],
	&"NightExchange": [Rect2(81,-427,57,42), Vector3(-91.2,-34,59), TRANSFER_TOWER, SKYLINE.FINNED, "tower_slate"],
	&"ExchangeWorks": [Rect2(37,-320,18,24), Vector3(-91.2,-53,-22), FORMS.WEDGE, SKYLINE.APARTMENTS, "tower_sandstone"],
	&"Waterworks": [Rect2(130,-290,37,34), Vector3(-91.2,-56,-26), FORMS.WEDGE, SKYLINE.MECHANICAL, "tower_slate"],
	&"EastBank": [Rect2(127,-320,27,25), Vector3(-91.2,-30,53), CANTED_CROWN, SKYLINE.APARTMENTS, "tower_slate"],
	&"NorthFoundry": [Rect2(-94,-427,52,50), Vector3(-91.2,-39,39), WAREHOUSE_WALL, SKYLINE.APARTMENTS, "tower_sandstone"],
	&"FoundryStack": [Rect2(209,-503,44,51), Vector3(-91.2,-34,68), WAREHOUSE_WALL, SKYLINE.MECHANICAL, "tower_slate"],
}

const REPLACED := [
	^"CityDepth/NearHighRises", ^"OfficeDistrict", ^"Foundries", ^"Masts",
	^"LowerCity/LowerWard06", ^"LowerCity/LowerWard08", ^"LowerCity/LowerWard10",
	^"LowerCity/LowerWard12", ^"LowerCity/LowerWorks06", ^"LowerCity/LowerWorks08", ^"LowerCity/RoofTank07",
	^"LowerCity/LowerWard09", ^"LowerCity/LowerWard15", ^"LowerCity/LowerWard16", ^"LowerCity/LowerWard17",
	^"StreetMist/NightTransit/SignalCrown", ^"StreetMist/NightTransit/FreightExchange",
	^"StreetMist/NightTransit/ServiceBlade",
]

static func preparation(city: Node3D) -> Array[Callable]:
	for path: NodePath in REPLACED:
		city.get_node(path).free()

	var district := Node3D.new()
	district.name = "HarborDistrict"
	city.add_child(district)
	var g := SET.new(district,{})
	var shell := HIGHRISES._chamfered_shell()
	var steps: Array[Callable] = [_base_surfaces.bind(g), HIGHRISES.add_finishes.bind(g),
		DISPLAYS.add_finishes.bind(g), _district_finishes.bind(g)]
	var seed := 5
	for key: StringName in BLOCKS:
		var plot: Array = BLOCKS[key]
		steps.append(_build_block.bind(g,shell,plot[0],plot[1],plot[2],plot[3],plot[4],seed))
		seed += 13
	steps.append_array([_connections.bind(g),_commercial.bind(g),_atmosphere.bind(g,city),_finish.bind(g, true)])
	steps.append(_roof_terminal.bind(g,city,shell))
	steps.append(_canal_control_tower.bind(g,city,shell))
	return steps

static func _base_surfaces(g: SET) -> void:
	# The baked subset uses the 1-8 texture and shader resources. Initialize
	# the weathering variants per ride so a retry starts with the same finishes.
	var authored: Dictionary = SURFACES.get_meta(&"surfaces")
	g.surfaces = authored.duplicate()
	for key: String in ["market_paving","chase_steel","signal_steel","plant_sill","roof_flashing","roof_zinc"]:
		g.surfaces[key] = authored[key].duplicate()

static func _district_finishes(g: SET) -> void:
	var panels := load(CONCRETE_PANELS)
	var concrete := (g.surfaces.tower_slate as ShaderMaterial).duplicate() as ShaderMaterial
	for map: StringName in [&"masonry_color", &"masonry_normal", &"masonry_roughness"]:
		concrete.set_shader_parameter(map, ImageTexture.create_from_image(panels.get_meta(map)))
	concrete.set_shader_parameter(&"tint", Color("59646b"))
	concrete.set_shader_parameter(&"texture_scale", Vector2(.125,.125))
	concrete.set_shader_parameter(&"formwork_weight", .18)
	g.surfaces.converter_concrete = concrete
	g.surfaces.works_sheet = FINISH._metal(Color("415058"),Color("656b6b"),Vector2(3.8,1.2),0.,.13)
	g.surfaces.works_trim = FINISH._metal(Color("657077"),Color("787b79"),Vector2(4.4,.78),0.,.09)
	var glass := ShaderMaterial.new()
	glass.shader = WORKS_CLADDING
	glass.set_shader_parameter(&"cladding",WORKS_SCANS)
	glass.set_shader_parameter(&"room_faces",WORKS_ROOMS)
	glass.set_shader_parameter(&"street_frontage",true)
	glass.set_shader_parameter(&"address",19.0)
	glass.set_shader_parameter(&"floor_pitch",3.6)
	glass.set_shader_parameter(&"occupancy",.50)
	glass.set_shader_parameter(&"window_power",1.12)
	g.surfaces.works_glass = glass
	g.surfaces.inspection_lane_lens = _utility_lens(Color("82cee0"), 1.80)
	g.surfaces.control_lane_lens = _utility_lens(Color("aebee1"), 1.23)
	g.surfaces.faded_rose_trim = _utility_lens(Color("a37e8f"), .38)
	g.surfaces.faded_jade_trim = _utility_lens(Color("78998b"), .42)

	var profile := Image.create_empty(DISTRICT_LIGHT.SECTORS.size(),1,false,Image.FORMAT_RGBAF)
	for x in DISTRICT_LIGHT.SECTORS.size():
		var window: Color = DISTRICT_LIGHT.look(x).windows.srgb_to_linear()
		window = window.lerp(Color("afd1d5").srgb_to_linear(), .32)
		window.a = .81
		profile.set_pixel(x,0,window)
	var night_windows := ImageTexture.create_from_image(profile)
	var pitches := [3.65, 3.48, 3.92, 3.24]
	var bays := [1.44, 1.70, 1.95, 1.48]
	var colours := ["c1d6d6", "d4c5aa", "a7c7cd", "e0b483"]
	for index in SKYLINE.GLAZING.size():
		var skyline_glass: ShaderMaterial = g.surfaces[SKYLINE.GLAZING[index]]
		skyline_glass.set_shader_parameter(&"district_light",night_windows)
		skyline_glass.set_shader_parameter(&"floor_layout",Vector4(pitches[index],.34,.73,.23+float(index%2)*.057))
		skyline_glass.set_shader_parameter(&"bay_width",bays[index])
		skyline_glass.set_shader_parameter(&"occupancy",.35+float(index%2)*.08)
		skyline_glass.set_shader_parameter(&"interior_light",Color(colours[index]))
	for key: String in ["tower_vertical","tower_office","tower_service","tower_domestic"]:
		var tower_glass: ShaderMaterial = g.surfaces[key]
		tower_glass.set_shader_parameter(&"story_height",3.26 if key=="tower_domestic" else 3.62)
		tower_glass.set_shader_parameter(&"occupancy",.27 if key=="tower_service" else .44)
	var foundry := (g.surfaces.tower_office as ShaderMaterial).duplicate() as ShaderMaterial
	foundry.set_shader_parameter(&"glass_tint",Color("a7b6bb"))
	foundry.set_shader_parameter(&"occupancy",.42)
	g.surfaces.foundry_office = foundry
	var inhabited := StandardMaterial3D.new()
	inhabited.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inhabited.albedo_color = Color(.63,.47,.28)
	g.surfaces.gallery_window = inhabited
	var obstruction := inhabited.duplicate() as StandardMaterial3D
	obstruction.albedo_color = Color(.87,.28,.13)
	g.surfaces.obstruction_lamp = obstruction

static func _connections(g: SET) -> void:
	# Carry the first service blocks over the old valley edge at street level.
	g.box("roof_roll",Vector3(65,-92.4,-91.5),Vector3(136,2.8,91.0))
	for x: float in [13.0,47.0,81.0,115.0]:
		for z: float in [-63.0,-103.0]:
			g.box("tower_slate",Vector3(x,-140.0,z),Vector3(5.6,94.0,6.9))
	# Links span matching podium faces. Their deck level is below the air lanes.
	_crossing(g,SERVICE_CROSSING_WEST,SERVICE_CROSSING_EAST,6.8,false)
	_crossing(g,Vector3(18,-53,-194),Vector3(18,-53,-230),6.2,true)
	_crossing(g,Vector3(44,-54,-180),Vector3(56,-54,-180),6.6,false)
	_crossing(g,Vector3(90,-58,-191),Vector3(105,-58,-191),5.4,false)
	# The inspection line lands at the reinforced stair core and the freight floor.
	g.box("tower_slate",Vector3(-10.8,-31.2,-185.6),Vector3(5.6,11.6,7.1))
	_utility_span(g,Vector3(-8,-25.6,-188),Vector3(51,-25.6,-215),4.0)
	_utility_span(g,Vector3(115.3,36.5,-399.8),Vector3(140,36.5,-318.1),4.4,true)
	# Midground illuminated industrial skybridges & parallel coolant pipe rack tying Printworks, Telegraph, and Converter together.
	_utility_span(g,Vector3(12.2,-4.5,-108.5),Vector3(39.0,-4.5,-112.0),3.8,false)
	_utility_span(g,Vector3(12.2,-17.8,-115.5),Vector3(39.0,-17.8,-118.5),3.0,false)
	_utility_span(g,Vector3(64.5,-10.5,-110.5),Vector3(74.2,-10.5,-108.0),3.4,false)
	_balcony_street(g,&"SwitchingExchange",-49,1)
	_balcony_street(g,&"RelayCourt",-47,3)
	_balcony_street(g,&"TransitExchange",-54,6)
	_utilities(g)

static func _commercial(g: SET) -> void:
	STREET_SIGNS.add_finishes(g)
	_dim_blade(g,3,.39)
	_dim_blade(g,1,.64)
	_media(g,&"SwitchingExchange",1.8,-45.4,Vector2(5.8,3.35),11,.11)
	_media(g,&"RelayCourt",2.0,-60.0,Vector2(4.8,5.4),12,.13)
	_media(g,&"TransitExchange",-3.5,-50.7,Vector2(6.2,3.9),10,.12)
	_media(g,&"NightExchange",4.0,-48.0,Vector2(6.2,6.2),13,.09)
	_sign(g,&"SwitchingExchange",&"h",-8.7,-56.7,Vector2(6.0,2.1),2,"neon_amber")
	_sign(g,&"SwitchingExchange",&"v",12.0,-44.6,Vector2(2.5,7.2),7,"neon_jade")
	_sign(g,&"RelayCourt",&"v",-13.3,-46,Vector2(2.4,7.8),3,"neon_rose")
	_sign(g,&"RelayCourt",&"h",7.4,-40.6,Vector2(7.4,1.68),1,"neon_amber")
	_sign(g,&"TransitExchange",&"h",8.8,-45.0,Vector2(6.3,2.4),6,"neon_amber")
	_sign(g,&"TransitExchange",&"v",9.5,-61.1,Vector2(2.2,7.5),2,"neon_jade")
	_sign(g,&"CanalOffices",&"v",-4.9,-60,Vector2(2.5,8.2),5,"neon_blue")
	_sign(g,&"DataBank",&"h",-4.0,-44.4,Vector2(9.1,2.5),4,"neon_jade")
	_sign(g,&"AirfreightHouse",&"v",6.0,-51,Vector2(2.7,9.0),1,"neon_amber")
	_shop_blade(g,&"Converter",-14.3,4.4,Vector2(4.9,14.5),3,"faded_rose_trim",Color("aa7894"),2.6)
	_shop_blade(g,&"SwitchingExchange",-5.8,-22.0,Vector2(3.8,10.4),1,"faded_jade_trim",Color("80a695"),6.6,-12.3)
	_roof_media(g,^"Backdrop/FogTower03",Vector3(.12,.8967,.25),-14.0,10)
	_roof_media(g,^"Backdrop/FogTower05",Vector3(.13,.9056,.23),-28.0,13)

static func _roof_media(g: SET, address: NodePath, roof_point: Vector3, facing: float, campaign: int) -> void:
	var tower := g.root.get_parent().get_node(address) as MeshInstance3D
	var tower_to_district := g.root.global_transform.affine_inverse()*tower.global_transform
	var deck := tower_to_district*roof_point
	var turn := Basis(Vector3.UP,deg_to_rad(facing))
	var size := DISPLAYS.display_size(campaign,24.0,12.2)
	var base_height := 2.65
	var display := Transform3D(turn,deck+Vector3.UP*(base_height+size.y*.5))
	for side: float in [-1.0,1.0]:
		var foot := deck+turn*Vector3(size.x*.39*side,0.0,.18)
		g.box("plant_sill",foot+Vector3.UP*.14,Vector3(1.48,.28,1.32),deg_to_rad(facing))
		g.box("chase_steel",foot+Vector3.UP*(base_height*.50),Vector3(.32,base_height,.39),deg_to_rad(facing))
		var brace := foot-turn.z*2.15
		g.box("plant_sill",brace+Vector3.UP*.12,Vector3(.88,.24,.91),deg_to_rad(facing))
		g.rod("chase_steel",brace+Vector3.UP*.20,foot+Vector3.UP*(base_height+.22),.26)
	DISPLAYS.illuminated_display(g,display,size,campaign,.09,0.0,-1,.32)

static func _finish(g: SET, cast_shadows := false) -> void:
	g.flush()
	for body: Node in g.root.find_children("ArchitectureCollision","StaticBody3D",true,false):
		body.free()
	if not cast_shadows:
		for part: GeometryInstance3D in g.root.find_children("*","GeometryInstance3D",true,false):
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _roof_terminal(district: SET, city: Node3D, shell: Mesh) -> void:
	var tower := city.get_node(^"Backdrop/DistantSpine01") as MeshInstance3D
	tower.hide()
	var terminal := Node3D.new()
	terminal.name = "RoofServiceTerminal"
	district.root.add_child(terminal)
	var g := SET.new(terminal,district.surfaces.duplicate())
	var cast := CITY_SURFACE.duplicate() as ShaderMaterial
	cast.set_shader_parameter(&"roof_finish",0)
	g.surfaces["terminal_concrete"] = cast
	var lane_mark := StandardMaterial3D.new()
	lane_mark.albedo_color = Color("bda76e")
	lane_mark.roughness = .82
	g.surfaces["terminal_marking"] = lane_mark
	g.surfaces["parked_vehicle"] = TRAFFIC.PAINT

	var mid := TERMINAL_FOOTPRINT.get_center()
	var place := Vector3(mid.x,TERMINAL_DECK_HEIGHT,mid.y)
	var size := TERMINAL_FOOTPRINT.size
	var roof := place.y
	_framed_mass(g,shell,Vector3(place.x,0,place.z),size,Vector2(-91.4,roof-.55),
		"tower_slate",HIGHRISES.HOTEL)
	g.box("terminal_concrete",place-Vector3.UP*.27,Vector3(size.x,.54,size.y))
	g.box("signal_steel",place-Vector3.UP*1.38,Vector3(86.1,.61,57.3))
	# The paved loading lane ends at the covered service bay.
	g.box("roof_roll",place+Vector3(21,.026,-2),Vector3(16,.052,48))
	g.box("terminal_marking",place+Vector3(13.8,.066,-2),Vector3(.19,.028,46))
	for dash in 6:
		g.box("terminal_marking",place+Vector3(21,.066,-19+float(dash)*6.5),Vector3(.17,.028,2.65))
	for z: float in [8.0,13.0,18.0]:
		g.box("terminal_marking",place+Vector3(5.3,.045,z),Vector3(12,.024,.15))
		g.box("terminal_marking",place+Vector3(-.7,.045,z-2.5),Vector3(.15,.024,5.0))

	var bay := place+Vector3(10,0,-18)
	g.box("converter_concrete",bay+Vector3(-10,3.2,0),Vector3(22,6.4,13))
	g.box("roof_zinc",bay+Vector3(4,6.24,3),Vector3(26,.46,15))
	for side: float in [-1.0,1.0]:
		g.box("signal_steel",bay+Vector3(4+side*12.3,3.08,9.88),Vector3(.73,6.16,.73))
	g.box("warm_window",bay+Vector3(4,5.95,9.84),Vector3(15.0,.15,.29))
	g.box("chase_steel",place+Vector3(-27,2.1,6),Vector3(13.0,4.2,12.0))
	g.box("roof_zinc",place+Vector3(-27,4.24,6),Vector3(13.4,.32,12.5))
	for vent in 4:
		g.box("plant_sill",place+Vector3(-31.4+vent*2.88,4.57,6),Vector3(2.34,.59,5.4))
	g.piece(TRAFFIC.SALOON,"parked_vehicle",place+Vector3(6,-TRAFFIC.SALOON.get_aabb().position.y,10.5),
		Vector3.ONE,Basis(Vector3.UP,PI*.5))
	g.piece(TRAFFIC.PANEL_VAN,"parked_vehicle",place+Vector3(6,-TRAFFIC.PANEL_VAN.get_aabb().position.y,15.5),
		Vector3.ONE,Basis(Vector3.UP,-PI*.5))

	var corner := place+Vector3(-42.5,0,28.0)
	g.rail(corner,corner+Vector3.RIGHT*85.0,18)
	g.rail(corner+Vector3.RIGHT*85.0,corner+Vector3(85.0,0,-55.8),12)
	g.rail(corner,corner+Vector3.FORWARD*55.8,12)
	g.rail(corner+Vector3.FORWARD*55.8,corner+Vector3(85.0,0,-55.8),18)
	for x: float in [-26.0,27.0]:
		var mast := place+Vector3(x,0,23.4)
		g.box("signal_steel",mast+Vector3.UP*3.65,Vector3(.34,7.3,.34))
		g.box("chase_steel",mast+Vector3(0,7.1,-1.55),Vector3(.23,.26,3.2))
		g.box("waymark",mast+Vector3(0,7.025,-3.11),Vector3(.68,.12,.64))
		LIGHTING._wash(terminal,&"LoadingApronLamp",mast+Vector3(0,6.91,-3.11),
			mast+Vector3(5,.2,-14),Color("bbddff"),4.9,31.0,58.0,.12,true)
	LIGHTING._wash(terminal,&"ServiceBayLamp",bay+Vector3(4,5.88,9.4),bay+Vector3(5,0,16),
		Color("ffd39f"),4.5,22.0,55.0,.09)
	_finish(g,true)

static func _canal_control_tower(district: SET, city: Node3D, shell: Mesh) -> void:
	var hall := city.get_node(^"Arcologies/CanalWard/ProductionHall2") as MeshInstance3D
	var foot := city.to_local(hall.global_position)
	var at := Vector3(foot.x+.60,0.,foot.z-.65)
	var roof := city.to_local(hall.to_global(Vector3.UP*hall.mesh.get_aabb().end.y)).y
	var rooms := Node3D.new()
	rooms.name = "CanalControlTower"
	district.root.add_child(rooms)
	var g := SET.new(rooms,district.surfaces.duplicate())
	var glazing := (g.surfaces.works_glass as ShaderMaterial).duplicate() as ShaderMaterial
	glazing.set_shader_parameter(&"address",83.)
	glazing.set_shader_parameter(&"occupancy",.54)
	glazing.set_shader_parameter(&"window_power",.80)
	glazing.set_shader_parameter(&"night_shelter",.22)
	g.surfaces.works_glass = glazing

	# The concrete core starts at street grade inside the production hall.
	# It bears the offices and their receding control deck above the roof.
	var lintel := roof+3.1
	g.piece(shell,"tower_slate",at+Vector3.UP*((foot.y-.17+lintel)*.5),
		Vector3(19.3,lintel-foot.y+.17,12.3))
	g.piece(shell,"roof_cast",at+Vector3.UP*lintel,Vector3(19.75,1.16,12.65))
	_works_floors(g,shell,at,Vector2(17.6,10.95),Vector2(lintel+.49,-33.25),"tower_slate",5)
	g.piece(shell,"works_trim",at+Vector3.UP*(-33.13),Vector3(18.0,.57,11.17))
	var upper := at+Vector3(-.80,0.,-1.0)
	_works_floors(g,shell,upper,Vector2(14.4,8.90),Vector2(-33.22,10.5),"tower_slate",8)
	g.piece(shell,"roof_zinc",upper+Vector3.UP*10.67,Vector3(14.63,.66,9.10))
	var plant := upper+Vector3(1.35,12.37,-.55)
	g.piece(shell,"works_sheet",plant,Vector3(7.25,2.99,4.9))
	g.piece(shell,"roof_roll",plant+Vector3.UP*1.49,Vector3(7.44,.33,5.07))
	g.rod("signal_steel",plant+Vector3(-2.2,1.55,-.74),plant+Vector3(-2.2,7.95,-.74),.32)
	_finish(g)

static func _build_block(g: SET, shell: Mesh, lot: Rect2, levels: Vector3, form: int, glazing: int,
		finish: String, seed: int) -> void:
	var mid := lot.get_center()
	var at := Vector3(mid.x,0,mid.y)
	var rise := levels.y-levels.x
	g.piece(shell,finish,at+Vector3.UP*(levels.x+rise*.5),Vector3(lot.size.x,rise,lot.size.y))
	g.piece(shell,"tower_bronze",at+Vector3.UP*(levels.y-.46),Vector3(lot.size.x+.42,.93,lot.size.y+.42))
	var roof: String = FINISH.ROOFS[posmod(seed,FINISH.ROOFS.size())]
	g.piece(shell,roof,at+Vector3.UP*(levels.y+.09),Vector3(lot.size.x+.13,.19,lot.size.y+.13))

	# Keep the lower floor texture on the hull and model the bays around the occupied tiers.
	var visible_floors := Vector2(maxf(levels.x+2.0,levels.y-82.0),levels.y-1.2)
	for side in 4:
		var turn := Basis(Vector3.UP,side*PI*.5)
		var front := side%2==0
		var width := lot.size.x if front else lot.size.y
		var depth := lot.size.y if front else lot.size.x
		var frame := Transform3D(turn,at+turn.z*depth*.5)
		SKYLINE.build(g,frame,width,visible_floors,glazing,seed+side*7)
		for floor_y: float in [lerpf(levels.x,levels.y,.33),lerpf(levels.x,levels.y,.68)]:
			g.piece(g.box_mesh,"tower_bronze",frame*Vector3(0,floor_y,.24),Vector3(width*.86,.72,.72),turn)

	var bank := 1.0 if seed%2==0 else -1.0
	var head := at+Vector3(bank*lot.size.x*.067,0,-lot.size.y*.069)
	var upper_size := lot.size*Vector2(.82,.81)
	var band := Vector2(levels.y+.15,levels.z)
	match form:
		WAREHOUSE_WALL:
			_warehouse_wall(g,shell,at,lot.size,band,finish)
		TRANSFER_TOWER:
			_transfer_tower(g,shell,at,lot.size,band,bank,finish,seed)
		CURVED_GALLERIES:
			_curved_galleries(g,head,upper_size,band)
		CANTED_CROWN:
			_canted_crown(g,shell,head,upper_size,band,bank,glazing,seed)
		_:
			FORMS.build(g,shell,head,upper_size,band,bank,form,finish,seed)

static func _framed_mass(g: SET, shell: Mesh, at: Vector3, size: Vector2,
		band: Vector2, finish: String, use: int, foundry := false) -> void:
	var height := band.y-band.x
	g.piece(shell,finish,at+Vector3.UP*(band.x+height*.5),Vector3(size.x,height,size.y))
	for side in 4:
		var turn := Basis(Vector3.UP,float(side)*PI*.5)
		var face_width := size.x if side%2==0 else size.y
		var face_depth := size.y if side%2==0 else size.x
		var face := Transform3D(turn,at+turn.z*(face_depth*.5))
		if foundry:
			HIGHRISES._glass_bays(g,face,face_width*.86,band.x+1.4,band.y-1.1,
				clampi(roundi(face_width/4.0),4,14),"foundry_office",true,.71)
		else:
			HIGHRISES._facade(g,face,face_width,band.x+1.4,band.y-1.1,use)

static func _warehouse_wall(g: SET, shell: Mesh, at: Vector3, size: Vector2,
		band: Vector2, finish: String) -> void:
	var body := at+Vector3(size.x*.037,0,-size.y*.014)
	var width := size*Vector2(.89,.94)
	var converter := finish == "converter_concrete"
	var high := band.y-(5.35 if converter else 6.15)
	if converter:
		_works_floors(g,shell,body,width,Vector2(band.x-.06,high),finish,2)
	else:
		_framed_mass(g,shell,body,width,Vector2(band.x-.06,high),finish,HIGHRISES.HOTEL,true)
	var hand := 1.0 if converter or size.x<size.y else -1.0
	_works_crown(g,shell,body,width,Vector2(high,band.y),hand)
	for fraction: float in [.31,.68]:
		var y := lerpf(band.x,high,fraction)
		g.piece(shell,"works_trim",Vector3(body.x,y,body.z),Vector3(width.x+.22,.27,width.y+.22))
	if converter:
		var foot := body-Vector3.RIGHT*(width.x*.5)
		for beam in 3:
			var z := foot.z+width.y*(float(beam)*.24-.25)
			g.rod("signal_steel",Vector3(foot.x-.88,-43,z),Vector3(foot.x-.14,-5,z+.75),.39)
		# Coolant risers are bolted to the visible flank. Maintenance joints
		# and the transfer landings are at working scale on the tall wall.
		for pipe: int in 2:
			var riser := foot+Vector3(-.49,0,7.3+float(pipe)*1.48)
			g.rod("chase_steel",riser+Vector3.UP*(-42.3),riser+Vector3.UP*(high-.5),.49)
			for level: float in [-35.,-22.,-8.5,4.4,17.8,31.0,44.3,57.6]:
				if level>=high-0.6:
					break
				g.drum("tower_bronze",riser+Vector3.UP*level,Vector3(.72,.18,.72))
				g.box("signal_steel",riser+Vector3(.35,level,0),Vector3(.65,.19,.40))

static func _works_floors(g: SET, shell: Mesh, at: Vector3, size: Vector2,
		band: Vector2, finish: String, phase: int) -> void:
	var height := band.y-band.x
	g.piece(shell,finish,at+Vector3.UP*(band.x+height*.5),Vector3(size.x,height,size.y))
	var floor_count := maxi(1,floori(height/3.60))
	var pitch := height/float(floor_count)
	var divided_leases := finish == "converter_concrete"
	var occupied := g.surfaces.works_glass as ShaderMaterial
	var closed := occupied
	if divided_leases:
		occupied = occupied.duplicate() as ShaderMaterial
		occupied.set_shader_parameter(&"window_power",.784)
		occupied.set_shader_parameter(&"occupancy",.21)
		closed = occupied.duplicate() as ShaderMaterial
		closed.set_shader_parameter(&"window_power",.021)
	var panes := ART.MeshBuilder.new()
	for side in 4:
		var turn := Basis(Vector3.UP,side*PI*.5)
		var width := size.x if side%2==0 else size.y
		var depth := size.y if side%2==0 else size.x
		var face := Transform3D(turn,turn.z*(depth*.5+.090))
		var pier := width*(.10 if (side+phase)%2==0 else -.15)
		# The stair and intake bays interrupt leases at the same place on successive floors.
		for story in floor_count:
			var sill := band.x+float(story)*pitch+1.07
			var jamb := width*(.385 if (story+phase)%11<4 else .412)
			var uv_row := float(story+phase+side*4)*3.6+1.16
			var wings := [Vector2(-jamb,pier-.74),Vector2(pier+.74,jamb)]
			for wing in wings.size():
				var run: Vector2 = wings[wing]
				var suites := maxi(1,roundi((run.y-run.x)/(4.*1.62))) if divided_leases else 1
				var fade := .38 if divided_leases else 0.
				for suite in suites:
					var start := lerpf(run.x,run.y,float(suite)/float(suites))+fade
					var end := lerpf(run.x,run.y,float(suite+1)/float(suites))-fade
					var circuit := posmod(story*2+side+wing*3+suite,5)
					var glass := closed if circuit<2 else occupied
					_work_glazing(panes,glass,face,Vector2(start,end),sill,1.38,uv_row,at.x+side*17.)
	var window_mesh := MeshInstance3D.new()
	window_mesh.name = "FactoryWindowBands"
	window_mesh.mesh = panes.bake()
	window_mesh.position = at
	g.root.add_child(window_mesh,true)

static func _work_glazing(panes: ART.MeshBuilder, material: Material, face: Transform3D,
		run: Vector2, sill: float, height: float, uv_y: float, offset: float) -> void:
	panes.quad(material,face*Vector3(run.x,sill,0),face*Vector3(run.y,sill,0),
		face*Vector3(run.y,sill+height,0),face*Vector3(run.x,sill+height,0),face.basis.z,
		Vector2(run.x+offset,uv_y),Vector2(run.y+offset,uv_y),
		Vector2(run.y+offset,uv_y+height),Vector2(run.x+offset,uv_y+height))

static func _works_crown(g: SET, shell: Mesh, at: Vector3, size: Vector2,
		band: Vector2, hand: float) -> Vector3:
	# The intake plenum and the smaller switch room bear directly on the slab beneath.
	var lower := at+Vector3(hand*size.x*.028,0,-size.y*.042)
	var lower_size := size*Vector2(.88,.82)
	var break_y := band.x+(band.y-band.x)*.51
	g.piece(shell,"roof_zinc",at+Vector3.UP*band.x,Vector3(size.x+.18,.24,size.y+.18))
	var upper := lower+Vector3(-hand*lower_size.x*.115,0,-lower_size.y*.092)
	var upper_size := lower_size*Vector2(.60,.58)
	for tier in 2:
		var center := lower if tier==0 else upper
		var extent := lower_size if tier==0 else upper_size
		var low := band.x if tier==0 else break_y
		var high := break_y if tier==0 else band.y
		g.piece(shell,"works_sheet",center+Vector3.UP*((low+high)*.5),Vector3(extent.x,high-low,extent.y))
		g.piece(shell,"works_trim",center+Vector3.UP*(high+.03),Vector3(extent.x+.24,.19,extent.y+.24))
		for side in 4:
			var turn := Basis(Vector3.UP,side*PI*.5)
			var width := extent.x if side%2==0 else extent.y
			var depth := extent.y if side%2==0 else extent.x
			var face := Transform3D(turn,center+turn.z*(depth*.5))
			var vent_width := minf(width*.59,16.) if tier==0 else minf(width*.46,9.4)
			var x := width*(.062 if tier==0 else -.111)*hand
			var vent_y := low+(high-low)*.56
			# Shallow extruded blades sit against the solid weather screen. Their backing
			# stays closed even at grazing angles and their ends rest inside the chamfers.
			g.piece(g.box_mesh,"works_sheet",face*Vector3(x,vent_y,.055),Vector3(vent_width+.18,.96,.14),turn)
			for blade in 3:
				g.piece(g.box_mesh,"works_trim",face*Vector3(x,vent_y+float(blade-1)*.27,.15),
					Vector3(vent_width,.086,.16),turn)
	return upper+Vector3.UP*(band.y+.125)

static func _transfer_tower(g: SET, shell: Mesh, at: Vector3, size: Vector2,
		band: Vector2, hand: float, finish: String, seed: int) -> void:
	var limits := [band.x,lerpf(band.x,band.y,.44),lerpf(band.x,band.y,.755),band.y-5.2]
	var extents := [Vector2(.84,.84), Vector2(.77,.74), Vector2(.73,.64)]
	var shifts := [Vector2(0,.02),Vector2(.045,-.030),Vector2(.033,-.06)]
	for tier in extents.size():
		var offset: Vector2 = shifts[tier]*size
		var body := at+Vector3(hand*offset.x,0,offset.y)
		var extent: Vector2 = size*extents[tier]
		var floors := Vector2(limits[tier]-.06,limits[tier+1])
		if tier==2:
			_works_floors(g,shell,body,extent,floors,finish,seed%17)
			var roof := _works_crown(g,shell,body,extent,Vector2(floors.y,band.y),hand)
			var antenna := roof+Vector3(hand*2.3,0,.85)
			g.rod("signal_steel",antenna,antenna+Vector3.UP*6.4,.24)
			g.rod("signal_steel",antenna+Vector3(-1.45,4.5,0),antenna+Vector3(1.45,4.5,0),.19)
			g.box("obstruction_lamp",antenna+Vector3.UP*6.4,Vector3(.31,.23,.31))
			if hand>0.0:
				var receiver := antenna+Vector3(-4.8,0,-2.9)
				var tip := receiver+Vector3.UP*9.8
				g.rod("chase_steel",receiver,tip,.23)
				g.rod("signal_steel",receiver+Vector3(1.1,0,-.8),tip-Vector3.UP*1.7,.085)
				g.box("obstruction_lamp",tip+Vector3.UP*.07,Vector3(.28,.24,.28))
		else:
			_framed_mass(g,shell,body,extent,floors,finish,HIGHRISES.HOTEL)
			g.piece(shell,"works_trim",body+Vector3.UP*(floors.y-.15),Vector3(extent.x+.26,.36,extent.y+.26))

static func _curved_galleries(g: SET, head: Vector3, size: Vector2, band: Vector2) -> void:
	var floors := maxi(3, roundi((band.y-band.x)/3.33))
	var pitch := (band.y-band.x)/float(floors)
	var court := size*Vector2(.81,.67)
	var base := band.x-.02
	for story in floors:
		var tier := floorf(float(story) / 3.0)
		var offset := Vector3(-.87*tier,0,-.41*tier)
		var width := court*(1.0-.066*tier)
		var level := band.x+(float(story)+.5)*pitch
		var at := head+offset+Vector3.UP*level
		g.drum("tower_slate",at,Vector3(width.x,pitch+.04,width.y))
		if story%3==2:
			g.drum("tower_bronze",at+Vector3.UP*(pitch*.46),Vector3(width.x+1.46,.30,width.y+1.56))
		for bay in 16:
			var angle := PI*(float(bay)/15.0-.5)
			var turn := Basis(Vector3.UP,angle)
			var reach := Vector3(sin(angle)*width.x*.487,0,cos(angle)*width.y*.487)
			var frame := at+reach+turn.z*.23
			var finish := "gallery_window" if (story*5+bay*bay*3)%11<4 else "tower_bronze"
			g.piece(g.box_mesh,finish,frame,Vector3(width.x*.036,pitch*.29,.12),turn)
		base = level+pitch*.5
	g.drum("roof_zinc",head+Vector3(-1.95,base+.20,-.96),Vector3(court.x*.57,.43,court.y*.58))

static func _canted_crown(g: SET, shell: Mesh, head: Vector3, size: Vector2, band: Vector2,
		hand: float, glazing: int, seed: int) -> void:
	var tower_size := size*Vector2(.91,.88)
	var shoulder := band.y-16.0
	_framed_mass(g,shell,head,tower_size,Vector2(band.x,shoulder),
		"tower_sandstone",HIGHRISES.HOTEL if glazing==SKYLINE.APARTMENTS else HIGHRISES.ATRIUM)
	var crown := head+Vector3(hand*size.x*.117,0,-size.y*.062)
	FORMS._tower(g,shell,crown,tower_size*Vector2(.58,.84),Vector2(shoulder-.07,band.y-4.1),
		hand,"tower_bronze",SKYLINE.FINNED,seed+4)

	# The angled equipment gallery is carried back into the concrete service spine.
	var turn := Basis(Vector3.BACK,hand*.27)
	var depth := tower_size.y*.68
	var span := tower_size.x*.89
	var at := head+Vector3(hand*tower_size.x*.27,shoulder+2.0,tower_size.y*.20)
	g.piece(g.box_mesh,"chase_steel",at,Vector3(span,4.12,depth),turn)
	g.piece(g.box_mesh,"tower_bronze",at+turn.y*2.08,Vector3(span+.36,.46,depth+.33),turn)
	for bay: int in 3:
		var lip := at+Vector3.BACK*(depth*.5+.08)+turn.y*1.75
		g.piece(g.box_mesh,"obstruction_lamp",lip+turn.x*((float(bay)-1.0)*span*.37),
			Vector3(.45,.15,.14),turn)
	for z: float in [-.22,.22]:
		var seat := head+Vector3(hand*tower_size.x*.30,shoulder-7.94,tower_size.y*.20+depth*z)
		var top := at+turn.x*(hand*span*.42)+Vector3.BACK*(depth*z)-turn.y*1.69
		g.rod("tower_bronze",seat,top,1.06)
	var mast := Vector3(crown.x,band.y-4.0,crown.z)
	g.rod("chase_steel",mast,mast+Vector3.UP*4.0,.35)
	g.box("obstruction_lamp",mast+Vector3.UP*4.02,Vector3(.33,.24,.33))

static func _crossing(g: SET, start: Vector3, end: Vector3, depth: float, arched: bool) -> void:
	var along := end-start
	var yaw := atan2(-along.z,along.x)
	var turn := Basis(Vector3.UP,yaw)
	var frame := Transform3D(turn,(start+end)*.5)
	if arched:
		CROSSINGS.freight_arch(g,frame,along.length()+.4,depth)
	else:
		CROSSINGS.dispatch_crossing(g,frame,along.length()+.4,depth)
	SIGNAGE.bridge_cables(g,start,end,depth*.43,arched,3)
	var fascia := frame.origin+turn.z*(depth*.40)+Vector3.UP*.30
	g.piece(g.box_mesh,"service_lens",fascia,Vector3(along.length()*.83,.17,.20),turn)
	for door: Vector3 in [start,end]:
		var facing := Basis(Vector3.UP,yaw+(PI*.5 if door==start else -PI*.5))
		var size := Vector3(depth*.53,3.28,.43)
		g.piece(g.box_mesh,"plant_sill",door+Vector3.UP*1.84+facing.z*.21,size,facing)
		g.piece(g.box_mesh,"black",door+Vector3.UP*1.68+facing.z*.44,Vector3(size.x-.46,2.95,.09),facing)
		g.piece(g.box_mesh,"waymark",door+Vector3.UP*3.04+facing.z*.49,Vector3(size.x-.82,.12,.09),facing)

static func _utility_lens(tint: Color, output: float) -> ShaderMaterial:
	var lens := ShaderMaterial.new()
	lens.shader = WORKS_CLADDING
	lens.set_shader_parameter(&"cladding",WORKS_SCANS)
	lens.set_shader_parameter(&"glazing",false)
	lens.set_shader_parameter(&"lamp_colour",tint)
	lens.set_shader_parameter(&"lamp_power",output)
	return lens

static func _utility_span(g: SET, start: Vector3, end: Vector3, depth: float, far_gallery := false) -> void:
	var run := end-start
	var span := run.length()
	var turn := Basis(Vector3.UP,atan2(-run.z,run.x))
	var frame := Transform3D(turn,(start+end)*.5)
	g.piece(g.box_mesh,"signal_steel",frame*Vector3(0,-.26,0),Vector3(span+.13,.59,depth),turn)
	var bays := ceili(span/5.4)
	for side: float in [-1.0,1.0]:
		var edge := Vector3(0,0,side*depth*.46)
		var beam_top := Vector3(0,1.18,0)
		var beam_bottom := Vector3(0,-2.45,0)
		var half := Vector3.RIGHT*(span*.5)
		g.rod("tower_bronze",frame*(edge-half+beam_top),frame*(edge+half+beam_top),.24)
		g.rod("tower_bronze",frame*(edge-half+beam_bottom),frame*(edge+half+beam_bottom),.36)
		for bay in bays:
			var a := edge+Vector3.RIGHT*(span*(float(bay)/bays-.5))
			var b := edge+Vector3.RIGHT*(span*(float(bay+1)/bays-.5))
			g.rod("chase_steel",frame*(a+beam_top),frame*(a+beam_bottom),.28)
			g.rod("chase_steel",frame*(a+beam_bottom),frame*(b+beam_top),.24)
			if side>0.0 and bay%3 != 0:
				var lens_tag := "control_lane_lens" if far_gallery else "inspection_lane_lens"
				var seat := (a+b)*.5 + Vector3(0.,-.28,.18)
				var length := 1.25 if bay%3 == 1 else 3.55
				g.piece(g.box_mesh,"signal_steel",frame*seat,Vector3(length+.29,.55,.53),turn)
				g.piece(g.box_mesh,lens_tag,frame*(seat+Vector3.BACK*.27),Vector3(length,.36,.12),turn)
	var mount := Vector3(span*.24,-.54,depth*.40)
	var task_lens := "control_lane_lens" if far_gallery else "inspection_lane_lens"
	g.piece(g.box_mesh,"signal_steel",frame*mount,Vector3(1.35,.36,.64),turn)
	g.piece(g.box_mesh,task_lens,frame*(mount-Vector3.UP*.20),Vector3(1.14,.08,.48),turn)
	var source := frame*(mount-Vector3.UP*.28)
	var light := LIGHTING._wash(g.root,&"GalleryDeckWorklight",source,source-turn.y*17.+turn.z*11.,
		Color("a6bacf") if far_gallery else Color("91c9d7"),5.6,36.,35.,1.13)
	light.spot_attenuation = .83
	SIGNAGE.bridge_cables(g,start,end,depth*.39,false,5)

static func _front(key: StringName, offset: float, y: float) -> Transform3D:
	var lot: Rect2 = BLOCKS[key][0]
	return Transform3D(Basis.IDENTITY,Vector3(lot.get_center().x+offset,y,lot.end.y))

static func _balcony_street(g: SET, key: StringName, y: float, seed: int) -> void:
	var lot: Rect2 = BLOCKS[key][0]
	var frame := _front(key,0,y)
	var length := lot.size.x*.78
	var walk := frame*Vector3(0,-.38,2.02)
	g.box("chase_steel",walk,Vector3(length,.82,4.30))
	g.box("gallery_tread",walk+Vector3.UP*.43,Vector3(length-.28,.13,4.04))
	g.rail(frame*Vector3(-length*.48,0,4.07),frame*Vector3(length*.48,0,4.07),6)
	for index in 5:
		var x := (float(index)-2.0)*length*.188
		g.rod("tower_bronze",frame*Vector3(x,-3.8,.04),frame*Vector3(x,-.40,3.44),.48)
		var shop := frame*Vector3(x,1.86,.33)
		g.box("signal_steel",shop,Vector3(length*.151,3.37,.62))
		g.piece(g.pane_mesh,"arcade_glass_amber",shop+Vector3.BACK*.34,
			Vector3(length*.135,2.08,1.0))
		var fascia := Vector3(x,3.79,1.17)
		g.box("tower_bronze",frame*fascia,Vector3(length*.17,.61,1.58))
		g.box("service_lens",frame*(fascia+Vector3(0,-.217,.805)),Vector3(length*.144,.13,.10))
		STREET_SIGNS.place_face(g,frame,fascia+Vector3(0,.062,.812),Vector2(length*.151,.39),"s",seed+index)
	var light := g.lamp(frame*Vector3(0,1.62,3.98),Color("efc18b"),2.0,17.0)
	light.light_volumetric_fog_energy = .82

static func _media(g: SET, key: StringName, x: float, y: float, limit: Vector2,
		campaign: int, spill: float) -> void:
	var frame := _front(key,x,y)
	var size := DISPLAYS.display_size(campaign,limit.x,limit.y)
	DISPLAYS.illuminated_display(g,frame,size,campaign,.46,0.0,-1,spill)

static func _sign(g: SET, key: StringName, kind: StringName, x: float, y: float,
		size: Vector2, seed: int, trim: String) -> void:
	_sign_face(g,_front(key,x,y),kind,size,seed,trim)

static func _sign_face(g: SET, face: Transform3D, kind: StringName,
		size: Vector2, seed: int, trim: String) -> void:
	g.box("signal_steel",face*Vector3(0,0,.61),Vector3(size.x+.37,size.y+.34,.73))
	STREET_SIGNS.place_face(g,face,Vector3(0,0,.982),size,String(kind),seed)
	var vertical := kind==&"v"
	g.box(trim,face*Vector3(-size.x*.52,0,.995) if vertical else face*Vector3(0,-size.y*.52,.995),
		Vector3(.094,size.y,.09) if vertical else Vector3(size.x,.088,.09))

static func _dim_blade(g: SET, tile: int, fraction: float) -> void:
	var key := STREET_SIGNS.finish_for("v",tile)
	var face := g.surfaces[key].duplicate() as ShaderMaterial
	face.set_shader_parameter(&"backlight",float(face.get_shader_parameter(&"backlight"))*fraction)
	g.surfaces[key] = face

static func _shop_blade(g: SET, key: StringName, x: float, y: float, size: Vector2,
		campaign: int, trim: String, colour: Color, setback: float, wall_offset := 0.0) -> void:
	var frame := _front(key,x,y)
	frame.origin.z += wall_offset
	for side: float in [-1.0,1.0]:
		var at := Vector3(0,side*size.y*.37,0)
		g.rod("chase_steel",frame*(at+Vector3.FORWARD*setback),frame*(at+Vector3.BACK*.65),.32)
		g.rod("chase_steel",frame*(at+Vector3(0,-1.16,-setback)),frame*at,.16)
	_sign_face(g,frame,&"v",size,campaign,trim)
	# The glass is recessed between coated returns so the side reads matte.
	for side: float in [-1., 1.]:
		g.box("signal_steel",frame*Vector3(side*(size.x*.5+.13),0,.988),Vector3(.23,size.y+.24,.20))
		g.box("signal_steel",frame*Vector3(0,side*(size.y*.5+.09),.989),Vector3(size.x+.25,.17,.20))
	var glow := g.lamp(frame*Vector3(0,.15,2.20),colour,1.26,size.y*.82)
	glow.light_volumetric_fog_energy = .14

static func _utilities(g: SET) -> void:
	var network := PIPES.for_section(g.root)
	for line in 2:
		var z := -185.0-float(line)*3.4
		var y := -56.0-float(line)*5.1
		var ends := Vector2(44,56)
		var path := PackedVector3Array([
			Vector3(ends.x-.5,-47,z),Vector3(ends.x+2.2,-47,z),Vector3(ends.x+2.2,y,z),
			Vector3(ends.y-2.2,y,z),Vector3(ends.y-2.2,-42,z),Vector3(ends.y+.5,-42,z)])
		network.add_pipe(path,Transform3D.IDENTITY,g.surfaces.chase_steel,1.12)
		g.box("waymark",Vector3((ends.x+ends.y)*.5,y-.45,z+.28),Vector3(2.9,.124,.18))
		for x: float in [ends.x+2.2,ends.y-2.2]:
			for height: float in [y+3.9,-49.4]:
				g.drum("tower_bronze",Vector3(x,height,z),Vector3(1.48,.54,1.48))
				var wall := ends.x if x<ends.x+3.0 else ends.y
				g.box("signal_steel",Vector3((x+wall)*.5,height-.32,z),Vector3(absf(x-wall)+.18,.32,.45))
	network.bake()

static func _atmosphere(g: SET, city: Node3D) -> void:
	var lamps := city.get_node(^"StreetMist/CityWorkLamps")
	lamps.get_node(^"VentilationTower").transform = _front(&"SwitchingExchange",-9.7,-39.0)
	lamps.get_node(^"FreightOffices").transform = _front(&"TransitExchange",4.0,-51.0)
	LIGHTING._fog(g.root,"MarketAir",Vector3(13,-54,-173),Vector3(57,40,61),.018,
		Color("bec5ce"),Color.BLACK,Vector3(.37,.43,.38))
	LIGHTING._fog(g.root,"FreightAir",Vector3(61,-51,-190),Vector3(83,45,82),.016,
		Color("9aa8b7"),Color.BLACK,Vector3(.41,.37,.42))
	var cool := g.lamp(Vector3(-6,-24,-128),Color("b4c6db"),.82,88.0)
	cool.name = "HarborSkyFill"
	cool.omni_attenuation = .53
	cool.light_volumetric_fog_energy = .13
	var warm := g.lamp(Vector3(34,-56,-155),Color("efb893"),1.8,55.0)
	warm.name = "MarketGalleryBounce"
	warm.omni_attenuation = .78
	warm.light_volumetric_fog_energy = .58
	var wall_fill := g.lamp(Vector3(46,10,-117),Color("9cbee7"),2.25,71.0)
	wall_fill.omni_attenuation = .52
	wall_fill.light_volumetric_fog_energy = .14
	var shaft_fill := g.lamp(Vector3(-37,16,-607),Color("a6b9c2"),3.2,374.0)
	shaft_fill.omni_attenuation = .51
	shaft_fill.light_volumetric_fog_energy = 2.5
	var west_fill := g.lamp(Vector3(-33,-49,-365),Color("acbab2"),2.4,151.0)
	west_fill.omni_attenuation = .55
	west_fill.light_volumetric_fog_energy = 4.6
	var canal_fill := g.lamp(Vector3(32,-72,-252),Color("e1b681"),2.35,101.0)
	canal_fill.omni_attenuation = .51
	canal_fill.light_volumetric_fog_energy = 5.1
	LIGHTING._fog(g.root,"DistantCanyonAir",Vector3(-40,26,-670),Vector3(334,258,390),.0053,
		Color("d1dbda"),Color.BLACK,Vector3(.35,.37,.33))
	LIGHTING._fog(g.root,"LowerStreetAir",Vector3(32,-69,-261),Vector3(128,72,161),.010,
		Color("e1d9c8"),Color.BLACK,Vector3(.36,.39,.36))
	LIGHTING._fog(g.root,"WestGalleryAir",Vector3(-41,-37,-387),Vector3(195,143,176),.007,
		Color("d3dad6"),Color.BLACK,Vector3(.35,.43,.34))
	for lamp: SpotLight3D in g.root.find_children("*","SpotLight3D",true,false):
		lamp.shadow_enabled = false
		var name_hint := String(lamp.name)
		lamp.distance_fade_begin = 296.0
		lamp.distance_fade_length = 65.0
		if not name_hint.begins_with("PanelSpill"):
			lamp.light_energy *= .40
			lamp.light_volumetric_fog_energy *= .48
