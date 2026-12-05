extends RefCounted

const Set := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const Shops := preload("res://scripts/preview/prologue_08_taxi/taxi_shopfronts.gd")
const Elevated := preload("res://scripts/preview/elevated_street_art.gd")
const SOURCE_ART := preload("res://art/chapter18_air_chase/taxi_campaigns_stylized.png")
const HEAVY_WIDE_ART := preload("res://art/chapter18_air_chase/taxi_heavy_wide_stylized.png")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")
const SURFACE := preload("res://shaders/preview/taxi_advert_surface.gdshader")

enum Campaign { OPTICS, COOLANT, GASWORKS, DATA, FERRY, HEAVY_INDUSTRY }

# Main picture screens occupy recessed service floors under the smaller shop signs.
const PICTURE_SCREENS := [
	[Vector3(87.2,-11.25,-7.30),4.35,Elevated.Campaign.NIGHT_PRESS],
	[Vector3(117.75,-11.5,-8.42),4.8,Elevated.Campaign.NORTH_WAVE],
	[Vector3(46.1,-14.2,-6.80),6.3,Elevated.Campaign.NIGHT_PRESS],
	[Vector3(10.4,-15.65,-6.72),5.8,Elevated.Campaign.OCTANT],
	[Vector3(-17.8,-12.5,-7.55),3.06,Elevated.Campaign.HORIZON],
	[Vector3(-78.2,-15.2,-7.52),5.2,Elevated.Campaign.NORTH_WAVE],
	[Vector3(-100.9,-13.0,-7.05),3.14,Elevated.Campaign.BAMBOO],
	[Vector3(-140.05,-15.4,-7.50),6.15,Elevated.Campaign.OCTANT],
	[Vector3(-170.8,-14.15,-6.78),6.2,Elevated.Campaign.TONEJET],
	[Vector3(-202.0,-11.0,-7.66),3.04,Elevated.Campaign.BAMBOO],
]

# Wall coordinates refer to the masonry, before the brackets extend into the canyon.
const MEDIA_SCREENS := [
	[Vector3(60.36,-9.25,-6.88), Vector2(2.04,5.42), Campaign.OPTICS],
	[Vector3(33.65,-9.75,-7.40), Vector2(2.45,4.90), Campaign.COOLANT],
	[Vector3(-37.35,-11.35,-6.85), Vector2(5.03,1.26), Campaign.HEAVY_INDUSTRY],
	[Vector3(-84.80,-15.50,-7.52), Vector2(1.81,3.62), Campaign.COOLANT],
	[Vector3(-148.24,-10.76,-7.50), Vector2(1.94,5.17), Campaign.OPTICS],
	[Vector3(-120.12,-9.25,-6.85), Vector2(3.88,.97), Campaign.HEAVY_INDUSTRY],
	[Vector3(-222.10,1.55,-8.40), Vector2(5.44,1.43), Campaign.HEAVY_INDUSTRY],
	[Vector3(100.20,-3.55,-8.20), Vector2(2.45,4.44), Campaign.OPTICS],
]
const BLADE_SIGNS := [
	[Vector3(16.66,-9.07,-6.72), Vector2(1.68,4.02), Campaign.DATA, -.56],
	[Vector3(2.64,-13.28,-7.05), Vector2(1.35,4.00), Campaign.FERRY, .59],
	[Vector3(-54.66,-10.73,-6.72), Vector2(1.39,4.52), Campaign.GASWORKS, -.46],
	[Vector3(-164.22,-10.13,-6.78), Vector2(1.29,3.79), Campaign.FERRY, -.62],
]
const CLOTH_BANNERS := [
	[Vector3(24.91,-8.83,-7.40), "空航", "配件", "AERO PARTS", "advert_sail_blue", Color("efe2c2")],
	[Vector3(-5.58,-8.57,-7.05), "夜市", "延營", "OPEN LATE", "advert_sail_red", Color("ffe6b7")],
	[Vector3(-70.93,-9.36,-7.18), "驛站", "電池", "BATTERY DEPOT", "advert_sail_gold", Color("3f3130")],
	[Vector3(-132.01,-11.66,-6.85), "海霧", "洗衣", "FOG LAUNDRY", "advert_sail_blue", Color("e7e7d6")],
	[Vector3(-200.40,-4.70,-7.66), "夜間", "渡輪", "LATE FERRY", "advert_sail_blue", Color("eee4c8")],
]
const POSTER_CASES := [
	[Vector3(39.21,-16.92,-7.40), "晚潮市集", "LATE TIDE", "wine_enamel", "neon_amber"],
	[Vector3(-28.94,-8.82,-7.55), "夜間放映", "OPEN AIR", "signal_blue", "sign_ice"],
	[Vector3(-104.52,-16.38,-7.05), "深水展覽", "DEEP CURRENT", "teal", "sign_ice"],
	[Vector3(-177.39,-13.44,-7.14), "離岸輪渡", "OFFSHORE LINE", "wine_enamel", "sign_ivory"],
]
const ROOF_WEDGES := [
	[Vector3(47.52,1.60,7.84), "月球", "汽水", "MOON FIZZ", "wine_enamel", "warm_opal"],
	[Vector3(-97.62,1.70,7.86), "曙光", "租車", "SKY CAB", "teal", "mint_opal"],
	[Vector3(-136.57,-1.20,7.93), "銀路", "速遞", "SILVER LINE", "signal_blue", "sign_ivory"],
	[Vector3(-224.30,5.10,-9.78), "夜班", "麵館", "LATE NOODLES", "wine_enamel", "warm_opal"],
]
const ROOF_LETTERS := [
	[Vector3(-64.13,.43,7.69), "KITE", "風箏通信", "sign_ice"],
	[Vector3(-162.25,.88,7.87), "NOVA", "新星航運", "sign_copper"],
	[Vector3(100.95,6.90,-9.52), "VANE", "風向儀表", "sign_copper"],
]

