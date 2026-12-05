extends RefCounted

const Kit := preload("res://scripts/preview/amber_court/court_kit.gd")
const Layout := preload("res://scripts/preview/amber_court/court_architecture.gd")

var _world: Node3D
var _kit: Kit
var _props: Node3D
var _lights: Node3D


func _init(world: Node3D, kit: Kit) -> void:
	_world = world
	_kit = kit


func build() -> void:
	_props = Node3D.new()
	_props.name = "FurnitureAndLanterns"
	_world.add_child(_props)
	_lights = Node3D.new()
	_lights.name = "Lighting"
	_world.add_child(_lights)
	for position: Vector2 in [Vector2(-9.70, -5.41), Vector2(-9.52, 3.34),
			Vector2(10.41, 3.16), Vector2(10.09, 6.29)]:
		_table(Vector3(position.x, 0.015, position.y))
	for position: Vector2 in [Vector2(-7.31, -4.87), Vector2(-7.37, 3.81),
			Vector2(7.45, 4.72), Vector2(10.70, -2.12)]:
		_floor_lantern(Vector3(position.x, 0.015, position.y))
	for position: Vector2 in [Vector2(-10.45, -6.82), Vector2(0.71, -6.87),
			Vector2(6.37, -6.89), Vector2(10.77, -6.82)]:
		_pendant(Vector3(position.x, 2.27, position.y), 2.96)
	_console(Vector3(0.02, 0.016, -8.37))
	_floor_repairs()
	_light_rig()


func _table(at: Vector3) -> void:
	_kit.box(_props, at + Vector3.UP * 0.735, Vector3(1.58, 0.105, 1.29), &"Furniture")
	_kit.box(_props, at + Vector3.UP * 0.685, Vector3(1.48, 0.10, 1.21), &"Endgrain")
	_kit.box(_props, at + Vector3.UP * 0.793, Vector3(0.56, 0.014, 1.24), &"Cloth", false)
	for z: float in [-0.59, 0.59]:
		_kit.box(_props, at + Vector3(0, 0.697, z), Vector3(0.56, 0.19, 0.021), &"Cloth", false)
	for x: float in [-0.64, 0.64]:
		for z: float in [-0.49, 0.49]:
			_kit.box(_props, at + Vector3(x, 0.363, z), Vector3(0.096, 0.716, 0.096), &"Furniture")
		_kit.box(_props, at + Vector3(x, 0.22, 0), Vector3(0.073, 0.073, 1.02), &"Endgrain")
	_kit.colliding_box(&"Tables", at + Vector3.UP * 0.377, Vector3(1.53, 0.755, 1.24))
	for side: int in [-1, 1]:
		_chair(at + Vector3(side * 1.11, 0, 0.08 * side), side)
		_kit.round_piece(_props, at + Vector3(0.39 * side, 0.81, 0.18 * side), 0.26, 0.033, &"Ivory", 1.16)
		_kit.round_piece(_props, at + Vector3(0.46 * side, 0.852, -0.21 * side), 0.097, 0.098, &"Ceramic", 1.13)
	_kit.round_piece(_props, at + Vector3(-0.09, 0.868, -0.02), 0.248, 0.132, &"Ceramic", 0.79, 10)
	_kit.round_piece(_props, at + Vector3(-0.09, 0.946, -0.02), 0.147, 0.034, &"Ceramic", 0.74)
	_kit.round_piece(_props, at + Vector3(-0.09, 0.973, -0.02), 0.058, 0.024, &"Iron")
	var lamp := at + Vector3(0.07, 0.96, 0.421)
	_kit.box(_props, lamp, Vector3(0.171, 0.284, 0.171), &"Sconce", false)
	for y: float in [-0.143, 0.143]:
		_kit.box(_props, lamp + Vector3.UP * y, Vector3(0.211, 0.041, 0.211), &"Iron")
	_point("TableLantern", lamp + Vector3.UP * 0.20, Color("ffd09a"), 0.35, 1.98)
	_booth_lamp(at)


