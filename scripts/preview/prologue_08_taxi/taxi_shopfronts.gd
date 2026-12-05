extends RefCounted

const Set := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const Signs := preload("res://scripts/preview/rooftop_diner/shop_signs.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")
const ENAMEL_GRAIN := preload("res://art/Dream/CC0/AtriumLoop11/polyhaven/precast_concrete_wall_rough_1k.jpg")
const COUNTER_SIGNS := [
	[Vector3(54.86,-3.75,-6.80), "天線", "AERIAL", "signal_blue", "sign_ice", Color("f6ebc9")],
	[Vector3(19.46,-2.12,-6.72), "影印", "COPY", "warm_opal", "sign_copper", Color("592b2e")],
	[Vector3(-34.36,-.45,-6.85), "古本", "BOOKS", "wine_enamel", "neon_amber", Color("fae5b4")],
	[Vector3(-64.40,-2.10,-6.72), "珈琲", "COFFEE", "warm_opal", "neon_amber", Color("3b3028")],
	[Vector3(-88.19,1.10,-7.52), "光學", "OPTICS", "signal_blue", "sign_ice", Color("deeee4")],
	[Vector3(-131.68,-3.31,-6.85), "喫茶", "KISSA", "wine_enamel", "sign_copper", Color("f4dbac")],
	[Vector3(-181.60,1.03,-7.14), "旅店", "ROOMS", "warm_opal", "neon_amber", Color("602c26")],
]

# Draw the four Hangul syllables at a fixed stroke width on every platform.
const PHARMACY_LETTERS := [
	[
		[Vector2(.20,.09),Vector2(.44,.09)], [Vector2(.05,.25),Vector2(.58,.25)],
		[Vector2(.30,.38),Vector2(.45,.43),Vector2(.49,.59),Vector2(.43,.73),Vector2(.28,.79),
			Vector2(.14,.73),Vector2(.09,.58),Vector2(.15,.43),Vector2(.30,.38)],
		[Vector2(.73,.05),Vector2(.73,.94)], [Vector2(.73,.45),Vector2(.97,.45)],
	],
	[
		[Vector2(.14,.10),Vector2(.14,.31),Vector2(.82,.31)], [Vector2(.05,.47),Vector2(.95,.47)],
		[Vector2(.19,.62),Vector2(.81,.62),Vector2(.81,.76),Vector2(.19,.76),Vector2(.19,.92),Vector2(.85,.92)],
	],
	[
		[Vector2(.30,.045),Vector2(.44,.10),Vector2(.49,.25),Vector2(.43,.40),Vector2(.29,.45),
			Vector2(.14,.39),Vector2(.10,.25),Vector2(.15,.10),Vector2(.30,.045)],
		[Vector2(.68,.045),Vector2(.68,.56)], [Vector2(.68,.18),Vector2(.94,.18)],
		[Vector2(.68,.39),Vector2(.94,.39)], [Vector2(.17,.68),Vector2(.79,.68),Vector2(.79,.95)],
	],
	[
		[Vector2(.18,.10),Vector2(.81,.10),Vector2(.81,.38)], [Vector2(.06,.48),Vector2(.94,.48)],
		[Vector2(.50,.48),Vector2(.50,.68)], [Vector2(.20,.71),Vector2(.81,.71),Vector2(.81,.95)],
	],
]

static var display_font: FontVariation

# Open neon tubes use a continuous series of bends for each stroke.
const TUBE_LETTERS := {
	"L": [[Vector2(.09,.91),Vector2(.09,.11),Vector2(.72,.11)]],
	"U": [[Vector2(.09,.91),Vector2(.09,.27),Vector2(.22,.11),Vector2(.59,.11),Vector2(.74,.27),Vector2(.74,.91)]],
	"M": [[Vector2(.07,.11),Vector2(.07,.91),Vector2(.42,.48),Vector2(.77,.91),Vector2(.77,.11)]],
	"E": [[Vector2(.73,.91),Vector2(.09,.91),Vector2(.09,.11),Vector2(.73,.11)],[Vector2(.09,.53),Vector2(.61,.53)]],
	"N": [[Vector2(.08,.11),Vector2(.08,.91),Vector2(.74,.11),Vector2(.74,.91)]],
	"A": [[Vector2(.04,.11),Vector2(.34,.91),Vector2(.49,.91),Vector2(.77,.11)],[Vector2(.16,.42),Vector2(.64,.42)]],
	"R": [[Vector2(.08,.11),Vector2(.08,.91),Vector2(.58,.91),Vector2(.73,.78),Vector2(.73,.60),
		Vector2(.58,.48),Vector2(.08,.48)],[Vector2(.44,.48),Vector2(.76,.11)]],
	"C": [[Vector2(.73,.79),Vector2(.58,.91),Vector2(.25,.91),Vector2(.08,.74),Vector2(.08,.27),
		Vector2(.25,.11),Vector2(.58,.11),Vector2(.73,.23)]],
}

