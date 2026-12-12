extends RefCounted
## Horizontal 3-bay testing facility + observation gallery co-located over 0-1 entry.

const ART := preload("res://scripts/levels/prologue/level_01/maintenance_environment.gd")
const FACILITY_ART := preload("res://scripts/levels/tutorial/tutorial_training_facility_art.gd")
const WEAR := preload("res://scripts/levels/tutorial/tutorial_surface_wear.gd")
const AUTHORED_CUTOUT := preload("res://scripts/dream/authored_occlusion_cutout.gd")
const OPTICS := preload("res://scripts/dream/office_light_optics.gd")
const GATE_SCRIPT := preload("res://scripts/story/training_gate.gd")
const TV_STATION_SCRIPT := preload("res://scripts/levels/tutorial/tutorial_tv_station.gd")
const MANNEQUIN_TEX := preload("res://art/Dream/enemy/Human body model.png")

const CELL_PIXELS := 32.0
const WALL_HEIGHT := 3.0
const WALL_LAYER := 4

const FLOOR_SECTIONS: Array[Rect2i] = [
	Rect2i(-16, 1, 6, 8),   # 0: Preparation (far left)
	Rect2i(-10, 1, 10, 8),  # 1: Movement (middle)
	Rect2i(0, 1, 8, 8),     # 2: Range (far right - overlaps 0-1 entry Room 0)
	Rect2i(-16, 9, 24, 3),  # 3: Gallery (horizontal south observation corridor z=8.5..11.5)
]

const PLAYER_SPAWN := Vector2(-13.5, 3.10) * CELL_PIXELS
const ROOM_RESTART_POSITIONS: Array[Vector2] = [
	Vector2(-13.5, 3.10) * CELL_PIXELS,
	Vector2(-8.2, 5.0) * CELL_PIXELS,
	Vector2(1.6, 5.5) * CELL_PIXELS,
]

# Horizontal dash track in Room 1 (Movement)
const START_LINE_X := -7.0 * CELL_PIXELS
const FINISH_LINE_X := -4.0 * CELL_PIXELS
const DASH_LANE_Z_MIN := 3.2 * CELL_PIXELS
const DASH_LANE_Z_MAX := 6.8 * CELL_PIXELS

# Range weapon cabinet & target in Room 2 (far right)
const CABINET_POSITION := Vector3(3.55, 0.0, 1.25)
const CABINET_PICKUP_POSITION := Vector2(3.55, 1.62) * CELL_PIXELS
const CABINET_WEAPON_HEIGHT := 1.05
# Pixel-exact match with 0-1 MaintenanceCorridor's opening_enemy at Vector2(6, 5.5) * 32.0
const TARGET_POSITION := Vector2(6.0, 5.5) * CELL_PIXELS

var world: Node3D
var root: Node3D
var collision_root: Node2D
var ceiling_lights: Node3D
var cutout: AUTHORED_CUTOUT
const GATE_EXCLUDED: Array[StringName] = [&"Indicator", &"Sill"]
const TV_EXCLUDED: Array[StringName] = [&"Screen", &"StatusLED"]
var unlit_fixture_mat: StandardMaterial3D

var gates: Dictionary = {}
var tv_stations: Array[Node3D] = []
var air_dust: MultiMeshInstance3D
var dash_strips: Dictionary = {}
var task_lights: Dictionary = {}
var zone_states: Dictionary = {}
var target_led: MeshInstance3D
var target_led_light: OmniLight3D
var target_board_mount: Node3D
var target_board_hinge: Node3D
var target_board_bullet_holes: Array[MeshInstance3D] = []
var target_board_raised := false
var _target_board_tween: Tween
var room_top_blacks: Array[Dictionary] = []
var dash_complete := false
var dash_strip_mode: StringName = &"idle"

var _blue_wall: Material
var _yellow_wall: Material
var _steel: Material
var _cabinet_body: Material
var _cabinet_backing: Material


func build(owner_world: Node3D) -> void:
	world = owner_world
	cutout = AUTHORED_CUTOUT.new()

	root = Node3D.new()
	root.name = "TutorialStageRoot"
	world.add_child(root)

	collision_root = Node2D.new()
	collision_root.name = "TutorialCollisionRoot"
	world.gameplay_world.add_child(collision_root)

	_blue_wall = cutout.material_for(FACILITY_ART.wall_material())
	_yellow_wall = cutout.material_for(FACILITY_ART.surface(1, Color("c29727")))
	_steel = cutout.material_for(WEAR.equipment_material(Color("2e4146"), 0.61))
	_cabinet_body = cutout.material_for(WEAR.equipment_material(Color("596859"), 0.68))
	_cabinet_backing = cutout.material_for(WEAR.equipment_material(Color("899083"), 0.80))

	_build_floors()
	_build_architecture()
	_build_doors_and_dividers()
	_build_stations_and_fixtures()
	_build_lights()
	_build_top_black()

	for zone in 3:
		set_zone_enabled(zone, zone == 0)
		set_room_top_black(zone, zone != 0, true)
	OPTICS.install(root, true, false, world.camera_3d)


func cleanup_deferred() -> void:
	disable_all_collisions()
	if is_instance_valid(root):
		root.hide()
		root.queue_free()
	if is_instance_valid(collision_root):
		collision_root.queue_free()


func disable_all_collisions() -> void:
	if not is_instance_valid(collision_root):
		return
	for node in collision_root.find_children("*", "CollisionObject2D", true, false):
		if node is CollisionObject2D:
			node.collision_layer = 0
			node.collision_mask = 0
	for col in collision_root.find_children("*", "CollisionShape2D", true, false):
		if col is CollisionShape2D:
			col.set_deferred("disabled", true)
	for gate: Node3D in gates.values():
		if is_instance_valid(gate) and is_instance_valid(gate.get("body")):
			gate.body.collision_layer = 0
	for station: Node3D in tv_stations:
		if is_instance_valid(station):
			if is_instance_valid(station.get("collision_body")):
				station.collision_body.collision_layer = 0
			if is_instance_valid(station.get("interaction_target")):
				station.interaction_target.set_interaction_enabled(false)


func _build_floors() -> void:
	for index in FLOOR_SECTIONS.size():
		var rect := FLOOR_SECTIONS[index]
		var finish := FACILITY_ART.floor_material(index >= 3, rect)
		var size := Vector3(rect.size.x, 0.2, rect.size.y)
		var centre := Vector3(rect.position.x + (rect.size.x - 1) * 0.5, -0.1, rect.position.y + (rect.size.y - 1) * 0.5)
		_box("FacilityFloor_%d" % index, size, centre, finish, false)

	# Horizontal yellow observation walkway along Gallery north edge
	var tread := FACILITY_ART.surface(4, Color("a98c36"))
	tread.set_shader_parameter("floor_bounds", Vector4(-16.5, 8.5, 7.5, 9.7))
	_box("YellowObservationWalkway", Vector3(24.0, 0.012, 1.15), Vector3(-4.5, 0.008, 9.07), tread, false)
	_box("WalkwayEdge", Vector3(24.0, 0.008, 0.055), Vector3(-4.5, 0.009, 9.67), FACILITY_ART.surface(5, Color("c8b36b")), false)

	var door_centers := [-13.5, -5.5, 2.0]
	for index in 3:
		_box("Bay%dYellowThreshold" % (index + 1), Vector3(2.90, 0.012, 0.50), Vector3(door_centers[index], 0.01, 8.22), tread, false)


