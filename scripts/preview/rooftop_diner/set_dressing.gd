extends RefCounted

const OPTICS := preload("res://scripts/dream/office_light_optics.gd")
## Static pieces share a mesh and a draw batch per finish. Furniture hit boxes remain independent.

const CONCRETE := preload("res://art/Dream/CC0/PolyHavenResearch/concrete_floor_worn_001_Diffuse.res")
const PLASTER := preload("res://art/Dream/CC0/PolyHavenResearch/plastered_wall_05_Diffuse.res")
const CONCRETE_NORMAL := preload("res://art/Dream/CC0/PolyHavenResearch/concrete_floor_worn_001_nor_gl.res")
const CONCRETE_ROUGH := preload("res://art/Dream/CC0/PolyHavenResearch/concrete_floor_worn_001_Rough.res")
const PLASTER_NORMAL := preload("res://art/Dream/CC0/PolyHavenResearch/plastered_wall_05_nor_gl.res")
const PLASTER_ROUGH := preload("res://art/Dream/CC0/PolyHavenResearch/plastered_wall_05_Rough.res")
const WALNUT := preload("res://art/Dream/ReceptionLobby/walnut_veneer/albedo.jpg")
const WALNUT_NORMAL := preload("res://art/Dream/ReceptionLobby/walnut_veneer/normal.jpg")
const IRON := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_BaseColor.png")
const IRON_NORMAL := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Normal.png")
const TILES := preload("res://shaders/preview/rooftop_diner_tile.gdshader")
const DECK := preload("res://shaders/preview/rooftop_diner_deck.gdshader")
const CAST_WALL := preload("res://shaders/preview/rooftop_diner_wall.gdshader")
const SIGN_FONT := preload("res://assets/fonts/noto_serif_sc/NotoSerifSC-Variable.ttf")
const SIGN_FONTS := {
	"dela": preload("res://assets/fonts/signage/DelaGothicOne-Regular.ttf"),
	"yujiboku": preload("res://assets/fonts/signage/YujiBoku-Regular.ttf"),
	"potta": preload("res://assets/fonts/signage/PottaOne-Regular.ttf"),
	"dotgothic": preload("res://assets/fonts/signage/DotGothic16-Regular.ttf"),
	"bungee": preload("res://assets/fonts/signage/Bungee-Regular.ttf"),
	"chakra": preload("res://assets/fonts/signage/ChakraPetch-Bold.ttf"),
}
static var _sign_font_cache: Dictionary = {}
const BUILDER := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const STORAGE_WALL := preload("res://scripts/levels/prologue/level_01/maintenance_geometry.gd")
const WINDOW_ROOM := preload("res://shaders/preview/rooftop_room_window.gdshader")
enum { CASEMENT, DOUBLE_WINDOW, NARROW_WINDOW }

var root: Node3D
var surfaces: Dictionary
var batches := {}
var box_mesh := BoxMesh.new()
var drum_mesh := CylinderMesh.new()
var shade_mesh := CylinderMesh.new()
var globe_mesh := SphereMesh.new()
var pane_mesh := QuadMesh.new()
var cushion_profiles := {}
var ground: StaticBody3D

