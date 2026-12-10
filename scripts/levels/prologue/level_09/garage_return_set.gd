extends Node3D
## The return uses the authored 0-2 garage with the vehicle entrance open to a short ramp.

const AREA := preload("res://scripts/levels/prologue/level_02/parking_garage_area.gd")
const ART := AREA.GARAGE_ART
const MATERIALS := AREA.MAINTENANCE
const ATMOSPHERE := preload("res://scripts/dream/scene_atmosphere_fx.gd")
const CELL_PIXELS := 32.0
const APPROACH_DEPTH := 10.0
const CEILING_UNDERSIDE := AREA.CEILING_HEIGHT - .02
const CEILING_THICKNESS := .16

var environment: Environment
# The 0-2 builder records floor and wall footprints here while building the set.
var collision_root: Node2D
var _shutter: Node3D
var _shutter_fraction := -1.0


func _ready() -> void:
	var floor := _group(&"Floor")
	var walls := _group(&"Walls")
	var ceiling_lights := _group(&"CeilingLights")
	var portals := _group(&"Portals")
	collision_root = Node2D.new()
	var garage := AREA.new(self, floor, walls)
	garage.build_floor()
	garage.build_walls()
	collision_root.free()
	collision_root = null
	garage.build_lighting(ceiling_lights)
	ART.build_portals(portals, AREA.ENTRY, AREA.EXIT)
	_shutter = ART.build_vehicle_entry(portals, AREA.VEHICLE_RECESS)
	var slab := floor.get_node(^"MainSlab") as MeshInstance3D
	var ceiling := MATERIALS.concrete(false)
	ceiling.set_shader_parameter("concrete_colour", Color("515754"))
	ceiling.set_shader_parameter("wetness", .13)
	# Keep the main hall open overhead just like formal 0-2 so the top-down gameplay camera
	# has an unobstructed view; only the dark entrance approach tunnel beyond the shutter keeps a roof.
	_build_approach(slab.material_override as ShaderMaterial, ceiling)
	_mark_vehicle_entrance(portals)
	set_shutter_fraction(0.0)
	environment = _garage_environment()


func set_shutter_fraction(value: float) -> void:
	var opened := clampf(value, 0.0, 1.0)
	if is_equal_approx(opened, _shutter_fraction):
		return
	_shutter_fraction = opened
	ART.lower_vehicle_shutter(_shutter, 1.0 - opened)


func _group(label: StringName) -> Node3D:
	var group := Node3D.new()
	group.name = label
	add_child(group)
	return group


func _build_ceiling(ceiling: Node3D, finish: Material) -> void:
	for section: Rect2i in AREA.SECTIONS:
		# Match the floor footprint exactly and let the walls meet the underside.
		var center := Vector2(section.position) + Vector2(section.size) * .5 - Vector2(.5, .5)
		MATERIALS.box(ceiling, "ConcreteCeiling", Vector3(section.size.x, CEILING_THICKNESS, section.size.y),
			Vector3(center.x, CEILING_UNDERSIDE + CEILING_THICKNESS * .5, center.y), finish)


func _build_approach(floor_finish: ShaderMaterial, ceiling_finish: Material) -> void:
	var back := _shutter.get_node(^"BlackInteriorBack") as MeshInstance3D
	back.position.z = -APPROACH_DEPTH
	for child in _shutter.get_children():
		var part := child as MeshInstance3D
		if part != null and part != back and part.material_override == back.material_override:
			part.hide()

	var width := float(AREA.VEHICLE_RECESS.size.x)
	var lane := floor_finish.duplicate() as ShaderMaterial
	lane.set_shader_parameter("main_road", Vector4(_shutter.position.x - width * .5,
		_shutter.position.z - APPROACH_DEPTH, _shutter.position.x + width * .5, _shutter.position.z))
	MATERIALS.box(_shutter, "ApproachSlab", Vector3(width, .12, APPROACH_DEPTH),
		Vector3(0.0, -.06, -APPROACH_DEPTH * .5), lane)
	var concrete := MATERIALS.concrete(false)
	for side: float in [-1.0, 1.0]:
		MATERIALS.box(_shutter, "ApproachWall", Vector3(.18, AREA.CEILING_HEIGHT, APPROACH_DEPTH),
			Vector3(side * (width * .5 + .09), AREA.CEILING_HEIGHT * .5, -APPROACH_DEPTH * .5), concrete)
	MATERIALS.box(_shutter, "ApproachCeiling", Vector3(width + .36, CEILING_THICKNESS, APPROACH_DEPTH),
		Vector3(0.0, CEILING_UNDERSIDE + CEILING_THICKNESS * .5, -APPROACH_DEPTH * .5), ceiling_finish)
	var fixture := MATERIALS.cold_fixture(_shutter, "ApproachFluorescent", Vector3(-.82, 2.42, -3.35), 1)
	var light := fixture.get_node(^"ColdPool") as OmniLight3D
	light.light_color = Color("b5c8b4")
	light.light_energy = 1.28


func _mark_vehicle_entrance(portals: Node3D) -> void:
	# Repeat the existing B2 marker on the wall beside the vehicle opening.
	var plate := portals.get_node(^"SignPlate").duplicate() as MeshInstance3D
	plate.name = "VehicleB2Plate"
	plate.position = _shutter.position + Vector3(3.27, 1.94, .145)
	portals.add_child(plate)
	var sign := portals.get_node(^"Wayfinding").duplicate() as Label3D
	sign.name = "VehicleB2Sign"
	sign.position = plate.position + Vector3(0.0, 0.0, .032)
	portals.add_child(sign)


func _garage_environment() -> Environment:
	# Configure the same environment as 0-2 off-tree. The director assigns it
	# to the garage camera when the ride reaches the tunnel.
	var host := Node3D.new()
	var lighting := Node3D.new()
	lighting.name = "Lighting"
	host.add_child(lighting)
	var world_environment := WorldEnvironment.new()
	world_environment.name = "WorldEnvironment"
	world_environment.environment = Environment.new()
	lighting.add_child(world_environment)
	MATERIALS.configure_environment(host)
	var result := world_environment.environment
	host.free()
	result.background_color = Color.BLACK
	result.ambient_light_color = Color("a7b3a8")
	result.ambient_light_energy = .057
	ATMOSPHERE.enable_local_volumetric_fog(result)
	return result