func _booth_lamp(table: Vector3) -> void:
	var side := signf(table.x)
	var center := table + Vector3(side * 0.32, 2.48, -0.03)
	var wall := Vector3(side * 11.94, center.y + 0.36, center.z)
	if side > 0.0:
		_kit.rod(_props, Vector3(wall.x, 0.902, wall.z), wall + Vector3.UP * 0.12,
			0.075, 0.075, &"Iron")
	_kit.rod(_props, wall, center + Vector3.UP * 0.15, 0.050, 0.050, &"Bronze")
	_kit.box(_props, wall - Vector3.RIGHT * side * 0.03, Vector3(0.075, 0.24, 0.17), &"Iron")
	_kit.round_piece(_props, center, 0.46, 0.213, &"LampShade", 0.47, 10)
	_kit.round_piece(_props, center - Vector3.UP * 0.109, 0.47, 0.024, &"Bronze", 1.0, 10)
	_kit.round_piece(_props, center - Vector3.UP * 0.128, 0.37, 0.023, &"Sconce", 1.0, 10)
	var emitter := center - Vector3.UP * 0.24
	_spot("BoothDownlight", emitter, emitter + Vector3.DOWN, Color("ffcfac"), 2.05, 3.85, 54.0)


func _chair(at: Vector3, face: int) -> void:
	_kit.box(_props, at + Vector3.UP * 0.415, Vector3(0.47, 0.091, 0.58), &"Furniture")
	_kit.box(_props, at + Vector3.UP * 0.476, Vector3(0.46, 0.055, 0.515), &"Cushion")
	for z: float in [-0.235, 0.235]:
		_kit.box(_props, at + Vector3(-face * 0.184, 0.210, z), Vector3(0.061, 0.42, 0.061), &"Furniture")
		_kit.box(_props, at + Vector3(face * 0.197, 0.472, z), Vector3(0.067, 0.96, 0.066), &"Furniture")
	_kit.box(_props, at + Vector3(face * 0.206, 0.872, 0), Vector3(0.072, 0.148, 0.50), &"Lacquer")
	_kit.box(_props, at + Vector3(face * 0.204, 0.668, 0), Vector3(0.060, 0.066, 0.48), &"Furniture")
	_kit.colliding_box(&"Chairs", at + Vector3.UP * 0.265, Vector3(0.471, 0.53, 0.535))


func _floor_lantern(at: Vector3) -> void:
	_kit.box(_props, at + Vector3.UP * 0.060, Vector3(0.61, 0.12, 0.62), &"Endgrain")
	_kit.box(_props, at + Vector3.UP * 0.235, Vector3(0.45, 0.28, 0.45), &"Lacquer")
	_kit.box(_props, at + Vector3.UP * 0.825, Vector3(0.434, 0.97, 0.434), &"Lamp", false)
	for y: float in [0.345, 0.623, 0.938, 1.292]:
		for side: int in [-1, 1]:
			_kit.box(_props, at + Vector3(0, y, side * 0.222), Vector3(0.477, 0.035, 0.023), &"Lacquer")
			_kit.box(_props, at + Vector3(side * 0.222, y, 0), Vector3(0.023, 0.035, 0.477), &"Lacquer")
	for x: float in [-0.230, 0.230]:
		for z: float in [-0.230, 0.230]:
			_kit.box(_props, at + Vector3(x, 0.826, z), Vector3(0.039, 1.027, 0.039), &"Endgrain")
	_kit.box(_props, at + Vector3.UP * 1.342, Vector3(0.54, 0.072, 0.54), &"Endgrain")
	_kit.colliding_box(&"FloorLanterns", at + Vector3.UP * 0.59, Vector3(0.56, 1.20, 0.56))
	_point("StandingPaperLamp", at + Vector3.UP * 0.817, Color("ffc69d"), 0.77, 3.38)


func _pendant(at: Vector3, ceiling: float) -> void:
	_kit.box(_props, Vector3(at.x, (ceiling + at.y + 0.22) * 0.5, at.z),
		Vector3(0.022, ceiling - at.y - 0.21, 0.022), &"Iron")
	_kit.box(_props, at, Vector3(0.286, 0.39, 0.287), &"Sconce", false)
	for x: float in [-0.146, 0.146]:
		for z: float in [-0.146, 0.146]:
			_kit.box(_props, at + Vector3(x, 0, z), Vector3(0.025, 0.423, 0.025), &"Endgrain")
	for y: float in [-0.205, 0.205]:
		_kit.box(_props, at + Vector3.UP * y, Vector3(0.344, 0.044, 0.342), &"Lacquer")
	var emitter := at - Vector3.UP * 0.26
	_spot("GalleryPendant", emitter, emitter + Vector3.DOWN, Color("ffdaa9"), 2.12, 4.55, 56.0)


