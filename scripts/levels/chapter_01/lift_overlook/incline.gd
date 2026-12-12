extends Node3D
## Service bridge in the lift frame. Increasing s runs uphill. All level
## buildings stay vertical in the city frame, only the track follows the grade.
const S = preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const HARDWARE = preload("res://scripts/levels/chapter_01/lift_overlook/hardware.gd")
const STEEL = preload("res://art/h06_lift_exterior/overlook_steel.gdshader")
const F = preload("res://scripts/levels/chapter_01/air_chase/chase_finishes.gd")
const LT = preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const L = preload("res://scripts/levels/chapter_01/lift_landmark_district.gd")
const G = 6./10.4
const LEAVE = 15.5
const ENTER = 255.
const FOOT = -92.
var plating = F._metal(Color("484445"), Color("b4b3aa"), Vector2(4.6, 2.24), 2.88, .31)
var concrete: StandardMaterial3D
var panel: StandardMaterial3D
var armor: StandardMaterial3D
var edge: StandardMaterial3D
var enamel: StandardMaterial3D
var safety: StandardMaterial3D
var white: StandardMaterial3D
var sodium: StandardMaterial3D
var red: StandardMaterial3D
var blue: StandardMaterial3D
var glass: StandardMaterial3D
var rail
var shell = S.MeshBuilder.new()
var inclined = S.MeshBuilder.new()
var fixtures = S.MeshBuilder.new()
var grade_len = sqrt(1.+G*G)
var rail_y = -6.78
var tower: Node3D

var sheaves: Array[MeshInstance3D] = []
var wheelmesh: ArrayMesh
var nickel: StandardMaterial3D
var oxide = F._metal(Color("9c522a"), Color("dba668"), Vector2(3.7, 2.15), 1.87, .55)
var black = F._metal(Color("282724"), Color("758290"), Vector2(2.7, 1.49), 1.6, .33)
var pearl = F._metal(Color("a29e91"), Color("c4c7b5"), Vector2(3.3, 1.65), 2.71, .45)
var amber = HARDWARE.diffuser(Color("ff8837"), 2.8)
var green = HARDWARE.diffuser(Color("a5ffde"), 2.1)

func galvanized(tint: String, relief: float, rough: float):
	var m = F._concrete(L.ROOF_METAL_COLOR, L.ROOF_METAL_NORMAL, L.ROOF_METAL_ROUGHNESS, Color(tint), .13, relief*1.67)
	m.metallic = .71
	m.metallic_texture = preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_Metalness.png")
	m.roughness = rough*1.25
	m.metallic_specular = .56
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_world_triplanar = false
	return m

var night: Environment

func build(ext):
	name = "LowerWorksLink"
	ext.city.add_child(self)
	# The original kilometre-long model and its outlying piers are not part of the link.
	ext.guideway.hide()
	var guide_frame: Transform3D = ext.guideway.transform
	ext.city.get_node("InclineVerticalPiers").hide()
	ext.city.get_node("TracksideBraces").hide()
	rail = ext.guideway.get_node("WestTrack/RunningSurface").material_override
	var level = ext.guideway.basis*Basis(Vector3.RIGHT, -atan(G))
	transform = Transform3D(level, ext.DECK_CITY_POSITION)
	var origin = to_local(ext.guideway.to_global(Vector3(4.7, 0, 0)))
	rail_y = origin.y+origin.z*G
	tower = ext.city.get_node("Arcologies/CivicPlateau")
	var datum = global_transform
	transform = tower.transform*Transform3D(Basis(Vector3.UP, deg_to_rad(76.)), Vector3(263., 64., 411.))
	ext.city.global_transform = datum*transform.affine_inverse()
	# Retain the wheel/rail contact frame in the relocated city.
	ext.guideway.transform = ext.city.transform.affine_inverse()*guide_frame
	night = ext.NIGHT.duplicate()
	var env = night
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ssao_enabled = true
	env.ssao_radius = 2.26
	env.ssao_power = 1.74
	env.ssao_intensity = 2.4
	env.sky = Sky.new()
	env.sky_rotation = Vector3(0., tower.global_rotation.y, 0.)
	env.fog_sky_affect = .035
	env.volumetric_fog_sky_affect = .11
	env.volumetric_fog_length = 1990.
	env.volumetric_fog_detail_spread = 1.77
	var drops = ext.city.get_node_or_null("GuidewayRain")
	if drops: drops.position = transform*u(0, 21, 4)
	concrete = F._concrete(F.CONCRETE, F.CONCRETE_NORMAL, F.CONCRETE_ROUGH, Color("c5c6c4"), .173, .64)
	panel = F._concrete(F.CONCRETE, F.CONCRETE_NORMAL, F.CONCRETE_ROUGH, Color("7c756d"), .118, .59)
	armor = galvanized("615d59", .33, .63)
	edge = galvanized("d3c8b5", .42, .46)
	enamel = galvanized("998a71", .34, .54)
	safety = galvanized("bd792c", .23, .53)
	white = HARDWARE.diffuser(Color("e2e2cf"), 1.19)
	sodium = HARDWARE.diffuser(Color("ff8c36"), 1.85)
	red = HARDWARE.diffuser(Color("f24623"), 2.7)
	blue = HARDWARE.diffuser(Color("bdc4c0"), .81)
	glass = HARDWARE.diffuser(Color("ed9554"), .67)
	make_bridge()
	make_machinery()
	make_portal(false)
	make_portal(true)
	make_service_lights(ext)
	make_gate()
	var lining = MeshInstance3D.new()
	lining.mesh = shell.bake()
	lining.name = "MachineHouses"
	add_child(lining)
	var rails = MeshInstance3D.new()
	rails.name = "Tracks"
	rails.mesh = inclined.bake()
	rails.rotation.x = atan(G)
	add_child(rails)
	var lamps = MeshInstance3D.new()
	lamps.name = "FixedLuminaires"
	lamps.mesh = fixtures.bake()
	lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lamps)
	_apply_finishes()

