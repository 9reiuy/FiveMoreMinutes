extends RefCounted

const ATMO := preload("res://scripts/dream/scene_atmosphere_fx.gd")
const REFLECTION := preload("res://scripts/dream/surface_reflection_env.gd")
const LAMP_HEAD := Vector3(0.35, 3.78, -0.66)


static func build(parent: Node3D, kit: RefCounted) -> void:
	_make_environment(parent)
	_build_surgical_lamp(parent, kit)
	_build_preparation_light(parent, kit)
	_build_surgical_key(parent)
	ATMO.add_fog_volume(parent, &"SurgicalLightMist", Vector3(0.47, 2.26, -0.25), Vector3(1.93, 2.84, 1.97), 0.074, Color(0.83, 0.85, 0.91), 0, 0.26, Vector3.ZERO, Vector3(0.35, 0.10, 0.33), 0.064)
	ATMO.add_lit_dust_volume(parent, &"LightMotes", Vector3(0.47, 2.51, -0.29), Vector3(1.55, 1.52, 1.19), 21, Color(0.85, 0.89, 0.95), 884, 0.020, 0.093)


static func _make_environment(parent: Node3D) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("030407")
	environment.ambient_light_color = Color("6d7380")
	environment.ambient_light_energy = 0.034
	environment.ambient_light_sky_contribution = 0.0
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.13
	environment.tonemap_white = 3.5
	REFLECTION.apply(environment, "industrial")
	var reflection_sky := environment.sky.duplicate() as Sky
	var reflection_material := reflection_sky.sky_material.duplicate() as ProceduralSkyMaterial
	reflection_material.energy_multiplier = 0.14
	reflection_sky.sky_material = reflection_material
	environment.sky = reflection_sky
	environment.ssao_enabled = true
	environment.ssao_radius = 1.04
	environment.ssao_intensity = 1.58
	environment.ssao_sharpness = 0.84
	environment.ssao_light_affect = 0.20
	ATMO.enable_ssil(environment, 0.83, 0.16, 0.88)
	environment.ssr_enabled = true
	environment.ssr_max_steps = 52
	environment.ssr_fade_in = 0.10
	environment.ssr_fade_out = 0.89
	environment.ssr_depth_tolerance = 0.22
	environment.glow_enabled = true
	environment.glow_intensity = 0.28
	environment.glow_strength = 0.86
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 1.24
	environment.glow_hdr_scale = 1.17
	ATMO.enable_local_volumetric_fog(environment, 0.22, 24.0)
	var world_environment := WorldEnvironment.new()
	world_environment.name = "OperatingRoomEnvironment"
	world_environment.environment = environment
	parent.add_child(world_environment)


static func _build_surgical_key(parent: Node3D) -> void:
	var at := LAMP_HEAD + Vector3(0.14, -0.34, 0.27)
	var focus := Vector3(0.47, 0.48, -0.24)
	var spot := SpotLight3D.new()
	spot.name = "SurgicalKey"
	spot.transform = Transform3D(Basis.looking_at(focus - at, Vector3.UP), at)
	spot.light_color = Color(0.85, 0.87, 0.94)
	spot.light_energy = 6.65
	spot.light_specular = 0.49
	spot.spot_angle = 30.0
	spot.spot_range = 4.80
	spot.spot_attenuation = 1.09
	spot.spot_angle_attenuation = 0.72
	spot.light_volumetric_fog_energy = 2.23
	spot.shadow_enabled = true
	spot.shadow_bias = 0.018
	spot.shadow_normal_bias = 0.055
	spot.light_size = 0.19
	spot.shadow_blur = 1.12
	parent.add_child(spot)


static func _build_preparation_light(parent: Node3D, kit: RefCounted) -> void:
	var lamp: Node3D = kit.group(parent, "ShieldedPreparationLight", Vector3(-2.63, 3.61, -1.43))
	kit.box(lamp, "Hood", Vector3(0.79, 0.137, 0.33), Vector3.ZERO, &"dark_metal", 0.026)
	kit.box(lamp, "RecessedDiffuser", Vector3(0.61, 0.016, 0.145), Vector3(0, -0.067, -0.04), &"off_white", 0.005)
	kit.box(lamp, "FrontBaffle", Vector3(0.75, 0.106, 0.050), Vector3(0, -0.063, 0.147), &"dark_metal", 0.012)
	for x: float in [-0.27, 0.27]:
		kit.beam(lamp, "SuspensionRod", Vector3(x, 0.043, 0), Vector3(x, 0.628, 0), 0.027, &"metal")
	preload("res://scripts/dream/ceiling_fixture_visibility.gd").register_visuals(lamp)


