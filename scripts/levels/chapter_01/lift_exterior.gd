extends Node3D
## The last shot carries the live deck, its passengers and the gameplay camera together.
## The city and guideway are anchored in world space when the car clears the shaft.
const CITY := preload("res://art/h06_lift_exterior/skyline.tscn")
const DISTRICT := preload("res://scripts/levels/chapter_01/lift_city_district.gd")
const ARCOLOGIES := preload("res://scripts/levels/chapter_01/lift_arcology_scenery.gd")
const LANDMARKS := preload("res://scripts/levels/chapter_01/lift_landmark_district.gd")
const QUAY_FRONTAGE := preload("res://scripts/levels/chapter_01/lift_quay_frontage.gd")
const HARBOUR_SIGNS := preload("res://scripts/levels/chapter_01/lift_harbour_signs.gd")
const TRACK := preload("res://art/h06_lift_exterior/guideway.tscn")
const STEELWORK := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const FINISH := preload("res://scripts/levels/chapter_01/air_chase/chase_finishes.gd")
const CAMERA_GLOW := preload("res://scripts/dream/explosion_camera_glow.gd")
const CAMERA_FINISH := preload("res://scripts/dream/world_camera_finish.gd")
const ATMO := preload("res://scripts/dream/scene_atmosphere_fx.gd")
const OPTICS := preload("res://scripts/dream/office_light_optics.gd")
const NIGHT := preload("res://art/h06_lift_exterior/night.tres")
const CITY_FOCUS := preload("res://art/h06_lift_exterior/city_focus.tres")
const MONITOR_FEED := preload("res://art/h06_lift_exterior/city_monitor_feed.gdshader")
const DIFFUSER_COLOR := preload("res://art/h06_lift_exterior/guide_lens_color.tres")
const DIFFUSER_NORMAL := preload("res://art/h06_lift_exterior/guide_lens_normal.tres")
# The deck and railheads share this datum with the city.
const DECK_CITY_POSITION := Vector3(-54.5, -36.2, -103.0)
const CAMERA_CITY_POSITION := DECK_CITY_POSITION + Vector3(52.0, 37.0, 232.0)
const CITY_FAR := 2460.0
const CITY_MSAA := Viewport.MSAA_4X
const LENS := 44.0
const PITCH := -3.0
const YAW := -17.2
const GUIDE_SECTION_LENGTH := 102.0
const GUIDE_SECTION_CENTRE := -9.0
const GUIDE_UPHILL_END := -1080.0
const GUIDE_WALL_OFFSET := 17.65
const GUIDE_WALL_WIDTH := 4.4
const GUIDE_HOUSE_WIDTH := 2.0 * GUIDE_WALL_OFFSET + GUIDE_WALL_WIDTH
const WHEEL_RADIUS := 0.47
const BRACE_STATIONS: Array[float] = [2.85, 7.65, 11.05, 16.72]

signal brace_approaching(index: int)

var city: Node3D
var guideway: Node3D
var _traffic: Node3D
var _deck: MeshInstance3D
var _deck_exposure_before: Variant
var _rider_lighting: Dictionary[Sprite3D, Variant] = {}
var _stain_lighting: Dictionary[ShaderMaterial, Variant] = {}
var axles: Array[Node3D] = []
var wall_shoes: Array[Node3D] = []
var _searchlights: Array[Dictionary] = []
var _facade_sweep: SpotLight3D
var _rail_arc_light: OmniLight3D
var _rail_arc_flare: MeshInstance3D
var _chase_mat: ShaderMaterial
var active := false
var _map: Node3D
var _camera: Camera3D
var _origin: Vector3
var _distance_at_cut := 0.0
var _next_brace := 0
var _camera_before: Transform3D
var _previous_environment: Environment
var _previous_attributes: CameraAttributes
var _previous_far := 0.0
var _previous_fov := 0.0
var _previous_msaa: Variant
var _hidden_nodes: Array[Node] = []
var _indoor_dust: Node
var _indoor_optics: Node3D
var _optics_was_processing := false
var _lens_material: ShaderMaterial
var _lens_base_enabled: Variant
var _lens_vignette_before: Variant
var _monitor_material := ShaderMaterial.new()
var _finish_surface: ColorRect
var _previous_surface_material: Material
var _standalone_monitor_layer: CanvasLayer

func prepare(lift: Node3D, deck: Rect2, camera: Camera3D) -> Array[Callable]:
	name = "ExteriorRide"
	_monitor_material.shader = MONITOR_FEED
	set_meta(OPTICS.INDEPENDENT_SCENE_LIGHTS, true)
	hide()
	var deck_center := deck.get_center()
	transform.basis = Basis(Vector3.UP, deg_to_rad(-22.0))
	position = Vector3(deck_center.x, 0, deck_center.y) - basis * DECK_CITY_POSITION
	city = CITY.instantiate()
	# The skyline and its guideway are outside the playable deck. Deck blood
	# remains attached to the real platform when the exterior shot begins.
	city.set_meta(&"surface_blood_excluded", true)
	_traffic = city.get_node("AirTraffic")
	var routes: Array = _traffic.routes.duplicate()
	routes[2] = ARCOLOGIES.SPINE_BYPASS
	_traffic.routes = routes
	for path: NodePath in [^"CityDepth/Megastructure", ^"Arcologies/OuterReservoir",
			^"StreetMist/NightTransit/ArcologyLowerStation", ^"StreetMist/NightTransit/ArcologyUpperStation"]:
		city.get_node(path).hide()
	_deck = lift.get_node("OnePieceBattleDeck")
	add_child(city)
	# Place the actual railheads in the carriage coordinate system. The city
	# anchors the fixed guideway. Only the car and its wheelsets move with us.
	guideway = TRACK.instantiate()
	city.add_child(guideway)
	var slope := Basis(Vector3.RIGHT, atan(lift.GUIDE_GRADE))
	var guide_axis := Vector3(deck_center.x - lift.RAIL_HALF_GAUGE, lift.guide_axis_height(deck_center.y), deck_center.y)
	guideway.transform = transform.affine_inverse() * Transform3D(slope, guide_axis + slope.y * lift.RAIL_HEAD_TOP)
	_build_trackside_braces(lift.GUIDE_GRADE)
	_build_running_gear(lift, deck)
	var rim := DirectionalLight3D.new()
	rim.name = "CityRim"
	# High side-back moonlight rim sculpting roof edges, gantries, pipes, and tower flanks with real shadows.
	rim.rotation_degrees = Vector3(-34.0, 134.0, 0.0)
	rim.light_color = Color("92c8ef")
	rim.light_energy = 0.42
	rim.light_volumetric_fog_energy = 0.14
	rim.shadow_enabled = true
	rim.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	rim.directional_shadow_max_distance = 620.0
	rim.directional_shadow_blend_splits = true
	rim.shadow_bias = 0.22
	rim.shadow_normal_bias = 1.8
	add_child(rim)
	# Steep overhead cool sky kiss so roof lips, pipes & guideway rails catch crisp top sheen
	# while camera-facing foreground vertical walls remain deep nocturnal silhouette.
	var sky_fill := DirectionalLight3D.new()
	sky_fill.name = "CitySkyFill"
	sky_fill.rotation_degrees = Vector3(-76.0, -24.0, 0.0)
	sky_fill.light_color = Color("74a6cc")
	sky_fill.light_energy = 0.07
	sky_fill.light_volumetric_fog_energy = 0.0
	sky_fill.shadow_enabled = false
	add_child(sky_fill)
	_build_searchlights()
	var steps := DISTRICT.preparation(city)
	steps.append_array(LANDMARKS.preparation(city))
	steps.append(QUAY_FRONTAGE.build.bind(city))
	steps.append(HARBOUR_SIGNS.build.bind(city))
	steps.append(_recess_guideway.bind(float(lift.RAIL_HALF_GAUGE)*2.0,float(lift.RAIL_HEAD_WIDTH)))
	steps.append(_finish_preparation.bind(camera))
	return steps

func _finish_preparation(camera: Camera3D) -> void:
	var work_lamps := city.get_node(^"StreetMist/CityWorkLamps")
	for housing: Node3D in work_lamps.get_children():
		OPTICS.mark_fixture(housing, housing.get_node(^"Downlight"), [housing.get_node(^"Diffuser")], -INF, Vector3.BACK)
	if OPTICS.install(self, true, false, camera) != null:
		for housing: Node3D in work_lamps.get_children():
			housing.get_node(^"Halo").hide()
	if DisplayServer.get_name() != "headless":
		_prepare_first_frame()

static var _beam_cone_shader: Shader

static func _get_beam_cone_shader() -> Shader:
	if _beam_cone_shader == null:
		_beam_cone_shader = Shader.new()
		_beam_cone_shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform vec3 beam_color : source_color = vec3(0.55, 0.82, 0.94);
uniform float beam_opacity : hint_range(0.0, 1.0) = 0.14;
uniform float beam_length = 480.0;
uniform float phase = 0.0;

varying float beam_t;

void vertex() {
	beam_t = clamp((VERTEX.y + beam_length * 0.5) / max(beam_length, 0.001), 0.0, 1.0);
}

