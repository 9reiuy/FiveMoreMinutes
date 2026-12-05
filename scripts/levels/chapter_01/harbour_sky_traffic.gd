extends "res://scripts/levels/chapter_01/exterior_air_traffic.gd"
## Upper harbour traffic shares the exterior cut's clock and civil-vehicle fleet.
const NIGHT_FINISH := preload("res://art/h06_lift_exterior/sky_traffic_finish.gdshader")
const PAINT_RELIEF := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Normal.png")
# Belt height and bumper inset as fractions of each hull's height and length.
const SIDE_LAMP_BELTS := {
	SALOON: Vector2(.32,.235), CITY_BUS: Vector2(.285,.11),
	PANEL_VAN: Vector2(.38,.22), CAB: Vector2(.38,.19),
}
const HIGH_LANES := [
	[PANEL_VAN, Vector3(-51,118,-345), Vector3(53,135,-376), Vector3(160,147,-412), Vector3(262,162,-443), 52., 9., .32],
	[CITY_BUS, Vector3(282,151,-469), Vector3(170,139,-461), Vector3(58,123,-456), Vector3(-54,112,-445), 50., 6., .14],
	[CAB, Vector3(66,74,-288), Vector3(25,78,-252), Vector3(-14,77,-219), Vector3(-56,80,-183), 46., 6., .37],
	[SALOON, Vector3(20,157,-399), Vector3(170,177,-444), Vector3(322,194,-492), Vector3(470,214,-537), 48., 7., .56],
	[SALOON, Vector3(299,86,-198), Vector3(232,88,-211), Vector3(154,92,-222), Vector3(73,101,-231), 49., 8., .25],
	[SALOON, Vector3(-63,136,-549), Vector3(-4,150,-549), Vector3(51,155,-533), Vector3(110,162,-513), 48., 6., .45],
	[PANEL_VAN, Vector3(135,96,-483), Vector3(226,117,-452), Vector3(318,133,-424), Vector3(406,154,-393), 49., 7., .62],
]

const QUAY_LANES := [
	[CAB, Vector3(4,26,-87), Vector3(82,32,-80), Vector3(161,38,-65), Vector3(238,39,-49), 58., 3., .65],
	[PANEL_VAN, Vector3(92,26,-227), Vector3(66,25,-206), Vector3(28,21,-180), Vector3(-8,20,-149), 48., 3., .29],
	[SALOON, Vector3(-24,8,-62), Vector3(48,12,-58), Vector3(128,16,-48), Vector3(216,18,-36), 42., 5., .48],
	[CAB, Vector3(196,2,-54), Vector3(124,4,-64), Vector3(52,3,-72), Vector3(-16,1,-86), 44., 14., .58],
]

# Guide-curve index, hull, seconds already under way at the cut, livery.
const EXTRAS := [
	[0, SALOON, 2., .62],
	[1, PANEL_VAN, 13., .46],
	[2, SALOON, 12.5, .26],
	[3, CAB, 15., .62],
	[4, PANEL_VAN, 1.75, .47],
	[5, CAB, 12.5, .36],
	[6, SALOON, 1.5, .32],
	[7, SALOON, 13., .24],
	[7, PANEL_VAN, 23., .41],
	[8, CAB, 13., .55],
]

func _init() -> void:
	var harbour_lanes := HIGH_LANES + QUAY_LANES
	routes = ROUTES + harbour_lanes
	for departure: Array in EXTRAS:
		var route: Array = harbour_lanes[departure[0]].duplicate()
		route[0] = departure[1]
		route[6] = departure[2]
		route[7] = departure[3]
		routes.append(route)

func _ready() -> void:
	trail_seconds = 2.3
	super()
	var finish := ShaderMaterial.new()
	finish.shader = NIGHT_FINISH
	finish.set_shader_parameter(&"coachwork", PAINT.get_shader_parameter(&"coachwork"))
	finish.set_shader_parameter(&"paint_relief", PAINT_RELIEF)
	var upper_ribbon := (TAIL_LIGHT as ShaderMaterial).duplicate() as ShaderMaterial
	upper_ribbon.set_shader_parameter(&"ribbon_width", 1.45)
	upper_ribbon.set_shader_parameter(&"ribbon_energy", 1.15)
	for i in range(ROUTES.size(), vehicles.size()):
		var craft := vehicles[i]
		var hull := craft.get_aabb()
		var belt: Vector2 = SIDE_LAMP_BELTS[craft.mesh]
		var inset := hull.size.z * belt.y
		craft.material_override = finish
		craft.set_instance_shader_parameter(&"navigation_sockets", Vector4(
			hull.position.y + hull.size.y * belt.x, hull.end.z - inset,
			hull.position.z + inset, hull.size.x * .5))
		_ribbons[i].material_override = upper_ribbon
		_ribbons[i].show()
