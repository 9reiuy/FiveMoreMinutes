extends RefCounted
const L = preload("res://scripts/levels/chapter_01/lift_landmark_district.gd")
const A = preload("res://scripts/levels/chapter_01/lift_arcology_scenery.gd")
const S = preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const SHELL_FONT = preload("res://assets/fonts/signage/ChakraPetch-Bold.ttf")
const LT = preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
var rooted: Node3D
var road_decks: Array[PackedVector3Array] = []
var metal = L._solid(46., L.Finish.STEEL)
var light_metal = L._solid(74., L.Finish.ZINC)
var stone = L._solid(65., L.Finish.CONCRETE)
var saffron = L._lamp(Color("ffb27e"), 1.26)
var lens = L._lamp(Color("b5dce4"), 1.4)
var beacon = L._lamp(Color("ff4736"), 3.)
var tiles = [L._finish(true, 13., .33, 1), L._finish(true, 31., .43, 2), L._finish(true, 7., .29, 0)]
var work = S.MeshBuilder.new()
var far_city = S.MeshBuilder.new()
var rng = RandomNumberGenerator.new()

func install(tower):
	rooted = tower
	rng.seed = 209611
	# Offset spires emerge from different depths of the inversion.
	var families = [
		[-1220, -320, 127, 802, 1], [-1135, -409, 85, 676, 2], [-950, -238, 89, 534, 1],
		[-849, -26, 71, 691, 0], [-780, -42, 52, 645, 2], [-695, -484, 80, 833, 2],
		[-1026, 315, 113, 539, 1], [-879, 480, 77, 425, 0], [-634, 347, 58, 408, 2],
		[-532, -641, 55, 736, 2], [-731, -890, 67, 892, 0], [-414, -786, 49, 713, 1],
		[526, -428, 65, 652, 2], [660, -202, 102, 765, 0], [759, -265, 78, 672, 2],
		[848, 66, 112, 569, 1], [944, 322, 71, 718, 2], [1002, 287, 57, 653, 0],
		[1231, 380, 142, 530, 1], [1474, 155, 86, 620, 2], [1253, -324, 142, 810, 1],
		[716, 537, 90, 392, 1], [560, 468, 57, 315, 2], [1110, 728, 46, 443, 1],
		[350, -714, 87, 806, 1], [934, -975, 148, 1004, 1], [1545, -220, 133, 951, 0]]
	for row in families:
		spire(row[0], row[1], row[2], row[3], row[4])
	for i in range(44):
		var x = rng.randf_range(710., 1620.)*(1 if i%2 == 0 else -1)
		var z = rng.randf_range(-800., 210.)
		spire(x, z, rng.randf_range(24., 55.), rng.randf_range(245., 520.), i%3)
	ravine()
	L._mesh(rooted, &"CivicSpires", far_city)
	# Setbacks and shoulder structures built into the sloping skin.
	for tier in [2, 5, 8]:
		var a = A.PROFILE[tier]
		var b = A.PROFILE[tier+1]
		for side in [-1., 1.]:
			var start = Vector3(680.*a.y*side, a.x*850., 365.*a.y)
			var finish = Vector3(680.*b.y*side, b.x*850., 365.*b.y)
			var far = Vector3(0, 0, 1)
			for band in [.34, .69, .91]:
				var lo = start*Vector3(band, 1, 1)+far*4.
				var hi = finish*Vector3(band, 1, 1)+far*4.
				var v = hi-lo
				var width = 23. if band == .91 else (8. if band == .69 else 14.)
				work.bar(metal, lo, hi, width)
				work.bar(light_metal, lo+far*width*.55, hi+far*width*.55, 1.46)
				for j in range(3):
					var p = lo+v*(.1+.35*j)+far*(width*.59)
					work.box(metal, p, Vector3(width+1.8, 6., 2.4))
					work.box(beacon, p+far*1.31, Vector3(1.31, 1.8, 1.16))
			if tier != 2:
				work.bar(metal, start*Vector3(.10, 1, 1)+far*4., start+far*4., 9.)
			for j in range(10):
				var p = start*Vector3(.083+j*.092, 1, 1)+far*9.3
				work.box(light_metal, p, Vector3(5., 2., 4.))
				work.box(lens, p+Vector3(0, 1.1, 1.3), Vector3(3.3, .84, 2.))
				if j%3 == 1: L._pinpoint_star(rooted, p+Vector3(0, 1., 3.), 13., Color("a9deff"), j+side)
	# The twin vertical returns and the recessed crown carry the owner's silhouette.
	for side in [-1., 1.]:
		for f in [0., 1.]:
			var x = side*(34.+15.*f)
			var bottom = Vector3(x*1.48, 703., 56.)
			var top = Vector3(x, 889.-f*16., 23.)
			work.bar(metal, bottom, top, 19.)
			work.bar(light_metal, bottom+Vector3(0, 0, 10.), top+Vector3(0, 0, 10.), 2.7)
			work.box(beacon, top+Vector3.UP*10., Vector3(2.2, 2.6, 2.2))
		work.bar(metal, Vector3(19.*side, 836., 12.), Vector3(19.*side, 919., 12.), 2.6)
		work.box(beacon, Vector3(19.*side, 919., 12.), Vector3(1.6, 1.6, 1.6))
	# Broken lanes of light, deliberately below the sill and the landing.
	var route = preload("res://scripts/levels/chapter_01/lift_overlook/night_traffic.gd").VIADUCT
	var roads = [
		[Vector3(-883, 72, 354), Vector3(-1240, 72, 740)],
		[Vector3(512, 85, 752), Vector3(1347, 85, 484)]]
	for j in range(route.size()-2, -1, -1):
		roads.push_front([route[j], route[j+1]])
	for path in roads:
		var a = path[0]
		var b = path[1]
		work.bar(metal, a, b, 6.88)
		work.bar(light_metal, a+Vector3.UP*3.4, b+Vector3.UP*3.4, .57)
		var count = int(a.distance_to(b)/11.)
		for i in count:
			var p = a.lerp(b, float(i)/count)
			work.box(lens if i%6 else saffron, p+Vector3(0, 3.64, 3.46), Vector3(3.7, .98, .91))
			if i%11 == 0:
				work.bar(stone, p, p-Vector3.UP*142., 4.3)
				L._pinpoint_star(rooted, p+Vector3(0, 4., 4.7), 12., Color("e9d8a1"), p.x)
	# Nighttime depth cues in the low roofs and between the distant spires.
	for i in range(128):
		var p = Vector3(rng.randf_range(-863, 910), rng.randf_range(34, 95), rng.randf_range(484, 997))
		work.box(saffron if i%2 == 0 else lens, p, Vector3(2.7, 1.54, 2.9))
		work.bar(metal, p, p-Vector3.UP*151., 1.7)
		if i%3 == 1: L._pinpoint_star(rooted, p+Vector3.UP*1., rng.randf_range(4., 15.), Color("ffb674"), p.y)
	# Cold low-level light catches drifting haze in front of the foundation.
	for region in [
		[Vector3(-41, 106, 646), Vector3(1590, 75, 314), .011,"98bdeb","738aba"],
		[Vector3(-360, 149, 515), Vector3(470, 53, 240), .006,"a0bce0","5b749f"],
		[Vector3(314, 134, 531), Vector3(350, 65, 234), .009,"b7b9d2","745b70"],
		[Vector3(474, 93, 815), Vector3(760, 44, 313), .012,"d4c2b7","ab7251"],
		[Vector3(-520, 165, 855), Vector3(611, 65, 309), .006,"a7bddf","5e76aa"]]:
		LT._fog(rooted, &"QuayFog", region[0], region[1], region[2]*.84, Color(region[3]), Color(region[4]).darkened(.17), Vector3(.39, .65, .37), .94)
	for i in [-680., -287., 54., 366., 711.]:
		var at = Vector3(i, 128., 758.)
		LT._wash(rooted, &"FreightPool", at, at+Vector3(45., -47., -95.), Color("f1a467" if i == 366. or i == -287. else "82c4ff"), 18., 199., 52., .84)
	L._mesh(rooted, &"TowerButtresses", work)
	for region in [
		[Vector3(0, 63, 652), Vector3(2250, 107, 530), .0044,"8a96bc","475477"],
		[Vector3(-610, 161, 233), Vector3(1060, 159, 430), .0033,"a9b8cc","4a5673"],
		[Vector3(683, 194, 355), Vector3(713, 117, 417), .0026,"b6becb","525677"],
		[Vector3(45, 121, 383), Vector3(1160, 71, 134), .0028,"9dacc4","565769"],
		[Vector3(-693, 23, 573), Vector3(900, 102, 260), .0041,"ddb1a6","944e32"],
		[Vector3(114, 677, -70), Vector3(2480, 161, 606), .0018,"b9b8bf","707890"],
		[Vector3(-106, 866, -2), Vector3(1182, 178, 450), .0028,"bbbdcd","777282"]]:
		LT._fog(rooted, &"Inversion", region[0], region[1], region[2]*.92, Color(region[3]), Color(region[4]).darkened(.15), Vector3(.45, .72, .46))