void fragment() {
	float fresnel = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 3.25);
	float near_fade = smoothstep(0.0, 0.08, beam_t);
	float far_fade = pow(1.0 - beam_t, 1.75);
	float mist = 0.86 + 0.14 * sin(beam_t * 11.0 - TIME * 0.55 + phase);
	ALBEDO = beam_color;
	ALPHA = clamp(fresnel * near_fade * far_fade * mist * beam_opacity, 0.0, 1.0);
}
"""
	return _beam_cone_shader

static func _attach_beam_cone(parent: Node3D, tint: Color, length_m: float, r_near: float, r_far: float,
		opacity: float, phase: float) -> void:
	var cyl := CylinderMesh.new()
	cyl.bottom_radius = r_near
	cyl.top_radius = r_far
	cyl.height = length_m
	cyl.radial_segments = 24
	cyl.rings = 8
	cyl.cap_top = false
	cyl.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.shader = _get_beam_cone_shader()
	mat.set_shader_parameter(&"beam_color", tint)
	mat.set_shader_parameter(&"beam_opacity", opacity)
	mat.set_shader_parameter(&"beam_length", length_m)
	mat.set_shader_parameter(&"phase", phase)
	var cone := MeshInstance3D.new()
	cone.name = &"VolumetricBeamCone"
	cone.mesh = cyl
	cone.material_override = mat
	cone.position = Vector3(0.0, 0.0, -length_m * 0.5)
	cone.rotation.x = -PI * 0.5
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(cone)

func _build_searchlights() -> void:
	_searchlights.clear()
	# Cohesive steel-cyan & warm pale-gold Blade Runner searchlights sweeping the left/center vault
	# (zero neon purple/green clash; right-side Title area stays clean, dark & ultra-legible!)
	var specs := [
		["WestHarbourSearchlight", Vector3(72.0, 38.0, -145.0), Color("b8dcf6"), 24.0, 680.0, 5.2, -18.0, 34.0, 0.19, 0.4, 16.0, 560.0, 0.088],
		["CenterGoldSearchlight", Vector3(172.0, 52.0, -310.0), Color("f6d6a4"), 22.0, 640.0, 4.6, 34.0, 40.0, -0.14, 1.9, 14.0, 540.0, 0.074],
		["ArcologySearchlight", Vector3(-92.0, 26.0, -340.0), Color("74d4f4"), 26.0, 740.0, 5.2, -26.0, 36.0, 0.14, 3.1, 16.0, 640.0, 0.105],
		["HarbourCanyonSpear", Vector3(20.0, -10.0, -265.0), Color("a2e6f4"), 22.0, 620.0, 4.4, 6.0, 46.0, 0.12, 4.7, 14.0, 540.0, 0.082],
	]
	for spec: Array in specs:
		var spot := SpotLight3D.new()
		spot.name = spec[0]
		spot.position = spec[1]
		spot.light_color = spec[2]
		spot.light_energy = spec[3]
		spot.light_volumetric_fog_energy = 4.4
		spot.spot_range = spec[4]
		spot.spot_angle = spec[5]
		spot.spot_attenuation = 0.55
		spot.shadow_enabled = false
		city.add_child(spot)
		var beam_len := float(spec[11])
		var far_r := beam_len * tan(deg_to_rad(float(spec[5]) * 0.62))
		_attach_beam_cone(spot, spec[2], beam_len, 0.75, far_r, float(spec[12]), float(spec[9]))
		_searchlights.append({
			"node": spot,
			"base_yaw": deg_to_rad(float(spec[6])),
			"base_pitch": deg_to_rad(float(spec[7])),
			"speed": float(spec[8]),
			"phase": float(spec[9]),
			"amp": deg_to_rad(float(spec[10])),
		})
	# Low-angle shadow-casting chiaroscuro facade-sweep spotlight positioned clear of the left guideway
	# so it rakes cleanly across the midground canyon walls without splashing the dark left guideway silhouette!
	_facade_sweep = SpotLight3D.new()
	_facade_sweep.name = &"CanyonChiaroscuroSweep"
	_facade_sweep.position = Vector3(16.0, 2.0, -32.0)
	_facade_sweep.light_color = Color("ffd49c")
	_facade_sweep.light_energy = 8.5
	_facade_sweep.spot_range = 135.0
	_facade_sweep.spot_angle = 14.0
	_facade_sweep.spot_attenuation = 0.88
	_facade_sweep.light_volumetric_fog_energy = 1.25
	_facade_sweep.shadow_enabled = true
	city.add_child(_facade_sweep)
	_update_searchlights(0.0)

func _update_searchlights(ride_seconds: float) -> void:
	for entry: Dictionary in _searchlights:
		var spot := entry.node as SpotLight3D
		if not is_instance_valid(spot):
			continue
		var yaw: float = float(entry.base_yaw) + sin(ride_seconds * float(entry.speed) + float(entry.phase)) * float(entry.amp)
		var pitch: float = float(entry.base_pitch) + cos(ride_seconds * float(entry.speed) * 0.72 + float(entry.phase)) * deg_to_rad(6.5)
		spot.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	if is_instance_valid(_facade_sweep):
		var target := Vector3(26.0 + sin(ride_seconds * 0.24) * 34.0, -8.0 + cos(ride_seconds * 0.19) * 12.0, -114.0)
		_facade_sweep.basis = Basis.looking_at((target - _facade_sweep.position).normalized())

func _build_trackside_braces(grade: float) -> void:
	# These steel outriggers are fixed to the incline. Passing close to the lens
	# gives them fast parallax while the deck and distant skyline move slowly.
	var rack := Node3D.new()
	rack.name = "TracksideBraces"
	city.add_child(rack)
	var uphill := basis.inverse() * Vector3(0.0, grade, -1.0)
	var steel := _brushed_steel(Color("1c2630"), 0.38, 0.30)
	steel.metallic = 0.72
	steel.metallic_specular = 0.86
	steel.uv1_world_triplanar = true
	var marker_amber := _diffuser(Color("f0a856"), 1.45)
	var marker_cyan := _diffuser(Color("78d0da"), 1.35)
	_add_outrigger(rack, steel, marker_amber, uphill, BRACE_STATIONS[0], "WestCantilever", -1.05, 0.029, 0.013, -9.0, true)
	_add_outrigger(rack, steel, marker_cyan, uphill, BRACE_STATIONS[1], "SpliceBeam", -1.05, 1.05, 0.010, 6.0)
	_add_outrigger(rack, steel, marker_amber, uphill, BRACE_STATIONS[2], "EastCantilever", 1.05, -0.018, 0.016, 12.0, true)
	_add_outrigger(rack, steel, marker_cyan, uphill, BRACE_STATIONS[3], "RakedGirder", -1.05, 1.05, 0.015, -7.0)

func _add_outrigger(rack: Node3D, steel: Material, marker: Material, uphill: Vector3, station: float, label: String,
		start_x: float, end_x: float, web_height: float, rake: float, with_knee := false) -> void:
	var section := STEELWORK.MeshBuilder.new()
	var middle := Vector3((start_x + end_x) * 0.5, 0.0, 0.0)
	var span := absf(end_x - start_x)
	section.box(steel, middle, Vector3(span, web_height, 0.009))
	for side: float in [-1.0, 1.0]:
		section.box(steel, middle + Vector3.UP * side * (web_height * 0.5 + 0.0015),
				Vector3(span, 0.0035, 0.022))
	# Structural vertical stiffener ribs & bolted flange rivet studs along the web
	for k in 7:
		var rx := lerpf(start_x, end_x, (float(k) + 0.5) / 7.0)
		section.box(steel, Vector3(rx, 0.0, 0.0), Vector3(0.004, web_height + 0.003, 0.020))
		for rv: float in [-1.0, 1.0]:
			section.box(steel, Vector3(rx + 0.006, rv * web_height * 0.34, 0.011), Vector3(0.0022, 0.0022, 0.0035))
	if with_knee:
		var tip := Vector3.RIGHT * end_x
		var knee := tip + Vector3(signf(start_x) * 0.055, -0.034, 0.0)
		section.bar(steel, tip, knee, 0.008)
		section.bar(steel, knee, Vector3(start_x, knee.y, 0.0), 0.009)
		section.box(steel, tip + Vector3(signf(start_x) * 0.024, -0.012, 0.0), Vector3(0.036, 0.022, 0.014))
		# Alternating industrial hazard-stripe tip markers catching passing camera rim light
		for hs in 3:
			section.box(marker, tip + Vector3(signf(start_x) * float(hs) * 0.011, 0.0, 0.012), Vector3(0.006, 0.0065, 0.005))
	else:
		section.box(steel, Vector3(0.024, 0.0, 0.0), Vector3(0.044, web_height + 0.016, 0.028))
		for hs in 3:
			section.box(marker, Vector3(0.012 + float(hs) * 0.012, 0.0, 0.015), Vector3(0.0065, 0.005, 0.004))
	var beam := MeshInstance3D.new()
	beam.name = label
	beam.mesh = section.bake()
	beam.position = CAMERA_CITY_POSITION + uphill*station + _view_basis()*Vector3.FORWARD*.12
	beam.rotation.z = deg_to_rad(rake)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rack.add_child(beam)

func _recess_guideway(gauge: float, rail_width: float) -> void:
	var concrete := FINISH._concrete(FINISH.CONCRETE,FINISH.CONCRETE_NORMAL,FINISH.CONCRETE_ROUGH,
		Color("5e656a"),.21,.54)
	var steel := _brushed_steel(Color("374048"),.22,.84)
	steel.uv1_world_triplanar = true
	var lens := _diffuser(Color("d3b98c"),1.03)
	lens.uv1_world_triplanar = true
	var frame := STEELWORK.MeshBuilder.new()
	var middle := gauge*.5
	# The channels remain inside the service slot. The shaft foundation
	# and its side walls carry the guides along the face of the building.
	frame.box(concrete,Vector3(middle,-.71,GUIDE_SECTION_CENTRE),
		Vector3(gauge+21.6,1.06,GUIDE_SECTION_LENGTH))
	for x: float in [0.0,gauge]:
		frame.box(steel,Vector3(x,-.181,GUIDE_SECTION_CENTRE),Vector3(.72,.14,GUIDE_SECTION_LENGTH))
	for side: float in [-1.0,1.0]:
		var x := middle+side*GUIDE_WALL_OFFSET
		frame.box(concrete,Vector3(x,3.29,GUIDE_SECTION_CENTRE),Vector3(GUIDE_WALL_WIDTH,8.94,GUIDE_SECTION_LENGTH))
		frame.box(steel,Vector3(x,7.85,GUIDE_SECTION_CENTRE),Vector3(GUIDE_WALL_WIDTH+.06,.20,GUIDE_SECTION_LENGTH))
		var inside := x-side*(GUIDE_WALL_WIDTH*.5+.10)
		for z in range(-55,42,12):
			frame.box(steel,Vector3(inside,5.16,z),Vector3(.24,3.26,1.26))
			frame.box(lens,Vector3(inside-side*.15,5.45,z),Vector3(.09,.23,.53))
	_cover_lower_shaft(frame,middle,concrete,steel,lens)
	guideway.get_node(^"WestBank").hide()
	for z: float in [-1.0,-13.0,-25.0]:
		var at := Vector3(middle+15.18,7.66,z)
		frame.box(steel,at+Vector3(.29,0,0),Vector3(.66,.57,.97))
		frame.box(lens,at+Vector3(-.05,0,0),Vector3(.10,.20,.71))
		_guide_light(at+Vector3.LEFT*.13,Vector3(-9.0,-.8,-1.7),Color("ddc49e"),3.3,21.0,48.0)
	var cladding := MeshInstance3D.new()
	cladding.name = &"GuideHousing"
	cladding.mesh = frame.bake()
	cladding.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	guideway.add_child(cladding)
	_extend_guideway(gauge,rail_width,concrete,steel)
	_build_guideway_gantries(gauge, steel, concrete)

static func _brushed_steel(tint: Color, relief: float, roughness: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = STEELWORK.materials().steel_mid.duplicate()
	material.albedo_color = tint
	material.normal_scale = relief
	material.roughness = minf(roughness, 0.66)
	# Damp outdoor industrial steel catches cool night-sky specular glints along edges and trusses.
	material.roughness_texture = null
	material.metallic = .24
	material.metallic_specular = .36
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_scale = Vector3.ONE*.03125
	return material

static func _diffuser(tint: Color, strength: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint.darkened(.38)
	material.albedo_texture = DIFFUSER_COLOR
	material.normal_enabled = true
	material.normal_texture = DIFFUSER_NORMAL
	material.normal_scale = .26
	material.roughness = .88
	material.metallic_specular = .03
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = strength
	material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	material.emission_texture = DIFFUSER_COLOR
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE*.25
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	return material

func _cover_lower_shaft(frame: RefCounted, middle: float, concrete: Material,
		steel: Material, lens: Material) -> void:
	# The downhill shaft remains covered. Uphill, the track opens out onto
	# the exposed guideway so the car and the ascent read in one line.
	var back := GUIDE_SECTION_CENTRE+GUIDE_SECTION_LENGTH*.5
	var face := 14.8
	var length_m := back-face
	var centre := (back+face)*.5
	for side: float in [-1.0,1.0]:
		var x := middle+side*GUIDE_WALL_OFFSET
		frame.box(concrete,Vector3(x,11.96,centre),Vector3(GUIDE_WALL_WIDTH-.02,8.50,length_m))
		frame.box(steel,Vector3(x-side*(GUIDE_WALL_WIDTH*.5+.02),11.40,face),Vector3(.30,6.42,.62))
	frame.box(concrete,Vector3(middle,17.48,centre),Vector3(GUIDE_HOUSE_WIDTH,3.24,length_m))
	frame.box(steel,Vector3(middle,17.12,face),Vector3(GUIDE_HOUSE_WIDTH+.11,1.62,.64))
	frame.box(concrete,Vector3(middle,-21.5,back),Vector3(GUIDE_HOUSE_WIDTH-.05,77.9,.82))
	for floor_line: int in [-27,-20,-13,-6,1,8]:
		frame.box(steel,Vector3(middle,floor_line,back+.53),Vector3(GUIDE_HOUSE_WIDTH-1.6,.48,.58))
		for bay_x: float in [-12.8,-9.6,3.9,7.1,10.3]:
			frame.box(lens,Vector3(middle+bay_x,floor_line+1.35,back+.47),Vector3(2.21,.42,.22))
	for offset: float in [-16.4,0.0,16.4]:
		frame.box(lens,Vector3(middle+offset,16.94,face-.34),Vector3(.92,.16,.12))
	for band in range(1,ceili(length_m/5.6)):
		var z := face+float(band)*5.6
		frame.box(steel,Vector3(middle,19.11,z),Vector3(GUIDE_HOUSE_WIDTH-1.0,.14,.22))
	var vent_at := Vector3(middle-7.8,19.83,face+minf(12.2,length_m*.52))
	frame.box(steel,vent_at,Vector3(6.8,1.46,3.3))
	frame.box(concrete,vent_at+Vector3.UP*.77,Vector3(7.0,.19,3.54))
	for slat in range(4):
		var hood := vent_at+Vector3(0.0,-.48+float(slat)*.31,-1.68)
		frame.box(steel,hood,Vector3(6.29,.12,.32))
	var pole := Vector3(middle+17.8,21.25,face+4.65)
	frame.box(steel,pole-Vector3.UP*.57,Vector3(.52,3.2,.58))
	frame.box(steel,pole+Vector3(-.62,1.02,0),Vector3(1.45,.29,.62))
	var fixture := pole+Vector3(-1.25,.92,0)
	frame.box(lens,fixture,Vector3(.31,.15,.47))
	_guide_light(fixture+Vector3(-.22,-.11,0),Vector3(-11.4,-3.8,3.4),Color("b5d1dd"),7.2,27.0,54.0)
	_guide_light(Vector3(middle,16.64,face-.49),Vector3(0,-6.1,-9.7),Color("e7c7a4"),4.2,26.0,40.0)

func _extend_guideway(gauge: float, rail_width: float, concrete: Material, steel: Material) -> void:
	var frame := STEELWORK.MeshBuilder.new()
	var running := guideway.get_node(^"WestTrack/RunningSurface") as MeshInstance3D
	var rail := running.material_override
	var rail_depth := (running.mesh.get_aabb().size*running.scale).y
	var start := GUIDE_SECTION_CENTRE-GUIDE_SECTION_LENGTH*.5
	var length_m := start-GUIDE_UPHILL_END
	var centre := (start+GUIDE_UPHILL_END)*.5
	var middle := gauge*.5
	# Use the real rail crown as the datum. Both rails and the bed meet the
	# shaft meshes at the same height and guideway station.
	for x: float in [0.,gauge]:
		frame.box(rail,Vector3(x,-rail_depth*.5,centre),Vector3(rail_width,rail_depth,length_m))
		frame.box(steel,Vector3(x,-.181,centre),Vector3(.72,.14,length_m))
	frame.box(concrete,Vector3(middle,-.71,centre),Vector3(gauge+21.6,1.06,length_m))
	frame.box(concrete,Vector3(middle,-1.69,centre),Vector3(GUIDE_HOUSE_WIDTH,.97,length_m))
	var signal_lens := _diffuser(Color("769c9b"),1.03)
	signal_lens.uv1_world_triplanar = true
	for side: float in [-1.,1.]:
		var girder_x := middle+side*9.1
		var verge_x := middle+side*GUIDE_WALL_OFFSET
		frame.box(steel,Vector3(girder_x,-4.11,centre),Vector3(2.9,4.05,length_m))
		frame.box(steel,Vector3(girder_x,-6.35,centre),Vector3(4.2,.55,length_m))
		frame.box(concrete,Vector3(verge_x,-.53,centre),Vector3(GUIDE_WALL_WIDTH,1.36,length_m))
		frame.box(concrete,Vector3(verge_x,3.55,start-5.),Vector3(GUIDE_WALL_WIDTH,6.8,10.))
		frame.box(concrete,Vector3(verge_x,1.86,start-16.),Vector3(3.4,3.42,12.))
		frame.box(steel,Vector3(verge_x,1.34,centre),Vector3(.28,.19,length_m))
		for index in ceili((length_m-7.)/14.5):
			var z := start-6.-index*14.5
			frame.box(steel,Vector3(verge_x,.74,z),Vector3(.35,1.30,.42))
			if index%2==0:
				frame.box(steel,Vector3(verge_x,1.57,z),Vector3(.92,.37,1.84))
				frame.box(signal_lens,Vector3(verge_x-side*.49,1.58,z),Vector3(.13,.29,1.42))
	var incline := MeshInstance3D.new()
	incline.name = &"InclineContinuation"
	incline.mesh = frame.bake()
	incline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	guideway.add_child(incline)
	for z: float in [start-25.,start-83.]:
		_guide_light(Vector3(middle-14.85,1.76,z),Vector3(12.,-2.4,-6.5),Color("a6ccd0"),7.5,38.0,48.0,true)
	_bear_incline(gauge,concrete,steel)

func _build_guideway_gantries(gauge: float, steel: Material, concrete: Material) -> void:
	# Heavy industrial overhead steel truss portals straddling the inclined guideway.
	# Overhead sodium work lamps sweep rhythmically over the carriage during the 32s climb.
	var frame := STEELWORK.MeshBuilder.new()
	var fixtures := STEELWORK.MeshBuilder.new()
	var dark_steel := _brushed_steel(Color("343f48"), 0.28, 0.78)
	dark_steel.uv1_world_triplanar = true
	var sodium_lens := _diffuser(Color("f4ba6e"), 1.65)
	sodium_lens.uv1_world_triplanar = true
	var beacon_red := _diffuser(Color("eb4e34"), 1.85)
	var signal_cyan := _diffuser(Color("7fd4de"), 1.35)
	var middle := gauge * 0.5
	var stations: Array[float] = [-18.0, -56.0, -98.0, -148.0, -206.0, -276.0, -360.0, -460.0]
	for idx in stations.size():
		var z: float = stations[idx]
		var span_x := GUIDE_WALL_OFFSET + 0.45
		var top_y := 13.8 if idx < 2 else 11.4
		var leg_foot_y := 7.8 if idx == 0 else 0.1
		var leg_h := top_y - leg_foot_y
		for side: float in [-1.0, 1.0]:
			var lx := middle + side * span_x
			# Twin braced vertical stanchions + concrete plinth
			frame.box(concrete, Vector3(lx, leg_foot_y + 0.5, z), Vector3(2.2, 1.2, 2.8))
			for dz: float in [-0.75, 0.75]:
				frame.box(dark_steel, Vector3(lx, leg_foot_y + leg_h * 0.5, z + dz), Vector3(0.68, leg_h, 0.58))
			# Diagonal knee brace up into the overhead truss
			frame.bar(steel, Vector3(lx - side * 0.4, top_y - 3.6, z), Vector3(lx - side * 4.4, top_y - 0.6, z), 0.42)
			# Aviation obstruction warning beacon atop each portal leg
			frame.box(steel, Vector3(lx, top_y + 1.45, z), Vector3(0.75, 1.4, 0.75))
			frame.box(beacon_red, Vector3(lx, top_y + 2.35, z), Vector3(0.55, 0.48, 0.55))
		# Deep overhead steel box-truss bridge across both guide walls
		var bridge_w := span_x * 2.0 + 2.4
		frame.box(dark_steel, Vector3(middle, top_y + 0.45, z - 0.85), Vector3(bridge_w, 1.35, 0.42))
		frame.box(dark_steel, Vector3(middle, top_y + 0.45, z + 0.85), Vector3(bridge_w, 1.35, 0.42))
		frame.box(steel, Vector3(middle, top_y - 0.25, z), Vector3(bridge_w - 0.6, 0.28, 2.1))
		# Diagonal cross-webbing along the front face of the truss
		var bays := 8
		for b in bays:
			var x0 := middle - span_x + float(b) * (span_x * 2.0 / float(bays))
			var x1 := middle - span_x + float(b + 1) * (span_x * 2.0 / float(bays))
			var y_a := top_y - 0.15 if b % 2 == 0 else top_y + 1.05
			var y_b := top_y + 1.05 if b % 2 == 0 else top_y - 0.15
			frame.bar(steel, Vector3(x0, y_a, z + 0.88), Vector3(x1, y_b, z + 0.88), 0.22)
		# Overhead sodium work lamp housings + central cyan clearance signal bar + hanging amber warning beacon
		for lx_off: float in [-7.6, 7.6]:
			fixtures.box(dark_steel, Vector3(middle + lx_off, top_y - 0.68, z), Vector3(2.8, 0.56, 1.4))
			fixtures.box(sodium_lens, Vector3(middle + lx_off, top_y - 0.98, z), Vector3(2.2, 0.16, 0.92))
		frame.box(signal_cyan, Vector3(middle, top_y + 0.48, z + 1.12), Vector3(4.6, 0.34, 0.16))
		if idx < 5:
			frame.bar(dark_steel, Vector3(middle, top_y - 0.35, z + 0.72), Vector3(middle, top_y - 1.55, z + 0.72), 0.16)
			frame.box(sodium_lens, Vector3(middle, top_y - 1.65, z + 0.72), Vector3(0.55, 0.24, 0.38))
		# Longitudinal catenary power conduits tying consecutive gantry portals together
		if idx < stations.size() - 1:
			var next_z: float = stations[idx + 1]
			var next_top_y := 13.8 if (idx + 1) < 2 else 11.4
			for side_c: float in [-1.0, 1.0]:
				var cx := middle + side_c * (span_x - 0.85)
				frame.bar(dark_steel, Vector3(cx, top_y + 0.35, z), Vector3(cx, next_top_y + 0.35, next_z), 0.18)
		# Real shadow-casting sodium gantry downlights on the nearest 4 portals
		if idx < 4:
			_guide_light(
				Vector3(middle, top_y - 1.15, z + 0.4),
				Vector3(0.0, -1.0, 0.18),
				Color("f4b870"),
				6.5 if idx < 2 else 4.2,
				24.0,
				40.0,
				idx < 2
			)
	# Outer concrete buttress ribs + inner wall conduit pipes & amber railside clearance markers
	for z_rib in range(-48, -280, -24):
		frame.box(concrete, Vector3(middle + GUIDE_WALL_OFFSET + GUIDE_WALL_WIDTH * 0.5 + 0.9, -1.2, float(z_rib)), Vector3(2.0, 5.4, 2.2))
		frame.box(dark_steel, Vector3(middle + GUIDE_WALL_OFFSET + GUIDE_WALL_WIDTH * 0.5 + 0.4, 1.5, float(z_rib)), Vector3(1.4, 0.45, 2.5))
		for side_m: float in [-1.0, 1.0]:
			var inner_x := middle + side_m * (GUIDE_WALL_OFFSET - GUIDE_WALL_WIDTH * 0.5 - 0.22)
			frame.box(dark_steel, Vector3(inner_x, 2.3, float(z_rib)), Vector3(0.28, 0.55, 1.4))
			frame.box(sodium_lens, Vector3(inner_x - side_m * 0.16, 2.3, float(z_rib)), Vector3(0.08, 0.18, 0.95))
	for side_p: float in [-1.0, 1.0]:
		var pipe_x := middle + side_p * (GUIDE_WALL_OFFSET - GUIDE_WALL_WIDTH * 0.5 - 0.26)
		frame.bar(dark_steel, Vector3(pipe_x, 3.25, -14.0), Vector3(pipe_x, 3.25, -455.0), 0.24)
		frame.bar(steel, Vector3(pipe_x, 2.85, -14.0), Vector3(pipe_x, 2.85, -455.0), 0.16)
	# Sloped maintenance walkway railing & step cleats along the east guide wall crest + section waymark boxes
	var rail_x := middle + GUIDE_WALL_OFFSET - GUIDE_WALL_WIDTH * 0.35
	frame.bar(dark_steel, Vector3(rail_x, 9.05, 10.0), Vector3(rail_x, 9.05, -240.0), 0.12)
	frame.bar(dark_steel, Vector3(rail_x, 8.55, 10.0), Vector3(rail_x, 8.55, -240.0), 0.09)
	for zp in range(8, -242, -10):
		frame.box(dark_steel, Vector3(rail_x, 8.48, float(zp)), Vector3(0.14, 1.25, 0.14))
		frame.box(steel, Vector3(rail_x + 0.72, 7.98, float(zp)), Vector3(1.25, 0.12, 0.45))
	for z_mark: float in [-34.0, -82.0, -130.0, -178.0, -226.0]:
		var mx := middle + GUIDE_WALL_OFFSET - GUIDE_WALL_WIDTH * 0.5 - 0.34
		frame.box(dark_steel, Vector3(mx, 5.2, z_mark), Vector3(0.32, 1.45, 2.6))
		frame.box(signal_cyan, Vector3(mx - 0.18, 5.55, z_mark), Vector3(0.08, 0.28, 1.95))
		frame.box(sodium_lens, Vector3(mx - 0.18, 4.88, z_mark), Vector3(0.08, 0.22, 1.35))
	# Twin heavy steel haulage traction cables + cylindrical guide sheaves bolted along track bed
	for cx: float in [-1.55, gauge + 1.55]:
		frame.bar(steel, Vector3(cx, 0.06, 24.0), Vector3(cx, 0.06, -470.0), 0.14)
		for zs in range(12, -440, -28):
			var zf := float(zs)
			frame.box(dark_steel, Vector3(cx, -0.22, zf), Vector3(0.68, 0.42, 1.15))
			frame.cylinder(steel, Vector3(cx, 0.02, zf), 0.26, 0.48)
	# 2 cantilevered trackside inspection platforms solidly anchored onto the real east guide wall heights
	# (z=-42 sits on the tall concrete wall y=4.4; z=-118 sits on the uphill girder buttress y=-0.3)
	var east_outer_x := middle + GUIDE_WALL_OFFSET + GUIDE_WALL_WIDTH * 0.5
	for pspec: Array in [[-42.0, 4.4, 1.6], [-118.0, -0.3, -3.5]]:
		var zp: float = float(pspec[0])
		var py: float = float(pspec[1])
		var brace_lo: float = float(pspec[2])
		frame.box(dark_steel, Vector3(east_outer_x + 1.75, py, zp), Vector3(3.4, 0.32, 9.6))
		frame.box(steel, Vector3(east_outer_x + 3.4, py + 0.65, zp), Vector3(0.14, 1.25, 9.6))
		for dz: float in [-4.4, 0.0, 4.4]:
			frame.bar(dark_steel, Vector3(east_outer_x, brace_lo, zp + dz), Vector3(east_outer_x + 3.2, py - 0.05, zp + dz), 0.24)
		frame.box(dark_steel, Vector3(east_outer_x + 0.35, py + 1.8, zp), Vector3(0.55, 0.42, 2.2))
		frame.box(signal_cyan, Vector3(east_outer_x + 0.65, py + 1.78, zp), Vector3(0.12, 0.22, 1.75))
		_guide_light(Vector3(east_outer_x + 1.1, py + 1.6, zp), Vector3(1.2, -1.6, 0.2), Color("88dce6"), 5.5, 16.0, 46.0, false)
	var gantries := MeshInstance3D.new()
	gantries.name = &"InclineGantries"
	gantries.mesh = frame.bake()
	gantries.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	guideway.add_child(gantries)
	var work_lamps := MeshInstance3D.new()
	work_lamps.name = &"GantryWorkLamps"
	work_lamps.mesh = fixtures.bake()
	work_lamps.cast_shadow = gantries.cast_shadow
	gantries.add_child(work_lamps)
	preload("res://scripts/dream/ceiling_fixture_visibility.gd").register_visuals(work_lamps)
	_build_guideway_chase_lights(middle)
	_build_guideway_stencil_plates(east_outer_x)

static var _chase_light_shader: Shader

static func _get_chase_light_shader() -> Shader:
	if _chase_light_shader == null:
		_chase_light_shader = Shader.new()
		_chase_light_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform float ride_time = 0.0;
uniform float car_z = 0.0;
uniform float rail_len = 360.0;

void fragment() {
	// UV.x runs from 0 (downhill z=+15) to 1 (uphill z=-345)
	float z_m = 15.0 - UV.x * rail_len;
	float seg = fract(UV.x * 46.0);
	float dash = smoothstep(0.08, 0.18, seg) * (1.0 - smoothstep(0.62, 0.72, seg));
	// Continuous uphill pace wave + intense surge wave immediately ahead of the climbing carriage
	float wave = pow(0.5 + 0.5 * sin(UV.x * 26.0 - ride_time * 5.2), 3.0);
	float ahead = exp(-pow((z_m - (car_z - 18.0)) / 36.0, 2.0));
	float intensity = dash * (0.28 + 0.68 * wave + 1.15 * ahead);
	vec3 col = mix(vec3(0.32, 0.86, 0.96), vec3(0.96, 0.82, 0.52), ahead * 0.45);
	ALBEDO = col * (1.45 * intensity);
	ALPHA = clamp(intensity, 0.0, 1.0);
}
"""
	return _chase_light_shader

