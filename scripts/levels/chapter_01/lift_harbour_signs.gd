extends RefCounted
## Harbour tenants and ferry wayfinding. Fittings use the local frame of their host building.
const ART := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const CITY := preload("res://scripts/levels/chapter_01/lift_landmark_district.gd")
const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const FINISH := preload("res://scripts/levels/chapter_01/air_chase/chase_finishes.gd")
const NIVALIS_ADS := preload("res://scripts/levels/chapter_01/air_chase/chase_nivalis_ads.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")

class Materials:
	var steel := _coat(37.,2)
	var edge := _coat(5.,2)
	var print_enamel := _coat(11.,5,Color("ded0da"))
	var ferry_enamel := _coat(23.,5,Color("b3c9e5"))
	var ticket_enamel := _coat(49.,5,Color("e5bba9"))
	var violet := CITY._lamp(Color("bd9cbf"),1.05)
	var indigo := CITY._lamp(Color("8c83a0"),.58)
	var mint := CITY._lamp(Color("a0ccc4"),.91)
	var lime := CITY._lamp(Color("b6cba1"),.82)
	var amber := CITY._lamp(Color("efa667"),1.95)
	var ochre := CITY._lamp(Color("d8ac7d"),.81)
	var ice := CITY._lamp(Color("a0bdca"),.89)
	var rose := CITY._lamp(Color("d3a5a0"),.78)

	static func _coat(address: float, kind: int, tint := Color.WHITE) -> ShaderMaterial:
		var material := CITY._finish(false,address)
		material.set_shader_parameter(&"finish_type",kind)
		material.set_shader_parameter(&"finish_tint",tint)
		return material

static func build(city: Node3D) -> void:
	var materials := Materials.new()
	var rig_root := Node3D.new()
	rig_root.name = "HarbourSignRig"
	city.add_child(rig_root)
	var sign_set := SET.new(rig_root, FINISH.build())
	NIVALIS_ADS.add_finishes(sign_set)
	STREET_SIGNS.add_finishes(sign_set)
	# Restrain neon & channel glow for gritty cinematic night realism in the harbour mist,
	# and lock mega-screens to steady live LED playback (no blank wireframe PPT standby gaps).
	for i in NIVALIS_ADS.BILLBOARD_ITEMS.size():
		var bb := sign_set.surfaces.get("nivalis_bb_%d" % i) as ShaderMaterial
		if bb != null:
			bb.set_shader_parameter(&"has_ppt_transition", false)
			bb.set_shader_parameter(&"broadcast_mix", 0.0)
	for i in NIVALIS_ADS.NEON_ITEMS.size():
		var nm := sign_set.surfaces.get("nivalis_neon_%d" % i) as ShaderMaterial
		if nm != null:
			nm.set_shader_parameter(&"glow_power", 1.05)
	for i in NIVALIS_ADS.BRAND_ITEMS.size():
		var bm := sign_set.surfaces.get("nivalis_brand_%d" % i) as ShaderMaterial
		if bm != null:
			bm.set_shader_parameter(&"glow_power", 0.88)
			if i == 1:
				bm.set_shader_parameter(&"phase_offset", 1.65)
	var printer := city.get_node(^"CanalPrintworks") as Node3D
	var post_office := city.get_node(^"CanalTelegraph") as Node3D
	var east := city.get_node(^"EastQuayRoof") as Node3D
	_print_shop(printer, materials, sign_set)
	_telegraph(post_office, materials, sign_set)
	_transit(east, materials, sign_set)
	_converter_frontage(city, sign_set)
	_midground_towers_signage(city, sign_set)
	_archives(city.get_node(^"HarbourSignalHouse"), materials, sign_set)
	_exchange_projectors(city.get_node(^"EastRelayExchange"),materials)
	_hotel_lintel(city.get_node(^"EastHarbourHotel"),materials)
	_dispatch_baffles(city.get_node(^"EastGridDispatch"),materials)
	# These occupied storeys follow the actual plan and corner radius of each host.
	var proofing := _clerestory(printer,&"ProofingFloor",materials,Vector2.ZERO,Vector2(36.,27.),
		1.3,24.4,3.65,6.8,14.8,Color("efcc9e"),1.98)
	_rake(proofing,&"ProofingDeskBounce",Vector3(7.,22.26,15.28),
		Vector3(10.8,12.9,13.3),Color("f2c58e"),19.,5.2,44.,0.36)
	CITY.LIGHT._fog(proofing,&"ProofingWindowAir",Vector3(8.,19.4,18.85),
		Vector3(27.5,19.2,12.3),.008,Color("b7c3c6"),Color.BLACK,Vector3(.39,.47,.46))
	var clearing := _clerestory(city.get_node(^"HarbourClearingHouse"),&"ClearingGallery",materials,
		Vector2(-1.,-2.),Vector2(59.5,42.),15.8,49.6,4.95,9.5,12.4,Color("85d2c5"),1.72)
	_rake(clearing,&"GalleryCeilingBounce",Vector3(-9.,46.98,20.18),
		Vector3(-14.,35.,18.99),Color("85d2c5"),23.,9.0,51.,.76)
	_clerestory(city.get_node(^"EastGridDispatch"),&"ControlRoomGallery",materials,
		Vector2.ZERO,Vector2(70.,41.),4.,101.9,4.9,10.,22.6,Color("f3ad87"),1.42)
	var intake := city.get_node_or_null(^"ExchangeRoofVent") as Node3D
	if intake != null:
		_repeater(intake, materials, sign_set)
	sign_set.flush()