static func build(g: Set) -> void:
	_add_finishes(g)
	# Diner end: mechanics, laundries and small venues between the arrival signs.
	_tube_word(g,Vector3(48.55,3.08,-6.78),"LUMEN","sign_copper",Color("ff9366"),.81,1.98)
	_marquee(g,Vector3(64.8,-3.52,-6.79),"星港速遞","AIR PARCEL",3.73,"indigo","neon_jade")
	_laundry_blade(g,Vector3(37.52,3.60,-7.40))
	_motor_badge(g,Vector3(30.12,3.74,-7.40))
	_enamel(g,Vector3(27.19,-15.6,-7.35),"倉庫","CARGO STORE",3.12,"oxblood",Color("c9a47b"))
	Signs.tea_seal(g,Vector3(54.45,4.28,-6.74))
	_roof_board(g,Vector3(35.9,-.95,7.78),"SORA","RECORDS","indigo",Color("c5b6e7"),2.70)
	_roof_board(g,Vector3(44.02,1.6,7.49),"冷飲","SODA","wine_enamel",Color("f6ddb0"),2.28)

	# The market has taller, brighter sign clusters and lanterns over the lower shops.
	_coin_blade(g,Vector3(8.55,3.69,-5.01),"月見茶屋","oxblood","neon_amber",.63)
	Signs.noodle_lantern(g,Vector3(20.38,4.19,-6.65))
	_fabric_shop(g,Vector3(16.31,.94,-6.67))
	_marquee(g,Vector3(-2.87,.68,-6.96),"車輛檢修","ALIGNMENT",3.94,"teal","neon_jade")
	_bath_blade(g,Vector3(-11.62,4.58,-7.05))
	_broadcast_panel(g,Vector3(-23.0,2.91,-5.83),"天台電波","88.1","neon_amber")
	Signs.guesthouse(g,Vector3(-34.0,3.96,-6.78))
	_canteen_sign(g,Vector3(-44.77,2.83,-6.85))
	_enamel(g,Vector3(-39.9,1.08,-6.80),"北岸宿舍","NORTH QUAY",3.84,"indigo",Color("a8c6dc"))
	_roof_board(g,Vector3(-1.52,-.25,8.03),"夜更け","NOODLES","oxblood",Color("ffd082"),3.11)
	_roof_board(g,Vector3(-27.82,1.55,7.44),"照相館","PHOTO","signal_blue",Color("e2dbcf"),2.55)
	_roof_board(g,Vector3(-39.86,-1.20,8.22),"食材庫","MARKET SUPPLY","teal",Color("d7dfbc"),3.02)

	# Westbound signs alternate wall, balcony and roof mounts.
	_clinic(g,Vector3(-58.53,-3.48,-6.65))
	_tube_word(g,Vector3(-75.26,3.83,-7.37),"ARC","sign_violet",Color("baa0ee"),.64)
	_clock_sign(g,Vector3(-84.08,5.78,-5.70))
	_printed_blade(g,Vector3(-95.71,3.37,-7.01),"整備","DEPOT","teal","sign_ice")
	_coin_blade(g,Vector3(-107.12,3.90,-5.33),"INN","indigo","sign_violet",.73)
	_marquee(g,Vector3(-125.2,2.76,-5.14),"南巷食集","FOOD HALL",4.78,"oxblood","neon_amber")
	Signs.noodle_lantern(g,Vector3(-118.55,2.62,-6.64))
	_pharmacy_sign(g,Vector3(-115.52,.34,-6.85))
	_enamel(g,Vector3(-119.7,-15.9,-6.79),"港務","DOCK SERVICE",3.23,"teal",Color("a8c7a8"))
	_roof_board(g,Vector3(-127.05,.53,8.22),"レコード","SORA AUDIO","indigo",Color("dac1e9"),3.03)
	_radio_dial(g,Vector3(-144.60,4.34,-7.50))
	_printed_blade(g,Vector3(-153.53,6.16,-7.43),"両替","EXCHANGE","oxblood","sign_ivory")
	_marquee(g,Vector3(-169.25,3.09,-5.06),"雾港茶房","TEA ROOM",4.38,"teal","neon_jade")
	_roof_board(g,Vector3(-156.05,.88,7.87),"港口時刻","HARBOR LINE","teal",Color("edd9b1"),2.9)
	for sign: Array in COUNTER_SIGNS:
		_counter_blade(g,sign[0],sign[1],sign[2],sign[3],sign[4],sign[5])

	# The blocks on either side of the street join carry signs at the flight level too.
	_marquee(g,Vector3(117.77,1.30,-8.42),"環城通信","RING RELAY",4.50,"teal","neon_jade")
	_printed_blade(g,Vector3(86.70,-1.40,-7.30),"映画","CINEMA","wine_enamel","sign_ivory")

	# Small businesses continue down the canyon below the airborne traffic.
	_fish_market(g,Vector3(1.05,-8.35,-7.05))
	_cinema_blade(g,Vector3(-95.96,-8.82,-7.05))
	_record_shop(g,Vector3(-185.30,-5.80,-7.14))

static func _add_finishes(g: Set) -> void:
	var lights := {
		"sign_copper": [Color("ff7447"),4.0],
		"sign_violet": [Color("a984f7"),3.25],
		"sign_ivory": [Color("f5d4a0"),.62],
		"sign_ice": [Color("b9f1e8"),.57],
	}
	for key: String in lights:
		var color: Color = lights[key][0]
		var finish := StandardMaterial3D.new()
		finish.albedo_color = color.lightened(.14)
		finish.roughness = .62
		finish.metallic_specular = .09
		finish.emission_enabled = true
		finish.emission = color
		finish.emission_energy_multiplier = lights[key][1]
		g.surfaces[key] = finish
	var enamel := {
		"wine_enamel": [Color("9a303d"),.24],
		"signal_blue": [Color("3c5589"),.28],
		"warm_opal": [Color("e2c682"),.38],
		"mint_opal": [Color("94c8ac"),.36],
	}
	for key: String in enamel:
		var face := StandardMaterial3D.new()
		face.albedo_color = enamel[key][0]
		face.roughness_texture = ENAMEL_GRAIN
		face.uv1_triplanar = true
		face.uv1_scale = Vector3.ONE*.54
		face.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		face.roughness = .79
		face.metallic_specular = .12
		face.emission_enabled = true
		face.emission = enamel[key][0]
		face.emission_energy_multiplier = enamel[key][1]
		g.surfaces[key] = face
	STREET_SIGNS.add_finishes(g)
	if display_font == null:
		display_font = FontVariation.new()
		display_font.base_font = Set.SIGN_FONTS.get("dela", Set.SIGN_FONT)
		display_font.variation_embolden = .28
		display_font.fallbacks = [Set.SIGN_FONT]