func u(x, s, h):
	return Vector3(x, s*G+h, -s)

func span(m, x, s0, s1, h, w, depth):
	var s = (s0+s1)*.5
	inclined.box(m, Vector3(x, h/grade_len, -s*grade_len-h*G/grade_len), Vector3(w, depth, absf(s1-s0)*grade_len))

func seat(m, x, s, h, dim):
	shell.box(m, u(x, s, h), dim)

func lamp(m, x, s, h, dim):
	fixtures.box(m, u(x, s, h), dim)

func beam(src, dst, tint, energy, range_m, angle, fog = .7, shadows = false):
	return LT._wash(self, &"ServiceLight", src, dst, Color(tint), energy, range_m, angle, fog, shadows)

func make_bridge():
	# Drain pans, wheel tracks and a pair of deep structural trusses.
	var front = -26.
	var back = ENTER+60.
	span(plating, 0., front, back, rail_y-1.53, 30.8, 1.86)
	span(armor, 0., front, back, rail_y-2.86, 32.2, .58)
	span(plating, 0., front, back, rail_y-.48, 5.6, .36)
	for x in [-1., 1.]:
		span(armor, 4.7*x, front, back, rail_y-.44, 1.36, .50)
		span(rail, 4.7*x, front, back, rail_y-.055*grade_len, .52, .11)
		span(armor, 12.4*x, front, back, rail_y-4.6, 2.4, 3.2)
		span(armor, 15.85*x, front, back, rail_y+.06, 1.2, 4.8)
		span(armor, 15.85*x, front, back, rail_y+3.37, 1.93, .45)
		span(safety, 15.35*x, front, back, rail_y+3.66, .23, .08)
		for h in [-9.6, -9.05, -3.25]:
			span(armor, 16.*x, LEAVE-1, ENTER+1, h, 1.19, .58)
		var bay = (ENTER-LEAVE)/42.
		for k in 42:
			var d = LEAVE+bay*k
			shell.bar(enamel, u(16*x, d, -3.4), u(16*x, d+bay, -9.31), .53)
			shell.bar(armor, u(16*x, d, -3.4), u(16*x, d, -9.42), .69)
			span(edge, 14.7*x, d, d+.29, rail_y+.37, .22, 2.15)
			span(blue, 15.72*x, d+.58, d+1.76, rail_y+3.68, .23, .12)
			if k%2 == 0:
				seat(armor, 16.*x, d, -2.26, Vector3(1.83, 2.01, 1.24))
				lamp(white, 16.*x, d, -1.23, Vector3(.72, .11, .44))
				lamp(red, 16.89*x, d, -2.18, Vector3(.16, .33, .41))
		# Perforated maintenance ledge, railings and utility tubes.
		span(panel, 17.3*x, LEAVE-1, ENTER+1, -4.22, 1.72, .25)
		for y in [-2.81, -3.52, -6.84, -7.45]:
			span(armor if y<-5 else edge, 18.25*x, LEAVE-1, ENTER+1, y, .28 if y<-5 else .094, .28 if y<-5 else .094)
		for k in 85:
			var d = LEAVE+k*(ENTER-LEAVE)/84.
			shell.bar(enamel, u(18.25*x, d, -4.4), u(18.25*x, d, -2.78), .11)
	for k in range(-3, 54):
		var d = k*5.61
		span(armor, 0., d, d+.42, rail_y-.26, 30., .12)
		for x in [-1., 1.]:
			span(armor, x*8.6, d, d+.3, rail_y-.51, 5.5, .45)
	for d in [25., 246.]:
		var h = d*G-13.-FOOT
		for sign_x in [-1, 1]:
			shell.box(panel, Vector3(11.*sign_x, FOOT+h*.5, -d), Vector3(5.5, h, 6.9))
			shell.box(armor, Vector3(11.*sign_x, FOOT+h-1.6, -d), Vector3(6.7, 2., 7.5))
		seat(concrete, 0, d, -13.92, Vector3(34., 2.38, 7.3))
		span(armor, 0., d-2.9, d+2.9, -11.66, 32., 1.22)
	for d in [29., 90., 147., 197., 246.]:
		var side = -1 if d == 90. else 1
		var at = u(side*16., d, 3.95)
		shell.bar(armor, u(side*16., d, -3.28), at, .42)
		shell.bar(enamel, at, at-Vector3(side*2.25, 0, 0), .33)
		lamp(white, side*14.02, d, 3.68, Vector3(.92, .17, .64))
		beam(u(side*13.9, d, 3.46), u(side*5., d-4, -1),"c8dedb", 5.4, 24., 43., .67, true)
	LT._fog(self, &"ServiceMist", u(0, 46, -24), Vector3(120, 32, 104), .0045, Color("c2d4e6"), Color("21456c"), Vector3(.25, .48, .41))