# A solid enamel casing with clipped corners. The lens, edge and folded return use
# separate depths so the painted sides and the sliver of raised glass read in profile.
static func _plate(f: ART.MeshBuilder, at: Vector3, w: float, h: float, cut: float, depth: float,
		edge: Material, surface: Material) -> void:
	var x := w*.5
	var y := h*.5
	var corners := PackedVector2Array([Vector2(-x+cut,-y),Vector2(x-cut,-y),Vector2(x,-y+cut),
		Vector2(x,y-cut),Vector2(x-cut,y),Vector2(-x+cut,y),Vector2(-x,y-cut),Vector2(-x,-y+cut)])
	var nose := at+Vector3.BACK*depth
	for i in corners.size():
		var p := corners[i]
		var q := corners[(i+1)%corners.size()]
		var a := Vector3(p.x,p.y,0.)
		var b := Vector3(q.x,q.y,0.)
		f._tri(surface,nose,nose+a,nose+b,Vector3.BACK,Vector2.ZERO,p,q)
		f._tri(edge,at,at+a,at+b,Vector3.FORWARD,Vector2.ZERO,p,q)
		f.quad(edge,at+a,at+b,nose+b,nose+a,Vector3(q.y-p.y,p.x-q.x,0).normalized())

static func _line(f: ART.MeshBuilder, light: Material, at: Vector3, points: PackedVector2Array,
		width: float) -> void:
	for i in points.size()-1:
		f.bar(light,at+Vector3(points[i].x,points[i].y,0),
			at+Vector3(points[i+1].x,points[i+1].y,0),width)

static func _mount(building: Node3D, label: StringName, f: ART.MeshBuilder, at: Vector3) -> MeshInstance3D:
	var sign_mesh := CITY._mesh(building,label,f,at)
	sign_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return sign_mesh

static func _spill(sign_mesh: Node3D, at: Vector3, colour: Color, reach: float, strength: float) -> void:
	var spill := OmniLight3D.new()
	spill.name = &"ReflectedShopLight"
	spill.position = at
	spill.light_color = colour
	spill.light_energy = strength
	spill.omni_range = reach
	spill.omni_attenuation = 1.55
	spill.light_volumetric_fog_energy = .14
	spill.shadow_enabled = true
	sign_mesh.add_child(spill)

# The steel channel sits on the wall. Separate lengths of frosted lens leave
# a short opaque joint between lamps. All dimensions are in the host's frame.
static func _strip(f: ART.MeshBuilder, m: Materials, lens: Material, at: Vector3,
		length: float, segments: int) -> void:
	f.box(m.edge,at,Vector3(length+.36,.89,.56))
	var pitch := length/float(segments)
	for i in segments:
		var x := (float(i)+.5)*pitch-length*.5
		f.box(lens,at+Vector3(x,-.17,.32),Vector3(pitch-.36,.34,.24))

static func _rake(host: Node3D, label: StringName, source: Vector3, target: Vector3,
		tint: Color, reach: float, strength: float, cone: float, scattering := .62) -> void:
	var lamp := CITY.LIGHT._wash(host,label,source,target,tint,strength,reach,cone,scattering,true)
	lamp.spot_attenuation = .87

