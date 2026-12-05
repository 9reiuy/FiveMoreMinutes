extends RefCounted
## Landmarks on the two sides of the harbour. All dimensions are in city metres.
const ART := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const ARCOLOGY := preload("res://scripts/levels/chapter_01/lift_arcology_scenery.gd")
const LIGHT := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const CLADDING := preload("res://art/h06_lift_exterior/exchange_cladding.gdshader")
const SCANS := preload("res://art/h06_lift_exterior/envelope_surfaces.res")
const ROOM_FACES := preload("res://art/chapter18_air_chase/night_window_rooms.png")
const FIXTURE_HALO := preload("res://shaders/dream3d/office_fixture_optics.gdshader")
const BEACON_FLARE := preload("res://art/h06_lift_exterior/beacon.gdshader")
const LIGHT_WALL := preload("res://art/h06_lift_exterior/harbour_light_wall.gdshader")
const LENS_FACE := preload("res://art/h06_lift_exterior/harbour_lens.gdshader")
const SERVICE_PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
const SHEET_FINISH := preload("res://scripts/levels/chapter_01/air_chase/chase_finishes.gd")
const ROOF_METAL_COLOR := preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_Color.png")
const ROOF_METAL_NORMAL := preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_NormalGL.png")
const ROOF_METAL_ROUGHNESS := preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_Roughness.png")
const LENS_CAPACITY := 25

const PYRAMID_SIZE := Vector3(1360.,850.,730.)

enum Finish { PANEL, CONCRETE, STEEL, BITUMEN, ZINC, ENAMEL }

static func preparation(city: Node3D) -> Array[Callable]:
	return [_western_pyramid.bind(city), _east_exchange.bind(city), _east_commercial_tower.bind(city), _signal_house.bind(city),
		_center_valley_skyline.bind(city), _relay_masts.bind(city), _ridge_offices.bind(city), _bonded_archives.bind(city),
		_grid_dispatch.bind(city), _harbour_hotel.bind(city), _junction_fronts.bind(city), _quayside.bind(city),
		_front_bank.bind(city), _forequay_infill.bind(city), _east_cooling_works.bind(city),
		_harbour_vents.bind(city), _midground_exo_structures.bind(city), _industrial_rooftops_and_lighting.bind(city), _harbour_light.bind(city)]

