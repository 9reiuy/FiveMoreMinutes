extends Node3D
## The last shot carries the live deck, its passengers and the gameplay camera together.
## The city and guideway are anchored in world space when the car clears the shaft.
const CITY := preload("res://art/h06_lift_exterior/skyline.tscn")
const TRACK := preload("res://art/h06_lift_exterior/guideway.tscn")
const STEELWORK := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const CAMERA_GLOW := preload("res://scripts/dream/explosion_camera_glow.gd")
const NIGHT := preload("res://art/h06_lift_exterior/night.tres")
const CITY_FOCUS := preload("res://art/h06_lift_exterior/city_focus.tres")
const DECK_IN_SHOT := Vector3(-35.8, -34.6, -98.0)
const CITY_FAR := 2760.0
const LENS := 42.0
const PITCH := -8.8
const WHEEL_RADIUS := 0.47
const BRACE_STATIONS: Array[float] = [2.85, 7.65, 11.05, 16.72]

signal brace_approaching(index: int)

var city: Node3D
var guideway: Node3D
var _traffic: Node3D
var _deck: MeshInstance3D
var _deck_exposure_before: Variant
var _rider_lighting: Dictionary[Sprite3D, Variant] = {}
var _stain_lighting: Dictionary[ShaderMaterial, Variant] = {}
var axles: Array[Node3D] = []
var wall_shoes: Array[Node3D] = []
var active := false
var _map: Node3D
var _camera: Camera3D
var _origin: Vector3
var _distance_at_cut := 0.0
var _next_brace := 0
var _camera_before: Transform3D
var _previous_environment: Environment
var _previous_attributes: CameraAttributes
var _previous_far := 0.0
var _previous_fov := 0.0
var _hidden_nodes: Array[Node] = []
var _indoor_dust: Node
var _indoor_optics: Node3D
var _optics_was_processing := false
var _city_scattering: Dictionary[Light3D, float] = {}

func prepare(lift: Node3D, deck: Rect2) -> void:
	name = "ExteriorRide"
	var deck_center := deck.get_center()
	transform.basis = Basis(Vector3.UP, deg_to_rad(-22.0))
	position = Vector3(deck_center.x, 0, deck_center.y) - basis * DECK_IN_SHOT
	city = CITY.instantiate()
	# The skyline and its guideway are outside the playable deck. Deck blood
	# remains attached to the real platform when the exterior shot begins.
	city.set_meta(&"surface_blood_excluded", true)
	_traffic = city.get_node("AirTraffic")
	_deck = lift.get_node("OnePieceBattleDeck")
	for source: Light3D in city.get_node("StreetMist").find_children("*", "Light3D", true, false):
		_city_scattering[source] = source.light_volumetric_fog_energy
	add_child(city)
	# Place the actual railheads in the carriage coordinate system. The city
	# anchors the fixed guideway. Only the car and its wheelsets move with us.
	guideway = TRACK.instantiate()
	city.add_child(guideway)
	var slope := Basis(Vector3.RIGHT, atan(lift.GUIDE_GRADE))
	var guide_axis := Vector3(deck_center.x - lift.RAIL_HALF_GAUGE, lift.guide_axis_height(deck_center.y), deck_center.y)
	guideway.transform = transform.affine_inverse() * Transform3D(slope, guide_axis + slope.y * lift.RAIL_HEAD_TOP)
	_build_trackside_braces(lift.GUIDE_GRADE)
	_build_running_gear(lift, deck)
	var rim := DirectionalLight3D.new()
	rim.name = "CityRim"
	rim.rotation_degrees = Vector3(-42, 149, 0)
	rim.light_color = Color("c8c8b8")
	rim.light_energy = 0.105
	rim.light_volumetric_fog_energy = 0.08
	_city_scattering[rim] = rim.light_volumetric_fog_energy
	rim.shadow_enabled = false
	add_child(rim)
	hide()
	if DisplayServer.get_name() != "headless":
		_prepare_first_frame()