# A single occupied floor with interrupted lit bays, closed blinds, steel
# transoms and a projecting drip sill. Four facets match the host's rounded turn.
static func _clerestory(building: Node3D, label: StringName, m: Materials, centre: Vector2,
		footprint: Vector2, radius: float, height: float, glass_height: float, side_return: float,
		front_end: float, tint: Color, strength: float) -> MeshInstance3D:
	var f := ART.MeshBuilder.new()
	var clear := CITY._lamp(tint,strength)
	var shaded := CITY._lamp(tint,strength*.36)
	for glass: ShaderMaterial in [clear, shaded]:
		glass.set_shader_parameter(&"occupied_gallery", true)
		glass.set_shader_parameter(&"room_faces", CITY.ROOM_FACES)
		glass.set_shader_parameter(&"address", height)
	var corner := centre+Vector2(-footprint.x,footprint.y)*.5+Vector2(radius,-radius)
	var points := PackedVector2Array([corner-Vector2(radius,side_return)])
	for facet in 5:
		points.append(corner+Vector2.from_angle(PI-facet*PI*.125)*radius)
	points.append(Vector2(front_end,centre.y+footprint.y*.5))
	var up := Vector3.UP*glass_height
	var count := 0
	for i in points.size()-1:
		var p := points[i]
		var q := points[i+1]
		var a := Vector3(p.x,height-glass_height*.5,p.y)
		var b := Vector3(q.x,a.y,q.y)
		var tangent := (b-a).normalized()
		var normal := tangent.cross(Vector3.UP)
		var face := normal*.26
		var lip := normal*.68
		f.quad(m.edge,a-normal*.07,b-normal*.07,b+lip,a+lip,Vector3.UP)
		f.quad(m.steel,a+lip,b+lip,b+lip+Vector3.DOWN*.39,a+lip+Vector3.DOWN*.39,normal)
		f.quad(m.edge,a+lip+Vector3.DOWN*.39,b+lip+Vector3.DOWN*.39,b-normal*.07+Vector3.DOWN*.39,
			a-normal*.07+Vector3.DOWN*.39,Vector3.DOWN)
		f.quad(m.edge,a+up-normal*.08,b+up-normal*.08,b+up+lip,a+up+lip,Vector3.UP)
		f.quad(m.edge,a+up+lip,b+up+lip,b+up+lip+Vector3.DOWN*.28,a+up+lip+Vector3.DOWN*.28,normal)
		f.quad(m.edge,a+up+lip+Vector3.DOWN*.28,b+up+lip+Vector3.DOWN*.28,b+up-normal*.08+Vector3.DOWN*.28,
			a+up-normal*.08+Vector3.DOWN*.28,Vector3.DOWN)
		if i==0:
			f.quad(m.steel,a-normal*.09,a+face,a+up+face,a+up-normal*.09,-tangent)
		if i==points.size()-2:
			f.quad(m.steel,b-normal*.09,b+face,b+up+face,b+up-normal*.09,tangent)
		var bays := maxi(1,roundi(a.distance_to(b)/4.35))
		for j in bays:
			var jamb := a.lerp(b,float(j)/bays)+face
			var end := a.lerp(b,float(j+1)/bays)+face
			var margin := minf(jamb.distance_to(end)*.12,.21)
			var left := jamb+tangent*margin
			var right := end-tangent*margin
			var dimmed := (count%10 in [4,5,8])
			var pane := float(count)
			f.quad(shaded if dimmed else clear,left,right,right+up,left+up,normal,
				Vector2(pane+.002,.998),Vector2(pane+.998,.998),
				Vector2(pane+.998,.002),Vector2(pane+.002,.002))
			f.bar(m.steel,jamb-normal*.04,jamb+up-normal*.04,.41)
			if count%8 in [2,3,5]:
				var drop := [.58,1.08,1.47][count%3] as float
				f.quad(m.steel,left+up+normal*.08,right+up+normal*.08,
					right+up+normal*.08-Vector3.UP*drop,left+up+normal*.08-Vector3.UP*drop,normal)
			count += 1
		f.bar(m.edge,a+face+up*.68,b+face+up*.68,.19)
		f.bar(m.steel,b+face-normal*.04,b+up+face-normal*.04,.36)
	return _mount(building,label,f,Vector3.ZERO)

static func _print_lenses(m: Materials) -> ShaderMaterial:
	var bright := PackedVector4Array()
	var muted := PackedVector4Array()
	for i in 9:
		var x := -8.44+float(i)*.86
		var length := 2.14+float(i)*1.56
		var cores := bright if i<7 else muted
		cores.append(Vector4(x,9.66-length*.5,.29,length))
	for stripe in 11:
		var y := 9.54-stripe*1.81
		var length := 7.24 if stripe<5 else (4.55 if stripe<8 else 3.40)
		var cores := bright if stripe<6 else muted
		cores.append(Vector4(1.36+length*.5,y,length,.34 if stripe<6 else .25))
	for i in 5:
		muted.append(Vector4(-2.71+.66*i,-10.40,.23,1.61))
	var face := CITY._lens_face(m.print_enamel,m.violet,bright,m.indigo,muted)
	face.set_shader_parameter(&"lamp_power",1.36)
	face.set_shader_parameter(&"muted_power",.55)
	face.set_shader_parameter(&"bare_lens_count",5)
	return face

static func _building_frame(host: Node3D, local_pos: Vector3, yaw_deg := 0.0) -> Transform3D:
	return host.transform * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), local_pos)