## These slabs sit under TutorialStageRoot, outside the normal blood receivers.
func trace_death_blood_floor(from: Vector3, to: Vector3) -> Dictionary:
	var local_from := root.to_local(from)
	var local_to := root.to_local(to)
	if local_from.y < 0.0 or local_to.y >= 0.0:
		return {}
	var point := local_from.lerp(local_to, local_from.y / (local_from.y - local_to.y))
	for section in FLOOR_SECTIONS:
		var bounds := Rect2(Vector2(section.position) - Vector2.ONE * 0.5, Vector2(section.size))
		if bounds.has_point(Vector2(point.x, point.z)):
			return {"position": root.to_global(point), "normal": root.global_basis.y.normalized()}
	return {}


func _build_architecture() -> void:
	var black: Material = cutout.top_black
	# North wall (z = 0.40) + yellow corporate tiled back walls inside all 3 rooms
	_wall_with_cap("NorthOuterWall", Vector3(-4.5, 0.0, 0.40), Vector3(24.4, WALL_HEIGHT, 0.20), false)
	_spawn_collision_box(Vector2(-4.5, 0.35), Vector2(24.6, 0.30), "NorthOuterCol")

	for index in 3:
		var rect := FLOOR_SECTIONS[index]
		var cx := rect.position.x + (rect.size.x - 1) * 0.5
		_box("Bay%dYellowTiledWall" % (index + 1), Vector3(rect.size.x - 0.50, 2.30, 0.045), Vector3(cx, 1.26, 0.535), _yellow_wall, false)
		_box("Bay%dDarkSkirting" % (index + 1), Vector3(rect.size.x - 0.40, 0.19, 0.08), Vector3(cx, 0.095, 0.55), _steel, false)

	# West outer wall (x = -16.60, z = 0.30..11.72)
	_wall_with_cap("WestOuterWall", Vector3(-16.60, 0.0, 6.00), Vector3(0.20, WALL_HEIGHT, 11.44), false)
	_spawn_collision_box(Vector2(-16.65, 6.00), Vector2(0.30, 11.60), "WestOuterCol")

	# East outer wall of Range (x = 7.60, z = 0.30..8.50) + Gallery corners around Exit gate (z = 8.7..11.3)
	_wall_with_cap("EastRangeWall", Vector3(7.60, 0.0, 4.40), Vector3(0.20, WALL_HEIGHT, 8.40), true)
	_spawn_collision_box(Vector2(7.65, 4.40), Vector2(0.30, 8.40), "EastRangeCol")
	_wall_with_cap("EastGalleryWallTop", Vector3(7.60, 0.0, 8.60), Vector3(0.20, WALL_HEIGHT, 0.28), true)
	_wall_with_cap("EastGalleryWallBottom", Vector3(7.60, 0.0, 11.50), Vector3(0.20, WALL_HEIGHT, 0.44), true)
	_spawn_collision_box(Vector2(7.65, 8.60), Vector2(0.30, 0.32), "EastGalTopCol")
	_spawn_collision_box(Vector2(7.65, 11.50), Vector2(0.30, 0.48), "EastGalBotCol")

	# Partition walls separating Preparation / Movement (x = -10.5) and Movement / Range (x = -0.5)
	for px: float in [-10.5, -0.5]:
		_wall_with_cap("PartitionWall_%s" % str(px), Vector3(px, 0.0, 4.35), Vector3(0.24, WALL_HEIGHT, 7.70), true)
		_spawn_collision_box(Vector2(px, 4.35), Vector2(0.28, 7.70), "PartitionCol_%s" % str(px))

	# South front cutaway wall (z = 11.60 matching 0-1 south boundary, low 0.65m visual + full 3.0m shadow caster)
	var south_vis := _box("SouthCutawayWall", Vector3(24.40, 0.65, 0.24), Vector3(-4.5, 0.325, 11.60), _blue_wall, true)
	cutout.register_mesh(south_vis, false, true)
	_box("SouthCutawayTopBlack", Vector3(24.44, 0.025, 0.28), Vector3(-4.5, 0.662, 11.60), black, false)
	var south_shadow := ART.box(root, "SouthCutawayShadow", Vector3(24.40, WALL_HEIGHT, 0.24), Vector3(-4.5, WALL_HEIGHT * 0.5, 11.60), _blue_wall)
	south_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_spawn_collision_box(Vector2(-4.5, 11.62), Vector2(24.60, 0.30), "SouthOuterCol")


func _build_doors_and_dividers() -> void:
	var door_names := ["PreparationDoor", "EntryToDash", "DashToRange"]
	var door_x := [-13.5, -5.5, 2.0]

	# Structural piers + bay overhead lintels
	for px: float in [-16.5, -10.5, -0.5, 7.5]:
		_spawn_collision_box(Vector2(px, 8.5), Vector2(0.72, 0.44), "FacilityPier_%s" % str(px))
		_box("StructuralPier_%s" % str(px), Vector3(0.60, 3.2, 0.56), Vector3(px, 1.6, 8.5), _blue_wall)
		_box("PierFoot_%s" % str(px), Vector3(0.72, 0.24, 0.60), Vector3(px, 0.12, 8.5), _steel)
		_box("PierTopBlack_%s" % str(px), Vector3(0.62, 0.025, 0.58), Vector3(px, 3.213, 8.5), cutout.top_black, false)

	for index in 3:
		var rect := FLOOR_SECTIONS[index]
		var cx := rect.position.x + (rect.size.x - 1) * 0.5
		_box("BayLintel_%d" % index, Vector3(rect.size.x, 0.38, 0.66), Vector3(cx, 2.98, 8.5), _blue_wall)
		_box("LintelTopBlack_%d" % index, Vector3(rect.size.x, 0.025, 0.68), Vector3(cx, 3.183, 8.5), cutout.top_black, false)

	# Horizontal safety mesh fences spanning non-gate gaps along z = 8.5
	var spans := [
		Vector2(-16.20, -15.0), Vector2(-12.0, -10.80),
		Vector2(-10.15, -7.0), Vector2(-4.0, -0.85),
		Vector2(-0.15, 0.50), Vector2(3.50, 7.15),
	]
	for span: Vector2 in spans:
		_build_horizontal_fence(span)

	# 3 bay sliding gates along z = 8.5
	for index in 3:
		var gate := _create_gate(door_names[index], Vector3(door_x[index], 0.0, 8.5), 0.0)
		gates[door_names[index]] = gate
		_label("BayNumber_%d" % index, str(index + 1), Vector3(door_x[index] - 1.9, 2.12, 8.88), 0.014, 60)
		_label("BayName_%d" % index, ["CHECK-IN", "MOBILITY", "CALIBRATION"][index], Vector3(door_x[index], 2.72, 8.89), 0.007, 36)

	# Locked red exit gate at East end of Gallery (x = 7.5, z = 10.0)
	var exit_gate := _create_gate("Exit", Vector3(7.5, 0.0, 10.0), -PI * 0.5)
	gates["Exit"] = exit_gate

	# Overhead ventilation housings tucked cleanly at each bay lintel
	for x_pos: float in [-13.5, -5.5, 2.0]:
		_box("OverheadReturn_%s" % str(x_pos), Vector3(0.52, 0.30, 0.44), Vector3(x_pos, 3.00, 8.15), _blue_wall)
		_box("ReturnTopBlack_%s" % str(x_pos), Vector3(0.54, 0.025, 0.46), Vector3(x_pos, 3.163, 8.15), cutout.top_black, false)
		var vent := FACILITY_ART.BoxBatch.new()
		for row in 4:
			vent.box(Vector3(x_pos - 0.14 + row * 0.09, 2.86, 8.15), Vector3(0.022, 0.018, 0.36))
		_batch("VentLouvres_%s" % str(x_pos), vent, _steel, true)


