extends RefCounted

const MIST := preload("res://shaders/preview/taxi_canyon_fog.gdshader")
const ADVERT := preload("res://shaders/preview/taxi_advert_surface.gdshader")
const PICTURE := preload("res://scripts/levels/chapter_01/air_chase/chase_display.gdshader")

var daytime := false
var night_environment: Environment
var day_environment: Environment
var night_rig: Node3D
var day_rig: Node3D
var fixtures: Array[Light3D] = []
var emitters: Dictionary[StandardMaterial3D, float] = {}
var adverts: Dictionary[ShaderMaterial, float] = {}
var window_materials: Array[ShaderMaterial] = []

static func environment(in_day := false) -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("b5c8d0") if in_day else Color("252d43")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e0eaf1") if in_day else Color("acbbd6")
	env.ambient_light_energy = .58 if in_day else .205
	preload("res://scripts/dream/surface_reflection_env.gd").apply(env, "night_city")
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = not in_day
	env.glow_intensity = .97
	env.glow_bloom = .10
	env.glow_hdr_threshold = .88
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE

	env.ssao_enabled = true
	env.ssao_radius = .88
	env.ssao_intensity = 1.46
	env.ssao_detail = .54
	env.ssr_enabled = true
	env.ssr_max_steps = 36
	env.ssr_fade_out = 1.6
	env.ssr_depth_tolerance = .26
	env.ssil_enabled = not in_day
	env.ssil_radius = 2.0
	env.ssil_intensity = .85
	env.ssil_sharpness = .96
	env.ssil_normal_rejection = .90

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("a7b4ba") if in_day else Color("647aa4")
	env.fog_light_energy = .67 if in_day else .43
	env.fog_depth_begin = 31.0 if in_day else 23.0
	env.fog_depth_end = 129.0 if in_day else 112.0
	env.fog_depth_curve = 1.48

	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = .0021
	env.volumetric_fog_albedo = Color("cedadb") if in_day else Color("b1bedf")
	env.volumetric_fog_ambient_inject = .24 if in_day else .32
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_anisotropy = .36
	env.volumetric_fog_length = 68.0
	env.volumetric_fog_detail_spread = 1.48
	env.volumetric_fog_temporal_reprojection_amount = .86
	return env

func build(host: Node3D, finishes: Dictionary, skyline: ShaderMaterial,
		west: float, east: float, edge_view: float) -> void:
	for child in host.find_children("*","Light3D",true,false):
		var fixture := child as Light3D
		if fixture.visible:
			fixtures.append(fixture)
	for finish: Material in finishes.values():
		var surface := finish as StandardMaterial3D
		if surface and surface.emission_enabled:
			emitters[surface] = surface.emission_energy_multiplier
		var sign := finish as ShaderMaterial
		if sign and (sign.shader==ADVERT or sign.shader==PICTURE):
			adverts[sign] = sign.get_shader_parameter("backlight")
	window_materials = [finishes.room_glass as ShaderMaterial, skyline]
	night_environment = environment()
	night_environment.background_color = Color("202331")
	night_environment.ambient_light_color = Color("b4bac9")
	night_environment.ambient_light_energy = .185
	night_environment.fog_light_color = Color("536079")
	night_environment.fog_light_energy = .37
	night_environment.fog_depth_begin = 25.0
	night_environment.fog_depth_end = 122.0
	night_environment.volumetric_fog_ambient_inject = .27
	day_environment = environment(true)
	var center := (west+east)*.5
	var span := east-west+(edge_view+44.0)*2.0
	var cycle := Vector2(west,east-west)
	night_rig = _build_night(host,center,span,cycle)
	day_rig = _build_day(host,center,span,cycle)