func _build_trackside_braces(grade: float) -> void:
	# These steel outriggers are fixed to the incline. Passing close to the lens
	# gives them fast parallax while the deck and distant skyline move slowly.
	var rack := Node3D.new()
	rack.name = "TracksideBraces"
	city.add_child(rack)
	var uphill := basis.inverse() * Vector3(0.0, grade, -1.0)
	var steel: StandardMaterial3D = STEELWORK.materials().steel_dark.duplicate()
	steel.albedo_color = Color("080a0a")
	steel.roughness = 0.98
	steel.metallic_specular = 0.0
	var clearance := Basis(Vector3.RIGHT, deg_to_rad(PITCH)) * Vector3.FORWARD * 0.12
	_add_outrigger(rack, steel, clearance + uphill * BRACE_STATIONS[0], "WestCantilever", -1.05, 0.029, 0.013, -9.0, true)
	_add_outrigger(rack, steel, clearance + uphill * BRACE_STATIONS[1], "SpliceBeam", -1.05, 1.05, 0.010, 6.0)
	_add_outrigger(rack, steel, clearance + uphill * BRACE_STATIONS[2], "EastCantilever", 1.05, -0.018, 0.016, 12.0, true)
	_add_outrigger(rack, steel, clearance + uphill * BRACE_STATIONS[3], "RakedGirder", -1.05, 1.05, 0.015, -7.0)

func _add_outrigger(rack: Node3D, steel: Material, at: Vector3, label: String,
		start_x: float, end_x: float, web_height: float, rake: float, with_knee := false) -> void:
	var section := STEELWORK.MeshBuilder.new()
	var middle := Vector3((start_x + end_x) * 0.5, 0.0, 0.0)
	var span := absf(end_x - start_x)
	section.box(steel, middle, Vector3(span, web_height, 0.009))
	for side: float in [-1.0, 1.0]:
		section.box(steel, middle + Vector3.UP * side * (web_height * 0.5 + 0.0015),
				Vector3(span, 0.003, 0.020))
	if with_knee:
		var tip := Vector3.RIGHT * end_x
		var knee := tip + Vector3(signf(start_x) * 0.055, -0.034, 0.0)
		section.bar(steel, tip, knee, 0.008)
		section.bar(steel, knee, Vector3(start_x, knee.y, 0.0), 0.009)
	else:
		section.box(steel, Vector3(0.024, 0.0, 0.0), Vector3(0.032, web_height + 0.012, 0.024))
	var beam := MeshInstance3D.new()
	beam.name = label
	beam.mesh = section.bake()
	beam.position = at
	beam.rotation.z = deg_to_rad(rake)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rack.add_child(beam)

func _prepare_first_frame() -> void:
	# Let the city materials, night sky and fog render once as the arena is
	# prepared. Its first public frame is the cut from the shaft.
	var view := SubViewport.new()
	view.size = Vector2i(128, 72)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	city.reparent(view, false)
	var lens := Camera3D.new()
	lens.fov = LENS
	lens.far = CITY_FAR
	lens.rotation.x = deg_to_rad(PITCH)
	lens.environment = NIGHT
	lens.attributes = CITY_FOCUS
	view.add_child(lens)
	RenderingServer.frame_post_draw.connect(_store_prepared_city.bind(view), CONNECT_ONE_SHOT | CONNECT_DEFERRED)

func _store_prepared_city(view: SubViewport) -> void:
	if city.get_parent() != view: return
	city.reparent(self, false)
	view.queue_free()