# Centre lines of the fabricated channel letters, in metres.
const CHANNEL_LETTERS := {
	"K": [[Vector2(-.33,-.45),Vector2(-.33,.45)], [Vector2(-.30,-.08),Vector2(.31,.45)],
		[Vector2(-.16,.04),Vector2(.34,-.45)]],
	"I": [[Vector2(-.28,.45),Vector2(.28,.45)], [Vector2(0,.45),Vector2(0,-.45)],
		[Vector2(-.28,-.45),Vector2(.28,-.45)]],
	"T": [[Vector2(-.36,.45),Vector2(.36,.45)], [Vector2(0,.45),Vector2(0,-.45)]],
	"E": [[Vector2(.33,.45),Vector2(-.32,.45),Vector2(-.32,-.45),Vector2(.33,-.45)],
		[Vector2(-.32,0),Vector2(.25,0)]],
	"N": [[Vector2(-.34,-.45),Vector2(-.34,.45),Vector2(.34,-.45),Vector2(.34,.45)]],
	"O": [[Vector2(-.17,.45),Vector2(.17,.45),Vector2(.34,.26),Vector2(.34,-.26),Vector2(.17,-.45),
		Vector2(-.17,-.45),Vector2(-.34,-.26),Vector2(-.34,.26),Vector2(-.17,.45)]],
	"V": [[Vector2(-.36,.45),Vector2(0,-.45),Vector2(.36,.45)]],
	"A": [[Vector2(-.37,-.45),Vector2(-.045,.45),Vector2(.045,.45),Vector2(.37,-.45)],
		[Vector2(-.24,-.10),Vector2(.24,-.10)]],
}

static func build(g: Set) -> void:
	_add_finishes(g)
	for picture: Array in PICTURE_SCREENS:
		Elevated.picture_screen(g,Transform3D(Basis.IDENTITY,picture[0]),picture[2],picture[1],.33)
	for ad: Array in MEDIA_SCREENS:
		_media_screen(g,ad[0],ad[1],ad[2])
	for ad: Array in BLADE_SIGNS:
		_blade(g,ad[0],ad[1],ad[2],ad[3])
	for ad: Array in CLOTH_BANNERS:
		_banner(g,ad[0],ad[1],ad[2],ad[3],ad[4],ad[5])
	for ad: Array in POSTER_CASES:
		_poster(g,ad[0],ad[1],ad[2],ad[3],ad[4])
	for ad: Array in ROOF_WEDGES:
		_roof_wedge(g,ad[0],ad[1],ad[2],ad[3],ad[4],ad[5])
	for ad: Array in ROOF_LETTERS:
		_raised_letters(g,ad[0],ad[1],ad[2],ad[3])

