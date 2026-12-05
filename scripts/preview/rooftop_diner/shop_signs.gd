extends RefCounted
## Rooftop shop signs are built in the same batches as their walls and fixtures.

const Set := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const DINER_PANEL_SHADER := preload("res://scripts/levels/chapter_01/air_chase/chase_signboard_panel.gdshader")
const DINER_SIGNS_ATLAS := preload("res://art/chapter18_air_chase/rooftop_diner_signs_atlas.png")
const DINER_SIGN_RECTS := [
	Rect2(32.0, 32.0, 768.0, 384.0),
	Rect2(832.0, 32.0, 512.0, 768.0),
	Rect2(1376.0, 32.0, 512.0, 1024.0),
	Rect2(32.0, 448.0, 512.0, 768.0),
	Rect2(32.0, 1248.0, 1024.0, 256.0),
	Rect2(32.0, 1536.0, 1024.0, 256.0),
	Rect2(1088.0, 1248.0, 896.0, 256.0),
	Rect2(1088.0, 1536.0, 512.0, 384.0),
	Rect2(32.0, 1824.0, 1024.0, 192.0),
	Rect2(1632.0, 1536.0, 384.0, 160.0),
]
const DINER_SIGN_BACKLIGHTS := [1.05, 0.92, 0.95, 0.92, 1.08, 1.08, 1.04, 0.90, 1.24, 1.32]

const SALOON_ART_ATLAS := preload("res://art/chapter18_air_chase/saloon_wall_art_atlas.png")
const SALOON_ART_RECTS := [
	Rect2(32.0, 32.0, 1280.0, 640.0),
	Rect2(1344.0, 32.0, 640.0, 640.0),
	Rect2(32.0, 1376.0, 640.0, 640.0),
	Rect2(32.0, 704.0, 512.0, 640.0),
	Rect2(576.0, 704.0, 512.0, 640.0),
	Rect2(1120.0, 704.0, 512.0, 640.0),
	Rect2(704.0, 1376.0, 512.0, 256.0),
	Rect2(704.0, 1664.0, 512.0, 256.0),
]
const SALOON_ART_BACKLIGHTS := [1.14, 0.44, 0.44, 0.40, 0.40, 0.40, 0.36, 0.36]

static func add_saloon_art_finishes(g: Set) -> void:
	if g.surfaces.has("saloon_art_0"):
		return
	for i in SALOON_ART_RECTS.size():
		var px: Rect2 = SALOON_ART_RECTS[i]
		var mat := ShaderMaterial.new()
		mat.shader = DINER_PANEL_SHADER
		mat.set_shader_parameter(&"sign_atlas", SALOON_ART_ATLAS)
		mat.set_shader_parameter(&"region_rect", Vector4(px.position.x / 2048.0, px.position.y / 2048.0, px.size.x / 2048.0, px.size.y / 2048.0))
		mat.set_shader_parameter(&"backlight", SALOON_ART_BACKLIGHTS[i])
		mat.set_shader_parameter(&"phase_offset", float(i) * 0.83 + 1.2)
		mat.set_shader_parameter(&"tube_bands", 2.0 if i == 0 else 1.0)
		mat.set_shader_parameter(&"vertical_tubes", false)
		g.surfaces["saloon_art_%d" % i] = mat

static func place_saloon_art(g: Set, index: int, at: Vector3, size: Vector2, turn := Basis.IDENTITY) -> void:
	add_saloon_art_finishes(g)
	g.piece(g.pane_mesh, "saloon_art_%d" % clampi(index, 0, SALOON_ART_RECTS.size() - 1), at, Vector3(size.x, size.y, 1.0), turn)

