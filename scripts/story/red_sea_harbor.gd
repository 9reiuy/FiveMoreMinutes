extends Node3D
## A fixed-lens harbor vista. The walking strip belongs to the sloping
## breakwater mesh, and the camera travels a short rail to the overlook.

const MORSE := preload("res://scripts/preview/coast_morse_sequence.gd")
const METROPOLIS := preload("res://scripts/story/red_sea_metropolis.gd")
const SEAWALL_BAFFLES := preload("res://scripts/story/red_sea_seawall_baffles.gd")
const PIXEL_SHADOW := preload("res://scripts/dream/staged_sprite_shadow.gd")
const TRAVELER_SOLE_OFFSET := Vector2(0.0, 16.0)
const LOOKOUT_X := 846.0
const ENTRY_X := 1040.0
const SHORE_TURN := Vector2(828.0, 0.72)
const OUTFALL_WALK_SPEED := 5.8
const CYCLE := 24.0
const DARK_START := 10.0
const DARK_END := 16.0
const SEARCHLIGHT_SCATTER_LAYER := 1 << 5
const RETAINING_WALL_LAYER := 1 << 6
const SHORE_GROUND_LAYER := 1 << 7

@onready var harbor := $HarborGeometry
@onready var camera: Camera3D = $HarborCamera
@onready var walker := $WalkerCapture/CoastWalker
@onready var character: Sprite3D = $Traveler
@onready var foreshore := $Foreshore
@onready var outfall_mouth := to_local($HarborGeometry/AbandonedOutfall/OutfallLanding.global_position)
@onready var outfall_inside := to_local($HarborGeometry/AbandonedOutfall/OutfallInside.global_position)
var signal_nodes: Array[MeshInstance3D] = []
var rooftop_markers: Array[MeshInstance3D] = []
var sequence := MORSE.new()
var walk_position := Vector2(ENTRY_X, 0.72)
var player_position: Vector3
var shore_turn: Vector3
var approach_length := 0.0
var outfall_route_length := 0.0
var outfall_distance := 0.0
var outfall_lip_distance := 0.0
var camera_reveal := 0.0
var moon_visibility := 1.0
var signal_complete := false
var tide_reflection := preload("res://scripts/story/red_sea_tide_reflection.gd").new()
var clock := 0.0
var surfaces: Array[ShaderMaterial] = []
var metropolis: Node3D
var seawall_baffles: Node3D
var beacon_material := StandardMaterial3D.new()
var traveler_shadow: Sprite3D

func _ready() -> void:
	$OuterDocks.bind_flights()
	_place_outfall_lighting()
	_place_inspection_lights()
	_place_searchlights()
	surfaces.assign([$Overcast.environment.sky.sky_material, $Tide.material_override])
	surfaces.append($Foreshore/BreakingSurf.material_override)
	surfaces.append($Foreshore/WindBreakingCrests.material_override)
	var bank: MeshInstance3D = $Foreshore/RevetmentWalkSurface
	# The opaque underside closes the coast mesh. A camera under the sea
	# would see that cap before the above-water harbor.
	bank.layers = SHORE_GROUND_LAYER
	for i in bank.mesh.get_surface_count():
		var material := bank.get_active_material(i) as ShaderMaterial
		if material and material.shader == preload("res://shaders/preview/red_sea_littoral_ground.gdshader"):
			surfaces.append(material)
	_configure_tide($Tide.material_override)
	character.texture = $WalkerCapture.get_texture()
	traveler_shadow = PIXEL_SHADOW.attach(character)
	traveler_shadow.offset = TRAVELER_SOLE_OFFSET
	camera.rotation.x = atan(87.0 / 730.0)
	camera.fov = rad_to_deg(2.0 * atan(205.0 / 730.0))
	var lens_focus := CameraAttributesPractical.new()
	lens_focus.dof_blur_far_enabled = true
	lens_focus.dof_blur_far_distance = 1180.0
	lens_focus.dof_blur_far_transition = 920.0
	lens_focus.dof_blur_near_enabled = false
	lens_focus.dof_blur_amount = 0.014
	camera.attributes = lens_focus
	sequence.configure("S")
	metropolis = METROPOLIS.new()
	metropolis.build()
	add_child(metropolis)
	seawall_baffles = SEAWALL_BAFFLES.new()
	seawall_baffles.build()
	add_child(seawall_baffles)
	_add_roof_lamps()
	shore_turn = foreshore.walking_point(SHORE_TURN)
	approach_length = Vector2(shore_turn.x,shore_turn.z).distance_to(Vector2(outfall_mouth.x,outfall_mouth.z))
	outfall_route_length = approach_length + outfall_mouth.distance_to(outfall_inside)
	var lip := to_local($HarborGeometry/AbandonedOutfall/OutfallLip.global_position)
	outfall_lip_distance = approach_length + outfall_mouth.distance_to(lip)
	_place_walker()
	_update_camera()
	_update_weather()
	add_child(tide_reflection)
	tide_reflection.configure(get_world_3d(), $Tide, camera, $Overcast.environment,
		SEARCHLIGHT_SCATTER_LAYER | SHORE_GROUND_LAYER)