static func _bracket(g: Set, wall: Vector3, reach: float, brace: Vector2, pitch: float = -.24,
		yaw := 0.0) -> Transform3D:
	var frame := Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch),wall+Vector3.BACK*reach)
	for side: float in [-1.0,1.0]:
		var start := wall+Vector3(brace.x*side,brace.y*side,-.06)
		var hook := frame*Vector3(brace.x*side,brace.y*side,-.09)
		g.rod("iron",start,hook,.071)
		g.rod("painted_rail",start-Vector3.UP*.27,hook,.046)
	return frame

static func _box(g: Set, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)

static func sign_lamp(g: Set, at: Vector3, tint: Color, power: float, reach: float, scattering: float) -> void:
	var light := g.lamp(at,tint,power,reach)
	light.omni_attenuation = 1.20
	light.light_volumetric_fog_energy = scattering * .46

static func _print(g: Set, frame: Transform3D, words: String, at: Vector3, size: float, color: Color,
		serif: bool = true, font_key := "", outline_px := 0) -> Label3D:
	var resolved_key := font_key if font_key != "" else ("yujiboku" if serif else "chakra")
	var label := g.lettering(words,frame*at,size,color,0.0,serif,resolved_key,outline_px)
	label.basis = frame.basis
	return label

static func _headline(g: Set, frame: Transform3D, words: String, at: Vector3, size: float, ink: Color,
		rim := Color.TRANSPARENT) -> void:
	var label := _print(g,frame,words,at,size,ink)
	label.font = display_font
	if rim.a>0.0:
		label.outline_size = 5
		label.outline_modulate = rim

static func _trace(g: Set, frame: Transform3D, finish: String, bends: Array, gauge: float) -> void:
	for i in range(1,bends.size()):
		var a: Vector2 = bends[i-1]
		var b: Vector2 = bends[i]
		g.rod(finish,frame*Vector3(a.x,a.y,.151),frame*Vector3(b.x,b.y,.151),gauge)

static func _trim(g: Set, frame: Transform3D, finish: String, bounds: Vector2, gauge: float) -> void:
	var x := bounds.x*.5
	var y := bounds.y*.5
	var corner := minf(.18,minf(x,y)*.27)
	_trace(g,frame,finish,[Vector2(-x+corner,-y),Vector2(x-corner,-y),Vector2(x,-y+corner),
		Vector2(x,y-corner),Vector2(x-corner,y),Vector2(-x+corner,y),
		Vector2(-x,y-corner),Vector2(-x,-y+corner),Vector2(-x+corner,-y)],gauge)

static func _laundry_blade(g: Set, wall: Vector3) -> void:
	var frame := _bracket(g,wall,1.16,Vector2(.33,1.12),-.37,-.13)
	_box(g,frame,"iron",Vector3.ZERO,Vector3(1.46,3.31,.26))
	_box(g,frame,"wine_enamel",Vector3(0,0,.137),Vector3(1.31,3.17,.059))
	_box(g,frame,"zinc",Vector3(0,1.66,-.019),Vector3(1.16,.16,.29))
	_box(g,frame,"wine_enamel",Vector3(0,-1.65,.012),Vector3(1.05,.19,.26))
	_box(g,frame,"warm_opal",Vector3(0,1.197,.172),Vector3(1.19,.60,.040))
	_box(g,frame,"signal_blue",Vector3(0,-1.307,.172),Vector3(1.19,.37,.040))
	var glow := frame.translated_local(Vector3.BACK*.049)
	for side: float in [-1.0,1.0]:
		_trace(g,glow,"sign_copper",[Vector2(side*.588,-1.07),Vector2(side*.588,.848)],.034)
	_headline(g,frame,"合興",Vector3(0,1.19,.203),.414,Color("56303b"))
	_headline(g,frame,"洗",Vector3(.024,.456,.189),.91,Color("ffeac1"),Color("4e2330"))
	_headline(g,frame,"衣",Vector3(.024,-.492,.189),.91,Color("ffeac1"),Color("4e2330"))
	_headline(g,frame,"SUDS",Vector3(0,-1.292,.204),.208,Color("eae5d0"))
	sign_lamp(g,frame*Vector3(.27,-.16,.58),Color("f55751"),1.60,9.4,8.0)