static func finishes() -> Dictionary:
	var palette := {}
	var colors := {
		"tar":"22242c", "iron":"57606a", "chrome":"bfbbc0", "brass":"be915c",
		"plaster":"ac8170", "wood":"ba8a60", "darkwood":"81533f",
		"cream":"d8c69f", "ivory":"e4decd", "oxblood":"6d2229", "vinyl":"a1433c",
		"coral":"d15a4a", "teal":"346461", "glass":"36545a", "slate":"35424a", "indigo":"495b83",
		"bottle":"455e43", "amber":"945937", "leaf":"536f53", "paper":"cabc95",
		"crust":"ba7947", "bun":"d49b58", "patty":"593626", "yolk":"eab248", "sorbet":"c88184",
		"black":"191d23", "ceiling":"9b927e", "laminate":"ae8860",
		"tube_red":"ff6247", "tube_gold":"ffd18a",
		"tube_mint":"84e5d3", "window":"93aaae", "table_light":"ffbe79"
	}
	for key: String in colors:
		var mat := StandardMaterial3D.new()
		mat.resource_name = key
		mat.albedo_color = Color(colors[key])
		mat.roughness = 0.83
		mat.metallic_specular = 0.19
		if key in ["wood", "darkwood", "plaster", "iron", "ceiling", "laminate"]:
			mat.albedo_texture = {"wood":WALNUT, "darkwood":WALNUT, "plaster":PLASTER, "iron":IRON, "ceiling":PLASTER, "laminate":WALNUT}[key]
			mat.normal_enabled = true
			mat.normal_texture = {"wood":WALNUT_NORMAL, "darkwood":WALNUT_NORMAL, "plaster":PLASTER_NORMAL,
				"iron":IRON_NORMAL, "ceiling":PLASTER_NORMAL, "laminate":WALNUT_NORMAL}[key]
			mat.normal_scale = 0.48
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3.ONE * (0.25 if key=="plaster" else 0.55)
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
			if key == "iron":
				mat.metallic = 0.62
				mat.roughness = 0.44
				mat.roughness_texture = preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Roughness.png")
				mat.metallic_specular = 0.54
			elif key in ["wood", "darkwood", "laminate"]:
				mat.roughness = 0.58
				mat.roughness_texture = preload("res://art/Dream/ReceptionLobby/walnut_veneer/roughness.jpg")
				mat.metallic_specular = 0.30
		elif key in ["chrome", "brass"]:
			mat.normal_enabled = true
			mat.normal_texture = IRON_NORMAL
			mat.normal_scale = 0.34
			mat.roughness_texture = preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Roughness.png")
			mat.roughness = 0.24 if key == "chrome" else 0.44
			mat.metallic = 0.78 if key == "chrome" else 0.36
			mat.metallic_specular = 0.66 if key == "chrome" else 0.56
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3.ONE * 0.72
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
		elif key in ["glass", "bottle", "amber"]:
			mat.roughness = 0.10 if key == "glass" else 0.14
			mat.metallic = 0.10 if key == "glass" else 0.0
			mat.metallic_specular = 0.68
			mat.clearcoat_enabled = true
			mat.clearcoat = 0.76
			mat.clearcoat_roughness = 0.08
		elif key in ["vinyl", "coral"]:
			mat.roughness = 0.44
			mat.metallic = 0.0
			mat.metallic_specular = 0.36
			mat.clearcoat_enabled = true
			mat.clearcoat = 0.22
			mat.clearcoat_roughness = 0.38
			mat.normal_enabled = true
			mat.normal_texture = preload("res://art/Dream/ReceptionLobby/caban/nor_gl.jpg")
			mat.normal_scale = 0.24
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3.ONE * 1.8
		elif key in ["oxblood", "teal", "cream", "ivory", "slate", "indigo", "black", "tar"]:
			mat.normal_enabled = true
			mat.normal_texture = preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_NormalGL.png") if key in ["oxblood", "teal", "slate", "indigo", "black"] else CONCRETE_NORMAL
			mat.normal_scale = 0.36
			mat.roughness_texture = preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_Roughness.png") if key in ["oxblood", "teal", "slate", "indigo", "black"] else CONCRETE_ROUGH
			mat.roughness = 0.56 if key in ["oxblood", "teal", "indigo"] else 0.76
			mat.metallic = 0.26 if key in ["oxblood", "teal", "slate", "indigo", "black"] else 0.0
			mat.metallic_specular = 0.34 if key in ["oxblood", "teal", "slate", "indigo", "black"] else 0.18
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3.ONE * 0.60
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
		elif key == "paper":
			mat.roughness = 0.94
			mat.metallic_specular = 0.06
		if key.begins_with("tube_") or key in ["window", "table_light"]:
			mat.emission_enabled = true
			mat.emission = Color(colors[key])
			mat.emission_energy_multiplier = 0.52 if key=="window" else 2.4
		palette[key] = mat
	var checker := ShaderMaterial.new()
	checker.shader = TILES
	checker.set_shader_parameter("wear", CONCRETE)
	checker.set_shader_parameter("ceramic",preload("res://art/Dream/ReceptionLobby/GreyMatteTiles01/albedo.png"))
	checker.set_shader_parameter("ceramic_normal",preload("res://art/Dream/ReceptionLobby/GreyMatteTiles01/normal.png"))
	checker.set_shader_parameter("ceramic_rough",preload("res://art/Dream/ReceptionLobby/GreyMatteTiles01/roughness.png"))
	palette["checker"] = checker
	var glazing := StandardMaterial3D.new()
	glazing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glazing.albedo_color = Color(0.51,0.48,0.42,0.12)
	glazing.roughness = 0.10
	glazing.metallic = 0.12
	glazing.metallic_specular = 0.68
	glazing.clearcoat_enabled = true
	glazing.clearcoat = 0.78
	glazing.clearcoat_roughness = 0.08
	palette["showcase_glass"] = glazing
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color("92a79a")
	enamel.roughness = 0.34
	enamel.metallic = 0.28
	enamel.metallic_specular = 0.44
	enamel.clearcoat_enabled = true
	enamel.clearcoat = 0.42
	enamel.clearcoat_roughness = 0.22
	enamel.normal_enabled = true
	enamel.normal_texture = preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_NormalGL.png")
	enamel.normal_scale = 0.34
	enamel.roughness_texture = preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_Roughness.png")
	enamel.uv1_triplanar = true
	enamel.uv1_world_triplanar = true
	enamel.uv1_scale = Vector3.ONE * 0.65
	enamel.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	palette.enamel = enamel
	var stone := StandardMaterial3D.new()
	stone.albedo_texture = PLASTER
	stone.normal_enabled = true
	stone.normal_texture = PLASTER_NORMAL
	stone.normal_scale = 0.26
	stone.albedo_color = Color("c5bcaa")
	stone.roughness = 0.75
	stone.uv1_triplanar = true
	stone.uv1_scale = Vector3.ONE*0.75
	palette.stone = stone
	return palette