func _place_outfall_lighting() -> void:
	var mount: Marker3D = $HarborGeometry/AbandonedOutfall/OutfallWorkLightMount
	var task_light: SpotLight3D = $OutfallWorkLight
	task_light.global_position = mount.global_position
	task_light.look_at(mount.to_global(Vector3(-1.12, -4.60, -2.09)), Vector3.UP)
	# A weak return from the wet apron reaches the first section of the barrel.
	var apron_bounce: SpotLight3D = $OutfallApronBounce
	apron_bounce.global_position = mount.to_global(Vector3(6.4, -6.30, .78))
	apron_bounce.look_at(mount.to_global(Vector3(6.4, -4.76, -3.68)), Vector3.UP)

func _place_inspection_lights() -> void:
	var fixtures: Node3D = $HarborGeometry/SeawallInspection
	for station: String in ["Near", "Far", "Gallery", "Crown"]:
		var light: SpotLight3D = $WardLighting.get_node(station + "InspectionLight")
		var mount: Marker3D = fixtures.get_node(station + "InspectionMount")
		light.global_transform = mount.global_transform
	$WingInspectionWash.global_transform = fixtures.get_node("WingWashMount").global_transform

	# Give the large concrete planes a common shadow baseline. The overview's
	# cloud key still lights the water-facing steel, city and shore.
	$HarborGeometry/FlaredSeaPiers/PierConcrete.layers = RETAINING_WALL_LAYER
	$HarborGeometry/QuaySuperstructure/QuayUpperConcrete.layers = RETAINING_WALL_LAYER
	$HarborGeometry/QuaySuperstructure/QuayUpperRib.layers = RETAINING_WALL_LAYER
	$Cloudlight.light_cull_mask &= ~RETAINING_WALL_LAYER

func _place_searchlights() -> void:
	var frames: Node3D = $HarborGeometry/QuayLightingFrames
	for station: String in ["Near", "Middle", "Far"]:
		var mount: Marker3D = frames.get_node(station + "LampMount")
		var light: SpotLight3D = $QuaySearchlights.get_node(station + "Flood")
		var spray: FogVolume = $QuaySearchlights.get_node(station + "FloodSpray")
		var core: MeshInstance3D = $QuaySearchlights.get_node(station + "FloodCore")
		light.global_transform = mount.global_transform
		var direction := -mount.global_basis.z
		var fog_material := spray.material as ShaderMaterial
		fog_material.set_shader_parameter("origin", mount.global_position)
		fog_material.set_shader_parameter("direction", direction)
		fog_material.set_shader_parameter("beam_length", light.spot_range)
		spray.global_transform = mount.global_transform.translated(direction * light.spot_range * .5)

		var core_material := core.material_override as ShaderMaterial
		# Only the surveyed clear span gets the optical core. The rest is shadowed volume fog.
		var clear_distance: float = core_material.get_shader_parameter("clear_distance")
		core.layers = SEARCHLIGHT_SCATTER_LAYER
		core_material.set_shader_parameter("origin", mount.global_position)
		core_material.set_shader_parameter("direction", direction)
		core.global_transform = mount.global_transform.translated(direction * clear_distance * .5)

func _configure_tide(tide: ShaderMaterial) -> void:
	# Pass the physical toe and hull at sea level to the surf material. A
	# floating point floor or a distant facade must not kick up breakers.
	var toe: PackedVector2Array = $Foreshore.shoreline_segments()
	var hull: PackedVector2Array = $Foreshore.wreck_footprint()
	if not hull.is_empty() and hull[0].distance_squared_to(hull[-1]) > 0.0001:
		hull.append(hull[0])
	assert(toe.size() >= 2 and toe.size() <= 32 and hull.size() >= 3 and hull.size() <= 12)
	tide.set_shader_parameter("shore_count", toe.size())
	tide.set_shader_parameter("wreck_count", hull.size())
	toe.resize(32)
	hull.resize(12)
	tide.set_shader_parameter("shore_points", toe)
	tide.set_shader_parameter("wreck_points", hull)