static func _finish(glass: bool, address: float, occupancy: float = .49, window_type := 0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = CLADDING
	material.set_shader_parameter(&"cladding", SCANS)
	material.set_shader_parameter(&"glazing", glass)
	material.set_shader_parameter(&"address", address)
	material.set_shader_parameter(&"occupancy", occupancy)
	material.set_shader_parameter(&"window_type",window_type)
	return material

static func _street_glass(address: float, occupancy: float, window_type: int = 0) -> ShaderMaterial:
	var material := _finish(true,address,occupancy,window_type)
	material.set_shader_parameter(&"street_frontage",true)
	material.set_shader_parameter(&"room_faces",ROOM_FACES)
	return material

static func _lamp(colour: Color, strength: float) -> ShaderMaterial:
	var material := _finish(false,0.)
	material.set_shader_parameter(&"lamp_colour",colour)
	material.set_shader_parameter(&"lamp_power",strength)
	return material

static func _lens_face(coat: ShaderMaterial, lamp: ShaderMaterial, cores: PackedVector4Array,
		muted_lamp: ShaderMaterial = null, muted_cores := PackedVector4Array()) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = LENS_FACE
	material.set_shader_parameter(&"cladding",SCANS)
	material.set_shader_parameter(&"address",coat.get_shader_parameter(&"address"))
	var tint: Variant = coat.get_shader_parameter(&"finish_tint")
	if tint is Color:
		material.set_shader_parameter(&"finish_tint",tint)
	material.set_shader_parameter(&"enamel",coat.get_shader_parameter(&"finish_type") == Finish.ENAMEL)
	material.set_shader_parameter(&"lamp_colour",lamp.get_shader_parameter(&"lamp_colour"))
	material.set_shader_parameter(&"lamp_power",lamp.get_shader_parameter(&"lamp_power"))
	if muted_lamp != null:
		material.set_shader_parameter(&"muted_colour",muted_lamp.get_shader_parameter(&"lamp_colour"))
		material.set_shader_parameter(&"muted_power",muted_lamp.get_shader_parameter(&"lamp_power"))
	var lenses := cores.duplicate()
	lenses.append_array(muted_cores)
	material.set_shader_parameter(&"bright_count",cores.size())
	material.set_shader_parameter(&"lens_count",lenses.size())
	lenses.resize(LENS_CAPACITY)
	material.set_shader_parameter(&"lenses",lenses)
	return material

static func _solid(address: float, finish: Finish) -> ShaderMaterial:
	var material := _finish(false,address)
	material.set_shader_parameter(&"finish_type", finish)
	return material

static func _maintenance_sheet(tint: Color) -> StandardMaterial3D:
	var surface := SHEET_FINISH._concrete(ROOF_METAL_COLOR,ROOF_METAL_NORMAL,ROOF_METAL_ROUGHNESS,tint,.19,.57)
	surface.roughness = .76
	surface.metallic_specular = .19
	return surface

static func _mesh(parent: Node3D, label: StringName, frame: ART.MeshBuilder, at := Vector3.ZERO, yaw := 0.0) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = frame.bake()
	instance.position = at
	instance.rotation_degrees.y = yaw
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance

# One perimeter is shared by the window floors, their soffits and the fascia.
# UV distance continues around the rounded corners at a fixed window pitch.
class Tower:
	var frame := ART.MeshBuilder.new()
	var last := PackedVector3Array()

	func section(centre: Vector2, size: Vector2, radius: float, height: float, surface: Material) -> void:
		var ring := PackedVector3Array()
		var halves := size * .5
		for corner in 4:
			var angle := float(corner)*PI*.5
			var offsets := Vector2.from_angle(angle+PI*.25).sign()*(halves-Vector2.ONE*radius)
			for step in 5:
				var xz := centre+offsets+Vector2.from_angle(angle+float(step)*PI*.125)*radius
				ring.append(Vector3(xz.x,height,xz.y))
		if last.is_empty():
			_cap(ring,centre,surface,Vector3.DOWN)
		else:
			var u := 0.0
			for index in ring.size():
				var following := (index+1)%ring.size()
				var a := last[index]
				var b := last[following]
				var c := ring[following]
				var d := ring[index]
				var length_m := b.distance_to(a)
				var outward := (d-a).cross(b-a).normalized()
				frame.quad(surface,a,b,c,d,outward,Vector2(u,a.y),Vector2(u+length_m,b.y),
					Vector2(u+length_m,c.y),Vector2(u,d.y))
				u += length_m
		last = ring

	func close(centre: Vector2, material: Material) -> void:
		_cap(last,centre,material,Vector3.UP)

	func _cap(ring: PackedVector3Array, centre: Vector2, material: Material, normal: Vector3) -> void:
		var pivot := Vector3(centre.x,ring[0].y,centre.y)
		for index in ring.size():
			var a := ring[index]
			var b := ring[(index+1)%ring.size()]
			frame._tri(material,pivot,a,b,normal,centre,Vector2(a.x,a.z),Vector2(b.x,b.z))

static func _western_pyramid(city: Node3D) -> void:
	var plateau := city.get_node(^"Arcologies/CivicPlateau") as Node3D
	var dimensions := PYRAMID_SIZE
	plateau.position = Vector3(-448,-134,-1050)
	plateau.rotation_degrees.y = -12.0
	var envelope := plateau.get_node(^"Envelope") as MeshInstance3D
	envelope.transform = Transform3D(Basis.from_scale(dimensions),Vector3.ZERO)
	envelope.mesh = ARCOLOGY._hull()
	var night_skin := ARCOLOGY.ENVELOPE.duplicate() as ShaderMaterial
	night_skin.set_shader_parameter(&"window_power",.58)
	envelope.material_override = night_skin
	envelope.set_instance_shader_parameter(&"arcology_lighting",.088)
	envelope.set_instance_shader_parameter(&"shadow",.20)
	var steel := _solid(23.,Finish.STEEL)
	var pearl := _lamp(Color("b0c5c4"),1.08)
	var jade := _lamp(Color("479c94"),1.05)
	var beacon_red := _lamp(Color("f44a32"),2.75)
	var terrace_amber := _lamp(Color("e6a966"),1.25)
	var frame := ART.MeshBuilder.new()
	for index in ARCOLOGY.PROFILE.size()-1:
		var lo: Vector2 = ARCOLOGY.PROFILE[index]
		var hi: Vector2 = ARCOLOGY.PROFILE[index+1]
		# The eastern arris returns across each occupied setback. The light
		# has a mounting rail and reveals the depth of the corner in profile.
		var lower := Vector3(lo.y*.5*dimensions.x,lo.x*dimensions.y,lo.y*.5*dimensions.z)
		var upper := Vector3(hi.y*.5*dimensions.x,hi.x*dimensions.y,hi.y*.5*dimensions.z)
		var stand := Vector3(.73,0,.68)
		frame.bar(steel,lower+stand*.48,upper+stand*.48,6.1)
		frame.bar(pearl,lower+stand*3.31,upper+stand*3.31,2.72)
		# Dense crisp ruby aviation pinlights studded up the sloped eastern arris & intermediate buttress ribs (Ref 3)
		if hi.x - lo.x > 0.08:
			for step_i in 3:
				var frac := (float(step_i) + 0.5) / 3.0
				var p_arris := lower.lerp(upper, frac) + stand * 4.5
				_pinpoint_star(plateau, p_arris, 14.5, Color("ff4834"), float(index) * 1.1 + float(step_i) * 1.7)
			for rib_f: float in [0.18, 0.34]:
				var r_lo := Vector3(lo.y * dimensions.x * rib_f, lo.x * dimensions.y, lo.y * dimensions.z * 0.5 + 2.8)
				var r_hi := Vector3(hi.y * dimensions.x * rib_f, hi.x * dimensions.y, hi.y * dimensions.z * 0.5 + 2.8)
				frame.bar(steel, r_lo, r_hi, 5.2)
				_pinpoint_star(plateau, r_lo.lerp(r_hi, 0.36) + Vector3.BACK * 3.5, 13.0, Color("ff4a36"), rib_f * 13.0 + float(index))
				_pinpoint_star(plateau, r_lo.lerp(r_hi, 0.72) + Vector3.BACK * 3.5, 12.0, Color("ff4a36"), rib_f * 19.0 + float(index))
		# Red aviation warning beacons & service mast stanchions at every setback corner
		if index > 1 and index % 2 == 0:
			frame.box(steel, upper + stand * 3.8 + Vector3.UP * 2.5, Vector3(3.2, 6.0, 3.2))
			frame.box(beacon_red, upper + stand * 3.8 + Vector3.UP * 6.2, Vector3(2.8, 2.2, 2.8))
		if hi.x-lo.x>.14:
			# The strip sits on a steel chase socketed into the cladding.
			var service_edge := Vector3(-4.4,0,.92)
			var start := lower.lerp(upper,.33)+service_edge
			var finish := lower.lerp(upper,.50)+service_edge
			frame.bar(steel,start,finish,3.8)
			for socket in [start,finish]:
				frame.bar(steel,socket-Vector3.BACK*2.85,socket+Vector3.BACK*2.6,2.3)
			frame.bar(jade,start+Vector3.BACK*2.11,finish+Vector3.BACK*2.11,1.85)
		if hi.x-lo.x>.14:
			var left := Vector3(-upper.x,upper.y,upper.z+.20)
			var right := Vector3(upper.x,upper.y,upper.z+.20)
			for bay in 14:
				var start := float(bay)/14.
				var lamp_mat: Material = terrace_amber if (bay + index) % 3 == 0 else pearl
				frame.bar(lamp_mat,left.lerp(right,start+.009),left.lerp(right,start+.044),.72)
	_mesh(plateau,&"EastArrisAndServiceGalleries",frame)
	_pyramid_inspection_gantry(plateau,dimensions,steel)
	_pyramid_service_projectors(plateau,envelope,dimensions,steel)

static var _pyramid_spear_shader: Shader

static func _get_pyramid_spear_shader() -> Shader:
	if _pyramid_spear_shader == null:
		_pyramid_spear_shader = Shader.new()
		_pyramid_spear_shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform vec3 beam_color : source_color = vec3(0.58, 0.90, 1.0);
uniform float beam_opacity : hint_range(0.0, 1.0) = 0.20;
uniform float beam_length = 175.0;
varying float beam_t;

void vertex() {
	beam_t = clamp((VERTEX.y + beam_length * 0.5) / max(beam_length, 0.001), 0.0, 1.0);
}

void fragment() {
	float fresnel = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.85);
	float near_fade = smoothstep(0.0, 0.035, beam_t);
	float far_fade = pow(1.0 - beam_t, 1.85);
	float core_flare = (1.0 - smoothstep(0.0, 0.14, beam_t)) * 1.45;
	ALBEDO = beam_color * (1.0 + core_flare);
	ALPHA = clamp(fresnel * near_fade * far_fade * beam_opacity, 0.0, 1.0);
}
"""
	return _pyramid_spear_shader

static func _add_pyramid_spear(parent: Node3D, origin: Vector3, axis: Vector3, length_m: float,
		r_near: float, r_far: float, tint: Color, opacity: float) -> void:
	var cyl := CylinderMesh.new()
	cyl.bottom_radius = r_near
	cyl.top_radius = r_far
	cyl.height = length_m
	cyl.radial_segments = 16
	cyl.rings = 4
	cyl.cap_top = false
	cyl.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.shader = _get_pyramid_spear_shader()
	mat.set_shader_parameter(&"beam_color", tint)
	mat.set_shader_parameter(&"beam_opacity", opacity)
	mat.set_shader_parameter(&"beam_length", length_m)
	var cone := MeshInstance3D.new()
	cone.name = &"PyramidUplightSpear"
	cone.mesh = cyl
	cone.material_override = mat
	var up := axis.normalized()
	var ref := Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var side := up.cross(ref).normalized()
	var fwd := side.cross(up).normalized()
	cone.transform = Transform3D(Basis(side, up, fwd), origin + up * (length_m * 0.5))
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(cone, true)

static func _pyramid_service_projectors(plateau: Node3D, envelope: MeshInstance3D,
		dimensions: Vector3, steel: Material) -> void:
	var terrace := ARCOLOGY.PROFILE[5]
	var next := ARCOLOGY.PROFILE[6]
	var wall := terrace.y * dimensions.z * .5
	var height := terrace.x * dimensions.y
	var grade := (next.y - terrace.y) * dimensions.z * .5 / ((next.x - terrace.x) * dimensions.y)
	var housings := ART.MeshBuilder.new()
	var diffuser := _lamp(Color("b6f0f4"), 2.85)
	var access_lights := _lamp(Color("72b4c2"), 1.05)
	var mist := ShaderMaterial.new()
	mist.shader = ARCOLOGY.PROJECTOR_MIST
	var stations := Vector3(319., 365., 418.)
	# A steel service track is bolted to the terrace rim. Its segmented markers
	# and housings carry a razor-sharp Akira / Blade Runner row of upward ice-cyan light spears!
	var rail_z := wall + 16.2
	housings.box(steel,Vector3(355.0,height+.48,rail_z),Vector3(235.,1.16,4.5))
	for x: float in [258.,292.,326.,343.,377.,395.,405.,438.]:
		housings.box(access_lights,Vector3(x,height+.84,rail_z+2.32),Vector3(5.1,.29,.17))
	envelope.set_instance_shader_parameter(&"lower_projectors",Vector4(stations.x,stations.y,stations.z,height+3.0))
	for index in 3:
		var x: float = stations[index]
		var reach: float = [155.,128.,148.][index]
		var power: float = [22.5,16.5,20.0][index]
		var source := Vector3(x,height+3.0,rail_z)
		var axis := Vector3(-.10 + (float(index) - 1.0) * .045, 1., grade-.053).normalized()
		housings.box(steel,source-Vector3.UP*1.35,Vector3(5.95,1.58,4.60))
		housings.box(steel,source-Vector3.UP*.19,Vector3(4.78,1.24,3.45))
		housings.box(diffuser,source+Vector3(0.,.09,1.76),Vector3(3.80,.49,.18))
		var lamp := LIGHT._wash(plateau,&"ServiceProjector",source+axis*.85,source+axis*reach,
			Color("a2e6f6"),power,reach+22.,7.2,3.4)
		lamp.spot_attenuation = .65
		var beam := FogVolume.new()
		beam.name = &"ServiceProjectorMist"
		var down := -axis
		var edge := Vector3.FORWARD.cross(down).normalized()
		beam.transform = Transform3D(Basis(edge,down,edge.cross(down)),source+axis*reach*.5)
		beam.size = Vector3(24.,reach,28.)
		beam.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		beam.material = mist
		plateau.add_child(beam,true)
	# Crisp repeating row of organically varied ice-cyan upward spotlight spears along visible terraces (Refs 2 & 3)
	var spear_specs := [
		[242.0, 148.0, 1.3, 8.8, 0.16, -0.04],
		[278.0, 192.0, 1.6, 11.2, 0.20, -0.07],
		[314.0, 162.0, 1.4, 9.6, 0.17, -0.09],
		[350.0, 206.0, 1.7, 11.8, 0.21, -0.10],
		[386.0, 154.0, 1.3, 9.0, 0.17, -0.11],
		[422.0, 188.0, 1.6, 10.8, 0.20, -0.13],
		[454.0, 142.0, 1.3, 8.4, 0.16, -0.15],
	]
	for sp: Array in spear_specs:
		var sx: float = float(sp[0])
		var src := Vector3(sx, height + 2.6, rail_z)
		var dir := Vector3(float(sp[5]), 1.0, grade - 0.042).normalized()
		housings.box(steel, src - Vector3.UP * 0.9, Vector3(4.4, 1.3, 3.2))
		housings.box(diffuser, src + Vector3(0.0, 0.1, 1.65), Vector3(3.2, 0.45, 0.20))
		_add_pyramid_spear(plateau, src, dir, float(sp[1]), float(sp[2]), float(sp[3]), Color("9ce8f8"), float(sp[4]))
		_pinpoint_star(plateau, src + Vector3(0.0, 0.5, 2.5), 14.0, Color("b4f4ff"), sx * 0.03)
	# Mid-slope secondary inspection gallery spear row visible in the upper-left frame (Ref 2)
	var mid_p: Vector2 = ARCOLOGY.PROFILE[5].lerp(ARCOLOGY.PROFILE[6], 0.49)
	var m_wall := mid_p.y * dimensions.z * 0.5 + 8.5
	var m_h := mid_p.x * dimensions.y
	for mx: float in [210.0, 258.0, 306.0, 348.0]:
		var msrc := Vector3(mx, m_h + 1.5, m_wall)
		var mdir := Vector3(-0.08 - (mx - 275.0) * 0.0004, 1.0, grade - 0.032).normalized()
		housings.box(diffuser, msrc + Vector3(0.0, 0.1, 1.2), Vector3(2.8, 0.42, 0.22))
		_add_pyramid_spear(plateau, msrc, mdir, 118.0, 1.15, 7.6, Color("a4ecfa"), 0.155)
		_pinpoint_star(plateau, msrc + Vector3(0.0, 0.4, 2.2), 11.5, Color("b8f4ff"), mx * 0.04)
	var upper_t := ARCOLOGY.PROFILE[8]
	var upper_n := ARCOLOGY.PROFILE[9]
	var u_wall := upper_t.y * dimensions.z * 0.5 + 11.0
	var u_h := upper_t.x * dimensions.y
	var u_grade := (upper_n.y - upper_t.y) * dimensions.z * 0.5 / ((upper_n.x - upper_t.x) * dimensions.y)
	for ux: float in [155., 198., 242., 284.]:
		var usrc := Vector3(ux, u_h + 2.0, u_wall)
		var udir := Vector3(-0.06, 1.0, u_grade - 0.035).normalized()
		housings.box(diffuser, usrc + Vector3(0.0, 0.1, 1.2), Vector3(2.8, 0.42, 0.22))
		_add_pyramid_spear(plateau, usrc, udir, 145.0, 1.3, 8.8, Color("a6ecfa"), 0.17)
	# Ref 4 monumental vertical skyward summit beacon pillar punching straight into the low overcast clouds!
	var summit_src := Vector3(215.0, u_h + 6.0, u_wall - 18.0)
	_add_pyramid_spear(plateau, summit_src, Vector3(-0.04, 1.0, 0.02), 520.0, 5.5, 42.0, Color("9ce8f8"), 0.15)
	_add_pyramid_spear(plateau, summit_src, Vector3(-0.04, 1.0, 0.02), 460.0, 2.2, 14.0, Color("d8f8ff"), 0.20)
	_pinpoint_star(plateau, summit_src + Vector3(0.0, 6.0, 4.0), 28.0, Color("d2f6ff"), 0.4)
	_mesh(plateau,&"ServiceTerraceProjectors",housings)

static func _pyramid_inspection_gantry(plateau: Node3D, dimensions: Vector3, steel: Material) -> void:
	# The front wall is raked. Lower bearings reach deeper into the hull
	# than the gallery and its post sockets.
	var slope: Vector2 = ARCOLOGY.PROFILE[5].lerp(ARCOLOGY.PROFILE[6],.56)
	var at := Vector3(slope.y*dimensions.x*.34,slope.x*dimensions.y,slope.y*dimensions.z*.5)
	var frame := ART.MeshBuilder.new()
	var glass := _lamp(Color("459b9d"),.86)
	var tube := _lamp(Color("b6e9de"),1.84)
	frame.box(steel,at+Vector3(0.,-.40,1.76),Vector3(46.0,8.7,10.4))
	frame.box(steel,at+Vector3(0.,4.04,2.30),Vector3(47.4,1.62,11.8))
	frame.box(steel,at+Vector3(0.,-5.08,6.60),Vector3(48.4,1.32,12.0))
	for x: float in [-17.3,-5.75,5.75,17.3]:
		var bay := at+Vector3(x,.15,7.03)
		frame.box(glass,bay,Vector3(8.2,3.61,.28))
		frame.box(steel,bay+Vector3.BACK*.19,Vector3(.79,3.68,.28))
		frame.bar(steel,at+Vector3(x,-12.0,2.70),at+Vector3(x,-5.6,10.70),1.46)
	for x: float in [-23.5,-13.,-2.4,8.3,18.6,23.5]:
		var foot := at+Vector3(x,-4.45,12.11)
		frame.bar(steel,foot,foot+Vector3.UP*2.08,.40)
	for rise: float in [-3.35,-2.39]:
		frame.bar(steel,at+Vector3(-23.5,rise,12.11),at+Vector3(23.5,rise,12.11),.39)
	var lamp := at+Vector3(-17.3,5.22,6.12)
	frame.box(steel,lamp,Vector3(5.1,1.92,3.4))
	frame.box(tube,lamp+Vector3(0.,.78,1.10),Vector3(3.62,.88,1.44))
	var canopy_light := at+Vector3(-19.,3.36,8.04)
	frame.box(steel,canopy_light,Vector3(3.4,.94,3.36))
	frame.box(glass,canopy_light+Vector3(0.,-.50,.81),Vector3(2.55,.15,1.05))
	_mesh(plateau,&"SlopeInspectionGantry",frame)
	_fixture_halo(plateau,lamp+Vector3(0.,.88,1.91),Color("7edbce"),.99,1.85)
	LIGHT._fog(plateau,&"InspectionMist",at+Vector3(-7.,27.,1.),Vector3(82.,91.,46.),
		.010,Color("b9d8db"),Color("182e32"),Vector3(.44,.42,.44))
	var wash := LIGHT._wash(plateau,&"InspectionProjector",lamp+Vector3(0.,1.25,1.40),
		at+Vector3(-4.,61.,-12.1),Color("a6e1d7"),18.5,121.0,17.0,2.9)
	wash.spot_attenuation = .64
	LIGHT._wash(plateau,&"InspectionGalleryWorklight",canopy_light+Vector3(0.,-.61,.86),
		at+Vector3(-4.,-4.2,7.1),Color("9ec6c4"),3.6,25.0,31.0,.7)

static func _east_exchange(city: Node3D) -> void:
	var metal := _solid(39.,Finish.STEEL)
	var soffit := _solid(43.,Finish.CONCRETE)
	soffit.set_shader_parameter(&"night_shelter",.49)
	var offices := _street_glass(29.,.56)
	offices.set_shader_parameter(&"window_power",.82)
	var gallery := _street_glass(11.,.68,2)
	gallery.set_shader_parameter(&"window_power",.71)
	var aqua := _lamp(Color("5799ab"),.65)
	var tower := Tower.new()
	var middle := Vector2.ZERO
	var base := Vector2(76,54)
	var transfer := Vector2(-4.,-2.5)
	var pod := Vector2(88.,61.)
	var web := Vector2(15.,-8.)
	var web_size := Vector2(29.,28.)
	var crown := Vector2(8.,-1.5)
	var flight_deck := Vector2(96.,67.)
	var tower_head := Vector2(18.,-9.)
	var upper_shaft := Vector2(64.,46.)
	tower.section(middle,base,10.5,-194.,metal)
	tower.section(middle,base,10.5,-42.,offices)
	tower.section(middle,base,10.5,-37.,metal)
	tower.section(middle,base,10.5,13.5,offices)
	tower.section(middle,base,10.5,17.,soffit)
	tower.section(transfer,pod,16.,27.4,soffit)
	tower.section(transfer,pod,16.,33.5,metal)
	tower.section(transfer,pod,16.,34.12,aqua)
	tower.section(transfer,pod,16.,55.5,gallery)
	tower.section(transfer,pod,16.,59.0,metal)
	# Service lifts and truss bearings carry the upper works. The western
	# overhang leaves a real gap above the terrace and below the crown.
	tower.section(web,web_size,5.8,63.0,soffit)
	tower.section(web,web_size,5.8,78.6,offices)
	tower.section(web,web_size,5.8,82.0,soffit)
	tower.section(crown,flight_deck,16.8,94.6,soffit)
	tower.section(crown,flight_deck,16.8,98.1,metal)
	tower.section(crown,flight_deck,16.8,98.73,aqua)
	tower.section(crown,flight_deck,16.8,119.3,offices)
	tower.section(crown,flight_deck-Vector2(3.0,3.5),15.2,122.8,metal)
	tower.section(tower_head,upper_shaft,9.5,136.0,metal)
	tower.section(tower_head,upper_shaft,9.5,221.,offices)
	tower.close(tower_head,metal)
	for z: float in [-16.2,-2.9]:
		tower.frame.bar(metal,Vector3(7.5,76.8,z),Vector3(-15.,92.2,z+2.2),3.54)
		tower.frame.bar(soffit,Vector3(24.5,77.1,z),Vector3(42.,91.7,z+2.0),3.18)
	# Heavy structural diagonal truss struts, intake louvers, service risers & under-deck catwalk
	# enriching the massive west-facing cantilever visible on the right edge of the frame.
	var dark_iron := _solid(55.,Finish.STEEL)
	dark_iron.set_shader_parameter(&"night_shelter",.52)
	var amber_ind := _lamp(Color("f0a85c"),1.45)
	var red_warn := _lamp(Color("ee4834"),2.25)
	# Lower pod west-cantilever diagonal trusses (bridging base x=-38.5 out to pod rim x=-49.2)
	for tz: float in [-12.0, 1.5, 14.5]:
		tower.frame.bar(dark_iron,Vector3(-38.6,2.0,tz),Vector3(-49.2,27.8,tz),2.45)
		tower.frame.bar(metal,Vector3(-39.2,14.5,tz),Vector3(-46.5,27.8,tz),1.35)
		tower.frame.box(metal,Vector3(-38.8,2.0,tz),Vector3(3.4,4.2,3.6))
	# Upper flight-deck west under-soffit gusset trusses (y=72..94.8)
	for uz: float in [6.0, 19.5]:
		tower.frame.bar(dark_iron,Vector3(-6.0,72.0,uz),Vector3(-38.5,94.6,uz),2.65)
		tower.frame.bar(metal,Vector3(-21.5,83.0,uz),Vector3(-21.5,94.6,uz),1.35)
	# Under-pod suspended maintenance catwalk & inspection gondola along southwest overhang
	tower.frame.box(dark_iron,Vector3(-36.5,21.2,26.8),Vector3(28.0,0.75,4.6))
	for px: float in [-48.0, -40.0, -32.0, -24.0]:
		tower.frame.bar(metal,Vector3(px,21.4,28.8),Vector3(px,28.0,28.8),0.40)
		tower.frame.bar(metal,Vector3(px,21.4,24.8),Vector3(px,28.0,24.8),0.36)
	tower.frame.bar(metal,Vector3(-48.5,22.9,28.9),Vector3(-23.5,22.9,28.9),0.26)
	tower.frame.box(amber_ind,Vector3(-37.0,20.7,28.8),Vector3(5.6,0.34,0.52))
	tower.frame.box(red_warn,Vector3(-49.0,22.8,28.9),Vector3(0.65,0.65,0.65))
	# Giant vertical conduit riser bundle & exposed exhaust louver bays on the west flank
	for rz: float in [6.5, 9.5, 12.5]:
		tower.frame.bar(dark_iron,Vector3(-39.4,-52.0,rz),Vector3(-39.4,26.5,rz),1.20)
		for cy in range(-44, 24, 11):
			tower.frame.box(metal,Vector3(-39.2,float(cy),rz),Vector3(1.65,0.72,1.65))
	for lv in 5:
		var ly := 38.0 + float(lv) * 3.1
		tower.frame.box(dark_iron,Vector3(-48.6,ly,8.0),Vector3(1.35,1.65,15.5))
		tower.frame.box(metal,Vector3(-49.2,ly - 0.35,8.0),Vector3(0.55,0.38,15.2))
	# Heavy vertical cooling-fin heatsink array & recessed under-soffit exhaust shroud on the upper dark hull
	for fi in 7:
		var ang := lerpf(deg_to_rad(-10.0), deg_to_rad(56.0), float(fi) / 6.0)
		var fx := -32.0 - cos(ang) * 16.5
		var fz := 12.0 + sin(ang) * 16.5
		tower.frame.box(dark_iron, Vector3(fx, 46.8, fz), Vector3(1.15, 22.8, 1.85))
		tower.frame.box(metal, Vector3(fx - cos(ang) * 0.62, 46.8, fz + sin(ang) * 0.62), Vector3(0.32, 22.0, 0.48))
	# Massive circular exhaust grille shroud beneath the lower cantilever soffit
	tower.frame.cylinder(dark_iron, Vector3(-34.0, 17.6, 18.0), 6.4, 1.65)
	tower.frame.cylinder(metal, Vector3(-34.0, 17.1, 18.0), 6.8, 0.45)
	for x: float in [-24.5,14.5,17.5]:
		tower.frame.box(metal,Vector3(x,-18.,26.95),Vector3(1.39,63.6,1.34))
		tower.frame.box(aqua,Vector3(x+.31,-5.0,27.67),Vector3(.16,36.,.14))
	var exchange := _mesh(city,&"EastRelayExchange",tower.frame,Vector3(293.,0.,-116.),-11.)
	exchange.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Low-glare industrial crimson stencil sector designation ("E-04") on the prominent dark pod hull
	var badge_albedo := _exchange_stencil_texture("E-04", false)
	var badge_emit := _exchange_stencil_texture("E-04", true)
	var badge_mat := StandardMaterial3D.new()
	badge_mat.albedo_texture = badge_albedo
	badge_mat.roughness = 0.68
	badge_mat.metallic = 0.24
	badge_mat.emission_enabled = true
	badge_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	badge_mat.emission_texture = badge_emit
	badge_mat.emission = Color("ff6248")
	badge_mat.emission_energy_multiplier = 1.05
	var badge := MeshInstance3D.new()
	badge.name = &"ExchangeSectorDesignation"
	var bquad := QuadMesh.new()
	bquad.size = Vector2(12.4, 5.2)
	badge.mesh = bquad
	badge.material_override = badge_mat
	badge.position = Vector3(-43.6, 51.8, 25.8)
	badge.rotation_degrees.y = -34.0
	badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	exchange.add_child(badge)
	# Slow-turning dark undercroft exhaust turbine silhouette beneath the cantilever pod
	var soffit_fan := _fan_rotor(exchange, Vector3(-34.0, 17.3, 18.0), 5.6, dark_iron)
	exchange.set_meta(&"soffit_fan", soffit_fan)
	var light_at := Vector3(-21.8,93.0,30.8)
	var light_frame := ART.MeshBuilder.new()
	light_frame.bar(metal,light_at+Vector3(0,2.30,-1.10),light_at+Vector3.UP*.67,.95)
	light_frame.box(metal,light_at,Vector3(5.2,1.8,2.75))
	light_frame.box(aqua,light_at-Vector3.UP*.93,Vector3(3.8,.16,1.72))
	_mesh(exchange,&"UndercroftLamp",light_frame)
	LIGHT._wash(exchange,&"TransferDeckWash",light_at-Vector3.UP*1.05,
		Vector3(-20.9,58.9,23.6),Color("8ab1c4"),5.4,52.0,22.0,1.1,true)
	LIGHT._wash(exchange,&"UndercroftWestWorklight",Vector3(-35.0,20.5,27.2),
		Vector3(-38.5,-10.0,14.0),Color("80cce0"),9.5,46.0,38.0,0.85,false)

static func _east_commercial_tower(city: Node3D) -> void:
	var ribs := _solid(63.,Finish.ENAMEL)
	var roof := _solid(47.,Finish.ZINC)
	roof.set_shader_parameter(&"roof_finish",1.24)
	var offices := _street_glass(54.,.60,2)
	offices.set_shader_parameter(&"window_power",.71)
	var coral := _lamp(Color("bd777c"),1.43)
	var pinlight := _lamp(Color("a7d6cf"),1.45)
	var tower := Tower.new()
	var podium := Vector2(57.,39.)
	var shaft := Vector2(52.,36.)
	var jacket := Vector2(59.5,42.)
	var cap := Vector2(-1.,-2.)
	tower.section(Vector2.ZERO,podium,9.6,-195.,ribs)
	tower.section(Vector2.ZERO,podium,9.6,-39.,offices)
	tower.section(Vector2.ZERO,shaft,10.5,-32.,ribs)
	tower.section(Vector2.ZERO,shaft,10.5,22.5,offices)
	tower.section(cap,jacket,15.8,25.7,ribs)
	tower.section(cap,jacket,15.8,53.,offices)
	tower.section(cap,jacket,15.8,56.3,ribs)
	tower.section(cap,jacket,15.8,56.91,coral)
	tower.section(cap,Vector2(52.,35.),12.5,60.8,roof)
	tower.close(cap,roof)
	_roof_plant_house(tower.frame,ribs,roof,Vector3(5.1,60.8,-4.1),Vector2(21.,9.7),2.8,1.1)
	_facade_posts(tower.frame,ribs,16.8,[-19.2,-10.8,8.3,16.5],Vector2(-31.,21.5),.91)
	var base := Vector3(13.6,60.8,-6.9)
	tower.frame.box(ribs,base+Vector3.UP*.58,Vector3(2.8,1.21,3.4))
	tower.frame.bar(ribs,base,base+Vector3.UP*11.,.46)
	tower.frame.box(pinlight,base+Vector3.UP*11.,Vector3(.52,.91,.52))
	var clearing_house := _mesh(city,&"HarbourClearingHouse",tower.frame,Vector3(251.,0.,-255.),-14.)
	clearing_house.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

static func _signal_house(city: Node3D) -> void:
	var old := city.get_node(^"Backdrop/DistantSpine02") as MeshInstance3D
	var anchor := city.to_local(old.global_position)
	old.hide()
	var metal := _finish(false,53.)
	var soffit := _finish(false,71.)
	soffit.set_shader_parameter(&"night_shelter",.40)
	var glass := _finish(true,42.,.54,2)
	glass.set_shader_parameter(&"window_power",.77)
	var rose := _lamp(Color("ffaaa4"),2.58)
	# Let the crown cladding carry the narrow luminous band through pixel footprints
	# that straddle either edge, including the start of the bevel above it.
	var cornice := _lens_face(metal,rose,PackedVector4Array([Vector4(0.,215.285,0.,.77)]))
	var marker := _lamp(Color("b6f2e4"),2.15)
	var house := Tower.new()
	var column := Vector2(56,38)
	var crown := Vector2(105,54)
	var inset := Vector2(-1.6,-2.8)
	house.section(Vector2.ZERO,Vector2(79,54),8.,-104.,metal)
	house.section(Vector2.ZERO,Vector2(79,54),8.,0.,metal)
	house.section(Vector2.ZERO,Vector2(79,54),8.,59.,glass)
	house.section(Vector2.ZERO,column,4.5,66.,metal)
	house.section(Vector2.ZERO,column,4.5,190.,glass)
	house.section(inset,crown,7.2,200.5,soffit)
	house.section(inset,crown,7.2,203.6,metal)
	house.section(inset,crown,7.2,212.2,glass)
	house.section(inset,crown,7.2,215.67,cornice)
	house.section(inset,Vector2(98.,50.),6.1,219.,cornice)
	house.close(inset,metal)
	var leases := [Vector2(-42.,-29.),Vector2(-27.5,-2.4),Vector2(.5,21.),Vector2(25.1,43.)]
	var strip_cores := PackedVector4Array()
	for lease: Vector2 in leases:
		strip_cores.append(Vector4((lease.x+lease.y)*.5,208.,lease.y-lease.x,.92))
	var channel := _lens_face(metal,rose,strip_cores)
	channel.set_shader_parameter(&"front_only",true)
	for core in strip_cores:
		house.frame.box(channel,Vector3(core.x,207.75,24.12),Vector3(core.z+.65,2.9,1.5))
	# The west wing contains access lifts below the cantilever. The east
	# side uses a deeper mechanical volume with bearings high in the column.
	house.frame.box(metal,Vector3(-37.5,185.5,-2.),Vector3(26.,27.0,32.))
	house.frame.box(glass,Vector3(-37.5,180.2,14.16),Vector3(22.1,10.8,.46))
	house.frame.box(soffit,Vector3(35.7,179.4,-4.4),Vector3(25.2,20.8,28.3))
	for x: float in [-34.5,36.5]:
		house.frame.bar(metal,Vector3(clampf(x,-24.,24.),180.,-3.5),Vector3(x,201.75,11.),3.8)
	var plant := Vector3(22.,219.,-4.)
	_roof_plant_house(house.frame,metal,soffit,plant,Vector2(29.,17.),4.3,1.5)
	for mast: Vector3 in [Vector3(-33.,11.,-11.),Vector3(-5.5,18.3,-9.),Vector3(27.,10.,2.)]:
		var foot := Vector3(mast.x,219.,mast.z)
		var tip := foot+Vector3.UP*mast.y
		house.frame.box(metal,foot+Vector3.UP*.7,Vector3(4.1,1.85,4.3))
		house.frame.bar(metal,foot,tip,.68)
		house.frame.bar(metal,foot+Vector3(3.8,0,-1.4),foot+Vector3.UP*6.6,.37)
		house.frame.box(marker,tip,Vector3(.58,.85,.59))
	house.frame.bar(metal,Vector3(-5.5,231.75,-9.),Vector3(-13.25,231.75,-9.),.44)
	house.frame.bar(metal,Vector3(-13.25,231.75,-9.),Vector3(-13.25,234.1,-9.),.34)
	var signal_house := _mesh(city,&"HarbourSignalHouse",house.frame,anchor,-7.)
	signal_house.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# The long cornice sends warm light down over the cladding and the lip
	# below it. The overhang is a real occluder between this light and the core.
	var crown_tint := Color("ff9d90")
	for section: Array in [[&"CorniceSpillWest",-27.,-31.],[&"CorniceSpillEast",20.,24.]]:
		var splash := LIGHT._wash(signal_house,section[0],
			Vector3(section[1],214.9,26.24),Vector3(section[2],205.15,23.91),
			crown_tint,24.0,24.5,40.,.96,true)
		splash.spot_attenuation = .87
	LIGHT._fog(signal_house,&"CorniceAir",Vector3(-1.6,209.,29.),Vector3(88.,18.,13.),
		.011,Color("bac4c6"),Color.BLACK,Vector3(.36,.44,.50))
	_pinpoint_star(signal_house,Vector3(-5.5,237.6,-8.6),10.5,Color("aef0e8"),1.2)
	_fixture_halo(signal_house,Vector3(-1.6,215.35,24.8),Color("eca599"),.41,27.0)

static func _center_valley_skyline(city: Node3D) -> void:
	# Staggered mid-far and deep-far brutalist skyline towers bridging the center-left harbour valley
	# between CanalPrintworks and HarbourSignalHouse, stepping cleanly into the misty horizon.
	var steel := _finish(false, 41.)
	var soffit := _finish(false, 63.)
	soffit.set_shader_parameter(&"night_shelter", .36)
	var beacon_red := _lamp(Color("f0523c"), 2.35)
	var cyan_strip := _lamp(Color("78c8da"), 1.35)
	var amber_strip := _lamp(Color("eca462"), 1.28)
	var cool_pin := _lamp(Color("a8ded8"), 1.95)

	# 1. CanalCanyonMidTower (z=-465, top=84m): mid-far anchor directly behind the midground skybridge
	var mid_glass := _finish(true, 31., .52, 1)
	mid_glass.set_shader_parameter(&"window_power", .74)
	var mid_t := Tower.new()
	var mid_base := Vector2(46., 34.)
	var mid_upper := Vector2(39., 28.)
	mid_t.section(Vector2.ZERO, mid_base, 3.5, -140., steel)
	mid_t.section(Vector2.ZERO, mid_base, 3.5, 44., mid_glass)
	mid_t.section(Vector2.ZERO, mid_base, 3.5, 48., soffit)
	mid_t.section(Vector2.ZERO, mid_base, 3.5, 48.8, cyan_strip)
	mid_t.section(Vector2(-1.5, -1.0), mid_upper, 3.0, 51., steel)
	mid_t.section(Vector2(-1.5, -1.0), mid_upper, 3.0, 81., mid_glass)
	mid_t.section(Vector2(-1.5, -1.0), mid_upper, 3.0, 84., steel)
	mid_t.close(Vector2(-1.5, -1.0), steel)
	_roof_plant_house(mid_t.frame, steel, soffit, Vector3(4.5, 84., -2.5), Vector2(15., 10.), 3.8, 1.2)
	for mx: float in [-13.5, 11.5]:
		mid_t.frame.bar(steel, Vector3(mx, 84., 4.5), Vector3(mx, 97.5, 4.5), .48)
		mid_t.frame.box(beacon_red, Vector3(mx, 98.0, 4.5), Vector3(.72, .72, .72))
	_mesh(city, &"CanalCanyonMidTower", mid_t.frame, Vector3(28.0, 0.0, -465.0), 4.0)

	# 2. WestCanalSpire (z=-620, top=174m): stepped far commercial monolith behind CanalCanyonMidTower
	var spire_glass := _finish(true, 58., .48, 2)
	spire_glass.set_shader_parameter(&"window_power", .82)
	var spire := Tower.new()
	var sp_foot := Vector2(60., 44.)
	var sp_mid := Vector2(52., 38.)
	var sp_crown := Vector2(40., 30.)
	spire.section(Vector2.ZERO, sp_foot, 5.0, -140., steel)
	spire.section(Vector2.ZERO, sp_foot, 5.0, 96., spire_glass)
	spire.section(Vector2.ZERO, sp_foot, 5.0, 102., soffit)
	spire.section(Vector2(2.0, -1.5), sp_mid, 4.2, 106., steel)
	spire.section(Vector2(2.0, -1.5), sp_mid, 4.2, 148., spire_glass)
	spire.section(Vector2(2.0, -1.5), sp_mid, 4.2, 152., steel)
	spire.section(Vector2(2.0, -1.5), sp_mid, 4.2, 153.1, amber_strip)
	spire.section(Vector2(-2.0, -2.0), sp_crown, 3.2, 156., steel)
	spire.section(Vector2(-2.0, -2.0), sp_crown, 3.2, 174., spire_glass)
	spire.close(Vector2(-2.0, -2.0), steel)
	_roof_plant_house(spire.frame, steel, soffit, Vector3(-4.0, 174., -3.0), Vector2(18., 12.), 4.6, 1.5)
	for sx: float in [-14.0, 12.0]:
		spire.frame.bar(steel, Vector3(sx, 174., 5.0), Vector3(sx, 200.0, 5.0), .58)
		spire.frame.box(beacon_red if sx < 0.0 else cool_pin, Vector3(sx, 200.6, 5.0), Vector3(.85, .95, .85))
	var west_spire := _mesh(city, &"WestCanalSpire", spire.frame, Vector3(60.5, 0.0, -620.0), -6.0)
	_pinpoint_star(west_spire, Vector3(12.0, 201.0, 5.4), 10.5, Color("aef0e8"), 2.4)

	# 3. HarbourCentralTower (z=-730, top=252m): tall brutalist skyscraper framing the upper center-left sky
	var central_glass := _finish(true, 17., .45, 0)
	central_glass.set_shader_parameter(&"window_power", .86)
	var central := Tower.new()
	var ct_base := Vector2(68., 48.)
	var ct_shaft := Vector2(58., 42.)
	var ct_top := Vector2(46., 34.)
	central.section(Vector2.ZERO, ct_base, 6.0, -140., steel)
	central.section(Vector2.ZERO, ct_base, 6.0, 128., central_glass)
	central.section(Vector2.ZERO, ct_base, 6.0, 136., soffit)
	central.section(Vector2.ZERO, ct_shaft, 5.0, 140., steel)
	central.section(Vector2.ZERO, ct_shaft, 5.0, 214., central_glass)
	central.section(Vector2.ZERO, ct_shaft, 5.0, 220., steel)
	central.section(Vector2.ZERO, ct_shaft, 5.0, 221.3, cyan_strip)
	central.section(Vector2(2.5, -2.0), ct_top, 4.0, 225., steel)
	central.section(Vector2(2.5, -2.0), ct_top, 4.0, 252., central_glass)
	central.close(Vector2(2.5, -2.0), steel)
	_roof_plant_house(central.frame, steel, soffit, Vector3(4.0, 252., -3.0), Vector2(22., 14.), 5.5, 1.8)
	for cx: float in [-16.0, 14.0]:
		central.frame.bar(steel, Vector3(cx, 252., 6.0), Vector3(cx, 282.0, 6.0), .65)
		central.frame.box(beacon_red, Vector3(cx, 282.8, 6.0), Vector3(.95, 1.05, .95))
	central.frame.bar(steel, Vector3(-16.0, 270.0, 6.0), Vector3(14.0, 270.0, 6.0), .35)
	_mesh(city, &"HarbourCentralTower", central.frame, Vector3(26.5, 0.0, -735.0), 7.5)

	# 4. NorthQuayArcologyTower (z=-845, top=276m): asymmetric deep misty monolith linking into HarbourSignalHouse
	var north_glass := _finish(true, 83., .46, 2)
	north_glass.set_shader_parameter(&"window_power", .84)
	var north := Tower.new()
	var n_base := Vector2(72., 50.)
	var n_mid := Vector2(58., 42.)
	var n_head := Vector2(44., 34.)
	north.section(Vector2.ZERO, n_base, 6.0, -140., steel)
	north.section(Vector2.ZERO, n_base, 6.0, 152., north_glass)
	north.section(Vector2.ZERO, n_base, 6.0, 160., soffit)
	north.section(Vector2(-3.0, 0.0), n_mid, 5.0, 164., steel)
	north.section(Vector2(-3.0, 0.0), n_mid, 5.0, 240., north_glass)
	north.section(Vector2(-3.0, 0.0), n_mid, 5.0, 246., steel)
	north.section(Vector2(5.0, -2.0), n_head, 4.0, 250., steel)
	north.section(Vector2(5.0, -2.0), n_head, 4.0, 276., north_glass)
	north.close(Vector2(5.0, -2.0), steel)
	_roof_plant_house(north.frame, steel, soffit, Vector3(7.0, 276., -2.0), Vector2(18., 13.), 5.0, 1.6)
	for nx: float in [-12.0, 18.0]:
		north.frame.bar(steel, Vector3(nx, 276., 2.0), Vector3(nx, 304.0 if nx > 0.0 else 294.0, 2.0), .68)
		north.frame.box(cool_pin if nx < 0.0 else beacon_red, Vector3(nx, 305.0 if nx > 0.0 else 295.0, 2.0), Vector3(1.0, 1.1, 1.0))
	var north_tower := _mesh(city, &"NorthQuayArcologyTower", north.frame, Vector3(124.0, 0.0, -845.0), -10.5)
	_pinpoint_star(north_tower, Vector3(-12.0, 295.4, 2.5), 11.8, Color("b4f0ec"), 3.8)

static func _relay_masts(city: Node3D) -> void:
	var steel := _finish(false,7.)
	var pinlight := _lamp(Color("aeecdd"),2.1)
	var warm := _lamp(Color("ed969b"),1.32)
	var old := city.get_node(^"Backdrop/DistantSpine03") as MeshInstance3D
	var anchor := city.to_local(old.global_position)+Vector3(12.,0.,-208.)
	old.hide()
	var telephone := Tower.new()
	var bays := _finish(true,62.,.41,2)
	bays.set_shader_parameter(&"window_power",.79)
	var floorplate := Vector2(71.,45.)
	var narrow := Vector2(65.,40.)
	telephone.section(Vector2.ZERO,floorplate,7.,-104.,steel)
	telephone.section(Vector2.ZERO,floorplate,7.,0.,steel)
	telephone.section(Vector2.ZERO,floorplate,7.,118.,bays)
	telephone.section(Vector2.ZERO,narrow,5.,121.,steel)
	telephone.section(Vector2.ZERO,narrow,5.,194.,bays)
	telephone.section(Vector2.ZERO,floorplate,7.,196.,steel)
	telephone.section(Vector2.ZERO,floorplate,7.,203.,steel)
	telephone.section(Vector2.ZERO,narrow,5.,205.,steel)
	telephone.section(Vector2.ZERO,narrow,5.,379.2,bays)
	telephone.section(Vector2.ZERO,narrow-Vector2(4,4),4.,382.0,steel)
	telephone.close(Vector2.ZERO,steel)
	for x: float in [-25.,22.]:
		telephone.frame.box(steel,Vector3(x,160.,-9.),Vector3(2.2,320.,11.))
		telephone.frame.box(steel,Vector3(x,382.45,1.),Vector3(3.4,1.2,3.6))
		telephone.frame.bar(steel,Vector3(x,382.1,1.),Vector3(x,389.4,1.),.60)
		telephone.frame.box(pinlight,Vector3(x,389.4,1.),Vector3(.68,.92,.68))
	var tower := _mesh(city,&"TelephoneTower",telephone.frame,anchor,11.)
	_pinpoint_star(tower,Vector3(-25.,389.8,1.50),11.2,Color("b0eee8"),4.9)

	# The opposite end of the district has a square service spine. The
	# machinery floors widen towards the exchange and share its smoke-dark finish.
	var works := Tower.new()
	var offices := _finish(true,19.,.60)
	offices.set_shader_parameter(&"window_power",.81)
	var foot := Vector2(79,51)
	var shaft := Vector2(59,43)
	var shoulder := Vector2(8.,-3.)
	works.section(Vector2.ZERO,foot,4.,-195.,steel)
	works.section(Vector2.ZERO,foot,4.,-22.,offices)
	works.section(shoulder,shaft,3.,-15.,steel)
	works.section(shoulder,shaft,3.,39.,offices)
	works.section(Vector2.ZERO,foot,5.,42.,steel)
	works.section(Vector2.ZERO,foot,5.,48.,steel)
	works.section(Vector2.ZERO,foot,5.,48.65,warm)
	works.section(Vector2.ZERO,foot,5.,63.,offices)
	works.section(shoulder,shaft,3.,67.,steel)
	works.section(shoulder,shaft,3.,169.,offices)
	works.section(shoulder,shaft,3.,175.8,steel)
	works.section(shoulder,shaft,3.,241.4,offices)
	works.section(shoulder,Vector2(54.,39.),3.8,248.,steel)
	works.close(shoulder,steel)
	for x: float in [-18.8,-15.3]:
		works.frame.box(steel,Vector3(x,133.,18.55),Vector3(.94,135.,1.77))
		works.frame.box(pinlight,Vector3(x,172.,19.54),Vector3(.26,56.,.25))
	var plant := Vector3(15.4,248.,-2.6)
	_roof_plant_house(works.frame,steel,steel,plant,Vector2(27.,19.),4.0,1.5)
	_mesh(city,&"ExchangeServiceSpine",works.frame,Vector3(309.,0.,-358.),-8.)

static func _ridge_offices(city: Node3D) -> void:
	var zinc := _finish(false,32.)
	var glazing := _finish(true,79.,.42,2)
	glazing.set_shader_parameter(&"window_power",.72)
	var cold := _lamp(Color("77989a"),.87)
	var red := _lamp(Color("ab584a"),.8)

	var switching := Tower.new()
	var foundation := Vector2(62.,44.)
	var core := Vector2(47.,38.)
	switching.section(Vector2.ZERO,foundation,4.5,-195.,zinc)
	switching.section(Vector2.ZERO,foundation,4.5,40.,glazing)
	switching.section(Vector2.ZERO,core,3.,47.,zinc)
	switching.section(Vector2.ZERO,core,3.,135.5,glazing)
	switching.section(Vector2.ZERO,core,3.,143.2,zinc)
	switching.section(Vector2(-4.,0.),Vector2(36.,31.),2.6,150.7,zinc)
	switching.section(Vector2(-4.,0.),Vector2(36.,31.),2.6,173.7,glazing)
	switching.close(Vector2(-4.,0.),zinc)
	switching.frame.box(zinc,Vector3(6.5,178.7,4.),Vector3(7.2,10.,11.))
	switching.frame.bar(zinc,Vector3(6.5,182.5,3.),Vector3(6.5,199.,3.),.54)
	switching.frame.box(red,Vector3(6.5,199.,3.),Vector3(.83,.67,.83))
	_mesh(city,&"RidgeSwitchingWorks",switching.frame,Vector3(329.,0.,-657.),-11.)

	var vacuum := Tower.new()
	var base := Vector2(60.,41.)
	var crown := Vector2(45.,32.)
	vacuum.section(Vector2.ZERO,base,9.4,-195.,zinc)
	vacuum.section(Vector2.ZERO,base,9.4,78.,glazing)
	vacuum.section(Vector2(3.,0.),Vector2(53.,37.),7.8,82.,zinc)
	vacuum.section(Vector2(3.,0.),Vector2(53.,37.),7.8,156.,glazing)
	vacuum.section(Vector2(2.,-2.),crown,6.5,165.5,zinc)
	vacuum.section(Vector2(2.,-2.),crown,6.5,178.2,zinc)
	vacuum.close(Vector2(2.,-2.),zinc)
	for x: float in [-6.,9.,17.]:
		vacuum.frame.box(zinc,Vector3(x,167.3,6.7),Vector3(2.4,23.,9.2))
	vacuum.frame.box(zinc,Vector3(5.1,181.7,-10.1),Vector3(9.5,7.0,8.4))
	vacuum.frame.bar(zinc,Vector3(5.1,183.,-10.1),Vector3(5.1,198.,-10.1),.44)
	vacuum.frame.box(cold,Vector3(5.1,198.,-10.1),Vector3(.76,.83,.71))
	_mesh(city,&"VacuumExchange",vacuum.frame,Vector3(351.,0.,-555.),13.)

static func _bonded_archives(city: Node3D) -> void:
	# The archive has two sealed storage wings below a narrower occupied crown.
	var masonry := _solid(87.,Finish.CONCRETE)
	var glass := _finish(true,84.,.53,2)
	glass.set_shader_parameter(&"window_power",.65)
	var coping := _solid(34.,Finish.BITUMEN)
	var tower := Tower.new()
	var slab := Vector2(64.,44.)
	var wing := Vector2(55.,39.)
	var head := Vector2(46.,35.)
	var setback := Vector2(-3.3,-1.4)
	tower.section(Vector2.ZERO,slab,3.2,-195.,masonry)
	tower.section(Vector2.ZERO,slab,3.2,62.,glass)
	tower.section(Vector2.ZERO,slab,3.2,68.,masonry)
	tower.section(Vector2.ZERO,wing,2.8,71.,coping)
	tower.section(Vector2.ZERO,wing,2.8,179.,glass)
	tower.section(Vector2.ZERO,wing,2.8,187.,masonry)
	tower.section(setback,head,2.,192.,coping)
	tower.section(setback,head,2.,228.,glass)
	tower.section(setback,head,2.,238.,masonry)
	tower.close(setback,coping)
	for x: float in [-21.,-16.6,13.8]:
		tower.frame.box(coping,Vector3(x,127.2,19.56),Vector3(.72,113.,.54))
	_roof_plant_house(tower.frame,masonry,coping,Vector3(-7.,238.,-3.),Vector2(20.,13.),4.1,.9)
	_mesh(city,&"EastBondedArchives",tower.frame,Vector3(456.,0.,-470.),-9.)

static func _grid_dispatch(city: Node3D) -> void:
	# Control rooms follow the front of the switch hall. Its red-lit baffles stop at
	# the concrete corners; the heavy transverse floors continue around the return.
	var steel := _solid(67.,Finish.STEEL)
	var concrete := _solid(44.,Finish.CONCRETE)
	concrete.set_shader_parameter(&"night_shelter",.37)
	var windows := _street_glass(82.,.67,0)
	windows.set_shader_parameter(&"window_power",.54)
	var hot := _lamp(Color("c8624e"),1.08)
	var dim := _lamp(Color("753d34"),.68)
	var tower := Tower.new()
	var hall := Vector2(70.,41.)
	var bridge := Vector2(75.,44.)
	var shaft := Vector2(56.,35.)
	var rear := Vector2(4.,-2.8)
	tower.section(Vector2.ZERO,hall,4.,-195.,concrete)
	tower.section(Vector2.ZERO,hall,4.,66.,windows)
	tower.section(Vector2.ZERO,bridge,5.,71.,concrete)
	tower.section(Vector2.ZERO,bridge,5.,78.,steel)
	tower.section(Vector2.ZERO,hall,4.,81.,concrete)
	tower.section(Vector2.ZERO,hall,4.,106.,windows)
	tower.section(Vector2.ZERO,hall,4.,147.,concrete)
	tower.section(Vector2.ZERO,bridge,5.,150.,steel)
	tower.section(Vector2.ZERO,bridge,5.,156.,windows)
	tower.section(rear,shaft,2.5,161.,concrete)
	tower.section(rear,shaft,2.5,207.,windows)
	tower.section(rear,shaft,2.5,219.,steel)
	tower.close(rear,steel)
	_roof_plant_house(tower.frame,concrete,steel,Vector3(-4.,219.,-3.),Vector2(21.,12.),4.,1.)
	# Individual baffled bays of the same control floor share a circuit.
	var bays := [0b10010,0b11100,0b01011,0b11010,0b00111,0b10110,0b11001,0b01001,0b11110]
	tower.frame.box(steel,Vector3(-12.,121.8,20.72),Vector3(35.6,25.8,.63))
	for col in bays.size():
		for row in 5:
			if (int(bays[col]) & (1 << row)) == 0: continue
			var cell := Vector3(-27.+float(col)*3.72,112.20+float(row)*4.73,21.17)
			tower.frame.box(hot if (col+row)%4!=0 else dim,cell,Vector3(1.76,3.51,.40))
	for y: float in [108.8,134.8]:
		tower.frame.box(concrete,Vector3(-12.,y,21.02),Vector3(36.1,.89,1.52))
	_facade_posts(tower.frame,steel,20.5,[-31.,6.5,28.5],Vector2(82.,146.5),1.15)
	var dispatch := _mesh(city,&"EastGridDispatch",tower.frame,Vector3(436.,0.,-343.),-13.)
	dispatch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

static func _harbour_hotel(city: Node3D) -> void:
	# The hotel occupies its own narrow parcel in front of the taller switchworks.
	var casing := _solid(51.,Finish.CONCRETE)
	var glazing := _street_glass(52.,.50,1)
	glazing.set_shader_parameter(&"window_power",.73)
	var enamel := _solid(73.,Finish.ENAMEL)
	enamel.set_shader_parameter(&"night_shelter",.60)
	var beacon := _lamp(Color("90bcb8"),1.30)
	var tower := Tower.new()
	var body := Vector2(32.,24.)
	var rooms := Vector2(28.2,22.)
	var offset := Vector2(-1.5,-.4)
	# The service alley beside the existing production hall stays open below its roof.
	var lower_foot := Vector2(32.,19.)
	var lower_offset := Vector2(2.35,2.73)
	tower.section(lower_offset,lower_foot,3.6,-195.,casing)
	tower.section(lower_offset,lower_foot,3.6,-74.,glazing)
	tower.section(Vector2.ZERO,body,3.6,-70.,casing)
	tower.section(Vector2.ZERO,body,3.6,16.,glazing)
	tower.section(Vector2.ZERO,body,3.6,19.,enamel)
	tower.section(offset,rooms,3.0,21.,casing)
	tower.section(offset,rooms,3.0,76.,glazing)
	tower.section(offset,rooms+Vector2(.6,.6),3.,77.1,casing)
	tower.section(offset,rooms+Vector2(.6,.6),3.,81.2,enamel)
	tower.section(Vector2(1.5,-1.6),Vector2(19.,17.),2.,84.7,casing)
	tower.section(Vector2(1.5,-1.6),Vector2(19.,17.),2.,93.5,glazing)
	tower.close(Vector2(1.5,-1.6),enamel)
	var lift_head := Vector3(-3.,93.5,-1.1)
	_roof_plant_house(tower.frame,casing,enamel,lift_head,Vector2(8.9,9.4),2.7,.65)
	var mast := Vector3(-3.,96.6,-1.1)
	tower.frame.bar(casing,mast,mast+Vector3.UP*6.7,.38)
	tower.frame.box(beacon,mast+Vector3.UP*6.7,Vector3(.64,.82,.62))
	var hotel := _mesh(city,&"EastHarbourHotel",tower.frame,Vector3(310.,0.,-250.),-7.)
	_fixture_halo(hotel,mast+Vector3.UP*6.9,Color("87b8bb"),.22)

static func _junction_fronts(city: Node3D) -> void:
	# The two near lots stop before the service lane at z=-133. Their roofs
	# overlap the distant slopes in projection and leave the lift shaft open.
	var metal := _solid(31.,Finish.STEEL)
	var fascia := _solid(81.,Finish.CONCRETE)
	fascia.set_shader_parameter(&"night_shelter",.26)
	var roofing := _solid(45.,Finish.ZINC)
	roofing.set_shader_parameter(&"roof_finish",1.28)
	var pearl := _lamp(Color("c5e6da"),2.65)
	var rose := _lamp(Color("cd8e96"),1.08)
	var printworks := Tower.new()
	var punched := _street_glass(27.,.56,1)
	punched.set_shader_parameter(&"window_power",.74)
	var base := Vector2(36.,27.)
	var print_crown := Vector2(-1.1,-1.6)
	var print_setback := Vector2(30.7,22.2)
	printworks.section(Vector2.ZERO,base,1.3,-193.,metal)
	printworks.section(Vector2.ZERO,base,1.3,-41.4,punched)
	printworks.section(Vector2.ZERO,base,1.3,-37.9,fascia)
	printworks.section(Vector2.ZERO,base,1.3,27.6,punched)
	printworks.section(Vector2.ZERO,base+Vector2(.65,.65),1.5,28.1,metal)
	printworks.section(Vector2.ZERO,base+Vector2(.65,.65),1.5,30.4,fascia)
	printworks.section(print_crown,print_setback,1.35,32.,roofing)
	printworks.section(print_crown,print_setback,1.35,37.9,punched)
	printworks.section(print_crown,print_setback,1.35,40.6,fascia)
	printworks.close(print_crown,roofing)
	_roof_plant_house(printworks.frame,metal,roofing,Vector3(-7.,40.6,-3.6),Vector2(13.3,9.3),2.26,.95)
	for socket: Vector2 in [Vector2(2.3,0.4),Vector2(7.6,1.2),Vector2(10.9,1.2)]:
		var bottom := Vector3(socket.x,40.55,socket.y)
		var height := 3.08 if socket.x>8. else 2.07
		printworks.frame.cylinder(metal,bottom,.68,height)
		printworks.frame.cylinder(roofing,bottom+Vector3.UP*(height-.16),.90,.34)
	for mast: Vector2 in [Vector2(-12.6,-6.),Vector2(9.6,-5.)]:
		printworks.frame.box(fascia,Vector3(mast.x,40.96,mast.y),Vector3(1.12,.73,1.09))
		printworks.frame.bar(metal,Vector3(mast.x,41.1,mast.y),Vector3(mast.x,50.,mast.y),.26)
		printworks.frame.box(pearl,Vector3(mast.x,50.,mast.y),Vector3(.29,.52,.29))
	_facade_posts(printworks.frame,fascia,13.5,[-16.65,-10.85,-1.08,8.40,14.70],Vector2(-38.,27.7),.42)
	_facade_posts(printworks.frame,metal,9.5,[-11.05,-3.20,5.0,11.75],Vector2(32.3,39.7),.28)
	var canal_lamp := Vector3(18.49,-4.5,2.7)
	printworks.frame.box(metal,canal_lamp-Vector3.RIGHT*.26,Vector3(1.02,2.08,3.9))
	printworks.frame.box(pearl,canal_lamp+Vector3.RIGHT*.28,Vector3(.26,.75,2.65))
	var printing := _mesh(city,&"CanalPrintworks",printworks.frame,Vector3(-5,0,-113),-3.)
	printing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var house := Tower.new()
	var windows := _street_glass(37.,.52,2)
	windows.set_shader_parameter(&"window_power",.83)
	var footprint := Vector2(27.,24.)
	var telegraph_crown := Vector2(-.8,-1.4)
	var telegraph_setback := Vector2(23.2,20.5)
	house.section(Vector2.ZERO,footprint,3.5,-193.,metal)
	house.section(Vector2.ZERO,footprint,3.5,-33.1,windows)
	house.section(Vector2.ZERO,footprint,3.5,-30.9,fascia)
	house.section(Vector2.ZERO,footprint,3.5,13.6,windows)
	house.section(Vector2.ZERO,footprint,3.5,15.5,metal)
	house.section(telegraph_crown,telegraph_setback,3.35,16.8,roofing)
	house.section(telegraph_crown,telegraph_setback,3.35,19.5,fascia)
	house.close(telegraph_crown,roofing)
	_roof_plant_house(house.frame,fascia,roofing,Vector3(-4.,19.5,-2.9),Vector2(11.9,8.1),2.1,.51)
	house.frame.bar(metal,Vector3(-7.,21.35,-2.9),Vector3(-7.,29.,-2.9),.23)
	_facade_posts(house.frame,fascia,12.,[-9.5,-3.1,3.7,9.7],Vector2(-30.7,13.5),.36)
	var diffuser := Vector3(9.,21.0,7.5)
	house.frame.box(metal,diffuser-Vector3.UP*.80,Vector3(.95,1.61,.95))
	house.frame.box(pearl,diffuser,Vector3(.74,.76,.75))
	house.frame.box(metal,Vector3(6.,19.41,8.67),Vector3(5.46,.31,.25))
	house.frame.box(rose,Vector3(6.,19.58,8.79),Vector3(5.2,.14,.24))
	var at := _mesh(city,&"CanalTelegraph",house.frame,Vector3(52.,0,-117.),3.)
	at.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_fixture_halo(at,diffuser+Vector3(.02,.08,.49),Color("b4e4dc"),1.53)
	for anchor: Vector2 in [Vector2(-3.9,2.7),Vector2(-1.1,1.6)]:
		var socket := city.to_local(at.to_global(Vector3(-10.4,anchor.x,11.7)))
		_cable_to(city,Vector3(6.2,-5.7,-99.),socket,anchor.y,metal)

	var relay := Tower.new()
	var relay_windows := _street_glass(69.,.56,0)
	relay_windows.set_shader_parameter(&"window_power",.69)
	var body := Vector2(43.,32.)
	var slim := Vector2(35.,29.)
	relay.section(Vector2.ZERO,body,6.8,-193.,metal)
	relay.section(Vector2.ZERO,body,6.8,-33.,relay_windows)
	relay.section(Vector2.ZERO,body,6.8,-31.,metal)
	relay.section(Vector2.ZERO,slim,5.0,-28.,metal)
	relay.section(Vector2.ZERO,slim,5.0,25.5,relay_windows)
	relay.section(Vector2.ZERO,slim,5.0,28.2,fascia)
	relay.section(Vector2.ZERO,slim,5.0,44.,relay_windows)
	relay.section(Vector2.ZERO,slim,5.0,44.5,rose)
	relay.section(Vector2.ZERO,Vector2(33.8,28.0),4.6,45.6,metal)
	relay.close(Vector2.ZERO,roofing)
	_roof_plant_house(relay.frame,fascia,roofing,Vector3(5.1,45.6,-3.0),Vector2(17.6,8.9),1.65,.78)
	_facade_posts(relay.frame,fascia,14.5,[-12.3,-7.2,2.5,7.4,12.8],Vector2(-27.3,43.75),.43)
	# Segmented industrial facade light tubes replacing harsh dead-white lines:
	# bolted steel clamp rings + cool ice-cyan tint + intentional burnt-out/dim segments for gritty realism!
	var tube_cyan := _lamp(Color("78ceda"), 1.24)
	var tube_dim := _lamp(Color("c69258"), 0.42)
	for side_i in 2:
		var x: float = [-14.2, 13.7][side_i]
		relay.frame.box(metal, Vector3(x, 2., 14.5), Vector3(.86, 82., .97))
		for seg in 6:
			var sy := -9.6 + float(seg) * 3.45
			relay.frame.box(metal, Vector3(x, sy - 1.55, 14.95), Vector3(.74, .34, .68))
			if side_i == 0 and seg == 4:
				# Burned-out dark tube segment
				relay.frame.box(fascia, Vector3(x, sy, 15.08), Vector3(.24, 2.75, .18))
			elif side_i == 1 and seg == 1:
				# Weak warm-amber failing ballast segment
				relay.frame.box(tube_dim, Vector3(x, sy, 15.08), Vector3(.24, 2.75, .18))
			else:
				relay.frame.box(tube_cyan, Vector3(x, sy, 15.08), Vector3(.24, 2.75, .18))
	var annex_lamp := Vector3(-17.73,32.0,4.7)
	relay.frame.box(metal,annex_lamp+Vector3.RIGHT*.33,Vector3(1.06,2.05,3.35))
	relay.frame.box(pearl,annex_lamp-Vector3.RIGHT*.27,Vector3(.21,.7,2.57))
	var annex := _mesh(city,&"CanalRelayAnnex",relay.frame,Vector3(207.,0.,-206.),-8.)
	# The street light grazes the side of this tower. Its adjacent wall
	# cuts off the inner edge of the beam as it enters the street well.
	annex.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var air := city.get_node(^"StreetMist") as Node3D
	var west := LIGHT._wash(air,&"PrintworksCanalLamp",
		air.to_local(printing.to_global(canal_lamp+Vector3.RIGHT*.55)),
		air.to_local(city.to_global(Vector3(46.,-7.,-230.))),Color("c1d5ea"),12.5,157.0,23.0,3.2)
	west.spot_attenuation = .70
	var east := LIGHT._wash(air,&"RelayCanalLamp",
		air.to_local(annex.to_global(annex_lamp-Vector3.RIGHT*.53)),
		air.to_local(city.to_global(Vector3(164.,-10.,-312.))),Color("b4d2da"),11.2,178.0,27.0,3.6,true)
	east.spot_attenuation = .71

static func _cable_to(city: Node3D, a: Vector3, b: Vector3, drop: float, steel: Material) -> void:
	var cable := ART.MeshBuilder.new()
	var last := a
	for i in range(1,13):
		var t := float(i)/12.
		var point := a.lerp(b,t)-Vector3.UP*(4.*drop*t*(1.-t))
		cable.bar(steel,last,point,.13)
		last = point
	_mesh(city,&"SubscriberTrunk",cable)

static func _fixture_halo(building: Node3D, point: Vector3, tint: Color, gain: float,
		half_length := .23, axis := Vector3.RIGHT) -> void:
	var corona := MeshInstance3D.new()
	var card := QuadMesh.new()
	card.size = Vector2(2.,2.)
	corona.name = "BeaconBloom"
	corona.mesh = card
	corona.position = point
	corona.basis = Basis(Quaternion(Vector3.RIGHT,axis.normalized()))
	corona.extra_cull_margin = 3.
	corona.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var optic := ShaderMaterial.new()
	optic.shader = FIXTURE_HALO
	optic.set_shader_parameter(&"fixture_tint",tint)
	optic.set_shader_parameter(&"half_length",half_length)
	optic.set_shader_parameter(&"luminous_gain",gain)
	corona.material_override = optic
	building.add_child(corona)

static func _quayside(city: Node3D) -> void:
	var steel := _solid(9.,Finish.STEEL)
	var zinc := _solid(79.,Finish.ZINC)
	zinc.set_shader_parameter(&"roof_finish",1.4)
	var membrane := SHEET_FINISH._concrete(SHEET_FINISH.BITUMEN,SHEET_FINISH.BITUMEN_NORMAL,
		SHEET_FINISH.BITUMEN_ROUGH,Color("5b6469"),.061,.51)
	var membrane_patch := membrane.duplicate() as StandardMaterial3D
	membrane_patch.albedo_color = Color("70797b")
	membrane_patch.uv1_scale = Vector3(.081,.061,.049)
	var ballast := SHEET_FINISH._concrete(SHEET_FINISH.CONCRETE,SHEET_FINISH.CONCRETE_NORMAL,
		SHEET_FINISH.CONCRETE_ROUGH,Color("626a6a"),.118,.61)
	var precast := SHEET_FINISH._concrete(SHEET_FINISH.PRECAST,SHEET_FINISH.PRECAST_NORMAL,
		SHEET_FINISH.PRECAST_ROUGH,Color("657477"),.072,.47)
	var casing := _solid(36.,Finish.CONCRETE)
	casing.set_shader_parameter(&"night_shelter",.24)
	var offices := _street_glass(17.,.59,2)
	offices.set_shader_parameter(&"window_power",.62)
	var bonded := _street_glass(22.,.59)
	bonded.set_shader_parameter(&"window_power",.62)
	var rose := _lamp(Color("eaa0a2"),1.12)
	# The older workshops have shallow roof plates and a narrow service deck.
	# Their pilasters catch reflections off the facing bank.
	for west: bool in [true,false]:
		var at := Vector3(-15.7,-193.,-25.0) if west else Vector3(75.,-194.,-15.5)
		var top := 180. if west else 179.6
		var size := Vector2(14.,14.) if west else Vector2(41.,18.)
		var corner := 1.6 if west else 2.4
		var house := Tower.new()
		var glazing := offices if west else bonded
		var roof: Material = membrane if west else zinc
		var fascia: Material = steel if west else zinc
		var band := top-25.3 if west else top-19.95
		house.section(Vector2.ZERO,size,corner,0.,steel)
		house.section(Vector2.ZERO,size,corner,band-3.02,glazing)
		house.section(Vector2.ZERO,size,corner,band,casing)
		house.section(Vector2.ZERO,size,corner,top-7.4,glazing)
		house.section(Vector2.ZERO,size,corner,top-5.8,steel)
		house.section(Vector2.ZERO,size,corner,top-2.3,glazing)
		house.section(Vector2.ZERO,size+Vector2(.64,1.10),corner,top-1.8,fascia)
		house.section(Vector2.ZERO,size+Vector2(.64,1.10),corner,top-.3,fascia)
		house.section(Vector2.ZERO,size,corner,top,fascia)
		house.close(Vector2.ZERO,roof)
		var f := house.frame
		if west:
			_roof_plant_house(f,casing,membrane,Vector3(-2.4,top,-3.1),Vector2(6.2,5.),1.95,.64)
			for x: float in [2.2,4.05]:
				f.cylinder(steel,Vector3(x,top-.03,-4.),.47,2.25)
				f.cylinder(steel,Vector3(x,top+2.18,-4.),.62,.25)
			# Local repair around the rain outlet interrupts the continuous felt.
			f.box(membrane_patch,Vector3(3.35,top+.046,2.8),Vector3(4.22,.095,2.14))
			f.box(membrane_patch,Vector3(4.8,top+.046,4.20),Vector3(1.32,.095,.69))
			f.box(steel,Vector3(5.14,top+.08,2.3),Vector3(.46,.16,.74))
		else:
			_roof_plant_house(f,casing,zinc,Vector3(8.3,top,-2.7),Vector2(20.4,8.6),2.18,.77)
			for louver in 4:
				var room := Vector3(-8.2+float(louver)*1.83,top+.83,-4.8)
				f.box(steel,room,Vector3(1.45,1.66,3.76))
				f.box(zinc,room+Vector3.UP*.86,Vector3(1.62,.21,3.86))
		for end: float in [-1.,1.]:
			f.box(fascia,Vector3(0,top+.25,end*(size.y*.5-.45)),Vector3(size.x-3.1,.50,.45))
			f.box(fascia,Vector3(end*(size.x*.5-.45),top+.25,0),Vector3(.45,.50,size.y-3.2))
		var piers := [-4.6,.21,4.6] if west else [-16.9,-8.4,-1.6,7.2,15.05]
		_facade_posts(f,steel,size.y*.5,piers,Vector2(top-43.9,top-2.04),.41 if west else .55)
		var workshop := _mesh(city,&"WestQuayRoof" if west else &"EastQuayRoof",f,at,-3. if west else 4.)
		workshop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var beacon := Vector3(-size.x*.40,top-.82,size.y*.50+.55)
		var diffuser := _lamp(Color("c3e1e2"),1.67 if west else 1.16)
		var fixture := ART.MeshBuilder.new()
		fixture.box(steel,beacon-Vector3.BACK*.30,Vector3(.62,.28,.62))
		fixture.box(diffuser,beacon,Vector3(.44,.15,.14))
		_mesh(workshop,&"ServiceLamp",fixture)
		_fixture_halo(workshop,beacon+Vector3.BACK*.19,Color("99b9cc"),.68)
		if west:
			var raking := LIGHT._wash(workshop,&"ServiceFacadeSpill",beacon+Vector3(.12,-.21,.49),
				beacon+Vector3(3.81,-6.8,-.64),Color("a6dbe4"),22.5,22.,44.,1.24,true)
			raking.spot_attenuation = .72
			LIGHT._fog(workshop,&"ServiceFacadeAir",beacon+Vector3(4.,-6.,3.),
				Vector3(16.,15.,8.5),.021,Color("a5b8c3"),Color.BLACK,Vector3(.44,.47,.48))

	var older_offices := _street_glass(14.,.57,1)
	older_offices.set_shader_parameter(&"window_power",.54)
	var arcade := Tower.new()
	var body := Vector2(31.,19.)
	arcade.section(Vector2.ZERO,body,1.9,-194.,steel)
	arcade.section(Vector2.ZERO,body,1.9,-33.7,older_offices)
	arcade.section(Vector2.ZERO,body,1.9,-31.0,casing)
	arcade.section(Vector2.ZERO,Vector2(29.,17.),1.4,-29.1,precast)
	arcade.section(Vector2.ZERO,Vector2(29.,17.),1.4,-17.3,older_offices)
	arcade.section(Vector2.ZERO,Vector2(29.,17.),1.4,-16.5,precast)
	arcade.close(Vector2.ZERO,ballast)
	var plant := Vector3(-5.6,-16.5,.9)
	_roof_plant_house(arcade.frame,casing,steel,plant,Vector2(14.2,7.1),2.82,.71)
	# A precast access strip crosses the aggregate to the rain outlet.
	arcade.frame.box(precast,Vector3(3.34,-16.428,1.10),Vector3(3.73,.15,7.01))
	arcade.frame.box(precast,Vector3(8.91,-16.426,4.99),Vector3(7.02,.15,1.95))
	arcade.frame.box(steel,Vector3(12.59,-16.39,4.99),Vector3(.62,.21,2.20))
	_facade_posts(arcade.frame,steel,8.5,[-11.5,-6.55,.2,6.8,11.64],Vector2(-29.,-16.75),.58)
	arcade.frame.bar(steel,plant+Vector3.UP*3.43,plant+Vector3.UP*7.15,.17)
	arcade.frame.box(rose,plant+Vector3.UP*7.17,Vector3(.29,.30,.29))
	var quay_arcade := _mesh(city,&"QuayArcade",arcade.frame,Vector3(8.,0.,-16.),3.)
	quay_arcade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var hostel := Tower.new()
	var narrow := Vector2(16.,18.)
	hostel.section(Vector2.ZERO,narrow,1.8,-194.,steel)
	hostel.section(Vector2.ZERO,narrow,1.8,-52.2,offices)
	hostel.section(Vector2.ZERO,narrow,1.8,-49.8,casing)
	hostel.section(Vector2.ZERO,narrow,1.8,-35.,offices)
	hostel.section(Vector2.ZERO,narrow,1.8,-33.3,precast)
	hostel.section(Vector2(-2.,-1.),Vector2(12.,14.),1.2,-32.1,precast)
	hostel.section(Vector2(-2.,-1.),Vector2(12.,14.),1.2,-29.5,precast)
	hostel.close(Vector2(-2.,-1.),precast)
	var hostel_vents := Vector3(-2.1,-29.48,-2.17)
	for i in 3:
		var bottom := hostel_vents+Vector3(float(i-1)*1.92,0.,0.)
		hostel.frame.cylinder(steel,bottom,.51,1.78)
		hostel.frame.cylinder(steel,bottom+Vector3.UP*1.72,.72,.29)
	hostel.frame.box(steel,Vector3(-2.0,-29.44,3.92),Vector3(9.24,.14,.34))
	_facade_posts(hostel.frame,casing,9.,[-5.72,-.5,4.5],Vector2(-52.25,-35.13),.44)
	var narrows_hostel := _mesh(city,&"NarrowsHostel",hostel.frame,Vector3(39.,0.,-20.),-3.)
	narrows_hostel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var storage := Tower.new()
	var plot := Vector2(33.,16.)
	var stores_setback := Vector2(28.4,13.9)
	storage.section(Vector2.ZERO,plot,1.6,-194.,steel)
	storage.section(Vector2.ZERO,plot,1.6,-41.3,older_offices)
	storage.section(Vector2.ZERO,plot,1.6,-38.6,casing)
	storage.section(Vector2.ZERO,plot,1.6,-27.1,bonded)
	storage.section(Vector2.ZERO,plot,1.6,-25.3,casing)
	storage.section(Vector2.ZERO,stores_setback,1.4,-23.6,zinc)
	storage.section(Vector2.ZERO,stores_setback,1.4,-19.,older_offices)
	storage.section(Vector2.ZERO,stores_setback,1.4,-17.3,casing)
	storage.close(Vector2.ZERO,zinc)
	_roof_plant_house(storage.frame,casing,zinc,Vector3(4.5,-17.3,-.9),Vector2(16.,7.7),2.75,.86)
	_facade_posts(storage.frame,casing,8.,[-13.52,-8.31,-.5,7.3,13.07],Vector2(-38.64,-25.4),.54)
	var bonded_storage := _mesh(city,&"EastBondedStorage",storage.frame,Vector3(126.,0.,-18.),6.)
	bonded_storage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

static func _front_bank(city: Node3D) -> void:
	# This quay is across a separate service canal, much closer to the camera.
	# Its uneven dark roofline moves past the commercial roofs during the climb.
	var charcoal := _solid(68.,Finish.CONCRETE)
	charcoal.set_shader_parameter(&"night_shelter",.88)
	var tarred := _solid(66.,Finish.BITUMEN)
	tarred.set_shader_parameter(&"night_shelter",.92)
	tarred.set_shader_parameter(&"roof_finish",.82)
	var mastic := SHEET_FINISH._concrete(SHEET_FINISH.BITUMEN,SHEET_FINISH.BITUMEN_NORMAL,
		SHEET_FINISH.BITUMEN_ROUGH,Color("262e36"),.051,.58)
	var pump_deck := SHEET_FINISH._concrete(SHEET_FINISH.PRECAST,SHEET_FINISH.PRECAST_NORMAL,
		SHEET_FINISH.PRECAST_ROUGH,Color("2d363e"),.086,.43)
	var turbine_skin := _maintenance_sheet(Color("28323a"))
	var dark_glass := _street_glass(74.,.73,2)
	dark_glass.set_shader_parameter(&"night_shelter",.90)
	dark_glass.set_shader_parameter(&"window_power",.10)
	var upper_storeys := _street_glass(49.,.64,1)
	upper_storeys.set_shader_parameter(&"night_shelter",.88)
	upper_storeys.set_shader_parameter(&"window_power",.08)
	var pilot := _lamp(Color("6a9c9e"),.26)
	var customs := Tower.new()
	var footprint := Vector2(32.,14.)
	var customs_penthouse := Vector2(29.4,11.9)
	customs.section(Vector2.ZERO,footprint,1.6,-194.,charcoal)
	customs.section(Vector2.ZERO,footprint,1.6,-28.6,upper_storeys)
	customs.section(Vector2.ZERO,footprint+Vector2(.5,.42),1.65,-27.98,tarred)
	customs.section(Vector2.ZERO,footprint+Vector2(.5,.42),1.65,-26.,tarred)
	customs.section(Vector2(1.2,-.24),customs_penthouse,1.4,-24.4,charcoal)
	customs.section(Vector2(1.2,-.24),customs_penthouse,1.4,-20.8,upper_storeys)
	customs.section(Vector2(1.2,-.24),customs_penthouse,1.4,-17.8,charcoal)
	customs.close(Vector2(1.2,-.24),mastic)
	_roof_plant_house(customs.frame,charcoal,tarred,Vector3(-5.2,-17.8,-.89),Vector2(11.6,8.2),1.78,.62)
	customs.frame.box(charcoal,Vector3(5.6,-16.91,2.58),Vector3(6.1,1.86,3.09))
	customs.frame.box(tarred,Vector3(5.6,-15.96,2.58),Vector3(6.34,.20,3.29))
	customs.frame.box(pilot,Vector3(4.38,-16.33,4.18),Vector3(.16,.16,.16))
	_facade_posts(customs.frame,tarred,7.,[-11.2,-5.91,2.6,11.1],Vector2(-56.6,-28.7),.45)
	var lock_office := _mesh(city,&"LockOffice",customs.frame,Vector3(-17.,0.,49.),-3.5)
	lock_office.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var pump := Tower.new()
	var rectangle := Vector2(16.5,13.)
	var pump_room := Vector2(13.2,10.8)
	pump.section(Vector2.ZERO,rectangle,1.3,-194.,charcoal)
	pump.section(Vector2.ZERO,rectangle,1.3,-25.2,dark_glass)
	pump.section(Vector2.ZERO,rectangle+Vector2(.35,.34),1.34,-24.46,tarred)
	pump.section(Vector2(-.49,-.43),pump_room,1.2,-22.95,charcoal)
	pump.section(Vector2(-.49,-.43),pump_room,1.2,-17.95,charcoal)
	pump.close(Vector2(-.49,-.43),pump_deck)
	pump.frame.box(charcoal,Vector3(-3.0,-16.86,-1.1),Vector3(5.18,2.21,6.4))
	pump.frame.box(tarred,Vector3(-3.0,-15.76,-1.1),Vector3(5.42,.21,6.63))
	for x: float in [1.2,4.02]:
		pump.frame.cylinder(charcoal,Vector3(x,-18.07,-3.4),.83,2.7)
		pump.frame.cylinder(tarred,Vector3(x,-15.53,-3.4),1.03,.37)
	_facade_posts(pump.frame,tarred,6.5,[-5.6,-.85,4.19],Vector2(-47.02,-25.3),.38)
	var lock_pump := _mesh(city,&"LockPumpHouse",pump.frame,Vector3(12.8,0.,46.),4.)
	lock_pump.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var bank := Tower.new()
	var parcel := Vector2(58.,14.)
	bank.section(Vector2.ZERO,parcel,2.2,-194.,charcoal)
	bank.section(Vector2.ZERO,parcel,2.2,-28.5,dark_glass)
	bank.section(Vector2.ZERO,parcel,2.2,-25.2,tarred)
	bank.section(Vector2.ZERO,parcel,2.2,-21.2,dark_glass)
	bank.section(Vector2.ZERO,parcel+Vector2(.52,.31),2.2,-20.63,charcoal)
	bank.section(Vector2.ZERO,parcel+Vector2(.52,.31),2.2,-18.4,tarred)
	bank.section(Vector2(5.,-1.),Vector2(46.,11.),1.7,-17.4,charcoal)
	bank.section(Vector2(5.,-1.),Vector2(46.,11.),1.7,-15.,charcoal)
	bank.close(Vector2(5.,-1.),turbine_skin)
	_roof_plant_house(bank.frame,charcoal,tarred,Vector3(8.4,-15.,-.86),Vector2(23.75,8.0),2.32,.81)
	# The turbine roof's west bay carries a low cable raceway and service cabinet.
	bank.frame.box(charcoal,Vector3(-9.6,-14.66,-1.6),Vector3(8.90,.73,4.1))
	bank.frame.box(turbine_skin,Vector3(-9.6,-14.24,-1.6),Vector3(9.12,.21,4.36))
	for x: float in [-12.24,-10.10,-7.96]:
		bank.frame.box(tarred,Vector3(x,-14.41,.49),Vector3(1.6,.42,.18))
	bank.frame.box(tarred,Vector3(-11.25,-14.52,2.89),Vector3(11.0,.35,.67))
	for x: float in [-15.5,-11.3,-7.15]:
		bank.frame.box(charcoal,Vector3(x,-14.78,2.89),Vector3(.45,.47,.82))
	var wheelhouse := Vector3(21.4,-13.42,-1.67)
	bank.frame.box(charcoal,wheelhouse,Vector3(8.2,3.22,6.05))
	bank.frame.box(tarred,wheelhouse+Vector3.UP*1.65,Vector3(8.42,.26,6.27))
	for x: float in [20.15,23.8]:
		bank.frame.cylinder(charcoal,Vector3(x,-11.79,-2.7),.89,1.56)
		bank.frame.cylinder(tarred,Vector3(x,-10.34,-2.7),1.09,.28)
	bank.frame.box(tarred,Vector3(1.3,-14.69,4.29),Vector3(34.1,.66,.38))
	_facade_posts(bank.frame,tarred,7.,[-23.6,-15.1,-6.63,6.9,17.28,24.1],Vector2(-63.7,-21.25),.58)
	var lock_turbine := _mesh(city,&"LockTurbineHall",bank.frame,Vector3(62.,0.,51.),-4.)
	lock_turbine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var retaining := ART.MeshBuilder.new()
	retaining.box(charcoal,Vector3(105.,-201.4,-26.),Vector3(337.,16.8,111.))
	retaining.box(charcoal,Vector3(140.,-202.8,-155.6),Vector3(404.,19.6,148.6))
	retaining.box(charcoal,Vector3(246.,-203.3,-488.),Vector3(346.,18.,518.))
	# The eastern archive and dispatch foundations meet the harbour raft at x419.
	retaining.box(charcoal,Vector3(459.,-203.6,-408.),Vector3(81.,18.4,194.))
	_mesh(city,&"QuayFoundations",retaining)

static func _forequay_infill(city: Node3D) -> void:
	var stone := _solid(27.,Finish.CONCRETE)
	stone.set_shader_parameter(&"night_shelter",.67)
	stone.set_shader_parameter(&"maintenance_wear",.76)
	var metal := _solid(61.,Finish.STEEL)
	metal.set_shader_parameter(&"night_shelter",.58)
	metal.set_shader_parameter(&"maintenance_wear",.83)
	var tar := _solid(19.,Finish.BITUMEN)
	tar.set_shader_parameter(&"night_shelter",.77)
	tar.set_shader_parameter(&"roof_finish",.86)
	tar.set_shader_parameter(&"maintenance_wear",.91)
	var zinc := _solid(15.,Finish.ZINC)
	zinc.set_shader_parameter(&"night_shelter",.46)
	zinc.set_shader_parameter(&"roof_finish",1.10)
	zinc.set_shader_parameter(&"maintenance_wear",.71)
	var workshop_cover := _maintenance_sheet(Color("5c7071"))
	var seam_cover := _maintenance_sheet(Color("728481"))
	var pipe_finish := SHEET_FINISH._metal(Color("243334"),Color("4d5350"),Vector2(2.6,1.4),0.,.27)
	var access := _lamp(Color("a4c5c8"),.31)
	var safety := _lamp(Color("e0aa73"),.26)
	var inspection := _lamp(Color("a7e0dd"),1.72)
	var bay_bulb := _lamp(Color("ffce98"),1.94)
	# All four parcels share the old caisson but leave separate alleys and rooflines.
	var base := -194.0
	var works := Tower.new()
	var works_size := Vector2(18.2,13.1)
	works.section(Vector2.ZERO,works_size,1.2,base,stone)
	works.section(Vector2.ZERO,works_size,1.2,-35.7,_forequay_glass(27.,.66,0,.16))
	works.section(Vector2.ZERO,works_size,1.2,-32.8,metal)
	works.section(Vector2.ZERO,works_size,1.2,-20.9,_forequay_glass(48.,.56,2,.23))
	works.section(Vector2.ZERO,works_size+Vector2(.45,.46),1.28,-20.3,metal)
	works.section(Vector2.ZERO,works_size+Vector2(.45,.46),1.28,-19.67,zinc)
	works.close(Vector2.ZERO,tar)
	# Parallel pitched bays read as a former machine shop, with a common parapet.
	for x: float in [-4.35,4.35]:
		var foot := Vector3(x,-19.67,-.42)
		_roof_plant_house(works.frame,stone,workshop_cover,foot,Vector2(7.35,10.0),1.25,2.65)
		works.frame.bar(seam_cover,foot+Vector3(-3.64,3.95,0.),foot+Vector3(3.64,3.95,0.),.17)
		for offset: float in [-3.34,-2.35,-1.44,-.50,.48,1.51,2.54,3.31]:
			var ridge := foot+Vector3(offset,3.96,0.)
			for slope: float in [-1.,1.]:
				var eave := foot+Vector3(offset,1.32,slope*4.98)
				works.frame.bar(seam_cover,eave,ridge,.14)
	_facade_posts(works.frame,metal,6.55,[-6.7,-2.2,2.2,6.7],Vector2(-45.7,-20.78),.42)
	works.frame.box(metal,Vector3(-5.4,-23.77,6.60),Vector3(3.3,.38,.34))
	works.frame.box(safety,Vector3(-5.4,-23.78,6.81),Vector3(2.92,.12,.12))
	# The repair bay sits between existing vertical columns. Its shutter is
	# recessed into a casing, below a canopy carried back to those columns.
	works.frame.box(stone,Vector3(4.45,-24.41,6.55),Vector3(3.85,4.64,.50))
	works.frame.box(tar,Vector3(4.45,-24.65,6.83),Vector3(3.49,3.92,.15))
	for slat in 8:
		var elevation := -26.19 + float(slat)*.44
		works.frame.box(metal,Vector3(4.45,elevation,6.95),Vector3(3.36,.14,.16))
	works.frame.box(zinc,Vector3(4.45,-22.05,7.04),Vector3(4.27,.28,1.29))
	for x: float in [2.45,6.45]:
		works.frame.bar(metal,Vector3(x,-23.42,6.56),Vector3(x,-22.11,7.58),.20)
	var bay_hood := Vector3(4.49,-22.28,7.46)
	works.frame.box(metal,bay_hood+Vector3.UP*.11,Vector3(.89,.22,.42))
	works.frame.box(bay_bulb,bay_hood,Vector3(.66,.09,.25))
	var workshop := _forequay_building(city,&"ForequayRepairWorks",works,Vector2(-10.,16.),-3.)
	LIGHT._wash(workshop,&"ShutterTaskLight",bay_hood+Vector3(0.,-.10,.16),Vector3(4.32,-24.83,6.94),
		Color("efba80"),9.8,7.3,44.,.64,true)

	var stores := Tower.new()
	var stores_size := Vector2(16.5,13.9)
	stores.section(Vector2.ZERO,stores_size,1.0,base,stone)
	stores.section(Vector2.ZERO,stores_size,1.0,-49.8,_forequay_glass(78.,.73,1,.17))
	stores.section(Vector2.ZERO,stores_size,1.0,-38.7,stone)
	stores.section(Vector2.ZERO,stores_size,1.0,-27.5,_forequay_glass(23.,.71,0,.20))
	stores.section(Vector2.ZERO,stores_size+Vector2(.62,.40),1.05,-26.76,metal)
	stores.section(Vector2.ZERO,stores_size+Vector2(.62,.40),1.05,-25.90,zinc)
	stores.close(Vector2.ZERO,tar)
	# Back-set compressors keep the front parapet visible from above.
	for x: float in [-4.12,1.55]:
		var cabinet := Vector3(x,-24.82,-2.45)
		stores.frame.box(metal,cabinet,Vector3(4.3,2.21,4.6))
		stores.frame.box(zinc,cabinet+Vector3.UP*1.15,Vector3(4.54,.24,4.84))
		for slot in 4:
			stores.frame.box(tar,cabinet+Vector3(-1.32+float(slot)*.86,.1,2.295),Vector3(.54,1.46,.15))
	stores.frame.box(metal,Vector3(-.1,-24.80,6.37),Vector3(14.4,2.28,.38))
	stores.frame.box(zinc,Vector3(-.1,-23.59,6.37),Vector3(14.55,.14,.52))
	stores.frame.bar(metal,Vector3(6.0,-25.90,-2.3),Vector3(6.0,-20.8,-2.3),.45)
	# Insulation pipes from the two compressors run on saddles and drop into
	# the mechanical storey. The low precast curb supports the valves.
	for seat: Vector2 in [Vector2(-3.0,1.4),Vector2(1.0,1.4),Vector2(3.67,.57)]:
		stores.frame.box(stone,Vector3(seat.x,-25.62,seat.y),Vector3(.69,.63,.89))
		stores.frame.box(metal,Vector3(seat.x,-25.00,seat.y),Vector3(.24,.69,.46))
	stores.frame.box(stone,Vector3(4.89,-25.62,1.4),Vector3(.82,.64,.82))
	var cold_hood := Vector3(3.66,-23.87,5.94)
	stores.frame.box(metal,cold_hood+Vector3(0.,.135,.20),Vector3(.91,.37,.56))
	stores.frame.box(inspection,cold_hood,Vector3(.63,.14,.19))
	var cold_stores := _forequay_building(city,&"ForequayColdStores",stores,Vector2(15.,11.),2.)
	var cooling_light := LIGHT._wash(cold_stores,&"RefrigerationServiceLight",cold_hood+Vector3(0.,-.15,-.20),
		Vector3(1.05,-25.21,1.08),Color("8cdbd9"),19.0,11.8,39.,.86,true)
	cooling_light.spot_attenuation = .82
	var cooling := SERVICE_PIPES.for_section(cold_stores)
	cooling.add_pipe(PackedVector3Array([Vector3(-4.12,-24.61,-.43),Vector3(-4.12,-24.61,1.4),
		Vector3(4.89,-24.61,1.4),Vector3(4.89,-26.02,1.4)]),Transform3D.IDENTITY,pipe_finish,.52)
	cooling.add_pipe(PackedVector3Array([Vector3(1.55,-24.61,-.43),Vector3(1.55,-24.61,.57),
		Vector3(3.67,-24.61,.57),Vector3(3.67,-26.02,.57)]),Transform3D.IDENTITY,pipe_finish,.41)
	cooling.bake()

	var lodge := Tower.new()
	var lodge_size := Vector2(13.1,13.6)
	var return_size := Vector2(10.8,11.2)
	var setback := Vector2(-.54,-.63)
	var apartments := _forequay_glass(43.,.50,1,.25)
	lodge.section(Vector2.ZERO,lodge_size,.84,base,stone)
	lodge.section(Vector2.ZERO,lodge_size,.84,-39.4,apartments)
	lodge.section(Vector2.ZERO,lodge_size,.84,-38.35,metal)
	lodge.section(Vector2.ZERO,lodge_size,.84,-18.5,apartments)
	lodge.section(Vector2.ZERO,lodge_size,.84,-17.58,zinc)
	lodge.section(setback,return_size,.68,-16.5,stone)
	lodge.section(setback,return_size,.68,-13.8,_forequay_glass(44.,.56,1,.22))
	lodge.section(setback,return_size,.68,-12.9,zinc)
	lodge.close(setback,tar)
	_roof_plant_house(lodge.frame,stone,tar,Vector3(-3.5,-12.9,-2.85),Vector2(3.6,3.2),2.4,1.05)
	# A small patched hatch and an asphalt inspection path leave the larger
	# residential roof clear. The side that faces the gap has a low guard.
	lodge.frame.box(stone,Vector3(2.06,-12.76,-1.4),Vector3(3.15,.34,2.28))
	lodge.frame.box(zinc,Vector3(2.06,-12.51,-1.4),Vector3(2.74,.25,1.85))
	lodge.frame.box(metal,Vector3(2.52,-12.34,-1.4),Vector3(.80,.12,.17))
	lodge.frame.box(tar,Vector3(1.5,-12.84,1.48),Vector3(1.45,.15,3.14))
	for x: float in [-2.5,-.25,2.28,4.13]:
		lodge.frame.box(metal,Vector3(x,-12.39,4.47),Vector3(.17,1.07,.19))
	lodge.frame.box(metal,Vector3(.81,-11.87,4.47),Vector3(6.80,.15,.19))
	for y: float in [-29.14,-22.3]:
		lodge.frame.box(metal,Vector3(3.3,y,7.10),Vector3(5.4,.40,1.31))
		lodge.frame.box(zinc,Vector3(3.3,y+.29,7.69),Vector3(5.25,.22,.17))
		for x: float in [1.0,5.75]:
			lodge.frame.bar(metal,Vector3(x,y-1.48,6.77),Vector3(x,y-.13,7.61),.19)
		for x: float in [.75,2.39,4.07,5.89]:
			lodge.frame.box(metal,Vector3(x,y+.64,7.69),Vector3(.115,.85,.15))
		lodge.frame.box(metal,Vector3(3.31,y+1.06,7.69),Vector3(5.26,.13,.18))
	lodge.frame.box(metal,Vector3(2.7,-17.35,6.88),Vector3(4.63,.53,.3))
	lodge.frame.box(access,Vector3(2.7,-17.41,7.10),Vector3(4.24,.115,.18))
	var crew_lodge := _forequay_building(city,&"ForequayCrewLodge",lodge,Vector2(36.,18.),-3.5)
	_forequay_service_link(city,cold_stores,crew_lodge,stone,metal,tar,access)

	var filters := Tower.new()
	var plant_size := Vector2(18.7,12.8)
	filters.section(Vector2.ZERO,plant_size,1.39,base,stone)
	filters.section(Vector2.ZERO,plant_size,1.39,-37.15,_forequay_glass(87.,.74,2,.15))
	filters.section(Vector2.ZERO,plant_size,1.39,-35.5,metal)
	filters.section(Vector2.ZERO,plant_size,1.39,-22.15,stone)
	filters.section(Vector2.ZERO,plant_size+Vector2(.42,.40),1.46,-21.65,metal)
	filters.section(Vector2.ZERO,plant_size+Vector2(.42,.40),1.46,-20.9,zinc)
	filters.close(Vector2.ZERO,tar)
	filters.frame.box(metal,Vector3(-4.6,-19.83,.05),Vector3(5.87,2.23,7.95))
	filters.frame.box(zinc,Vector3(-4.6,-18.64,.05),Vector3(6.10,.28,8.18))
	for station in [Vector2(.05,-2.75),Vector2(4.53,-1.75)]:
		var footing := Vector3(station.x,-20.92,station.y)
		filters.frame.cylinder(metal,footing,1.43,.74)
		filters.frame.cylinder(stone,footing+Vector3.UP*.72,1.08,4.05)
		filters.frame.cylinder(zinc,footing+Vector3.UP*4.72,1.26,.31)
	for vent in 4:
		var x := -5.76+float(vent)*3.84
		filters.frame.box(metal,Vector3(x,-25.65,6.51),Vector3(2.42,2.8,.60))
		filters.frame.box(tar,Vector3(x,-25.43,6.865),Vector3(1.92,2.15,.18))
		for vane in 5:
			var y := -26.26 + float(vane)*.40
			filters.frame.bar(metal,Vector3(x-.92,y,6.99),Vector3(x+.92,y,6.99),.16)
	filters.frame.box(metal,Vector3(-.17,-20.59,.38),Vector3(.55,.67,.62))
	filters.frame.box(metal,Vector3(2.41,-20.59,.38),Vector3(.55,.67,.62))
	var manifold_hood := Vector3(-1.29,-19.18,1.84)
	filters.frame.box(metal,manifold_hood+Vector3(-.18,.08,0.),Vector3(.62,.34,.58))
	filters.frame.box(inspection,manifold_hood,Vector3(.19,.14,.40))
	var filter_works := _forequay_building(city,&"ForequayFilterWorks",filters,Vector2(59.,4.),5.0)
	LIGHT._wash(filter_works,&"ManifoldServiceLight",manifold_hood+Vector3(.18,-.11,0.),
		Vector3(2.88,-20.05,.38),Color("a1d9ce"),13.6,9.4,39.,.51,true)
	var exhaust := SERVICE_PIPES.for_section(filter_works)
	exhaust.add_pipe(PackedVector3Array([Vector3(-.56,-19.40,-2.75),
		Vector3(-1.83,-19.40,-2.75)]),Transform3D.IDENTITY,pipe_finish,.66)
	exhaust.add_pipe(PackedVector3Array([Vector3(4.53,-19.88,-1.10),Vector3(4.53,-19.88,.38),
		Vector3(-1.83,-19.88,.38)]),Transform3D.IDENTITY,pipe_finish,.74)
	exhaust.bake()

static func _forequay_service_link(city: Node3D, stores: Node3D, lodge: Node3D, wall: Material,
		steel: Material, tread: Material, lens: Material) -> void:
	var east := stores.transform * Vector3(8.50,-25.92,2.90)
	var west := lodge.transform * Vector3(-6.55,-25.92,-4.15)
	var span := east.distance_to(west)
	var half := span * .5
	var bridge := ART.MeshBuilder.new()
	bridge.box(tread,Vector3(0.,-.10,0.),Vector3(span+.28,.22,2.03))
	for edge: float in [-.91,.91]:
		bridge.box(steel,Vector3(0.,-.42,edge),Vector3(span+.31,.49,.28))
		bridge.box(steel,Vector3(0.,1.10,edge),Vector3(span,.13,.17))
		for bay in 5:
			var x := lerpf(-half+.17,half-.17,float(bay)/4.)
			bridge.box(steel,Vector3(x,.52,edge),Vector3(.16,1.13,.20))
		for side: float in [-1.,1.]:
			bridge.bar(steel,Vector3(side*(half+.08),-2.13,edge*.79),
				Vector3(side*(half-1.46),-.46,edge*.79),.28)
	# The cold-store end opens onto its roof. Only the lodge end needs a door.
	var head := Vector3(half-.018,0.,0.)
	bridge.box(wall,head+Vector3.UP*1.23,Vector3(.39,2.46,2.14))
	bridge.box(tread,head+Vector3(-.24,1.08,0.),Vector3(.15,2.09,1.28))
	bridge.box(steel,head+Vector3(-.33,1.10,0.),Vector3(.05,1.93,.075))
	bridge.box(steel,head+Vector3(-.36,2.46,0.),Vector3(.92,.17,2.27))
	var lamp := Vector3(half-.57,2.32,.11)
	bridge.box(lens,lamp,Vector3(.41,.15,.48))
	var across := west-east
	var link := _mesh(city,&"ForequayServiceLink",bridge,(east+west)*.5,rad_to_deg(atan2(-across.z,across.x)))
	link.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	LIGHT._wash(link,&"ShieldedLinkLamp",lamp-Vector3.UP*.105,Vector3(half-1.8,-.01,.02),
		Color("b0d7d3"),3.1,5.0,42.,.22,true)

static func _forequay_glass(address: float, occupancy: float, style: int, power: float) -> ShaderMaterial:
	var pane := _street_glass(address,occupancy,style)
	pane.set_shader_parameter(&"night_shelter",.68)
	pane.set_shader_parameter(&"window_power",power)
	return pane

static func _forequay_building(city: Node3D, title: StringName, building: Tower, site: Vector2, angle: float) -> MeshInstance3D:
	var instance := _mesh(city,title,building.frame,Vector3(site.x,0.,site.y),angle)
	instance.set_meta(&"lock_front_infill",true)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return instance

static func _facade_posts(frame: ART.MeshBuilder, material: Material, face: float, bays: Array,
		elevations: Vector2, width: float) -> void:
	# Face-mounted uprights bind several storeys to one structural bay.
	var middle := (elevations.x+elevations.y)*.5
	var height := elevations.y-elevations.x
	for x: float in bays:
		frame.box(material,Vector3(x,middle,face+.085),Vector3(width,height,.34))

static func _roof_plant_house(frame: ART.MeshBuilder, wall: Material, cover: Material, at: Vector3,
		footprint: Vector2, eave: float, ridge: float) -> void:
	# The two roof slopes and solid end walls cap an equipment room.
	var half := footprint*.5
	frame.box(wall,at+Vector3.UP*(eave*.5-.025),Vector3(footprint.x,eave+.05,footprint.y))
	var near_left := at+Vector3(-half.x,eave,half.y)
	var near_right := at+Vector3(half.x,eave,half.y)
	var far_left := at+Vector3(-half.x,eave,-half.y)
	var far_right := at+Vector3(half.x,eave,-half.y)
	var apex_left := at+Vector3(-half.x,eave+ridge,0.)
	var apex_right := at+Vector3(half.x,eave+ridge,0.)
	frame.quad(cover,near_left,near_right,apex_right,apex_left,Vector3(0.,half.y,ridge))
	frame.quad(cover,apex_left,apex_right,far_right,far_left,Vector3(0.,half.y,-ridge))
	frame._tri(wall,near_left,apex_left,far_left,Vector3.LEFT,Vector2.INF,Vector2.INF,Vector2.INF)
	frame._tri(wall,far_right,apex_right,near_right,Vector3.RIGHT,Vector2.INF,Vector2.INF,Vector2.INF)

static func _east_cooling_works(city: Node3D) -> void:
	var casing := _finish(false,91.)
	casing.set_shader_parameter(&"night_shelter",.28)
	var coping := _finish(false,95.)
	coping.set_shader_parameter(&"roof_finish",1.26)
	var chambers := _finish(true,77.,.54,1)
	chambers.set_shader_parameter(&"window_power",.61)
	var relay_rooms := _finish(true,78.,.60)
	relay_rooms.set_shader_parameter(&"window_power",.59)
	var tower := Tower.new()
	var shaft := Vector2(25.4,21.5)
	var setback := Vector2(-2.15,-1.60)
	var crest := Vector2(19.8,16.2)
	# Its own foundation is set into CityStreets at -91 m, outside the quay.
	tower.section(Vector2.ZERO,shaft,2.1,-91.18,casing)
	tower.section(Vector2.ZERO,shaft,2.1,158.,chambers)
	tower.section(Vector2.ZERO,shaft,2.1,161.,casing)
	tower.section(Vector2.ZERO,shaft,2.1,199.6,chambers)
	tower.section(Vector2.ZERO,shaft,2.1,203.0,casing)
	tower.section(setback,crest,1.7,206.4,coping)
	tower.section(setback,crest,1.7,220.7,relay_rooms)
	tower.section(setback,crest+Vector2(.6,.6),1.8,221.6,coping)
	tower.close(setback,coping)
	_facade_posts(tower.frame,casing,10.75,[-9.3,-5.65,1.6,7.3],Vector2(169.8,201.9),.66)
	var plant := Vector3(-5.35,221.6,-1.55)
	_roof_plant_house(tower.frame,casing,coping,plant,Vector2(9.8,7.6),3.65,1.12)
	for stack: Vector3 in [Vector3(4.1,8.1,-3.1),Vector3(3.55,5.4,2.4)]:
		var socket := Vector3(stack.x,221.59,stack.z)
		tower.frame.cylinder(casing,socket,1.12,stack.y)
		tower.frame.cylinder(coping,socket+Vector3.UP*(stack.y-.21),1.39,.38)
	_mesh(city,&"EastCoolingWorks",tower.frame,Vector3(718.,0.,-525.),7.)

static func _harbour_vents(city: Node3D) -> void:
	# Each apparatus is anchored to a flat face of an existing occupied roof.
	# Their narrow profiles cover opposite parts of the gap in the district.
	var shell := _finish(false,76.)
	var collar := _finish(false,82.)
	var window := _lamp(Color("9aa7a1"),.34)
	var exchange := city.get_node(^"HarborDistrict/WedgeTower") as MeshInstance3D
	var exchange_roof := _roof_contact(city,exchange,Vector2(50.49,-314.24))
	if exchange_roof.is_finite():
		var shaft := ART.MeshBuilder.new()
		shaft.box(collar,Vector3(0,.04,0),Vector3(1.98,.35,2.16))
		shaft.box(shell,Vector3(0,11.58,0),Vector3(1.74,23.02,1.74))
		shaft.box(collar,Vector3(0,5.2,0),Vector3(2.12,.65,2.12))
		shaft.box(collar,Vector3(0,14.66,0),Vector3(2.06,.49,2.0))
		shaft.box(shell,Vector3(0,23.61,0),Vector3(3.4,2.98,2.77))
		shaft.box(collar,Vector3(0,25.16,0),Vector3(3.74,.40,3.02))
		for rib in 4:
			shaft.box(collar,Vector3(0,22.7+float(rib)*.53,1.44),Vector3(2.88,.20,.24))
		shaft.box(window,Vector3(0,19.57,.92),Vector3(.62,.82,.15))
		_mesh(city,&"ExchangeRoofVent",shaft,exchange_roof)

	var fog_tower := city.get_node(^"Backdrop/FogTower04") as MeshInstance3D
	var west := _roof_contact(city,fog_tower,Vector2(148.5,-923.5))
	var east := _roof_contact(city,fog_tower,Vector2(156.0,-923.5))
	if west.is_finite() and east.is_finite():
		var base := (west+east)*.5
		base.y = maxf(west.y,east.y)
		var fans := ART.MeshBuilder.new()
		for foot: Vector3 in [west,east]:
			var seat := foot-base
			fans.box(collar,seat,Vector3(3.95,.64,4.2))
			fans.cylinder(shell,seat-Vector3.UP*.11,1.65,18.9-seat.y)
			fans.cylinder(collar,Vector3(seat.x,17.95,seat.z),2.21,2.02)
			fans.cylinder(shell,Vector3(seat.x,19.87,seat.z),2.35,.56)
			fans.box(window,Vector3(seat.x,15.6,seat.z+1.66),Vector3(.82,.61,.24))
		fans.box(shell,Vector3(0,12.85,0),Vector3(east.x-west.x+.11,1.68,2.18))
		_mesh(city,&"FogTowerServiceExhaust",fans,base)

static func _roof_contact(city: Node3D, roof: MeshInstance3D, site: Vector2) -> Vector3:
	var triangles := roof.mesh.generate_triangle_mesh()
	if triangles==null:
		return Vector3.INF
	var lifted := (city.global_transform.affine_inverse()*roof.global_transform)
	var from_city := lifted.affine_inverse()
	var upper: AABB = lifted*roof.get_aabb()
	var hit := triangles.intersect_ray(
		from_city*Vector3(site.x,upper.end.y+2.,site.y),from_city.basis*Vector3.DOWN)
	if hit.is_empty() or absf(Vector3(hit.normal).y)<.95:
		return Vector3.INF
	return lifted*Vector3(hit.position)

static func _street_light_wall(parent: Node3D, label: StringName, at: Vector3, size: Vector3,
		yaw: float, ground_tint: Color, upper_tint: Color, extinction: float, priority: int) -> void:
	var shell := BoxMesh.new()
	shell.size = size
	var air := ShaderMaterial.new()
	air.shader = LIGHT_WALL
	air.render_priority = priority
	air.set_shader_parameter(&"half_size", size * .5)
	air.set_shader_parameter(&"ground_light", ground_tint)
	air.set_shader_parameter(&"upper_light", upper_tint)
	air.set_shader_parameter(&"extinction", extinction)
	var wall := MeshInstance3D.new()
	wall.name = label
	wall.mesh = shell
	wall.material_override = air
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	wall.position = at
	wall.rotation_degrees.y = yaw
	parent.add_child(wall)

static func _water_tower(f: ART.MeshBuilder, steel: Material, zinc: Material, base: Vector3,
		radius: float, leg_h: float, tank_h: float) -> void:
	var deck_y := base.y + leg_h
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var foot := base + Vector3(sx * radius * 0.92, 0.0, sz * radius * 0.92)
			var head := Vector3(base.x + sx * radius * 0.72, deck_y, base.z + sz * radius * 0.72)
			f.bar(steel, foot, head, 0.24)
			f.box(steel, foot + Vector3.UP * 0.16, Vector3(0.55, 0.32, 0.55))
	# Cross-bracing on front and back trestles
	f.bar(steel, base + Vector3(-radius * 0.85, leg_h * 0.15, radius * 0.85),
		base + Vector3(radius * 0.78, leg_h * 0.85, radius * 0.78), 0.14)
	f.bar(steel, base + Vector3(radius * 0.85, leg_h * 0.15, radius * 0.85),
		base + Vector3(-radius * 0.78, leg_h * 0.85, radius * 0.78), 0.14)
	f.cylinder(steel, Vector3(base.x, deck_y, base.z), radius * 1.12, 0.26)
	f.cylinder(zinc, Vector3(base.x, deck_y + 0.24, base.z), radius, tank_h)
	f.cylinder(steel, Vector3(base.x, deck_y + tank_h + 0.24, base.z), radius * 1.08, 0.34)
	f.cylinder(steel, Vector3(base.x, deck_y + tank_h + 0.56, base.z), radius * 0.65, 0.45)

static func _steam_plume(parent: Node3D, label: StringName, at: Vector3, tint: Color, scale_m := 1.0) -> void:
	var particles := GPUParticles3D.new()
	particles.name = label
	particles.position = at
	particles.amount = 14
	particles.lifetime = 5.4
	particles.preprocess = 4.0
	particles.visibility_aabb = AABB(Vector3(-12.0, -2.0, -12.0), Vector3(24.0, 28.0, 24.0))
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(0.65 * scale_m, 0.25, 0.65 * scale_m)
	proc.direction = Vector3(0.28, 1.0, -0.14).normalized()
	proc.spread = 16.0
	proc.initial_velocity_min = 1.6 * scale_m
	proc.initial_velocity_max = 2.8 * scale_m
	proc.gravity = Vector3(0.18, 0.22, -0.08)
	proc.scale_min = 1.4 * scale_m
	proc.scale_max = 3.2 * scale_m
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(tint.r, tint.g, tint.b, 0.0),
		Color(tint.r, tint.g, tint.b, 0.25),
		Color(tint.r, tint.g, tint.b, 0.13),
		Color(tint.r, tint.g, tint.b, 0.0),
	])
	var color_ramp := GradientTexture1D.new()
	color_ramp.gradient = grad
	proc.color_ramp = color_ramp
	particles.process_material = proc
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6 * scale_m, 2.6 * scale_m)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(float(x) - 15.5, float(y) - 15.5).length() / 15.5
			var a := pow(clampf(1.0 - d, 0.0, 1.0), 2.1)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	mat.albedo_texture = ImageTexture.create_from_image(img)
	quad.material = mat
	particles.draw_pass_1 = quad
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(particles)

static func _midground_exo_structures(city: Node3D) -> void:
	# Architectural exterior exoskeleton details breaking box corners on hero midground towers:
	# zig-zag fire escapes, vertical refrigerant riser bundles, AC banks, freight shafts & sign catwalks.
	var steel := _solid(39., Finish.STEEL)
	steel.set_shader_parameter(&"night_shelter", 0.42)
	var zinc := _solid(73., Finish.ZINC)
	zinc.set_shader_parameter(&"night_shelter", 0.38)
	var amber_ind := _lamp(Color("f0ac62"), 1.35)
	var cyan_ind := _lamp(Color("78d0dc"), 1.25)

	# 1. CanalPrintworks (36x27, east wall x=+18, west wall x=-18, front z=+13.5)
	var printer := city.get_node_or_null(^"CanalPrintworks") as Node3D
	var emerald_pad := _lamp(Color("52e2b4"), 1.65)
	if printer != null:
		var pf := ART.MeshBuilder.new()
		# East canyon external zig-zag steel fire escape & landings (y=-22..+22)
		for lvl in 6:
			var y := -20.0 + float(lvl) * 7.6
			pf.box(steel, Vector3(19.1, y, 2.2), Vector3(2.1, 0.26, 9.6))
			pf.box(steel, Vector3(20.1, y + 0.65, 2.2), Vector3(0.14, 1.15, 9.6))
			for pz: float in [-2.4, 2.2, 6.8]:
				pf.bar(steel, Vector3(18.0, y - 1.5, pz), Vector3(20.0, y, pz), 0.18)
			if lvl < 5:
				var z_lo := -1.8 if lvl % 2 == 0 else 6.2
				var z_hi := 6.2 if lvl % 2 == 0 else -1.8
				pf.bar(steel, Vector3(19.5, y + 0.1, z_lo), Vector3(19.5, y + 7.6, z_hi), 0.28)
			if lvl % 2 == 1:
				pf.box(amber_ind, Vector3(18.3, y + 2.2, 6.2), Vector3(0.24, 0.28, 0.65))
		# West corner 3-pipe vertical industrial refrigerant riser bundle + collar clamps
		for rz: float in [7.2, 8.8, 10.4]:
			pf.bar(steel, Vector3(-18.45, -28.0, rz), Vector3(-18.45, 31.8, rz), 0.56)
			for cy in range(-22, 30, 8):
				pf.box(zinc, Vector3(-18.35, float(cy), rz), Vector3(0.88, 0.42, 0.88))
		# Front facade AC condenser banks tucked under clerestory & beside SEEKFREE
		for ax: float in [-13.0, -9.8, 5.2, 8.4]:
			pf.box(zinc, Vector3(ax, 18.8, 14.15), Vector3(1.85, 1.25, 1.1))
			pf.box(steel, Vector3(ax, 18.1, 14.0), Vector3(2.1, 0.18, 1.3))
		# Rooftop east industrial chiller louver bay & canyon-overhanging jib crane breaking flat roofline
		pf.box(steel, Vector3(9.4, 42.1, -6.2), Vector3(6.8, 3.0, 5.4))
		pf.box(zinc, Vector3(9.4, 43.7, -6.2), Vector3(7.1, 0.34, 5.7))
		pf.bar(steel, Vector3(11.8, 43.6, -6.2), Vector3(11.8, 50.8, -6.2), 0.44)
		pf.bar(steel, Vector3(11.8, 50.4, -6.2), Vector3(21.5, 48.2, -3.5), 0.28)
		pf.bar(steel, Vector3(11.8, 50.8, -6.2), Vector3(7.5, 48.0, -6.2), 0.22)
		pf.box(steel, Vector3(7.2, 47.6, -6.2), Vector3(2.2, 1.3, 1.6))
		pf.bar(steel, Vector3(20.6, 48.3, -3.7), Vector3(20.6, 41.5, -3.7), 0.10)
		pf.box(amber_ind, Vector3(21.4, 48.2, -3.5), Vector3(0.36, 0.36, 0.36))
		var pm := _mesh(printer, &"PrintworksExoRig", pf)
		pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	# 2. CanalTelegraph (27x24, west canyon wall x=-13.5, front z=+12.0)
	var post := city.get_node_or_null(^"CanalTelegraph") as Node3D
	if post != null:
		var tf := ART.MeshBuilder.new()
		# Cantilevered service balconies & exhaust ducts along the west canyon flank facing the skybridge
		for lvl in 5:
			var y := -18.0 + float(lvl) * 6.8
			tf.box(steel, Vector3(-14.5, y, 2.5), Vector3(2.0, 0.28, 8.8))
			tf.box(steel, Vector3(-15.45, y + 0.55, 2.5), Vector3(0.14, 1.0, 8.8))
			tf.box(zinc, Vector3(-14.2, y + 0.85, 0.4 if lvl % 2 == 0 else 4.6), Vector3(1.25, 1.25, 2.2))
			if lvl % 2 == 0:
				tf.box(cyan_ind, Vector3(-13.75, y + 1.9, 5.8), Vector3(0.22, 0.22, 0.58))
		# Heavy twin exhaust elbow pipe wrapping upper west cornice
		tf.bar(steel, Vector3(-14.0, -24.0, 9.6), Vector3(-14.0, 17.5, 9.6), 0.65)
		tf.bar(steel, Vector3(-14.0, 17.5, 9.6), Vector3(-10.5, 19.6, 9.6), 0.55)
		# Front facade architectural relief breaking up the lower warm-brown wall (clear of 潮丸水産24 & 鳥天狗):
		# Right corner heavy galvanized vertical square exhaust duct chase (x=+12.2, z=+12.55)
		tf.box(zinc, Vector3(12.25, -10.5, 12.58), Vector3(1.38, 46.5, 1.22))
		for dy in range(-30, 14, 6):
			tf.box(steel, Vector3(12.25, float(dy), 12.64), Vector3(1.68, 0.44, 1.44))
		tf.box(steel, Vector3(11.3, -24.2, 12.55), Vector3(2.6, 1.1, 1.05))
		# Left corner external caged vertical maintenance ladder (x=-11.45, z=+12.48)
		for lx: float in [-11.82, -11.08]:
			tf.bar(steel, Vector3(lx, -33.0, 12.48), Vector3(lx, 13.5, 12.48), 0.14)
		for ly in range(-31, 13, 3):
			tf.bar(steel, Vector3(-11.82, float(ly), 12.48), Vector3(-11.08, float(ly), 12.48), 0.08)
			if ly % 6 == 0:
				tf.box(steel, Vector3(-11.45, float(ly), 12.92), Vector3(1.15, 0.14, 0.92))
		# Lower horizontal maintenance catwalk + handrail directly below 鳥天狗 (y=-21.4) + staggered AC cages
		tf.box(steel, Vector3(0.2, -21.4, 13.05), Vector3(20.6, 0.30, 2.05))
		tf.bar(steel, Vector3(-10.0, -20.35, 14.02), Vector3(10.4, -20.35, 14.02), 0.13)
		for bx: float in [-9.6, -4.4, 0.8, 6.0, 10.1]:
			tf.bar(steel, Vector3(bx, -23.3, 12.05), Vector3(bx, -21.45, 13.95), 0.22)
			tf.box(steel, Vector3(bx, -20.88, 14.02), Vector3(0.14, 1.05, 0.14))
		for ac_spec: Array in [[-7.4, -25.4], [-1.2, -26.2], [5.8, -25.2], [-4.8, -30.2], [3.6, -30.0]]:
			var ax: float = float(ac_spec[0])
			var ay: float = float(ac_spec[1])
			tf.box(zinc, Vector3(ax, ay, 12.68), Vector3(2.35, 1.42, 1.22))
			tf.box(steel, Vector3(ax, ay - 0.78, 12.62), Vector3(2.65, 0.20, 1.38))
			tf.box(steel, Vector3(ax, ay + 0.05, 13.31), Vector3(1.85, 0.92, 0.09))
		# Compact shielded cool-cyan bulkhead worklights mounted under the catwalk
		for wx: float in [-5.8, 4.6]:
			tf.box(steel, Vector3(wx, -21.72, 13.25), Vector3(1.05, 0.26, 0.65))
			tf.box(cyan_ind, Vector3(wx, -21.86, 13.28), Vector3(0.76, 0.12, 0.32))
		var tm := _mesh(post, &"TelegraphExoRig", tf)
		tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# Cool cyan shadow-casting downlights carving vertical shadow relief across the lower warm wall
		for wx: float in [-5.8, 4.6]:
			var bl := LIGHT._wash(post, &"TelegraphLowerBulkhead", Vector3(wx, -22.0, 13.5),
				Vector3(wx + 0.6, -31.5, 12.1), Color("82dce8"), 7.4, 14.5, 42.0, 0.42, true)
			bl.spot_attenuation = 0.95

	# 3. Converter (Rect2(73, -130, 48, 33), front z=-97, west wall x=73, top y=36)
	var cf := ART.MeshBuilder.new()
	# External vertical freight lift shaft cage bolted along Converter's west flank (x=72.0) + hoist motor cap
	for sx: float in [70.2, 72.8]:
		for sz: float in [-108.5, -102.5]:
			cf.bar(steel, Vector3(sx, -36.0, sz), Vector3(sx, 36.2, sz), 0.42)
	for sy in range(-32, 36, 8):
		var y := float(sy)
		cf.box(steel, Vector3(71.5, y, -105.5), Vector3(2.9, 0.34, 6.4))
		cf.bar(steel, Vector3(70.2, y, -108.5), Vector3(70.2, y + 8.0, -102.5), 0.22)
		if sy % 16 == 0:
			cf.box(amber_ind, Vector3(70.1, y + 1.8, -105.5), Vector3(0.22, 0.36, 2.4))
	cf.box(steel, Vector3(71.9, 37.3, -105.5), Vector3(3.9, 2.4, 7.0))
	cf.box(zinc, Vector3(71.9, 38.6, -105.5), Vector3(4.2, 0.32, 7.3))
	# Horizontal maintenance catwalks with handrails beneath QUASAR & RAMEN signs
	for cat_y: float in [4.5, -11.4]:
		var x0 := 89.5 if cat_y > 0.0 else 90.0
		var x1 := 118.5 if cat_y > 0.0 else 112.0
		var mid_x := (x0 + x1) * 0.5
		cf.box(steel, Vector3(mid_x, cat_y, -95.2), Vector3(x1 - x0, 0.28, 2.1))
		cf.bar(steel, Vector3(x0, cat_y + 1.05, -94.2), Vector3(x1, cat_y + 1.05, -94.2), 0.14)
		for bx: float in [x0 + 1.2, mid_x - 5.0, mid_x + 5.0, x1 - 1.2]:
			cf.bar(steel, Vector3(bx, cat_y - 1.9, -96.8), Vector3(bx, cat_y, -94.3), 0.22)
			cf.box(steel, Vector3(bx, cat_y + 0.55, -94.2), Vector3(0.14, 1.05, 0.14))
	# Converter rooftop elevated H-Pad deck + 4 emerald-cyan approach corner beacons + chiller cowls
	cf.box(steel, Vector3(98.0, 36.7, -116.0), Vector3(15.5, 0.72, 12.2))
	for hx: float in [90.6, 105.4]:
		for hz: float in [-121.6, -110.4]:
			cf.bar(steel, Vector3(hx, 35.8, hz), Vector3(hx, 36.7, hz), 0.42)
			cf.box(emerald_pad, Vector3(hx, 37.22, hz), Vector3(0.58, 0.34, 0.58))
	cf.box(zinc, Vector3(95.0, 37.1, -116.0), Vector3(0.7, 0.08, 5.4))
	cf.box(zinc, Vector3(101.0, 37.1, -116.0), Vector3(0.7, 0.08, 5.4))
	cf.box(zinc, Vector3(98.0, 37.1, -116.0), Vector3(5.6, 0.08, 0.7))
	# High-level overhead industrial steam & utility pipe bridge spanning CanalTelegraph (x=65) <-> Converter (x=73)
	for py: float in [7.2, 9.8]:
		cf.bar(steel, Vector3(64.5, py, -112.4), Vector3(73.4, py, -112.4), 0.34)
		cf.bar(steel, Vector3(64.5, py, -109.6), Vector3(73.4, py, -109.6), 0.34)
	for pz: float in [-111.7, -110.3]:
		cf.bar(zinc, Vector3(64.5, 8.4, pz), Vector3(73.4, 8.4, pz), 0.52)
	for bx_s: float in [66.5, 69.0, 71.5]:
		cf.bar(steel, Vector3(bx_s, 7.2, -112.4), Vector3(bx_s + 1.8, 9.8, -112.4), 0.16)
		cf.box(steel, Vector3(bx_s, 8.4, -111.0), Vector3(0.28, 1.35, 2.7))
	cf.box(amber_ind, Vector3(69.0, 6.85, -109.55), Vector3(1.2, 0.24, 0.22))
	var cm := _mesh(city, &"ConverterExoRig", cf)
	cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_steam_plume(city, &"AlleyPipeBridgeSteam", Vector3(68.8, 9.2, -111.0), Color("c4dae0"), 0.85)

static func _pulsing_beacon(parent: Node3D, at: Vector3, size_m: float, phase: float) -> void:
	var flare := MeshInstance3D.new()
	flare.name = &"AviationBeaconFlare"
	var quad := QuadMesh.new()
	quad.size = Vector2(size_m, size_m)
	flare.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = BEACON_FLARE
	flare.material_override = mat
	flare.position = at
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare.set_instance_shader_parameter(&"phase", phase)
	parent.add_child(flare, true)

static func _puddle_glint(parent: Node3D, at: Vector3, size: Vector2, yaw_deg: float, tint: Color) -> void:
	var decal := MeshInstance3D.new()
	decal.name = &"RoofRainPuddle"
	var mesh := PlaneMesh.new()
	mesh.size = size
	decal.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("040609")
	mat.roughness = 0.08
	mat.metallic = 0.18
	mat.metallic_specular = 0.85
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 0.055
	decal.material_override = mat
	decal.position = at
	decal.rotation_degrees.y = yaw_deg
	decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(decal, true)

static func _fan_rotor(parent: Node3D, at: Vector3, radius: float, mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = &"CoolingFanRotor"
	pivot.position = at
	var f := ART.MeshBuilder.new()
	f.cylinder(mat, Vector3(0.0, -0.14, 0.0), radius * 0.22, 0.28)
	for b in 4:
		var ang := float(b) * PI * 0.5
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-sin(ang), 0.0, cos(ang))
		var p0 := dir * (radius * 0.18) - side * (radius * 0.16)
		var p1 := dir * (radius * 0.94) - side * (radius * 0.22)
		var p2 := dir * (radius * 0.94) + side * (radius * 0.22)
		var p3 := dir * (radius * 0.18) + side * (radius * 0.16)
		var lift := Vector3.UP * 0.10
		f.quad(mat, p0, p1, p2 + lift, p3 + lift, Vector3.UP)
	var mesh := MeshInstance3D.new()
	mesh.mesh = f.bake()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(mesh)
	parent.add_child(pivot, true)
	return pivot

static func _radar_scanner(parent: Node3D, at: Vector3, span: float, mat: Material, lamp: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = &"HarbourRadarScanner"
	pivot.position = at
	var f := ART.MeshBuilder.new()
	f.cylinder(mat, Vector3(0.0, -1.6, 0.0), 0.34, 1.8)
	f.box(mat, Vector3(0.0, 0.25, 0.0), Vector3(span, 0.42, 0.65))
	f.box(mat, Vector3(0.0, 0.52, -0.22), Vector3(span * 0.92, 0.55, 0.16))
	f.box(lamp, Vector3(span * 0.48, 0.25, 0.34), Vector3(0.24, 0.24, 0.16))
	var mesh := MeshInstance3D.new()
	mesh.mesh = f.bake()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	pivot.add_child(mesh)
	parent.add_child(pivot, true)
	return pivot

static func _canyon_monorail(parent: Node3D, steel: Material, amber: Material, red_lamp: Material) -> Node3D:
	# Armored industrial cargo monorail shuttle gliding steadily through the golden canyon skybridge gap.
	var shuttle := Node3D.new()
	shuttle.name = &"CanyonMonorailShuttle"
	var f := ART.MeshBuilder.new()
	f.box(steel, Vector3(0.0, 0.95, 0.0), Vector3(11.4, 2.25, 2.55))
	f.box(steel, Vector3(0.0, 2.22, 0.0), Vector3(8.8, 0.42, 2.0))
	f.box(steel, Vector3(-2.8, -0.25, 0.0), Vector3(2.4, 0.48, 2.1))
	f.box(steel, Vector3(2.8, -0.25, 0.0), Vector3(2.4, 0.48, 2.1))
	# Illuminated side cabin slits + warm amber nose headlamp + crimson tail light
	for wx: float in [-3.4, -1.2, 1.0, 3.2]:
		f.box(amber, Vector3(wx, 1.15, 1.31), Vector3(1.45, 0.44, 0.08))
	f.box(amber, Vector3(5.74, 0.92, 0.0), Vector3(0.14, 0.52, 1.65))
	f.box(red_lamp, Vector3(-5.74, 0.92, 0.0), Vector3(0.14, 0.44, 1.55))
	var body := MeshInstance3D.new()
	body.mesh = f.bake()
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shuttle.add_child(body)
	var head := SpotLight3D.new()
	head.position = Vector3(5.9, 0.92, 0.0)
	head.basis = Basis.looking_at(Vector3(1.0, -0.15, 0.0))
	head.light_color = Color("ffc984")
	head.light_energy = 7.5
	head.spot_range = 28.0
	head.spot_angle = 32.0
	head.light_volumetric_fog_energy = 1.8
	head.shadow_enabled = false
	shuttle.add_child(head)
	parent.add_child(shuttle)
	return shuttle

static func _canyon_drizzle(parent: Node3D, at: Vector3, extents: Vector3, tint: Color, amount := 90) -> void:
	var rain := GPUParticles3D.new()
	rain.name = &"LitZoneNightDrizzle"
	rain.position = at
	rain.amount = amount
	rain.lifetime = 1.65
	rain.preprocess = 1.5
	rain.visibility_aabb = AABB(-extents * 1.5, extents * 3.0)
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = extents
	proc.direction = Vector3(0.14, -1.0, 0.04).normalized()
	proc.spread = 3.0
	proc.initial_velocity_min = 18.0
	proc.initial_velocity_max = 26.0
	proc.gravity = Vector3.ZERO
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	grad.colors = PackedColorArray([
		Color(tint.r, tint.g, tint.b, 0.0),
		Color(tint.r, tint.g, tint.b, 0.16),
		Color(tint.r, tint.g, tint.b, 0.14),
		Color(tint.r, tint.g, tint.b, 0.0),
	])
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	proc.color_ramp = ramp
	rain.process_material = proc
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 2.25)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color.WHITE
	quad.material = mat
	rain.draw_pass_1 = quad
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(rain, true)

static func _industrial_rooftops_and_lighting(city: Node3D) -> void:
	# Furnish foreground & midground roofs with authentic dark-silhouette industrial details,
	# tight localized work pools (preserving dark foreground framing!), red aviation beacons, cables & steam.
	var steel := _solid(37., Finish.STEEL)
	steel.set_shader_parameter(&"night_shelter", 0.72)
	var zinc := _solid(71., Finish.ZINC)
	zinc.set_shader_parameter(&"night_shelter", 0.68)
	zinc.set_shader_parameter(&"roof_finish", 1.12)
	var amber_lens := _lamp(Color("f2b266"), 1.65)
	var cyan_lens := _lamp(Color("84d4e0"), 1.45)
	var louver_cyan := _lamp(Color("78cbd8"), 1.05)
	var louver_amber := _lamp(Color("e8a65a"), 1.08)
	var red_beacon := _lamp(Color("f04832"), 2.65)
	var f := ART.MeshBuilder.new()

	# 1. LockOffice (-17, -17.8, 49): Elevated water tower + sodium inspection mast
	_water_tower(f, steel, zinc, Vector3(-24.8, -17.8, 48.2), 2.1, 3.2, 3.6)
	f.box(steel, Vector3(-11.2, -16.4, 52.8), Vector3(0.45, 2.8, 0.45))
	f.box(amber_lens, Vector3(-11.2, -14.95, 52.55), Vector3(0.75, 0.24, 0.45))
	# 2. LockPumpHouse (12.8, -17.95, 46): Louvered pump skylight bay with steel mullions & rain hood (no flat color block!)
	f.box(steel, Vector3(13.2, -17.35, 47.4), Vector3(4.8, 1.15, 2.4))
	f.box(zinc, Vector3(13.2, -16.76, 47.62), Vector3(5.05, 0.16, 2.88))
	f.box(louver_cyan, Vector3(13.2, -17.28, 48.61), Vector3(3.75, 0.46, 0.10))
	for mx: float in [11.35, 12.1, 12.85, 13.55, 14.3, 15.05]:
		f.box(steel, Vector3(mx, -17.28, 48.69), Vector3(0.14, 0.56, 0.18))
	f.box(steel, Vector3(13.2, -17.28, 48.70), Vector3(3.95, 0.11, 0.16))
	f.box(steel, Vector3(16.6, -15.4, 44.8), Vector3(0.35, 5.1, 0.35))
	f.box(red_beacon, Vector3(16.6, -12.75, 44.8), Vector3(0.42, 0.42, 0.42))
	# 3. LockTurbineHall (62, -15.0, 51): Twin cooling fan drums, radio lattice & warm roof lamps
	for fx: float in [44.5, 48.8, 53.1]:
		f.box(steel, Vector3(fx, -13.9, 51.2), Vector3(3.1, 2.1, 3.2))
		f.cylinder(zinc, Vector3(fx, -12.85, 51.2), 1.15, 0.55)
	f.bar(steel, Vector3(84.2, -11.7, 48.5), Vector3(84.2, -2.5, 48.5), 0.28)
	f.bar(steel, Vector3(82.4, -5.2, 48.5), Vector3(86.0, -5.2, 48.5), 0.18)
	f.box(red_beacon, Vector3(84.2, -2.2, 48.5), Vector3(0.48, 0.52, 0.48))
	for lx: float in [41.0, 74.5]:
		f.box(steel, Vector3(lx, -13.4, 55.6), Vector3(0.42, 3.2, 0.42))
		f.box(amber_lens, Vector3(lx, -11.9, 55.2), Vector3(0.95, 0.26, 0.55))
	# 4. QuayArcade (8, -16.5, -16): Braced water tank + louvered rooftop control kiosk (framed mullions + overhang!)
	_water_tower(f, steel, zinc, Vector3(16.2, -16.5, -18.5), 2.2, 3.4, 3.8)
	f.box(steel, Vector3(4.5, -15.2, -10.8), Vector3(5.6, 2.5, 3.2))
	f.box(zinc, Vector3(4.5, -13.92, -10.55), Vector3(5.95, 0.20, 3.72))
	f.box(louver_amber, Vector3(4.5, -14.9, -9.17), Vector3(4.15, 0.70, 0.10))
	for qx: float in [2.45, 3.28, 4.10, 4.90, 5.72, 6.55]:
		f.box(steel, Vector3(qx, -14.9, -9.09), Vector3(0.16, 0.80, 0.18))
	f.box(steel, Vector3(4.5, -14.9, -9.08), Vector3(4.35, 0.12, 0.16))
	# 5. EastBondedStorage (126, -17.3, -18): Exhaust stacks + catwalk + aviation beacon
	for ex: float in [116.5, 120.2]:
		f.cylinder(steel, Vector3(ex, -17.3, -16.8), 0.72, 5.4)
		f.cylinder(zinc, Vector3(ex, -12.1, -16.8), 0.94, 0.42)
	f.bar(steel, Vector3(134.0, -14.4, -18.5), Vector3(134.0, -5.0, -18.5), 0.26)
	f.box(red_beacon, Vector3(134.0, -4.8, -18.5), Vector3(0.46, 0.46, 0.46))
	# 6. Midground rooftop beacons, cranes, cooling stacks & relay dishes on Printworks, Telegraph, Converter & EastQuay
	f.bar(steel, Vector3(-16.5, 41.0, -117.5), Vector3(-16.5, 55.5, -117.5), 0.34)
	f.box(red_beacon, Vector3(-16.5, 55.8, -117.5), Vector3(0.55, 0.58, 0.55))
	# CanalPrintworks rooftop maintenance davit crane + louver housing (anchored on CanalPrintworks roof y=40.6, x=-21..+9)
	f.box(steel, Vector3(-15.2, 41.8, -110.2), Vector3(4.2, 2.6, 3.8))
	f.bar(steel, Vector3(-15.0, 43.1, -110.2), Vector3(-19.5, 49.4, -108.2), 0.28)
	f.bar(steel, Vector3(-19.5, 49.4, -108.2), Vector3(-19.5, 44.8, -108.2), 0.12)
	# CanalTelegraph water tower & antenna mast
	_water_tower(f, steel, zinc, Vector3(59.2, 19.5, -119.5), 2.5, 3.8, 4.4)
	f.bar(steel, Vector3(45.2, 21.4, -120.2), Vector3(45.2, 35.0, -120.2), 0.30)
	f.box(red_beacon, Vector3(45.2, 35.3, -120.2), Vector3(0.52, 0.55, 0.52))
	# Converter rooftop industrial cooling stacks & microwave relay tower flanking КИБЕРТЕХ
	for cx: float in [80.5, 84.2]:
		f.cylinder(steel, Vector3(cx, 35.8, -108.0), 1.15, 6.2)
		f.cylinder(zinc, Vector3(cx, 42.0, -108.0), 1.42, 0.48)
	f.bar(steel, Vector3(114.2, 35.8, -106.5), Vector3(114.2, 49.5, -106.5), 0.32)
	f.bar(steel, Vector3(111.5, 45.0, -106.5), Vector3(116.8, 45.0, -106.5), 0.20)
	f.box(red_beacon, Vector3(114.2, 49.9, -106.5), Vector3(0.54, 0.56, 0.54))
	# Foreground dark-silhouette edge enrichment: LockTurbineHall catwalk railing, lattice mast & LockOffice HVAC
	for rx: float in [39.0, 45.0, 51.0, 57.0, 63.0, 69.0, 75.0, 81.0]:
		f.box(steel, Vector3(rx, -13.95, 56.2), Vector3(0.14, 1.35, 0.14))
	f.bar(steel, Vector3(39.0, -13.32, 56.2), Vector3(81.0, -13.32, 56.2), 0.12)
	f.bar(steel, Vector3(39.0, -13.82, 56.2), Vector3(81.0, -13.82, 56.2), 0.09)
	# Twin guyed lattice radio mast on QuayArcade west corner (crisp black silhouette against warm canyon glow!)
	f.bar(steel, Vector3(-4.2, -16.5, -19.5), Vector3(-4.2, -5.2, -19.5), 0.22)
	f.bar(steel, Vector3(-5.8, -8.5, -19.5), Vector3(-2.6, -8.5, -19.5), 0.14)
	f.bar(steel, Vector3(-5.2, -6.5, -19.5), Vector3(-3.2, -6.5, -19.5), 0.12)
	f.box(red_beacon, Vector3(-4.2, -4.9, -19.5), Vector3(0.38, 0.40, 0.38))
	# Dark rooftop HVAC ducts on LockOffice & ForequayRepairWorks
	for hx: float in [-18.4, -15.6]:
		f.box(steel, Vector3(hx, -17.05, 51.5), Vector3(1.9, 1.35, 2.6))
		f.cylinder(zinc, Vector3(hx, -16.35, 51.5), 0.65, 0.42)

	var props := _mesh(city, &"HarbourIndustrialRooftops", f)
	props.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	# Sagging industrial power-cable bundles across foreground, canyon & east exchange overhang
	_cable_to(city, Vector3(-11.0, -15.5, 45.0), Vector3(8.5, -16.0, 44.5), 2.1, steel)
	_cable_to(city, Vector3(18.5, -16.2, 43.0), Vector3(42.0, -13.8, 48.0), 2.6, steel)
	_cable_to(city, Vector3(-11.0, -14.2, -23.0), Vector3(4.0, -14.8, -15.0), 2.2, steel)
	_cable_to(city, Vector3(21.0, -15.0, -15.5), Vector3(56.0, -14.0, -14.5), 3.4, steel)
	_cable_to(city, Vector3(-4.2, -10.5, -19.5), Vector3(16.2, -11.5, -18.5), 1.8, steel)
	_cable_to(city, Vector3(74.5, -12.0, 55.0), Vector3(95.0, -14.2, -16.0), 4.2, steel)
	_cable_to(city, Vector3(252.0, 14.0, -106.0), Vector3(134.0, -9.5, -18.5), 7.8, steel)

	# Dark foreground micro-details (zero brightness lift): wet rooftop puddle glints & recessed door-slit glow
	var rig := Node3D.new()
	rig.name = &"ForegroundRoofLights"
	city.add_child(rig)
	_puddle_glint(rig, Vector3(-16.2, -17.74, 46.5), Vector2(4.8, 3.2), 14.0, Color("569ab2"))
	_puddle_glint(rig, Vector3(11.5, -17.88, 43.2), Vector2(3.8, 2.6), -8.0, Color("72b8c8"))
	_puddle_glint(rig, Vector3(58.5, -14.92, 51.8), Vector2(6.5, 3.4), 6.0, Color("d49858"))
	_puddle_glint(rig, Vector3(10.2, -16.43, -15.2), Vector2(4.4, 2.8), -12.0, Color("d89a5a"))
	var slit_mesh := ART.MeshBuilder.new()
	slit_mesh.box(amber_lens, Vector3(-22.2, -17.55, 53.05), Vector3(2.4, 0.14, 0.12))
	slit_mesh.box(amber_lens, Vector3(-11.4, -22.2, 22.85), Vector3(2.2, 0.16, 0.14))
	_mesh(rig, &"ForegroundDoorSlitGlows", slit_mesh)

	var roof_spots := [
		["LockOfficeSodium", Vector3(-11.2, -14.6, 52.2), Vector3(-15.5, -17.8, 49.0), Color("f2ad62"), 4.2, 11.5, 32.0, 0.45, true],
		["LockPumpCyan", Vector3(13.2, -16.2, 49.4), Vector3(12.2, -18.2, 45.0), Color("86d2de"), 3.6, 10.5, 34.0, 0.38, false],
		["TurbineWestSodium", Vector3(41.0, -11.6, 54.8), Vector3(47.5, -15.2, 50.5), Color("f2ae64"), 5.2, 14.5, 36.0, 0.48, true],
		["NarrowsAlleyWarm", Vector3(39.0, -23.5, -14.0), Vector3(38.0, -34.0, -24.0), Color("ef9e52"), 8.5, 22.0, 44.0, 0.85, false],
	]
	for sp: Array in roof_spots:
		var lamp := LIGHT._wash(rig, sp[0], sp[1], sp[2], sp[3], float(sp[4]), float(sp[5]), float(sp[6]), float(sp[7]), bool(sp[8]))
		lamp.spot_attenuation = 1.05

	# Rising industrial exhaust steam plumes (including backlit golden canyon steam under the double skybridge)
	_steam_plume(rig, &"CableStoresSteam", Vector3(14.6, -13.6, 75.0), Color("a8cbd6"), 0.95)
	_steam_plume(rig, &"TurbineHallSteam", Vector3(82.5, -9.8, 48.0), Color("e8c498"), 1.35)
	_steam_plume(rig, &"WestQuaySteam", Vector3(-13.2, -10.5, -28.5), Color("b8d2dc"), 1.15)
	_steam_plume(rig, &"BondedStorageSteam", Vector3(118.4, -11.5, -16.8), Color("d6c6b2"), 1.25)
	_steam_plume(rig, &"CanyonBridgeSteam", Vector3(24.0, -23.5, -114.0), Color("f2c68c"), 1.65)

	# Asynchronous GPU-pulsing red aviation beacon flares across foreground, midground & far skyline masts
	var beacon_specs := [
		[Vector3(16.6, -12.6, 44.8), 1.9, 0.3],
		[Vector3(84.2, -2.0, 48.5), 2.2, 1.5],
		[Vector3(-4.2, -4.7, -19.5), 2.1, 2.8],
		[Vector3(134.0, -4.6, -18.5), 2.4, 4.1],
		[Vector3(-16.5, 56.0, -117.5), 3.6, 0.9],
		[Vector3(45.2, 35.5, -120.2), 3.4, 2.2],
		[Vector3(114.2, 50.1, -106.5), 3.8, 3.6],
		[Vector3(14.5, 98.4, -460.5), 6.2, 1.1],
		[Vector3(46.5, 201.0, -615.0), 7.5, 2.7],
		[Vector3(10.5, 283.2, -729.0), 8.8, 4.4],
		[Vector3(142.0, 305.4, -843.0), 9.2, 5.3],
	]
	for bspec: Array in beacon_specs:
		_pulsing_beacon(rig, bspec[0], float(bspec[1]), float(bspec[2]))

	# Dynamic motion assemblies driven smoothly by ride_seconds in lift_exterior.gd:
	# 5 rotating cooling fan impellers, 2 maritime radar scanners, 1 canyon monorail shuttle & canyon drizzle.
	var rotors: Array[Dictionary] = []
	for idx in 3:
		var fx: float = [44.5, 48.8, 53.1][idx]
		var fan := _fan_rotor(rig, Vector3(fx, -12.42, 51.2), 1.02, zinc)
		rotors.append({"node": fan, "speed": 1.65 + float(idx) * 0.35, "phase": float(idx) * 1.4})
	for idx in 2:
		var cx: float = [80.5, 84.2][idx]
		var stack_fan := _fan_rotor(rig, Vector3(cx, 42.32, -108.0), 1.18, zinc)
		rotors.append({"node": stack_fan, "speed": -1.35 - float(idx) * 0.4, "phase": float(idx) * 2.1})
	var radar_a := _radar_scanner(rig, Vector3(-9.5, 43.2, -116.5), 4.4, steel, red_beacon)
	rotors.append({"node": radar_a, "speed": 0.62, "phase": 0.5})
	var radar_b := _radar_scanner(rig, Vector3(244.0, 64.2, -252.0), 5.6, steel, cyan_lens)
	rotors.append({"node": radar_b, "speed": -0.48, "phase": 2.3})
	var east_ex := city.get_node_or_null(^"EastRelayExchange") as Node3D
	if east_ex != null and east_ex.has_meta(&"soffit_fan"):
		rotors.append({"node": east_ex.get_meta(&"soffit_fan"), "speed": -0.58, "phase": 1.1})

	var viaduct_mats := _foreground_antenna_sea_and_viaducts(city, rig, steel, zinc, rotors)
	var patrols := _harbour_patrol_craft(rig, steel, amber_lens, cyan_lens, red_beacon)
	var pyramid_lifts := _pyramid_freight_lifts(city, steel, amber_lens)
	var mist_mats := _drifting_mist_ribbons(rig)
	var freight_barge := _harbour_freight_barge(rig, steel, amber_lens, cyan_lens, red_beacon)
	_industrial_flare_stacks(city, rig, steel)
	var shuttle := _canyon_monorail(rig, steel, amber_lens, red_beacon)
	# Localized backlit night rain curtains strictly inside bright neon & canyon light zones
	_canyon_drizzle(rig, Vector3(25.0, 2.0, -114.0), Vector3(22.0, 18.0, 14.0), Color("f2cfa0"), 72)
	_canyon_drizzle(rig, Vector3(-12.0, -4.0, -94.0), Vector3(16.0, 18.0, 10.0), Color("8ae6f4"), 44)
	_canyon_drizzle(rig, Vector3(102.0, 2.0, -84.0), Vector3(18.0, 18.0, 10.0), Color("c8b2de"), 44)
	_canyon_drizzle(rig, Vector3(222.0, 18.0, -142.0), Vector3(24.0, 22.0, 14.0), Color("8cd2e6"), 48)
	city.set_meta(&"exterior_anim", {
		"rotors": rotors,
		"monorail": shuttle,
		"mono_start": Vector3(6.0, -16.4, -114.8),
		"mono_end": Vector3(46.0, -16.4, -119.2),
		"viaduct_mats": viaduct_mats,
		"patrols": patrols,
		"pyramid_lifts": pyramid_lifts,
		"mist_mats": mist_mats,
		"freight_barge": freight_barge,
	})

static func _exchange_stencil_texture(code: String, emission_only := false) -> ImageTexture:
	var w := 256
	var h := 104
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 1.0) if emission_only else Color("090d12"))
	for x in w:
		for y in 5:
			var lit_stripe := ((x / 18) % 2) == 0
			var bcol := (Color("481410") if lit_stripe else Color(0.0, 0.0, 0.0, 1.0)) if emission_only else (Color("5c1e18") if lit_stripe else Color("10151b"))
			img.set_pixel(x, y, bcol)
			img.set_pixel(x, h - 1 - y, bcol)
	var glyphs := {
		"E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
		"-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
		"0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
		"4": ["10001", "10001", "10001", "11111", "00001", "00001", "00001"],
	}
	var scale_px := 9
	var adv := 6 * scale_px
	var total_w := code.length() * adv - scale_px
	var start_x := (w - total_w) / 2
	var start_y := (h - 7 * scale_px) / 2
	var ink := Color("d64232")
	for ci in code.length():
		var rows: Array = glyphs.get(code.substr(ci, 1), [])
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

static func _industrial_flare_stacks(city: Node3D, parent: Node3D, steel: Material) -> void:
	# 2 restrained Blade Runner heavy-industry refinery burn-off flare stacks perched atop distant skyline towers,
	# adding tiny incandescent orange-amber thermal accents & drifting backlit plumes against the cool cyan sky.
	var f := ART.MeshBuilder.new()
	var flame_core := _lamp(Color("ff7e32"), 4.2)
	var stacks := [
		[Vector3(132.0, 276.0, -842.0), 34.0, 14.5, 1.3],
		[Vector3(336.0, 173.7, -654.0), 36.0, 12.8, 2.7],
	]
	for spec: Array in stacks:
		var base: Vector3 = spec[0]
		var h: float = float(spec[1])
		var tip := base + Vector3.UP * h
		f.cylinder(steel, base, 1.45, h)
		f.cylinder(steel, tip - Vector3.UP * 2.2, 2.1, 1.4)
		f.box(flame_core, tip + Vector3.UP * 1.4, Vector3(2.4, 3.6, 2.4))
		_pinpoint_star(parent, tip + Vector3.UP * 2.6, float(spec[2]), Color("ff782c"), float(spec[3]))
		_pinpoint_star(parent, tip + Vector3.UP * 1.8, float(spec[2]) * 0.55, Color("ffd484"), float(spec[3]) + 0.9)
		_steam_plume(parent, &"RefineryFlareSmoke", tip + Vector3.UP * 4.5, Color("d87e48"), 3.4)
	var stack_mesh := _mesh(city, &"IndustrialFlareStacks", f)
	stack_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static var _pinpoint_star_shader: Shader
static var _pinpoint_star_quad: QuadMesh
static var _pinpoint_star_mats: Dictionary = {}

static func _get_pinpoint_star_shader() -> Shader:
	if _pinpoint_star_shader == null:
		_pinpoint_star_shader = Shader.new()
		_pinpoint_star_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform vec3 star_color : source_color = vec3(0.55, 0.96, 0.92);
instance uniform float phase = 0.0;

void vertex() {
	vec3 scale_v = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= scale_v;
}

void fragment() {
	vec2 d = UV - vec2(0.5);
	float r = length(d) * 2.0;
	float core = 1.0 - smoothstep(0.03, 0.14, r);
	float halo = pow(max(1.0 - r, 0.0), 3.6) * 0.36;
	float vert_spike = exp(-abs(d.x) * 30.0) * exp(-abs(d.y) * 6.5) * 0.24;
	// Subtle Panavision horizontal anamorphic diffraction glint (zero image blur!)
	float anamorphic_h = exp(-abs(d.y) * 42.0) * exp(-abs(d.x) * 3.1) * 0.26;
	float spikes = vert_spike + anamorphic_h;
	float pulse = mix(0.78, 1.0, 0.5 + 0.5 * sin(TIME * 1.15 + phase));
	vec3 streak_tint = mix(star_color, vec3(0.52, 0.88, 1.0), 0.35);
	ALBEDO = (star_color * (1.30 * core + 0.78 * (halo + vert_spike)) + streak_tint * (0.95 * anamorphic_h)) * pulse;
	ALPHA = clamp(core + halo + spikes, 0.0, 1.0);
}
"""
	return _pinpoint_star_shader