func _console(at: Vector3) -> void:
	_kit.box(_props, at + Vector3.UP * 0.374, Vector3(3.91, 0.724, 0.57), &"Endgrain")
	_kit.box(_props, at + Vector3.UP * 0.765, Vector3(4.02, 0.11, 0.69), &"Furniture")
	for x: float in [-1.37, -0.46, 0.46, 1.37]:
		_kit.box(_props, at + Vector3(x, 0.405, 0.296), Vector3(0.737, 0.43, 0.021), &"Lacquer")
		_kit.box(_props, at + Vector3(x, 0.520, 0.326), Vector3(0.214, 0.027, 0.038), &"Bronze")
	for x: float in [-1.51, 1.47]:
		_kit.round_piece(_props, at + Vector3(x, 0.960, 0), 0.362, 0.317, &"Ceramic", 0.91, 10)
		_kit.round_piece(_props, at + Vector3(x, 1.126, 0), 0.247, 0.079, &"Ceramic", 0.89, 10)
	_kit.colliding_box(&"Tables", at + Vector3.UP * 0.38, Vector3(3.9, 0.76, 0.59))


func _floor_repairs() -> void:
	for record: Array in [[Vector3(8.58, 0.018, 1.68), 0.66, 0.19, -0.036],
			[Vector3(-7.75, 0.018, -3.52), 0.39, 0.14, 0.123]]:
		var at: Vector3 = record[0]
		var width: float = record[1]
		var depth: float = record[2]
		var axes := Basis(Vector3.UP, record[3])
		_kit.box(_props, at, Vector3(width, 0.012, depth), &"Iron", false, axes)
		for x: float in [-width * 0.397, width * 0.397]:
			for z: float in [-depth * 0.30, depth * 0.30]:
				_kit.round_piece(_props, at + axes * Vector3(x, 0.009, z), 0.026, 0.009, &"Bronze", 1.0, 6)


func _point(title: String, at: Vector3, tint: Color, energy: float, radius: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.name = title
	lamp.position = at
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.omni_range = radius
	lamp.omni_attenuation = 1.27
	lamp.light_volumetric_fog_energy = 0.15
	_lights.add_child(lamp, true)


func _spot(title: String, at: Vector3, target: Vector3, tint: Color, energy: float,
		radius: float, angle: float) -> void:
	var lamp := SpotLight3D.new()
	lamp.name = title
	lamp.position = at
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.spot_range = radius
	lamp.spot_angle = angle
	lamp.spot_attenuation = 1.20
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.03
	lamp.shadow_normal_bias = 0.36
	lamp.light_volumetric_fog_energy = 0.36
	_lights.add_child(lamp, true)
	var vertical := absf((target - at).normalized().dot(Vector3.UP)) > 0.99
	lamp.look_at(target, Vector3.FORWARD if vertical else Vector3.UP)


func _light_rig() -> void:
	var fill := DirectionalLight3D.new()
	fill.name = "IndoorFill"
	fill.rotation_degrees = Vector3(-61, -156, 0)
	fill.light_color = Color("f6d6b6")
	fill.light_energy = 0.13
	_lights.add_child(fill)
	for z: float in [-4.84, 2.25]:
		_point("WindowBounce", Vector3(-11.33, 2.03, z), Color("86cfc1"), 0.61, 4.3)
	_point("EntryBounce", Vector3(-0.4, 1.82, 6.54), Color("edaa74"), 0.83, 4.06)
	_point("ConsoleBounce", Vector3(0.10, 1.63, -8.00), Color("ff9477"), 0.44, 2.98)
	_spot("CourtEdge", Vector3(-4.42, 2.91, -6.24), Vector3(-3.11, 0.0, -3.98),
		Color("ffdaa9"), 1.49, 6.30, 42.0)
	_spot("StairKey", Vector3(9.35, 4.83, -2.82), Vector3(Layout.STAIR_X, 0.74, -0.21),
		Color("ffcfac"), 1.70, 7.20, 37.0)
	for x: float in [-8.09, -2.07, 4.30, 9.25]:
		_point("UpperWallBounce", Vector3(x, 4.40, -7.86), Color("fbc695"), 0.77, 3.86)
	for x: float in [-3.69, 3.70]:
		for z: float in [-1.91, 1.98]:
			var tint := Color("d6e6db") if x < 0.0 else Color("ebdfc4")
			_point("GardenBenchLight", Vector3(x, -0.066, z), tint, 0.37 + 0.06 * signf(x * z), 3.72)
	_point("GallerySill", Vector3(Layout.STAIR_X, 3.97, Layout.GALLERY_EDGE + 0.59), Color("ddb18a"), 0.62, 2.98)
