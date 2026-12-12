extends Node3D
## Combat uses the level deck as its coordinate frame. The shaft sections move
## past that frame at the same grade as the physical guides.

const LAMP_KIT := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const M := preload("res://scripts/levels/prologue/level_01/maintenance_environment.gd")
const FITTINGS := preload("res://scripts/levels/chapter_01/facility_fittings.gd")
const WALKWAY := preload("res://scripts/levels/chapter_01/lift_walkway_art.gd")
const EXTERIOR := preload("res://scripts/levels/chapter_01/lift_exterior.gd")
const CITY_AUDIO := preload("res://scripts/levels/chapter_01/lift_city_audio.gd")
const PILLAR := preload("res://scripts/levels/chapter_01/lift_pillar_pass.gd")
const FREIGHT := preload("res://scripts/levels/chapter_01/freight_art.gd")
const CARGO_ROLL := preload("res://scripts/levels/chapter_01/crawler_cargo_roll.gd")
const DECK_SHADER := preload("res://scripts/levels/chapter_01/inclined_lift_deck.gdshader")
const DECK_ROUGHNESS := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Roughness.png")
const DECK_STEEL_COLOUR := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_BaseColor.png")
const NORMALS := preload("res://scripts/dream/surface_normals.gd")
const SHAFT_BED_SHADER := preload("res://scripts/levels/chapter_01/shaft_steel_bed.gdshader")
const TRAVEL_STREAM := preload("res://sfx/h06/lift_motor.res")
const TRAVEL_DB := -24.0
const PLATFORM_PANEL := preload("res://art/Dream/CC0/QuaterniusSciFiStandard/Platform_Metal2.scn")
const CABLE_SPUR := "res://art/Dream/CC0/AtriumLoop11/quaternius/Prop_Cable_3.scn"
const CRUISE_SPEED := 3.35
const SHAFT_RUNOUT_SECONDS := 5.0
const ARRIVAL_TIME := SHAFT_RUNOUT_SECONDS + PILLAR.COVER_SECONDS
# The city shot runs for this long between the two full-frame wipes.
const EXTERIOR_DURATION := 32.0
const EXTERIOR_CRUISE := PILLAR.CLEAR_SECONDS + EXTERIOR_DURATION + PILLAR.COVER_SECONDS
const EXTERIOR_BRAKE := 0.46
# The landing is 20.15 m down the guide in plan. The eased brake averages half speed.
const EXTERIOR_SPEED := 20.15 / (EXTERIOR_CRUISE + EXTERIOR_BRAKE * 0.5)
const SHAFT_NORTH := PLAN.ARENA_DECK.position.y-28.2
const SHELL_BASE := -10.0
const SHELL_RIM := 42.0
const WALL_THICKNESS := .76
const WALL_CLEARANCE := 2.26
const LASER_WALL_LAYER := 1 << 10
const LASER_WALL_LIGHT_OFFSET := .64
const BAY_LENGTH := 6.4
const BAY_COUNT := 12
const WORK_BEAM_NEAR_Z := PLAN.ARENA_DECK.position.y+8.0
const WORK_LAMP_OFFSET := Vector3(.21,6.35,-1.48)
const SERVICE_LAMP_OFFSET := Vector3(-.21,3.45,1.31)
const WORK_BEAM_ENERGY := 17.2
const SERVICE_BEAM_ENERGY := 5.3
const GUIDE_GRADE := 6.0/10.4
const RAIL_HALF_GAUGE := 4.7
const FRONT_RAIL_LEVEL := -1.03
const RAIL_HEAD_WIDTH := .52
const RAIL_HEAD_TOP := .32
const WALL_GUIDE_REACH := WALL_CLEARANCE-.55
const WALL_GUIDE_X := PLAN.ARENA_DECK.size.x*.5+WALL_GUIDE_REACH
const WALL_GUIDE_RISE := 1.10
const SHUDDER_CYCLES := 3.25
enum Travel { DOCKED, ASCENDING, ARRIVING, UPPER, OPEN_AIR }

var travel_age := 0.0
var travel := Travel.DOCKED
var distance := 0.0
var speed := 0.0
var deck_vertical_offset := 0.0
var _shudder_amplitude := 0.0
var _shudder_duration := 0.0
var _shudder_elapsed := 0.0
var lower_landing: Node3D
var exterior: EXTERIOR
var pillar := PILLAR.new()
var city_audio := CITY_AUDIO.new()
var _wall_shoes: Array[Node3D] = []
var shaft_bays: Array[Node3D] = []
var _laser_deck: ShaderMaterial
var _laser_segments := PackedVector4Array()
var _laser_wall_lights: Array[OmniLight3D] = []
var work_beam: SpotLight3D
var service_beam: SpotLight3D
var work_origin: Vector3
var service_origin: Vector3
var cargo_rail: MeshInstance3D
var is_docked: bool:
	get: return travel == Travel.DOCKED
var rim_material := M.metal(Color("30383f"), .52)
var guide_material := M.metal(Color("a7aca9"), .38)
var frame_material := M.metal(Color("21252b"), .62)
var handrail_material := M.metal(Color("cd693e"), .54)
var carriage_paint := M.metal(Color("b29845"), .56)
var service_pipe := M.metal(Color("63888d"), .46)
var cable_rubber := M.rubber(Color("373c3e"), .88)
var cable_jacket := M.rubber(Color("ac673d"), .82)
var signal_material := LAMP_KIT.SIGNAL.lens(LAMP_KIT.SIGNAL.STOP,.56)
var dock_light := M.metal(Color("eff4e4"), .78, false)
var deck_light := M.metal(Color("ffbd65"), .78, false)
var platform_mesh: Mesh
var panel_transform: Transform3D
var panel_bounds: AABB
var travel_audio: AudioStreamPlayer3D
var _sfx_manager: Node
var _tinnitus_audio: AudioStreamPlayer
var _tinnitus_layer: CanvasLayer
var _tinnitus_rect: ColorRect
var _tinnitus_mat: ShaderMaterial
var _exhaust_weight := 0.0

func _ready() -> void:
	name = "InclinedCargoPlatform"
	pillar.custom_viewport = get_window()
	add_child(pillar)
	add_child(city_audio)
	_sfx_manager = get_tree().root.get_node_or_null("SFXManager")
	travel_audio = AudioStreamPlayer3D.new()
	travel_audio.name = "TravelMotor"
	travel_audio.stream = TRAVEL_STREAM
	travel_audio.bus = &"Environment"
	travel_audio.process_mode = Node.PROCESS_MODE_PAUSABLE
	travel_audio.max_polyphony = 1
	travel_audio.max_distance = 34.0
	travel_audio.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	travel_audio.panning_strength = 0.55
	var center := PLAN.ARENA_DECK.get_center()
	travel_audio.position = Vector3(center.x, -0.4, center.y)
	add_child(travel_audio)
	visibility_changed.connect(_stop_audio_when_hidden)