func _build_guideway_chase_lights(middle: float) -> void:
	_chase_mat = ShaderMaterial.new()
	_chase_mat.shader = _get_chase_light_shader()
	_chase_mat.set_shader_parameter(&"rail_len", 360.0)
	var strip_mesh := QuadMesh.new()
	strip_mesh.size = Vector2(360.0, 0.34)
	for side: float in [-1.0, 1.0]:
		var strip := MeshInstance3D.new()
		strip.name = &"GuidewayChaseStrip"
		strip.mesh = strip_mesh
		strip.material_override = _chase_mat
		var ix := middle + side * (GUIDE_WALL_OFFSET - GUIDE_WALL_WIDTH * 0.5 - 0.16)
		strip.position = Vector3(ix, 3.85, -165.0)
		# +PI/2 maps UV.x (0->1) uphill (+15 -> -345) identically on both walls (shader uses cull_disabled).
		strip.rotation.y = PI * 0.5
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strip.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		guideway.add_child(strip, true)

static func _stencil_plate_texture(code: String) -> ImageTexture:
	var w := 256
	var h := 96
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color("0e141a"))
	# Industrial warning stripe border top & bottom
	for x in w:
		var stripe := ((x / 16) % 2) == 0
		var bcol := Color("6c5228") if stripe else Color("161d24")
		for y in 7:
			img.set_pixel(x, y, bcol)
			img.set_pixel(x, h - 1 - y, bcol)
	# Crisp 5x7 industrial bitmap stencil glyphs ("0", "6", "-", "N", "L", "I", "F", "T")
	var glyphs := {
		"0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
		"6": ["01110", "10000", "11110", "10001", "10001", "10001", "01110"],
		"-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
		"N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
		"L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
		"I": ["01110", "00100", "00100", "00100", "00100", "00100", "01110"],
		"F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
		"T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
	}
	var scale_px := 7
	var adv := 6 * scale_px
	var total_w := code.length() * adv - scale_px
	var start_x := (w - total_w) / 2
	var start_y := (h - 7 * scale_px) / 2
	var ink := Color("e4b464")
	for ci in code.length():
		var ch := code.substr(ci, 1)
		var rows: Array = glyphs.get(ch, [])
		for r in rows.size():
			var row_s: String = rows[r]
			for c in row_s.length():
				if row_s.substr(c, 1) == "1":
					for py in scale_px:
						for px in scale_px:
							var xx := start_x + ci * adv + c * scale_px + px
							var yy := start_y + r * scale_px + py
							if xx >= 0 and xx < w and yy >= 0 and yy < h:
								img.set_pixel(xx, yy, ink)
	return ImageTexture.create_from_image(img)