func make_portal(upper):
	var s = ENTER if upper else LEAVE
	var k = 1. if upper else -1.
	var h = 53. if upper else 28.4
	var roof = s*G+h
	var depth = 72. if upper else 61.
	var center = s+k*depth*.5
	var width = 42. if upper else 40.
	var end = s+k*depth
	var top = 14.92
	var mouth = 16.98
	var sign_light = white if upper else sodium
	var wash = "e8e1bc" if upper else "ffc18e"
	# The full 28 m deck fits under the downhill lip even after the bow has cleared.
	for x in [-1., 1.]:
		var mc = (mouth+width)*.5*x
		var y = (roof+FOOT)*.5
		shell.box(plating, Vector3(mc, y, -center), Vector3(width-mouth, roof-FOOT, depth))
		# Set-back plant wings and buttresses.
		shell.box(concrete, Vector3((width+4.)*x, y-4., -center-6*k), Vector3(9.8, roof-FOOT-8., depth-6.))
		seat(armor, x*18., s-k*.55, 2.21, Vector3(2.68, 27.2, 1.08))
		seat(enamel, x*16.91, s-k*1.34, 3.76, Vector3(.66, 22.8, .57))
		seat(armor, x*19.4, s-k*1.27, 1., Vector3(.48, 28., 1.21))
		seat(concrete, x*20.71, s-k*1.33, -.1, Vector3(2.36, 33.7, 2.5))
		seat(armor, x*20.71, s-k*2.65, -6.8, Vector3(2.48, 6., .36))
		for j in 5:
			seat(safety, 20.71*x, s-2.9*k, -4.3-j*1.24, Vector3(2.51, .49, .21))
		for j in range(-2, 3):
			var v = 6.+j*3.66
			lamp(sign_light, x*17.99, s-k*1.14, v, Vector3(.31, 2.42, .32))
		for j in 8:
			seat(armor, x*17.02, s+k*(2.7+j*5.), 3.1, Vector3(.8, 24.2, .75))
		# Recessed fan banks, horizontal floor seams, service flues.
		for j in range(-5, int((h-3)/6.)):
			var v = 2.6+j*6.
			seat(armor, x*(width+21.)*.5, s-.17*k, v, Vector3(width-21., .24, .42))
			if j%2 == 0:
				seat(armor, 29*x, s-.28*k, v+2.6, Vector3(12.7, 4.7, .66))
				for r in 7:
					seat(enamel, 29*x, s-.64*k, v+.8+r*.55, Vector3(12.55, .25, .38))
			else:
				for m in 4:
					lamp(blue if (m+j)%3 == 0 else glass, x*(24.+m*3.1), s-.38*k, v+1.75, Vector3(2.73, .89, .23))
		for px in [36., 37.6, 38.7]:
			var post_h = h-3.+28.
			shell.cylinder(armor, Vector3(px*x, s*G-28., -s+k*1.09), .52 if px == 36. else .3, post_h)
			for j in range(-2, int(h/7.)):
				seat(edge, px*x, s-k*1.09, 7.*j, Vector3(1.39, .23, 1.35))
		# Pressure housings and roof parapets silhouetted against the floodlight.
		seat(armor, 29*x, s, h+.46, Vector3(22.8, 1.32, 1.87))
		shell.box(armor, Vector3(27.*x, roof+1.7, -s-11.*k), Vector3(15., 3.4, 9.))
		for j in 5:
			shell.box(enamel, Vector3(27.*x, roof+.37+j*.62, -s-6.42*k), Vector3(14.8, .28, .33))
		for j in range(7):
			var ds = 4.+5.5*j
			shell.box(armor, Vector3((width+8.99)*x, y-2.8, -s-k*(ds+2.)), Vector3(.26, roof-FOOT-7., .46))
		for j in range(-3, int((h-7)/5.3)):
			var v = j*5.3
			seat(armor, x*(width+9.), s+k*depth*.52, v-k*G*depth*.52, Vector3(.5, .44, depth-.1))
			for m in 8:
				if ((j*13+m*5+int(x))%7+7)%7<2: continue
				lamp(blue if m%3 else glass, x*(width+9.01), s+k*(m*4.+6.8), v-k*G*(m*4.+6.8)+1.84, Vector3(.26, 1.34, 3.12))
		# Caution lights are mounted on the face rather than drawn on the feed.
		seat(armor, x*17.2, s-k*2., 16.46, Vector3(1.55, 3.2, .68))
		for h1 in [15.85, 17.12]:
			lamp(red, x*17.2, s-k*2.49, h1, Vector3(.78, .7, .37))
		seat(armor, x*20., s-k*2.61, 18., Vector3(2.46, 1.02, 2.12))
		lamp(white, x*20., s-k*3.39, 17.42, Vector3(1.89, .22, .52))
		beam(u(x*20., s-k*3.51, 17.2), u(x*20.4, s-k*2.58, 3.),"cfc7b4", 9.9, 27., 34., 1.25)
	# Full-depth tunnel. A short hood connects the flat lintel to the pitched soffit.
	span(armor, 0., s, end, 14.91, 34.25, 1.1)
	span(panel, 0., s, end, 17.02, 34., 2.61)
	seat(concrete, 0., s+2.03*k, (h+top)*.5, Vector3(34., h-top, 4.16))
	shell.box(panel, Vector3(0, roof-1.75, -center), Vector3(34., 3.5, depth))
	shell.box(panel, Vector3(0, (roof+FOOT)/2, -end), Vector3(34., roof-FOOT, 1.6))
	var base_top = s*G-11.96
	shell.box(panel, Vector3(0, (FOOT+base_top)*.5, -s-.72*k), Vector3(35., base_top-FOOT, 1.65))
	seat(armor, 0, s-.66*k, 15.93, Vector3(35.7, 3.54, 1.64))
	seat(enamel, 0, s-1.57*k, 14.39, Vector3(35.36, .45, .54))
	seat(armor, 0, s-k, 18.14, Vector3(75.3, .95, 2.76))
	for i in 6:
		lamp(sign_light, -13.3+5.32*i, s-k*1.36, 14.06, Vector3(4.68, .18, .56))
		seat(enamel, -12.05+4.82*i, s-.22*k, 21., Vector3(4.63, 4.23, .4))
	for j in 5:
		var t = s+k*(2.32+j*6.46)
		span(armor, 0., t-.61, t+.61, 13.93, 34., .62)
		for x in [-1., 1.]:
			lamp(sodium, x*9.42, t, 13.43, Vector3(7.8, .21, .79))
		if j in [0, 2, 4]:
			beam(u(0, t, 13.04), u(0, t-2*k, .34),"ffd09e", 8.0, 31., 52., .37, j == 0)
	if upper:
		for j in range(4):
			var yy = 26.6+6.*j
			seat(armor, 0, s-k*.28, yy, Vector3(34.5, 4.21, .63))
			for q in range(14):
				var tone = blue if (q*3+j*5)%9<2 else (glass if (q+3*j)%10 == 2 else panel)
				lamp(tone, -15.+q*2.29, s-k*.66, yy+.24, Vector3(1.99, 2.94, .15))
			seat(enamel, 0, s-.84*k, yy-2.11, Vector3(35.9, .29, 1.41))
		seat(armor, 0, s-.65*k, 46.47, Vector3(39.1, 1.3, 1.27))
		seat(enamel, 0, s-1.*k, 46.91, Vector3(38.84, .52, 1.09))
		seat(armor, 0, s+8*k, h+3.73, Vector3(28., 7.47, 14.))
		for j in range(8):
			seat(enamel, 0, s+.82*k, h+1.+j*.68, Vector3(27., .33, .43))
	for x in [-1., 1.]:
		beam(u(x*10., s-k*3.33, 18.69), u(x*10., s-k*.54, 25.),"bbbcc0", 3.4, 17., 54., .54)
		beam(u(11*x, s-1.5*k, 13.56), u(9.*x, s-9.*k, -.65), wash, 7.8, 32., 51., .58, true)
	LT._fog(self, &"ShaftAir", u(0, s+3.*k, 3.9), Vector3(35, 20, 27), .017, Color("d3dfef"), Color("595954") if upper else Color("91432e"), Vector3(.48, .45, .42))
	var tag = Label3D.new()
	tag.font = preload("res://assets/fonts/signage/DotGothic16-Regular.ttf")
	tag.font_size = 64
	tag.pixel_size = .0275
	tag.outline_size = 0
	tag.text = "上 层 卸 载 区" if upper else "地 下 货 运"
	tag.modulate = Color(.84, .80, .7)
	tag.position = u(0, s-1.58*k, 15.91)
	tag.rotation.y = 0. if upper else PI
	add_child(tag)