static func exterior_finishes(palette: Dictionary) -> Dictionary:
	var exterior := palette.duplicate()
	var steel := (palette.iron as StandardMaterial3D).duplicate() as StandardMaterial3D
	steel.albedo_color = Color("838787")
	steel.roughness_texture = preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Roughness.png")
	steel.normal_enabled = true
	steel.normal_texture = IRON_NORMAL
	steel.normal_scale = 0.56
	steel.metallic = 0.68
	steel.roughness = 0.46
	steel.metallic_specular = 0.54
	exterior.iron = steel
	var zinc := steel.duplicate() as StandardMaterial3D
	zinc.albedo_color = Color("94958a")
	zinc.metallic = 0.72
	zinc.roughness = 0.42
	zinc.uv1_scale = Vector3.ONE * 0.82
	exterior.zinc = zinc
	var caution_paint := StandardMaterial3D.new()
	caution_paint.resource_name = "caution_paint"
	caution_paint.albedo_color = Color("be915c")
	caution_paint.roughness = 0.78
	caution_paint.metallic = 0.0
	caution_paint.metallic_specular = 0.16
	caution_paint.normal_enabled = true
	caution_paint.normal_texture = CONCRETE_NORMAL
	caution_paint.normal_scale = 0.34
	caution_paint.roughness_texture = CONCRETE_ROUGH
	caution_paint.uv1_triplanar = true
	caution_paint.uv1_world_triplanar = true
	caution_paint.uv1_scale = Vector3.ONE * 0.45
	caution_paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	exterior.caution_paint = caution_paint
	var deck := ShaderMaterial.new()
	deck.shader = DECK
	deck.set_shader_parameter("concrete",CONCRETE)
	deck.set_shader_parameter("concrete_normal",CONCRETE_NORMAL)
	deck.set_shader_parameter("weather",CONCRETE_ROUGH)
	deck.set_shader_parameter("concrete_tint",Color("888780"))
	exterior.roof = deck
	var adjacent_roof := deck.duplicate() as ShaderMaterial
	adjacent_roof.set_shader_parameter("concrete_tint",Color("747671"))
	adjacent_roof.set_shader_parameter("panel_size",Vector2(1.52,1.43))
	adjacent_roof.set_shader_parameter("dampness",0.0)
	adjacent_roof.set_shader_parameter("age",0.91)
	exterior.adjacent_roof = adjacent_roof
	var wall_panels := ShaderMaterial.new()
	wall_panels.shader = CAST_WALL
	wall_panels.set_shader_parameter("concrete",CONCRETE)
	wall_panels.set_shader_parameter("concrete_normal",CONCRETE_NORMAL)
	wall_panels.set_shader_parameter("mineral_grain",CONCRETE_ROUGH)
	wall_panels.set_shader_parameter("wall_tint",Color("7e837f"))
	exterior.panel_wall = wall_panels
	var painted_rail := ShaderMaterial.new()
	painted_rail.shader = preload("res://shaders/preview/rooftop_handrail.gdshader")
	painted_rail.set_shader_parameter("steel_grain",IRON)
	painted_rail.set_shader_parameter("steel_normal",IRON_NORMAL)
	painted_rail.set_shader_parameter("wear_grain",CONCRETE_ROUGH)
	exterior.painted_rail = painted_rail
	var marks := {"runoff":0,"scuff":2}
	for mark: String in marks:
		var weather := ShaderMaterial.new()
		weather.shader = preload("res://shaders/preview/rooftop_wear.gdshader")
		weather.set_shader_parameter("kind",marks[mark])
		weather.set_shader_parameter("concrete_grain",CONCRETE_ROUGH)
		exterior[mark] = weather
	var tints := {"masonry":"e1e2de","slate":"aaaeab","tar":"848786","plaster":"e2dfd5"}
	for key: String in tints:
		var surface := StandardMaterial3D.new()
		surface.resource_name = key
		surface.albedo_color = Color(tints[key])
		surface.albedo_texture = PLASTER if key=="plaster" else CONCRETE
		surface.normal_enabled = true
		surface.normal_texture = PLASTER_NORMAL if key=="plaster" else CONCRETE_NORMAL
		surface.roughness_texture = PLASTER_ROUGH if key=="plaster" else CONCRETE_ROUGH
		surface.normal_scale = 0.39
		surface.metallic_specular = 0.16
		surface.uv1_triplanar = true
		surface.uv1_world_triplanar = true
		surface.uv1_scale = Vector3.ONE * 0.24
		surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
		exterior[key] = surface
	# The entrance is a continuous cast wall, with the coarser finish of a trowelled concrete face.
	var storefront := (exterior.plaster as StandardMaterial3D).duplicate() as StandardMaterial3D
	storefront.albedo_color = Color("a0abad")
	storefront.roughness = 0.97
	storefront.metallic_specular = 0.04
	storefront.normal_scale = 0.82
	storefront.uv1_scale = Vector3(0.68,0.46,0.68)
	exterior.storefront_wall = storefront
	var plinth := storefront.duplicate() as StandardMaterial3D
	plinth.albedo_color = Color("3c494e")
	exterior.storefront_plinth = plinth
	exterior.marquee_housing = palette.oxblood
	exterior.open_housing = exterior.tar
	var facade := (exterior.masonry as StandardMaterial3D).duplicate() as StandardMaterial3D
	facade.albedo_color = Color("bfc0b7")
	facade.uv1_scale = Vector3.ONE * 0.50
	facade.normal_scale = 0.54
	facade.roughness = 0.89
	exterior.facade_concrete = facade
	var cast_roof := facade.duplicate() as StandardMaterial3D
	cast_roof.albedo_color = Color("b0afa3")
	cast_roof.normal_scale = .72
	cast_roof.roughness = .95
	exterior.cast_roof = cast_roof
	var asphalt_roof := cast_roof.duplicate() as StandardMaterial3D
	asphalt_roof.albedo_color = Color("6b6961")
	asphalt_roof.albedo_texture = CONCRETE_ROUGH
	asphalt_roof.normal_scale = .32
	asphalt_roof.metallic_specular = .08
	exterior.asphalt_roof = asphalt_roof
	var neon := {"neon_jade":"39ead3","neon_cherry":"ff4059","neon_amber":"ffae58"}
	for key: String in neon:
		var tube := StandardMaterial3D.new()
		tube.resource_name = key
		tube.albedo_color = Color(neon[key]).lightened(0.24)
		tube.emission_enabled = true
		tube.emission = Color(neon[key])
		tube.emission_energy_multiplier = 4.6
		tube.roughness = 0.46
		exterior[key] = tube
	exterior.open_neon = exterior.neon_cherry
	var title_tubes := (exterior.neon_amber as StandardMaterial3D).duplicate() as StandardMaterial3D
	title_tubes.resource_name = "星轨餐吧"
	title_tubes.albedo_color = Color("fff2cd")
	title_tubes.emission = Color("ffc688")
	title_tubes.emission_energy_multiplier = 3.15
	exterior.neon_title = title_tubes
	var transit := ShaderMaterial.new()
	transit.shader = preload("res://shaders/preview/rooftop_neon_sign.gdshader")
	transit.set_shader_parameter("lettering",preload("res://resources/preview/rooftop_diner/night_market_lightboxes.res"))
	transit.set_shader_parameter("oxide",CONCRETE_ROUGH)
	transit.set_shader_parameter("cell",Vector2(2,0))
	exterior.transit_sign = transit
	var opal := StandardMaterial3D.new()
	opal.albedo_color = Color("c9b780")
	opal.emission_enabled = true
	opal.emission = Color("decda1")
	opal.emission_energy_multiplier = 0.32
	opal.roughness = 0.39
	exterior.opal = opal
	var paper_lamp := ShaderMaterial.new()
	paper_lamp.shader = preload("res://shaders/preview/rooftop_lantern.gdshader")
	paper_lamp.set_shader_parameter("paper_fibre",PLASTER_ROUGH)
	paper_lamp.set_shader_parameter("shop_print",transit.get_shader_parameter("lettering"))
	exterior.lantern_paper = paper_lamp
	var rooms := ShaderMaterial.new()
	rooms.shader = WINDOW_ROOM
	rooms.set_shader_parameter("plaster",PLASTER)
	rooms.set_shader_parameter("timber",WALNUT)
	exterior.room_glass = rooms
	return exterior