func _build_horizontal_fence(span: Vector2) -> void:
	var length := span.y - span.x
	var cx := (span.x + span.y) * 0.5
	_spawn_collision_box(Vector2(cx, 8.5), Vector2(length + 0.06, 0.16), "FenceCol_%s" % str(cx))
	var net := FACILITY_ART.BoxBatch.new()
	for ix in range(ceili(span.x / 0.3), floori(span.y / 0.3) + 1):
		net.box(Vector3(ix * 0.3, 1.35, 8.50), Vector3(0.022, 2.18, 0.022))
	for iy in range(1, 10):
		net.box(Vector3(cx, iy * 0.24, 8.50), Vector3(length, 0.022, 0.022))
	for y_rail: float in [0.23, 2.46]:
		net.box(Vector3(cx, y_rail, 8.50), Vector3(length, 0.07, 0.09))
	_batch("SafetyMesh_%s" % str(cx), net, _steel, true)
	_box("MeshKickPlate_%s" % str(cx), Vector3(length, 0.22, 0.10), Vector3(cx, 0.11, 8.50), _blue_wall, true)


func _create_gate(title: String, pos: Vector3, yaw: float) -> Node3D:
	var gate := Node3D.new()
	gate.set_script(GATE_SCRIPT)
	gate.name = title
	gate.position = pos
	gate.rotation.y = yaw
	gate.width = 3.0
	gate.height = 2.7
	gate.collision_layer = WALL_LAYER
	gate.indicator_light_scale = 0.18
	root.add_child(gate)

	var leaf := MeshInstance3D.new()
	leaf.name = "Leaf"
	leaf.position = Vector3(0.0, 1.35, 0.0)
	var net := FACILITY_ART.BoxBatch.new()
	for x_bar: float in [-1.42, 1.42]:
		net.box(Vector3(x_bar, 0.0, 0.0), Vector3(0.085, 2.68, 0.09))
	for y_bar: float in [-1.30, 1.30]:
		net.box(Vector3(0.0, y_bar, 0.0), Vector3(2.90, 0.085, 0.09))
	for index in range(-4, 5):
		net.box(Vector3(index * 0.3, 0.0, 0.0), Vector3(0.022, 2.58, 0.022))
	for index in range(-5, 6):
		net.box(Vector3(0.0, index * 0.24, 0.0), Vector3(2.80, 0.022, 0.022))
	leaf.mesh = net.build()
	leaf.material_override = _steel
	WEAR.set_mesh_bounds(leaf)
	gate.add_child(leaf)
	ART.box(leaf, "YellowKickPlate", Vector3(2.74, 0.34, 0.05), Vector3(0.0, -1.06, 0.0), _yellow_wall)

	for side: float in [-1.42, 1.42]:
		ART.box(gate, "Jamb", Vector3(0.14, 2.72, 0.24), Vector3(side, 1.36, 0.02), _steel)
	ART.box(gate, "Header", Vector3(3.04, 0.16, 0.28), Vector3(0.0, 2.76, 0.02), _steel)
	ART.box(gate, "HeaderTopBlack", Vector3(3.06, 0.025, 0.32), Vector3(0.0, 2.865, 0.02), cutout.top_black)
	ART.box(gate, "Sill", Vector3(2.96, 0.04, 0.22), Vector3(0.0, 0.02, 0.02), _steel)

	var indicator := MeshInstance3D.new()
	indicator.name = "Indicator"
	var ind_mesh := BoxMesh.new()
	ind_mesh.size = Vector3(0.30, 0.09, 0.08)
	indicator.mesh = ind_mesh
	indicator.position = Vector3(0.0, 2.79, 0.20)
	var ind_mat := StandardMaterial3D.new()
	ind_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ind_mat.albedo_color = Color(1.0, 0.08, 0.04)
	indicator.material_override = ind_mat
	gate.add_child(indicator)

	gate.bind_gameplay(collision_root)
	cutout.register_tree(gate, true, GATE_EXCLUDED)
	if title == "PreparationDoor":
		if is_instance_valid(gate.motion):
			gate.motion.kill()
		gate.is_open = false
		var leaf_node := gate.get_node_or_null("Leaf") as Node3D
		if leaf_node != null:
			leaf_node.position.y = gate.height * 0.5
		if is_instance_valid(gate.body):
			gate.body.collision_layer = gate.collision_layer
	gate._set_indicator(gate.is_open)
	return gate


func _build_stations_and_fixtures() -> void:
	# 3 overhead ceiling-suspended industrial CRT Television stations (auto-dialogue on room entry)
	var specs := [
		{"pos": Vector3(-13.5, 0.0, 1.25)},
		{"pos": Vector3(-5.5, 0.0, 1.25)},
		{"pos": Vector3(1.25, 0.0, 1.25)},
	]
	for index in specs.size():
		var spec: Dictionary = specs[index]
		var station := Node3D.new()
		station.set_script(TV_STATION_SCRIPT)
		station.name = "TelevisionDesk_%d" % index
		station.table_enabled = false
		station.ceiling_suspended = true
		station.conversation_enabled = true
		station.position = Vector3(spec.pos)
		root.add_child(station)
		station.bind_gameplay(collision_root)
		if is_instance_valid(station.interaction_target):
			station.interaction_target.set_meta(&"tutorial_room_index", index)
		tv_stations.append(station)

	# Room 1 (Movement): calibrated horizontal jump-test track with metric ruler (z = 5.0)
	_build_jump_ruler_track()

	# Room 2 (Range): Weapon Cabinet + Shooting Line + Pop-up Target Base + Wall Backstop
	_build_weapon_cabinet()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.84, 0.84, 0.80)
	paint.roughness = 0.96
	paint.metallic_specular = 0.02
	_box("ShootingLine", Vector3(0.14, 0.010, 4.80), Vector3(3.20, 0.008, 5.50), paint, false)

	_build_target_base()

	# Observation noticeboards & control desk in Gallery
	_board(Vector3(-10.5, 1.52, 8.85), false)
	_board(Vector3(-0.5, 1.52, 8.85), true)
	_build_corridor_rotation_notice(Vector3(5.85, 1.50, 0.59))
	_console(Vector3(-10.5, 0.0, 10.95))