# Bridge spill and vertical grazes are limited to this connection. No city
# exposure or environment changes are required to read the moving deck.

func graze(at, to, tint, energy, reach, angle):
	var l = beam(at, to, tint, energy, reach, angle, .025, false)
	l.spot_attenuation = .52
	l.spot_angle_attenuation = .83

func make_service_lights(ext):
	for s in [LEAVE, ENTER]:
		var k = 1. if s == ENTER else -1.
		for x in [-1., 1.]:
			graze(u(x*24., s-9.*k, 16.), u(x*18.5, s, -3.2),"ffd4a2", 5.6, 45., 51.)
			graze(u(x*31., s-6.*k, 14.), u(x*34., s, .2),"f0dac6", 3.1, 44., 50.)
			graze(u(x*13., s-12.*k, 11.), u(x*2., s, 13.6),"dab592", .6, 35., 56.)
			graze(u(x*49.7, s-5.*k, 15.5), u(x*48., s+k*14., -9.),"d8d5c9", 3.6, 57., 50.)
			graze(u(x*39., s-3.*k, 5.), u(x*41., s, -1.),"ffc484", 1.78, 37., 56.)
			# Two pools of interior light repeat behind the lip.
			for q in [4.8, 16.8]:
				graze(u(x*14., s+k*q, 9.3), u(x*6., s+k*q, -4.),"ff8c36", 2.7, 26., 39.)
	for x in [-1., 1.]:
		for d in [27., 64., 110., 163., 222., 244.]:
			# Emergency aisle: grazing blue on galvanized supports, amber marker every other bay.
			graze(u(x*22., d, 2.), u(x*16., d, -8.),"e2cdaf", 4.8, 26., 51.)
			graze(u(x*19., d, 7.4), u(x*8., d, -5.),"e6ddce", 3.4, 29., 57.)
			span(armor, 18.46*x, d-1.34, d+1.34, -3.48, .72, .64)
			span(white, 18.86*x, d-.85, d+.85, -3.42, .14, .22)
		span(armor, 17.91*x, LEAVE, ENTER, -5.15, 1.03, .65)
		for d in range(18, 254, 4):
			span(blue, 18.44*x, d, d+3.4, -5.15, .072, .115)
		for j in range(34):
			var s = 21.3+j*6.89
			shell.bar(enamel, u(18.08*x, s, -4.2), u(16.*x, s, -7.03), .32)
	# Keep the car visible as a tiny moving shape between the two buildings.
	var b = S.MeshBuilder.new()
	var trim = MeshInstance3D.new()
	for x in [-1., 1.]:
		for h in [-.29, -1.39]:
			b.box(armor, Vector3(0, h, 10.69*x), Vector3(24., .17, .24))
		for j in range(17):
			var u0 = -11.04+j*1.37
			b.bar(safety, Vector3(u0, -.51, 10.74*x), Vector3(u0+.53, -1.14, 10.74*x), .59)
		for z in [-9.7, 9.7]:
			b.box(armor, Vector3(x*13.7, .94, z), Vector3(.45, 1.86, .48))
			b.box(sodium, Vector3(x*13.7, 2., z), Vector3(.42, .46, .47))
			b.box(armor, Vector3(x*13.7, 2.27, z), Vector3(.49, .1, .48))
			L._pinpoint_star(ext, ext.transform.affine_inverse()*(Vector3(preload("res://scripts/levels/chapter_01/chapter_layout.gd").ARENA_DECK.get_center().x+x*13.7, 2., preload("res://scripts/levels/chapter_01/chapter_layout.gd").ARENA_DECK.get_center().y+z)), 28., Color("ffa949"), x*z)
	trim.name = "DeckSillMarkers"
	ext.add_child(trim)
	trim.basis = ext.basis.inverse()
	var mid = preload("res://scripts/levels/chapter_01/chapter_layout.gd").ARENA_DECK.get_center()
	trim.position = ext.transform.affine_inverse()*Vector3(mid.x, 0, mid.y)
	for side in [-1., 1.]:
		for axis in [-1., 1.]:
			var c = Vector3(side*13.97, -.33, axis*9.7)
			b.box(armor, c, Vector3(.83, .56, 1.71))
			b.box(sodium, c+Vector3(side*.43, 0., 0.), Vector3(.06, .23, 1.34))
			b.box(white, c+Vector3(0., 0., axis*.869), Vector3(.6, .23, .06))
			b.box(red, Vector3(side*12.4, -.3, axis*10.69), Vector3(1.52, .14, .12))
		b.box(armor, Vector3(side*14.11, -.51, 0.), Vector3(.49, .53, 16.98))
		for j in 4:
			b.box(blue, Vector3(side*14.37, -.47, 6.58-4.39*j), Vector3(.09, .15, 3.72))
	# Low amber service lamps, on the moving sill. The metal catches the
	# light in front of the carriage even as the camera stays at long range.
	var marker = HARDWARE.diffuser(Color("ffac4c"), 4.6)
	for side in [-1., 1.]:
		for z in [-8.05, 8.05]:
			var p = Vector3(13.61*side, 1.32, z)
			b.box(armor, p, Vector3(1.18, .65, 3.66))
			b.box(marker, p+Vector3.UP*.39, Vector3(1.05, .22, 3.20))
		LT._wash(trim, &"SillLamp", Vector3(side*12., 3., -9.4), Vector3(side*8., 5., -24.), Color("ffbb77"), 62.4, 32., 31., .51)
		LT._wash(trim, &"DeckLamp", Vector3(side*12., 4., 6.), Vector3(side*2., -.2, 1.), Color("ffa458"), 20.8, 20., 46., .22)
	trim.mesh = b.bake()

