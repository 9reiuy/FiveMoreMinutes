extends Node3D
## Civilian air lanes in metres in the fixed city frame. Even the inboard lane
## turns along the city side of the incline. No route crosses the lift shaft.
const PAINT := preload("res://art/h06_lift_exterior/traffic_finish.tres")
const SALOON := preload("res://art/h06_lift_exterior/meshes/hover_saloon.res")
const CITY_BUS := preload("res://art/h06_lift_exterior/meshes/hover_city_bus.res")
const CAB := preload("res://art/h06_lift_exterior/meshes/hover_cab.res")
const PANEL_VAN := preload("res://art/h06_lift_exterior/meshes/hover_panel_van.res")
const TAIL_LIGHT := preload("res://art/h06_lift_exterior/tail_light.tres")

# Right-hand rear lamp in each centred, metre-scale body. The left is mirrored.
const REAR_LAMPS := {
	SALOON: Vector3(0.69, -0.07, -2.23),
	CITY_BUS: Vector3(0.918, -1.175, -6.207),
	CAB: Vector3(0.610, -0.528, -2.355),
	PANEL_VAN: Vector3(0.932, -1.171, -2.913),
}

# Hull, four control points, crossing time, elapsed seconds at the cut, paint.
# Routes extend beyond the edit. A vehicle never wraps or teleports during the ride.
const ROUTES := [
	[SALOON, Vector3(6,-5,-139), Vector3(24,-4,-133), Vector3(55,2,-141), Vector3(138,5,-162), 45.7, 4.8, .71],
	[CITY_BUS, Vector3(201,12,-277), Vector3(108,9,-252), Vector3(38,7,-266), Vector3(11,8,-318), 59.4, 12.8, .51],
	[PANEL_VAN, Vector3(17,33,-529), Vector3(99,37,-521), Vector3(202,36,-499), Vector3(352,28,-507), 114.3, 27.7, .63],
	[CAB, Vector3(163,1,-175), Vector3(88,5,-182), Vector3(26,7,-232), Vector3(9,11,-330), 54.9, 5.3, .41],
	[SALOON, Vector3(43,-16,-243), Vector3(79,-14,-269), Vector3(135,-14,-252), Vector3(222,-8,-274), 75.4, 19.9, .34],
	[CITY_BUS, Vector3(63,12,-455), Vector3(173,14,-431), Vector3(237,15,-425), Vector3(339,17,-414), 91.4, 36.1, .32],
	[PANEL_VAN, Vector3(263,5,-327), Vector3(160,5,-326), Vector3(59,7,-355), Vector3(12,8,-392), 75.4, 13.5, .61],
]
var vehicles: Array[MeshInstance3D] = []
var routes: Array = ROUTES
var loop_routes := false
var trail_across_loop := false
var fleet_finish: Material = PAINT
var lamp_sockets: Dictionary = REAR_LAMPS
var ribbon_finish: Material = TAIL_LIGHT
var trail_seconds := .78

var _ribbons: Array[MeshInstance3D] = []

func _ready() -> void:
	var twin_strip := _make_light_ribbons()
	for route: Array in routes:
		var craft := MeshInstance3D.new()
		craft.name = route[0].resource_name
		craft.material_override = fleet_finish
		craft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if fleet_finish:
			craft.set_instance_shader_parameter(&"livery", route[7])
		add_child(craft, true)
		vehicles.append(craft)

		var streak := MeshInstance3D.new()
		streak.name = "RearLightTrails"
		streak.mesh = twin_strip
		streak.material_override = ribbon_finish
		streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mount_body(craft, streak, route[0])
		craft.add_child(streak)
		_ribbons.append(streak)
	set_time(0.0)

func _mount_body(craft: MeshInstance3D, streak: MeshInstance3D, model: Mesh) -> void:
	craft.mesh = model
	var box := model.get_aabb()
	var reach := box.size.z * 1.3
	streak.custom_aabb = AABB(box.position - Vector3(2, 2, reach), box.size + Vector3(4, 4, reach))
	streak.set_instance_shader_parameter(&"tail_lamp", lamp_sockets[model])

func _body_for_pass(route: Array, _pass: int) -> Mesh:
	return route[0]

func _make_light_ribbons() -> ArrayMesh:
	var positions := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for side: float in [-1.0, 1.0]:
		for step in 7:
			var first := positions.size()
			for across: float in [0.0, 1.0]:
				positions.append(Vector3(side, across, -float(step)))
				uvs.append(Vector2(step / 6.0, across))
			if step > 0:
				indices.append_array(PackedInt32Array([first-2, first-1, first, first, first-1, first+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _pose(route: Array, u: float) -> Transform3D:
	var start: Vector3 = route[1]
	var a: Vector3 = route[2]
	var b: Vector3 = route[3]
	var end: Vector3 = route[4]
	var heading := start.bezier_derivative(a, b, end, u).normalized()
	var curvature := (b - 2.0 * a + start).lerp(end - 2.0 * b + a, u) * 6.0
	var banking := clampf(heading.cross(curvature).y * 0.00048, -0.065, 0.065)
	var attitude := Basis.looking_at(heading, Vector3.UP, true).rotated(heading, banking)
	return Transform3D(attitude, start.bezier_interpolate(a, b, end, u))

func set_time(seconds: float) -> void:
	for i in vehicles.size():
		var route: Array = routes[i]
		var progress := (seconds + float(route[6])) / float(route[5])
		if loop_routes:
			var model := _body_for_pass(route, floori(progress))
			if vehicles[i].mesh != model:
				_mount_body(vehicles[i], _ribbons[i], model)
		var u := fposmod(progress,1.0) if loop_routes else clampf(progress,0.0,1.0)
		var pose := _pose(route, u)
		vehicles[i].transform = pose
		var first: Vector3 = route[1]
		var speed := first.bezier_derivative(route[2], route[3], route[4], u).length()
		var length_m := vehicles[i].mesh.get_aabb().size.z
		var history := minf(trail_seconds / float(route[5]), length_m * 1.25 / maxf(speed, 0.01))
		var inverse := pose.inverse()
		var first_sample := u-history
		var half_sample := u-history*0.5
		if not trail_across_loop:
			first_sample = maxf(0.0,first_sample)
			half_sample = maxf(0.0,half_sample)
		var half_pose := inverse * _pose(route, half_sample)
		var end_pose := inverse * _pose(route, first_sample)
		var lamp: Vector3 = lamp_sockets[vehicles[i].mesh]
		var stern := Vector3(0.0, lamp.y, lamp.z)
		var streak := _ribbons[i]
		streak.set_instance_shader_parameter(&"half_offset", half_pose * stern)
		streak.set_instance_shader_parameter(&"end_offset", end_pose * stern)
		streak.set_instance_shader_parameter(&"half_axle", half_pose.basis.x * lamp.x)
		streak.set_instance_shader_parameter(&"end_axle", end_pose.basis.x * lamp.x)