func build(art: RefCounted) -> void:
	build_car(art.fittings, false, art.arena_cargo != null)
	_build_shaft(art)
	_build_laser_lights()
	exterior = EXTERIOR.new()
	exterior.brace_approaching.connect(city_audio.play_brace)
	add_child(exterior)
	art._prepend_steps(exterior.prepare(self, PLAN.ARENA_DECK, art.world.camera_3d))
	city_audio.mount_traffic(exterior.city)
	_present_travel()

func build_car(fittings: FITTINGS, upper_exit := false, cargo_rail_enabled := false) -> void:
	dock_light.emission_enabled = true
	dock_light.emission = Color("dde6ed")
	dock_light.emission_energy_multiplier = 1.4
	deck_light.emission_enabled = true
	deck_light.emission = Color("ffbc64")
	deck_light.emission_energy_multiplier = 1.45
	var source := PLATFORM_PANEL.instantiate() as Node3D
	add_child(source)
	source.hide()
	var visual := source as MeshInstance3D
	if visual == null:
		visual = source.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	platform_mesh = visual.mesh
	panel_transform = global_transform.affine_inverse()*visual.global_transform
	panel_bounds = panel_transform*visual.get_aabb()
	source.queue_free()
	_build_deck(fittings, upper_exit, cargo_rail_enabled)

func _deck_finish(size: Vector2) -> ShaderMaterial:
	var finish := ShaderMaterial.new()
	finish.shader = DECK_SHADER
	finish.set_shader_parameter("worn_surface", load(FITTINGS.CONCRETE+"Diffuse.res"))
	finish.set_shader_parameter("panel_trim", (platform_mesh.surface_get_material(0) as StandardMaterial3D).albedo_texture)
	finish.set_shader_parameter("steel_roughness", DECK_ROUGHNESS)
	finish.set_shader_parameter("steel_colour", DECK_STEEL_COLOUR)
	finish.set_shader_parameter("steel_normal", NORMALS.pixels(NORMALS.BRUSHED_STEEL))
	finish.set_shader_parameter("deck_half", size*.5)
	finish.set_shader_parameter("dock_half_width", PLAN.BRIDGE_WIDTH*.5)
	return finish

func _build_deck(fittings: FITTINGS, upper_exit: bool, cargo_rail_enabled: bool) -> void:
	var area := PLAN.ARENA_DECK
	var middle := area.get_center()
	var at := Vector3(middle.x,0,middle.y)
	M.box(self,"DeckSheet",Vector3(area.size.x-.05,.15,area.size.y-.05),at-Vector3.UP*.10,frame_material)
	# Batch the original CC0 meshes. Each panel keeps its vertices and trim UVs;
	# the entire top shares one set of markings and one moving transform.
	var count := Vector2i(ceili(area.size.x/4.),ceili(area.size.y/4.))
	var step := area.size/Vector2(count)
	var basis := Basis.from_scale(Vector3(step.x/panel_bounds.size.x,1.,step.y/panel_bounds.size.z))
	var pivot := panel_bounds.get_center()
	pivot.y = panel_bounds.end.y
	var batch := SurfaceTool.new()
	for z in count.y:
		for x in count.x:
			var offset := Vector2(x+.5,z+.5)*step-area.size*.5
			batch.append_from(platform_mesh,0,Transform3D(basis,Vector3(offset.x,0.,offset.y)-basis*pivot)*panel_transform)
	var deck := MeshInstance3D.new()
	deck.name = "OnePieceBattleDeck"
	deck.mesh = batch.commit()
	_laser_deck = _deck_finish(area.size)
	deck.material_override = _laser_deck
	deck.position = at
	add_child(deck)
	_build_deck_frame(area)
	for side: float in [-1.0, 1.0]:
		var deck_edge := middle.x+side*area.size.x*.5
		var x := deck_edge-side*.19
		for section in 5:
			var z := area.position.y+(section+.5)*area.size.y/5.
			fittings.fit(self,"BottomSimple_Straight",Vector3(x,.044,z),Vector3(.18,.092,area.size.y/5.-.022))
		for z: float in [area.position.y+1.4,middle.y,area.end.y-1.4]:
			M.box(self, "InsetDeckMarker", Vector3(.10,.037,.33), Vector3(x-side*.66,.008,z), deck_light)
	var front_bogie_z := area.position.y+2.35
	for z: float in [front_bogie_z,area.end.y-5.8]:
		M.box(self,"BogieCrossbeam",Vector3(RAIL_HALF_GAUGE*2.+1.45,.42,.88),Vector3(middle.x,-.63,z),frame_material)
		for side: float in [-1.,1.]:
			_build_carriage(fittings,middle.x+side*RAIL_HALF_GAUGE,z)
	for side: float in [-1.,1.]:
		_build_wall_guide_shoe(area,side,front_bogie_z)
		var side_x := middle.x+side*(PLAN.BRIDGE_WIDTH*.5+.19)
		M.box(self,"FlushDockingLight",Vector3(.18,.032,.40),Vector3(side_x,.010,area.end.y-.23),dock_light)
	_build_deck_guardrails(area, upper_exit, cargo_rail_enabled)

func _build_deck_frame(area: Rect2) -> void:
	var frame := WALKWAY.WAREHOUSE.MeshBuilder.new()
	var inside := area.grow(-.18)
	var corners := PackedVector2Array([inside.position,Vector2(inside.end.x,inside.position.y),
		inside.end,Vector2(inside.position.x,inside.end.y)])
	for side in corners.size():
		var start := corners[side]
		var end := corners[(side+1)%corners.size()]
		for y: float in [-.15,-.83]:
			frame.bar(guide_material,Vector3(start.x,y,start.y),Vector3(end.x,y,end.y),.22)
		var bays := ceili(start.distance_to(end)/3.6)
		for index in bays:
			var a := start.lerp(end,float(index)/bays)
			var b := start.lerp(end,float(index+1)/bays)
			frame.box(guide_material,Vector3(a.x,-.49,a.y),Vector3(.30,.72,.30))
			var top := a.lerp(b,.38 if index%2==0 else .62)
			var bottom := b if index%2==0 else a
			frame.bar(rim_material,Vector3(top.x,-.22,top.y),Vector3(bottom.x,-.79,bottom.y),.18)
	var visual := MeshInstance3D.new()
	visual.name = "OpenDeckFrame"
	visual.mesh = frame.bake()
	add_child(visual)

