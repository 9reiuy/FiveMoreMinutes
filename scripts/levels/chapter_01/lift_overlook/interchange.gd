extends Node3D
## Local dressing for the lower interchange. Positions are in CivicPlateau metres.
const ATMO = preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const BLOCK = preload("res://scripts/levels/chapter_01/lift_landmark_district.gd")
const KIT = preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const TIER = preload("res://scripts/levels/chapter_01/lift_arcology_scenery.gd")

var iron: Material
var bronze: Material
var alloy: Material
var copper: Material
var enamel: Material
var recess: Material
var jade = BLOCK._lamp(Color("acffda"), 2.22)
var pearl = BLOCK._lamp(Color("fff3cc"), 2.66)
var gas = BLOCK._lamp(Color("ffb557"), 2.0)
var shade = BLOCK._lamp(Color("cc883a"), .47)
var glass = BLOCK._finish(true, 16., .32, 1)
var build = KIT.MeshBuilder.new()
const STEEL = preload("res://art/h06_lift_exterior/overlook_steel.gdshader")
var finishes = {}

func install(ext, link, streets, movement):
	name = &"MercuryInterchange"
	var plateau = link.tower
	plateau.add_child(self)
	iron = _coat(link,"42474a", .59, .74, .41, Vector2(4.4, 7.3))
	bronze = _coat(link,"bd925b", .415, .85, .32, Vector2(3.6, 8.3))
	alloy = _coat(link,"97a5a5", .44, .84, .22, Vector2(3.7, 8.5))
	copper = _coat(link,"756047", .47, .8, .54, Vector2(6.2, 3.4))
	enamel = _coat(link,"374442", .56, .54, .56, Vector2(6., 9.))
	recess = _coat(link,"242326", .68, .47, .65, Vector2(4., 4.))
	glass.set_shader_parameter(&"window_power", .38)
	_light_rig(ext, plateau, link.night)
	_terrace_air(plateau)
	_finish_old_blocks(ext, link, streets)
	_exchange()
	_flush(&"TurbineHall")
	_corners()
	_flush(&"CableHouses")
	_plinth()
	_flush(&"FinnedApron")
	_incline(link)
	for spot in movement.watch:
		spot.light_color = Color("b8e3d6") if spot.position.x>0. else Color("ffdcaa")
		spot.light_energy = 285.

func _coat(link, tint, r, m, rust, pitch):
	var paint = link.coat(STEEL, tint, r, m, rust, .91)
	paint.set_shader_parameter(&"plate", pitch)
	return paint

func _flush(label):
	var piece = BLOCK._mesh(self, label, build)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	build = KIT.MeshBuilder.new()

func _light_rig(ext, plateau, env):
	env.ambient_light_color = Color("a3b4b9")
	env.ambient_light_energy = .135
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.065
	env.tonemap_white = 6.35
	env.adjustment_saturation = .98
	env.adjustment_contrast = 1.006
	env.fog_depth_begin = 295.
	env.fog_depth_end = 1490.
	env.fog_depth_curve = 1.28
	env.fog_light_color = Color("526e60")
	env.fog_light_energy = .52
	env.volumetric_fog_albedo = Color("bbdbcd")
	env.volumetric_fog_density = .000247
	env.volumetric_fog_ambient_inject = .028
	env.volumetric_fog_emission_energy = .0
	env.volumetric_fog_anisotropy = .52
	env.glow_hdr_threshold = .88
	env.glow_strength = 1.18
	env.glow_intensity = 1.07
	var sky_ink = ShaderMaterial.new()
	sky_ink.shader = preload("res://art/h06_lift_exterior/overlook_sky.gdshader")
	env.sky.sky_material = sky_ink
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var rim = ext.get_node("CityRim")
	rim.global_basis = plateau.global_basis*Basis.looking_at(Vector3(.57, -.85, .74))
	rim.light_color = Color("d3ede4")
	rim.light_energy = .62
	rim.light_specular = .85
	rim.directional_shadow_max_distance = 890.
	rim.light_volumetric_fog_energy = .06
	var fill = ext.get_node("CitySkyFill")
	fill.global_basis = plateau.global_basis*Basis.looking_at(Vector3(-.94, -.35, -.24))
	fill.light_color = Color("8dacc2")
	fill.light_energy = .097
	var wall = plateau.get_node("Envelope")
	var face = wall.material_override.duplicate()
	face.set_shader_parameter(&"window_power", .27)
	wall.material_override = face
	wall.set_instance_shader_parameter(&"shadow", .29)
	wall.set_instance_shader_parameter(&"arcology_lighting", .46)
	for node in plateau.get_children():
		if node is SpotLight3D and node.position.y>181.:
			node.light_color = Color("c7ead4")
			node.light_volumetric_fog_energy *= .48