func _build_guideway_stencil_plates(east_outer_x: float) -> void:
	# Weathered industrial stencil sector markers solidly mounted on the tall concrete guideway wall (z=-26, -54)
	var plates := [["06-N", -26.0, 5.4], ["LIFT-06", -54.0, 5.4]]
	for spec: Array in plates:
		var tex := _stencil_plate_texture(String(spec[0]))
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.roughness = 0.62
		mat.metallic = 0.28
		mat.emission_enabled = true
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission_texture = tex
		mat.emission = Color("ffcb78")
		mat.emission_energy_multiplier = 0.85
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var plate := MeshInstance3D.new()
		plate.name = &"GuidewaySectorPlate"
		var mesh := QuadMesh.new()
		mesh.size = Vector2(6.8, 2.55)
		plate.mesh = mesh
		plate.material_override = mat
		plate.position = Vector3(east_outer_x + 0.18, float(spec[2]), float(spec[1]))
		plate.rotation.y = PI * 0.5
		plate.scale.x = -1.0
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		guideway.add_child(plate, true)

func _bear_incline(gauge: float, concrete: Material, steel: Material) -> void:
	var envelope := city.get_node(^"Arcologies/CivicPlateau/Envelope") as MeshInstance3D
	var hull_to_city := city.global_transform.affine_inverse()*envelope.global_transform
	var frame := STEELWORK.MeshBuilder.new()
	var bearing := STEELWORK.MeshBuilder.new()
	# The beam lands on vertical concrete cores in the street gaps nearest
	# the lift. Above the foothill its foundations seat in the pyramid's skin.
	for z: float in [-99.,-168.,-231.,-300.,-360.,-419.,-519.,-591.,
			-633.,-698.,-769.,-801.,-868.,-941.,-1005.,-1046.]:
		var head := guideway.transform*Vector3(gauge*.5,-5.80,z)
		var foot_y := _upper_bearing_height(hull_to_city,head)
		var height := head.y-foot_y
		if height<=.75:
			continue
		bearing.box(concrete,Vector3(head.x,foot_y+height*.5,head.z),Vector3(8.5,height,7.1))
		bearing.box(concrete,Vector3(head.x,foot_y+1.65,head.z),Vector3(13.1,3.5,11.0))
		bearing.box(steel,head-Vector3.UP*1.33,Vector3(10.25,3.12,8.3))
		frame.box(steel,Vector3(gauge*.5,-5.82,z),Vector3(24.4,1.88,5.27))
	var piers := MeshInstance3D.new()
	piers.name = &"InclineVerticalPiers"
	piers.mesh = bearing.bake()
	piers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	city.add_child(piers)
	var crossmembers := MeshInstance3D.new()
	crossmembers.name = &"InclinePierBearings"
	crossmembers.mesh = frame.bake()
	crossmembers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	guideway.add_child(crossmembers)