func _build_deck_guardrails(area: Rect2, upper_exit: bool, cargo_rail_enabled: bool) -> void:
	var edge := area.grow(-.28)
	var entry := PLAN.LIFT_ENTRY
	var half_width := PLAN.BRIDGE_WIDTH*.5
	var bevel := .55
	# Start on one side of the opening and wrap around to the other side.
	var path := PackedVector2Array([
		Vector2(entry.x-half_width,edge.end.y),Vector2(edge.position.x+bevel,edge.end.y),
		Vector2(edge.position.x,edge.end.y-bevel),Vector2(edge.position.x,edge.position.y+bevel),
		Vector2(edge.position.x+bevel,edge.position.y),Vector2(edge.end.x-bevel,edge.position.y),
		Vector2(edge.end.x,edge.position.y+bevel),Vector2(edge.end.x,edge.end.y-bevel),
		Vector2(edge.end.x-bevel,edge.end.y),Vector2(entry.x+half_width,edge.end.y)
	])
	var rails := WALKWAY.WAREHOUSE.MeshBuilder.new()
	for index in path.size()-1:
		if cargo_rail_enabled and index == 0:
			var left := Vector2(CARGO_ROLL.LANE_X - CARGO_ROLL.RAIL_WIDTH * .5, edge.end.y)
			var right := Vector2(CARGO_ROLL.LANE_X + CARGO_ROLL.RAIL_WIDTH * .5, edge.end.y)
			_add_rail_span(rails, path[index], right)
			_add_rail_span(rails, left, path[index + 1])
			cargo_rail = CARGO_ROLL.build_tail_rail(self, handrail_material, rim_material, guide_material)
		elif upper_exit and index==4:
			var left := Vector2(entry.x-half_width,edge.position.y)
			var right := Vector2(entry.x+half_width,edge.position.y)
			_add_rail_span(rails,path[index],left)
			_add_rail_post(rails,left)
			_add_rail_span(rails,right,path[index+1])
		else:
			_add_rail_span(rails,path[index],path[index+1])
	_add_rail_post(rails,path[-1])
	var visual := MeshInstance3D.new()
	visual.name = "PlatformGuardrails"
	visual.mesh = rails.bake()
	add_child(visual)

func _add_rail_span(rails, start: Vector2, end: Vector2) -> void:
	rails.bar(handrail_material,Vector3(start.x,1.02,start.y),Vector3(end.x,1.02,end.y),.082)
	rails.bar(rim_material,Vector3(start.x,.52,start.y),Vector3(end.x,.52,end.y),.041)
	var posts := ceili(start.distance_to(end)/3.45)
	for index in posts:
		_add_rail_post(rails,start.lerp(end,float(index)/posts))

func _add_rail_post(rails, at: Vector2) -> void:
	rails.box(rim_material,Vector3(at.x,.50,at.y),Vector3(.084,1.,.084))
	rails.box(guide_material,Vector3(at.x,.033,at.y),Vector3(.24,.065,.24))

func _build_carriage(fittings: FITTINGS, x: float, z: float) -> void:
	var y := guide_axis_height(z)
	var carriage := Node3D.new()
	carriage.name = "DeckGuideCarriage"
	carriage.position = Vector3(x,y,z)
	carriage.rotation.x = atan(GUIDE_GRADE)
	add_child(carriage,true)
	M.box(carriage,"GuideSaddle",Vector3(1.04,.22,1.52),Vector3(0,RAIL_HEAD_TOP+.11,0),carriage_paint)
	for cheek: float in [-1.,1.]:
		M.box(carriage,"RailCaptureJaw",Vector3(.21,.65,1.52),Vector3(cheek*(RAIL_HEAD_WIDTH*.5+.118),.10,0),rim_material)
	fittings.fit(carriage,"Prop_PipeHolder",Vector3(0,.61,0),Vector3(.72,.22,.82))
	var saddle := carriage.position+Vector3(0,.53,0)
	for offset: float in [-.73,.73]:
		var sill := Vector3(x,-.64,z+offset)
		var support := M.box(self,"CarriageToDeckBrace",Vector3(.36,.31,sill.distance_to(saddle)+.22),
			(sill+saddle)*.5,rim_material)
		support.look_at(to_global(saddle))

func _build_wall_guide_shoe(area: Rect2, side: float, z: float) -> void:
	var deck_edge := area.get_center().x+side*area.size.x*.5
	var y := guide_axis_height(z)+WALL_GUIDE_RISE*Vector2(1.,GUIDE_GRADE).length()
	var shoe := Node3D.new()
	shoe.name = "WestWallGuideShoe" if side<0. else "EastWallGuideShoe"
	shoe.position = Vector3(deck_edge+side*WALL_GUIDE_REACH,y,z)
	shoe.rotation.x = atan(GUIDE_GRADE)
	add_child(shoe)
	_wall_shoes.append(shoe)
	var assembly := WALKWAY.WAREHOUSE.MeshBuilder.new()
	assembly.box(rim_material,Vector3(-side*WALL_GUIDE_REACH*.58,.17,0.),Vector3(WALL_GUIDE_REACH*.97,.38,.86))
	assembly.box(frame_material,Vector3(-side*WALL_GUIDE_REACH,.51,0.),Vector3(.48,.86,.92))
	assembly.box(carriage_paint,Vector3(-side*.40,0.,0.),Vector3(.36,.58,1.12))
	for level: float in [-.44,.44]:
		assembly.box(guide_material,Vector3(-side*.19,level,0.),Vector3(.34,.18,1.02))
	var mesh := MeshInstance3D.new()
	mesh.mesh = assembly.bake()
	shoe.add_child(mesh)