func switch_time() -> Environment:
	daytime = not daytime
	night_rig.visible = not daytime
	day_rig.visible = daytime
	for fixture in fixtures:
		fixture.visible = not daytime
	for emitter in emitters:
		emitter.emission_energy_multiplier = emitters[emitter]*(.075 if daytime else 1.0)
	for advert in adverts:
		advert.set_shader_parameter("backlight",adverts[advert]*(.17 if daytime else 1.0))
	for material in window_materials:
		material.set_shader_parameter("daylight",1.0 if daytime else 0.0)
	return day_environment if daytime else night_environment

static func _build_night(host: Node3D, mid: float, span: float, cycle: Vector2) -> Node3D:
	var rig := Node3D.new()
	rig.name = "NightLighting"
	host.add_child(rig)
	var moon := DirectionalLight3D.new()
	moon.name = "CoolKey"
	moon.rotation_degrees = Vector3(-49.0,-32.0,0.0)
	moon.light_color = Color("a4bce7")
	moon.light_energy = .36
	moon.light_volumetric_fog_energy = .57
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 47.0
	rig.add_child(moon)

	add_night_canyon_haze(rig,Transform3D(Basis.IDENTITY,Vector3(mid,0,0)),span,1.0,.88,cycle)

	# Air drifting from the alleys feathers into the canyon mist near the bridges.
	_fog(rig,"EastAlleyMist",Vector3(50.0,-5.9,-1.9),Vector3(24.8,15.6,13.4),
		.075,Color("b3c6df"),Color("344554"),Vector3(.35,.45,.42),.62)
	_fog(rig,"MarketAlleyMist",Vector3(-10.8,-8.2,-3.4),Vector3(30.0,17.7,13.8),
		.083,Color("bac7df"),Color("383f58"),Vector3(.37,.45,.43),.62)
	_fog(rig,"OldPortAlleyMist",Vector3(-44.8,-6.5,-1.9),Vector3(26.2,16.8,13.2),
		.073,Color("c1becf"),Color("3e384d"),Vector3(.35,.47,.41),.62)
	_fog(rig,"DepotAlleyMist",Vector3(-101.8,-7.0,-2.8),Vector3(31.6,17.0,12.7),
		.080,Color("aebed3"),Color("323f56"),Vector3(.38,.46,.42),.62)
	_fog(rig,"TerminalAlleyMist",Vector3(-157.0,-8.2,2.5),Vector3(30.0,17.6,12.2),
		.078,Color("babed8"),Color("35445b"),Vector3(.36,.44,.42),.62)

	# Light sources are mounted just outside the existing signs or service facades.
	_wash(rig,"LumenSpill",Vector3(48.6,1.54,-4.39),Vector3(43.5,-7.1,3.5),
		Color("ff8966"),4.4,16.3,20.0,6.8,true)
	_wash(rig,"OpticsSpill",Vector3(60.25,-7.82,-4.64),Vector3(59.3,-15.9,-6.92),
		Color("6fbaff"),5.8,14.4,36.0,.88)
	_wash(rig,"CoolantSpill",Vector3(33.75,-7.63,-4.71),Vector3(32.2,-15.25,-7.38),
		Color("ffba72"),3.9,13.3,35.0,.67)
	_wash(rig,"MarketMarkerSpill",Vector3(-14.67,-.23,-5.46),Vector3(-2.4,-7.8,2.7),
		Color("90bbf5"),4.4,17.8,18.0,9.5,true)
	_wash(rig,"MarketLanternSpill",Vector3(18.72,-3.01,-5.78),Vector3(17.6,-10.2,-6.76),
		Color("f8a16a"),4.9,12.4,33.0,.62)
	_wash(rig,"CanteenRedSpill",Vector3(-44.89,1.95,-4.30),Vector3(-41.2,-8.9,4.15),
		Color("ff6154"),5.6,18.1,21.0,7.4,true)
	_wash(rig,"OldPortBlueFill",Vector3(-56.2,-8.62,5.41),Vector3(-53.2,-19.38,-1.80),
		Color("779de9"),7.4,19.4,34.0,2.15)
	_wash(rig,"DepotCinemaSpill",Vector3(-95.68,-7.54,-5.51),Vector3(-97.04,-14.23,-6.98),
		Color("ff7957"),5.3,12.3,37.0,.80)
	_wash(rig,"WestOpticsSpill",Vector3(-148.44,-9.72,-5.06),Vector3(-150.4,-16.95,-7.47),
		Color("79bfff"),6.5,15.1,38.0,.92)
	_wash(rig,"TerminalVioletFill",Vector3(-166.62,-8.2,5.33),Vector3(-164.4,-21.6,-1.97),
		Color("a28be6"),7.2,20.3,34.0,2.25)
	return rig