func _init(host: Node3D, palette: Dictionary) -> void:
	root = host
	surfaces = palette
	ground = StaticBody3D.new()
	ground.name = "ArchitectureCollision"
	root.add_child(ground)
	for mesh: CylinderMesh in [drum_mesh, shade_mesh]:
		mesh.height = 1.0
		mesh.bottom_radius = 0.5
		mesh.radial_segments = 20
		mesh.rings = 0
	drum_mesh.top_radius = 0.5
	shade_mesh.top_radius = 0.15
	globe_mesh.radial_segments = 16
	globe_mesh.rings = 6

func piece(mesh: Mesh, finish: String, at: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	if not batches.has(finish):
		batches[finish] = {}
	if not batches[finish].has(mesh):
		batches[finish][mesh] = []
	batches[finish][mesh].append(Transform3D(turn * Basis.from_scale(size), at))

func fixture_lens(mesh: Mesh, finish: String, at: Vector3, size: Vector3, turn := Basis.IDENTITY) -> MeshInstance3D:
	var lens := MeshInstance3D.new()
	lens.name = "FixtureLens"
	lens.mesh = mesh
	lens.material_override = surfaces[finish]
	lens.transform = Transform3D(turn * Basis.from_scale(size), at)
	root.add_child(lens)
	return lens

func box(f: String, at: Vector3, size: Vector3, yaw := 0.0) -> void:
	piece(box_mesh, f, at, size, Basis(Vector3.UP, yaw))

func roof_surface(area: Rect2, level: float, finish: String) -> void:
	var center := Vector3(area.get_center().x,level,area.get_center().y)
	box(finish,center+Vector3.UP*.022,Vector3(area.size.x,.044,area.size.y))
	for side: float in [-1.0,1.0]:
		box("zinc",center+Vector3(side*(area.size.x*.5-.045),.053,0),Vector3(.10,.098,area.size.y+.10))
		box("zinc",center+Vector3(0,.053,side*(area.size.y*.5-.045)),Vector3(area.size.x-.11,.098,.10))

func drum(f: String, at: Vector3, size: Vector3) -> void:
	piece(drum_mesh, f, at, size)

func globe(f: String, at: Vector3, size: Vector3) -> void:
	piece(globe_mesh, f, at, size)

func capped_box(title: String, finish: String, at: Vector3, size: Vector3) -> void:
	var x := size.x*0.5
	var z := size.z*0.5
	var corners := PackedVector2Array([Vector2(-x,-z),Vector2(x,-z),Vector2(x,z),Vector2(-x,z)])
	var prism := MeshInstance3D.new()
	prism.name = title
	prism.mesh = STORAGE_WALL._prism(corners,size.y)
	prism.mesh.surface_set_material(1,surfaces[finish])
	prism.position = at-Vector3.UP*size.y*0.5
	root.add_child(prism,true)

func window(layout: int, wall: Vector3, size: Vector2, yaw := 0.0, pitch := Vector2.ZERO, cladding := "masonry") -> void:
	var mount := Transform3D(Basis(Vector3.UP,yaw),wall)
	var bay := pitch if pitch!=Vector2.ZERO else size+Vector2(0.24,0.28)
	var jamb := (bay.x-size.x)*0.5
	var spandrel := (bay.y-size.y)*0.5
	# The glass sits against the backing wall. The surrounding skin projects past it to form a reveal.
	for side: float in [-1.0,1.0]:
		_window_part(cladding,mount,Vector3(0,side*(size.y+spandrel)*0.5,0.085),Vector3(bay.x,spandrel,0.17))
		_window_part(cladding,mount,Vector3(side*(size.x+jamb)*0.5,0,0.085),Vector3(jamb,size.y,0.17))
		_window_part("iron",mount,Vector3(side*(size.x-0.056)*0.5,0,0.059),Vector3(0.056,size.y,0.094))
		_window_part("iron",mount,Vector3(0,side*(size.y-0.056)*0.5,0.06),Vector3(size.x-0.11,0.056,0.096))
	_window_part("iron",mount,Vector3(0,-size.y*0.5-0.046,0.16),Vector3(size.x+0.16,0.083,0.23))
	# Water is deposited on the spandrel directly beneath the sill on a subset of windows.
	var address := roundi(wall.x*1.7+wall.y*1.1+wall.z*2.3)
	if posmod(address,4)==0 and wall.y>-12.5:
		var drop := clampf(spandrel*0.84,0.23,0.99)
		var spot := mount*Vector3(-size.x*0.10,-size.y*0.5-0.078-drop*0.5,0.175)
		piece(pane_mesh,"runoff",spot,Vector3(size.x*0.83,drop,1),mount.basis)
	piece(pane_mesh,"room_glass",mount*Vector3(0,0,0.027),Vector3(size.x-0.077,size.y-0.077,1.0),mount.basis)
	if layout==DOUBLE_WINDOW:
		for divider: float in [-0.17,0.17]:
			_window_part("iron",mount,Vector3(size.x*divider,0,0.08),Vector3(0.048,size.y-0.085,0.065))
	elif layout==CASEMENT:
		_window_part("iron",mount,Vector3(size.x*0.12,0,0.08),Vector3(0.054,size.y-0.085,0.065))
	_window_part("iron",mount,Vector3(0,size.y*0.23,0.078),Vector3(size.x-0.09,0.043,0.063))

func _window_part(finish: String, mount: Transform3D, at: Vector3, size: Vector3) -> void:
	piece(box_mesh,finish,mount*at,size,mount.basis)

func lightbox(finish: String, at: Vector3, size: Vector2, yaw := 0.0, pitch := -0.30) -> void:
	var turn := Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	piece(box_mesh,"painted_rail",at,Vector3(size.x+0.094,size.y+0.094,0.15),turn)
	piece(pane_mesh,finish,at+turn.z*0.082,Vector3(size.x,size.y,1.0),turn)

func cushion(f: String, at: Vector3, size: Vector3, radius: float, turn := Basis.IDENTITY) -> void:
	var key := Vector4(size.x,size.y,size.z,radius)
	if not cushion_profiles.has(key):
		var section := BUILDER.MeshBuilder.new()
		var half := size*0.5
		var inner := half-Vector3.ONE*radius
		for axis in 3:
			var u := (axis+1)%3
			var v := (axis+2)%3
			var uc := [-half[u],-inner[u]-radius*0.48,-inner[u],inner[u],inner[u]+radius*0.48,half[u]]
			var vc := [-half[v],-inner[v]-radius*0.48,-inner[v],inner[v],inner[v]+radius*0.48,half[v]]
			for side: float in [-1.0,1.0]:
				for i in 5:
					for j in 5:
						var corners: Array[Vector3] = []
						var normal := Vector3.ZERO
						for offset: Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ONE,Vector2i.DOWN]:
							var p := Vector3.ZERO
							p[axis] = half[axis]*side
							p[u] = uc[i+offset.x]
							p[v] = vc[j+offset.y]
							var core := p.clamp(-inner,inner)
							var outward := (p-core).normalized()
							normal += outward
							corners.append(core+outward*radius)
						section.quad(surfaces[f],corners[0],corners[1],corners[2],corners[3],normal)
		cushion_profiles[key] = section.bake()
	piece(cushion_profiles[key],f,at,Vector3.ONE,turn)