static func _roof_truss_legs(g: SET, frame: Transform3D, half_span: float, height: float) -> void:
	# Full 3D industrial rooftop sign scaffolding: twin A-frames, diagonal cross-bracing,
	# maintenance catwalk deck, safety handrail, and forward-mounted uplight housings.
	for side: float in [-1.0, 1.0]:
		var top := frame * Vector3(side * half_span, -0.2, -0.35)
		var foot := frame * Vector3(side * half_span, -height, -0.35)
		var back_foot := frame * Vector3(side * half_span, -height, -2.9)
		var mid_back := frame * Vector3(side * half_span, -height * 0.52, -1.65)
		g.rod("signal_steel", foot, top, 0.38)
		g.rod("chase_steel", back_foot, top, 0.30)
		g.rod("chase_steel", foot, mid_back, 0.22)
		g.box("plant_sill", foot + Vector3.UP * 0.22, Vector3(1.2, 0.44, 1.2))
		g.box("plant_sill", back_foot + Vector3.UP * 0.18, Vector3(1.0, 0.36, 1.0))
	# Cross X-bracing between left & right truss towers
	var tl := frame * Vector3(-half_span, -0.4, -0.5)
	var tr := frame * Vector3(half_span, -0.4, -0.5)
	var bl := frame * Vector3(-half_span, -height + 0.3, -0.5)
	var br := frame * Vector3(half_span, -height + 0.3, -0.5)
	g.rod("chase_steel", bl, tr, 0.22)
	g.rod("chase_steel", br, tl, 0.22)
	# Rear service catwalk grating + front uplight bracket bar
	var cat_y := -minf(height * 0.62, 2.3)
	g.box("signal_steel", frame * Vector3(0.0, cat_y, -1.35), Vector3(half_span * 2.1, 0.24, 1.45))
	g.rod("chase_steel", frame * Vector3(-half_span * 1.02, cat_y + 1.05, -2.02),
		frame * Vector3(half_span * 1.02, cat_y + 1.05, -2.02), 0.14)
	for lx: float in [-half_span * 0.62, half_span * 0.62]:
		var arm_base := frame * Vector3(lx, -height * 0.72, -0.25)
		var arm_tip := frame * Vector3(lx, -height * 0.68, 1.55)
		g.rod("chase_steel", arm_base, arm_tip, 0.16)
		g.box("signal_steel", arm_tip, Vector3(0.75, 0.32, 0.55))

static func _print_shop(building: Node3D, m: Materials, g: SET) -> void:
	# CanalPrintworks (36x27, front face z=+13.5, setback terrace y=32.0):
	# Replace old pink stick lines with a heavy corner mega-screen, projecting amber neon & roof channel brand.
	var screen_frame := _building_frame(building, Vector3(-7.8, -8.5, 13.75))
	NIVALIS_ADS.place_billboard(g, screen_frame, 1, Vector2(13.2, 22.8), 0.72, 0.0, false, 0.44)
	# Heavy structural wall brackets bracing the mega-screen
	for dy: float in [-9.2, 0.0, 9.2]:
		for dx: float in [-5.2, 5.2]:
			g.rod("signal_steel", screen_frame * Vector3(dx, dy, -0.65), screen_frame * Vector3(dx, dy, 0.72), 0.40)
	# Right-flank projecting vertical brush neon (N11 深夜酒場) + lower canyon-facing vertical street blade
	var blade_frame := _building_frame(building, Vector3(14.8, 3.5, 13.9), -10.0)
	NIVALIS_ADS.place_neon_sign(g, blade_frame, 10, 3.1, true, 0.45, false)
	for dy: float in [-4.0, 4.0]:
		g.rod("chase_steel", blade_frame * Vector3(0.0, dy, -1.6), blade_frame * Vector3(0.0, dy, 0.65), 0.34)
	var canyon_blade := _building_frame(building, Vector3(19.2, -13.5, 4.2), 28.0)
	g.box("signal_steel", canyon_blade * Vector3(0.0, 0.0, 0.25), Vector3(2.8, 8.6, 0.52))
	g.rod("chase_steel", canyon_blade * Vector3(-2.6, 2.8, -0.4), canyon_blade * Vector3(0.0, 2.8, 0.25), 0.28)
	g.rod("chase_steel", canyon_blade * Vector3(-2.6, -2.8, -0.4), canyon_blade * Vector3(0.0, -2.8, 0.25), 0.28)
	STREET_SIGNS.place_face(g, canyon_blade, Vector3(0.0, 0.0, 0.54), Vector2(2.45, 8.1), "v", 2)
	# Rooftop front terrace 3D gold channel brand (H09 심야식당)
	var roof_brand := _building_frame(building, Vector3(2.2, 34.4, 11.4))
	NIVALIS_ADS.place_brand_emblem(g, roof_brand, 4, 15.2, 0.30, false)
	_roof_truss_legs(g, roof_brand, 5.4, 3.0)
	# Real raking cyan & warm-amber wall spill lights casting shadows across pilasters
	var display := Node3D.new()
	display.name = &"QuaysideCoilWorks"
	display.position = Vector3(-7.8, -8.5, 14.8)
	building.add_child(display)
	_spill(display, Vector3(0.0, 1.0, 2.4), Color("68c0dc"), 15.5, 2.05)
	_rake(display, &"CyanScreenReturn", Vector3(8.2, 5.5, 2.2),
		Vector3(16.8, -4.0, -1.2), Color("74c8e0"), 21.0, 9.5, 36.0, 1.25)
	_rake(display, &"AmberBladeWash", Vector3(22.4, 12.0, 1.4),
		Vector3(15.0, 3.0, -1.1), Color("f0a458"), 20.0, 8.0, 38.0, 1.05)
	CITY.LIGHT._fog(display, &"PrintworksScreenAir", Vector3(6.0, 1.5, 4.0), Vector3(24.0, 24.0, 12.0),
		0.018, Color("56d8f2"), Color("0c2432"), Vector3(0.32, 0.48, 0.54))

