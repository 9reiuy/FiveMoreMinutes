extends RefCounted
## Local basement art/lighting. No office dressing or global source changes.
const CONCRETE = preload("res://shaders/dream3d/maintenance_concrete.gdshader")
const NORMALS := preload("res://scripts/dream/surface_normals.gd")
const REFLECTION_ENV := preload("res://scripts/dream/surface_reflection_env.gd")

static func concrete(floor_surface: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader=CONCRETE
	material.set_shader_parameter("floor_surface",floor_surface)
	material.set_shader_parameter("concrete_colour",Color("555d60") if floor_surface else Color("697070"))
	material.set_shader_parameter("wetness",.85 if floor_surface else .36)
	material.set_shader_parameter("wear_amount",.48 if floor_surface else .36)
	material.set_shader_parameter("use_concrete_maps",true)
	material.set_shader_parameter("concrete_normal",NORMALS.STONE)
	material.set_shader_parameter("concrete_roughness",NORMALS.STONE_ROUGH)
	material.set_shader_parameter("map_normal_strength",.58 if floor_surface else .64)
	return material

static func wall_top_black() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name="Top_Black"
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color=Color.BLACK
	material.roughness=1.0;material.metallic_specular=0.0
	return material

static func metal(colour: Color, roughness: float=.5, micro_relief := true) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color=colour
	var bare := roughness <= .46
	var satin := roughness <= .68
	material.roughness = clampf(roughness * (.88 if bare else .96), .20, .92)
	material.metallic = .64 if bare else (.34 if satin else .24)
	material.metallic_specular = .55 if bare else (.42 if satin else .30)
	if not bare and satin and micro_relief:
		material.clearcoat_enabled = true
		material.clearcoat = .14
		material.clearcoat_roughness = .42
	material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	if micro_relief:
		var src: Texture2D = NORMALS.BRUSHED_STEEL if bare else NORMALS.PAINTED_METAL
		NORMALS.apply_plain(material, src, .56 if bare else .50, true)
	return material

static func rubber(colour: Color, roughness: float=.88) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	material.metallic = 0.0
	material.metallic_specular = .14
	NORMALS.apply_plain(material, NORMALS.STONE, .38, true)
	return material

static func porcelain(colour: Color, roughness: float=.24) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	material.metallic = 0.0
	material.metallic_specular = .50
	material.clearcoat_enabled = true
	material.clearcoat = .52
	material.clearcoat_roughness = .16
	NORMALS.apply_plain(material, NORMALS.PLASTER, .14, false)
	return material

static func fabric(colour: Color, roughness: float=.94) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	material.metallic = 0.0
	material.metallic_specular = .08
	NORMALS.apply_plain(material, NORMALS.FABRIC, .46, true)
	return material

static func box(parent: Node3D, title: String, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new();node.name=title
	var mesh := BoxMesh.new();mesh.size=size;node.mesh=mesh
	node.position=at;node.material_override=material;parent.add_child(node)
	return node

static func cylinder(parent: Node3D, title: String, radius: float, height: float, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new();node.name=title
	var mesh := CylinderMesh.new();mesh.top_radius=radius;mesh.bottom_radius=radius
	mesh.height=height;mesh.radial_segments=10;mesh.rings=1
	node.mesh=mesh;node.position=at;node.material_override=material;parent.add_child(node)
	return node

static func pipe(parent: Node3D, a: Vector3, b: Vector3, radius: float, material: Material) -> void:
	var delta := b-a
	if delta.length()<.001:return
	var node := cylinder(parent,"ServicePipe",radius,delta.length(),(a+b)*.5,material)
	var axis := Vector3.UP.cross(delta.normalized())
	if axis.length()>.001:node.quaternion=Quaternion(axis.normalized(),acos(clampf(Vector3.UP.dot(delta.normalized()),-1,1)))

static func configure_environment(world: Node3D) -> void:
	const ATMO := preload("res://scripts/dream/scene_atmosphere_fx.gd")
	var environment: Environment=world.get_node("Lighting/WorldEnvironment").environment.duplicate()
	environment.background_mode=Environment.BG_COLOR;environment.background_color=Color("020508")
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color=Color("7897aa");environment.ambient_light_energy=.070
	environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	environment.ssr_enabled=true;environment.ssao_enabled=true
	environment.ssao_radius=.55;environment.ssao_intensity=.88
	environment.glow_enabled=true;environment.glow_intensity=.25;environment.glow_bloom=.08
	REFLECTION_ENV.apply(environment, "industrial")
	ATMO.enable_ssil(environment, 1.9, 0.58, 0.88)
	world.get_node("Lighting/WorldEnvironment").environment=environment

static func cold_fixture(parent: Node3D, title: String, at: Vector3, index: int, yaw: float=0.0, facing_side: float=1.0) -> Node3D:
	var steel := metal(Color("29393f"))
	var tube := metal(Color("91d9ed"), .38, false)
	tube.emission_enabled=true;tube.emission=Color("74bedb");tube.emission_energy_multiplier=1.6
	var fixture := Node3D.new();fixture.name=title;fixture.position=at;fixture.rotation.y=yaw
	parent.add_child(fixture)
	box(fixture,"LampHousing",Vector3(1.1,.17,.26),Vector3.ZERO,steel)
	var diffuser := box(fixture,"ColdTube",Vector3(.88,.055,.12),Vector3(0,-.1,.05),tube)
	var light := OmniLight3D.new();light.name="ColdPool"
	light.position=Vector3(0,-.32,.35*facing_side)
	light.light_color=Color("92bddb") if index%2==0 else Color("76b9d3")
	light.light_energy=2.7 if index in [0,4] else 1.9
	light.omni_range=7.0 if index in [0,4] else 5.5
	light.omni_attenuation=1.35;light.light_specular=1.0
	light.light_cull_mask=15;light.shadow_caster_mask=15
	light.shadow_enabled=true;light.shadow_bias=.03;light.shadow_normal_bias=.32
	fixture.add_child(light)
	preload("res://scripts/dream/office_light_optics.gd").mark_ceiling_fixture(fixture, light, [diffuser])
	return fixture

static func build_lighting(world: Node3D) -> void:
	const ATMO := preload("res://scripts/dream/scene_atmosphere_fx.gd")
	configure_environment(world)
	var anchors := [Vector3(3.8,2.6,2.5),Vector3(14,2.35,2.45),Vector3(19,2.2,8.6),Vector3(24,2.35,2.45),Vector3(34.6,2.6,2.7)]
	for index in anchors.size():cold_fixture(world.ceiling_light_root,"ColdFixture_%02d" % index,anchors[index],index,0.0,-1.0 if index==2 else 1.0)
	var atmo := Node3D.new()
	atmo.name = "MaintenanceAtmosphere"
	atmo.set_meta(&"independent_scene_lights", true)
	world.ceiling_light_root.add_child(atmo)
	# Low-lying damp corridor air mist & cool overhead volumetric scatter pools.
	for x_mid: float in [6.0, 18.5, 31.5]:
		ATMO.add_fog_volume(atmo, StringName("CorridorMist_%d" % int(x_mid)),
			Vector3(x_mid, 1.05, 5.2), Vector3(13.0, 2.1, 8.0), 0.036,
			Color(0.76, 0.90, 0.96), 1, -0.52, Vector3.ZERO, Vector3(0.24, 0.24, 0.24), 0.10)
	for idx: int in [0, 1, 4]:
		var a: Vector3 = anchors[idx]
		ATMO.add_accent_light(atmo, StringName("MistScatter_%d" % idx),
			a + Vector3(0.0, -0.45, 0.55), Color("86c6dc"), 0.20, 6.5, 1.4, 9.5)
	# Practical 10% warm amber / crimson industrial accents at service junctions.
	ATMO.add_accent_light(atmo, &"ServiceAmberEntry", Vector3(2.8, 1.80, 2.55),
		Color("ff9e4a"), 0.68, 3.4, 1.65, 2.2)
	ATMO.add_accent_light(atmo, &"ServiceCrimsonValve", Vector3(18.8, 1.85, 2.60),
		Color("e84a3c"), 0.60, 3.0, 1.65, 2.0)
	ATMO.add_accent_light(atmo, &"ServiceAmberExit", Vector3(34.6, 1.85, 2.75),
		Color("ffaa52"), 0.72, 3.6, 1.60, 2.4)
	ATMO.add_lit_dust_volume(atmo, &"MaintenanceAirDust", Vector3(18.5, 1.25, 5.2),
		Vector3(34.0, 2.0, 6.8), 64, Color(0.84, 0.93, 0.98), 701, 0.88, 0.18)
	# Sparse slow steam wisps venting from the west pump manifold & mid-corridor drain.
	ATMO.add_steam_plume(atmo, &"PipeJointSteamWest", Vector3(3.5, 0.72, 1.48),
		Vector2(0.95, 0.65), 1.25, 14, Color(0.86, 0.94, 0.98, 0.22), 0.24, 0.54, 0.16, 3203)
	ATMO.add_steam_plume(atmo, &"PipeJointSteamMid", Vector3(18.6, 0.35, 3.85),
		Vector2(0.75, 0.55), 1.45, 12, Color(0.86, 0.94, 0.98, 0.18), 0.22, 0.52, 0.16, 3221)
	# Gentle low-frequency ballast breathing on 2 mid-corridor tubes (no strobe).
	var breath_specs: Array = []
	for idx_spec in [[1, 0.055, 0.64, 0.4], [3, 0.060, 0.82, 2.3]]:
		var light := world.ceiling_light_root.get_node_or_null("ColdFixture_%02d/ColdPool" % idx_spec[0]) as Light3D
		if light != null:
			breath_specs.append({"light": light, "amp": idx_spec[1], "freq": idx_spec[2], "phase": idx_spec[3]})
	if not breath_specs.is_empty():
		ATMO.add_light_breather(atmo, breath_specs)

static func build_services(world: Node3D) -> void:
	var root := Node3D.new();root.name="MaintenanceServices";world.floor_root.add_child(root)
	var steel := metal(Color("40515a"),.45)
	var dark := metal(Color("1f2c31"),.6)
	var band := metal(Color("747f81"),.4)
	# The mains follow the rear wall contour, leaving all three alcoves free.
	var contour: Array=preload("res://scripts/levels/prologue/level_01/maintenance_layout.gd").WEST
	for lane in 2:
		for index in range(contour.size()-1):
			var a: Vector2=preload("res://scripts/levels/prologue/level_01/maintenance_layout.gd").horizontal(contour[index])
			var b: Vector2=preload("res://scripts/levels/prologue/level_01/maintenance_layout.gd").horizontal(contour[index+1])
			pipe(root,Vector3(a.x,2.02+lane*.3,a.y+.14),Vector3(b.x,2.02+lane*.3,b.y+.14),.105 if lane==0 else .065,steel)
	for x in range(1,38,3):
		var y := -.35 if x<8 or x>30 else 3.58
		if x in [13,25]:continue
		box(root,"PipeClamp",Vector3(.08,.65,.09),Vector3(x,2.1,y),band)
	# Recessed drainage strip at the lane edge; the slots are visual, not holes.
	box(root,"DrainBed",Vector3(17,.018,.24),Vector3(19,.016,7.25),dark)
	for index in range(68):
		box(root,"DrainRib",Vector3(.055,.012,.25),Vector3(10.65+index*.25,.03,7.25),steel)
	# Wall-base service conduits grouped beside the two equipment bays.
	for x in [1.2,6.8,31.0,36.7]:
		pipe(root,Vector3(x,.18,-.24),Vector3(x,2.1,-.24),.08,dark)
		cylinder(root,"ValveBody",.13,.12,Vector3(x,.95,-.12),steel).rotation.x=PI*.5
		box(root,"ValveHandle",Vector3(.34,.045,.05),Vector3(x,.95,-.03),band)

static func prop_specs() -> Array:
	return [
		{"kind":"pump","room":0,"at":Vector2(3.5,1.4),"size":Vector3(2.4,1.05,1.35)},
		{"kind":"case","room":0,"at":Vector2(5.1,9.8),"size":Vector3(1.65,.72,1.0)},
		{"kind":"switchgear","room":2,"at":Vector2(35.8,1.1),"size":Vector3(1.45,1.9,1.0)},
		{"kind":"pump","room":2,"at":Vector2(31.7,1.5),"size":Vector3(1.9,1.15,1.3)},
		{"kind":"generator","room":2,"at":Vector2(32.0,9.7),"size":Vector3(2.4,1.3,1.4)},
		{"kind":"case","room":2,"at":Vector2(34.0,9.9),"size":Vector3(1.15,.62,.85)}]

static func prop_visual(kind: String, size: Vector3) -> Node3D:
	var root := Node3D.new();root.name="Maintenance_"+kind
	var body := metal(Color("3b5056"),.5)
	var black := metal(Color("15252b"),.68)
	var edge := metal(Color("6d797b"),.42)
	var stripe := metal(Color("9c8f57"),.7)
	box(root,"Footing",Vector3(size.x,.12,size.z),Vector3(0,.06,0),black)
	if kind=="pump":
		box(root,"PumpSkid",Vector3(size.x,.14,size.z),Vector3(0,.17,0),edge)
		for direction in [-1.0,1.0]:
			var motor := cylinder(root,"Motor",size.z*.23,size.x*.66,Vector3(0,size.y*.5,direction*size.z*.26),body)
			motor.rotation.z=PI*.5
			pipe(root,Vector3(-size.x*.38,size.y*.5,direction*size.z*.26),Vector3(-size.x*.38,size.y*.92,direction*size.z*.26),.075,edge)
		box(root,"TopServicePlate",Vector3(size.x*.5,.08,size.z*.65),Vector3(0,size.y*.88,0),body)
	elif kind=="generator":
		box(root,"GeneratorCase",Vector3(size.x*.95,size.y*.78,size.z*.9),Vector3(0,size.y*.5,0),body)
		for index in 9:
			box(root,"TopVent",Vector3(size.x*.72,.025,.045),Vector3(0,size.y*.9,-size.z*.3+index*size.z*.075),black)
		box(root,"ControlPanel",Vector3(size.x*.23,size.y*.4,.04),Vector3(size.x*.25,size.y*.53,size.z*.46),edge)
	elif kind=="switchgear":
		box(root,"ElectricalEnclosure",Vector3(size.x,size.y*.9,size.z),Vector3(0,size.y*.52,0),body)
		box(root,"DoorPanel",Vector3(size.x*.86,size.y*.77,.035),Vector3(0,size.y*.52,size.z*.51),edge)
		box(root,"RecessedBreaker",Vector3(size.x*.58,size.y*.25,.055),Vector3(0,size.y*.63,size.z*.54),black)
		for index in 4:box(root,"BreakerSwitch",Vector3(.09,.13,.035),Vector3(-.25+index*.17,size.y*.64,size.z*.59),stripe)
		box(root,"TopCap",Vector3(size.x*1.04,.08,size.z*1.04),Vector3(0,size.y,0),black)
	else:
		box(root,"ToolCase",Vector3(size.x,size.y*.8,size.z),Vector3(0,size.y*.48,0),body)
		box(root,"Lid",Vector3(size.x*1.02,.12,size.z*1.02),Vector3(0,size.y*.9,0),edge)
		for direction in [-1.0,1.0]:
			box(root,"Latches",Vector3(.12,.2,.06),Vector3(direction*size.x*.32,size.y*.67,size.z*.52),stripe)
		box(root,"Handle",Vector3(size.x*.3,.08,.14),Vector3(0,size.y+.02,0),black)
	return root