func rod(f: String, a: Vector3, b: Vector3, diameter: float) -> void:
	var axis := b - a
	if axis.length_squared() < 0.000001:
		return
	var turn := Basis(Quaternion(Vector3.UP, axis.normalized()))
	piece(drum_mesh, f, (a + b) * 0.5, Vector3(diameter, axis.length(), diameter), turn)

func rail(a: Vector3, b: Vector3, bays: int) -> void:
	var finish := "painted_rail" if surfaces.has("painted_rail") else "iron"
	rod(finish, a + Vector3.UP * 1.04, b + Vector3.UP * 1.04, 0.085)
	rod("iron", a + Vector3.UP * 0.55, b + Vector3.UP * 0.55, 0.045)
	rod("tar", a + Vector3.UP * 0.15, b + Vector3.UP * 0.15, 0.10)
	for i in range(bays + 1):
		var foot := a.lerp(b, float(i) / bays)
		box("tar", foot + Vector3.UP * 0.05, Vector3(0.23,0.10,0.23))
		rod(finish, foot, foot + Vector3.UP * 1.04, 0.085)

func blocker(at: Vector3, size: Vector3, yaw := 0.0) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var part := CollisionShape3D.new()
	part.shape = shape
	part.position = at
	part.rotation.y = yaw
	ground.add_child(part)
	return part

