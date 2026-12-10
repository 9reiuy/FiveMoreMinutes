extends RefCounted

const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const BUILDER := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const METAL := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_BaseColor.png")
const ABRASION := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Roughness.png")

const HEIGHT := 6.48
const HULL_SCALE := .82
# Lateral position and signed speed. The opposite flows leave the middle of the canyon open.
const LANES := [Vector2(-7.62,-13.8),Vector2(8.28,16.4)]
const DISPATCH := [21.0,113.0,219.0,309.0,416.0,520.0,614.0,721.0,821.0,923.0]

var _craft: Array[MeshInstance3D] = []
var _materials: Dictionary[String, Material] = {
	"shell": _metal(Color("767c83"),.22,.62),
	"keel": _metal(Color("464d56"),.32,.69),
	"cab": _metal(Color("678083"),.18,.54),
	"freight": _metal(Color("786850"),.28,.75),
	"safety": _metal(Color("b78f58"),.04,.72),
	"access_plate": _lamp(Color("546576"),.22),
	"fleet_stripe": _lamp(Color("7d8e9d"),.29),
	"gasket": _solid(Color("22272a"),.84),
	"windshield": _lamp(Color("334956"),.34),
	"unoccupied": _lamp(Color("666b66"),.26),
	"cabin_light": _lamp(Color("ffc88e"),.58),
	"position": _lamp(Color("ff9567"),1.34),
	"approach": _lamp(Color("9cd4e0"),1.28),
}

func build(parent: Node3D) -> void:
	var passenger := _tram()
	var freight := _lighter()
	for index in DISPATCH.size():
		var cargo := index%5 in [1,4]
		var ship := MeshInstance3D.new()
		ship.name = ("CargoLighter" if cargo else "HarbourTram") + "%02d" % (index+1)
		ship.mesh = freight if cargo else passenger
		ship.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ship.visibility_range_end = 186.0
		ship.visibility_range_end_margin = 22.0
		ship.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		ship.add_child(_approach_light(cargo))
		parent.add_child(ship)
		_craft.append(ship)

func present(camera_distance: float, elapsed: float, origin_at: float) -> void:
	for index in _craft.size():
		var ship := _craft[index]
		var lane := index%LANES.size()
		var channel: Vector2 = LANES[lane]
		var along := ROUTE.nearest_copy(DISPATCH[index]+elapsed*channel.y,camera_distance)
		var separation := along-camera_distance
		ship.visible = separation>-48.0 and separation<218.0
		if not ship.visible:
			continue
		ship.transform = route_transform(along,origin_at,lane)

static func route_transform(along: float, origin_at := 0.0, lane := 0) -> Transform3D:
	var channel: Vector2 = LANES[lane]
	var direction := ROUTE.heading(along)*signf(channel.y)
	direction.y = 0.0
	var center := Vector3(ROUTE.axis(along)+channel.x,HEIGHT,origin_at-along)
	var basis := Basis.looking_at(direction,Vector3.UP,true).scaled_local(Vector3.ONE*HULL_SCALE)
	return Transform3D(basis,center)

func vehicles() -> Array[MeshInstance3D]:
	return _craft