static func picture_opening(site: Vector4) -> Rect2:
	for picture: Array in PICTURE_SCREENS:
		var anchor: Vector3 = picture[0]
		if is_equal_approx(site.z,anchor.z) and absf(site.x-anchor.x)<site.y*.5:
			var extent := Elevated.picture_size(picture[2],picture[1])
			return Rect2(Vector2(anchor.x,anchor.y)-extent*.5,extent).grow(.16)
	return Rect2()

static func _add_finishes(g: Set) -> void:
	# Stylized multi-art-direction campaigns replacing legacy CityDepthShape posters.
	var tints := [Color(1,1,1),Color(1,1,1),Color(1,1,1),Color(1,1,1),Color(1,1,1),Color(1,1,1)]
	var gains := [1.28,1.18,1.12,1.24,1.16,1.18]
	for campaign in tints.size():
		var face := ShaderMaterial.new()
		face.shader = SURFACE
		var is_heavy := campaign == Campaign.HEAVY_INDUSTRY
		face.set_shader_parameter("campaign_art", HEAVY_WIDE_ART if is_heavy else SOURCE_ART)
		face.set_shader_parameter("full_texture", is_heavy)
		face.set_shader_parameter("oxide",Shops.ENAMEL_GRAIN)
		face.set_shader_parameter("cell",Vector2(campaign%3,floori(float(campaign)/3.0)))
		face.set_shader_parameter("face_tint",tints[campaign])
		face.set_shader_parameter("backlight",gains[campaign])
		face.set_shader_parameter("led_pitch",86.0 if campaign in [Campaign.OPTICS, Campaign.DATA] else 0.0)
		g.surfaces[_art_finish(campaign)] = face
	var cloth := {
		"advert_sail_blue":Color("355573"),
		"advert_sail_red":Color("963f3c"),
		"advert_sail_gold":Color("9b784c"),
	}
	for key: String in cloth:
		var silk := StandardMaterial3D.new()
		silk.albedo_color = cloth[key]
		silk.roughness_texture = Shops.ENAMEL_GRAIN
		silk.uv1_triplanar = true
		silk.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		silk.roughness = .92
		silk.metallic_specular = .02
		silk.cull_mode = BaseMaterial3D.CULL_DISABLED
		silk.emission_enabled = true
		silk.emission = cloth[key]
		silk.emission_energy_multiplier = .28
		g.surfaces[key] = silk

static func _art_finish(campaign: int) -> String:
	return "Campaign%d" % campaign

static func _media_screen(g: Set, wall: Vector3, size: Vector2, campaign: int) -> void:
	var frame := Shops._bracket(g,wall,1.05+size.y*.22,size*Vector2(.32,.30),-.38)
	var finish := "sign_ice" if campaign==Campaign.OPTICS else "sign_ivory"
	Shops._box(g,frame,"iron",Vector3.ZERO,Vector3(size.x+.22,size.y+.25,.286))
	Shops._box(g,frame,"black",Vector3(0,0,.134),Vector3(size.x+.08,size.y+.099,.058))
	g.piece(g.pane_mesh,_art_finish(campaign),frame*Vector3(0,0,.174),Vector3(size.x,size.y,1),frame.basis)
	for side: float in [-1.0,1.0]:
		Shops._box(g,frame,"painted_rail",Vector3(side*(size.x*.5+.067),0,.153),Vector3(.061,size.y+.13,.13))
		Shops._box(g,frame,finish,Vector3(side*(size.x*.5-.19),size.y*.5+.084,.186),
			Vector3(.19,.038,.12))
	Shops._box(g,frame,"painted_rail",Vector3(0,size.y*.5+.105,-.023),Vector3(size.x+.25,.083,.48))
	for vent in 4:
		Shops._box(g,frame,"black",Vector3((float(vent)-1.5)*.15,-size.y*.5-.087,.147),Vector3(.124,.045,.064))
	if campaign==Campaign.OPTICS:
		Shops.sign_lamp(g,frame*Vector3(0,0,.78),Color("61bcfa"),1.37,12.7,13.0)
	elif campaign==Campaign.COOLANT:
		Shops.sign_lamp(g,frame*Vector3(0,0,.78),Color("f3b477"),1.18,11.3,10.5)