static func add_diner_finishes(g: Set) -> void:
	if g.surfaces.has("diner_sign_0"):
		return
	for i in DINER_SIGN_RECTS.size():
		var px: Rect2 = DINER_SIGN_RECTS[i]
		var mat := ShaderMaterial.new()
		mat.shader = DINER_PANEL_SHADER
		mat.set_shader_parameter(&"sign_atlas", DINER_SIGNS_ATLAS)
		mat.set_shader_parameter(&"region_rect", Vector4(px.position.x / 2048.0, px.position.y / 2048.0, px.size.x / 2048.0, px.size.y / 2048.0))
		mat.set_shader_parameter(&"backlight", DINER_SIGN_BACKLIGHTS[i])
		mat.set_shader_parameter(&"phase_offset", float(i) * 0.71 + 0.4)
		mat.set_shader_parameter(&"tube_bands", 2.0)
		mat.set_shader_parameter(&"vertical_tubes", i in [1, 2, 3])
		g.surfaces["diner_sign_%d" % i] = mat

static func place_diner_face(g: Set, index: int, at: Vector3, size: Vector2, turn := Basis.IDENTITY) -> void:
	add_diner_finishes(g)
	g.piece(g.pane_mesh, "diner_sign_%d" % clampi(index, 0, DINER_SIGN_RECTS.size() - 1), at, Vector3(size.x, size.y, 1.0), turn)

static func _caption(g: Set, text: String, mount: Transform3D, height: float, ink: Color, serif := false,
		font_key := "", outline_px := 0) -> Label3D:
	var resolved_key := font_key if font_key != "" else ("yujiboku" if serif else "chakra")
	var letters := g.lettering(text,mount.origin,height,ink,0.0,serif,resolved_key,outline_px)
	letters.basis = mount.basis
	return letters

static func _tube(g: Set, finish: String, mount: Transform3D, path: PackedVector2Array, gauge: float) -> void:
	for i in range(1,path.size()):
		var a := path[i-1]
		var b := path[i]
		g.rod(finish,mount*Vector3(a.x,a.y,0),mount*Vector3(b.x,b.y,0),gauge)

static func diner_title(g: Set, mount: Vector3) -> void:
	place_diner_face(g, 8, mount - Vector3(0.025, 0.0, 0.020), Vector2(4.56, 0.65))
	var face := Transform3D(Basis.IDENTITY, mount)
	# 3D glowing Saturn orbital ring + thick Showa marquee perimeter rails & bulbs (all drum_mesh on "neon_title" > 40 instances).
	g.ellipse("neon_title", mount + Vector3(-1.815, 0.0, 0.008), Vector3(0.32, 0.095, 0.0), Vector3(-0.02, 0.055, 0.0), 0.026)
	var half_w := 2.26
	var half_h := 0.305
	_tube(g, "neon_title", face.translated_local(Vector3(-0.025, 0.0, 0.0)), PackedVector2Array([
		Vector2(-half_w, -half_h), Vector2(half_w, -half_h), Vector2(half_w, half_h), Vector2(-half_w, half_h), Vector2(-half_w, -half_h)
	]), 0.028)
	for i in 12:
		var bx := -2.06 + float(i) * 0.37
		for sy: float in [-1.0, 1.0]:
			g.drum("neon_title", mount + Vector3(bx - 0.025, sy * 0.335, 0.012), Vector3(0.055, 0.024, 0.055))

static func diner_open(g: Set, at: Vector3) -> void:
	var face := Transform3D(Basis.IDENTITY, at)
	g.box("open_housing", at - Vector3.BACK * 0.139, Vector3(1.55, 0.605, 0.244))
	for y: float in [-0.265, 0.265]:
		g.box("brass", at + Vector3(0, y, -0.019), Vector3(1.45, 0.022, 0.026))
	place_diner_face(g, 9, at - Vector3.BACK * 0.002, Vector2(1.42, 0.49))
	_tube(g, "open_neon", face.translated_local(Vector3(0, 0, 0.012)), PackedVector2Array([
		Vector2(-0.69, -0.235), Vector2(0.69, -0.235), Vector2(0.69, 0.235), Vector2(-0.69, 0.235), Vector2(-0.69, -0.235)
	]), 0.032)