static func _motor_badge(g: Set, wall: Vector3) -> void:
	var frame := _bracket(g,wall,1.20,Vector2(1.53,.41),-.39)
	_box(g,frame,"iron",Vector3(.49,0,0),Vector3(4.27,1.53,.261))
	_box(g,frame,"signal_blue",Vector3(.57,0,.134),Vector3(4.06,1.39,.048))
	_box(g,frame,"warm_opal",Vector3(.81,-.48,.174),Vector3(3.45,.244,.034))
	var badge := frame.translated_local(Vector3(-1.72,.035,.15))
	var face := badge.basis*Basis(Vector3.RIGHT,PI*.5)
	g.piece(g.drum_mesh,"iron",badge.origin,Vector3(1.57,.24,1.57),face)
	for notch in 10:
		var angle := TAU*float(notch)/10.0
		var edge := Vector2.from_angle(angle)*.81
		var lug := Basis(Vector3.BACK,angle)
		g.piece(g.box_mesh,"iron",badge*Vector3(edge.x,edge.y,-.006),Vector3(.25,.22,.205),badge.basis*lug)
	g.piece(g.drum_mesh,"black",badge*Vector3(0,0,.114),Vector3(1.28,.041,1.28),face)
	g.ellipse("neon_amber",badge*Vector3(0,0,.145),badge.basis.x*.589,badge.basis.y*.589,.043)
	_trace(g,badge,"neon_amber",[Vector2(.13,.425),Vector2(-.254,-.020),Vector2(-.004,-.020),
		Vector2(-.09,-.407),Vector2(.304,.121),Vector2(.051,.121),Vector2(.13,.425)],.051)
	_headline(g,frame,"夜修電機",Vector3(.95,.184,.169),.677,Color("f6e9c6"),Color("1d304d"))
	_print(g,frame,"MOTOR WORKS",Vector3(.89,-.482,.205),.191,Color("252b3a"),false)
	sign_lamp(g,frame*Vector3(-.1,-.16,.72),Color("edba78"),1.66,8.6,6.3)

static func _bath_blade(g: Set, wall: Vector3) -> void:
	var frame := _bracket(g,wall,1.12,Vector2(.26,1.22),-.36,.12)
	_box(g,frame,"iron",Vector3.ZERO,Vector3(1.24,3.34,.22))
	_box(g,frame,"warm_opal",Vector3(0,.015,.117),Vector3(1.12,3.19,.054))
	_box(g,frame,"signal_blue",Vector3(0,-.463,.157),Vector3(1.08,2.08,.043))
	var face := frame.basis*Basis(Vector3.RIGHT,PI*.5)
	g.piece(g.drum_mesh,"wine_enamel",frame*Vector3(0,1.064,.168),Vector3(.86,.076,.86),face)
	var lit := frame.translated_local(Vector3.BACK*.038)
	for side: float in [-1.0,1.0]:
		_trace(g,lit,"sign_ice",[Vector2(side*.567,-1.52),Vector2(side*.567,1.52)],.039)
	_headline(g,frame,"ゆ",Vector3(0,1.071,.217),.642,Color("fff2ce"))
	_headline(g,frame,"湯",Vector3(0,.186,.184),.73,Color("f5ebd3"),Color("23364e"))
	_headline(g,frame,"処",Vector3(0,-.577,.184),.73,Color("f5ebd3"),Color("23364e"))
	_print(g,frame,"SENTŌ",Vector3(0,-1.292,.186),.178,Color("dcf0e3"),false)
	sign_lamp(g,frame*Vector3(.08,.14,.56),Color("7da8ff"),1.18,10.2,9.0)

static func _canteen_sign(g: Set, wall: Vector3) -> void:
	var frame := _bracket(g,wall,2.34,Vector2(1.61,.29),-.36)
	_box(g,frame,"iron",Vector3(.42,0,0),Vector3(4.45,1.61,.284))
	_box(g,frame,"wine_enamel",Vector3(.43,0,.15),Vector3(4.24,1.45,.061))
	var bowl := frame.translated_local(Vector3(-1.81,0,.186))
	var face := bowl.basis*Basis(Vector3.RIGHT,PI*.5)
	g.piece(g.drum_mesh,"iron",bowl*Vector3(0,0,-.085),Vector3(1.83,.258,1.83),face)
	g.piece(g.drum_mesh,"wine_enamel",bowl*Vector3(0,0,.047),Vector3(1.65,.043,1.65),face)
	g.ellipse("sign_copper",bowl*Vector3(0,0,.095),bowl.basis.x*.772,bowl.basis.y*.772,.041)
	var symbol := bowl.translated_local(Vector3.FORWARD*.052)
	_trace(g,symbol,"neon_amber",[Vector2(-.493,.018),Vector2(.493,.018),Vector2(.35,-.233),
		Vector2(.174,-.378),Vector2(-.172,-.378),Vector2(-.349,-.235),Vector2(-.493,.018)],.052)
	_trace(g,symbol,"sign_ivory",[Vector2(-.231,.153),Vector2(.221,.574)],.044)
	_trace(g,symbol,"sign_ivory",[Vector2(-.085,.149),Vector2(.375,.493)],.044)
	_box(g,frame,"signal_blue",Vector3(.87,-.463,.195),Vector3(3.07,.323,.036))
	_headline(g,frame,"宵夜食堂",Vector3(.89,.18,.189),.693,Color("fff0d4"),Color("602f3c"))
	_print(g,frame,"LATE SUPPER",Vector3(.88,-.461,.220),.209,Color("f3dbaa"),false)
	sign_lamp(g,frame*Vector3(-.39,-.21,.62),Color("fa6558"),1.90,12.7,12.5)