func _build_running_gear(lift: Node3D, deck: Rect2) -> void:
	var gear := Node3D.new()
	gear.name = "Undercarriage"
	add_child(gear)
	gear.transform = transform.affine_inverse()
	var wheel := STEELWORK.MeshBuilder.new()
	wheel.cylinder(lift.guide_material, Vector3(0, -.29, 0), WHEEL_RADIUS, .58)
	wheel.cylinder(lift.rim_material, Vector3(0, .285, 0), WHEEL_RADIUS + .06, .075)
	wheel.cylinder(lift.carriage_paint, Vector3(0, -.33, 0), .28, .72)
	wheel.box(lift.guide_material, Vector3(.14, .401, 0), Vector3(.19, .028, .065))
	var wheel_mesh := wheel.bake()
	var frame := STEELWORK.MeshBuilder.new()
	for channel: Node3D in [guideway.get_node("WestTrack"), guideway.get_node("EastTrack")]:
		var track_frame := transform * guideway.transform * channel.transform
		for z: float in [deck.position.y + 2.35, deck.end.y - 5.8]:
			var along := (z - track_frame.origin.z) / track_frame.basis.z.z
			for offset: float in [-1.04, 1.04]:
				var axle := Node3D.new()
				gear.add_child(axle)
				axle.transform = track_frame.translated_local(Vector3(0, WHEEL_RADIUS, along + offset))
				var face := MeshInstance3D.new()
				face.mesh = wheel_mesh
				face.rotation.z = -PI * .5
				axle.add_child(face)
				axles.append(axle)
			var seat := track_frame * Vector3(0, .84, along)
			frame.bar(lift.carriage_paint, track_frame * Vector3(0, .84, along - 1.28),
					track_frame * Vector3(0, .84, along + 1.28), .40)
			frame.bar(lift.guide_material, seat, Vector3(seat.x, -.62, seat.z), .54)
	_build_carriage_shell(frame, lift, deck)
	_build_wall_shoes(gear, frame, lift, deck)
	var truss := MeshInstance3D.new()
	truss.name = "LoadFrame"
	truss.mesh = frame.bake()
	gear.add_child(truss)

func _build_wall_shoes(gear: Node3D, frame: RefCounted, lift: Node3D, deck: Rect2) -> void:
	for side: float in [-1.0, 1.0]:
		var slot: Node3D = guideway.get_node("WestWallChannel" if side < 0.0 else "EastWallChannel")
		var axis := transform * guideway.transform * slot.transform
		for z: float in [deck.position.y + 3.65, deck.end.y - 5.55]:
			var along := (z - axis.origin.z) / axis.basis.z.z
			var slide := Node3D.new()
			slide.name = "WallShoe"
			gear.add_child(slide, true)
			slide.transform = axis.translated_local(Vector3(side*.66, 1.995, along))
			wall_shoes.append(slide)
			# The head is taller than the opening, the neck fits between the lips.
			# The two wear faces allow a small running clearance under the roof.
			lift.M.box(slide, "CapturedHead", Vector3(.70,.87,2.36), Vector3.ZERO, lift.guide_material)
			lift.M.box(slide, "Neck", Vector3(1.33,.31,1.68), Vector3(-side*.88,0,0), lift.carriage_paint)
			lift.M.box(slide, "Mount", Vector3(.46,.85,2.25), Vector3(-side*1.58,0,0), lift.rim_material)
			var joint := slide.transform * Vector3(-side*1.58,0,0)
			var socket := Vector3(joint.x,-.57,joint.z)
			frame.bar(lift.guide_material, joint, socket, .53)
			frame.box(lift.carriage_paint, socket, Vector3(.73,.48,1.64))
			if z > deck.get_center().y:
				var lamp := OmniLight3D.new()
				lamp.name = "ShoeInspectionLamp"
				lamp.position = Vector3(-side*1.75, .72, 1.50)
				lamp.light_color = Color("e3bd85")
				lamp.light_energy = 0.44
				lamp.omni_range = 5.2
				lamp.light_volumetric_fog_energy = 0.0
				slide.add_child(lamp)
				lift.M.box(slide, "InspectionLens", Vector3(.24,.14,.17),
					lamp.position - Vector3.UP*.09, lift.deck_light)