var doors: Array[MeshInstance3D] = []

func make_gate():
	# The jamb blocks are just inside the outer lip. Both leaves have their
	# own inner stops and recessed red edge beacons.
	for x in [-1., 1.]:
		var door = MeshInstance3D.new()
		door.name = "ReceivingShutter"
		var b = S.MeshBuilder.new()
		b.box(armor, Vector3(8.74*x, 4.16, 0), Vector3(17.45, 21.27, .65))
		for j in range(6):
			var y = -4.57+j*3.36
			b.box(enamel, Vector3(8.78*x, y, .42), Vector3(15.1, 3.21, .33))
			b.box(plating, Vector3(8.82*x, y+.14, .62), Vector3(14.72, 2.59, .12))
			for f in [1.81, 15.8]:
				b.box(edge, Vector3(f*x, y-.86, .69), Vector3(.22, .24, .12))
		for f in [.42, 1.11, 8.7, 16.3]:
			b.box(armor, Vector3(f*x, 4.1, .61), Vector3(.49, 20.96, .5))
		b.box(enamel, Vector3(.51*x, 4.12, .92), Vector3(.62, 20.97, .23))
		for h in [-1., 5.6, 11.98]:
			b.box(red, Vector3(.49*x, h, 1.06), Vector3(.21, 2.21, .12))
		for j in range(11):
			var xx = 1.38+j*1.44
			b.bar(safety, Vector3(xx*x, -5.9, .86), Vector3((xx+.78)*x, -4.89, .86), .54)
		door.mesh = b.bake()
		add_child(door, true)
		doors.append(door)
	move_gate(0.)

func move_gate(distance):
	# Do not start until the entire level platform has passed the door plane.
	var amount = smoothstep(ENTER+12.2, ENTER+19.74, distance)
	for i in 2:
		doors[i].position = u((-1. if i == 0 else 1.)*17.47*(1.-amount), ENTER+1.24, 0)
	for w in sheaves:
		w.rotation.x = -distance*grade_len/3.3

func make_machinery():
	nickel = HARDWARE.brushed_steel(Color("b9c5ca"), .72, .36)
	nickel.metallic = .76
	nickel.uv1_scale = Vector3.ONE*.29
	nickel.uv1_world_triplanar = false
	nickel.uv1_triplanar = true
	nickel.roughness_texture = preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Roughness.png")
	nickel.roughness = .83
	nickel.metallic_specular = .58
	for m in [black, pearl, oxide, plating]:
		m.set_shader_parameter("dampness", .72)
		m.set_shader_parameter("rib_strength", .27)
	nickel.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	cantilevers()
	machines()
	approach(false)
	approach(true)