func seat_contact(title: String, at: Vector3, facing_right: bool) -> void:
	var seats := root.get_node_or_null("Seats")
	if seats==null:
		seats = Node3D.new()
		seats.name = "Seats"
		root.add_child(seats)
	var anchor := Marker3D.new()
	anchor.name = title
	anchor.position = at
	anchor.set_meta(&"facing_right",facing_right)
	seats.add_child(anchor)

func lettering(words: String, at: Vector3, height: float, ink: Color, yaw := 0.0, serif := false,
		font_key := "", outline_px := 0, outline_col := Color(0.06, 0.05, 0.08, 0.92)) -> Label3D:
	var label := Label3D.new()
	label.text = words
	if font_key != "" and SIGN_FONTS.has(font_key):
		if not _sign_font_cache.has(font_key):
			var fv := FontVariation.new()
			fv.base_font = SIGN_FONTS[font_key]
			fv.fallbacks = [SIGN_FONTS["dela"], SIGN_FONT]
			_sign_font_cache[font_key] = fv
		label.font = _sign_font_cache[font_key]
	elif serif:
		label.font = SIGN_FONT
	label.font_size = 96
	label.pixel_size = height / 96.0
	label.modulate = ink
	label.outline_size = outline_px
	if outline_px > 0:
		label.outline_modulate = outline_col
	label.double_sided = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	label.position = at
	label.rotation.y = yaw
	root.add_child(label)
	return label