static func _pharmacy_sign(g: Set, wall: Vector3) -> void:
	var frame := _bracket(g,wall,.82,Vector2(.34,.73),-.16,-.09)
	var face := frame.basis*Basis(Vector3.RIGHT,PI*.5)
	var crest := frame*Vector3(0,1.04,.041)
	g.piece(g.drum_mesh,"iron",crest,Vector3(1.42,.22,1.42),face)
	g.piece(g.drum_mesh,"mint_opal",crest+frame.basis.z*.112,Vector3(1.26,.044,1.26),face)
	_box(g,frame,"iron",Vector3(0,-.278,.002),Vector3(1.37,1.77,.26))
	_box(g,frame,"mint_opal",Vector3(0,-.295,.134),Vector3(1.23,1.67,.052))
	_box(g,frame,"teal",Vector3(0,-.847,.170),Vector3(1.14,.42,.027))
	_box(g,frame,"teal",Vector3(0,1.084,.190),Vector3(.66,.21,.047))
	_box(g,frame,"teal",Vector3(0,1.084,.193),Vector3(.21,.66,.047))
	for index in PHARMACY_LETTERS.size():
		var column := (float(index%2)-.5)*.538
		var row := .270 if index<2 else -.238
		var letter := frame.translated_local(Vector3(column,row,.035))
		for line: Array in PHARMACY_LETTERS[index]:
			var stroke: Array[Vector2] = []
			for point: Vector2 in line:
				stroke.append(Vector2(point.x-.5,.5-point.y)*.462)
			_trace(g,letter,"teal",stroke,.041)
	_print(g,frame,"PHARMACY",Vector3(0,-.850,.192),.155,Color("eff4db"),false)
	sign_lamp(g,frame*Vector3(0,.62,.48),Color("85e6b8"),1.34,8.8,7.8)

static func _radio_dial(g: Set, wall: Vector3) -> void:
	var frame := _bracket(g,wall,1.12,Vector2(1.76,.38),-.42)
	_box(g,frame,"iron",Vector3(0,0,0),Vector3(5.07,1.68,.283))
	_box(g,frame,"signal_blue",Vector3(0,0,.149),Vector3(4.92,1.54,.056))
	_box(g,frame,"black",Vector3(.92,-.16,.187),Vector3(2.91,1.07,.039))
	_box(g,frame,"warm_opal",Vector3(-1.372,.226,.19),Vector3(1.75,.49,.037))
	for tick in 8:
		var tall := .125 if tick%2==0 else .073
		_box(g,frame,"sign_ice",Vector3(-2.072+float(tick)*.197,-.325,.211),Vector3(.052,tall,.036))
	_box(g,frame,"neon_amber",Vector3(-1.051,-.486,.226),Vector3(.050,.241,.041))
	_box(g,frame,"sign_copper",Vector3(2.27,.591,.20),Vector3(.145,.085,.041))
	_headline(g,frame,"空巷電台",Vector3(-1.377,.236,.218),.372,Color("343047"))
	_headline(g,frame,"89.3",Vector3(.638,-.129,.214),.744,Color("ffe3b0"))
	_print(g,frame,"FM",Vector3(1.922,-.226,.216),.248,Color("ffd99f"),false)
	sign_lamp(g,frame*Vector3(0,-.18,.61),Color("9c89dc"),1.45,8.1,4.8)

static func _counter_blade(g: Set, wall: Vector3, name: String, caption: String, paint: String, trim: String,
		ink: Color) -> void:
	var frame := _bracket(g,wall,.97,Vector2(.24,.56),-.27,.09)
	_box(g,frame,"iron",Vector3.ZERO,Vector3(1.08,1.94,.183))
	_box(g,frame,paint,Vector3(0,.045,.099),Vector3(.964,1.72,.046))
	_box(g,frame,"black",Vector3(0,-.779,.129),Vector3(.962,.266,.034))
	_box(g,frame,trim,Vector3(0,.884,.111),Vector3(.89,.065,.105))
	_headline(g,frame,name[0],Vector3(.009,.482,.131),.57,ink)
	_headline(g,frame,name[1],Vector3(.009,-.132,.131),.57,ink)
	_print(g,frame,caption,Vector3(0,-.782,.152),.145,Color("ede0c0"),false)

static func _fish_market(g: Set, wall: Vector3) -> void:
	var frame := _bracket(g,wall,.93,Vector2(.78,.48),-.44)
	var face := frame.basis*Basis(Vector3.RIGHT,PI*.5)
	g.piece(g.drum_mesh,"iron",frame.origin,Vector3(2.86,.24,1.94),face)
	g.piece(g.drum_mesh,"signal_blue",frame*Vector3(0,0,.128),Vector3(2.68,.047,1.77),face)
	g.ellipse("sign_ice",frame*Vector3(0,0,.168),frame.basis.x*1.23,frame.basis.y*.802,.041)
	var fish := frame.translated_local(Vector3(0,.255,.043))
	_trace(g,fish,"neon_jade",[Vector2(-.741,-.030),Vector2(-.572,.205),Vector2(-.268,.319),Vector2(.110,.290),
		Vector2(.453,.073),Vector2(.770,.251),Vector2(.729,-.222),Vector2(.445,-.086),Vector2(.110,-.245),
		Vector2(-.268,-.286),Vector2(-.572,-.194),Vector2(-.741,-.030)],.043)
	_box(g,fish,"sign_ivory",Vector3(-.465,.082,.154),Vector3(.072,.072,.064))
	_headline(g,frame,"港口鮮魚",Vector3(.009,-.374,.158),.437,Color("f7e4b8"))
	sign_lamp(g,frame*Vector3(0,-.14,.46),Color("64d9cb"),1.28,10.8,9.5)