static func _build_surgical_lamp(parent: Node3D, kit: RefCounted) -> void:
	var boom: Node3D = kit.group(parent, "OverheadSurgicalBoom", Vector3.ZERO)
	kit.box(boom, "CeilingCoupler", Vector3(0.78, 0.21, 0.57), Vector3(0.82, 4.015, -2.61), &"dark_metal", 0.042)
	kit.cylinder(boom, "CouplerTurntable", 0.18, 0.18, Vector3(0.82, 3.85, -2.61), &"steel", 12)
	kit.cylinder(boom, "BearingCollar", 0.227, 0.080, Vector3(0.82, 3.77, -2.61), &"dark_metal", 12)
	kit.box(boom, "PrimaryArm", Vector3(0.26, 0.17, 1.46), Vector3(0.82, 3.77, -1.96), &"metal", 0.034)
	kit.box(boom, "PrimaryArmCableCover", Vector3(0.14, 0.062, 1.20), Vector3(0.82, 3.88, -1.93), &"dark_metal", 0.014)
	kit.cylinder(boom, "ElbowPin", 0.166, 0.205, Vector3(0.82, 3.77, -1.23), &"dark_metal", 10)
	kit.beam(boom, "CounterbalancedLink", Vector3(0.82, 3.77, -1.27), LAMP_HEAD + Vector3(0, 0.14, 0), 0.104, &"steel")
	kit.cylinder(boom, "HeadJoint", 0.149, 0.145, LAMP_HEAD + Vector3(0, 0.13, 0), &"dark_metal", 12)
	var lamp: Node3D = kit.group(boom, "LampOptics", LAMP_HEAD, Vector3(-30, 0, 6))
	kit.cylinder(lamp, "OctagonalLampHub", 0.38, 0.18, Vector3.ZERO, &"dark_metal", 10)
	kit.cylinder(lamp, "LampHubInlay", 0.27, 0.060, Vector3(0, -0.098, 0), &"steel", 12)
	var lens_material := StandardMaterial3D.new()
	lens_material.albedo_color = Color(0.75, 0.79, 0.86)
	lens_material.roughness = 0.42
	lens_material.metallic_specular = 0.35
	lens_material.emission_enabled = true
	lens_material.emission = Color(0.83, 0.88, 0.96)
	lens_material.emission_energy_multiplier = 2.20
	var peripheral_lens := lens_material.duplicate() as StandardMaterial3D
	peripheral_lens.emission_energy_multiplier = 0.52
	var idle_lens := lens_material.duplicate() as StandardMaterial3D
	idle_lens.emission_energy_multiplier = 0.16
	var center_lens: MeshInstance3D = kit.cylinder(lamp, "SurgicalDiffuser", 0.24, 0.022, Vector3(0, -0.134, 0), &"off_white", 16)
	center_lens.material_override = lens_material
	center_lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for index in 5:
		var theta := TAU * float(index) / 5.0 + 0.32
		var arm := Vector3(cos(theta) * 0.56, 0.02, sin(theta) * 0.48)
		var seam := Vector3(arm.x, -0.085, arm.z)
		kit.beam(lamp, "RadialLampSupport", Vector3(0, 0.03, 0), arm, 0.086, &"dark_metal")
		kit.cylinder(lamp, "LensGuard", 0.230, 0.17, seam, &"dark_metal", 10)
		kit.cylinder(lamp, "AnodizedLensRim", 0.194, 0.040, seam + Vector3(0, -0.086, 0), &"steel", 12)
		var lens: MeshInstance3D = kit.cylinder(lamp, "EtchedFrostedLens", 0.162, 0.019, seam + Vector3(0, -0.109, 0), &"off_white", 12)
		lens.material_override = peripheral_lens if index in [0, 2, 3] else idle_lens
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var brow := Vector3(cos(theta) * 0.725, -0.12, sin(theta) * 0.63)
		kit.box(lamp, "SegmentedLightShield", Vector3(0.33, 0.105, 0.088), brow, &"dark_metal", 0.024, Vector3(0, 90 - rad_to_deg(theta), 0))
	kit.cylinder(lamp, "SterileHandle", 0.047, 0.20, Vector3(0, -0.18, 0), &"off_white", 10)
	kit.cylinder(lamp, "HandleTip", 0.064, 0.051, Vector3(0, -0.29, 0), &"rubber", 10)
	preload("res://scripts/dream/ceiling_fixture_visibility.gd").register_visuals(boom)