func _build_shaft(art: RefCounted) -> void:
	var walls: Node3D = art.wall_root
	var area := PLAN.ARENA_DECK
	var mid_x := area.get_center().x
	lower_landing = Node3D.new()
	lower_landing.name = "BoardingBridge"
	walls.add_child(lower_landing)
	WALKWAY.build_bridge(art,lower_landing,dock_light)
	var shaft_walls: ShaderMaterial = art.fittings.graphite_wall.duplicate()
	shaft_walls.set_shader_parameter("enamel", Color("a2a39e"))
	shaft_walls.set_shader_parameter("panel_pitch", 3.2)
	shaft_walls.set_shader_parameter("weathering", .52)
	shaft_walls.set_shader_parameter("albedo_contrast", 1.72)
	shaft_walls.set_shader_parameter("surface_normal", load(FITTINGS.CONCRETE+"nor_gl.res"))
	shaft_walls.set_shader_parameter("normal_depth", .54)
	shaft_walls.set_shader_parameter("roughness_map", load(FITTINGS.CONCRETE+"Rough.res"))
	shaft_walls.set_shader_parameter("attached_finish",true)
	var bed := PlaneMesh.new()
	var slope_span := BAY_LENGTH*Vector2(1.,GUIDE_GRADE).length()
	bed.size = Vector2(area.size.x+2.*WALL_CLEARANCE+.08,slope_span)
	var iron := load(WALKWAY.WAREHOUSE.IRON_DIFF) as Texture2D
	var iron_normal := load(WALKWAY.WAREHOUSE.IRON_NOR) as Texture2D
	service_pipe.albedo_texture = iron
	service_pipe.normal_enabled = true
	service_pipe.normal_texture = iron_normal
	service_pipe.normal_scale = .56
	service_pipe.metallic = .62
	service_pipe.roughness = .44
	service_pipe.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	var bed_finish := ShaderMaterial.new()
	bed_finish.shader = SHAFT_BED_SHADER
	bed_finish.set_shader_parameter("brushed_steel",iron)
	bed_finish.set_shader_parameter("steel_normal",iron_normal)
	bed_finish.set_shader_parameter("worn_surface",load(FITTINGS.CONCRETE+"Diffuse.res"))
	bed_finish.set_shader_parameter("plate_span",bed.size/Vector2(12.,1.))
	bed.material = bed_finish
	var inspection_grates := _shaft_inspection_grates()
	var slide_rails := _wall_slide_rail_mesh(slope_span)
	var wall_bracket := _shaft_wall_bracket()
	for index in BAY_COUNT:
		var bay := Node3D.new()
		bay.name = "ShaftBay%d"%index
		walls.add_child(bay)
		shaft_bays.append(bay)
		for side: float in [-1.,1.]:
			var edge := mid_x+side*area.size.x*.5
			var wall_face := edge+side*WALL_CLEARANCE
			_build_outer_wall(art,bay,wall_face+side*WALL_THICKNESS*.5,side,shaft_walls)
			if index%2==0: _build_wall_light(art,bay,wall_face,side)
		if index % 3 == 1:
			var wall_side := -1.0 if index % 2 == 1 else 1.0
			var bracket := MeshInstance3D.new()
			bracket.name = "ShaftWallBracket"
			bracket.mesh = wall_bracket
			bracket.position = Vector3(mid_x + wall_side * (area.size.x * 0.5 + WALL_CLEARANCE), 6.6, 2.08)
			bracket.rotation.y = PI if wall_side > 0.0 else 0.0
			bracket.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bay.add_child(bracket)
		var guideway := _build_guideway(art,bay,mid_x,index%2==0,bed)
		var rails := MeshInstance3D.new()
		rails.name = "WallSlideRails"
		rails.position.y = WALL_GUIDE_RISE
		rails.mesh = slide_rails
		rails.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		guideway.add_child(rails)
		if index%2==0:
			var grates := MeshInstance3D.new()
			grates.name = "ShaftInspectionGrates"
			grates.mesh = inspection_grates
			grates.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			guideway.add_child(grates)

func _shaft_wall_bracket() -> ArrayMesh:
	# The knee ends inside the gap between the wall face and the playable deck.
	var steel := M.metal(Color("0b0e10"), 0.96)
	var frame := WALKWAY.WAREHOUSE.MeshBuilder.new()
	frame.box(steel, Vector3(0.065, 0.0, 0.0), Vector3(0.13, 1.74, 0.42))
	frame.box(steel, Vector3(0.77, 0.52, 0.0), Vector3(1.46, 0.19, 0.25))
	frame.box(frame_material, Vector3(0.77, 0.64, 0.0), Vector3(1.50, 0.05, 0.32))
	frame.bar(steel, Vector3(0.10, -0.69, 0.0), Vector3(1.37, 0.52, 0.0), 0.16)
	return frame.bake()

func _shaft_inspection_grates() -> ArrayMesh:
	var size := Vector2(6.0,1.52)
	var grate_mat := FREIGHT.make_grate_material(true,size)
	var grates := WALKWAY.WAREHOUSE.MeshBuilder.new()
	for side: float in [-1.,1.]:
		var x := side*10.40
		var z := -.90 if side<0. else 1.10
		var edge := size*.5
		var top := .235
		grates.quad(grate_mat,Vector3(x-edge.x,top,z-edge.y),Vector3(x+edge.x,top,z-edge.y),
			Vector3(x+edge.x,top,z+edge.y),Vector3(x-edge.x,top,z+edge.y),Vector3.UP)
		for end: float in [-1.,1.]:
			grates.box(rim_material,Vector3(x,top-.07,z+end*edge.y),Vector3(size.x+.18,.22,.16))
			grates.box(guide_material,Vector3(x+end*edge.x,top-.07,z),Vector3(.14,.20,size.y))
		for support: float in [7.12,12.90]:
			grates.box(frame_material,Vector3(side*support,-.56,z),Vector3(.44,1.49,.64))
	return grates.bake()

func _wall_slide_rail_mesh(length: float) -> ArrayMesh:
	var rail := WALKWAY.WAREHOUSE.MeshBuilder.new()
	for side: float in [-1.,1.]:
		var x := side*WALL_GUIDE_X
		rail.box(frame_material,Vector3(x+side*.36,0.,0.),Vector3(.19,.78,length))
		rail.box(rim_material,Vector3(x+side*.095,0.,0.),Vector3(.53,.31,length))
		for height: float in [-.245,.245]:
			rail.box(guide_material,Vector3(x-side*.10,height,0.),Vector3(.23,.19,length))
		for z: float in [-length*.29,length*.29]:
			rail.box(rim_material,Vector3(x+side*.37,0.,z),Vector3(.38,1.03,.44))
			rail.box(carriage_paint,Vector3(x+side*.27,.38,z),Vector3(.26,.16,.37))
	return rail.bake()

func _build_outer_wall(art: RefCounted, bay: Node3D, x: float, side: float, finish: ShaderMaterial) -> void:
	var suffix := "West" if side<0. else "East"
	var footprint := Rect2(x-WALL_THICKNESS*.5,-BAY_LENGTH*.5,WALL_THICKNESS,BAY_LENGTH)
	var wall: MeshInstance3D = art.boundary_wall(bay,"OuterShaftWall"+suffix,footprint,SHELL_BASE,
		SHELL_RIM-SHELL_BASE,Vector2(side,0),finish,true)
	wall.layers |= LASER_WALL_LAYER
	# The rim is above the gameplay frustum. Keep the concrete face vertical
	# and its sloped top and bottom flush with neighbouring bays.
	wall.basis = Basis(Vector3.RIGHT,Vector3.UP,Vector3(0.,-GUIDE_GRADE,1.))
	var z := BAY_LENGTH*.5-.42
	var joint_y := SHELL_RIM-GUIDE_GRADE*z
	var cover := M.box(bay,"OuterWallJointCover"+suffix,Vector3(.08,SHELL_RIM-SHELL_BASE,.20),
		Vector3(x-side*WALL_THICKNESS*.5+side*.026,joint_y-(SHELL_RIM-SHELL_BASE)*.5,z),rim_material)
	cover.basis = wall.basis
	cover.layers |= LASER_WALL_LAYER
	art.cutout.register_mesh(cover,true)