static func tea_seal(g: Set, wall: Vector3) -> void:
	var pivot := wall+Vector3(-0.30,0.0,0.66)
	var face := Transform3D(Basis(Vector3.UP,-0.33)*Basis(Vector3.RIGHT,-0.40),pivot-Vector3.UP*0.87)
	var coin := face.basis*Basis(Vector3.RIGHT,PI*0.5)
	g.rod("painted_rail",wall,pivot,0.073)
	g.rod("iron",wall-Vector3.UP*0.38,pivot,0.043)
	g.rod("brass",pivot-face.basis.x*0.33,pivot+face.basis.x*0.33,0.046)
	for side: float in [-1.0,1.0]:
		g.rod("iron",pivot+face.basis.x*0.28*side,face*Vector3(0.28*side,0.53,0),0.029)
	g.piece(g.drum_mesh,"brass",face.origin,Vector3(1.31,0.115,1.31),coin)
	g.piece(g.drum_mesh,"opal",face*Vector3(0,0,0.055),Vector3(1.23,0.045,1.23),coin)
	g.ellipse("teal",face*Vector3(0,0,0.084),face.basis.x*0.545,face.basis.y*0.545,0.021)
	_caption(g,"茶",face.translated_local(Vector3(-0.019,0.033,0.097)),0.84,Color("1e3c30"),true,"yujiboku",4).name = "TeaSealLetter"
	_caption(g,"雲   記",face.translated_local(Vector3(0,-0.35,0.098)),0.149,Color("8c3024"),true,"yujiboku",2)

static func noodle_lantern(g: Set, wall: Vector3) -> void:
	var hook := wall+Vector3(-0.96,0,0.04)
	g.rod("painted_rail",wall,hook,0.079)
	g.rod("iron",wall-Vector3.UP*0.32,hook+Vector3.RIGHT*0.17,0.041)
	var p := hook-Vector3.UP*0.97
	g.rod("brass",hook,p+Vector3.UP*0.65,0.034)
	g.globe("lantern_paper",p,Vector3(0.94,1.32,0.94))
	for side: float in [-1.0,1.0]:
		g.drum("darkwood",p+Vector3.UP*0.604*side,Vector3(0.43,0.105,0.43))
		g.drum("brass",p+Vector3.UP*0.655*side,Vector3(0.33,0.035,0.33))
	g.rod("brass",p-Vector3.UP*0.66,p-Vector3.UP*0.83,0.026)
	for i in 5:
		var end := p+Vector3((i-2)*0.037,-1.036+0.018*abs(i-2),0.015*(i%2))
		g.rod("oxblood",p+Vector3(0,-0.80,0),end,0.032)
	g.lamp(p+Vector3(-0.29,0.19,0.32),Color("ff6b43"),1.95,3.35)

static func laundry(g: Set, shop: Vector3) -> void:
	# A bent-tube hanger on a projecting arm, over three separately hung dyed cloths.
	var corner := shop+Vector3(-2.32,2.45,-1.09)
	var face := Transform3D(Basis(Vector3.UP,-0.35)*Basis(Vector3.RIGHT,-0.60),corner+Vector3(0.66,0.77,-0.84))
	var pin := face*Vector3(0,0.08,-0.07)
	g.rod("painted_rail",corner+Vector3.UP*0.22,pin,0.062)
	g.rod("iron",corner-Vector3.UP*0.23,pin,0.042)
	_tube(g,"neon_cherry",face,PackedVector2Array([Vector2(-0.115,0.20),Vector2(-0.105,0.30),Vector2(-0.03,0.35),
		Vector2(0.059,0.33),Vector2(0.087,0.25),Vector2(0.012,0.13),Vector2(0,0.065),
		Vector2(0.67,-0.243),Vector2(0.70,-0.318),Vector2(0.63,-0.37),Vector2(-0.63,-0.37),
		Vector2(-0.70,-0.319),Vector2(-0.67,-0.243),Vector2(-0.027,0.06)]),0.046)
	# The curtains wrap the west corner. Their entire drop clears the overhanging roof.
	var pole := corner+Vector3(-0.86,-0.09,-1.08)
	var rail_axis := Basis(Vector3.UP,-1.04).x
	g.rod("brass",pole-rail_axis*1.00,pole+rail_axis*1.00,0.049)
	for side: float in [-1.0,1.0]:
		var lug := pole+rail_axis*0.87*side
		g.rod("iron",corner+Vector3(0.54+side*0.48,0.01,0.19),lug,0.036)
	var characters := ["合","興","洗"]
	for i in 3:
		var height := 0.68+0.10*(i%2)
		var cloth := Transform3D(Basis(Vector3.UP,-1.04)*Basis(Vector3.RIGHT,-0.53+0.05*i)*Basis(Vector3.BACK,0.018*(i-1)),
			pole+rail_axis*(0.62*(i-1))-Vector3.UP*height*0.52)
		g.piece(g.box_mesh,"indigo",cloth.origin,Vector3(0.59,height,0.035),cloth.basis)
		g.piece(g.box_mesh,"cream",cloth*Vector3(0,-height*0.37,0.021),Vector3(0.56,0.019,0.008),cloth.basis)
		var print_letter := _caption(g,characters[i],cloth.translated_local(Vector3(0,0.031,0.024)),0.48,Color("f0e6c8"),true,"potta",4)
		print_letter.name = "LaundryCurtain%d" % (i+1)
	g.lamp(pole+Vector3(-0.46,0.40,0.27),Color("f1cec4"),1.20,2.1)