func _upper_bearing_height(hull_to_city: Transform3D, head: Vector3) -> float:
	var street := ARCOLOGIES._street_elevation(head.z)-2.4
	var at := hull_to_city.affine_inverse()*head
	var foot := Vector2(absf(at.x)+7.2/hull_to_city.basis.x.length(),
		absf(at.z)+7.2/hull_to_city.basis.z.length())
	var width := 2.*maxf(foot.x,foot.y)
	for i in range(ARCOLOGIES.PROFILE.size()-2,-1,-1):
		var lo: Vector2 = ARCOLOGIES.PROFILE[i]
		var hi: Vector2 = ARCOLOGIES.PROFILE[i+1]
		if lo.y>=width and lo.y>hi.y:
			var t := clampf(inverse_lerp(lo.y,hi.y,width),0.,1.)
			var hull_base := hull_to_city*Vector3(at.x,lerpf(lo.x,hi.x,t),at.z)
			return maxf(street,hull_base.y-1.24)
	return street

func _guide_light(at: Vector3, direction: Vector3, tint: Color, energy: float,
		reach: float, cone: float, cast_shadows := false) -> void:
	var task := SpotLight3D.new()
	task.name = &"GuideInspectionLamp"
	task.transform = Transform3D(Basis.looking_at(direction),at)
	task.light_color = tint
	task.light_energy = energy
	task.light_volumetric_fog_energy = 1.45 if cast_shadows else .55
	task.spot_range = reach
	task.spot_angle = cone
	task.spot_attenuation = 0.82
	task.shadow_enabled = cast_shadows
	guideway.add_child(task,true)