static func _telegraph(building: Node3D, m: Materials, g: SET) -> void:
	# CanalTelegraph (27x24, front face z=+12.0, roof y=19.5):
	# Replace stick glyphs (o o o / P / z & 777) with Kabukicho sleeve lightbox, 3D neon, wide box & roof channel sign.
	var sleeve_frame := _building_frame(building, Vector3(-5.8, -1.8, 12.25))
	NIVALIS_ADS.place_billboard(g, sleeve_frame, 10, Vector2(6.8, 20.8), 0.72, 0.0, false, 0.44)
	for dy: float in [-8.2, 0.0, 8.2]:
		g.rod("signal_steel", sleeve_frame * Vector3(0.0, dy, -0.65), sleeve_frame * Vector3(0.0, dy, 0.72), 0.36)
	# Right mid-facade 3D ribbed-pan neon (N12 CYBER REPAIR 義体整備)
	var repair_frame := _building_frame(building, Vector3(5.6, -5.8, 12.25))
	NIVALIS_ADS.place_neon_sign(g, repair_frame, 11, 2.55, false, 0.42, false)
	# Lower-right weathered wide acrylic lightbox (B08 鳥天狗 warm amber)
	var wide_frame := _building_frame(building, Vector3(5.2, -16.8, 12.25))
	NIVALIS_ADS.place_billboard(g, wide_frame, 7, Vector2(11.6, 5.0), 0.65, 0.0, false, 0.46)
	# Rooftop front parapet 3D cyan channel brand (H06 寿司バー)
	var roof_brand := _building_frame(building, Vector3(-1.2, 24.4, 11.6))
	NIVALIS_ADS.place_brand_emblem(g, roof_brand, 1, 12.4, 0.25, false)
	_roof_truss_legs(g, roof_brand, 4.4, 4.9)
	# West canyon flank projecting amber/cyan vertical blade sign facing the skybridge gap
	var west_canyon := _building_frame(building, Vector3(-14.6, 5.2, 3.8), -26.0)
	g.box("signal_steel", west_canyon * Vector3(0.0, 0.0, 0.25), Vector3(2.6, 7.8, 0.48))
	g.rod("chase_steel", west_canyon * Vector3(2.4, 2.5, -0.4), west_canyon * Vector3(0.0, 2.5, 0.25), 0.26)
	g.rod("chase_steel", west_canyon * Vector3(2.4, -2.5, -0.4), west_canyon * Vector3(0.0, -2.5, 0.25), 0.26)
	STREET_SIGNS.place_face(g, west_canyon, Vector3(0.0, 0.0, 0.52), Vector2(2.3, 7.3), "v", 6)
	# Localized raking lights and warm canyon spill
	var main := Node3D.new()
	main.name = &"TelegraphTenants"
	main.position = Vector3(-5.8, -1.8, 13.4)
	building.add_child(main)
	_spill(main, Vector3(0.5, 2.0, 2.2), Color("eba866"), 12.5, 1.65)
	_rake(main, &"TelegraphCyanReturn", Vector3(11.4, -3.5, 1.6),
		Vector3(6.5, -13.5, -1.2), Color("72c8d8"), 19.5, 8.6, 35.0, 1.15)
	_rake(main, &"TelegraphAmberLower", Vector3(10.8, -14.8, 1.5),
		Vector3(2.2, -25.0, -1.1), Color("ec9e52"), 20.0, 7.2, 40.0, 0.96)
	CITY.LIGHT._fog(main, &"MintCartridgeAir", Vector3(5.2, -5.2, 3.2), Vector3(19.0, 18.0, 11.0),
		0.015, Color("b8dce4"), Color("1a2224"), Vector3(0.40, 0.44, 0.42))