static func add_night_canyon_haze(host: Node3D, frame: Transform3D, span: float,
		width_scale := 1.0, density_scale := 1.0, cycle := Vector2.ZERO) -> void:
	# Density grows from the flight lane to the bottom of the canyon.
	var lane := _fog(host,"FlightLaneHaze",frame*Vector3(0,-2.8,0),Vector3(span,20,19.2*width_scale),
		.010*density_scale,Color("dce4ee"),Color.BLACK,Vector3(.07,.39,.28))
	var depth := _fog(host,"CanyonDepthHaze",frame*Vector3(0,-22.8,-.30*width_scale),Vector3(span,56,19.2*width_scale),
		.137*density_scale,Color("a3b5cf"),Color("2d3a4e"),Vector3(.075,.57,.32),.32,cycle)
	var far_side := _fog(host,"DistantBlueHaze",frame*Vector3(0,-10.7,-36.5*width_scale),Vector3(span+25,67,35.2*width_scale),
		.029*density_scale,Color("8eafe0"),Color("4b658d"),Vector3(.088,.25,.28))
	for layer: FogVolume in [lane,depth,far_side]:
		layer.basis = frame.basis

static func _build_day(host: Node3D, mid: float, span: float, cycle: Vector2) -> Node3D:
	var rig := Node3D.new()
	rig.name = "DayLighting"
	rig.hide()
	host.add_child(rig)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-54.0,32.0,0.0)
	sun.light_color = Color("fff0d7")
	sun.light_energy = 1.55
	sun.light_volumetric_fog_energy = .39
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	rig.add_child(sun)

	_fog(rig,"StreetDayHaze",Vector3(mid,-25.0,-.30),Vector3(span,61.0,19.2),
		.069,Color("cbd5dc"),Color("687980"),Vector3(.075,.57,.32),.32,cycle)
	_fog(rig,"DistanceDayHaze",Vector3(mid,-8.9,-40.0),Vector3(span+25.0,72.0,42.5),
		.024,Color("d6dfe1"),Color("8e9fac"),Vector3(.088,.33,.30))
	return rig

static func _fog(parent: Node3D, label: StringName, at: Vector3, extent: Vector3, concentration: float,
		scattering: Color, glow: Color, feather: Vector3, drift_strength := 0.0, cycle := Vector2.ZERO) -> FogVolume:
	var volume := FogVolume.new()
	volume.name = label
	volume.position = at
	volume.size = extent
	volume.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	var material := ShaderMaterial.new()
	material.shader = MIST
	material.set_shader_parameter("concentration",concentration)
	material.set_shader_parameter("scattering",scattering)
	material.set_shader_parameter("glow",glow)
	material.set_shader_parameter("feather",feather)
	material.set_shader_parameter("drift_strength",drift_strength)
	material.set_shader_parameter("city_loop",cycle)
	volume.material = material
	parent.add_child(volume)
	return volume

static func _wash(parent: Node3D, label: StringName, at: Vector3, target: Vector3, tint: Color, power: float,
		reach: float, cone: float, scattering: float, shadows := false) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.name = label
	light.transform = Transform3D(Basis.looking_at(target-at),at)
	light.light_color = tint
	light.light_energy = power
	light.light_volumetric_fog_energy = scattering
	light.spot_range = reach
	light.spot_angle = cone
	light.spot_attenuation = 1.13
	light.spot_angle_attenuation = .94
	light.shadow_enabled = shadows
	parent.add_child(light)
	return light