func _prepare_first_frame() -> void:
	# Let the city materials, night sky and fog render once as the arena is
	# prepared. Its first public frame is the cut from the shaft.
	var view := SubViewport.new()
	var gameplay := get_viewport()
	var settings := get_node("/root/SettingsManager")
	view.size = Vector2i(128, 72)
	view.msaa_3d = CITY_MSAA if settings.get_antialiasing() == "scene" else gameplay.msaa_3d
	view.screen_space_aa = gameplay.screen_space_aa
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	city.reparent(view, false)
	var lens := Camera3D.new()
	lens.fov = LENS
	lens.far = CITY_FAR
	lens.basis = _view_basis()
	lens.position = CAMERA_CITY_POSITION
	lens.environment = NIGHT
	lens.attributes = CITY_FOCUS
	view.add_child(lens)
	_add_monitor_surface(view)
	RenderingServer.frame_post_draw.connect(_store_prepared_city.bind(view), CONNECT_ONE_SHOT | CONNECT_DEFERRED)

func _add_monitor_surface(parent: Node) -> void:
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	parent.add_child(copy)
	var screen := ColorRect.new()
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.material = _monitor_material
	parent.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _store_prepared_city(view: SubViewport) -> void:
	if city.get_parent() != view: return
	city.reparent(self, false)
	view.queue_free()

func _build_running_gear(lift: Node3D, deck: Rect2) -> void:
	var gear := Node3D.new()
	gear.name = "Undercarriage"
	add_child(gear)
	gear.transform = transform.affine_inverse()
	var end_panels := _brushed_steel(Color("667373"),.39,.89)
	end_panels.uv1_triplanar = false
	end_panels.uv1_scale = Vector3(.025,.038,1.)
	var finishes := {
		"tread": _brushed_steel(lift.guide_material.albedo_color,.15,.76),
		"trim": _brushed_steel(lift.rim_material.albedo_color,.21,.86),
		"paint": _brushed_steel(lift.carriage_paint.albedo_color,.15,.87),
		"shell": _brushed_steel(Color("5d6770"),.21,.84),
		"end_panels": end_panels,
		"lens": _diffuser(lift.deck_light.emission,1.18),
	}
	var wheel := STEELWORK.MeshBuilder.new()
	wheel.cylinder(finishes.tread, Vector3(0, -.29, 0), WHEEL_RADIUS, .58)
	wheel.cylinder(finishes.trim, Vector3(0, .285, 0), WHEEL_RADIUS + .06, .075)
	wheel.cylinder(finishes.paint, Vector3(0, -.33, 0), .28, .72)
	wheel.box(finishes.tread, Vector3(.14, .401, 0), Vector3(.19, .028, .065))
	var wheel_mesh := wheel.bake()
	var frame := STEELWORK.MeshBuilder.new()
	for channel: Node3D in [guideway.get_node("WestTrack"), guideway.get_node("EastTrack")]:
		var track_frame := transform * guideway.transform * channel.transform
		for z: float in [deck.position.y + 2.35, deck.end.y - 5.8]:
			var along := (z - track_frame.origin.z) / track_frame.basis.z.z
			for offset: float in [-1.04, 1.04]:
				var axle := Node3D.new()
				gear.add_child(axle)
				axle.transform = track_frame.translated_local(Vector3(0, WHEEL_RADIUS, along + offset))
				var face := MeshInstance3D.new()
				face.mesh = wheel_mesh
				face.rotation.z = -PI * .5
				axle.add_child(face)
				axles.append(axle)
			var seat := track_frame * Vector3(0, .84, along)
			frame.bar(finishes.paint, track_frame * Vector3(0, .84, along - 1.28),
					track_frame * Vector3(0, .84, along + 1.28), .40)
			frame.bar(finishes.tread, seat, Vector3(seat.x, -.62, seat.z), .86)
			var coupling := Vector3(seat.x,-1.52,seat.z)
			frame.box(finishes.trim,coupling,Vector3(1.32,1.64,2.85))
	_build_carriage_shell(frame, lift, deck, finishes)
	_build_wall_shoes(gear, frame, lift, deck, finishes)
	var truss := MeshInstance3D.new()
	truss.name = "LoadFrame"
	truss.mesh = frame.bake()
	gear.add_child(truss)
	# Twin heavy halogen forward floodlights illuminating the uphill guideway & gantries
	var deck_mid := deck.get_center()
	var uphill_dir := Vector3(0.0, lift.GUIDE_GRADE * 0.85, -1.0).normalized()
	for side: float in [-1.0, 1.0]:
		var head := SpotLight3D.new()
		head.name = "CarUphillFloodlight"
		head.position = Vector3(deck_mid.x + side * (deck.size.x * 0.42), -0.35, deck.position.y + 0.55)
		head.basis = Basis.looking_at(uphill_dir + Vector3(side * 0.06, 0.0, 0.0))
		head.light_color = Color("ffe0b0")
		head.light_energy = 12.5
		head.light_volumetric_fog_energy = 2.4
		head.spot_range = 46.0
		head.spot_angle = 26.0
		head.spot_attenuation = 0.88
		head.shadow_enabled = true
		gear.add_child(head, true)
		_attach_beam_cone(head, Color("ffdfb0"), 28.0, 0.24, 3.8, 0.062, side * 1.3)
	# Warm industrial work-deck rim light so the heroic carriage & passengers read clearly
	var deck_glow := OmniLight3D.new()
	deck_glow.name = "CarDeckWorkGlow"
	deck_glow.position = Vector3(deck_mid.x + 1.2, 2.2, deck_mid.y + 1.6)
	deck_glow.light_color = Color("f6c284")
	deck_glow.light_energy = 5.4
	deck_glow.omni_range = 18.5
	deck_glow.omni_attenuation = 1.15
	deck_glow.light_volumetric_fog_energy = 0.75
	deck_glow.shadow_enabled = false
	gear.add_child(deck_glow)
	# Subtle mechanical undercarriage inspection glow illuminating the rotating bogies & rail couplings
	var bogie_glow := OmniLight3D.new()
	bogie_glow.name = "CarBogieUnderglow"
	bogie_glow.position = Vector3(deck_mid.x + deck.size.x * 0.25, -1.65, deck_mid.y + 0.8)
	bogie_glow.light_color = Color("f4b468")
	bogie_glow.light_energy = 2.8
	bogie_glow.omni_range = 9.5
	bogie_glow.omni_attenuation = 1.25
	bogie_glow.light_volumetric_fog_energy = 0.35
	bogie_glow.shadow_enabled = false
	gear.add_child(bogie_glow)
	# Periodic subtle rail-joint electric arc flash beside the east bogie rail shoe
	var arc_pos := Vector3(deck_mid.x + deck.size.x * 0.48, -0.15, deck.position.y + 2.2)
	_rail_arc_light = OmniLight3D.new()
	_rail_arc_light.name = "CarRailArcLight"
	_rail_arc_light.position = arc_pos
	_rail_arc_light.light_color = Color("b6ecff")
	_rail_arc_light.light_energy = 0.0
	_rail_arc_light.omni_range = 22.0
	_rail_arc_light.omni_attenuation = 1.25
	_rail_arc_light.light_volumetric_fog_energy = 1.45
	_rail_arc_light.shadow_enabled = false
	gear.add_child(_rail_arc_light)
	_rail_arc_flare = MeshInstance3D.new()
	_rail_arc_flare.name = "CarRailArcFlare"
	var arc_quad := QuadMesh.new()
	arc_quad.size = Vector2(1.35, 1.35)
	_rail_arc_flare.mesh = arc_quad
	var arc_mat := StandardMaterial3D.new()
	arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	arc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	arc_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	arc_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	arc_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	arc_mat.albedo_color = Color(0.75, 0.94, 1.0, 0.85)
	_rail_arc_flare.material_override = arc_mat
	_rail_arc_flare.position = arc_pos
	_rail_arc_flare.visible = false
	_rail_arc_flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gear.add_child(_rail_arc_flare)
	# The headlamps travel through rain already falling over the fixed guideway.
	var track_air := transform.affine_inverse() * Vector3(deck_mid.x, 8.0, deck.position.y - 18.0)
	ATMO.add_world_rain(city, &"GuidewayRain", track_air, Vector3(29.0, 18.0, 43.0), 170, 0.92, 0.095, 2713)