func spire(x, z, w, h, kind):
	var d = w*rng.randf_range(.62, 1.08)
	var base = Vector2(x, z)
	var c = base+Vector2(w*(.1 if kind == 1 else -.086), 0)
	var span = Vector2(w, d)
	var r = w*.083
	var t = L.Tower.new()
	t.frame = far_city
	var glass = tiles[kind]
	var belt = h*rng.randf_range(.48, .74)
	t.section(base, span*1.28, r, -24., metal)
	t.section(base, span*1.28, r, h*.25, glass)
	t.section(base, span, r, h*.35, metal)
	t.section(base, span, r, belt, glass)
	t.section(base, span*1.035, r, belt+2., metal)
	t.section(base, span*1.035, r, belt+8., metal)
	t.section(base, span, r, belt+11., metal)
	t.section(base, span, r, h*.81, glass)
	t.section(c, span*Vector2(.72, .84), r, h*.93, metal if kind == 1 else glass)
	t.section(c, span*Vector2(.72, .84), r, h, glass)
	t.close(c, metal)
	# Shafts remain windowless along the broad mechanical cores.
	for dir in [-1., 1.]:
		var toe = Vector3(x+w*dir*.392, h*.29, z+d*.48)
		var shoulder = Vector3(toe.x, h*.815, toe.z)
		var top = Vector3(c.x+w*.254*dir, h, c.y+d*.41)
		t.frame.bar(metal, toe, shoulder, w*.126)
		t.frame.bar(metal, shoulder, top, w*.126)
		t.frame.bar(light_metal, toe+Vector3.BACK*w*.068, shoulder+Vector3.BACK*w*.068, 1.45)
		var tip = Vector3(c.x+w*dir*.22, h, z)
		t.frame.bar(metal, tip, tip+Vector3.UP*w*.56, 1.61)
		t.frame.box(beacon, tip+Vector3.UP*w*.56, Vector3.ONE*1.33)
		if h>560. and dir>0:
			L._pinpoint_star(rooted, tip+Vector3.UP*w*.56, 9., Color("ee664d"), z)
		if kind == 2:
			for j in range(5):
				t.frame.box(lens, Vector3(c.x, h-6.-j*6.2, z+.432*d), Vector3(w*.24, 1.05, 1.31))
		if kind == 1:
			t.frame.box(stone, Vector3(x-w*.23, h*.54, z+d*.5), Vector3(w*.27, h*.49, d*.16))
	t.frame.box(metal, Vector3(c.x, h+6., z), Vector3(w*.58, 12., d*.64))
	t.frame.box(lens if kind != 0 else saffron, Vector3(x, belt+4., z+.521*d), Vector3(w*.42, 1.07, 1.35))