func _tram() -> ArrayMesh:
	var mesh := BUILDER.MeshBuilder.new()
	_hull(mesh,[Vector4(-4.86,1.11,-.49,.86),Vector4(-3.88,1.57,-.84,1.13),
		Vector4(3.46,1.57,-.84,1.13),Vector4(4.60,1.32,-.54,.87),
		Vector4(5.08,1.04,-.38,.73)],_materials.shell)
	for side: float in [-1.0,1.0]:
		var band := Vector3(side*1.566,-.229,-.228)
		mesh.box(_materials.cab,band,Vector3(.091,.328,7.26))
		mesh.box(_materials.fleet_stripe,band-Vector3.UP*.201,Vector3(.101,.041,7.04))
		for window in 5:
			var z := -3.20+float(window)*1.42
			mesh.box(_materials.gasket,Vector3(side*1.572,.385,z),Vector3(.094,.70,1.22))
			var inside := _materials.cabin_light if window not in [1,4] else _materials.unoccupied
			mesh.box(inside,Vector3(side*1.623,.452,z),Vector3(.028,.44,1.03))
			mesh.box(_materials.windshield,Vector3(side*1.641,.280,z),Vector3(.025,.156,1.04))
			mesh.box(_materials.gasket,Vector3(side*1.666,.426,z-.226),Vector3(.022,.47,.035))
			if window%2==0:
				mesh.box(_materials.shell,Vector3(side*1.610,-.409,z),Vector3(.095,.075,1.04))
		mesh.box(_materials.keel,Vector3(side*.93,-.749,-.24),Vector3(.45,.41,7.50))
		mesh.box(_materials.gasket,Vector3(side*.402,.364,5.095),Vector3(.79,.55,.063))
		mesh.box(_materials.windshield,Vector3(side*.401,.365,5.131),Vector3(.708,.465,.028))
		mesh.box(_materials.access_plate,Vector3(side*.491,.525,5.147),Vector3(.40,.071,.022))
		var lamp := Vector3(side*.603,-.233,5.091)
		mesh.box(_materials.access_plate,lamp,Vector3(.543,.245,.147))
		mesh.box(_materials.approach,lamp+Vector3(0,.018,.076),Vector3(.423,.089,.038))
		mesh.box(_materials.position,lamp+Vector3(side*.244,-.062,.064),Vector3(.046,.140,.044))
		mesh.box(_materials.position,Vector3(side*.77,-.23,-4.891),Vector3(.346,.164,.070))
	mesh.box(_materials.keel,Vector3(0,-.771,-.19),Vector3(1.23,.461,5.48))
	mesh.box(_materials.access_plate,Vector3(0,-.112,5.098),Vector3(.27,.204,.095))
	mesh.box(_materials.fleet_stripe,Vector3(0,.073,5.120),Vector3(1.56,.063,.057))
	mesh.box(_materials.cab,Vector3(0,1.117,-.63),Vector3(1.01,.227,4.14))
	_underbody(mesh,1.03,3.31,false)
	return mesh.bake()

func _lighter() -> ArrayMesh:
	var mesh := BUILDER.MeshBuilder.new()
	_hull(mesh,[Vector4(-4.95,1.43,-.65,.26),Vector4(-3.92,1.93,-.92,.42),
		Vector4(2.49,1.93,-.92,.42),Vector4(4.75,1.28,-.54,.44)],_materials.keel)
	_hull(mesh,[Vector4(2.44,1.25,.285,.96),Vector4(3.45,1.34,.30,1.07),
		Vector4(4.53,.94,.33,.86)],_materials.shell)
	mesh.box(_materials.windshield,Vector3(0,.619,4.568),Vector3(1.40,.33,.084))
	mesh.box(_materials.gasket,Vector3(.24,.645,4.622),Vector3(.051,.337,.039))
	mesh.box(_materials.access_plate,Vector3(0,.420,4.579),Vector3(1.46,.084,.073))
	for index in 2:
		var z := -2.63+float(index)*3.08
		var lid: Material = _materials.freight if index==0 else _materials.shell
		mesh.box(lid,Vector3(0,.658,z),Vector3(3.22,.66,2.81))
		for side: float in [-1.0,1.0]:
			mesh.box(_materials.gasket,Vector3(side*1.57,.958,z),Vector3(.168,.172,2.93))
			for rib in 5:
				mesh.box(lid,Vector3(side*1.620,.638,z-.97+float(rib)*.486),Vector3(.137,.497,.135))
			for end: float in [-1.0,1.0]:
				var lock := Vector3(side*1.603,.628,z+end*1.34)
				mesh.box(_materials.keel,lock,Vector3(.352,.647,.224))
				mesh.box(_materials.safety,lock+Vector3(side*.190,-.18,0),Vector3(.077,.175,.199))
	for side: float in [-1.0,1.0]:
		mesh.box(_materials.shell,Vector3(side*1.57,-.58,-.51),Vector3(.66,.62,6.18))
		mesh.box(_materials.position,Vector3(side*1.265,-.276,-4.986),Vector3(.221,.374,.092))
		mesh.box(_materials.access_plate,Vector3(side*.887,-.333,4.754),Vector3(.48,.207,.137))
		mesh.box(_materials.cabin_light,Vector3(side*.899,-.351,4.831),Vector3(.303,.093,.036))
		mesh.box(_materials.safety,Vector3(side*1.918,-.460,-.42),Vector3(.091,.123,4.62))
	mesh.box(_materials.keel,Vector3(0,-.868,-.35),Vector3(1.40,.295,6.41))
	_underbody(mesh,1.22,3.02,true)
	return mesh.bake()