static func _pinpoint_star(parent: Node3D, at: Vector3, size_m: float, tint: Color, phase: float) -> void:
	if _pinpoint_star_quad == null:
		_pinpoint_star_quad = QuadMesh.new()
		_pinpoint_star_quad.size = Vector2(1.0, 1.0)
	var key := tint.to_html(false)
	var mat := _pinpoint_star_mats.get(key) as ShaderMaterial
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = _get_pinpoint_star_shader()
		mat.set_shader_parameter(&"star_color", tint)
		_pinpoint_star_mats[key] = mat
	var flare := MeshInstance3D.new()
	flare.name = &"PinpointRoofStar"
	flare.mesh = _pinpoint_star_quad
	flare.material_override = mat
	flare.position = at
	flare.scale = Vector3(size_m, size_m, 1.0)
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	flare.set_instance_shader_parameter(&"phase", phase)
	parent.add_child(flare, true)

static func _wet_gunmetal() -> StandardMaterial3D:
	# Ultra-dark wet brushed steel for Ref 6 foreground conduit pipes & flanges:
	# stays ink-black in shadow while catching razor-sharp cool moonlight rim sheen on curves & bolts.
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("16202a")
	mat.albedo_texture = ROOF_METAL_COLOR
	mat.normal_enabled = true
	mat.normal_texture = ROOF_METAL_NORMAL
	mat.normal_scale = 0.65
	mat.roughness = 0.24
	mat.roughness_texture = ROOF_METAL_ROUGHNESS
	mat.metallic = 0.76
	mat.metallic_specular = 0.90
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.18, 0.18, 0.18)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat

static var _viaduct_traffic_shader: Shader

static func _get_viaduct_traffic_shader() -> Shader:
	if _viaduct_traffic_shader == null:
		_viaduct_traffic_shader = Shader.new()
		_viaduct_traffic_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform float flow_time = 0.0;
uniform float span_m = 320.0;
uniform float speed_a = 18.0;
uniform float speed_b = 14.0;
uniform float seed = 1.0;

float h11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	return fract(p * (p + p));
}

void fragment() {
	float x_m = UV.x * span_m;
	// Upper lane: warm-white / ice-white headlights gliding right-to-left (wide enough for crisp long-range read)
	float lane_a = exp(-pow((UV.y - 0.28) * 4.6, 2.0));
	float pos_a = x_m + flow_time * speed_a;
	float cell_a = floor(pos_a / 13.5);
	float loc_a = fract(pos_a / 13.5);
	float has_a = step(0.40, h11(cell_a + seed * 17.3));
	float jitter_a = 0.25 + 0.50 * h11(cell_a * 2.7 + seed);
	float car_a = has_a * smoothstep(0.20, 0.03, abs(loc_a - jitter_a));
	float trail_a = has_a * smoothstep(0.38, 0.0, loc_a - jitter_a) * step(jitter_a, loc_a) * 0.52;

	// Lower lane: crisp ruby-red taillights gliding left-to-right
	float lane_b = exp(-pow((UV.y - 0.72) * 4.6, 2.0));
	float pos_b = x_m - flow_time * speed_b;
	float cell_b = floor(pos_b / 15.0);
	float loc_b = fract(pos_b / 15.0);
	float has_b = step(0.42, h11(cell_b + seed * 41.7));
	float jitter_b = 0.25 + 0.50 * h11(cell_b * 3.1 + seed);
	float car_b = has_b * smoothstep(0.20, 0.03, abs(loc_b - jitter_b));
	float trail_b = has_b * smoothstep(0.36, 0.0, jitter_b - loc_b) * step(loc_b, jitter_b) * 0.55;

	vec3 col_a = vec3(0.98, 0.95, 0.84) * (car_a * 2.55 + trail_a);
	vec3 col_b = vec3(1.0, 0.28, 0.20) * (car_b * 2.45 + trail_b);
	vec3 total = col_a * lane_a + col_b * lane_b;
	ALBEDO = total;
	ALPHA = clamp(max(max(total.r, total.g), total.b), 0.0, 1.0);
}
"""
	return _viaduct_traffic_shader

static func _viaduct_traffic_ribbon(parent: Node3D, a: Vector3, b: Vector3, width_m: float, seed: float) -> ShaderMaterial:
	var length_m := a.distance_to(b)
	var quad := QuadMesh.new()
	quad.size = Vector2(length_m, width_m)
	var mat := ShaderMaterial.new()
	mat.shader = _get_viaduct_traffic_shader()
	mat.set_shader_parameter(&"span_m", length_m)
	mat.set_shader_parameter(&"speed_a", 16.0 + seed * 3.2)
	mat.set_shader_parameter(&"speed_b", 13.5 + seed * 2.4)
	mat.set_shader_parameter(&"seed", seed)
	var strip := MeshInstance3D.new()
	strip.name = &"ViaductTrafficFlow"
	strip.mesh = quad
	strip.material_override = mat
	var dir := (b - a).normalized()
	var up := Vector3.UP
	var fwd := dir.cross(up).normalized()
	up = fwd.cross(dir).normalized()
	strip.transform = Transform3D(Basis(dir, up, fwd), (a + b) * 0.5 + Vector3.UP * 1.45)
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(strip, true)
	return mat

static func _harbour_patrol_craft(parent: Node3D, steel: Material, amber: Material,
		cyan: Material, red_lamp: Material) -> Array[Dictionary]:
	# 2 low-speed Blade Runner harbour patrol spinners sweeping slender downward scanner beams
	# through the midground neon canyon and misty far skyline valley.
	var gunmetal := _wet_gunmetal()
	var specs := [
		{
			"name": &"CanyonPatrolSpinner",
			"start": Vector3(174.0, 18.0, -82.0),
			"end": Vector3(-28.0, 23.0, -96.0),
			"speed": 0.021, "phase": 0.37,
			"beam_len": 48.0, "beam_r": 5.6, "beam_op": 0.105, "spot_e": 12.5, "spot_r": 56.0, "scale": 1.0,
		},
		{
			"name": &"SkylinePatrolSpinner",
			"start": Vector3(-82.0, 62.0, -342.0),
			"end": Vector3(245.0, 50.0, -378.0),
			"speed": 0.016, "phase": 0.24,
			"beam_len": 112.0, "beam_r": 11.5, "beam_op": 0.115, "spot_e": 20.0, "spot_r": 120.0, "scale": 1.35,
		},
	]
	var out: Array[Dictionary] = []
	for idx in specs.size():
		var sp: Dictionary = specs[idx]
		var craft := Node3D.new()
		craft.name = sp.name
		var sc: float = float(sp.scale)
		var f := ART.MeshBuilder.new()
		# Sleek brutalist armoured spinner hull, twin outrigger thruster pods & sensor nose
		f.box(gunmetal, Vector3(0.0, 0.0, 0.0), Vector3(4.6, 1.05, 1.85) * sc)
		f.box(steel, Vector3(0.55, 0.58, 0.0) * sc, Vector3(2.2, 0.52, 1.35) * sc)
		for sz: float in [-1.0, 1.0]:
			f.box(gunmetal, Vector3(-0.35, -0.12, sz * 1.28) * sc, Vector3(3.2, 0.62, 0.65) * sc)
			f.box(amber, Vector3(-2.02, -0.10, sz * 1.28) * sc, Vector3(0.24, 0.34, 0.42) * sc)
		f.box(cyan, Vector3(2.35, -0.05, 0.0) * sc, Vector3(0.18, 0.24, 0.92) * sc)
		f.box(red_lamp, Vector3(0.0, 0.22, 1.66) * sc, Vector3(0.32, 0.22, 0.24) * sc)
		f.box(cyan, Vector3(0.0, 0.22, -1.66) * sc, Vector3(0.32, 0.22, 0.24) * sc)
		var hull := MeshInstance3D.new()
		hull.mesh = f.bake()
		hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		craft.add_child(hull)
		# Crisp navigation pinpoint beacons (red port / cyan starboard) + underside searchlight lens flare
		_pinpoint_star(craft, Vector3(0.0, 0.25, 1.75) * sc, 2.2 * sc, Color("ff4838"), float(idx) * 1.9)
		_pinpoint_star(craft, Vector3(0.0, 0.25, -1.75) * sc, 2.2 * sc, Color("66e8ff"), float(idx) * 1.9 + 1.5)
		_pinpoint_star(craft, Vector3(0.9, -0.62, 0.0) * sc, 3.2 * sc, Color("c4f6ff"), float(idx) * 0.7)
		# Sweeping underside searchlight gimbal (volumetric ice-cyan cone + real SpotLight3D)
		var gimbal := Node3D.new()
		gimbal.name = &"ScannerGimbal"
		gimbal.position = Vector3(0.85, -0.58, 0.0) * sc
		craft.add_child(gimbal)
		var beam_len: float = float(sp.beam_len)
		_add_pyramid_spear(gimbal, Vector3.ZERO, Vector3(0.16, -1.0, 0.08), beam_len, 0.24 * sc, float(sp.beam_r), Color("b4f0ff"), float(sp.beam_op))
		var spot := SpotLight3D.new()
		spot.name = &"PatrolScannerSpot"
		spot.basis = Basis.looking_at(Vector3(0.16, -1.0, 0.08).normalized())
		spot.light_color = Color("b2ecff")
		spot.light_energy = float(sp.spot_e)
		spot.spot_range = float(sp.spot_r)
		spot.spot_angle = 11.5
		spot.spot_attenuation = 0.78
		spot.light_volumetric_fog_energy = 1.65
		spot.shadow_enabled = false
		gimbal.add_child(spot)
		parent.add_child(craft, true)
		out.append({
			"node": craft,
			"gimbal": gimbal,
			"start": sp.start,
			"end": sp.end,
			"speed": float(sp.speed),
			"phase": float(sp.phase),
		})
	return out

static func _pyramid_freight_lifts(city: Node3D, steel: Material, amber: Material) -> Array[Dictionary]:
	# 3 slow-moving colossal exterior cargo lift pods gliding smoothly along the sloped buttress ribs
	# of the Western Mega-Pyramid (CivicPlateau) for instant kilometer-scale architectural life!
	var plateau := city.get_node_or_null(^"Arcologies/CivicPlateau") as Node3D
	if plateau == null:
		return []
	var lo: Vector2 = ARCOLOGY.PROFILE[5]
	var hi: Vector2 = ARCOLOGY.PROFILE[6]
	var dims := PYRAMID_SIZE
	var out: Array[Dictionary] = []
	var specs := [
		[0.18, 0.011, 0.18],
		[0.34, -0.009, 0.72],
		[0.49, 0.013, 0.44],
	]
	for idx in specs.size():
		var sp: Array = specs[idx]
		var rib_f: float = float(sp[0])
		var p_lo := Vector3(lo.y * dims.x * rib_f, lo.x * dims.y + 8.0, lo.y * dims.z * 0.5 + 8.0)
		var p_hi := Vector3(hi.y * dims.x * rib_f, hi.x * dims.y - 10.0, hi.y * dims.z * 0.5 + 8.0)
		var pod := Node3D.new()
		pod.name = &"PyramidCargoLiftPod"
		var f := ART.MeshBuilder.new()
		f.box(steel, Vector3.ZERO, Vector3(7.5, 5.2, 5.5))
		f.box(amber, Vector3(0.0, 0.4, 2.9), Vector3(6.2, 1.4, 0.6))
		var mesh := MeshInstance3D.new()
		mesh.mesh = f.bake()
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pod.add_child(mesh)
		_pinpoint_star(pod, Vector3(0.0, 0.6, 4.2), 13.5, Color("ffd286"), float(idx) * 2.1)
		plateau.add_child(pod, true)
		out.append({
			"node": pod,
			"lo": p_lo,
			"hi": p_hi,
			"speed": float(sp[1]),
			"phase": float(sp[2]),
		})
	return out

static func _foreground_antenna_sea_and_viaducts(city: Node3D, parent: Node3D, steel: Material,
		zinc: Material, rotors: Array[Dictionary]) -> Array[ShaderMaterial]:
	# 1. Ref 7's iconic foreground needle-antenna pinpoint light sea over pitch-black roofs (zero roof wash!).
	# Every mast foot is strictly verified inside an actual foreground roof footprint so zero poles float.
	var masts := ART.MeshBuilder.new()
	var wet_metal := _wet_gunmetal()
	var cyan_star := Color("88f4ee")
	var cool_white := Color("c6ecf6")
	var amber_star := Color("ffca7c")
	var red_star := Color("f4503a")
	# [x, base_y, z, mast_height, color_idx (0=cyan,1=white,2=red,3=amber)]
	var needles := [
		# LockOffice (-17, 49), x[-31..-3], z[43..54], roof -17.8
		[-28.5, -17.8, 52.0, 7.2, 0], [-21.0, -17.8, 46.0, 10.5, 0], [-14.0, -17.8, 51.0, 6.4, 1],
		[-7.5, -17.8, 45.5, 9.2, 0], [-3.8, -17.8, 51.2, 5.8, 3],
		# LockPumpHouse (12.8, 46), penthouse x[6.5..18.5], z[41..50], roof -17.95
		[7.2, -17.95, 48.5, 8.8, 0], [11.0, -17.95, 42.5, 11.8, 1], [17.8, -17.95, 48.5, 6.8, 0],
		# LockCableStores (12.25, 72.1) & LockMeterHouse (27, 70.5)
		[8.5, -15.55, 70.5, 6.2, 0], [15.5, -15.55, 74.0, 8.4, 1], [26.2, -12.86, 69.5, 7.5, 0],
		# LockTurbineHall (62, 51), penthouse x[45..88], z[45.5..54.8], roof -15.0
		[46.5, -15.0, 53.5, 7.8, 3], [50.5, -15.0, 46.8, 12.6, 1], [58.0, -15.0, 53.5, 8.2, 0],
		[66.5, -15.0, 47.5, 10.8, 2], [73.0, -15.0, 53.0, 6.6, 0], [80.5, -15.0, 52.5, 9.8, 1],
		[87.5, -15.0, 49.0, 7.5, 0],
		# ForequayRepairWorks (-10, 16, y=-19.67), ForequayCrewLodge (36, 18, y=-12.9), ForequayFilterWorks (59, 4, y=-20.9)
		[-16.5, -19.67, 17.5, 8.4, 0], [-8.5, -19.67, 14.0, 11.0, 1],
		[33.5, -12.9, 16.5, 7.2, 0], [38.5, -12.9, 19.5, 9.4, 2],
		[53.5, -20.9, 5.5, 9.2, 0], [64.5, -20.9, 2.5, 11.0, 1],
		# WestQuayRoof (-15.7, -25, y=-13.0) & QuayArcade (8, -16, y=-16.5) & NarrowsHostel (39, -20, y=-29.5)
		[-20.8, -13.0, -23.5, 9.8, 0], [-10.5, -13.0, -24.0, 7.8, 1],
		[1.5, -16.5, -11.5, 9.2, 0], [11.5, -16.5, -13.0, 7.6, 3], [20.5, -16.5, -19.0, 11.2, 0],
		[34.5, -29.5, -18.5, 13.5, 0], [41.2, -29.5, -22.0, 10.2, 2],
		# EastQuayRoof (75, -15.5, y=-14.4) & EastBondedStorage (126, -18, y=-17.3)
		[58.5, -14.4, -18.5, 8.4, 0], [74.0, -14.4, -19.5, 10.6, 3], [88.5, -14.4, -17.0, 11.2, 1],
		[114.0, -17.3, -15.5, 9.4, 0], [123.5, -17.3, -21.0, 12.6, 0], [137.5, -17.3, -15.5, 8.8, 3],
	]
	var palette := [cyan_star, cool_white, red_star, amber_star]
	for idx in needles.size():
		var n: Array = needles[idx]
		var foot := Vector3(float(n[0]), float(n[1]), float(n[2]))
		var tip := foot + Vector3.UP * float(n[3])
		masts.bar(steel, foot, tip, 0.11)
		if idx % 3 == 0:
			var mid := foot.lerp(tip, 0.68)
			masts.bar(steel, mid - Vector3.RIGHT * 0.65, mid + Vector3.RIGHT * 0.65, 0.07)
		var col: Color = palette[int(n[4])]
		_pinpoint_star(parent, tip + Vector3.UP * 0.15, 1.85 if int(n[4]) < 2 else 2.1, col, float(idx) * 0.87)

	# 2. Ref 6's heavy brutalist wet-gunmetal foreground conduit pipes, flanged collars, parapet brackets & ventilators
	# (Ultra-dark albedo keeps foreground pure silhouette while low roughness catches subtle cold moonlight sheen!)
	for py_off: float in [0.0, 1.38]:
		masts.bar(wet_metal, Vector3(-30.5, -17.0 + py_off, 54.4), Vector3(-3.0, -17.0 + py_off, 53.6), 1.05)
		masts.bar(wet_metal, Vector3(45.0, -14.0 + py_off, 54.8), Vector3(88.5, -14.0 + py_off, 53.6), 1.18)
	# Lower foreground parapet heavy cable tray along LockCableStores & LockMeterHouse top rim
	masts.bar(wet_metal, Vector3(6.5, -15.1, 74.5), Vector3(18.0, -15.1, 73.6), 0.72)
	masts.bar(wet_metal, Vector3(22.0, -12.4, 72.8), Vector3(31.5, -12.4, 72.1), 0.68)
	for px in range(-28, -4, 5):
		masts.box(wet_metal, Vector3(float(px), -16.3, 54.0), Vector3(0.54, 2.85, 1.62))
	for px in range(47, 88, 6):
		masts.box(wet_metal, Vector3(float(px), -13.3, 54.2), Vector3(0.60, 3.05, 1.72))
	# Two bold foreground silhouette turbine ventilator drums + spinning fans + subtle backlit cool roof mist wisps
	var fg_vents := [Vector3(-22.2, -17.8, 52.8), Vector3(69.5, -15.0, 53.8)]
	for v_idx in fg_vents.size():
		var vp: Vector3 = fg_vents[v_idx]
		masts.cylinder(wet_metal, vp, 1.55, 1.35)
		masts.cylinder(zinc, vp + Vector3.UP * 1.32, 1.72, 0.24)
		var rotor := _fan_rotor(parent, vp + Vector3.UP * 1.48, 1.35, wet_metal)
		rotors.append({"node": rotor, "speed": 1.25 if v_idx == 0 else -1.55, "phase": float(v_idx) * 1.8})
		_steam_plume(parent, &"ForegroundVentMist", vp + Vector3.UP * 1.6, Color("84b6ca"), 0.62)

	# 3. Ref 3's elevated light-bead highway viaducts with real GPU-animated bidirectional traffic streams
	var bead_cyan := _lamp(Color("9cf2f6"), 2.35)
	var bead_amber := _lamp(Color("f6b86c"), 2.15)
	var viaducts := [
		[Vector3(-68.0, -8.5, -242.0), Vector3(248.0, -4.5, -268.0), 30, 2.8],
		[Vector3(-115.0, 14.0, -428.0), Vector3(295.0, 18.0, -456.0), 34, 4.2],
	]
	var viaduct_mats: Array[ShaderMaterial] = []
	for v_idx in viaducts.size():
		var v: Array = viaducts[v_idx]
		var a: Vector3 = v[0]
		var b: Vector3 = v[1]
		var count: int = int(v[2])
		var star_sz: float = float(v[3])
		masts.bar(steel, a, b, 2.4)
		masts.bar(zinc, a + Vector3.UP * 1.15, b + Vector3.UP * 1.15, 0.45)
		viaduct_mats.append(_viaduct_traffic_ribbon(parent, a, b, 3.2 if v_idx == 0 else 4.4, float(v_idx + 1)))
		for k in count:
			var t := (float(k) + 0.5) / float(count)
			var p := a.lerp(b, t) + Vector3.UP * 1.65
			var is_amber := (k + v_idx) % 4 == 0
			var lmat: Material = bead_amber if is_amber else bead_cyan
			masts.box(lmat, p, Vector3(1.65, 0.48, 0.85))
			if k % 2 == 0:
				_pinpoint_star(parent, p + Vector3.UP * 0.4, star_sz, amber_star if is_amber else cyan_star, float(k) * 0.61)
	var sea_mesh := _mesh(city, &"ForegroundAntennaSeaAndViaducts", masts)
	sea_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return viaduct_mats

static var _mist_ribbon_shader: Shader

static func _get_mist_ribbon_shader() -> Shader:
	if _mist_ribbon_shader == null:
		_mist_ribbon_shader = Shader.new()
		_mist_ribbon_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform float flow_time = 0.0;
uniform float speed = 0.014;
uniform float opacity = 0.11;
uniform vec3 col_left : source_color = vec3(0.35, 0.78, 0.96);
uniform vec3 col_mid : source_color = vec3(0.82, 0.34, 0.68);
uniform vec3 col_right : source_color = vec3(0.24, 0.72, 0.64);

float h21(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x),
			mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p1 = vec2(UV.x * 5.2 - flow_time * speed, UV.y * 2.4);
	vec2 p2 = vec2(UV.x * 11.4 + flow_time * speed * 0.65, UV.y * 5.1 + 3.7);
	float wisp = n2(p1) * 0.64 + n2(p2) * 0.36;
	float edge_x = smoothstep(0.0, 0.16, UV.x) * (1.0 - smoothstep(0.84, 1.0, UV.x));
	float edge_y = smoothstep(0.0, 0.36, UV.y) * (1.0 - smoothstep(0.54, 1.0, UV.y));
	float cloud = smoothstep(0.32, 0.82, wisp) * edge_x * edge_y;
	vec3 tint = mix(col_left, col_mid, smoothstep(0.14, 0.52, UV.x));
	tint = mix(tint, col_right, smoothstep(0.58, 0.90, UV.x));
	ALBEDO = tint;
	ALPHA = clamp(cloud * opacity, 0.0, 1.0);
}
"""
	return _mist_ribbon_shader