static func _cinema_blade(g: Set, wall: Vector3) -> void:
	var frame := _bracket(g,wall,1.15,Vector2(.42,.87),-.42,.17)
	_box(g,frame,"iron",Vector3(.095,0,0),Vector3(1.75,2.71,.25))
	_box(g,frame,"wine_enamel",Vector3(.082,.052,.127),Vector3(1.62,2.52,.049))
	_box(g,frame,"warm_opal",Vector3(.082,.671,.173),Vector3(1.49,.99,.063))
	_box(g,frame,"signal_blue",Vector3(.082,-1.028,.159),Vector3(1.48,.30,.050))
	var waves := frame.translated_local(Vector3(.047,.664,.064))
	_trace(g,waves,"wine_enamel",[Vector2(-.532,-.248),Vector2(-.08,-.248),Vector2(-.08,.227),
		Vector2(-.532,.227),Vector2(-.532,-.248)],.059)
	_trace(g,waves,"wine_enamel",[Vector2(-.083,-.14),Vector2(.399,-.31),Vector2(.399,.302),
		Vector2(-.083,.164)],.054)
	for rail in 3:
		_box(g,frame,"sign_copper",Vector3(-.826,.65-float(rail)*.55,.050),Vector3(.11,.34,.195))
	_headline(g,frame,"光斑",Vector3(.085,-.130,.159),.481,Color("ffe3bd"))
	_headline(g,frame,"影院",Vector3(.085,-.636,.159),.481,Color("ffe3bd"))
	_print(g,frame,"CINEMA",Vector3(.080,-1.021,.189),.168,Color("e3cab1"),false)
	sign_lamp(g,frame*Vector3(0,.08,.47),Color("f27a64"),1.38,10.4,11.0)

static func _record_shop(g: Set, wall: Vector3) -> void:
	var frame := _bracket(g,wall,1.06,Vector2(1.08,.31),-.43)
	var face := frame.basis*Basis(Vector3.RIGHT,PI*.5)
	_box(g,frame,"iron",Vector3(.49,0,0),Vector3(3.25,1.43,.212))
	_box(g,frame,"indigo",Vector3(.59,0,.105),Vector3(2.96,1.30,.055))
	var disc := frame*Vector3(-1.261,0,.118)
	g.piece(g.drum_mesh,"black",disc,Vector3(1.64,.201,1.64),face)
	for ring: float in [.69,.525]:
		g.ellipse("sign_violet",disc+frame.basis.z*.107,frame.basis.x*ring,frame.basis.y*ring,.032)
	g.piece(g.drum_mesh,"warm_opal",disc+frame.basis.z*.119,Vector3(.48,.048,.48),face)
	g.piece(g.drum_mesh,"black",disc+frame.basis.z*.15,Vector3(.10,.036,.10),face)
	_headline(g,frame,"潮汐唱片",Vector3(.653,.150,.146),.487,Color("ffe9da"))
	_print(g,frame,"TIDE RECORDS",Vector3(.660,-.335,.148),.184,Color("c7c9ec"),false)
	sign_lamp(g,frame*Vector3(-.22,-.17,.53),Color("b79fea"),1.31,8.9,8.0)

static func _tube_word(g: Set, wall: Vector3, word: String, finish: String, wash: Color, gauge_height: float,
		reach := .30) -> void:
	var width := .91*gauge_height*float(word.length())
	var frame := _bracket(g,wall,reach,Vector2(width*.36,.24),-.18)
	for side: float in [-1.0,1.0]:
		_box(g,frame,"iron",Vector3(0,side*gauge_height*.37,-.034),Vector3(width+.30,.075,.10))
	for index in word.length():
		var at := Vector3((float(index)-float(word.length()-1)*.5)*gauge_height*.91,0,0)
		var letter := frame.translated_local(at)
		var glyph: Array = TUBE_LETTERS[word[index]]
		_box(g,letter,"painted_rail",Vector3(0,0,-.03),Vector3(.053,gauge_height*.90,.076))
		for path: Array in glyph:
			var scaled: Array[Vector2] = []
			for point: Vector2 in path:
				scaled.append((point-Vector2(.41,.51))*gauge_height)
			_trace(g,letter,finish,scaled,.056)
	for underline in 2:
		var y := -.51*gauge_height-float(underline)*.095
		var span := width*(.49-float(underline)*.09)
		_trace(g,frame,finish,[Vector2(-span,y),Vector2(span,y)],.038)
	sign_lamp(g,frame.origin+Vector3(0,-.22,.86),wash,2.52,12.0,9.0)