func ravine():
	# The dark skyline breaks up into separate roofs in the high camera.
	var parcels = [
		[-321, 673, 71, 259], [-243, 527, 42, 153], [-182, 745, 46, 303],
		[-63, 678, 32, 178], [342, 582, 51, 146], [408, 740, 66, 238],
		[568, 775, 49, 284], [49, 808, 37, 117], [177, 697, 42, 138],
		[-17, 954, 52, 188], [388, 930, 46, 202], [255, 912, 34, 215],
		[-164, 919, 69, 279], [498, 967, 97, 206], [92, 1140, 51, 228]]
	for i in parcels.size():
		var row = parcels[i]
		var x = row[0]
		var z = row[1]
		var w = row[2]
		var h = row[3]
		var base = Vector2(x, z)
		var r = w*.06
		var size = Vector2(w, w*1.2)
		var t = L.Tower.new()
		t.frame = far_city
		t.section(base, size*1.24, r, -9., stone)
		t.section(base, size*1.24, r, h*.63, tiles[(i+1)%3])
		t.section(base, size, r, h*.7, metal)
		t.section(base, size, r, h, tiles[i%3])
		t.close(base, metal)
		var p = Vector3(x, h, z)
		var crown = Vector3(w*.68, 4, w*.74)
		work.box(metal, p+Vector3.UP*1.8, crown)
		for j in range(4):
			var kit = p+Vector3(-w*.14, 5., w*(j-1.5)*.16)
			work.box(light_metal, kit, Vector3(w*.32, 2., w*.117))
			work.box(metal, kit+Vector3.UP*1.1, Vector3(w*.27, .46, w*.094))
			for k in range(5):
				work.bar(metal, kit+Vector3(-w*.11, 1.71, k*.61-1.2), kit+Vector3(w*.11, 1.71, k*.61-1.2), .26)
		work.box(stone, p+Vector3(w*.19, 7., 0), Vector3(.22*w, 13., .61*w))
		for j in [-1., 1.]:
			var tip = p+Vector3(w*.19, 0., j*w*.24)
			work.bar(metal, tip, tip+Vector3.UP*(27.+i), .78)
			work.box(beacon, tip+Vector3.UP*(27.+i), Vector3(.72, .88, .78))
			for m in range(2):
				var p0 = p+Vector3(j*w*.475, -1., (2*m-1)*w*.535)
				work.box(metal, p0+Vector3.DOWN*h*.34, Vector3(w*.082, .71*h, w*.077))
				work.box(saffron, p0+Vector3.UP*.84, Vector3(.83, 1., .92))
			var rail = p+Vector3(0, .54, j*w*.56)
			work.bar(metal, rail-Vector3.RIGHT*w*.46, rail+Vector3.RIGHT*w*.46, .82)
			for k in range(4):
				var loc = p+Vector3(0, -k*4.7-7., j*w*.614)
				work.bar(lens, loc-Vector3.RIGHT*w*.235, loc+Vector3.RIGHT*w*.235, .66)
	for chain in [[0, 1, 103.], [0, 2, 149.], [2, 12, 186.], [2, 3, 121.], [3, 7, 82.], [7, 8, 75.], [4, 8, 122.], [5, 6, 173.], [5, 10, 147.], [10, 13, 153.], [11, 10, 96.], [11, 8, 73.], [11, 14, 151.], [7, 9, 57.]]:
		var one = parcels[chain[0]]
		var two = parcels[chain[1]]
		var p = Vector3(one[0], chain[2], one[1])
		var q = Vector3(two[0], chain[2], two[1])
		var l = (q-p).normalized().cross(Vector3.UP)
		work.bar(metal, p, q, 6.)
		# Only the lower cross-town links carry road traffic. Record the top
		# surface of the six-metre beams so lamp tracks follow the actual spans.
		if chain[0] in [2, 3, 4, 7] and chain[1] != 12:
			road_decks.append(PackedVector3Array([p+Vector3.UP*3.72, q+Vector3.UP*3.72]))
		for side in [-1., 1.]:
			var shift = l*2.94*side+Vector3.UP*3.
			work.bar(light_metal, p+shift, q+shift, .91)
			for k in range(14):
				var m = p.lerp(q, k/14.)+shift
				work.box(lens if k%3 else saffron, m+Vector3.UP*.55, Vector3(.65, .65, .65))
	# Wells of reflected city light. Vary thickness, temperature and height
	# instead of placing a single blue veil on the camera.
	for j in range(26):
		var z = 488.+j%4*123.
		var p = Vector3(rng.randf_range(-391., 614.), rng.randf_range(4., 32.), z+rng.randf_range(-47., 55.))
		var tint = Color(["cfddff","ffd8b8","cfdeeb","b0c2ff","dce3fa","b2cad9"][j%6])
		var size = rng.randf_range(87., 150.)
		LT._fog(rooted, &"StreetPlume", p+Vector3.UP*19., Vector3(size, 117., size*1.33), .0133, Color("b7c2cd"), tint.darkened(.17), Vector3(.45, .46, .4), 1.)
		var lamp = OmniLight3D.new()
		lamp.position = p
		lamp.omni_range = size*.69
		lamp.omni_attenuation = .69
		lamp.light_color = tint
		lamp.light_energy = 4.05
		lamp.light_volumetric_fog_energy = .62
		rooted.add_child(lamp)

	# Below the deck and in front of the lower plinth: small maintenance
	# galleries interrupt the empty slab without modifying the skyline.
	for j in 12:
		var x = -65.+j*21.
		var z = 386.+j*3.
		var y = 61.+11.*sin(3.6*j)
		var p = Vector3(x, y, z)
		work.box(metal, p-Vector3.UP*29., Vector3(19., 58., 38.))
		work.box(light_metal, p, Vector3(19., .76, 39.))
		for k in 4:
			var vent = p+Vector3(1., 2.3, k*9.3-14.)
			work.box(metal, vent, Vector3(12.4, 4., 7.4))
			work.box(stone, vent+Vector3.UP*2., Vector3(10.2, .41, 4.5))
		var ledge = p+Vector3(.1, -6., 19.)
		work.box(light_metal, ledge, Vector3(19., 1., 2.5))
		for light in 3:
			work.box(lens if (light+j)%5 else saffron, ledge+Vector3(5.*light-5., .98, 1.), Vector3(3., .78, 1.42))
		if j%4 == 2:
			LT._wash(rooted, &"Foundation", p+Vector3(0, 12, 31), p+Vector3(-8., -7., 0.), Color("97aec8"), 8., 58., 39., .66)