static func _transit(building: Node3D, m: Materials, g: SET) -> void:
	# EastQuayRoof (41x18, front face z=+9.0, roof y=179.6):
	# Replace identical white stick-hexagons & bent wire with heavy steel-trussed lightbox, 3D channel brand & neon.
	var roof := 179.6
	# West rooftop gantry: weathered warm ivory-amber acrylic lightbox (B06 元祖 汐屋)
	var west_box := _building_frame(building, Vector3(-11.2, roof + 4.3, 7.2))
	NIVALIS_ADS.place_billboard(g, west_box, 5, Vector2(13.8, 6.5), 0.35, 0.0, false, 0.36)
	_roof_truss_legs(g, west_box, 4.9, 4.4)
	# Center-east rooftop gantry: industrial 3D rooftop truss channel brand (H08 DIFFUSE)
	var east_brand := _building_frame(building, Vector3(4.8, roof + 3.8, 7.2))
	NIVALIS_ADS.place_brand_emblem(g, east_brand, 3, 11.4, 0.25, false)
	_roof_truss_legs(g, east_brand, 4.0, 3.9)
	# Far-east roof corner: 3D dot-gothic neon marquee (N14 24H 営業中)
	var corner_neon := _building_frame(building, Vector3(16.8, roof + 2.8, 7.9))
	NIVALIS_ADS.place_neon_sign(g, corner_neon, 13, 1.72, false, 0.22, false)
	_roof_truss_legs(g, corner_neon, 2.3, 2.9)
	# Front-west dockside vertical street signboard face bolted to facade below parapet
	var dock_blade := _building_frame(building, Vector3(-16.8, roof - 9.2, 9.35))
	g.box("signal_steel", dock_blade * Vector3(0.0, 0.0, 0.28), Vector3(3.1, 8.6, 0.56))
	STREET_SIGNS.place_face(g, dock_blade, Vector3(0.0, 0.0, 0.58), Vector2(2.75, 8.2), "v", 4)
	# Real warm & cool rooftop bounce lights sculpting the zinc foreground roof!
	var lamps := Node3D.new()
	lamps.name = &"EastQuaySignLamps"
	lamps.position = Vector3(0.0, roof, 7.5)
	building.add_child(lamps)
	_rake(lamps, &"WestLightboxRoofWash", Vector3(-11.2, 1.5, 1.2),
		Vector3(-9.5, 0.1, -3.6), Color("f2c68e"), 13.0, 4.4, 40.0, 0.35)
	_rake(lamps, &"EastBrandRoofWash", Vector3(5.0, 1.8, 1.4),
		Vector3(3.2, 0.1, -4.5), Color("d6e4ec"), 14.0, 3.6, 42.0, 0.32)
	_rake(lamps, &"EastQuayFacadeSpill", Vector3(-14.5, -1.2, 2.4),
		Vector3(-12.0, -14.5, 1.2), Color("f0ae6a"), 18.0, 5.2, 42.0, 0.45)

static func _converter_frontage(city: Node3D, g: SET) -> void:
	# Converter tower (Rect2(73, -130, 48, 33), front z=-97, top y=36):
	# Anchor giant steel-truss gantry mega-screen, rusty pan neon & rooftop 3D channel brand.
	var gantry_frame := Transform3D(Basis.IDENTITY, Vector3(104.2, 12.5, -96.4))
	NIVALIS_ADS.place_billboard(g, gantry_frame, 0, Vector2(25.5, 12.8), 0.85, 0.0, false, 0.46)
	for dx: float in [-9.5, 0.0, 9.5]:
		for dy: float in [-4.8, 4.8]:
			g.rod("signal_steel", gantry_frame * Vector3(dx, dy, -1.1), gantry_frame * Vector3(dx, dy, 0.7), 0.45)
	# Lower-right 3D rusty steel pan neon (N02 RAMEN ラーメン屋本舗)
	var ramen_frame := Transform3D(Basis.IDENTITY, Vector3(100.8, -7.2, -96.5))
	NIVALIS_ADS.place_neon_sign(g, ramen_frame, 1, 3.4, false, 0.45, false)
	# Rooftop crown 3D channel brand (H10 КИБЕРТЕХ)
	var roof_brand := Transform3D(Basis.IDENTITY, Vector3(98.0, 39.4, -98.4))
	NIVALIS_ADS.place_brand_emblem(g, roof_brand, 5, 20.5, 0.30, false)
	_roof_truss_legs(g, roof_brand, 7.6, 3.8)
	# Real raking lights & atmospheric neon light-pollution fog around the Converter mega-screen & neon
	var host := Node3D.new()
	host.name = &"ConverterSignLights"
	host.position = Vector3(104.2, 12.5, -94.2)
	city.add_child(host)
	_rake(host, &"ConverterScreenWash", Vector3(0.0, -5.8, 1.4),
		Vector3(-6.0, -24.0, -2.5), Color("76c8e4"), 28.0, 9.6, 42.0, 1.15)
	_rake(host, &"ConverterNeonWarm", Vector3(1.5, -20.0, 1.2),
		Vector3(-4.0, -34.0, -2.2), Color("ee8858"), 23.0, 8.2, 40.0, 0.95)
	CITY.LIGHT._fog(host, &"ConverterNeonPollution", Vector3(-1.5, -8.5, 6.2), Vector3(34.0, 34.0, 15.0),
		0.015, Color("b46ac8"), Color("180e20"), Vector3(0.46, 0.36, 0.48))