func _build_laser_lights() -> void:
	_laser_segments.resize(6)
	for index in _laser_segments.size():
		var light := OmniLight3D.new()
		light.name = "LaserWallImpact%d" % (index+1)
		light.light_cull_mask = LASER_WALL_LAYER
		light.light_color = Color("ff4435")
		light.light_energy = 3.2
		light.light_indirect_energy = 0.0
		light.light_volumetric_fog_energy = 0.0
		light.omni_range = 2.55
		light.omni_attenuation = 1.65
		light.hide()
		add_child(light)
		_laser_wall_lights.append(light)

func set_laser_illumination(a: Vector3, b: Vector3, index: int, wall_side: float, max_range: float,
		contact_normal := Vector2.ZERO, radial := false) -> Vector3:
	var area := PLAN.ARENA_DECK
	var center := area.get_center()
	_laser_segments[index] = Vector4(a.x-center.x,a.z-center.y,b.x-center.x,b.z-center.y)
	var impact := _laser_wall_contact(a,b,wall_side,max_range)
	var light := _laser_wall_lights[index]
	if impact != b:
		light.position = impact-Vector3(wall_side*LASER_WALL_LIGHT_OFFSET,0,0)
		light.light_cull_mask = LASER_WALL_LAYER
		light.omni_range = 2.55
		light.light_energy = 2.55 if radial else 3.2
	elif not contact_normal.is_zero_approx():
		light.position = b+Vector3(contact_normal.x,0.,contact_normal.y)*.32
		light.light_cull_mask = 1
		light.omni_range = 1.65
		light.light_energy = 1.4 if radial else 2.1
	light.visible = impact != b or not contact_normal.is_zero_approx()
	return impact

func _laser_wall_contact(a: Vector3, b: Vector3, side: float, max_range: float) -> Vector3:
	var span := b-a
	if side == 0.0 or span.x*side <= .001 or span.length_squared() < .001: return b
	# Continue the visible ray from the marked deck-side barrier to the actual shaft face.
	var area := PLAN.ARENA_DECK
	var wall_x := area.get_center().x+side*(area.size.x*.5+WALL_CLEARANCE)
	var impact := a+span*((wall_x-a.x)/span.x)
	if a.distance_squared_to(impact) > max_range*max_range: return b
	if impact.z < SHAFT_NORTH or impact.z > SHAFT_NORTH+BAY_COUNT*BAY_LENGTH: return b
	var height := impact.y+_shaft_grade_at(impact.z)+deck_vertical_offset
	if height < SHELL_BASE or height > SHELL_RIM: return b
	return impact

func apply_laser_illumination(ray_count: int) -> void:
	if ray_count > 0:
		_laser_deck.set_shader_parameter("laser_segments", _laser_segments)
	_laser_deck.set_shader_parameter("laser_count", ray_count)
	for index in range(ray_count, _laser_wall_lights.size()):
		_laser_wall_lights[index].hide()

func _build_wall_light(art: RefCounted, walls: Node3D, face: float, side: float) -> void:
	var work_light := side < 0.0
	var mount := Vector3(face,0,0)+(WORK_LAMP_OFFSET if work_light else SERVICE_LAMP_OFFSET)
	var tint := Color("c2dddd") if work_light else Color("ffc18a")
	var lamp: Node3D = art.fittings.fit(walls,"Prop_Light_Wide",mount,
		Vector3(1.85,.17,.34),Vector3(0,-side*90,0))
	art.cutout.register_tree(lamp,true)
	var diffuser := M.box(walls,"ServiceLampDiffuser",Vector3(.22,.055,1.59),
		mount+Vector3(-side*.21,-.085,0),dock_light if work_light else deck_light)
	var light_cover := LAMP_KIT.indicator(walls,"BeaconLens",Vector3(.078,.17,.15),
		mount+Vector3(side*.14,-.18,1.28),signal_material,Vector3.LEFT*side)
	art.cutout.register_tree(light_cover,true)
	var pool: OmniLight3D = art._omni(walls,"PassingServiceGlow",mount+Vector3(-side*.89,-.47,.10),tint,
		1.65 if work_light else 3.55, 6.2 if work_light else 9.6,1.5,false)
	art.OPTICS.mark_fixture(walls, pool, [diffuser], -INF, Vector3.LEFT*side)

func _build_guideway(art: RefCounted, bay: Node3D, center: float, lit: bool, bed_mesh: PlaneMesh) -> Node3D:
	var length := bed_mesh.size.y
	var guideway := Node3D.new()
	guideway.name = "CentralInclinedGuideway"
	guideway.position = Vector3(center,guide_axis_height(PLAN.ARENA_DECK.get_center().y),0)
	guideway.rotation.x = atan(GUIDE_GRADE)
	bay.add_child(guideway)
	var bed := MeshInstance3D.new()
	bed.name = "ShaftSteelBed"
	bed.mesh = bed_mesh
	bed.position.y = -1.32
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	guideway.add_child(bed)
	bed.set_instance_shader_parameter("wear_offset",float(bay.get_index())*.37)
	for side: float in [-1.,1.]:
		var track := Node3D.new()
		track.name = "WestRail" if side<0. else "EastRail"
		track.position.x = side*RAIL_HALF_GAUGE
		guideway.add_child(track)
		M.box(track,"RailWeb",Vector3(.25,.58,length),Vector3(0,-.075,0),rim_material)
		M.box(track,"RailFoot",Vector3(.58,.13,length),Vector3(0,-.365,0),frame_material)
		M.box(track,"RunningSurface",Vector3(RAIL_HEAD_WIDTH,.14,length),Vector3(0,RAIL_HEAD_TOP-.07,0),guide_material)
		M.box(track,"InclinedFoundation",Vector3(1.32,.72,length),Vector3(0,-.985,0),rim_material)
		art.fittings.fit(track,"BottomSimple_Straight",Vector3(side*.44,-.56,0),Vector3(.26,.18,length))
	for slot in 4:
		var z := ((slot+.5)/4.-.5)*length
		M.box(guideway,"CrossSleeper",Vector3(RAIL_HALF_GAUGE*2.+5.1,.21,.42),Vector3(0,-.53,z),rim_material)
		for x: float in [-RAIL_HALF_GAUGE-.43,RAIL_HALF_GAUGE+.43]:
			M.box(guideway,"RailFastener",Vector3(.22,.18,.34),Vector3(x,-.36,z),carriage_paint)
	_build_guideway_services(art,guideway,length)
	if lit:
		var lamp_at := Vector3(-RAIL_HALF_GAUGE-1.16,.38,-.77)
		var lens := M.box(guideway,"GuideInspectionLens",Vector3(.10,.075,.48),lamp_at,dock_light)
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var light: OmniLight3D = art._omni(guideway,"GuidewayWash",lamp_at+Vector3(.25,.32,0),Color("7ea7bb"),2.35,7.2,1.68,false)
		art.OPTICS.mark_fixture(guideway, light, [lens], -INF, Vector3.UP)
	return guideway