func add_west_bank(city: Node3D) -> void:
	var district = Node3D.new()
	district.name = "WestHarbour"
	city.add_child(district)
	var shapes: Array[Array] = [[], [], [], [], [], []]
	var scatter = RandomNumberGenerator.new()
	scatter.seed = 1455
	var tower = city.get_node("Arcologies/CivicPlateau")
	var hull = tower.get_node("Envelope")
	var bases: Array[Transform3D] = [hull.global_transform.affine_inverse()*city.global_transform]
	# Additional blocks along the west bank. The original lift, waterline and the inbound air corridor stay clear.
	for row in range(17):
		var z = -601.0+row*45.0
		for n in range(24):
			var x = -120.-n*50.+minf(0.0, z)*.404
			if z>26.0: x += 65
			var idx = scatter.randi_range(0, 5)
			var height = scatter.randf_range(42, 113) if idx<3 else scatter.randf_range(24, 85)
			if scatter.randf()<.13 and row<10:
				height += scatter.randf_range(36, 80)
				idx = scatter.randi_range(0, 2)
			if row >= 12: height *= .62
			if z< -481. and x> -562.: height *= .53
			var sc = Vector3(scatter.randf_range(26, 39), height, scatter.randf_range(24, 36))
			var pose = Transform3D(Basis(Vector3.UP, .015*float(n%4)).scaled_local(sc), Vector3(x, -91., z))
			if not A._crosses_foundation(pose*A.WARD_MESHES[idx].get_aabb(), bases):
				shapes[idx].append(pose)
	A._add_ward(district, shapes, false)
	var blocks = [
		["EastGridDispatch", -641, -22, -467, .87, 14],
		["VacuumExchange", -710, -25, -409, .68, -12],
		["CanalCanyonMidTower", -493, -33, -322, .64, -12],
		["RidgeSwitchingWorks", -687, -28, -566, .9, 10],
		["HarbourCentralTower", -875, -18, -563, .76, 45],
		["ExchangeServiceSpine", -986, -22, -547, .7, 2],
		["EastBondedArchives", -265, -32, -168, .733, 15],
		["CanalTelegraph", -305, -36, -111, .75, 17],
		["CanalPrintworks", -174, -20, 5, .75, 12],
		["LockTurbineHall", -148, -6, 57, .83, 13],
		["NarrowsHostel", -85, 0, 113, .88, 2],
	]
	for b in blocks:
		var model = city.get_node(str(b[0])).duplicate(0)
		district.add_child(model)
		model.position = Vector3(b[1], b[2], b[3])
		model.rotation_degrees.y = b[5]
		model.scale *= b[4]
	var roof = district.get_node("EastBondedArchives")
	var tip = S.MeshBuilder.new()
	var mast_metal = L._solid(31., L.Finish.STEEL)
	var warning = L._lamp(Color("ee4a31"), 2.2)
	var trim = L._lamp(Color("64a2a9"), .59)
	for x in [-22., 14.]:
		var cap = Vector3(x, 259. if x>0 else 250., 10.)
		tip.bar(mast_metal, Vector3(x, 237., 10.), cap, .74)
		tip.box(warning, cap, Vector3(1.25, 1.3, 1.25))
		L._pinpoint_star(roof, cap+Vector3.UP*.44, 6., Color("ff6941"), x)
	for h in [189., 230.]:
		tip.box(trim, Vector3(-3.3, h, 16.21), Vector3(36., .55, .44))
	L._mesh(roof, &"RadioMasts", tip)
	var logo = Label3D.new()
	logo.name = "Identification"
	logo.font = SHELL_FONT
	logo.text = "OHI"
	logo.font_size = 160
	logo.pixel_size = 0.26
	logo.outline_size = 0
	logo.modulate = Color(1.06, 1.24, 1.28)
	logo.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	logo.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.position = Vector3(0, 790, 64.4)
	logo.rotation.x = 0.
	tower.add_child(logo)

	# Add edge lights to the west terrace using the existing metallic building hardware.
	var steel = L._solid(18., L.Finish.STEEL)
	var pearl = L._lamp(Color("9aabae"), .86)
	var ruby = L._lamp(Color("ed4429"), 2.40)
	var bracket = S.MeshBuilder.new()
	bracket.box(steel, Vector3(0, 790, 50), Vector3(99., 46., 27.))
	bracket.box(pearl, Vector3(0, 765, 61), Vector3(73., 1.16, 3.))
	for i in range(A.PROFILE.size()-1):
		var lo = A.PROFILE[i]
		var hi = A.PROFILE[i+1]
		var p = Vector3(-680.*lo.y, 850.*lo.x, 365.*lo.y)
		var q = Vector3(-680.*hi.y, 850.*hi.x, 365.*hi.y)
		if p.distance_to(q)<5.: continue
		bracket.bar(steel, p, q, 4.2)
		if hi.x-lo.x>.1:
			for step in [0.05, 0.46, 0.89]:
				var a = p.lerp(q, step)+Vector3(-1., 0., 2.5)
				var b = p.lerp(q, step+.032)+Vector3(-1., 0., 2.5)
				bracket.bar(pearl, a, b, 1.66)
				bracket.box(ruby, a+Vector3(-1., 1., 2.), Vector3(2.4, 2.4, 2.4))
				L._pinpoint_star(tower, a+Vector3(-1., 1., 2.), 12.5, Color("f8432a"), i*.7+step)
	# Only the tips of two radio antennae extend past the roof.
	for x in [-42., 42.]:
		var top = Vector3(x, 873. if x<0. else 869., 14.)
		bracket.bar(steel, Vector3(x, 848., 14.), top, 1.28)
		bracket.box(ruby, top, Vector3(2.6, 2.6, 2.6))
		L._pinpoint_star(tower, top+Vector3.BACK*1.5, 14.6, Color("ff4425"), 4.1)
	L._mesh(tower, &"TerraceEdge", bracket)
	# Real amber banks sit below the skyline.
	L.LIGHT._fog(district, &"Basin", Vector3(-240, -22, -293), Vector3(512, 82, 350), .00162, Color("a3abbe"), Color("9c6944"), Vector3(.69, .51, .73))
	L.LIGHT._fog(district, &"Service", Vector3(-449, 27, -572), Vector3(700, 171, 343), .0018, Color("afbbc9"), Color("274260"), Vector3(.63, .52, .60))