static func _midground_towers_signage(city: Node3D, g: SET) -> void:
	# CanalRelayAnnex (35x29, front z=+14.5, top y=45.6)
	var annex := city.get_node_or_null(^"CanalRelayAnnex") as Node3D
	if annex != null:
		var sleeve := _building_frame(annex, Vector3(-7.6, 12.5, 14.8))
		NIVALIS_ADS.place_billboard(g, sleeve, 9, Vector2(7.4, 23.0), 0.72, 0.0, false, 0.46)
		var bar_neon := _building_frame(annex, Vector3(6.2, 33.5, 14.8))
		NIVALIS_ADS.place_neon_sign(g, bar_neon, 6, 3.1, false, 0.45, false)
		_rake(annex, &"AnnexNeonWash", Vector3(6.2, 31.8, 16.4),
			Vector3(3.0, 18.0, 14.2), Color("64d2ec"), 19.0, 5.8, 38.0, 0.58)
	# HarbourClearingHouse (jacket 59.5x42, front z=+21.0, top y=60.8)
	var clearing := city.get_node_or_null(^"HarbourClearingHouse") as Node3D
	if clearing != null:
		var pulse := _building_frame(clearing, Vector3(-4.5, 31.5, 21.3))
		NIVALIS_ADS.place_billboard(g, pulse, 3, Vector2(18.5, 18.5), 0.82, 0.0, false, 0.44)
		var roof_music := _building_frame(clearing, Vector3(-8.5, 66.2, 17.6))
		NIVALIS_ADS.place_brand_emblem(g, roof_music, 0, 18.5, 0.30, false)
		_roof_truss_legs(g, roof_music, 6.8, 5.5)
	# EastRelayExchange (lower pod 88x61, corner R=16 centered at (-32, 12); flight_deck 96x67):
	# Mount B12 scrolling ticker cleanly outside the R=16 southwest curve on steel standoff struts,
	# plus upper-deck and lower-flank vertical industrial signboards facing into the harbour.
	var exchange := city.get_node_or_null(^"EastRelayExchange") as Node3D
	if exchange != null:
		var ticker := _building_frame(exchange, Vector3(-42.6, 43.2, 26.8), -34.0)
		NIVALIS_ADS.place_billboard(g, ticker, 11, Vector2(22.0, 4.6), 0.72, 0.0, false, 0.54)
		for tx: float in [-8.0, 0.0, 8.0]:
			g.rod("signal_steel", ticker * Vector3(tx, 0.0, -3.2), ticker * Vector3(tx, 0.0, 0.5), 0.44)
		var upper_blade := _building_frame(exchange, Vector3(-43.2, 106.5, 22.0), -40.0)
		g.box("signal_steel", upper_blade * Vector3(0.0, 0.0, 0.35), Vector3(3.8, 13.0, 0.72))
		for dy: float in [-4.5, 4.5]:
			g.rod("chase_steel", upper_blade * Vector3(0.0, dy, -3.4), upper_blade * Vector3(0.0, dy, 0.35), 0.44)
		STREET_SIGNS.place_face(g, upper_blade, Vector3(0.0, 0.0, 0.74), Vector2(3.35, 12.2), "v", 5)
		var west_flank := _building_frame(exchange, Vector3(-40.2, -4.5, 13.5), -56.0)
		g.box("signal_steel", west_flank * Vector3(0.0, 0.0, 0.32), Vector3(3.6, 13.8, 0.68))
		for dy: float in [-4.8, 4.8]:
			g.rod("chase_steel", west_flank * Vector3(0.0, dy, -2.6), west_flank * Vector3(0.0, dy, 0.32), 0.40)
		STREET_SIGNS.place_face(g, west_flank, Vector3(0.0, 0.0, 0.70), Vector2(3.2, 13.0), "v", 1)
		var motel := _building_frame(exchange, Vector3(-33.5, 0.5, 27.4))
		NIVALIS_ADS.place_neon_sign(g, motel, 9, 3.8, false, 0.55, false)
		_rake(exchange, &"ExchangeUndercroftAmber", Vector3(-33.5, -1.5, 29.4),
			Vector3(-25.0, -24.0, 26.2), Color("ea9252"), 29.0, 9.6, 44.0, 1.15)
		CITY.LIGHT._fog(exchange, &"ExchangeMotelAir", Vector3(-34.0, 1.0, 32.0), Vector3(26.0, 26.0, 14.0),
			0.014, Color("72bcd4"), Color("121e28"), Vector3(0.40, 0.46, 0.50))