func _build_carriage_shell(frame: RefCounted, lift: Node3D, deck: Rect2) -> void:
	# A level deck on an incline has a wedge-shaped carriage. Its lower sill
	# follows the running surfaces, with access to the bogies on either side.
	var front := deck.position.y + 2.85
	var rear := deck.end.y - 4.12
	var front_roof := deck.position.y + .65
	var rear_roof := deck.end.y - .65
	var roof_y := -.74
	var clearance: float = (lift.RAIL_HEAD_TOP + .93) * Vector2(1.0, lift.GUIDE_GRADE).length()
	var nose_y: float = lift.guide_axis_height(front) + clearance
	var tail_y: float = lift.guide_axis_height(rear) + clearance
	var left := deck.position.x + .78
	var right := deck.end.x - .78
	var steel: Material = STEELWORK.materials()["steel_mid"]
	for x: float in [left, right]:
		var outward := Vector3.LEFT if x == left else Vector3.RIGHT
		var a := Vector3(x, roof_y, front_roof)
		var b := Vector3(x, roof_y, rear_roof)
		var c := Vector3(x, tail_y, rear)
		var d := Vector3(x, nose_y, front)
		frame.quad(steel, a, b, c, d, outward)
		frame.bar(lift.rim_material, d, c, .25)
		for t: float in [.22, .48, .74]:
			frame.bar(lift.rim_material, a.lerp(b,t), d.lerp(c,t), .16)
	for end: Array in [[front_roof, front, nose_y, Vector3.FORWARD], [rear_roof, rear, tail_y, Vector3.BACK]]:
		var a := Vector3(left, roof_y, end[0])
		var b := Vector3(right, roof_y, end[0])
		var c := Vector3(right, end[2], end[1])
		var d := Vector3(left, end[2], end[1])
		frame.quad(steel, a, b, c, d, end[3])
		frame.bar(lift.guide_material, d, c, .26)
		if end[3] == Vector3.BACK:
			for t: float in [.13,.36,.64,.87]:
				frame.bar(lift.rim_material, a.lerp(b,t), d.lerp(c,t), .22)
			for t: float in [.3,.72]:
				frame.bar(lift.rim_material, a.lerp(d,t), b.lerp(c,t), .15)
			for t: float in [.09,.91]:
				var lamp_at := a.lerp(b,t).lerp(d.lerp(c,t), .31)
				frame.box(lift.deck_light, lamp_at + Vector3.BACK*.11, Vector3(.43,.074,.13))

func _enter_carriage_shadow(world: Node3D) -> void:
	_deck_exposure_before = _deck.get_instance_shader_parameter(&"skyward_exposure")
	_deck.set_instance_shader_parameter(&"skyward_exposure", 0.13)
	var bridges: Array = [world.player_depth_bridge]
	if is_instance_valid(world.blockout.evacuation):
		bridges.append_array(world.blockout.evacuation.bridges)
	for bridge: Node3D in bridges:
		if not is_instance_valid(bridge): continue
		var sprite := bridge.get("actor_sprite") as Sprite3D
		if not is_instance_valid(sprite): continue
		_rider_lighting[sprite] = sprite.get_instance_shader_parameter(&"office_power_cut")
		sprite.set_instance_shader_parameter(&"office_power_cut", true)
	# The ground captures have their own visibility floor for combat. Each
	# material belongs to a pool slot. Release its original value on return.
	for bridge: Node in world.actor_depth_bridges_root.get_children():
		if not bridge.has_meta(&"blood_ground_capture_pool_slot") or not bridge.is_visible_in_tree(): continue
		var blood := bridge.get("blood_material") as ShaderMaterial
		if not blood or _stain_lighting.has(blood): continue
		_stain_lighting[blood] = [blood.get_shader_parameter(&"dark_glow_strength"), blood.get_shader_parameter(&"blood_albedo")]
		blood.set_shader_parameter(&"blood_albedo", Color("4c3a30"))
		blood.set_shader_parameter(&"dark_glow_strength", 0.002)

func begin(world: Node3D, lift_distance: float) -> void:
	if active: return
	if city.get_parent() is SubViewport: _store_prepared_city(city.get_parent())
	_map = world
	_camera = world.camera_3d
	_origin = world.position
	_distance_at_cut = lift_distance
	_next_brace = 0
	_camera_before = _camera.transform
	_previous_environment = CAMERA_GLOW.scene_environment(_camera)
	_previous_attributes = _camera.attributes
	_previous_far = _camera.far
	_previous_fov = _camera.fov
	var arena_gate: Array = world.blockout.gates.get("arena", [])
	var covers: Node3D = world.room_visibility.cover_root if is_instance_valid(world.room_visibility) else null
	# The shaft fixtures own a short-range atmospheric override while active.
	# Release the camera for this shot, then resume their process on reset.
	_indoor_optics = world.get_node_or_null("OfficeLightOptics")
	if is_instance_valid(_indoor_optics):
		_optics_was_processing = _indoor_optics.is_processing()
		_indoor_optics.set_process(false)
	for node: Node in [world.blockout.wall_root, world.blockout.lights_root, world.run_interface.ui_layer, _indoor_optics, world.get_node_or_null("Lighting/KeyLight"),
			covers, arena_gate[1] if not arena_gate.is_empty() else null]:
		if is_instance_valid(node) and node.visible:
			_hidden_nodes.append(node)
			node.hide()
	var dust := world.floor_root.get_node_or_null("IndoorDust") as Node
	if is_instance_valid(dust) and dust.enabled:
		_indoor_dust = dust
		dust.set_enabled(false)
	var fixed_city := city.global_transform
	city.top_level = true
	city.global_transform = fixed_city
	var gameplay_environment := _previous_environment
	if gameplay_environment == null:
		gameplay_environment = _camera.get_world_3d().environment
	CAMERA_GLOW.set_scene_environment(_camera, _exterior_environment(gameplay_environment))
	for source: Light3D in _city_scattering:
		source.light_volumetric_fog_energy = _city_scattering[source]
	_camera.far = CITY_FAR
	_camera.fov = LENS
	_camera.attributes = CITY_FOCUS
	_enter_carriage_shadow(world)
	_traffic.set_time(0.0)
	active = true
	show()
	lock_camera()