static func _blade(g: Set, wall: Vector3, size: Vector2, campaign: int, yaw: float) -> void:
	var frame := Shops._bracket(g,wall,1.30+size.y*.08,Vector2(.22,size.y*.36),-.31,yaw)
	var edge := "neon_jade" if campaign==Campaign.FERRY else "sign_ivory"
	Shops._box(g,frame,"iron",Vector3.ZERO,Vector3(size.x+.22,size.y+.24,.36))
	for side: float in [-1.0,1.0]:
		Shops._box(g,frame,"painted_rail",Vector3(side*(size.x*.5+.022),0,0),Vector3(.122,size.y+.069,.377))
		Shops._box(g,frame,edge,Vector3(side*(size.x*.5+.09),.02,0),Vector3(.062,size.y-.195,.151))
		Shops._box(g,frame,"zinc",Vector3(0,side*(size.y*.5+.077),0),Vector3(size.x+.32,.098,.423))
	g.piece(g.pane_mesh,_art_finish(campaign),frame*Vector3(0,0,.184),Vector3(size.x,size.y,1),frame.basis)
	g.piece(g.pane_mesh,_art_finish(campaign),frame*Vector3(0,0,-.184),Vector3(size.x,size.y,1),
		frame.basis*Basis(Vector3.UP,PI))

static func _banner(g: Set, wall: Vector3, header: String, title: String, caption: String, paint: String,
		ink: Color) -> void:
	var frame := Transform3D(Basis(Vector3.RIGHT,-.46),wall+Vector3.BACK*1.73)
	var pole := frame*Vector3(0,1.99,0)
	for side: float in [-1.0,1.0]:
		var hook := pole+Vector3.RIGHT*side*.91
		var anchor := wall+Vector3(side*.91,1.76,-.052)
		g.rod("iron",anchor,hook,.082)
		g.rod("painted_rail",anchor-Vector3.UP*.36,hook,.058)
		g.drum("brass",pole+Vector3.RIGHT*side*1.15,Vector3(.107,.107,.107))
	g.rod("iron",pole-Vector3.RIGHT*1.18,pole+Vector3.RIGHT*1.18,.080)

	# Six vertical strips give the hanging fabric a few folds and a scalloped hem.
	var mesh := Set.BUILDER.MeshBuilder.new()
	var material: Material = g.surfaces[paint]
	for col in 6:
		var left := (float(col)/6.0-.5)*2.15
		var right := (float(col+1)/6.0-.5)*2.15
		var a := Vector3(left,-1.97+.18*absf(left),.052*cos(float(col)*PI*.67))
		var b := Vector3(right,-1.97+.18*absf(right),.052*cos(float(col+1)*PI*.67))
		var c := Vector3(right,1.96,0)
		var d := Vector3(left,1.96,0)
		mesh.quad(material,a,b,c,d,Vector3.BACK)
	g.piece(mesh.bake(),paint,frame.origin,Vector3.ONE,frame.basis)
	for bar: float in [-1.36,1.46]:
		Shops._box(g,frame,"brass",Vector3(0,bar,.067),Vector3(1.71,.073,.022))
	Shops._headline(g,frame,header,Vector3(0,.78,.085),.724,ink)
	Shops._headline(g,frame,title,Vector3(0,-.16,.086),.765,ink)
	Shops._print(g,frame,caption,Vector3(0,-1.06,.085),.223,ink,false,"bungee",4)

static func _poster(g: Set, wall: Vector3, title: String, caption: String, paint: String, lit: String) -> void:
	var frame := Shops._bracket(g,wall,1.23,Vector2(.61,.71),-.42,-.12)
	Shops._box(g,frame,"iron",Vector3.ZERO,Vector3(2.44,2.56,.218))
	Shops._box(g,frame,paint,Vector3(0,0,.113),Vector3(2.30,2.40,.039))
	Shops._box(g,frame,"warm_opal",Vector3(0,.445,.141),Vector3(2.19,1.32,.031))
	STREET_SIGNS.place_face(g,frame,Vector3(0,.445,.165),Vector2(2.14,1.24),"s",roundi(absf(wall.x+wall.y)))
	Shops._headline(g,frame,title,Vector3(0,-.535,.141),.465,Color("fff0c9"))
	Shops._print(g,frame,caption,Vector3(0,-.983,.142),.177,Color("f9e8bd"),false,"chakra",4)
	Shops._box(g,frame,"iron",Vector3(0,1.24,.15),Vector3(2.52,.174,.46))
	Shops._box(g,frame,lit,Vector3(0,1.140,.281),Vector3(1.92,.069,.104))