func lamp(at: Vector3, tint: Color, power: float, reach: float, shadows := false) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = tint
	light.light_energy = power
	light.omni_range = reach
	light.omni_attenuation = 1.25
	light.light_volumetric_fog_energy = 0.45
	light.shadow_enabled = shadows
	root.add_child(light)
	return light

func ellipse(f: String, center: Vector3, wide: Vector3, tall: Vector3, gauge: float) -> void:
	var prev := center + wide
	for j in range(1, 33):
		var angle := TAU * j / 32.0
		var point := center + wide * cos(angle) + tall * sin(angle)
		rod(f, prev, point, gauge)
		prev = point

func orbit_mark(center: Vector3, radius: float) -> void:
	ellipse("tube_gold", center, Vector3.RIGHT * radius, Vector3.UP * radius, radius * 0.10)
	ellipse("tube_mint", center + Vector3.BACK * 0.035, Vector3(1.48, 0.44, 0) * radius,
		Vector3(-0.06, 0.25, 0) * radius, radius * 0.074)
	globe("tube_gold", center + Vector3(1.21, 0.80, 0) * radius, Vector3.ONE * radius * 0.25)

func mug(at: Vector3, yaw := 0.0) -> void:
	drum("ivory", at + Vector3.UP * 0.085, Vector3(0.15,0.17,0.15))
	drum("darkwood", at + Vector3.UP * 0.173, Vector3(0.117,0.009,0.117))
	var side := Vector3(cos(yaw),0,sin(yaw))
	ellipse("ivory", at + side * 0.075 + Vector3.UP * 0.094, side * 0.05, Vector3.UP * 0.05, 0.022)