func cantilevers():
	# These buttresses climb back into the rake of the load-bearing wall.
	for j in range(8):
		var s = 26.+j*31.
		var top = u(0, s, -12.)
		var reach = 86.
		shell.box(black, top+Vector3(32., 0, 0), Vector3(106., 4.4, 7.9))
		shell.box(enamel, top+Vector3(32., -2.31, 0), Vector3(107., .46, 8.15))
		shell.box(panel, top+Vector3(62., -19., 0), Vector3(45., 58., 13.6))
		shell.box(concrete, top+Vector3(65., -23., 0), Vector3(43., 75., 10.5))
		for side in [-1., 1.]:
			var a = top+Vector3(-14., -1., side*2.9)
			var b = top+Vector3(reach-27., -51., side*2.9)
			shell.bar(plating, a, b, 4.)
			shell.bar(edge, a+Vector3.UP*2.1, b+Vector3.UP*2.1, .34)
			shell.bar(black, top+Vector3(14., 0., side*3.), b, 2.1)
			shell.bar(enamel, top+Vector3(36., 0., side*3.), a.lerp(b, .34), 1.84)
			shell.box(oxide, a+Vector3(0, .6, 0), Vector3(6., 3.8, 4.3))
			shell.box(nickel, b, Vector3(6., 5.4, 6.3))
		seat(armor, -19.1, s, -11., Vector3(4., 6.2, 8.9))
		seat(black, -20.8, s, -10.42, Vector3(1.51, 4.3, 8.3))
		lamp(sodium, -21.68, s, -9.45, Vector3(.16, .21, 3.78))
		for q in range(3):
			seat(black, -21.6, s-2.4+q*2.4, -11.7-q*1.38, Vector3(.38, 1.24, 1.34))
		beam(u(21, s, -16), u(57, s-3, -39),"ffc181", 19., 73., 45., .83)
		graze(u(-25, s, 5.), u(-18, s, -11.),"ffc788", 5.3, 31., 41.)
	# Exposed trusses occupy the depth below the deck. No rail leaves the upper tier.
	for x in [-16., 16.]:
		span(armor, x, LEAVE, ENTER, -16.3, 1.84, 1.74)
		span(edge, x, LEAVE, ENTER, -15.47, 2.16, .27)
		span(black, x, LEAVE, ENTER, -9.65, 2.53, 1.46)
		span(nickel, x*1.09, LEAVE, ENTER, -9.1, .37, .57)
		for j in range(21):
			var s = LEAVE+(ENTER-LEAVE)*j/21.
			var next = s+(ENTER-LEAVE)/21.
			var a = u(x, s, -15.6)
			var b = u(x, next, -9.78)
			shell.bar(plating, a, b, 1.28)
			shell.bar(enamel, a, u(x, s, -9.), .97)
			shell.bar(armor, u(x, s, -9.), u(x, next, -15.6), .82)
			span(amber if j%4 == 0 else white, x*1.079, s+1.31, next-1.23, -10.12, .19, .31)
		for j in range(67):
			var s = 19.5+3.46*j
			span(armor, x*.59, s, s+2.85, -7.25, 5.65, .19)
			span(edge, x*.47, s, s+2.36, -7.078, .28, .13)
			span(black, x*.17, s, s+2.9, -6.98, .65, .35)

func tube(frame, m, src: Vector3, dst: Vector3, r: float, count=12):
	var axis = (dst-src).normalized()
	var v = axis.cross(Vector3.UP if absf(axis.y)<.98 else Vector3.RIGHT).normalized()
	for j in count:
		var a = v.rotated(axis, TAU*j/count)*r
		var b = v.rotated(axis, TAU*(j+1)/count)*r
		frame.quad(m, src+a, dst+a, dst+b, src+b, (a+b).normalized())

func pulley(s):
	if not wheelmesh:
		var b = S.MeshBuilder.new()
		var axle = Vector3.RIGHT
		for i in 28:
			var a = Vector3.UP.rotated(axle, TAU*i/28.)
			var e = Vector3.UP.rotated(axle, TAU*(i+1)/28.)
			for f in [-.91, .84]:
				var p = axle*f
				b.quad(oxide, p+a*3.3, p+e*3.3, p+e*2.68, p+a*2.68, p.normalized())
			if i%4 == 0:
				b.bar(enamel, a*.31, a*3.03, .52)
				b.bar(armor, a*.5-axle*.57, a*2.88-axle*.57, .42)
				b.bar(nickel, a*3.02-axle, a*3.02-axle*1.23, .24)
		tube(b, black, -axle*.91, axle*.84, 3.32, 28)
		tube(b, nickel, -axle*.79, axle*.76, 2.72, 28)
		tube(b, armor, -axle*1.33, axle, .9)
		b.box(nickel, Vector3(-1.36, 0, 0), Vector3(.32, 1.17, 1.17))
		wheelmesh = b.bake()
	var w = MeshInstance3D.new()
	w.mesh = wheelmesh
	w.name = "TractionDrum"
	w.position = u(-21., s, -5.78)
	add_child(w, true)
	sheaves.append(w)
	seat(black, -19.58, s, -5.68, Vector3(1.01, 8.53, 5.16))
	seat(armor, -22.69, s, -5.78, Vector3(.52, 2.58, 2.48))
	lamp(amber, -23., s, -5.78, Vector3(.21, .79, .78))
	for sign_z in [-1., 1.]:
		shell.bar(black, u(-22.69, s, -5.78), u(-20.49, s+sign_z*3.6, -11.), 1.)
	graze(u(-24.3, s-1.24, -1.), u(-21., s, -5.78),"f19b62", 5., 14., 42.)

func machines():
	for s in [31., 61., 107., 153., 199., 239.]: pulley(s)
	for x in [-21.28, -20.62]:
		tube(shell, armor, u(x, LEAVE, -2.12), u(x, ENTER, -2.12), .19)
		tube(shell, nickel, u(x, LEAVE, -9.49), u(x, ENTER, -9.49), .16)
	for s in [70., 131., 192., 224.]:
		# Fixed conduit bundles and open side frames. Keep the sky over the deck clear.
		for side in [-1., 1.]:
			seat(black, side*18.25, s, .63, Vector3(.74, 12.5, 1.16))
			seat(armor, side*18.25, s, 6.12, Vector3(1.22, 1.64, 1.84))
			shell.bar(armor, u(side*18.25, s, 6.8), u(side*15.14, s, 9.73), .83)
			seat(armor, side*14.28, s, 9.89, Vector3(3.26, 1.11, 2.66))
			lamp(white, side*14.35, s, 9.21, Vector3(2.09, .2, 2.18))
			lamp(red, side*18.92, s, 6.26, Vector3(.18, .35, .33))
			beam(u(side*14.35, s, 8.95), u(side*6., s+1.8, .4),"ffddbc", 10., 26., 29., 1.12)
		shell.bar(armor, u(-18.25, s-3., -3.), u(-18.25, s, 3.5), 1.49)
		for j in 3:
			seat(edge, -18.68, s-.59+j*.52, 1.36-j*.28, Vector3(.18, 6.39, .29))