static func _drifting_mist_ribbons(parent: Node3D) -> Array[ShaderMaterial]:
	# 2 slow-drifting pre-rendered CG valley mist curtains weaving multi-hue light pollution between tower layers!
	var specs := [
		{
			"name": &"MidValleyDriftMist",
			"pos": Vector3(145.0, 12.0, -174.0), "size": Vector2(340.0, 86.0), "yaw": -8.0,
			"speed": 0.016, "opacity": 0.056,
			"left": Color("d88c4a"), "mid": Color("7ea0c4"), "right": Color("5a9ab8"),
		},
		{
			"name": &"FarSkylineDriftMist",
			"pos": Vector3(135.0, 48.0, -395.0), "size": Vector2(680.0, 160.0), "yaw": -10.0,
			"speed": 0.010, "opacity": 0.064,
			"left": Color("64b8d8"), "mid": Color("748eb8"), "right": Color("548eac"),
		},
	]
	var out: Array[ShaderMaterial] = []
	for sp: Dictionary in specs:
		var q := QuadMesh.new()
		q.size = sp.size
		var mat := ShaderMaterial.new()
		mat.shader = _get_mist_ribbon_shader()
		mat.set_shader_parameter(&"speed", float(sp.speed))
		mat.set_shader_parameter(&"opacity", float(sp.opacity))
		mat.set_shader_parameter(&"col_left", sp.left)
		mat.set_shader_parameter(&"col_mid", sp.mid)
		mat.set_shader_parameter(&"col_right", sp.right)
		var mesh := MeshInstance3D.new()
		mesh.name = sp.name
		mesh.mesh = q
		mesh.material_override = mat
		mesh.position = sp.pos
		mesh.rotation_degrees.y = float(sp.yaw)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		parent.add_child(mesh, true)
		out.append(mat)
	return out