func _wash(a, b, tint, energy, reach, half_angle, haze = .13, shadow = false):
	var l = ATMO._wash(self, &"RakingLight", a, b, Color(tint), energy, reach, half_angle, haze, shadow)
	l.spot_attenuation = .83
	l.light_specular = 1.38
	return l

func _glow(p, tint, energy, reach, fog):
	var l = OmniLight3D.new()
	l.position = p
	l.omni_range = reach
	l.light_color = Color(tint)
	l.light_energy = energy
	l.omni_attenuation = .77
	l.light_volumetric_fog_energy = fog
	add_child(l)

func _terrace_air(plateau):
	# Low banks belong to the street grid. Keep the projecting ledges clear.
	for n in plateau.get_children():
		if n is FogVolume and n.material is ShaderMaterial and n.material.shader == ATMO.MIST:
			var mat = n.material
			var density = mat.get_shader_parameter(&"concentration")
			var basin = n.size.y == 117. and n.position.y<63.
			var warm = basin and (n.position.x< -132. or (n.position.x>105. and n.position.x<247.))
			mat.set_shader_parameter(&"concentration", density*(.54 if basin else .83))
			mat.set_shader_parameter(&"scattering", Color("b7a07e" if warm else "78a297"))
			mat.set_shader_parameter(&"glow", Color("957441" if warm else ("4e826b" if basin else "32594c")))
		elif n is OmniLight3D and n.position.y<35.:
			n.light_color = Color("ffc188" if n.position.x< -135. else "a7ffdd")
			n.light_volumetric_fog_energy *= .44
	# One broad layer crosses behind the old district. Green-tinted light
	# rises from the mains; a second, thinner stratum cuts the tower foot.
	for bank in [
		[Vector3(58, 148, 680), Vector3(320, 121, 139), .0058,"697773"],
		[Vector3(196, 138, 571), Vector3(280, 118, 119), .0065,"647270"],
		[Vector3(-42, 133, 673), Vector3(970, 208, 323), .0064,"4a725a"],
		[Vector3(337, 93, 421), Vector3(540, 186, 174), .0083,"547963"],
		[Vector3(-191, 184, 483), Vector3(670, 186, 355), .0052,"55755e"],
		[Vector3(139, 96, 628), Vector3(258, 143, 165), .007,"98612a"]]:
		ATMO._fog(self, &"Valley", bank[0], bank[1], bank[2], Color("86a99c"), Color(bank[3]), Vector3(.36, .46, .42), .95)
	_glow(Vector3(76, 175, 687),"d8e6dc", 6., 121., .31)
	_glow(Vector3(127, 149, 751),"ffd2a1", 7., 123., .35)
	for key in [[-92, 108, 743], [209, 78, 531], [413, 95, 422], [-190, 136, 562]]:
		var p = Vector3(key[0], key[1], key[2])
		_glow(p,"c6ffba" if key[0] != 209 else "ffbf74", 12., 172., .61)

func _finish_old_blocks(ext, link, streets):
	# Surface overrides belong to these instances only. Do not recolour
	# emitter lenses, vehicle bodies or the main project's shared resources.
	for piece in ext.city.find_children("*","MeshInstance3D", true, false):
		if not piece.mesh: continue
		if piece.material_override:
			var mat = _finish(piece.material_override, streets)
			if mat != piece.material_override: piece.material_override = mat
			continue
		for i in piece.mesh.get_surface_count():
			var old = piece.get_active_material(i)
			if not old is ShaderMaterial: continue
			if old.get_shader_parameter(&"metal_normal") != null and link.is_ancestor_of(piece):
				var local = old.duplicate()
				local.shader = STEEL
				local.set_shader_parameter(&"rough", maxf(.33, old.get_shader_parameter(&"rough")-.102))
				local.set_shader_parameter(&"plate", Vector2(3.8, 3.25))
				piece.set_surface_override_material(i, local)
			else:
				var mat = _finish(old, streets)
				if mat != old: piece.set_surface_override_material(i, mat)