func approach(upper):
	var s = ENTER if upper else LEAVE
	var k = 1. if upper else -1.
	var h = 53. if upper else 28.
	var deep = 72. if upper else 61.
	var roof = s*G+h
	var inset = -51. if upper else -48.
	var low = FOOT+1.
	# Key the receiving bays into the first inhabited shelf. The face is
	# deliberately deeper than the incline, with an open apron in front.
	shell.box(panel, Vector3(97., (roof+low)*.5, -s-k*deep*.5), Vector3(107., roof-low, deep))
	shell.box(black, Vector3(47., (roof+low)*.5-12., -s-k*(deep+18.)), Vector3(168., roof-low-18., 40.))
	for j in range(6):
		var z = s+k*(4.5+11.*j)
		shell.box(plating, Vector3(84., roof+1., -z), Vector3(89., 2.42, 9.84))
		for x in [54., 77., 98.]:
			shell.box(armor, Vector3(x, roof+3.1, -z), Vector3(8., 2.3, 8.))
			for i in range(6):
				shell.box(enamel, Vector3(x-3.+1.12*i, roof+4.51, -z), Vector3(.45, .74, 7.88))
	# Rear service wall recesses step back into the pyramid.
	for f in range(6):
		var rx = 51.+f*12.25
		var foot = Vector3(rx, low, -s+2.6*k)
		var head = Vector3(rx, roof-4., -s+2.6*k)
		shell.bar(plating, foot, head, 5.8)
		shell.bar(armor, foot+Vector3(0, 0, 3.12*k), head+Vector3(0, 0, 3.12*k), .89)
		for j in range(8):
			var center = Vector3(rx+5.4, roof-13.-j*10.5, -s+1.25*k)
			shell.box(black, center, Vector3(6.13, 7.25, 2.56))
			for q in range(4):
				shell.box(enamel, center+Vector3(0, 2.-q*1.41, k*1.36), Vector3(6.08, .46, .52))
			if j%2 == 0:
				fixtures.box(blue, center+Vector3(0, -2.8, k*1.43), Vector3(4.25, .36, .61))
		graze(head+Vector3(0, -4., k*14.), head+Vector3(1., -31., 0),"beb4a3", 12., 62., 27.)
	if upper:
		LT._fog(self, &"DockSteam", u(35, s-30, 16), Vector3(47, 84, 82), .012, Color("9fbdde"), Color("5b6276"), Vector3(.54, .74, .55), .92)
		beam(u(37, s-7, 22), u(40, s-27, 10),"b1bdd4", 37., 73., 46., 1.36)
	# Angled outer shell with horizontal galleries and tall structural returns.
	var it = 0
	for p in range(int(low+9), int(roof-11.), 22):
		var yy = float(p)
		shell.box(black, Vector3(inset+1., yy, -s-k*deep*.5), Vector3(6., 20., deep+.25))
		for j in range(7):
			var z = -s-k*(4.+j*deep/7.)
			shell.box(plating if j%4 != 1 else armor, Vector3(inset-1.71, yy+3., z), Vector3(2.3, 15., deep/7.-.42))
			for m in range(4):
				var window_x = inset-2.06
				if (it*5+7*j+3*m)%11<6:
					fixtures.box(glass if (it+j)%4 == 1 else blue, Vector3(window_x, yy-6.8, z+float(m)*2.02-3.), Vector3(.23, .81, 1.88))
		shell.box(armor, Vector3(inset-3.22, yy-8.12, -s-k*deep*.49), Vector3(4.6, 1.4, deep*1.06))
		shell.box(nickel, Vector3(inset-5.5, yy-7.47, -s-k*deep*.49), Vector3(.31, .46, deep*1.06))
		it += 1
	for j in [3., deep*.57, deep*.94]:
		var axis = Vector3(0., 0., -s-j*k)
		var a = Vector3(inset-26., low, 0.)+axis
		var b = Vector3(inset-6., roof+1., 0.)+axis
		shell.bar(black, a, b, 8.)
		shell.bar(plating, a-Vector3.RIGHT*3.2, b-Vector3.RIGHT*3.2, 5.8)
		shell.bar(edge, a-Vector3.RIGHT*6.12, b-Vector3.RIGHT*6.12, .83)
		for j2 in 5:
			var r = a.lerp(b, .12+.19*j2)-Vector3.RIGHT*5.3
			shell.box(armor, r, Vector3(4.9, 2.7, 10.1))
			fixtures.box(red, r-Vector3.RIGHT*2.5, Vector3(.37, .78, .87))
		beam(b+Vector3(-13., 7., 0.), b+Vector3(3., -39., 2.),"d4cabf", 11., 74., 32., .41)
	# A lipped storm hood with ductwork, expansion joints and recessed strips.
	seat(black, 0, s-k*2.7, 19.17+G*2.7*k, Vector3(43.2, 2.4, 6.2))
	seat(enamel, 0, s-k*5.88, 19.42+G*5.88*k, Vector3(42.37, .42, .36))
	for j in range(11):
		seat(plating, -19.+3.8*j, s-k*5.88, 18.74+G*5.88*k, Vector3(3.68, .83, .53))
	for side in [-1., 1.]:
		for line in range(4):
			var x = (24.2+line*2.38)*side
			var c = u(x, s-k*3.1, 1.79)
			var a = c+Vector3.UP*(14.2-line*.82)
			var b = c+Vector3(0, -1., k*5.2)
			var pts = [a, c+Vector3.UP*5., c+Vector3(0, 3.8, k*.26), c+Vector3(0, 2.9, k*1.05), b+Vector3(0, 2.2, -k*1.03), b+Vector3(0, 1.3, -k*.26), b, b-Vector3.UP*18.]
			var dirs = []
			for z in range(pts.size()):
				dirs.append((pts[mini(pts.size()-1, z+1)]-pts[maxi(z-1, 0)]).normalized())
			for z in range(pts.size()-1):
				for gg in 16:
					var axis = Vector3.RIGHT*.98
					var j = TAU*gg/16.
					var v1 = axis.rotated(dirs[z], j)
					var v2 = axis.rotated(dirs[z], j+TAU/16.)
					var v3 = axis.rotated(dirs[z+1], j+TAU/16.)
					var v4 = axis.rotated(dirs[z+1], j)
					shell.quad(armor, pts[z]+v1, pts[z]+v2, pts[z+1]+v3, pts[z+1]+v4, v1+v2+v3+v4)
			for z in [1, 3, 5]:
				tube(shell, nickel, pts[z]-dirs[z]*.16, pts[z]+dirs[z]*.16, 1.048, 16)
			for y in [-1., -5., -14.]:
				tube(shell, enamel, b+Vector3.UP*y, b+Vector3.UP*(y-.54), 1.19)
		seat(black, side*28.2, s-3.1*k, 15.1, Vector3(12.3, 3.18, 6.7))
		seat(oxide, side*28.2, s-6.51*k, 17.21, Vector3(11.4, 1.82, .37))
		for q in [-1., 1.]:
			lamp(amber, side*28.+q*3.7, s-6.86*k, 17.21, Vector3(1.4, .36, .35))
		for i in range(3):
			var x = (side*(6.8+4.2*i))
			seat(armor, x, s-5.3*k, 17.69+5.3*G*k, Vector3(3.3, .86, 1.78))
			lamp(white, x, s-5.37*k, 17.18+5.37*G*k, Vector3(2.51, .19, .62))
			var pos = u(x, s-5.37*k, 16.94+5.37*G*k)
			var aim = u(x, s-7.3*k, -3.)
			beam(pos, aim,"e8e8dc", 13., 28., 16., 2.7)
			L._add_pyramid_spear(self, pos, aim-pos, 19., .54, 2.72, Color("d6e3df"), .065)
		for j in range(4):
			var y = 2.3+j*3.6
			seat(black, side*21.4, s-k*3., y, Vector3(3.3, 1.74, 1.9))
			seat(enamel, side*21.4, s-k*4.2, y, Vector3(3., 1.37, .49))
			seat(nickel, side*21.4, s-k*4.5, y, Vector3(1.81, .39, .37))
	# Service platforms on the air side read as extensions of the wall.
	for j in range(2 if upper else 1):
		var y = roof-24.-j*67.
		var x = inset-13.-j*2.
		var c = Vector3(x, y, -s-k*deep*.58)
		shell.box(black, c, Vector3(35., 5., deep*1.04))
		shell.box(armor, c+Vector3.UP*2.9, Vector3(36., .94, deep*1.07))
		shell.box(nickel, c+Vector3(-18., 2.9, 0), Vector3(.4, .4, deep*1.07))
		for n in 8:
			var p = c+Vector3(-17., 0., deep*(n-3.5)/8.)
			shell.box(plating, p, Vector3(2.1, 4.86, deep/8.-.3))
			fixtures.box(sodium, p+Vector3(-1.17, 1.54, 0), Vector3(.23, .26, 3.64))
			if n%3 == 1:
				shell.bar(armor, p, p+Vector3(22., -34., 0.), 3.4)
				shell.bar(armor, p, p+Vector3.UP*8.62, .36)
				fixtures.box(red, p+Vector3.UP*8.91, Vector3(.65, .58, .65))
	for j in range(8):
		var x = -30.+j*8.6
		var p = Vector3(x, roof+.32, -s-k*deep*.69)
		shell.box(armor, p, Vector3(8.24, .81, deep*.47))
		shell.box(plating, p+Vector3.UP*1.34, Vector3(7.71, 1.85, deep*.43))
		for pz in [-1., 1.]:
			fixtures.box(sodium, p+Vector3(0, 2.4, pz*deep*.215), Vector3(1.87, .39, .4))
		if j in [0, 5, 7]:
			var tip = p+Vector3.UP*(17.+j)
			shell.bar(black, p, tip, .7)
			shell.bar(armor, p, p+Vector3.UP*8., 1.93)
			fixtures.box(red, tip, Vector3(.96, 1.2, .96))
			L._pinpoint_star(self, tip, 6.2, Color("ff6657"), float(j))