func _underbody(mesh: BUILDER.MeshBuilder, width: float, depth: float, cargo: bool) -> void:
	# Visible maintenance ribs and two pairs of recessed lift emitters.
	for z: float in [-depth*.53,.06,depth*.56]:
		var plate := Vector3(0,-1.022,z)
		mesh.box(_materials.access_plate,plate,Vector3(width*.97,.060,1.09))
		mesh.box(_materials.gasket,plate+Vector3(0,-.052,.367),Vector3(width*.74,.073,.180))
		if not cargo:
			mesh.box(_materials.fleet_stripe,plate+Vector3(.158,-.034,-.205),Vector3(width*.45,.030,.092))
	for z: float in [-depth,-depth*.38,depth*.37,depth]:
		mesh.box(_materials.gasket,Vector3(0,-.906,z),Vector3(width*1.97,.196,.42))
		mesh.box(_materials.access_plate,Vector3(0,-1.008,z),Vector3(width*1.80,.101,.216))
	for side: float in [-1.0,1.0]:
		for end: float in [-1.0,1.0]:
			var pod := Vector3(side*width,-.893,end*depth*.73)
			mesh.box(_materials.keel,pod,Vector3(.64,.365,1.08))
			mesh.box(_materials.gasket,pod+Vector3.DOWN*.194,Vector3(.483,.073,.88))
			mesh.box(_materials.position if cargo else _materials.approach,
				pod+Vector3.DOWN*.236,Vector3(.303,.035,.68))
			mesh.box(_materials.gasket,pod+Vector3.DOWN*.262,Vector3(.062,.062,.73))
		var brace := Vector3(side*width*.62,-.956,-depth*.93)
		mesh.bar(_materials.shell,brace,brace+Vector3(0,0,depth*1.91),.133)

func _hull(mesh: BUILDER.MeshBuilder, sections: Array[Vector4], material: Material) -> void:
	var ring := _outline(sections.front())
	_cap(mesh,ring,material,Vector3.FORWARD)
	for index in range(1,sections.size()):
		var next := _outline(sections[index])
		for i in ring.size():
			var j := (i+1)%ring.size()
			var tangent := ring[j]-ring[i]
			var outward := Vector3(tangent.y,-tangent.x,0)
			var axis := next[i]-ring[i]
			var normal := tangent.cross(axis)
			if normal.dot(outward)<0.0:
				normal = -normal
			mesh.quad(material,ring[i],ring[j],next[j],next[i],normal)
		ring = next
	_cap(mesh,ring,material,Vector3.BACK)

static func _outline(section: Vector4) -> PackedVector3Array:
	var z := section.x
	var x := section.y
	var floor_y := section.z
	var roof_y := section.w
	var side_low := lerpf(floor_y,roof_y,.173)
	var side_high := lerpf(floor_y,roof_y,.822)
	return PackedVector3Array([Vector3(-x*.728,floor_y,z),Vector3(x*.728,floor_y,z),
		Vector3(x,side_low,z),Vector3(x,side_high,z),Vector3(x*.73,roof_y,z),Vector3(-x*.73,roof_y,z),
		Vector3(-x,side_high,z),Vector3(-x,side_low,z)])

static func _cap(mesh: BUILDER.MeshBuilder, ring: PackedVector3Array, material: Material, normal: Vector3) -> void:
	mesh.quad(material,ring[0],ring[1],ring[2],ring[7],normal)
	mesh.quad(material,ring[7],ring[2],ring[3],ring[6],normal)
	mesh.quad(material,ring[6],ring[3],ring[4],ring[5],normal)

static func _metal(color: Color, weight: float, gloss: float) -> StandardMaterial3D:
	var material := _solid(color,gloss)
	material.albedo_texture = METAL
	material.roughness_texture = ABRASION
	material.normal_enabled = true
	material.normal_texture = preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Normal.png")
	material.normal_scale = .54
	material.metallic = maxf(weight, .42)
	material.metallic_specular = .54
	material.uv1_triplanar = true
	material.uv1_scale = Vector3(.42,.85,.67)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	return material

static func _solid(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic_specular = .18
	return material

static func _lamp(color: Color, energy: float) -> StandardMaterial3D:
	var material := _solid(color,.62)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material

static func _approach_light(cargo: bool) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.name = "ApproachWash"
	light.position = Vector3(0,-1.19,2.84)
	light.rotation_degrees.x = -108.0
	light.light_color = Color("e2b17f") if cargo else Color("9abed6")
	light.light_energy = 6.8 if cargo else 7.4
	light.light_volumetric_fog_energy = .82
	light.spot_range = 14.7
	light.spot_angle = 31.0
	light.spot_attenuation = 1.41
	light.distance_fade_enabled = true
	light.distance_fade_begin = 44.0
	light.distance_fade_length = 33.0
	return light