func _build_wall_shoes(gear: Node3D, frame: RefCounted, lift: Node3D, deck: Rect2, finishes: Dictionary) -> void:
	for side: float in [-1.0, 1.0]:
		var slot: Node3D = guideway.get_node("WestWallChannel" if side < 0.0 else "EastWallChannel")
		var axis := transform * guideway.transform * slot.transform
		for z: float in [deck.position.y + 3.65, deck.end.y - 5.55]:
			var along := (z - axis.origin.z) / axis.basis.z.z
			var slide := Node3D.new()
			slide.name = "WallShoe"
			gear.add_child(slide, true)
			slide.transform = axis.translated_local(Vector3(side*.66, 1.995, along))
			wall_shoes.append(slide)
			# The head is taller than the opening, the neck fits between the lips.
			# The two wear faces allow a small running clearance under the roof.
			lift.M.box(slide, "CapturedHead", Vector3(.70,.87,2.36), Vector3.ZERO, finishes.tread)
			lift.M.box(slide, "Neck", Vector3(1.33,.31,1.68), Vector3(-side*.88,0,0), finishes.paint)
			lift.M.box(slide, "Mount", Vector3(.46,.85,2.25), Vector3(-side*1.58,0,0), finishes.trim)
			var joint := slide.transform * Vector3(-side*1.58,0,0)
			var socket := Vector3(joint.x,-.57,joint.z)
			frame.bar(finishes.tread, joint, socket, .53)
			frame.box(finishes.paint, socket, Vector3(.73,.48,1.64))
			if z > deck.get_center().y:
				var lamp := OmniLight3D.new()
				lamp.name = "ShoeInspectionLamp"
				lamp.position = Vector3(-side*1.75, .72, 1.50)
				lamp.light_color = Color("e3bd85")
				lamp.light_energy = 0.44
				lamp.omni_range = 5.2
				lamp.light_volumetric_fog_energy = 0.0
				slide.add_child(lamp)
				lift.M.box(slide, "InspectionLens", Vector3(.24,.14,.17),
					lamp.position - Vector3.UP*.09, finishes.lens)

func _build_carriage_shell(frame: RefCounted, lift: Node3D, deck: Rect2, finishes: Dictionary) -> void:
	# The inclined underframe bears directly above the bogies. Its deeper
	# downhill end supports the level freight deck.
	var front := deck.position.y + 2.85
	var rear := deck.end.y - 4.12
	var front_roof := deck.position.y + .65
	var rear_roof := deck.end.y - .65
	var roof_y := -.74
	var clearance: float = (lift.RAIL_HEAD_TOP + .93) * Vector2(1.0, lift.GUIDE_GRADE).length()
	var nose_y: float = lift.guide_axis_height(front)+clearance
	var tail_y: float = lift.guide_axis_height(rear)+clearance
	var left := deck.position.x + .78
	var right := deck.end.x - .78
	var steel: Material = finishes.shell
	frame.quad(steel,Vector3(left,nose_y,front),Vector3(right,nose_y,front),
		Vector3(right,tail_y,rear),Vector3(left,tail_y,rear),
		Vector3(0,front-rear,tail_y-nose_y).normalized())
	for x: float in [left, right]:
		var outward := Vector3.LEFT if x == left else Vector3.RIGHT
		var a := Vector3(x, roof_y, front_roof)
		var b := Vector3(x, roof_y, rear_roof)
		var c := Vector3(x, tail_y, rear)
		var d := Vector3(x, nose_y, front)
		frame.quad(steel, a, b, c, d, outward)
		frame.bar(finishes.trim, d, c, .25)
		for t: float in [.22, .48, .74]:
			frame.bar(finishes.trim, a.lerp(b,t), d.lerp(c,t), .16)
	for end: Array in [[front_roof, front, nose_y, Vector3.FORWARD], [rear_roof, rear, tail_y, Vector3.BACK]]:
		var a := Vector3(left, roof_y, end[0])
		var b := Vector3(right, roof_y, end[0])
		var c := Vector3(right, end[2], end[1])
		var d := Vector3(left, end[2], end[1])
		frame.bar(finishes.tread, d, c, .26)
		if end[3] == Vector3.BACK:
			_clad_downhill_end(frame,a,b,c,d,finishes)
			for t: float in [.09,.91]:
				var lamp_at := a.lerp(b,t).lerp(d.lerp(c,t), .31)
				frame.box(finishes.lens, lamp_at + Vector3.BACK*.11, Vector3(.43,.074,.13))
		else:
			frame.quad(steel, a, b, c, d, end[3])

func _clad_downhill_end(frame: RefCounted, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		finishes: Dictionary) -> void:
	# Wide rolled steel sheets hang off the cross-beam. The upper and lower
	# rows have their joints at different points along the frame.
	var down := (d-a).normalized()
	var outward := down.cross((b-a).normalized())
	var lip := outward*.079
	frame.quad(finishes.shell, a, b, c, d, outward)
	frame.bar(finishes.trim, a.lerp(d,.59), b.lerp(c,.59), .31)
	var sheets := [Rect2(.036,.081,.57,.475), Rect2(.618,.081,.346,.475),
		Rect2(.036,.632,.279,.271), Rect2(.326,.632,.638,.271)]
	for sheet: Rect2 in sheets:
		var tl := a.lerp(b,sheet.position.x).lerp(d.lerp(c,sheet.position.x),sheet.position.y)
		var tr := a.lerp(b,sheet.end.x).lerp(d.lerp(c,sheet.end.x),sheet.position.y)
		var br := a.lerp(b,sheet.end.x).lerp(d.lerp(c,sheet.end.x),sheet.end.y)
		var bl := a.lerp(b,sheet.position.x).lerp(d.lerp(c,sheet.position.x),sheet.end.y)
		var taper := -outward*.032
		var panel: Material = finishes.end_panels
		frame.quad(panel,tl+lip,tr+lip,br+lip,bl+lip,outward)
		frame.quad(panel,tl+taper,tr+taper,tr+lip,tl+lip,-down)
		frame.quad(panel,tr+taper,br+taper,br+lip,tr+lip,Vector3.RIGHT)
		frame.quad(panel,br+taper,bl+taper,bl+lip,br+lip,down)
		frame.quad(panel,bl+taper,tl+taper,tl+lip,bl+lip,Vector3.LEFT)

func _enter_carriage_shadow(world: Node3D) -> void:
	_deck_exposure_before = _deck.get_instance_shader_parameter(&"skyward_exposure")
	_deck.set_instance_shader_parameter(&"skyward_exposure", 0.19)
	var bridges: Array = [world.player_depth_bridge]
	if is_instance_valid(world.blockout.evacuation):
		bridges.append_array(world.blockout.evacuation.bridges)
	for bridge: Node3D in bridges:
		if not is_instance_valid(bridge): continue
		var sprite := bridge.get("actor_sprite") as Sprite3D
		if not is_instance_valid(sprite): continue
		_rider_lighting[sprite] = sprite.get_instance_shader_parameter(&"office_power_cut")
		sprite.set_instance_shader_parameter(&"office_power_cut", true)
	# The ground captures have their own visibility floor for combat. Each
	# material belongs to a pool slot. Release its original value on return.
	for bridge: Node in world.actor_depth_bridges_root.get_children():
		if not bridge.has_meta(&"blood_ground_capture_pool_slot") or not bridge.is_visible_in_tree(): continue
		var blood := bridge.get("blood_material") as ShaderMaterial
		if not blood or _stain_lighting.has(blood): continue
		_stain_lighting[blood] = [blood.get_shader_parameter(&"dark_glow_strength"), blood.get_shader_parameter(&"blood_albedo")]
		blood.set_shader_parameter(&"blood_albedo", Color("4c3a30"))
		blood.set_shader_parameter(&"dark_glow_strength", 0.002)

func begin(world: Node3D, lift_distance: float) -> void:
	if active: return
	if city.get_parent() is SubViewport: _store_prepared_city(city.get_parent())
	_map = world
	_camera = world.camera_3d
	_origin = world.position
	_distance_at_cut = lift_distance
	_next_brace = 0
	_camera_before = _camera.transform
	_previous_environment = CAMERA_GLOW.scene_environment(_camera)
	_previous_attributes = _camera.attributes
	_previous_far = _camera.far
	_previous_fov = _camera.fov
	_previous_msaa = world.level_msaa_3d
	# Request the same scene preset as the air chase through the displayed world viewport.
	# SettingsManager still applies any explicit player choice.
	world.level_msaa_3d = CITY_MSAA
	var arena_gate: Array = world.blockout.gates.get("arena", [])
	var covers: Node3D = world.room_visibility.cover_root if is_instance_valid(world.room_visibility) else null
	# The shaft fixtures own a short-range atmospheric override while active.
	# Release the camera for this shot, then resume their process on reset.
	_indoor_optics = world.get_node_or_null("OfficeLightOptics")
	if is_instance_valid(_indoor_optics):
		_optics_was_processing = _indoor_optics.is_processing()
		_indoor_optics.set_process(false)
	for node: Node in [world.blockout.wall_root, world.blockout.lights_root, world.run_interface.ui_layer, _indoor_optics, world.get_node_or_null("Lighting/KeyLight"),
			covers, arena_gate[1] if not arena_gate.is_empty() else null]:
		if is_instance_valid(node) and node.visible:
			_hidden_nodes.append(node)
			node.hide()
	var dust := world.floor_root.get_node_or_null("IndoorDust") as Node
	if is_instance_valid(dust) and dust.enabled:
		_indoor_dust = dust
		dust.set_enabled(false)
	var fixed_city := city.global_transform
	city.top_level = true
	city.global_transform = fixed_city
	CAMERA_GLOW.set_scene_environment(_camera, NIGHT.duplicate() as Environment)
	var finish := world.get_node_or_null(NodePath(CAMERA_FINISH.NODE_NAME)) as CAMERA_FINISH
	if finish != null and finish.material != null:
		# Distant windows occupy one or two game pixels. RGB separation would
		# turn each opening into three lights in this long-range shot.
		_lens_material = finish.material
		_lens_base_enabled = _lens_material.get_shader_parameter(&"base_enabled")
		_lens_vignette_before = _lens_material.get_shader_parameter(&"vignette_strength")
		_lens_material.set_shader_parameter(&"base_enabled",false)
		_lens_material.set_shader_parameter(&"vignette_strength", 0.18)
		# Reuse the world's existing capture and draw, below the HUD and pillar.
		_finish_surface = finish.surface
		_previous_surface_material = _finish_surface.material
		_finish_surface.material = _monitor_material
	else:
		# A directly played Chapter1World has no display wrapper or camera finish.
		_standalone_monitor_layer = CanvasLayer.new()
		_standalone_monitor_layer.name = "CityMonitorFeed"
		_standalone_monitor_layer.layer = 21
		_standalone_monitor_layer.set_meta(&"world_post_effect", true)
		add_child(_standalone_monitor_layer)
		_add_monitor_surface(_standalone_monitor_layer)
	_camera.far = CITY_FAR
	_camera.fov = LENS
	_camera.attributes = CITY_FOCUS
	_enter_carriage_shadow(world)
	_traffic.set_time(0.0)
	_update_dynamic_details(0.0, 0.0)
	active = true
	show()
	lock_camera()