static func _harbour_freight_barge(parent: Node3D, steel: Material, amber: Material,
		cyan: Material, red_lamp: Material) -> Dictionary:
	# Sleek, tapered heavy industrial dirigible freighter cruising slowly high across the open center-left valley
	# (strictly clear of CanalPrintworks roof below & clear of the right-side Title area!).
	var hull_mat := _wet_gunmetal()
	var barge := Node3D.new()
	barge.name = &"HarbourFreightBarge"
	var f := ART.MeshBuilder.new()
	# Tapered multi-tiered armored fuselage (sleek prow, dorsal spine ridge, tapered stern & stabilizing fins)
	f.box(hull_mat, Vector3(0.0, 0.0, 0.0), Vector3(54.0, 8.2, 13.5))
	f.box(hull_mat, Vector3(31.0, -0.4, 0.0), Vector3(14.0, 5.4, 9.6))
	f.box(hull_mat, Vector3(40.5, -0.8, 0.0), Vector3(8.0, 3.2, 5.8))
	f.box(hull_mat, Vector3(-31.0, 0.2, 0.0), Vector3(14.0, 5.8, 9.2))
	f.box(steel, Vector3(-2.0, 5.4, 0.0), Vector3(34.0, 2.8, 7.4))
	f.box(steel, Vector3(-36.5, 4.4, 0.0), Vector3(9.5, 5.2, 1.4))
	# Underslung suspended keel truss & modular cargo pods
	f.box(steel, Vector3(2.0, -6.2, 0.0), Vector3(40.0, 3.8, 8.2))
	for cx: float in [-10.0, 2.0, 14.0]:
		f.box(hull_mat, Vector3(cx, -8.8, 0.0), Vector3(9.2, 2.8, 6.8))
	# Twin outrigger thruster pods + subtle warm aft glow & fine lateral cabin slits
	for sz: float in [-1.0, 1.0]:
		f.box(hull_mat, Vector3(-16.0, -1.2, sz * 9.8), Vector3(22.0, 3.6, 3.4))
		f.box(amber, Vector3(-27.4, -1.2, sz * 9.8), Vector3(0.9, 2.2, 2.2))
		for wx: float in [-18.0, -10.0, -2.0, 6.0, 14.0, 22.0]:
			f.box(amber, Vector3(wx, 0.8, sz * 6.92), Vector3(3.4, 0.72, 0.28))
	f.box(cyan, Vector3(44.8, -0.8, 0.0), Vector3(0.45, 1.2, 4.2))
	f.bar(steel, Vector3(-12.0, 6.8, 0.0), Vector3(-12.0, 14.5, 0.0), 0.45)
	f.box(red_lamp, Vector3(-12.0, 14.8, 0.0), Vector3(1.1, 1.2, 1.1))
	f.bar(steel, Vector3(16.0, 4.2, 0.0), Vector3(16.0, 9.8, 0.0), 0.38)
	f.box(cyan, Vector3(16.0, 10.1, 0.0), Vector3(0.95, 1.1, 0.95))
	var mesh := MeshInstance3D.new()
	mesh.mesh = f.bake()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	barge.add_child(mesh)
	# Crisp navigation beacons + subtle downward landing floodlight cones
	_pinpoint_star(barge, Vector3(-12.0, 15.6, 0.0), 10.5, Color("ff4834"), 0.8)
	_pinpoint_star(barge, Vector3(16.0, 10.8, 0.0), 9.0, Color("72f0ff"), 2.1)
	_pinpoint_star(barge, Vector3(-28.5, -1.2, 9.8), 10.5, Color("ffaa52"), 1.4)
	_add_pyramid_spear(barge, Vector3(14.0, -10.2, 1.8), Vector3(0.08, -1.0, 0.06), 95.0, 1.4, 13.5, Color("ffd896"), 0.085)
	_add_pyramid_spear(barge, Vector3(-12.0, -10.2, 1.8), Vector3(-0.06, -1.0, 0.06), 95.0, 1.4, 13.5, Color("9ce8fa"), 0.080)
	parent.add_child(barge, true)
	return {
		"node": barge,
		"start": Vector3(-108.0, 168.0, -565.0),
		"end": Vector3(128.0, 156.0, -595.0),
		"speed": 0.0095,
		"phase": 0.16,
	}