func _build_guideway_services(art: RefCounted, guideway: Node3D, length: float) -> void:
	var half := length*.5
	var services := Node3D.new()
	services.name = "GuidewayServices"
	guideway.add_child(services)
	for side: float in [-1.,1.]:
		for offset: float in [3.10,4.61]:
			var radius := .64 if offset<4. else .52
			var x := side*(RAIL_HALF_GAUGE+offset)
			var axis := Vector3(x,-.64,0.)
			var a := axis-Vector3.FORWARD*half
			var b := axis+Vector3.FORWARD*half
			M.pipe(services,a,b,radius,service_pipe)
			var flange := M.cylinder(services,"PipeFlange",radius+.105,.29,axis+Vector3(0,0,half-.68),rim_material)
			flange.rotation.x = PI*.5
		var holder_x := side*(RAIL_HALF_GAUGE+3.85)
		art.fittings.fit(services,"Prop_PipeHolder",Vector3(holder_x,-1.08,-half+.43),Vector3(3.12,.41,.44))
	M.box(services,"CableTray",Vector3(1.70,.19,length),Vector3(0,-.47,0),frame_material)
	for side: float in [-1.,1.]:
		M.box(services,"CableTrayLips",Vector3(.11,.22,length),Vector3(side*.83,-.34,0),rim_material)
	for strand in 5:
		var x := (strand-2)*.255
		var jacket := cable_jacket if strand==1 else cable_rubber
		M.pipe(services,Vector3(x,-.255,half),Vector3(x,-.255,-half),.105,jacket)
	M.box(services,"CableRetainer",Vector3(1.54,.094,.23),Vector3(0,-.118,-half+.28),guide_material)
	var junction := Vector3(1.46,-.27,-half+1.08)
	M.box(services,"CableJunction",Vector3(.74,.37,.72),junction,rim_material)
	M.box(services,"JunctionPlate",Vector3(.50,.038,.52),junction+Vector3.UP*.20,guide_material)
	art.fittings.fit(services,CABLE_SPUR,Vector3(.92,-.222,junction.z+.29),Vector3(.93,.25,.95))

func build_board_gate(art: RefCounted) -> Node3D:
	var entry := PLAN.LIFT_ENTRY-Vector2(0.,.28)
	var half_width := Vector2(PLAN.BRIDGE_WIDTH*.5,0)
	var rails := WALKWAY.WAREHOUSE.MeshBuilder.new()
	_add_rail_span(rails,entry-half_width,entry+half_width)
	var railing := MeshInstance3D.new()
	railing.name = "DockSafetyRail"
	railing.mesh = rails.bake()
	add_child(railing)
	art.cutout.register_mesh(railing,true)
	return railing

func light_shaft(art: RefCounted) -> void:
	if is_instance_valid(cargo_rail):
		_light_cargo_lane(art)
	var entry := PLAN.LIFT_ENTRY
	var dock: SpotLight3D = art._spot(lower_landing,"DockHeaderLamp",Vector3(entry.x+2.,4.35,entry.y+2.65),
		Vector3(entry.x-.40,0.,entry.y-.55),Color("f1bb83"),4.8,15.0,52.0)
	dock.spot_angle_attenuation = 1.9
	dock.shadow_reverse_cull_face = true
	dock.shadow_blur = .95
	var bridge := PLAN.ARENA_BRIDGE
	for z: float in [bridge.end.y-2.,bridge.get_center().y]:
		art._omni(lower_landing,"BridgeWorkLight",Vector3(entry.x,3.45,z),Color("c7d8db"),2.6,8.5,1.55,false)
	var deck := PLAN.ARENA_DECK
	var mid_x := deck.get_center().x
	art._omni(self,"CargoBayFill",Vector3(mid_x,5.2,deck.get_center().y+2.4),Color("b2c7d8"),1.6,20.,1.42,false)
	work_origin = Vector3(deck.position.x-WALL_CLEARANCE,0,0)+WORK_LAMP_OFFSET+Vector3(.42,-.17,.12)
	service_origin = Vector3(deck.end.x+WALL_CLEARANCE,0,0)+SERVICE_LAMP_OFFSET+Vector3(-.52,-.21,0)
	work_beam = art._spot(art.lights_root,"ShaftWorkBeam",work_origin,
		Vector3(mid_x+3.15,-.5,WORK_LAMP_OFFSET.z+4.15),Color("c2dddd"),WORK_BEAM_ENERGY,26.5,42.0)
	work_beam.spot_angle_attenuation = 2.0
	work_beam.shadow_reverse_cull_face = true
	work_beam.shadow_bias = .065
	work_beam.shadow_blur = .85
	service_beam = art._spot(art.lights_root,"ShaftServiceRim",service_origin,
		Vector3(mid_x+1.9,.7,SERVICE_LAMP_OFFSET.z-2.6),Color("ffd5ae"),SERVICE_BEAM_ENERGY,18.5,36.0)
	service_beam.spot_angle_attenuation = 2.1
	service_beam.shadow_enabled = false
	_sync_shaft_beams()
	const ATMO := preload("res://scripts/dream/scene_atmosphere_fx.gd")
	var shaft_atmo := Node3D.new()
	shaft_atmo.name = "LiftShaftAtmosphere"
	shaft_atmo.set_meta(&"independent_scene_lights", true)
	add_child(shaft_atmo)
	# Warm industrial heat rising from the deep shaft beneath the lift deck.
	ATMO.add_accent_light(shaft_atmo, &"ShaftDeepAmberUpwell",
		Vector3(mid_x, -2.4, deck.get_center().y), Color("ff8c3e"), 2.4, 15.0, 1.45, 2.8)
	ATMO.add_fog_volume(shaft_atmo, &"LiftShaftMist",
		Vector3(mid_x, 1.2, deck.get_center().y),
		Vector3(deck.size.x + 6.5, 6.2, deck.size.y + 6.5),
		0.026, Color(0.90, 0.93, 0.96), 1, -0.32, Vector3.ZERO, Vector3(0.24, 0.24, 0.24), 0.12)
	ATMO.add_lit_dust_volume(shaft_atmo, &"LiftShaftDust",
		Vector3(mid_x, 1.6, deck.get_center().y),
		Vector3(deck.size.x + 2.0, 3.6, deck.size.y + 2.0),
		48, Color(0.94, 0.90, 0.86), 1307, 0.92, 0.22)