func _finish(m, streets):
	if not m is ShaderMaterial or m.shader != BLOCK.CLADDING: return m
	if finishes.has(m): return finishes[m]
	var toned = m
	if m == streets.metal: toned = iron
	elif m == streets.light_metal: toned = alloy
	elif m.get_shader_parameter(&"glazing") == true:
		toned = m.duplicate()
		toned.set_shader_parameter(&"window_power", .38 if m in streets.tiles else .61)
		toned.set_shader_parameter(&"finish_tint", Color("9daaa7"))
		toned.set_shader_parameter(&"maintenance_wear", .27)
	elif not m.get_shader_parameter(&"lamp_power"):
		toned = m.duplicate()
		toned.set_shader_parameter(&"finish_tint", Color("9c9d97"))
		toned.set_shader_parameter(&"maintenance_wear", .46)
	finishes[m] = toned
	return toned

const HUB = Vector3(49, 0, 808)
const N = 40

func _radial(a, r, y):
	return HUB+Vector3(cos(a)*r, y, sin(a)*r)

func _ring(m, r, y, r1, y1):
	for j in N:
		var a = TAU*j/N
		var b = TAU*(j+1)/N
		var out = Vector3(cos(.5*(a+b))*(y1-y), r-r1, sin(.5*(a+b))*(y1-y))
		build.quad(m, _radial(a, r, y), _radial(b, r, y), _radial(b, r1, y1), _radial(a, r1, y1), out)

func _exchange():
	# Service rotunda built around the existing parcel's masonry shaft.
	# Brake-metal flashings run around the dome in overlapping courses.
	for q in [[recess, 28, 111, 29, 178], [bronze, 29.3, 177, 29.3, 180],
			[iron, 29, 180, 48, 194], [alloy, 48, 194, 48, 196], [recess, 47, 196, 47, 202],
			[copper, 47, 202, 50, 203], [bronze, 50, 203, 50, 204], [enamel, 50, 204, 38, 204],
			[bronze, 38, 204, 38, 206], [recess, 38, 206, 38, 209], [bronze, 38, 209, 36, 210],
			[enamel, 36, 210, 34, 217], [copper, 34, 217, 29, 223], [enamel, 29, 223, 21, 228],
			[copper, 21, 228, 10, 231], [bronze, 10, 231, 10, 232], [iron, 10, 232, 0, 232],
			[recess, 6, 232, 6, 236], [alloy, 6, 236, 0, 236]]:
		_ring(q[0], q[1], q[2], q[3], q[4])
	for i in N:
		var a = i*TAU/N
		var b = (i+1)*TAU/N
		var upper = pearl if i%7 in [1, 2, 3] else (shade if i%4 == 1 else recess)
		build.quad(upper, _radial(a, 47.16, 197), _radial(b, 47.16, 197), _radial(b, 47.16, 200.4), _radial(a, 47.16, 200.4), Vector3(cos(a), 0, sin(a)))
		build.bar(iron, _radial(a, 47.63, 196), _radial(a, 47.63, 202.5), 1.32)
		build.bar(iron, _radial(a, 39, 204.43), _radial(a, 49, 204.44), .48)
		build.bar(copper, _radial(a, 49.8, 205.2), _radial(b, 49.8, 205.2), .35)
		build.bar(copper, _radial(a, 49.8, 204), _radial(a, 49.8, 205.3), .27)
		if i%2: continue
		build.bar(bronze, _radial(a, 29., 124), _radial(a, 29., 179), 1.46)
		build.bar(iron, _radial(a, 29., 179), _radial(a, 47.5, 194.4), 2.34)
		var prev = _radial(a, 38., 208.)
		for step in [[36.2, 210.], [34.2, 217.], [29.3, 223.], [21.3, 228.], [10., 231.4]]:
			var p = _radial(a, step[0], step[1])
			build.bar(bronze if i%4 == 0 else iron, prev, p, .95 if i%4 == 0 else .53)
			prev = p
		if i%8 == 2:
			build.bar(jade, _radial(a, 29.96, 142), _radial(a, 29.96, 171), .73)
			build.bar(iron, _radial(a, 44., 204.), _radial(a, 44., 207.), 1.98)
			build.bar(jade, _radial(a, 43., 206.4), _radial(a, 42., 206.4), 1.46)
			_wash(_radial(a, 42.35, 206.8), _radial(a, 26.4, 225.),"acffda", 26., 43., 26., .18)
	build.bar(bronze, HUB+Vector3.UP*236, HUB+Vector3.UP*250, .76)
	build.box(gas, HUB+Vector3.UP*250, Vector3(1., 1., 1.))
	_wash(HUB+Vector3(-33, 257, -33), HUB+Vector3(0, 209, 0),"c5ead6", 47., 98., 35., .052)
	_wash(HUB+Vector3(73, 165, 9), HUB+Vector3(30, 184, 8),"ffc076", 28., 74., 34., .28)
	_glow(HUB+Vector3(36, 205, 23),"ffad58", 3.4, 22., .25)