# Use metre-scale sheets with a continuous normal field on the bent and
# sloped surfaces, including the moving bulkhead. Leave lenses uncoated.

func coat(sh, tone, rough, clad, ox, seam):
	var m = ShaderMaterial.new()
	m.shader = sh
	var values = {
		"finish_map": L.ROOF_METAL_COLOR,"metal_normal": L.ROOF_METAL_NORMAL,
		"rough_map": L.ROOF_METAL_ROUGHNESS,"cloud": F.CONCRETE,
		"pits": F.CONCRETE_NORMAL,"coat": Color(tone),"plate": Vector2(3.8, 2.25),
		"rough": rough,"clad": clad,"ox": ox,"seam": seam
	}
	for key in values: m.set_shader_parameter(key, values[key])
	return m

func _apply_finishes():
	var sh = STEEL
	var mats = {
		armor: coat(sh,"625f5c", .63, .67, .42, .39),
		plating: coat(sh,"635e56", .63, .58, .35, 1.),
		enamel: coat(sh,"858481", .49, .67, .26, .58),
		black: coat(sh,"393838", .68, .53, .19, .55),
		nickel: coat(sh,"b9b3a3", .42, .82, .17, .0),
		rail: coat(sh,"a6a399", .37, .83, .08, .0),
		pearl: coat(sh,"9b9689", .53, .71, .26, .57),
	}
	for obj in get_children():
		if obj is MeshInstance3D and obj.mesh and not obj.material_override:
			for i in obj.mesh.get_surface_count():
				var src = obj.mesh.surface_get_material(i)
				if mats.has(src):
					obj.set_surface_override_material(i, mats[src])