func _exterior_environment(gameplay: Environment) -> Environment:
	var environment := NIGHT.duplicate() as Environment
	if gameplay == null:
		return environment
	for property: Dictionary in gameplay.get_property_list():
		var key: String = property.name
		var copy_fog := gameplay.volumetric_fog_enabled and key.begins_with("volumetric_fog_")
		# Outside, the long view needs its own coverage and fixed fog samples.
		# Jittered slices make whole patches of illuminated air pulse during the climb.
		if key.begins_with("glow_") or (copy_fog and key not in ["volumetric_fog_length", "volumetric_fog_sky_affect", "volumetric_fog_temporal_reprojection_enabled"]):
			environment.set(key, gameplay.get(key))
	return environment

func advance(distance: float, grade: float, ride_seconds: float, sound_lead_metres: float = 0.0) -> void:
	_traffic.set_time(ride_seconds)
	var travel := distance - _distance_at_cut
	while _next_brace < BRACE_STATIONS.size() and travel + sound_lead_metres >= BRACE_STATIONS[_next_brace]:
		if is_visible_in_tree() and travel <= BRACE_STATIONS[_next_brace] + 0.12:
			brace_approaching.emit(_next_brace)
		_next_brace += 1
	_map.position = _origin + _map.basis * Vector3(0.0, grade * travel, -travel)
	var turn := -travel * Vector2(1.0, grade).length() / WHEEL_RADIUS
	for axle in axles:
		axle.rotation.x = atan(grade) + turn
	lock_camera()

func lock_camera() -> void:
	_camera.global_transform = global_transform * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(PITCH)), Vector3.ZERO)

func restore() -> void:
	if not active: return
	active = false
	hide()
	_traffic.set_time(0.0)
	_deck.set_instance_shader_parameter(&"skyward_exposure", _deck_exposure_before)
	for sprite: Sprite3D in _rider_lighting:
		if is_instance_valid(sprite):
			sprite.set_instance_shader_parameter(&"office_power_cut", _rider_lighting[sprite])
	_rider_lighting.clear()
	for blood: ShaderMaterial in _stain_lighting:
		var original: Array = _stain_lighting[blood]
		blood.set_shader_parameter(&"dark_glow_strength", original[0])
		blood.set_shader_parameter(&"blood_albedo", original[1])
	_stain_lighting.clear()
	_map.position = _origin
	city.top_level = false
	city.transform = Transform3D.IDENTITY
	_camera.transform = _camera_before
	CAMERA_GLOW.set_scene_environment(_camera, _previous_environment)
	_camera.far = _previous_far
	_camera.fov = _previous_fov
	_camera.attributes = _previous_attributes
	_previous_attributes = null
	for node in _hidden_nodes:
		if is_instance_valid(node): node.show()
	_hidden_nodes.clear()
	if is_instance_valid(_indoor_optics): _indoor_optics.set_process(_optics_was_processing)
	_indoor_optics = null
	if is_instance_valid(_indoor_dust): _indoor_dust.set_enabled(true)
	_indoor_dust = null
	_camera = null
	_map = null