static func guesthouse(g: Set, wall: Vector3) -> void:
	# Stepped prewar enamel blade with a replaceable vacancy tab and a single hooded lamp.
	var arm := wall+Vector3(-0.86,0,0)
	var face := Transform3D(Basis(Vector3.UP,-0.48)*Basis(Vector3.RIGHT,-0.27),arm-Vector3.UP*0.91)
	g.rod("painted_rail",wall,arm,0.072)
	g.rod("iron",wall-Vector3.UP*0.37,arm,0.039)
	g.piece(g.box_mesh,"oxblood",face.origin,Vector3(0.67,1.65,0.13),face.basis)
	g.piece(g.box_mesh,"cream",face*Vector3(-0.015,0.035,0.075),Vector3(0.53,1.42,0.035),face.basis)
	for i in 3:
		g.piece(g.box_mesh,"brass",face*Vector3(0.27+i*0.065,0.13-i*0.12,0),Vector3(0.075,1.18-i*0.25,0.10),face.basis)
	_caption(g,"旅\n社",face.translated_local(Vector3(-0.013,0.03,0.10)),0.47,Color("4e1f23"),true,"yujiboku",4).name = "GuesthouseBladeLetter"
	var tab := face.translated_local(Vector3(-0.12,-0.96,0.042))
	g.piece(g.box_mesh,"teal",tab.origin,Vector3(0.80,0.22,0.066),tab.basis)
	_caption(g,"R O O M S",tab.translated_local(Vector3(0,0,0.039)),0.14,Color("e9d8af"),false,"chakra",2)
	g.piece(g.shade_mesh,"iron",face*Vector3(0,0.82,0.19),Vector3(0.33,0.15,0.26))
	g.globe("tube_gold",face*Vector3(0,0.746,0.19),Vector3(0.23,0.035,0.16))

static func transit_arrow(g: Set, wall: Vector3) -> void:
	var face := Transform3D(Basis(Vector3.RIGHT,-0.43),wall+Vector3(0,-0.31,0.43))
	for side: float in [-1.0,1.0]:
		var end := face*Vector3(0.69*side,0.10,-0.075)
		g.rod("iron",wall+Vector3(0.69*side,0.11,0),end,0.054)
	g.piece(g.box_mesh,"iron",face.origin,Vector3(1.97,0.49,0.125),face.basis)
	g.piece(g.box_mesh,"slate",face*Vector3(0,0,0.065),Vector3(1.90,0.43,0.025),face.basis)
	place_diner_face(g,6,face*Vector3(0,0,0.082),Vector2(1.88,0.41),face.basis)
	_tube(g,"neon_amber",face.translated_local(Vector3(0.56,0,0.098)),PackedVector2Array([
		Vector2(-0.15,0),Vector2(0.14,0),Vector2(0.013,0.107)]),0.030)
	_tube(g,"neon_amber",face.translated_local(Vector3(0.56,0,0.098)),PackedVector2Array([
		Vector2(0.14,0),Vector2(0.013,-0.107)]),0.030)