static func _exchange_projectors(exchange: Node3D, m: Materials) -> void:
	var f := ART.MeshBuilder.new()
	# The projectors hang below the western shoulder of the relay crown.
	# Their throw picks out the ramp and the edge of the gallery one deck down.
	var first := Vector3(-35.68,92.72,4.78)
	var second := Vector3(-34.83,92.72,11.52)
	var lens := CITY._lamp(Color("8bc8e0"),1.13)
	for offset: Vector3 in [first,second]:
		f.box(m.steel,offset+Vector3(1.66,1.57,0.),Vector3(1.57,2.49,1.02))
		f.box(m.edge,offset,Vector3(5.61,1.15,2.58))
		for channel: float in [-.66,.62]:
			f.box(lens,offset+Vector3(-.28,-.60,channel),Vector3(3.78,.14,.61))
		f.box(m.steel,offset+Vector3(0.,-.79,-1.04),Vector3(5.05,.42,.25))
	var fixture := _mount(exchange,&"RelayInspectionProjectors",f,Vector3.ZERO)
	_rake(fixture,&"WestDeckInspectionLight",first+Vector3(-.28,-.79,.62),
		Vector3(-37.7,58.8,14.6),Color("81c1d9"),45.,10.8,19.)

static func _hotel_lintel(hotel: Node3D, m: Materials) -> void:
	var f := ART.MeshBuilder.new()
	# Three lengths of amber glass are recessed into the band above the upper
	# room windows. Their downlight picks out the warm lintels on the floor below.
	var sill := Vector3(-2.,78.45,11.05)
	_strip(f,m,m.amber,sill,17.6,3)
	# The lift vestibule on the western setback carries two small opal lanterns.
	# Dark louvers divide their light into short vertical bays.
	var stair_glass := CITY._lamp(Color("eac089"),.88)
	for z: float in [-4.28,1.84]:
		var lantern := Vector3(-8.13,88.94,z)
		f.box(m.edge,lantern,Vector3(.58,6.46,1.75))
		for pane: float in [-2.02,-.10,1.82]:
			f.box(stair_glass,lantern+Vector3(-.34,pane,0.),Vector3(.18,1.45,1.16))
		f.box(m.steel,lantern+Vector3(-.20,-3.08,0.),Vector3(.92,.28,2.08))
	var fitting := _mount(hotel,&"LoungeValance",f,Vector3.ZERO)
	_rake(fitting,&"LoungeDownlight",sill+Vector3(2.2,-.54,.80),
		Vector3(-5.,57.,10.53),Color("e8a779"),31.,7.2,46.)
	_rake(fitting,&"StairLandingWash",Vector3(-8.76,86.29,1.84),
		Vector3(-13.78,81.20,2.17),Color("eac089"),13.,2.8,34.)

static func _dispatch_baffles(dispatch: Node3D, m: Materials) -> void:
	var f := ART.MeshBuilder.new()
	# Emergency red filters are bolted into the projecting lower baffle at
	# the control windows. The upward throw only catches this concrete face.
	var rust_red := CITY._lamp(Color("dd7457"),1.05)
	var sill := Vector3(-12.,108.72,21.84)
	_strip(f,m,rust_red,sill,25.4,5)
	# One bank of the service gantry has its own maintenance light. The ledge
	# and the existing baffles interrupt the red spill against the concrete.
	var gantry := Vector3(-23.25,149.83,22.11)
	f.box(m.steel,gantry,Vector3(7.92,1.08,1.12))
	f.box(rust_red,gantry+Vector3(1.49,-.58,.31),Vector3(3.40,.16,.61))
	f.box(rust_red,gantry+Vector3(-2.65,-.58,.31),Vector3(1.55,.16,.61))
	f.box(m.edge,gantry+Vector3(0.,-.51,.76),Vector3(7.89,.65,.43))
	var fitting := _mount(dispatch,&"ControlFloorSill",f,Vector3.ZERO)
	_rake(fitting,&"ControlRoomReturn",sill+Vector3(-8.,.54,1.16),
		Vector3(-6.,139.,20.5),Color("ec7963"),42.,6.8,42.)
	_rake(fitting,&"ControlGantryDownlight",gantry+Vector3(1.49,-.69,.33),
		Vector3(-18.4,129.5,20.66),Color("ec8072"),28.,8.4,24.)

static func _archives(building: Node3D, m: Materials, g: SET) -> void:
	# Hang a vertical weathered lightbox sleeve from HarbourSignalHouse's west cantilever wing.
	var anchor := _building_frame(building, Vector3(-44.19, 159.92, 18.0))
	for z: float in [-1.29, 1.28]:
		var mount_x := 8.6 + z
		g.box("signal_steel", anchor * Vector3(mount_x, 15.0, -4.1), Vector3(1.4, 2.6, 0.8))
		g.rod("chase_steel", anchor * Vector3(mount_x, 14.5, -4.2), anchor * Vector3(0.0, 14.5, z), 0.65)
	NIVALIS_ADS.place_billboard(g, anchor, 10, Vector2(8.8, 28.0), 0.35, 0.0, false, 0.38)

static func _repeater(intake: Node3D, m: Materials, g: SET) -> void:
	var frame := _building_frame(intake, Vector3(2.76, 12.6, 1.0))
	NIVALIS_ADS.place_neon_sign(g, frame, 5, 1.85, false, 0.25, false)