static func _marquee(g: Set, wall: Vector3, name: String, caption: String, width: float, paint: String, tube: String) -> void:
	var frame := _bracket(g,wall,.37,Vector2(width*.31,.24))
	var emblem := frame.translated_local(Vector3(-width*.36,0,0))
	_box(g,frame,"iron",Vector3.ZERO,Vector3(width,1.08,.26))
	_box(g,frame,paint,Vector3(0,0,.122),Vector3(width-.15,.94,.055))
	_trim(g,frame,tube,Vector2(width-.19,.93),.039)
	_box(g,frame,"brass",Vector3(-width*.23,0,.154),Vector3(.041,.66,.033))
	g.ellipse(tube,emblem*Vector3(0,.02,.166),emblem.basis.x*.292,emblem.basis.y*.292,.036)
	_trace(g,emblem,tube,[Vector2(-.15,-.044),Vector2(-.09,-.13),Vector2(.09,-.13),Vector2(.16,-.044),
		Vector2(-.15,-.044)],.034)
	_trace(g,emblem,tube,[Vector2(-.055,.012),Vector2(-.080,.075),Vector2(-.043,.149)],.026)
	_trace(g,emblem,tube,[Vector2(.056,.012),Vector2(.033,.075),Vector2(.070,.149)],.026)
	var sign_seed := absi(name.hash() * 31 + caption.hash())
	STREET_SIGNS.place_face(g,frame,Vector3(width*.11,0,.156),Vector2(width*.65,.84),"s",sign_seed)
	var tint := Color("7fdcc4") if tube=="neon_jade" else Color("f4ab79")
	sign_lamp(g,frame.origin+Vector3(0,-.29,.84),tint,1.97,10.6,9.0)

static func _printed_blade(g: Set, wall: Vector3, name: String, caption: String, paint: String, diffuser: String) -> void:
	var height := 2.74
	var frame := _bracket(g,wall,.60,Vector2(.19,.86),-.31)
	_box(g,frame,"iron",Vector3.ZERO,Vector3(1.02,height,.26))
	_box(g,frame,diffuser,Vector3(0,0,.126),Vector3(.86,height-.12,.043))
	_box(g,frame,paint,Vector3(0,1.10,.155),Vector3(.85,.40,.033))
	_box(g,frame,paint,Vector3(0,-1.11,.155),Vector3(.85,.36,.033))
	_trace(g,frame.translated_local(Vector3.BACK*.042),diffuser,[Vector2(-.24,1.08),Vector2(-.125,1.18),Vector2(0,1.08),
		Vector2(.125,1.18),Vector2(.24,1.08)],.041)
	var sign_seed := absi(name.hash() * 37 + caption.hash())
	STREET_SIGNS.place_face(g,frame,Vector3(0,0,.156),Vector2(.82,1.82),"v",sign_seed)
	_print(g,frame,caption,Vector3(0,-1.11,.179),.157,Color("ffebc3"),false,"chakra",4)
	var tint := Color("9cddd8") if diffuser=="sign_ice" else Color("efbd92")
	g.lamp(frame.origin+Vector3(0,0,.68),tint,1.57,4.05)

static func _coin_blade(g: Set, wall: Vector3, word: String, enamel: String, tube: String, diameter: float) -> void:
	var height := float(word.length())*(diameter+.075)
	var frame := _bracket(g,wall,.54,Vector2(.17,height*.35),-.30)
	var discs := frame.basis*Basis(Vector3.RIGHT,PI*.5)
	_box(g,frame,"painted_rail",Vector3(0,0,-.025),Vector3(.20,height+.25,.17))
	var ink := Color("ffe4b8") if tube=="neon_amber" else Color("f8e9ff")
	for i in word.length():
		var center := Vector3(0,height*.5-(float(i)+.5)*(diameter+.075),.055)
		g.piece(g.drum_mesh,"iron",frame*center,Vector3(diameter+.058,.17,diameter+.058),discs)
		g.piece(g.drum_mesh,enamel,frame*(center+Vector3(0,0,.094)),Vector3(diameter,.034,diameter),discs)
		var rim := diameter*.463
		g.ellipse(tube,frame*(center+Vector3(0,0,.13)),frame.basis.x*rim,frame.basis.y*rim,.043)
		_print(g,frame,word[i],center+Vector3(0,0,.146),diameter*.74,ink)
	var tint := Color("ba91f0") if tube=="sign_violet" else Color("f5b976")
	sign_lamp(g,frame.origin+Vector3(0,-.24,.90),tint,1.92,9.4,7.5)

static func _enamel(g: Set, wall: Vector3, title: String, caption: String, width: float, paint: String, highlight: Color) -> void:
	var frame := _bracket(g,wall,.33,Vector2(width*.36,.22))
	_box(g,frame,"iron",Vector3.ZERO,Vector3(width,1.13,.20))
	_box(g,frame,paint,Vector3(0,0,.10),Vector3(width-.12,1.02,.048))
	_trim(g,frame,"brass",Vector2(width-.21,.89),.029)
	var sign_seed := absi(title.hash() * 41 + caption.hash())
	STREET_SIGNS.place_face(g,frame,Vector3(0,0,.134),Vector2(width-.18,.94),"h",sign_seed)
	for side: float in [-1.0,1.0]:
		_box(g,frame,"tube_gold",Vector3(width*.29*side,.645,.19),Vector3(.32,.072,.12))
	g.lamp(frame.origin+Vector3(0,.76,.80),highlight,1.23,4.2)

static func _broadcast_panel(g: Set, wall: Vector3, title: String, dial: String, tube: String) -> void:
	var frame := _bracket(g,wall,.43,Vector2(1.63,.49))
	_box(g,frame,"iron",Vector3.ZERO,Vector3(4.65,1.59,.29))
	_box(g,frame,"black",Vector3(0,0,.128),Vector3(4.46,1.44,.045))
	_box(g,frame,"indigo",Vector3(-1.48,0,.159),Vector3(1.22,1.34,.026))
	_print(g,frame,title,Vector3(.64,.37,.172),.44,Color("eddec1"),true,"potta",4)
	_print(g,frame,dial+" FM",Vector3(.64,-.226,.175),.58,Color("fdf1e5"),false,"bungee",5)
	for i in 7:
		var amplitude := .15+.48*sin(float(i+1)*PI/8.0)
		var bar := Vector3(-1.98+float(i)*.167,0,.196)
		_box(g,frame,tube,bar,Vector3(.071,amplitude,.035))
	_box(g,frame,tube,Vector3(.63,-.638,.178),Vector3(2.83,.039,.051))
	g.lamp(frame.origin+Vector3(0,-.21,.94),Color("c5a6d5") if tube=="sign_violet" else Color("eac48b"),1.84,4.8)