func bottle(at: Vector3, finish: String, h: float) -> void:
	var d := h * 0.32
	drum(finish, at + Vector3.UP * h * 0.33, Vector3(d,h * 0.66,d))
	piece(shade_mesh,finish,at + Vector3.UP * h * 0.72,Vector3(d,h * 0.14,d))
	drum(finish, at + Vector3.UP * h * 0.86, Vector3(d * 0.39,h * 0.20,d * 0.39))
	drum("brass", at + Vector3.UP * h * 0.98, Vector3(d * 0.46,h * 0.06,d * 0.46))
	drum("paper", at + Vector3.UP * h * 0.37, Vector3(d * 1.02,h * 0.21,d * 1.02))

func table_setting(at: Vector3) -> void:
	drum("ivory", at + Vector3(-0.23,0.018,0.08), Vector3(0.29,0.035,0.29))
	mug(at + Vector3(0.26,0,0.10))
	bottle(at + Vector3(0.00,0,-0.15), "oxblood", 0.24)
	box("chrome", at + Vector3(-0.10,0.087,-0.18), Vector3(0.14,0.17,0.08))
	box("paper", at + Vector3(-0.10,0.18,-0.18), Vector3(0.12,0.05,0.05))

func menu_and_receipt(p: Vector3) -> void:
	box("oxblood",p+Vector3(-0.10,0.011,0.05),Vector3(0.24,0.022,0.32),0.17)
	box("brass",p+Vector3(-0.12,0.025,0.005),Vector3(0.114,0.004,0.018),0.17)
	box("paper",p+Vector3(0.17,0.006,-0.08),Vector3(0.096,0.010,0.20),-0.31)
	for i in 4:
		box("tar",p+Vector3(0.15+0.006*i,0.012,-0.138+i*0.023),Vector3(0.055-0.004*(i%2),0.003,0.005),-0.31)

func supper_tray(p: Vector3) -> void:
	cushion("iron",p+Vector3.UP*0.020,Vector3(0.47,0.036,0.32),0.016)
	box("paper",p+Vector3.UP*0.041,Vector3(0.424,0.008,0.281),0.02)
	var bun := p+Vector3(-0.067,0.090,0.006)
	globe("crust",bun,Vector3(0.23,0.074,0.18))
	globe("leaf",bun+Vector3.UP*0.025,Vector3(0.238,0.034,0.176))
	globe("patty",bun+Vector3.UP*0.043,Vector3(0.225,0.036,0.168))
	globe("bun",bun+Vector3.UP*0.071,Vector3(0.222,0.075,0.172))
	for i in 5:
		box("cream",p+Vector3(0.090+0.012*(i%3),0.056+0.017*(i%2),-0.081+i*0.031),
			Vector3(0.105,0.019,0.020),-0.43+i*0.17)

func tea_service(p: Vector3) -> void:
	var pot := p+Vector3(-0.14,0,0.014)
	globe("oxblood",pot+Vector3.UP*0.104,Vector3(0.24,0.195,0.23))
	drum("darkwood",pot+Vector3.UP*0.196,Vector3(0.153,0.022,0.153))
	globe("oxblood",pot+Vector3.UP*0.223,Vector3(0.052,0.041,0.052))
	rod("oxblood",pot+Vector3(-0.074,0.11,0),pot+Vector3(-0.193,0.163,0),0.047)
	ellipse("darkwood",pot+Vector3(0.115,0.12,0),Vector3.RIGHT*0.065,Vector3.UP*0.073,0.024)
	for offset: Vector2 in [Vector2(0.12,0.09),Vector2(0.14,-0.13)]:
		var cup := p+Vector3(offset.x,0,offset.y)
		drum("ivory",cup+Vector3.UP*0.037,Vector3(0.114,0.074,0.114))
		drum("amber",cup+Vector3.UP*0.077,Vector3(0.087,0.006,0.087))

func flush() -> void:
	build_batches(root,batches,surfaces)
	batches.clear()

static func build_batches(host: Node3D, pieces: Dictionary, palette: Dictionary) -> void:
	for finish: String in pieces:
		for mesh: Mesh in pieces[finish]:
			var transforms: Array = pieces[finish][mesh]
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = mesh
			batch.instance_count = transforms.size()
			for i in transforms.size():
				batch.set_instance_transform(i, transforms[i])
			var instance := MultiMeshInstance3D.new()
			instance.name = finish.to_pascal_case()
			instance.multimesh = batch
			instance.material_override = palette[finish]
			if finish in ["runoff","scuff"]:
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			host.add_child(instance, true)