static func _roof_wedge(g: Set, base: Vector3, left: String, right: String, caption: String, paint: String,
		accent: String) -> void:
	var hinge := base+Vector3.UP*1.31
	for side: float in [-1.0,1.0]:
		var basis := Basis(Vector3.RIGHT,-.60)*Basis(Vector3.UP,side*.46)
		var frame := Transform3D(basis,hinge+basis.x*side*.985)
		Shops._box(g,frame,"iron",Vector3.ZERO,Vector3(1.968,1.44,.199))
		Shops._box(g,frame,paint,Vector3(0,0,.108),Vector3(1.881,1.32,.042))
		Shops._box(g,frame,accent,Vector3(0,.519,.147),Vector3(1.74,.147,.044))
		Shops._headline(g,frame,left if side<0.0 else right,Vector3(0,-.030,.138),.694,Color("fff1d3"))
		var knee := frame*Vector3(side*.665,-.541,-.106)
		var foot := Vector3(knee.x,base.y+.061,knee.z+.28)
		g.rod("iron",foot,knee,.116)
		g.rod("painted_rail",foot+Vector3.BACK*.49,knee,.084)
		g.box("iron",foot,Vector3(.29,.079,.81))
	g.rod("painted_rail",base+Vector3.BACK*.19,hinge-Vector3.UP*.51,.122)
	var plate := Transform3D(Basis(Vector3.RIGHT,-.60),hinge+Vector3(0,-.72,.57))
	Shops._box(g,plate,"iron",Vector3.ZERO,Vector3(1.68,.30,.139))
	Shops._print(g,plate,caption,Vector3(0,0,.081),.172,Color("fff0cf"),false,"bungee",4)

static func _raised_letters(g: Set, base: Vector3, title: String, subtitle: String, finish: String) -> void:
	var frame := Transform3D(Basis(Vector3.RIGHT,-.63),base+Vector3.UP*1.24)
	var tint := Color("fc8551") if finish=="sign_copper" else Color("8bbcf8")
	Shops.sign_lamp(g,frame*Vector3(0,.05,.63),tint,1.42,10.3,8.7)
	for index in title.length():
		var letter := frame.translated_local(Vector3.RIGHT*(float(index)-float(title.length()-1)*.5)*.96)
		for stroke: Array in CHANNEL_LETTERS[title[index]]:
			for joint in range(1,stroke.size()):
				var from: Vector2 = stroke[joint-1]
				var to: Vector2 = stroke[joint]
				var center := (from+to)*.5
				var run := to-from
				var bar := Transform3D(letter.basis*Basis(Vector3.BACK,run.angle()),letter*Vector3(center.x,center.y,0))
				Shops._box(g,bar,"painted_rail",Vector3.ZERO,Vector3(run.length()+.11,.145,.175))
				Shops._box(g,bar,finish,Vector3(0,0,.095+float(joint%2)*.002),Vector3(run.length()+.089,.107,.027))
	for side: float in [-1.0,1.0]:
		var foot := base+Vector3(side*1.52,.063,.23)
		var beam := frame*Vector3(side*1.52,-.255,-.15)
		g.rod("iron",foot,beam,.109)
		g.rod("painted_rail",foot+Vector3.BACK*.58,beam,.085)
		g.box("iron",foot,Vector3(.29,.065,.76))
	Shops._box(g,frame,"painted_rail",Vector3(0,-.415,-.11),Vector3(4.03,.107,.126))
	Shops._box(g,frame,"black",Vector3(0,-.611,-.005),Vector3(2.21,.347,.115))
	Shops._print(g,frame,subtitle,Vector3(0,-.595,.061),.248,Color("eee4ca"),true,"yujiboku",4)