func _corners():
	# Deep piers on both edges. Keep the upper air lanes and the title clear.
	for s in [-1., 1.]:
		var roof = Vector3(78, 286, 916) if s<0 else Vector3(506, 307, 571)
		var width = 59. if s<0 else 67.
		var t = BLOCK.Tower.new()
		t.frame = build
		var c = Vector2(roof.x, roof.z)
		for q in [[-roof.y, 1.08, iron], [-77, 1.08, glass], [-71, 1.03, copper],
			[-67, 1.03, iron], [-64, 1., bronze], [-15, 1., glass], [-11, 1.03, iron],
			[-9, 1.03, bronze], [-8, 1., recess], [-3, 1., iron], [0, 1.05, copper], [1, 1.05, bronze]]:
			t.section(c, Vector2(width, 65.)*q[1], 6., roof.y+q[0], q[2])
		t.close(c, enamel)
		for j in range(-3, 4):
			var x = j*width*.111
			var p = roof+Vector3(x, 0, 32.8)
			build.box(recess, p+Vector3(0, -70, .2), Vector3(2.83, 141., 3.6))
			build.box(copper, p+Vector3(0, -36, 2.14), Vector3(.82, 72., .34))
			if j%2 == 0:
				build.box(iron, p+Vector3(0, -3, 2.16), Vector3(4.3, 3., 4.28))
				build.box(pearl, p+Vector3(0, -4.68, 3.18), Vector3(3.57, .45, 1.86))
				_wash(p+Vector3(0, -5.45, 4.7), p+Vector3(0, -33, .7),"ffdb91", 11., 39., 21., .09)
			var g = roof+Vector3(-s*(width*.5+.35), 0, j*7.15)
			build.box(iron, g+Vector3(-s, -71, 0), Vector3(4.6, 144., 3.95))
			build.box(bronze, g+Vector3(-3.38*s, -50, 0), Vector3(.73, 103., .91))
			build.box(copper, roof+Vector3(-s*width*.34, 3.9, j*6.4), Vector3(5.9, 5.6, 4.9))
			build.box(recess, roof+Vector3(-s*width*.34, 6.8, j*6.4), Vector3(4.9, .3, 3.6))
			if abs(j) == 2:
				build.box(jade, g+Vector3(-s*3.91, -43., 0), Vector3(.57, 49., 1.02))
		for side in [-1., 1.]:
			var v = roof+Vector3(width*.233*side, 1.28, 0)
			build.box(iron, v, Vector3(2.2, 1.01, 59.))
			for i in 4:
				build.box(alloy, v+Vector3(0, 1.23, -24.+i*14.), Vector3(3.5, 2.45, 1.3))
		build.box(recess, roof+Vector3(0, 3.7, -14.), Vector3(29., 6.5, 24.))
		for i in range(-4, 5):
			build.box(iron, roof+Vector3(3.*i, 7.5, -14.), Vector3(1.8, 1., 23.))
		var arm = roof+Vector3(-s*width*.43, 1., 16.)
		build.box(copper, arm+Vector3(0, 4., 0), Vector3(2.6, 8., 2.6))
		build.box(gas, arm+Vector3.UP*8.35, Vector3(1.2, .72, 1.22))
		BLOCK._pinpoint_star(self, arm+Vector3.UP*9., 7., Color("ff7530"), s)
		_wash(arm+Vector3(s*1.66, 6., 0), roof+Vector3(0, 0, 18.),"95cfbf", 14., 52., 36., .12)
		# Parapet cable pairs disappear beyond the side of the frame.
		for level in [0., 3.4]:
			var last = arm+Vector3.UP*(level+3.6)
			for k in range(1, 12):
				var t0 = k/11.
				var next = arm+Vector3(s*74.*t0, level+3.6-57.*t0*(1.-t0)+28.*t0, 45.*t0)
				build.bar(recess, last, next, .44)
				last = next