func _light_cargo_lane(art: RefCounted) -> void:
	var rail := cargo_rail.position
	var at := rail + Vector3(1.60, 1.46, .43)
	var aim := rail + Vector3(-.34, .72, -1.95)
	M.box(self, "CargoInspectionMount", Vector3(.14, 1.63, .14), at - Vector3.UP * .81, rim_material)
	M.box(self, "CargoInspectionBracket", Vector3(.27, .15, .63), Vector3(at.x, -.12, rail.z + .22), rim_material)
	var light: SpotLight3D = art._spot(self, "CargoInspectionSpot", at, aim, Color("ffe4c5"), 8.7, 8.3, 42.)
	light.spot_angle_attenuation = 1.6
	light.shadow_enabled = false
	light.light_volumetric_fog_energy = .12
	M.box(light, "SteelBack", Vector3(.31, .23, .18), Vector3(0., 0., .108), rim_material)
	M.box(light, "RecessedLens", Vector3(.23, .145, .022), Vector3(0., 0., .025), dock_light)

func start_ascent() -> void:
	if travel != Travel.DOCKED: return
	travel = Travel.ASCENDING
	travel_age = 0.
	_start_shudder(.16,.42)

func shake_on_landing() -> void:
	_start_shudder(.34,.67)

func shake_on_impact(strength: float) -> void:
	var amplitude := .17*clampf(strength,0.,1.)
	if _shudder_duration>0. and amplitude<_shudder_amplitude*pow(1.-_shudder_elapsed/_shudder_duration,2.): return
	_start_shudder(amplitude,.29)

func _start_shudder(amplitude: float, duration: float) -> void:
	_shudder_amplitude = amplitude
	_shudder_duration = duration
	_shudder_elapsed = 0.

func _advance_shudder(delta: float) -> void:
	if _shudder_duration <= 0.: return
	_shudder_elapsed += delta
	var progress := minf(_shudder_elapsed/_shudder_duration,1.)
	deck_vertical_offset = shudder_offset(progress, _shudder_amplitude)
	if progress >= 1.: _shudder_duration = 0.

static func shudder_offset(progress: float, amplitude: float) -> float:
	var decay := 1.0 - progress
	return -amplitude * sin(progress * TAU * SHUDDER_CYCLES) * decay * decay

func advance(delta: float) -> void:
	if travel in [Travel.DOCKED,Travel.UPPER]: return
	if travel in [Travel.ARRIVING, Travel.OPEN_AIR] and Engine.time_scale > 0.0:
		# The city is a presentation shot. Combat speed must not shorten the view.
		delta /= Engine.time_scale
	travel_age += delta
	if travel == Travel.OPEN_AIR:
		if is_visible_in_tree():
			city_audio.outside(travel_age, EXTERIOR_CRUISE - travel_age)
		_advance_city()
		_update_final_exhaustion_fx()
	else:
		# The motor keeps its combat cruise through defeat and the entire visible shaft.
		speed = move_toward(speed, CRUISE_SPEED, delta * 3.8)
		if travel == Travel.ARRIVING and is_visible_in_tree():
			city_audio.approach(ARRIVAL_TIME - travel_age)
		if travel == Travel.ARRIVING and travel_age >= SHAFT_RUNOUT_SECONDS:
			pillar.place(clampf((travel_age - ARRIVAL_TIME) / PILLAR.COVER_SECONDS, -1.0, 0.0))
			if travel_age >= ARRIVAL_TIME and pillar.covered_on_screen():
				for shoe in _wall_shoes:
					shoe.hide()
				speed = EXTERIOR_SPEED
				travel = Travel.OPEN_AIR
				travel_age = 0.0
	distance += speed*delta
	if exterior.active:
		exterior.advance(distance, GUIDE_GRADE, travel_age, exterior_span_distance(travel_age), speed * CITY_AUDIO.BRACE_LEAD)
	else:
		_advance_shudder(delta)
		_present_travel()
	update_travel_audio()

# Integral of a smooth speed change. The exterior run uses the same entrance
# and handoff speeds as the shaft and dock while clearing both station mouths.
static func _integrated_ramp(seconds: float, duration: float) -> float:
	var t := clampf(seconds / duration, 0.0, 1.0)
	return duration * (t*t*t - 0.5*t*t*t*t) + maxf(0.0, seconds - duration)

static func exterior_span_distance(seconds: float) -> float:
	const SPAN_SPEED := 10.0
	const SLOWDOWN := 6.2
	var run := CRUISE_SPEED * seconds
	run += (SPAN_SPEED - CRUISE_SPEED) * _integrated_ramp(seconds, 5.0)
	run -= (SPAN_SPEED - EXTERIOR_SPEED) * _integrated_ramp(seconds - EXTERIOR_CRUISE + SLOWDOWN, SLOWDOWN)
	return run

func _advance_city() -> void:
	if travel_age < PILLAR.CLEAR_SECONDS:
		pillar.place(travel_age / PILLAR.CLEAR_SECONDS)
	elif travel_age < PILLAR.CLEAR_SECONDS + EXTERIOR_DURATION:
		if pillar.visible:
			pillar.reset()
	elif travel_age < EXTERIOR_CRUISE:
		pillar.place((travel_age - EXTERIOR_CRUISE) / PILLAR.COVER_SECONDS)
	else:
		pillar.place(0.0, 1.0)
		if not pillar.covered_on_screen():
			travel_age = EXTERIOR_CRUISE
			return
		var brake := clampf((travel_age - EXTERIOR_CRUISE) / EXTERIOR_BRAKE, 0.0, 1.0)
		speed = EXTERIOR_SPEED * (1.0 - smoothstep(0.0, 1.0, brake))
		if brake >= 1.0:
			travel = Travel.UPPER
			exterior.restore_image_filters()

func city_exit_covered() -> bool:
	return travel_age >= EXTERIOR_CRUISE and pillar.covered_on_screen()

func finish_city_shot() -> void:
	_clear_final_exhaustion_fx()
	exterior.restore_image_filters()
	travel = Travel.UPPER
	speed = 0.0
	travel_audio.stop()
	# The close support still rings out as the city goes quiet.
	city_audio.fade_traffic()