func _update_dynamic_details(ride_seconds: float, travel: float) -> void:
	_monitor_material.set_shader_parameter(&"ride_seconds", ride_seconds)
	if is_instance_valid(_chase_mat):
		_chase_mat.set_shader_parameter(&"ride_time", ride_seconds)
		_chase_mat.set_shader_parameter(&"car_z", -travel * 1.15)
	if is_instance_valid(city) and city.has_meta(&"exterior_anim"):
		var anim: Dictionary = city.get_meta(&"exterior_anim")
		for entry: Dictionary in anim.get("rotors", []):
			var rotor := entry.node as Node3D
			if is_instance_valid(rotor):
				rotor.rotation.y = fposmod(ride_seconds * float(entry.speed) + float(entry.phase), TAU)
		var shuttle := anim.get("monorail") as Node3D
		if is_instance_valid(shuttle):
			var p0: Vector3 = anim.mono_start
			var p1: Vector3 = anim.mono_end
			var u := fposmod(ride_seconds * 0.046 + 0.14, 1.0)
			shuttle.position = p0.lerp(p1, u)
			var dir := (p1 - p0).normalized()
			shuttle.rotation.y = atan2(-dir.z, dir.x)
		for vmat: ShaderMaterial in anim.get("viaduct_mats", []):
			if is_instance_valid(vmat):
				vmat.set_shader_parameter(&"flow_time", ride_seconds)
		for patrol: Dictionary in anim.get("patrols", []):
			var craft := patrol.node as Node3D
			if is_instance_valid(craft):
				var p0: Vector3 = patrol.start
				var p1: Vector3 = patrol.end
				var pu := fposmod(ride_seconds * float(patrol.speed) + float(patrol.phase), 1.0)
				craft.position = p0.lerp(p1, pu) + Vector3.UP * sin(ride_seconds * 0.85 + float(patrol.phase) * 5.0) * 1.2
				var pdir := (p1 - p0).normalized()
				craft.rotation.y = atan2(-pdir.z, pdir.x)
				var gimbal := patrol.gimbal as Node3D
				if is_instance_valid(gimbal):
					gimbal.rotation.z = sin(ride_seconds * 0.78 + float(patrol.phase) * 6.0) * 0.24
					gimbal.rotation.x = cos(ride_seconds * 0.52 + float(patrol.phase) * 4.0) * 0.14
		for plift: Dictionary in anim.get("pyramid_lifts", []):
			var pod := plift.node as Node3D
			if is_instance_valid(pod):
				var lo: Vector3 = plift.lo
				var hi: Vector3 = plift.hi
				var lu := 0.5 - 0.5 * cos((ride_seconds * float(plift.speed) + float(plift.phase)) * TAU)
				pod.position = lo.lerp(hi, lu)
		for mmat: ShaderMaterial in anim.get("mist_mats", []):
			if is_instance_valid(mmat):
				mmat.set_shader_parameter(&"flow_time", ride_seconds)
		var barge_info: Variant = anim.get("freight_barge", null)
		if barge_info is Dictionary and is_instance_valid(barge_info.get("node")):
			var bnode := barge_info.node as Node3D
			var b0: Vector3 = barge_info.start
			var b1: Vector3 = barge_info.end
			var bu := fposmod(ride_seconds * float(barge_info.speed) + float(barge_info.phase), 1.0)
			bnode.position = b0.lerp(b1, bu) + Vector3.UP * sin(ride_seconds * 0.35) * 1.4
			var bdir := (b1 - b0).normalized()
			bnode.rotation.y = atan2(-bdir.z, bdir.x)
	# Brief crisp electric arc spark when the bogie crosses periodic 5.4m rail joints
	if is_instance_valid(_rail_arc_light) and is_instance_valid(_rail_arc_flare):
		var joint := fposmod(travel + 1.2, 5.4)
		var spark := joint < 0.16 and sin(ride_seconds * 37.0) > -0.15
		_rail_arc_light.light_energy = 12.5 if spark else 0.0
		_rail_arc_flare.visible = spark
		if spark:
			var sc := 0.75 + 0.45 * absf(sin(ride_seconds * 53.0))
			_rail_arc_flare.scale = Vector3.ONE * sc

func advance(distance: float, grade: float, ride_seconds: float, sound_lead_metres: float = 0.0) -> void:
	_traffic.set_time(ride_seconds)
	_update_searchlights(ride_seconds)
	var travel := distance - _distance_at_cut
	_update_dynamic_details(ride_seconds, travel)
	while _next_brace < BRACE_STATIONS.size() and travel + sound_lead_metres >= BRACE_STATIONS[_next_brace]:
		if is_visible_in_tree() and travel <= BRACE_STATIONS[_next_brace] + 0.12:
			brace_approaching.emit(_next_brace)
		_next_brace += 1
	_map.position = _origin + _map.basis * Vector3(0.0, grade * travel, -travel)
	var turn := -travel * Vector2(1.0, grade).length() / WHEEL_RADIUS
	for axle in axles:
		axle.rotation.x = atan(grade) + fposmod(turn, TAU)
	lock_camera()

static func _view_basis() -> Basis:
	return Basis(Vector3.UP,deg_to_rad(YAW))*Basis(Vector3.RIGHT,deg_to_rad(PITCH))

func lock_camera() -> void:
	_camera.global_transform = global_transform * Transform3D(_view_basis(),CAMERA_CITY_POSITION)

func restore_image_filters() -> void:
	if _previous_msaa != null:
		if is_instance_valid(_map):
			_map.level_msaa_3d = _previous_msaa
		_previous_msaa = null
	if is_instance_valid(_finish_surface) and _finish_surface.material == _monitor_material:
		_finish_surface.material = _previous_surface_material
	_finish_surface = null
	_previous_surface_material = null
	if is_instance_valid(_standalone_monitor_layer):
		_standalone_monitor_layer.hide()
		_standalone_monitor_layer.queue_free()
		_standalone_monitor_layer = null
	if _lens_material != null:
		_lens_material.set_shader_parameter(&"base_enabled",_lens_base_enabled)
		if _lens_vignette_before != null:
			_lens_material.set_shader_parameter(&"vignette_strength", _lens_vignette_before)
			_lens_vignette_before = null
		_lens_material = null

func _exit_tree() -> void:
	restore_image_filters()

func restore() -> void:
	if not active: return
	restore_image_filters()
	active = false
	hide()
	_traffic.set_time(0.0)
	_deck.set_instance_shader_parameter(&"skyward_exposure", _deck_exposure_before)
	for sprite: Sprite3D in _rider_lighting:
		if is_instance_valid(sprite):
			sprite.set_instance_shader_parameter(&"office_power_cut", _rider_lighting[sprite])
	_rider_lighting.clear()
	for blood: ShaderMaterial in _stain_lighting:
		var original: Array = _stain_lighting[blood]
		blood.set_shader_parameter(&"dark_glow_strength", original[0])
		blood.set_shader_parameter(&"blood_albedo", original[1])
	_stain_lighting.clear()
	_map.position = _origin
	city.top_level = false
	city.transform = Transform3D.IDENTITY
	_camera.transform = _camera_before
	CAMERA_GLOW.set_scene_environment(_camera, _previous_environment)
	_camera.far = _previous_far
	_camera.fov = _previous_fov
	_camera.attributes = _previous_attributes
	_previous_attributes = null
	for node in _hidden_nodes:
		if is_instance_valid(node): node.show()
	_hidden_nodes.clear()
	if is_instance_valid(_indoor_optics): _indoor_optics.set_process(_optics_was_processing)
	_indoor_optics = null
	if is_instance_valid(_indoor_dust): _indoor_dust.set_enabled(true)
	_indoor_dust = null
	_camera = null
	_map = null