func _add_roof_lamps() -> void:
	beacon_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon_material.disable_fog = true
	var marker_material := StandardMaterial3D.new()
	marker_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker_material.albedo_color = Color("#70a8bc")
	var disc := SphereMesh.new()
	disc.radius = 1.0
	disc.height = 2.0
	disc.radial_segments = 12
	disc.rings = 4
	for mark: Vector3 in harbor.SIGNAL_MARKS:
		var lamp := MeshInstance3D.new()
		lamp.name = "RoofBeacon%d" % (signal_nodes.size() + 1)
		lamp.mesh = disc
		lamp.material_override = beacon_material
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		$RoofSignals.add_child(lamp)
		var mount := harbor.find_child("BeaconMount%d" % signal_nodes.size(), true, false) as Marker3D
		assert(mount != null, "A built harbor tower has lost its beacon socket")
		lamp.global_position = mount.global_position
		lamp.scale = Vector3.ONE * (mark.z / 730.0 * 1.65)
		signal_nodes.append(lamp)
		var marker := MeshInstance3D.new()
		marker.name = "Standby%d" % signal_nodes.size()
		marker.mesh = disc
		marker.material_override = marker_material
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		$RoofSignals.add_child(marker)
		marker.global_position = lamp.global_position
		marker.scale = lamp.scale * 0.60
		rooftop_markers.append(marker)

func _process(delta: float) -> void:
	clock += delta
	$OuterDocks.advance(clock)
	var axis := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var before := player_position
	_advance_walk(axis, delta)
	_place_walker()
	var old_screen := camera.unproject_position(before)
	var direction := camera.unproject_position(player_position) - old_screen
	walker.advance(delta, before.distance_to(player_position), direction.normalized())
	_update_camera()
	_update_weather()
	tide_reflection.update_view(camera, delta, signal_nodes[0].visible)

func _advance_walk(axis: Vector2, delta: float) -> void:
	# The far end of the strand turns landward into the drain.
	if outfall_distance > 0.0 or (walk_position.x <= SHORE_TURN.x and axis.y < 0.0):
		var direction := clampf(axis.x - axis.y, -1.0, 1.0)
		outfall_distance = clampf(outfall_distance + direction * OUTFALL_WALK_SPEED * delta, 0.0, outfall_route_length)
		return
	walk_position.x = clampf(walk_position.x + (axis.x * 48.0 + axis.y * 65.0) * delta, SHORE_TURN.x, 1120.0)
	walk_position.y = clampf(walk_position.y + axis.x * delta * 0.33, 0.0, 1.0)

func _place_walker() -> void:
	if outfall_distance > 0.0 and outfall_distance >= approach_length:
		var inside_t := inverse_lerp(approach_length, outfall_route_length, outfall_distance)
		player_position = outfall_mouth.lerp(outfall_inside,inside_t)
	elif outfall_distance > 0.0:
		var p := shore_turn.lerp(outfall_mouth,outfall_distance/approach_length)
		player_position = foreshore.ground_point(Vector2(p.x,p.z))
	else:
		var lane := smoothstep(SHORE_TURN.x, LOOKOUT_X, walk_position.x)
		player_position = foreshore.walking_point(Vector2(walk_position.x,lerpf(SHORE_TURN.y,walk_position.y,lane)))
	# Pixel y=44 in the original 48x56 walker capture is the sole.
	character.position = player_position + camera.global_basis.y * (TRAVELER_SOLE_OFFSET.y * character.pixel_size)
	traveler_shadow.global_basis = PIXEL_SHADOW.upright_basis(camera)
	traveler_shadow.global_position = to_global(player_position)

func _update_camera() -> void:
	camera_reveal = smoothstep(0.0, 1.0, inverse_lerp(ENTRY_X, LOOKOUT_X, walk_position.x))
	camera.position = harbor.EYE + Vector3(1.7, 0.42, 2.6) * (1.0 - camera_reveal)

func can_see_roof_signals() -> bool:
	return outfall_distance <= outfall_lip_distance

func _update_weather() -> void:
	var phase := fposmod(clock, CYCLE)
	moon_visibility = 1.0 - smoothstep(DARK_START - 2.0, DARK_START, phase) * (1.0 - smoothstep(DARK_END, DARK_END + 2.0, phase))
	var window_open := phase >= DARK_START and phase < DARK_END
	var elapsed := phase - DARK_START
	var power := sequence.power_at(elapsed) if window_open else 0.0
	signal_complete = window_open and elapsed >= sequence.content_duration
	var pulse := power > 0.02
	for lamp in signal_nodes:
		lamp.visible = pulse
	for marker in rooftop_markers:
		marker.visible = not pulse
	beacon_material.albedo_color = Color("#eaf7ff") * (0.30 + 1.45 * power)
	for mat in surfaces:
		mat.set_shader_parameter("seconds", clock)
		mat.set_shader_parameter("clear_sky", moon_visibility)
	if is_instance_valid(metropolis):
		metropolis.update_atmosphere(clock, moon_visibility)
	if is_instance_valid(seawall_baffles):
		seawall_baffles.update_atmosphere(clock, moon_visibility)