static func _harbour_light(city: Node3D) -> void:
	var air := city.get_node(^"StreetMist") as Node3D
	# Disciplined 65/25/10 theatrical film palette (Blade Runner 2049 / Akira color harmony):
	# 65% cohesive nocturnal steel-blue / cool slate-cyan valley smog (left + far + clean right Title pocket)
	# 25% warm sodium-amber / industrial burnt-orange rising organically from the deep street trenches
	# 10% localized dusty rose-amber accent strictly tucked behind HarbourSignalHouse & EastGridDispatch!
	_street_light_wall(air,&"UpperSkylineLightPollution",Vector3(72,126,-695),Vector3(780,275,74),
		-6.,Color("6296b8"),Color("121e2e"),.0034,-20)
	_street_light_wall(air,&"ArcologyBaseInversionAir",Vector3(-48,-10,-585),Vector3(590,240,64),
		-9.,Color("72c0dc"),Color("14283c"),.0068,-19)
	_street_light_wall(air,&"RidgeOfficeAir",Vector3(198,56,-465),Vector3(440,265,54),
		-7.,Color("6ea6c4"),Color("162638"),.0062,-18)
	_street_light_wall(air,&"DispatchWindowAir",Vector3(368,58,-299),Vector3(295,245,44),
		8.,Color("8c6a6c"),Color("162230"),.0046,-17)
	_street_light_wall(air,&"HotelServiceLaneAir",Vector3(319,16,-279),Vector3(158,142,18),
		46.,Color("6eb2c8"),Color("142636"),.0052,-16)
	_street_light_wall(air,&"SignalHouseAir",Vector3(58,22,-216),Vector3(258,188,36),
		12.,Color("8c7aa4"),Color("182234"),.0032,-15)
	_street_light_wall(air,&"ExchangeGalleryAir",Vector3(247,28,-182),Vector3(248,195,34),
		-10.,Color("6caac2"),Color("122434"),.0044,-14)
	_street_light_wall(air,&"MidgroundNeonPollutionAir",Vector3(92,10,-162),Vector3(210,96,24),
		-4.,Color("9e648c"),Color("1c182c"),.0022,-13)
	_street_light_wall(air,&"CanalLoadingLaneAir",Vector3(32,-18,-202),Vector3(212,92,18),
		79.,Color("f08e42"),Color("5c3e32"),.0064,-12)
	_street_light_wall(air,&"CanalArcadeAir",Vector3(38,-18,-80),Vector3(172,88,18),
		-9.,Color("ea863c"),Color("463a4c"),.0052,-11)
	LIGHT._fog(air,&"HarbourInversion",Vector3(102,-18,-410),Vector3(440,156,300),.0052,
		Color("76a8c6"),Color("122030"),Vector3(.42,.46,.50))
	LIGHT._fog(air,&"RelayDistrictAir",Vector3(284,26,-551),Vector3(405,192,226),.0062,
		Color("72acc4"),Color("162838"),Vector3(.42,.46,.50))
	LIGHT._fog(air,&"ExchangeStreetAir",Vector3(135,-42,-115),Vector3(245,82,186),.0116,
		Color("e88b44"),Color("20120c"),Vector3(.50,.42,.36))
	LIGHT._fog(air,&"CanalAfterglow",Vector3(46,-24,-250),Vector3(118,94,154),.0096,
		Color("f09a52"),Color("2a2632"),Vector3(.50,.44,.40))
	LIGHT._fog(air,&"AnnexLightWell",Vector3(181,18,-286),Vector3(184,178,195),.0084,
		Color("74b0c8"),Color("1a2e3e"),Vector3(.42,.46,.50))
	LIGHT._fog(air,&"LockChannelAir",Vector3(37,-26.,19.),Vector3(186,44,28),.0072,
		Color("ca8a54"),Color.BLACK,Vector3(.46,.42,.38))
	LIGHT._wash(air,&"TransferHallLight",Vector3(215,24,-73),Vector3(172,-34,-82),
		Color("7cc2dc"),6.4,102.,46.,2.25)