func _build_jump_ruler_track() -> void:
	var rubber_mat := StandardMaterial3D.new()
	rubber_mat.albedo_color = Color("1a2124")
	rubber_mat.roughness = 0.95
	var line_white := StandardMaterial3D.new()
	line_white.albedo_color = Color("eef3f1")
	line_white.roughness = 0.86
	var zone_wash := StandardMaterial3D.new()
	zone_wash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	zone_wash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	zone_wash.albedo_color = Color(0.95, 0.97, 0.96, 0.10)

	# Dark baseplate + pure crisp white markings only (white start/end regions & ruler lines)
	ART.box(root, "JumpRunwayMat", Vector3(6.40, 0.014, 2.36), Vector3(-5.5, 0.007, 5.0), rubber_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ART.box(root, "JumpStartZone", Vector3(1.56, 0.006, 2.16), Vector3(-7.78, 0.012, 5.0), zone_wash).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ART.box(root, "JumpEndZone", Vector3(1.56, 0.006, 2.16), Vector3(-3.22, 0.012, 5.0), zone_wash).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for side_z: float in [3.88, 6.12]:
		ART.box(root, "RunwayBorder_%s" % str(side_z), Vector3(6.24, 0.012, 0.045), Vector3(-5.5, 0.013, side_z), line_white).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for end_x: float in [-8.60, -2.40]:
		ART.box(root, "RunwayEndBorder_%s" % str(end_x), Vector3(0.045, 0.012, 2.28), Vector3(end_x, 0.013, 5.0), line_white).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Minimalist white ruler baselines & tick marks from Start (x=-7.0) to End (x=-4.0)
	for base_z: float in [4.06, 5.94]:
		ART.box(root, "RulerBaseline_%s" % str(base_z), Vector3(3.04, 0.012, 0.036), Vector3(-5.5, 0.014, base_z), line_white).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(13):
		var tx := -7.0 + i * 0.25
		var is_major := (i % 4 == 0)
		var is_half := (i % 4 == 2)
		var tw := 0.048 if is_major else (0.032 if is_half else 0.020)
		var tl := 0.28 if is_major else (0.18 if is_half else 0.10)
		var zn := 4.06 + tl * 0.5 - 0.01
		var zs := 5.94 - tl * 0.5 + 0.01
		ART.box(root, "RulerTickN_%d" % i, Vector3(tw, 0.013, tl), Vector3(tx, 0.014, zn), line_white).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ART.box(root, "RulerTickS_%d" % i, Vector3(tw, 0.013, tl), Vector3(tx, 0.014, zs), line_white).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	dash_strips["StartGroove"] = _make_strip("StartGroove", Vector3(-7.0, 0.015, 5.0), Vector3(0.085, 0.014, 2.24))
	dash_strips["FinishSensor"] = _make_strip("FinishSensor", Vector3(-4.0, 0.015, 5.0), Vector3(0.085, 0.014, 2.24))


func _make_strip(title: String, pos: Vector3, size: Vector3) -> MeshInstance3D:
	var strip := ART.box(root, title, size, pos, StandardMaterial3D.new())
	strip.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return strip


func _build_weapon_cabinet() -> void:
	var cabinet := Node3D.new()
	cabinet.name = "WeaponCabinet"
	root.add_child(cabinet)
	var saved_root := root
	root = cabinet
	var at := CABINET_POSITION
	_spawn_collision_box(Vector2(at.x, at.z), Vector2(1.48, 0.65), "WeaponCabinetBody")
	_box("Plinth", Vector3(1.48, 0.17, 0.57), at + Vector3(0, 0.085, 0), _steel)
	_box("Backing", Vector3(1.32, 1.82, 0.055), at + Vector3(0, 1.08, -0.235), _cabinet_backing)
	for x_side: float in [-0.70, 0.70]:
		_box("CabinetSide_%s" % str(x_side), Vector3(0.075, 1.90, 0.52), at + Vector3(x_side, 1.10, 0), _cabinet_body)
	_box("CabinetTop", Vector3(1.48, 0.10, 0.57), at + Vector3(0, 2.10, 0), _cabinet_body)
	_box("LowerShelf", Vector3(1.35, 0.065, 0.51), at + Vector3(0, 0.78, 0), _cabinet_body)
	_box("LowerDoor", Vector3(1.32, 0.57, 0.055), at + Vector3(0, 0.46, 0.275), _cabinet_body)
	_box("DoorHandle", Vector3(0.24, 0.045, 0.045), at + Vector3(0.36, 0.60, 0.32), _steel)
	for y_rail: float in [1.02, 1.58]:
		_box("MountingRail_%s" % str(y_rail), Vector3(1.14, 0.065, 0.055), at + Vector3(0, y_rail, -0.17), _cabinet_body)
	var holes := FACILITY_ART.BoxBatch.new()
	for row in 6:
		for col in 7:
			holes.box(at + Vector3(-0.48 + col * 0.16, 0.94 + row * 0.16, -0.200), Vector3(0.025, 0.025, 0.012))
	_batch("PegboardPerforations", holes, _steel, false)
	_box("WeaponRest", Vector3(0.42, 0.045, 0.14), at + Vector3(0, 1.00, 0.12), _steel)

	# Adjacent steel supply crate tucked against north wall covering 0-1 pump footprint left edge cleanly
	var crate_at := Vector3(2.45, 0.0, 1.15)
	_spawn_collision_box(Vector2(crate_at.x, crate_at.z), Vector2(0.75, 0.62), "SupplyCrateCol")
	_box("SupplyCrateBody", Vector3(0.72, 0.72, 0.60), crate_at + Vector3(0, 0.36, 0), _cabinet_body)
	_box("SupplyCrateLid", Vector3(0.76, 0.08, 0.64), crate_at + Vector3(0, 0.74, 0), _steel)

	# Open right-hand mesh door
	var hinge := at + Vector3(0.70, 1.39, 0.28)
	var rot_basis := Basis(Vector3.UP, deg_to_rad(110.0))
	var leaf := FACILITY_ART.BoxBatch.new()
	for x_b: float in [0.0, -1.32]:
		leaf.box(hinge + rot_basis * Vector3(x_b, 0, 0), Vector3(0.055, 1.16, 0.065), rot_basis)
	for y_b: float in [-0.55, 0.55]:
		leaf.box(hinge + rot_basis * Vector3(-0.66, y_b, 0), Vector3(1.32, 0.055, 0.065), rot_basis)
	for ix in range(1, 9):
		leaf.box(hinge + rot_basis * Vector3(-ix * 0.15, 0, 0), Vector3(0.018, 1.06, 0.018), rot_basis)
	for iy in range(-3, 4):
		leaf.box(hinge + rot_basis * Vector3(-0.66, iy * 0.15, 0), Vector3(1.24, 0.018, 0.018), rot_basis)
	_batch("OpenMeshDoor", leaf, _cabinet_body)

	_box("CabinetIDPlate", Vector3(1.12, 0.15, 0.025), at + Vector3(0, 1.97, 0.285), _yellow_wall, false)
	var label := Label3D.new()
	label.name = "CabinetName"
	label.text = "OHI-CAL / 01"
	label.position = at + Vector3(0, 1.97, 0.305)
	label.pixel_size = 0.0045
	label.font_size = 28
	label.outline_size = 0
	label.shaded = true
	label.modulate = Color("25343a")
	root.add_child(label)

	cutout.register_tree(cabinet, false)
	root = saved_root


func _build_target_base() -> void:
	var at := Vector3(TARGET_POSITION.x / CELL_PIXELS, 0.0, TARGET_POSITION.y / CELL_PIXELS)
	_box("TargetBasePlinth", Vector3(0.86, 0.12, 0.86), at + Vector3(0, 0.06, 0), _steel, false)
	_box("TargetBaseYellowTrim", Vector3(0.92, 0.03, 0.92), at + Vector3(0, 0.015, 0), _yellow_wall, false)
	_box("TargetMountSlot", Vector3(0.32, 0.05, 0.36), at + Vector3(0, 0.13, 0), cutout.top_black, false)

	target_led = ART.box(root, "TargetStatusLED", Vector3(0.14, 0.05, 0.14), at + Vector3(-0.34, 0.14, 0.32), StandardMaterial3D.new())
	target_led.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	target_led_light = OmniLight3D.new()
	target_led_light.name = "TargetStatusLight"
	target_led_light.position = at + Vector3(-0.34, 0.35, 0.32)
	target_led_light.omni_range = 2.2
	target_led_light.light_energy = 0.0
	target_led_light.visible = false
	root.add_child(target_led_light)
	set_target_led_state(&"idle")

	# Backstop calibration panel on the east Range wall behind the target board
	_box("TargetBackstopBoard", Vector3(0.06, 2.20, 3.00), Vector3(7.44, 1.25, 5.50), _steel, true)
	_box("TargetBackstopStripe", Vector3(0.07, 0.18, 2.70), Vector3(7.43, 2.15, 5.50), _yellow_wall, true)

	_build_target_board(at)


func _build_target_board(at: Vector3) -> void:
	target_board_mount = Node3D.new()
	target_board_mount.name = "TargetBoardMount"
	target_board_mount.position = Vector3(at.x, 0.13, at.z)
	target_board_mount.rotation.y = deg_to_rad(-38.0)
	root.add_child(target_board_mount)

	# Non-cutout opaque materials so the thick extruded TrainingMannequin standee never dithers
	var board_steel := WEAR.equipment_material(Color("2e4146"), 0.61)
	var hole_char := StandardMaterial3D.new()
	hole_char.albedo_color = Color("17110d")
	hole_char.roughness = 0.95
	var halo_mat := StandardMaterial3D.new()
	halo_mat.albedo_color = Color("c5bbb0")
	halo_mat.roughness = 0.88

	# Steel hinge bracket bolted onto the plinth
	var axle := ART.box(target_board_mount, "TargetHingeAxle", Vector3(0.38, 0.06, 0.10), Vector3(0.0, 0.03, 0.0), board_steel)
	_set_finish_bounds(axle, board_steel)

	target_board_hinge = Node3D.new()
	target_board_hinge.name = "TargetBoardHinge"
	target_board_hinge.position = Vector3(0.0, 0.04, 0.0)
	target_board_mount.add_child(target_board_hinge)

	const PIXEL_SIZE := 0.040
	const STANDEE_THICKNESS := 0.070
	var stem := ART.box(target_board_hinge, "BoardMountStem", Vector3(0.38, 0.09, 0.095), Vector3(0.0, 0.045, 0.0), board_steel)
	_set_finish_bounds(stem, board_steel)
	stem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var standee := MeshInstance3D.new()
	standee.name = "MannequinCutoutStandee"
	standee.mesh = _build_mannequin_extruded_mesh(PIXEL_SIZE, STANDEE_THICKNESS)
	standee.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	target_board_hinge.add_child(standee)

	target_board_bullet_holes.clear()
	var hole_z := STANDEE_THICKNESS * 0.5 + 0.006
	var hole_specs := [
		Vector3(-0.06, 0.90, hole_z),
		Vector3(0.02, 0.34, hole_z),
	]
	for idx in hole_specs.size():
		var hole := ART.box(target_board_hinge, "BulletHole_%d" % (idx + 1), Vector3(0.065, 0.065, 0.010), hole_specs[idx], hole_char)
		hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var halo := ART.box(hole, "SplinterHalo", Vector3(0.100, 0.100, 0.005), Vector3(0.0, 0.0, -0.003), halo_mat)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hole.visible = false
		target_board_bullet_holes.append(hole)

	set_target_board_raised(false, true)


func _build_mannequin_extruded_mesh(pixel_size: float, thickness: float) -> ArrayMesh:
	var img: Image = MANNEQUIN_TEX.get_image()
	var img_w := float(img.get_width()) if img != null else 160.0
	var img_h := float(img.get_height()) if img != null else 96.0
	var is_solid := func(px: int, py: int) -> bool:
		if img == null or px < 0 or px >= 32 or py < 0 or py >= 32:
			return false
		return img.get_pixel(px, py).a >= 0.5

	var st_front := SurfaceTool.new()
	st_front.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_body := SurfaceTool.new()
	st_body.begin(Mesh.PRIMITIVE_TRIANGLES)

	var emit_quad := func(st: SurfaceTool, tl: Vector3, tr: Vector3, br: Vector3, bl: Vector3, n: Vector3,
			u0 := 0.0, v0 := 0.0, u1 := 1.0, v1 := 1.0) -> void:
		st.set_normal(n); st.set_uv(Vector2(u0, v0)); st.add_vertex(tl)
		st.set_normal(n); st.set_uv(Vector2(u1, v0)); st.add_vertex(tr)
		st.set_normal(n); st.set_uv(Vector2(u1, v1)); st.add_vertex(br)
		st.set_normal(n); st.set_uv(Vector2(u0, v0)); st.add_vertex(tl)
		st.set_normal(n); st.set_uv(Vector2(u1, v1)); st.add_vertex(br)
		st.set_normal(n); st.set_uv(Vector2(u0, v1)); st.add_vertex(bl)

	var half_t := thickness * 0.5
	var center_x := 15.0
	var base_y := 0.04
	for py in 32:
		for px in 32:
			if not is_solid.call(px, py):
				continue
			var x0 := (float(px) - center_x) * pixel_size
			var x1 := (float(px) + 1.0 - center_x) * pixel_size
			var y1 := base_y + (32.0 - float(py)) * pixel_size
			var y0 := base_y + (31.0 - float(py)) * pixel_size
			var u0 := (float(px) + 0.05) / img_w
			var u1 := (float(px) + 0.95) / img_w
			var v0 := (float(py) + 0.05) / img_h
			var v1 := (float(py) + 0.95) / img_h
			# Front pixel-art face (+Z)
			emit_quad.call(st_front,
				Vector3(x0, y1, half_t), Vector3(x1, y1, half_t),
				Vector3(x1, y0, half_t), Vector3(x0, y0, half_t),
				Vector3.BACK, u0, v0, u1, v1)
			# Solid backing face (-Z)
			emit_quad.call(st_body,
				Vector3(x1, y1, -half_t), Vector3(x0, y1, -half_t),
				Vector3(x0, y0, -half_t), Vector3(x1, y0, -half_t),
				Vector3.FORWARD)
			# Extruded silhouette perimeter edges (-X, +X, +Y, -Y)
			if not is_solid.call(px - 1, py):
				emit_quad.call(st_body,
					Vector3(x0, y1, -half_t), Vector3(x0, y1, half_t),
					Vector3(x0, y0, half_t), Vector3(x0, y0, -half_t),
					Vector3.LEFT)
			if not is_solid.call(px + 1, py):
				emit_quad.call(st_body,
					Vector3(x1, y1, half_t), Vector3(x1, y1, -half_t),
					Vector3(x1, y0, -half_t), Vector3(x1, y0, half_t),
					Vector3.RIGHT)
			if not is_solid.call(px, py - 1):
				emit_quad.call(st_body,
					Vector3(x0, y1, -half_t), Vector3(x1, y1, -half_t),
					Vector3(x1, y1, half_t), Vector3(x0, y1, half_t),
					Vector3.UP)
			if not is_solid.call(px, py + 1):
				emit_quad.call(st_body,
					Vector3(x0, y0, half_t), Vector3(x1, y0, half_t),
					Vector3(x1, y0, -half_t), Vector3(x0, y0, -half_t),
					Vector3.DOWN)

	var front_mat := StandardMaterial3D.new()
	front_mat.albedo_texture = MANNEQUIN_TEX
	front_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	front_mat.roughness = 0.86
	front_mat.metallic_specular = 0.08
	st_front.set_material(front_mat)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color("a69b88")
	body_mat.roughness = 0.90
	body_mat.metallic_specular = 0.05
	st_body.set_material(body_mat)

	var mesh := ArrayMesh.new()
	st_front.commit(mesh)
	st_body.commit(mesh)
	return mesh


func set_target_board_raised(raised: bool, instant := false) -> void:
	target_board_raised = raised
	if not is_instance_valid(target_board_hinge):
		return
	if is_instance_valid(_target_board_tween):
		_target_board_tween.kill()
		_target_board_tween = null
	var target_rot_x := 0.0 if raised else -PI * 0.5
	if instant:
		target_board_hinge.rotation.x = target_rot_x
		return
	_target_board_tween = target_board_hinge.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_target_board_tween.tween_property(target_board_hinge, "rotation:x", target_rot_x, 0.42)


func recoil_target_board(hit_count: int) -> void:
	for idx in target_board_bullet_holes.size():
		if is_instance_valid(target_board_bullet_holes[idx]):
			target_board_bullet_holes[idx].visible = idx < hit_count
	if not is_instance_valid(target_board_hinge):
		return
	if is_instance_valid(_target_board_tween):
		_target_board_tween.kill()
		_target_board_tween = null
	var kick_angle := -0.34 if hit_count <= 1 else -0.46
	_target_board_tween = target_board_hinge.create_tween()
	_target_board_tween.tween_property(target_board_hinge, "rotation:x", kick_angle, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_target_board_tween.tween_property(target_board_hinge, "rotation:x", 0.0, 0.28).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func reset_target_board_damage() -> void:
	for hole in target_board_bullet_holes:
		if is_instance_valid(hole):
			hole.visible = false


func set_target_led_state(state: StringName) -> void:
	if not is_instance_valid(target_led):
		return
	var mat := target_led.material_override as StandardMaterial3D
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var colour := Color("5cf6b5") if state == &"hit" else (Color("f5bd58") if state == &"active" else Color("1d292d"))
	var active := state != &"idle"
	mat.albedo_color = colour
	mat.emission_enabled = active
	mat.emission = colour
	mat.emission_energy_multiplier = 2.2 if state == &"hit" else 1.2
	if is_instance_valid(target_led_light):
		target_led_light.visible = active
		target_led_light.light_color = colour
		target_led_light.light_energy = 1.6 if state == &"hit" else 0.55


func _board(at: Vector3, safety: bool) -> void:
	_box("OperationsNoticeboard", Vector3(1.48, 0.83, 0.08), at, _steel)
	_box("CorkPanel", Vector3(1.33, 0.70, 0.028), at + Vector3(0, 0, 0.055), FACILITY_ART.surface(5, Color("5e5846")))
	var paper := FACILITY_ART.surface(5, Color("b6b7a6"))
	for index in 5:
		_box("PinnedSheet_%d" % index, Vector3(0.20, 0.25 + (index % 2) * 0.08, 0.018),
			at + Vector3(-0.50 + index * 0.25, 0.15 if index % 2 == 0 else -0.13, 0.082), paper, false)
		_box("SheetHeading_%d" % index, Vector3(0.15, 0.025, 0.022),
			at + Vector3(-0.50 + index * 0.25, 0.20 if index % 2 == 0 else -0.08, 0.095), _blue_wall, false)
	if safety:
		_box("SafetyNotice", Vector3(0.17, 0.25, 0.022), at + Vector3(-0.50, -0.12, 0.10), _yellow_wall, false)


func _build_corridor_rotation_notice(at: Vector3) -> void:
	# Static institutional wall notice on the Bay 2 Range north corridor wall:
	# 《本季部门轮换排期：档案部进行中》
	var mount := Node3D.new()
	mount.name = "DepartmentRotationNotice"
	mount.position = at
	root.add_child(mount)

	var frame_mat := FACILITY_ART.surface(2, Color("20262a"))
	var paper_mat := StandardMaterial3D.new()
	paper_mat.albedo_color = Color("d8dad0")
	paper_mat.roughness = 1.0
	paper_mat.metallic = 0.0
	paper_mat.metallic_specular = 0.0
	var header_mat := StandardMaterial3D.new()
	header_mat.albedo_color = Color("193a45")
	header_mat.roughness = 1.0
	header_mat.metallic_specular = 0.0
	var alert_mat := StandardMaterial3D.new()
	alert_mat.albedo_color = Color("b02c22")
	alert_mat.roughness = 0.95
	alert_mat.metallic_specular = 0.0

	ART.box(mount, "NoticeFrame", Vector3(1.88, 0.98, 0.05), Vector3.ZERO, frame_mat)
	ART.box(mount, "NoticeSheet", Vector3(1.76, 0.86, 0.02), Vector3(0.0, 0.0, 0.028), paper_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ART.box(mount, "NoticeHeaderBand", Vector3(1.76, 0.18, 0.012), Vector3(0.0, 0.34, 0.042), header_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ART.box(mount, "NoticeStatusTag", Vector3(0.32, 0.07, 0.014), Vector3(0.64, -0.28, 0.042), alert_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var font: Font = preload("res://scripts/ui/pixel_font.gd").get_font()
	var header := Label3D.new()
	header.name = "NoticeHeader"
	header.text = "大岛重工 // OHI 人事通告"
	header.font = font
	header.font_size = 24
	header.pixel_size = 0.0034
	header.modulate = Color("e2f4fa")
	header.outline_size = 2
	header.outline_modulate = Color("0c161b")
	header.position = Vector3(0.0, 0.34, 0.056)
	mount.add_child(header)

	var body := Label3D.new()
	body.name = "NoticeTitle"
	body.text = "《本季部门轮换排期：档案部进行中》"
	body.font = font
	body.font_size = 30
	body.pixel_size = 0.0033
	body.modulate = Color("101518")
	body.outline_size = 1
	body.outline_modulate = Color("d8ddd4")
	body.position = Vector3(0.0, 0.04, 0.056)
	mount.add_child(body)

	var sub := Label3D.new()
	sub.name = "NoticeSub"
	sub.text = "执行部门：档案部 · 合规考核免谈 · OHI-HQ"
	sub.font = font
	sub.font_size = 18
	sub.pixel_size = 0.0030
	sub.modulate = Color("364046")
	sub.outline_size = 0
	sub.position = Vector3(-0.12, -0.22, 0.056)
	mount.add_child(sub)


func _console(at: Vector3) -> void:
	_spawn_collision_box(Vector2(at.x, at.z), Vector2(1.25, 0.68), "ObservationControlDeskCol")
	var furniture := FACILITY_ART.BoxBatch.new()
	furniture.box(at + Vector3(0, 0.80, 0), Vector3(1.25, 0.08, 0.68))
	for x_leg: float in [-0.50, 0.50]:
		for z_leg: float in [-0.25, 0.25]:
			furniture.box(at + Vector3(x_leg, 0.39, z_leg), Vector3(0.06, 0.74, 0.06))
	furniture.box(at + Vector3(-0.30, 0.98, 0.15), Vector3(0.36, 0.29, 0.25))
	furniture.box(at + Vector3(0.20, 0.86, -0.14), Vector3(0.44, 0.03, 0.22))
	_batch("ObservationControlDesk", furniture, _steel, true)
	_box("ConsolePaperwork", Vector3(0.21, 0.012, 0.33), at + Vector3(-0.18, 0.85, -0.05), FACILITY_ART.surface(5, Color("acb5ae")), false)


func _build_lights() -> void:
	ceiling_lights = Node3D.new()
	ceiling_lights.name = "TutorialCeilingLightRoot"
	root.add_child(ceiling_lights)

	var main_energies := [2.4, 2.3, 2.2]
	for zone in 3:
		var rect := FLOOR_SECTIONS[zone]
		var cx := rect.position.x + (rect.size.x - 1) * 0.5
		# 0-3 style downward moody SpotLight pools in dim basement (fixture mesh hidden in cutaway overhead)
		var main_holder := _fluorescent_fixture(ceiling_lights, "Overhead_%d" % zone, Vector3(cx, 2.68, 4.65),
			0.0, 2.2, main_energies[zone], 7.0, 62.0, true, true)
		main_holder.set_meta(&"training_zone", zone)
		# Soft north tiled wall wash (fixture mesh hidden so it never clips ceiling TVs)
		var wash_holder := _fluorescent_fixture(ceiling_lights, "WallWash_%d" % zone, Vector3(cx, 2.55, 1.40),
			0.0, float(rect.size.x) - 1.6, 1.45, 5.4, 66.0, false, true)
		wash_holder.set_meta(&"training_zone", zone)
		var wash := wash_holder.get_node("ColdPool") as SpotLight3D
		wash.rotation.x = -PI * 0.34
		# Only the small wall-mounted strip is visible in the cutaway.
		var tube := wash_holder.get_node("ColdTube") as MeshInstance3D
		var rim := ART.box(wash_holder, "WallLightTrim", Vector3(1.13, .15, .12), Vector3(1.22, -.24, -.77), _steel)
		var lens := ART.box(wash_holder, "WallLightLens", Vector3(1.0, .064, .055), Vector3(1.22, -.24, -.70), tube.material_override)
		OPTICS.mark_fixture(rim, wash, [lens], -INF, Vector3.BACK)
		# Gallery south walkway fill (fixture mesh hidden so cutaway stays clean)
		var gal_holder := _fluorescent_fixture(ceiling_lights, "Gallery_%d" % zone, Vector3(cx, 2.45, 10.05),
			0.0, 2.0, 1.25, 5.2, 60.0, false, true)
		gal_holder.set_meta(&"training_zone", zone)

	const ATMO := preload("res://scripts/dream/scene_atmosphere_fx.gd")
	var task_host := Node3D.new()
	task_host.name = "TutorialTaskAtmosphere"
	task_host.set_meta(&"independent_scene_lights", true)
	root.add_child(task_host)

	# Focused task spotlights acting as dramatic accents against the dim basement
	var prep_task := SpotLight3D.new()
	prep_task.name = "RegistrationTask"
	prep_task.position = Vector3(-13.5, 2.7, 2.6)
	prep_task.light_color = Color("e6eadc")
	prep_task.light_energy = 2.15
	prep_task.spot_range = 5.4
	prep_task.spot_angle = 40.0
	prep_task.spot_attenuation = 1.30
	prep_task.light_volumetric_fog_energy = 2.6
	prep_task.light_cull_mask = 15
	task_host.add_child(prep_task)
	prep_task.look_at(Vector3(-13.5, 0.9, 2.2), Vector3.BACK)
	task_lights[0] = [prep_task]

	var weapon_task := SpotLight3D.new()
	weapon_task.name = "WeaponTask"
	weapon_task.position = Vector3(3.55, 2.75, 2.2)
	weapon_task.light_color = Color("d8eae6")
	weapon_task.light_energy = 2.95
	weapon_task.spot_range = 5.4
	weapon_task.spot_angle = 38.0
	weapon_task.spot_attenuation = 1.30
	weapon_task.light_volumetric_fog_energy = 2.8
	weapon_task.light_cull_mask = 15
	task_host.add_child(weapon_task)
	weapon_task.look_at(Vector3(3.55, 1.0, 1.35), Vector3.BACK)

	var target_task := SpotLight3D.new()
	target_task.name = "TargetTask"
	target_task.position = Vector3(5.3, 2.85, 5.8)
	target_task.light_color = Color("f4e8ce")
	target_task.light_energy = 3.35
	target_task.spot_range = 6.4
	target_task.spot_angle = 40.0
	target_task.spot_attenuation = 1.24
	target_task.light_volumetric_fog_energy = 3.0
	target_task.light_cull_mask = 15
	task_host.add_child(target_task)
	target_task.look_at(Vector3(6.0, 0.75, 5.5), Vector3.UP)
	task_lights[2] = [weapon_task, target_task]

	# Local zero-emission volumetric air shafts under task spotlights & firing range.
	ATMO.add_fog_volume(task_host, &"PrepTaskShaft", Vector3(-13.5, 1.40, 2.45),
		Vector3(3.6, 2.6, 3.6), 0.044, Color(0.92, 0.95, 0.90), 0, 0.15, Vector3.ZERO,
		Vector3(0.28, 0.22, 0.28), 0.09)
	ATMO.add_fog_volume(task_host, &"WeaponTaskShaft", Vector3(3.55, 1.40, 1.80),
		Vector3(3.6, 2.6, 3.4), 0.046, Color(0.86, 0.94, 0.92), 0, 0.18, Vector3.ZERO,
		Vector3(0.28, 0.22, 0.28), 0.09)
	ATMO.add_fog_volume(task_host, &"TargetTaskShaft", Vector3(5.65, 1.42, 5.65),
		Vector3(3.8, 2.6, 3.8), 0.048, Color(0.98, 0.93, 0.82), 0, 0.16, Vector3.ZERO,
		Vector3(0.28, 0.22, 0.28), 0.09)
	air_dust = ATMO.add_lit_dust_volume(task_host, &"TutorialAirDust", Vector3(-4.0, 1.30, 5.0),
		Vector3(23.0, 2.0, 7.6), 60, Color(0.90, 0.94, 0.92), 809, 0.86, 0.18)


func _fluorescent_fixture(parent: Node3D, title: String, at: Vector3, yaw: float, length: float,
		energy: float, radius: float, cone_deg: float, cast_shadows: bool, shadows_only_mesh: bool) -> Node3D:
	var holder := Node3D.new()
	holder.name = title
	holder.position = at
	holder.rotation.y = yaw
	parent.add_child(holder)
	var metal := ART.metal(Color("253c43"), 0.62)
	var phosphor := ART.metal(Color("d6e8e4"), 0.40)
	phosphor.emission_enabled = true
	phosphor.emission = Color("cfe6e0")
	phosphor.emission_energy_multiplier = 1.32
	var housing := ART.box(holder, "LampHousing", Vector3(length + 0.16, 0.12, 0.22), Vector3.ZERO, metal)
	var tube := ART.box(holder, "ColdTube", Vector3(length, 0.045, 0.13), Vector3(0.0, -0.085, 0.02), phosphor)
	housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	preload("res://scripts/dream/ceiling_fixture_visibility.gd").register_visuals(holder)
	if shadows_only_mesh:
		housing.visible = false
		tube.visible = false
	var light := SpotLight3D.new()
	light.name = "ColdPool"
	light.position = Vector3(0.0, -0.14, 0.0)
	light.rotation.x = -PI * 0.5
	light.light_color = Color("c6dad4")
	light.light_energy = energy
	light.light_specular = 0.55
	light.light_cull_mask = 15
	light.shadow_caster_mask = 15
	light.shadow_enabled = cast_shadows
	light.shadow_bias = 0.035
	light.shadow_normal_bias = 0.22
	light.spot_range = radius
	light.spot_angle = cone_deg
	light.spot_attenuation = 1.32
	light.spot_angle_attenuation = 0.88
	holder.add_child(light)
	return holder


func _build_top_black() -> void:
	# 0-3 style solid black exterior shroud sealing outer void at wall-top & south cutaway levels
	var shroud_root := Node3D.new()
	shroud_root.name = "ExteriorTopBlack"
	root.add_child(shroud_root)

	var shroud_defs := [
		["ExtNorth", Vector3(0.0, 3.01, -59.80), Vector3(240.0, 0.04, 120.40)],
		["ExtWest", Vector3(-68.30, 3.01, 6.00), Vector3(103.40, 0.04, 11.20)],
		["ExtEast", Vector3(63.80, 3.01, 6.00), Vector3(112.40, 0.04, 11.20)],
		["ExtSouthCutaway", Vector3(0.0, 0.66, 65.80), Vector3(240.0, 0.04, 108.40)],
	]
	for spec: Array in shroud_defs:
		var m := ART.box(shroud_root, String(spec[0]), Vector3(spec[2]), Vector3(spec[1]), cutout.top_black)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_monitor_recess(shroud_root)

	room_top_blacks.clear()
	var room_spans := [
		[-13.5, 6.10],
		[-5.5, 10.10],
		[3.5, 8.10],
	]
	for index in room_spans.size():
		var cx := float(room_spans[index][0])
		var sx := float(room_spans[index][1])
		var holder := Node3D.new()
		holder.name = "RoomTopBlack_%d" % index
		root.add_child(holder)

		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.0, 0.0, 0.0, 1.0)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 1.0

		var roof := ART.box(holder, "RoofCap", Vector3(sx, 0.04, 8.14), Vector3(cx, 3.22, 4.49), mat)
		roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var curtain := ART.box(holder, "SouthCurtain", Vector3(sx, 3.22, 0.04), Vector3(cx, 1.61, 8.40), mat)
		curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		room_top_blacks.append({
			"root": holder,
			"mat": mat,
			"covered": true,
			"tween": null,
		})


func _build_monitor_recess(parent: Node3D) -> void:
	# An open-bottom cavity spans the back wall. Its front and top write ordinary
	# depth, including when the player stands directly beneath a parked monitor.
	const LEFT := -16.70
	const RIGHT := 7.70
	const BACK := -.90
	const FRONT := 1.68
	const LIP := 4.24
	const TOP := 6.80
	const THICKNESS := .06
	var center := Vector3((LEFT + RIGHT) * .5, (LIP + TOP) * .5, (BACK + FRONT) * .5)
	var shell := FACILITY_ART.BoxBatch.new()
	for z: float in [BACK, FRONT]:
		shell.box(Vector3(center.x, center.y, z), Vector3(RIGHT - LEFT, TOP - LIP, THICKNESS))
	for x: float in [LEFT, RIGHT]:
		shell.box(Vector3(x, center.y, center.z), Vector3(THICKNESS, TOP - LIP, FRONT - BACK))
	shell.box(Vector3(center.x, TOP, center.z), Vector3(RIGHT - LEFT, THICKNESS, FRONT - BACK))

	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	var recess := MeshInstance3D.new()
	recess.name = "MonitorRecess"
	recess.mesh = shell.build()
	recess.material_override = black
	recess.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	recess.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(recess)


func set_room_top_black(room: int, covered: bool, instant := false) -> void:
	if room < 0 or room >= room_top_blacks.size():
		return
	var entry: Dictionary = room_top_blacks[room]
	if not instant and entry["covered"] == covered:
		return
	entry["covered"] = covered
	var old_tween := entry.get("tween") as Tween
	if is_instance_valid(old_tween):
		old_tween.kill()
		entry["tween"] = null
	var holder := entry.get("root") as Node3D
	var mat := entry.get("mat") as StandardMaterial3D
	if not is_instance_valid(holder) or mat == null:
		return
	if instant:
		holder.visible = covered
		mat.albedo_color = Color(0.0, 0.0, 0.0, 1.0 if covered else 0.0)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		return
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if covered:
		holder.visible = true
		var tw := holder.create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "albedo_color:a", 1.0, 0.28)
		tw.tween_callback(func():
			if is_instance_valid(holder):
				mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED)
		entry["tween"] = tw
	else:
		var tw := holder.create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.28)
		tw.tween_callback(func():
			if is_instance_valid(holder):
				holder.visible = false
				mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED)
		entry["tween"] = tw


func set_zone_enabled(zone: int, enabled: bool) -> void:
	if zone_states.get(zone, null) == enabled:
		return
	zone_states[zone] = enabled
	if unlit_fixture_mat == null:
		unlit_fixture_mat = StandardMaterial3D.new()
		unlit_fixture_mat.albedo_color = Color(0.07, 0.09, 0.12)
		unlit_fixture_mat.roughness = 0.9
	if is_instance_valid(ceiling_lights):
		for holder in ceiling_lights.get_children():
			if int(holder.get_meta(&"training_zone", -1)) != zone:
				continue
			for item in holder.find_children("*", "Light3D", true, false):
				item.visible = enabled
			for item in holder.find_children("*", "MeshInstance3D", true, false):
				if not item.has_meta(&"training_on_material"):
					var mat: Material = item.material_override
					if mat is StandardMaterial3D and mat.emission_enabled:
						item.set_meta(&"training_on_material", mat)
				if item.has_meta(&"training_on_material"):
					item.material_override = item.get_meta(&"training_on_material") if enabled else unlit_fixture_mat
	for l in task_lights.get(zone, []):
		if is_instance_valid(l):
			l.visible = enabled
	if zone == 1:
		set_dash_strip_power(enabled, dash_complete)


func set_dash_strip_power(powered: bool, completed := false) -> void:
	var mode: StringName = &"passed" if completed else (&"idle" if dash_strip_mode == &"passed" else dash_strip_mode)
	set_dash_strip_state(powered, mode)


func set_dash_strip_state(powered: bool, mode: StringName) -> void:
	dash_strip_mode = mode
	dash_complete = (mode == &"passed")
	var colors := {
		"StartGroove": Color("eef3f1"),
		"FinishSensor": Color("eef3f1"),
	}
	var energies := {
		"StartGroove": 0.42,
		"FinishSensor": 0.42,
	}
	match mode:
		&"armed":
			colors["StartGroove"] = Color("68f0b8")
			energies["StartGroove"] = 1.15
			colors["FinishSensor"] = Color("eef3f1")
			energies["FinishSensor"] = 0.55
		&"timing":
			colors["StartGroove"] = Color("68f0b8")
			energies["StartGroove"] = 0.85
			colors["FinishSensor"] = Color("9dffce")
			energies["FinishSensor"] = 1.45
		&"fault":
			colors["StartGroove"] = Color("f2b84b")
			energies["StartGroove"] = 1.25
			colors["FinishSensor"] = Color("f2b84b")
			energies["FinishSensor"] = 1.25
		&"passed":
			colors["StartGroove"] = Color("ffffff")
			energies["StartGroove"] = 1.10
			colors["FinishSensor"] = Color("ffffff")
			energies["FinishSensor"] = 1.10
	for key in dash_strips:
		var strip: MeshInstance3D = dash_strips[key]
		if not is_instance_valid(strip):
			continue
		var mat := strip.material_override as StandardMaterial3D
		var colour: Color = colors.get(key, Color("eef3f1"))
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = colour if powered else Color("2b3235")
		mat.emission_enabled = powered
		mat.emission = colour
		mat.emission_energy_multiplier = float(energies.get(key, 0.42))


func _wall_with_cap(title: String, base_pos: Vector3, size: Vector3, register_blocker: bool) -> MeshInstance3D:
	var wall := _box(title, size, base_pos + Vector3(0.0, size.y * 0.5, 0.0), _blue_wall, register_blocker)
	if register_blocker:
		cutout.register_mesh(wall, false, true)
	_box(title + "_TopBlack", Vector3(size.x + 0.025, 0.025, size.z + 0.025),
		base_pos + Vector3(0.0, size.y + 0.012, 0.0), cutout.top_black, false)
	return wall


func _box(title: String, size: Vector3, at: Vector3, material: Material, blocker := true) -> MeshInstance3D:
	var mesh := ART.box(root, title, size, at, material)
	_set_finish_bounds(mesh, material)
	if blocker:
		cutout.register_mesh(mesh)
	return mesh


func _batch(title: String, batch: RefCounted, material: Material, blocker := true) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = title
	mesh.mesh = batch.build()
	mesh.material_override = material
	root.add_child(mesh)
	_set_finish_bounds(mesh, material)
	if blocker:
		cutout.register_mesh(mesh)
	return mesh


func _set_finish_bounds(mesh: MeshInstance3D, material: Material) -> void:
	var finish := material as ShaderMaterial
	var reference := _steel as ShaderMaterial
	if finish != null and reference != null and finish.shader == reference.shader:
		WEAR.set_mesh_bounds(mesh)


func _label(title: String, text: String, at: Vector3, density: float, font_size: int) -> void:
	var label := Label3D.new()
	label.name = title
	label.text = text
	label.position = at
	label.rotation.y = 0.0
	label.pixel_size = density
	label.font_size = font_size
	label.modulate = Color("d5d7bb")
	label.outline_size = 0
	label.shaded = true
	root.add_child(label)


func _spawn_collision_box(center_cells: Vector2, size_cells: Vector2, title: String, layer := WALL_LAYER) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = title
	body.collision_layer = layer
	body.collision_mask = 0
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size_cells * CELL_PIXELS
	col.shape = shape
	body.add_child(col)
	collision_root.add_child(body)
	body.position = center_cells * CELL_PIXELS
	return body