func update_travel_audio(from_position := 0.0, gain_db := 0.0) -> void:
	if not is_instance_valid(travel_audio):
		return
	if speed <= 0.01 or not is_visible_in_tree():
		stop_travel_audio()
		return
	var speed_ratio := clampf(speed / CRUISE_SPEED, 0.02, 1.0)
	var gameplay_pitch := 1.0
	if travel == Travel.ASCENDING and is_instance_valid(_sfx_manager):
		gameplay_pitch = float(_sfx_manager.current_gameplay_audio_pitch)
	travel_audio.volume_db = TRAVEL_DB + gain_db + linear_to_db(speed_ratio)
	travel_audio.pitch_scale = clampf(gameplay_pitch * lerpf(0.86, 1.0, speed_ratio), 0.05, 3.0)
	if not travel_audio.playing:
		travel_audio.play(from_position)

func _stop_audio_when_hidden() -> void:
	if not is_visible_in_tree():
		stop_travel_audio()

func stop_travel_audio() -> void:
	_clear_final_exhaustion_fx()
	city_audio.stop()
	if is_instance_valid(travel_audio) and travel_audio.playing:
		travel_audio.stop()


func _update_final_exhaustion_fx() -> void:
	# Final 3.0s of city lift ascent: subtle tinnitus ring + red-noise edge vignette bridging into 1-7.
	var remaining := EXTERIOR_CRUISE - travel_age
	if remaining > 3.0 or not is_visible_in_tree():
		return
	_exhaust_weight = clampf((3.0 - maxf(remaining, 0.0)) / 3.0, 0.0, 1.0)
	_ensure_exhaustion_fx()
	if is_instance_valid(_tinnitus_audio):
		_tinnitus_audio.volume_db = lerpf(-38.0, -21.0, _exhaust_weight)
		if not _tinnitus_audio.playing:
			_tinnitus_audio.play()
	if _tinnitus_mat != null:
		_tinnitus_mat.set_shader_parameter(&"intensity", _exhaust_weight * 0.42)
	if is_instance_valid(_tinnitus_layer):
		_tinnitus_layer.visible = true


func _ensure_exhaustion_fx() -> void:
	if not is_instance_valid(_tinnitus_audio):
		_tinnitus_audio = AudioStreamPlayer.new()
		_tinnitus_audio.name = "CityLiftTinnitus"
		_tinnitus_audio.bus = &"SFX"
		_tinnitus_audio.stream = _create_tinnitus_stream()
		_tinnitus_audio.volume_db = -38.0
		add_child(_tinnitus_audio)
	if not is_instance_valid(_tinnitus_layer):
		_tinnitus_layer = CanvasLayer.new()
		_tinnitus_layer.name = "CityLiftExhaustVignette"
		_tinnitus_layer.layer = 86
		_tinnitus_layer.set_meta(&"world_post_effect", true)
		add_child(_tinnitus_layer)
		_tinnitus_rect = ColorRect.new()
		_tinnitus_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tinnitus_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var sh := Shader.new()
		sh.code = """shader_type canvas_item;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
void fragment() {
	vec2 centered = (UV - 0.5) * vec2(1.45, 1.0);
	float edge = smoothstep(0.42, 0.96, length(centered));
	float grain = hash21(floor(UV * vec2(320.0, 180.0)) + floor(TIME * 24.0));
	float pulse = 0.86 + 0.14 * sin(TIME * 4.5);
	float alpha = edge * intensity * pulse * (0.72 + 0.28 * grain);
	COLOR = vec4(0.58, 0.06, 0.08, clamp(alpha, 0.0, 0.55));
}
"""
		_tinnitus_mat = ShaderMaterial.new()
		_tinnitus_mat.shader = sh
		_tinnitus_mat.set_shader_parameter(&"intensity", 0.0)
		_tinnitus_rect.material = _tinnitus_mat
		_tinnitus_layer.add_child(_tinnitus_rect)


func _create_tinnitus_stream() -> AudioStreamWAV:
	var rate := 22050
	var samples := rate # 1.0s seamless loop
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var t := float(i) / float(rate)
		var s := sin(TAU * 4120.0 * t) * 0.65 + sin(TAU * 4126.0 * t) * 0.35
		var v := clampi(roundi(s * 5400.0), -32767, 32767)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = samples
	wav.data = data
	return wav


func _clear_final_exhaustion_fx() -> void:
	_exhaust_weight = 0.0
	if is_instance_valid(_tinnitus_audio):
		_tinnitus_audio.stop()
	if _tinnitus_mat != null:
		_tinnitus_mat.set_shader_parameter(&"intensity", 0.0)
	if is_instance_valid(_tinnitus_layer):
		_tinnitus_layer.visible = false

func _present_travel() -> void:
	# The level deck frame carries actors and effects together. Apply the
	# elevator's vertical shudder to the shaft in reverse.
	var shaft_heave := -deck_vertical_offset
	lower_landing.position = Vector3(0,-distance*GUIDE_GRADE+shaft_heave,distance)
	lower_landing.visible = distance<17.
	var span := BAY_COUNT*BAY_LENGTH
	for index in shaft_bays.size():
		var z := SHAFT_NORTH+fposmod((index+.5)*BAY_LENGTH+distance,span)
		shaft_bays[index].position = Vector3(0,-_shaft_grade_at(z)+shaft_heave,z)
	if is_instance_valid(work_beam): _sync_shaft_beams()

func _sync_shaft_beams() -> void:
	# The narrow beams follow the installed lights on the bay passing above the
	# deck. Fade at the handoff and reuse one shadow map through the entire ride.
	var far_z := WORK_BEAM_NEAR_Z-2.0*BAY_LENGTH
	for index in range(0,shaft_bays.size(),2):
		var offset := shaft_bays[index].position
		if offset.z < far_z or offset.z >= WORK_BEAM_NEAR_Z: continue
		var exposure := smoothstep(far_z,far_z+2.65,offset.z)*(1.0-smoothstep(WORK_BEAM_NEAR_Z-2.15,WORK_BEAM_NEAR_Z,offset.z))
		work_beam.position = work_origin+offset
		work_beam.light_energy = WORK_BEAM_ENERGY*exposure
		service_beam.position = service_origin+offset
		service_beam.light_energy = SERVICE_BEAM_ENERGY*exposure
		return

func _shaft_grade_at(z: float) -> float:
	return (z-PLAN.ARENA_DECK.get_center().y)*GUIDE_GRADE

func guide_axis_height(z: float) -> float:
	return FRONT_RAIL_LEVEL+(PLAN.ARENA_DECK.position.y-z)*GUIDE_GRADE

func snap_to_dock() -> void:
	pillar.reset()
	if is_instance_valid(exterior): exterior.restore()
	for shoe in _wall_shoes:
		shoe.show()
	stop_travel_audio()
	distance = 0.
	speed = 0.
	travel_age = 0.
	travel = Travel.DOCKED
	_shudder_duration = 0.
	deck_vertical_offset = 0.
	_present_travel()

func finish_ascent() -> void:
	travel_age = 0.
	travel = Travel.ARRIVING