static func _clinic(g: Set, wall: Vector3) -> void:
	var frame := _bracket(g,wall,.38,Vector2(.80,.28),-.32)
	_box(g,frame,"iron",Vector3.ZERO,Vector3(3.53,1.15,.23))
	_box(g,frame,"sign_ice",Vector3(0,0,.119),Vector3(3.37,.97,.045))
	_box(g,frame,"teal",Vector3(-1.04,0,.151),Vector3(.67,.24,.048))
	_box(g,frame,"teal",Vector3(-1.04,0,.153),Vector3(.24,.69,.048))
	_print(g,frame,"診療所",Vector3(.52,.14,.168),.54,Color("244c46"),true,"dela",3)
	_print(g,frame,"NIGHT CLINIC",Vector3(.54,-.264,.170),.176,Color("244c46"),false,"chakra")
	g.lamp(frame.origin+Vector3(0,-.28,.62),Color("c5ece1"),1.43,4.1)

static func _clock_sign(g: Set, wall: Vector3) -> void:
	var frame := _bracket(g,wall,.33,Vector2(1.21,.16))
	var dial := frame.translated_local(Vector3(-1.16,0,.13))
	var face := dial.basis*Basis(Vector3.RIGHT,PI*.5)
	_box(g,frame,"painted_rail",Vector3(.11,0,-.012),Vector3(3.63,.93,.24))
	g.piece(g.drum_mesh,"brass",dial.origin,Vector3(1.25,.22,1.25),face)
	g.piece(g.drum_mesh,"sign_ivory",dial*Vector3(0,0,.123),Vector3(1.08,.038,1.08),face)
	var hands := dial.translated_local(Vector3(0,0,.007))
	for i in 12:
		var direction := Vector2.from_angle(float(i)*TAU/12.0)
		_trace(g,hands,"painted_rail",[direction*.456,direction*.509],.033)
	_trace(g,hands,"painted_rail",[Vector2(-.23,.17),Vector2.ZERO,Vector2(-.29,-.24)],.040)
	_print(g,frame,"舊港鐘錶",Vector3(.58,.12,.125),.44,Color("ffdcad"),true,"yujiboku",4)
	_print(g,frame,"CLOCKWORK",Vector3(.58,-.238,.128),.192,Color("eed7aa"),false,"bungee",3)
	g.lamp(frame.origin+Vector3(-.91,-.12,.87),Color("f2c699"),1.30,3.9)

static func _fabric_shop(g: Set, wall: Vector3) -> void:
	var pole := wall+Vector3(0,.55,.41)
	g.rod("iron",pole-Vector3.RIGHT*1.10,pole+Vector3.RIGHT*1.10,.064)
	for side: float in [-1.0,1.0]:
		var mount := wall+Vector3(side*.94,.55,0)
		g.rod("painted_rail",mount,pole+Vector3.RIGHT*side*.94,.053)
	var words := "夜そば"
	for i in words.length():
		var cloth := Transform3D(Basis(Vector3.RIGHT,-.38)*Basis(Vector3.BACK,float(i-1)*.04),
			pole+Vector3(float(i-1)*.66,-.44,.119))
		var dye := "indigo" if i!=1 else "oxblood"
		_box(g,cloth,dye,Vector3.ZERO,Vector3(.618,.87-float(i%2)*.06,.032))
		_box(g,cloth,"brass",Vector3(0,-.333,.021),Vector3(.56,.023,.029))
		_print(g,cloth,words[i],Vector3(0,.045,.028),.49,Color("ffecd3"),true,"yujiboku",4)
	g.lamp(pole+Vector3(0,.24,.32),Color("ffaa72"),1.38,3.6)

static func _roof_board(g: Set, base: Vector3, title: String, caption: String, paint: String, ink: Color, width: float) -> void:
	var frame := Transform3D(Basis(Vector3.RIGHT,-.57),base+Vector3.UP*.88)
	for side: float in [-1.0,1.0]:
		var foot := base+Vector3.RIGHT*width*.338*side
		g.rod("iron",foot,foot+Vector3.UP*1.03,.092)
		g.rod("painted_rail",foot+Vector3.BACK*.50,foot+Vector3.UP*.83,.080)
	_box(g,frame,"iron",Vector3.ZERO,Vector3(width,1.14,.17))
	_box(g,frame,paint,Vector3(0,0,.082),Vector3(width-.12,1.04,.060))
	_box(g,frame,"brass",Vector3(0,-.454,.124),Vector3(width-.14,.033,.028))
	_box(g,frame,"sign_ivory",Vector3(-width*.29,.34,.162),Vector3(.43,.078,.079))
	var sign_seed := absi(title.hash() * 43 + caption.hash())
	STREET_SIGNS.place_face(g,frame,Vector3(0,0,.118),Vector2(width-.18,.96),"h",sign_seed)