func _plinth():
	# Vertical pilasters break the pyramid's unbroken ribbons of glass.
	# Their toes follow the actual lower terrace, clear of the incline.
	var a = TIER.PROFILE[2]
	var b = TIER.PROFILE[3]
	for x in [-249., -166., -88., 14., 97., 204., 282., 367., 455., 543.]:
		var low = Vector3(x, 850.*a.x, 365.*a.y+5.4)
		var top = Vector3(x*.90, 850.*b.x, 365.*b.y+5.4)
		var wide = 22. if x in [-88., 14., 367., 543.] else 12.
		build.bar(recess, low, top, wide)
		for side in [-1., 1.]:
			var shift = Vector3(side*wide*.39, 0, wide*.51)
			build.bar(iron, low+shift, top+shift, wide*.25)
			var trim = shift+Vector3.BACK*wide*.14
			build.bar(bronze, low+trim, top+trim, .88)
		for j in range(4):
			var p = low.lerp(top, .15+j*.23)+Vector3.BACK*(wide*.54)
			build.box(copper, p, Vector3(wide*.88, 5., 3.3))
			build.box(iron, p+Vector3(0, 1., 1.94), Vector3(wide, 1.2, 1.8))
			if j == 3 or (j == 1 and x>220):
				build.box(pearl, p+Vector3(0, -1.3, 1.81), Vector3(wide*.39, .64, .92))
		var src = low+Vector3(0., 6., wide*.74)
		var dest = low.lerp(top, .51)+Vector3(0., 0., wide*.43)
		build.box(iron, src, Vector3(wide*.52, 6., 7.))
		build.box(jade, src+Vector3.UP*3.2, Vector3(wide*.47, .7, 3.5))
		_wash(src+Vector3.UP*4., dest,"c7ffd3", 113., 164., 18., .54)
	# Service collectors under the sill trace the masonry behind the rail.
	for h in [83., 89., 92.]:
		for span in [[-270., -54.], [308., 516.]]:
			var left = Vector3(span[0], h, 353.)
			var right = Vector3(span[1], h, 353.)
			build.bar(bronze if h == 89 else iron, left, right, 1.73)
			for k in 10:
				build.box(copper, left.lerp(right, float(k)/10.), Vector3(1.6, 3., 3.))
	# Low, staggered lights are caught in the moist air between buildings.
	for j in 6:
		var at = Vector3(-123.+j*94., 62., 477.)
		var p = at+Vector3(0, 10., 0)
		build.box(iron, p+Vector3.DOWN*29., Vector3(9., 61., 12.))
		build.box(pearl, p+Vector3.UP*2., Vector3(6., .94, 3.))
		_wash(p+Vector3.UP*3., at+Vector3(-21., 70., -40.),"9af1c1", 53., 128., 26., .64)

func _incline(link):
	# Pick out the wet rims with lamps on the rail supports. The amber
	# carriage lights are still driven by the game clock.
	for at in [37., 113., 188., 240.]:
		var s = -1. if at == 113. or at == 240. else 1.
		var p = link.u(s*18.4, at, 8.)
		var q = link.u(s*5., at-14., -5.)
		var l = ATMO._wash(link, &"RailWash", p, q, Color("cffff0"), 34., 49., 34., .42, true)
		l.spot_attenuation = .88
		l.light_specular = 1.4
	for x in [-1., 1.]:
		var p = link.u(19.8*x, link.LEAVE-4., 16.2)
		var aim = link.u(10.*x, link.LEAVE+9., -4.)
		var l = ATMO._wash(link, &"PortalApron", p, aim, Color("ffb85b"), 47., 43., 38., .71)
		l.spot_attenuation = .8
		var marker = link.u(20.*x, link.LEAVE-3., 16.)
		BLOCK._pinpoint_star(link, marker, 15., Color("ffbf7d"), x)
		ATMO._wash(link, &"UpperDoor", link.u(19.*x, link.ENTER-19., 17.), link.u(x*13., link.ENTER, 5.), Color("ffe8bd"), 31., 48., 38., .29)
