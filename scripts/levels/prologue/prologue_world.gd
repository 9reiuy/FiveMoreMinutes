extends "res://scripts/levels/prologue/level_01/maintenance_world.gd"
## The authored regions share one Player, Camera and floor graph.

const GARAGE_AREA := preload("res://scripts/levels/prologue/level_02/parking_garage_area.gd")
const GARAGE_BOSS_CINEMATIC := preload("res://scripts/levels/prologue/level_02/garage_boss_cinematic.gd")
const STORAGE_AREA := preload("res://scripts/levels/prologue/level_03/storage_warehouse_area.gd")
const CONTROL_LOCK := preload("res://scripts/story/story_player_control_lock.gd")
const TRANSIT_AREA := preload("res://scripts/levels/prologue/level_04/transit_concourse_area.gd")
const METRO_AREA := preload("res://scripts/levels/prologue/metro/linked_metro_area.gd")
const TRAIN_CHAPTER := preload("res://scripts/levels/prologue/metro/train_chapter.gd")
const VAN_AMBUSH := preload("res://scripts/levels/prologue/level_02/parking_van_ambush.gd")
const GARAGE_EXIT_LINGER := preload("res://scripts/levels/prologue/level_02/garage_exit_phone_linger.gd")
const PROLOGUE_MUSIC := preload("res://scripts/levels/prologue/prologue_music.gd")
const MUSIC_CUE := PROLOGUE_MUSIC.Cue
const COMBAT_BARKS := preload("res://scripts/story/combat_bark_director.gd")
const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
const TIMELINE_CARD := preload("res://scenes/story/twenty_minutes_earlier.tscn")
const TUTORIAL_STAGE := preload("res://scripts/levels/tutorial/prologue_tutorial_stage.gd")
const MAINTENANCE_ENTRY_ORDERS := preload("res://scripts/levels/prologue/level_01/maintenance_entry_orders.gd")
const PLAYER_EXPRESSIONS := preload("res://scripts/entities/player_expression_effect.gd")
const STORY_LOADOUT := preload("res://scripts/story/chapter_loadout.gd")
const LINK := Rect2i(38, 5, 3, 2)
const GARAGE_OFFSET := Vector2i(43, -19)
const GARAGE_ROOM_ID := 4
const STORAGE_ROOM_ID := GARAGE_ROOM_ID + 1
const STORAGE_OFFSET := GARAGE_OFFSET + Vector2i(GARAGE_AREA.EXIT.end.x, GARAGE_AREA.EXIT.position.y)
const STORAGE_MOUTH_X := STORAGE_OFFSET.x + STORAGE_AREA.WEST_EDGE
const GARAGE_EXIT_WALK_X := STORAGE_MOUTH_X - .80
const STORAGE_ENTRY_POSITION := Vector2(STORAGE_OFFSET) + Vector2(.92, .5)
const TRANSIT_ROOM_ID := STORAGE_ROOM_ID + 1
const STORAGE_EXIT_EDGE := STORAGE_OFFSET + Vector2i(STORAGE_AREA.EXIT.end.x, STORAGE_AREA.EXIT.position.y)
const TRANSIT_OFFSET := STORAGE_EXIT_EDGE - TRANSIT_AREA.SERVICE.position
const TRANSIT_MOUTH_X := STORAGE_EXIT_EDGE.x - .5
const TRANSIT_REVEAL_X := TRANSIT_MOUTH_X + .42
const METRO_ROOM_ID := TRANSIT_ROOM_ID + 1
const TRANSIT_NORTH_EDGE := TRANSIT_OFFSET + TRANSIT_AREA.SPINE.position
const METRO_OFFSET := TRANSIT_NORTH_EDGE - Vector2i(METRO_AREA.NECK.position.x, METRO_AREA.NECK.end.y)
const METRO_MOUTH_Z := TRANSIT_NORTH_EDGE.y - .5
const METRO_REVEAL_Z := METRO_MOUTH_Z - .85
const MAINTENANCE_ROOM_COUNT := 3
const LINK_START_X := LINK.position.x - .5
const GARAGE_MOUTH_X := LINK.end.x - .5
# Let the player's collision circle clear the return plane before sealing it.
const GARAGE_REVEAL_X := GARAGE_MOUTH_X + .42
const JOINED_MAINTENANCE_FADE := Vector4(-.5, 2.2, 36.6, GARAGE_REVEAL_X)
const UNLOAD_BATCH_SIZE := 8

signal linked_level_finished
signal train_chapter_started
signal train_chapter_completed
signal tutorial_hard_cut_completed
signal tutorial_punchline_finished
signal tutorial_monitor_destroyed
signal story_checkpoint_reached(checkpoint: Dictionary)

@export var debug_force_ng_plus := false:
	set(value):
		debug_force_ng_plus = value
		if is_instance_valid(_tutorial_stage):
			_tutorial_stage.refresh_monitor_playthrough()
var game_cleared_once := false:
	set(value):
		game_cleared_once = value
		if is_instance_valid(_tutorial_stage):
			_tutorial_stage.refresh_monitor_playthrough()
var story_mode := false
var story_checkpoint: Dictionary = {}
var _restoring_story_checkpoint := false

var garage_visible := false
var garage_exit_reached := false
var storage_finished := false
var transit_finished := false
var metro_reached_platform := false
var _exit_unlocked := false
var van_ambush: VAN_AMBUSH
var _garage: GARAGE_AREA
var _garage_art: Array[Node3D] = []
var _maintenance_nodes: Array[Node] = []
var _garage_nodes: Array[Node] = []
var _storage_nodes: Array[Node] = []
var _transit_nodes: Array[Node] = []
var _unload_queue: Array[WeakRef] = []
var _backstop: CollisionShape2D
var _storage_art: Node3D
var _storage_cutout: AUTHORED_CUTOUT
var _storage_backstop: CollisionShape2D
var _storage_door: PhysicalDoor3D
var _garage_boss: GARAGE_BOSS_CINEMATIC
var _garage_exit_linger: GARAGE_EXIT_LINGER
var _prologue_music: PROLOGUE_MUSIC
var _combat_barks: COMBAT_BARKS
var _transit_art: Node3D
var _transit: TRANSIT_AREA
var _transit_cutout: AUTHORED_CUTOUT
var _transit_backstop: CollisionShape2D
var _metro: METRO_AREA
var _metro_backstop: CollisionShape2D
var _train: TRAIN_CHAPTER
var _prepared_train: TRAIN_CHAPTER
var _train_transfer := false
var _train_control_lock: CONTROL_LOCK
var _train_cover: CanvasLayer
var _storage_blocked_cells: Dictionary = {}
var _pending_guards: Array[Dictionary] = []
var _garage_return_zoom := -1.0
var _tutorial_stage: Node
var _tutorial_active := false
var _tutorial_post_cut_hold := false
var _entry_orders: MAINTENANCE_ENTRY_ORDERS
var _had_tutorial_hard_cut := false
var _resume_maintenance_after_death := false
var _maintenance_cutout: AUTHORED_CUTOUT
var _maintenance_environment: Environment
var _tutorial_environment: Environment
var _saved_maintenance_colliders: Dictionary = {}
var _saved_opening_enemy_state: Dictionary = {}
var _tutorial_camera_fov := GAMEPLAY_CAMERA_FOV
var _tutorial_camera_aim_scale := 1.0
var _tutorial_camera_tween: Tween
var _tutorial_aim_tween: Tween
var _tutorial_empty_cue_shown := false
var _default_camera_local_transform := Transform3D.IDENTITY
var _default_camera_near := 0.05
var _has_default_camera_pose := false


func should_start_in_tutorial() -> bool:
	# A continued story uses the same dormant 0-1 guard as the tutorial hard cut.
	if story_mode or _resume_maintenance_after_death:
		return true
	return start_in_tutorial \
		and not OS.get_cmdline_user_args().has("--skip-tutorial") \
		and not OS.get_cmdline_user_args().has("--train-only")


func is_tutorial_active() -> bool:
	return _tutorial_active


func is_intro_input_locked() -> bool:
	if _tutorial_post_cut_hold or is_wounded_guard_dialogue_active() or is_instance_valid(_garage_boss) or (is_instance_valid(_garage_exit_linger) and _garage_exit_linger.active):
		return true
	if not _tutorial_active or not is_instance_valid(_tutorial_stage):
		return false
	var intro: Node = _tutorial_stage.get("crt_intro")
	return is_instance_valid(intro) and bool(intro.call("is_input_locked"))


func _ready() -> void:
	if camera_3d != null:
		_default_camera_local_transform = camera_3d.transform
		_default_camera_near = camera_3d.near
		_has_default_camera_pose = true
	super._ready()
	run_interface.hud.hide()
	player.collision_mask |= METRO_AREA.PLAYER_EDGE_LAYER
	if is_instance_valid(player) and player.has_signal(&"empty_fire_attempted") and not player.empty_fire_attempted.is_connected(_on_player_empty_fire_attempted):
		player.empty_fire_attempted.connect(_on_player_empty_fire_attempted)


func _get_skeleton_source() -> Dictionary:
	var layout := MAINTENANCE_LAYOUT.build()
	var parking := GARAGE_AREA.layout_source("garage", GARAGE_OFFSET)
	var storage := STORAGE_AREA.room_source(STORAGE_OFFSET)
	var transit := TRANSIT_AREA.room_source(TRANSIT_OFFSET)
	var metro := METRO_AREA.room_source(METRO_OFFSET)
	var cells: Array[String] = []
	for z in range(LINK.position.y, LINK.end.y):
		for x in range(LINK.position.x, LINK.end.x):
			cells.append("%d,%d" % [x, z])
	layout.type = "LINKED_MAINTENANCE_GARAGE_STORAGE_TRANSIT_METRO"
	layout.rooms.append({"id":"service", "label":"维修通道", "kind":"corridor", "cells":cells,
		"bounds":{"x":LINK.position.x, "y":LINK.position.y, "w":LINK.size.x, "h":LINK.size.y}})
	layout.anchors.service = "%d,%d" % [LINK.get_center().x, LINK.get_center().y]
	layout.rooms.append(parking.rooms[0])
	layout.rooms.append(storage)
	layout.rooms.append(transit)
	layout.rooms.append(metro)
	layout.anchors.merge(parking.anchors)
	var stockroom := STORAGE_AREA.HALL.get_center() + STORAGE_OFFSET
	layout.anchors.storage = "%d,%d" % [stockroom.x, stockroom.y]
	var concourse := TRANSIT_AREA.SPINE.get_center() + TRANSIT_OFFSET
	layout.anchors.transit = "%d,%d" % [concourse.x, concourse.y]
	var platform := METRO_OFFSET + Vector2i(2, 6)
	layout.anchors.metro = "%d,%d" % [platform.x, platform.y]
	var bounds := ADAPTER.rect(layout.bounds).merge(LINK).merge(ADAPTER.rect(parking.bounds))
	bounds = bounds.merge(ADAPTER.rect(storage.bounds)).merge(ADAPTER.rect(transit.bounds))
	bounds = bounds.merge(ADAPTER.rect(metro.bounds))
	layout.bounds = {"x":bounds.position.x, "y":bounds.position.y, "w":bounds.size.x, "h":bounds.size.y}
	layout.doors.append({"a":"arena", "b":"service", "vertical":true, "line":LINK.position.x,
		"start":LINK.position.y, "width":LINK.size.y, "glass":false, "open":true})
	layout.doors.append({"a":"service", "b":"garage", "vertical":true, "line":LINK.end.x,
		"start":LINK.position.y, "width":LINK.size.y, "glass":false, "open":true})
	layout.doors.append({"a":"garage", "b":"storage", "vertical":true, "line":STORAGE_OFFSET.x,
		"start":STORAGE_OFFSET.y, "width":STORAGE_AREA.ENTRY.size.y, "glass":false, "open":true})
	layout.doors.append({"a":"storage", "b":"transit", "vertical":true, "line":STORAGE_EXIT_EDGE.x,
		"start":STORAGE_EXIT_EDGE.y, "width":STORAGE_AREA.EXIT.size.y, "glass":false, "open":true})
	layout.doors.append({"a":"transit", "b":"metro", "vertical":false, "line":TRANSIT_NORTH_EDGE.y,
		"start":TRANSIT_NORTH_EDGE.x, "width":METRO_AREA.NECK.size.x, "glass":false, "open":true})
	return layout


func _validate_layout() -> Dictionary:
	var report := _validate_floor_connectivity()
	report["graph_connected"] = _room_graph_is_connected()
	var far_cells := METRO_AREA.FAR_PLATFORM.get_area()
	var far_start := METRO_OFFSET + METRO_AREA.FAR_PLATFORM.position
	report["far_platform_connected"] = _floor_distances(far_start).size() == far_cells
	report["all_player_floor_reachable"] = int(report.reachable_floor_count) + far_cells == floor_cells.size()
	var last_cell := METRO_AREA.PLATFORM.position + METRO_OFFSET
	report["valid"] = (rooms.size() == METRO_ROOM_ID + 1 and report.graph_connected
		and report.all_player_floor_reachable and report.far_platform_connected and report.all_room_centers_reachable
		and floor_cells.has(spawn_cell) and floor_cells.has(last_cell))
	return report


func _area_root(parent: Node3D, title: String, offset: Vector2i) -> Node3D:
	var area := Node3D.new()
	area.name = title
	area.position = Vector3(offset.x, 0.0, offset.y)
	area.hide()
	parent.add_child(area)
	return area


func _garage_root(parent: Node3D) -> Node3D:
	var area := _area_root(parent, "GarageArea", GARAGE_OFFSET)
	_garage_art.append(area)
	_garage_nodes.append(area)
	return area


func _build_floor() -> void:
	_build_maintenance_floor(MAINTENANCE_ROOM_COUNT, JOINED_MAINTENANCE_FADE)
	var concrete := MAINTENANCE.concrete(true)
	concrete.set_shader_parameter("passage_end_fade", JOINED_MAINTENANCE_FADE)
	MAINTENANCE.box(floor_root, "LinkSlab", Vector3(GARAGE_REVEAL_X - LINK_START_X, .12, LINK.size.y),
		Vector3((LINK_START_X + GARAGE_REVEAL_X) * .5, -.06, LINK.position.y + .5), concrete)
	_track_children(_maintenance_nodes, floor_root)
	var first_body := collision_root.get_child_count()
	_garage = GARAGE_AREA.new(self, _garage_root(floor_root), _garage_root(wall_root), GARAGE_OFFSET, true, true)
	_garage.build_floor()
	_track_children(_garage_nodes, collision_root, first_body)


func _build_walls() -> void:
	authored_cutout = AUTHORED_CUTOUT.new()
	var first_wall := wall_root.get_child_count()
	var first_body := collision_root.get_child_count()
	var north := LINK.position.y - .5
	var south := LINK.end.y - .5
	MAINTENANCE_GEOMETRY.build_boundaries(self, Vector2(north, south), JOINED_MAINTENANCE_FADE)
	for edge: Vector2 in [Vector2(north - .19, north), Vector2(south, south + .19)]:
		var outline := PackedVector2Array([Vector2(LINK_START_X, edge.x), Vector2(GARAGE_REVEAL_X, edge.x),
			Vector2(GARAGE_REVEAL_X, edge.y), Vector2(LINK_START_X, edge.y)])
		var is_front := edge.x == south
		MAINTENANCE_GEOMETRY._add_boundary(self, outline, .65 if is_front else 2.6, "LinkSideWall", JOINED_MAINTENANCE_FADE)
	_track_children(_maintenance_nodes, collision_root, first_body)
	var frame := MAINTENANCE.metal(Color("33404a"), .60)
	for z: float in [north - .045, south + .045]:
		authored_cutout.register_mesh(MAINTENANCE.box(wall_root, "LinkJamb", Vector3(.24, 2.18, .17),
			Vector3(GARAGE_MOUTH_X, 1.09, z), frame))
	authored_cutout.register_mesh(MAINTENANCE.box(wall_root, "LinkLintel", Vector3(.26, .16, LINK.size.y + .23),
		Vector3(GARAGE_MOUTH_X, 2.17, (north + south) * .5), frame))
	_track_children(_maintenance_nodes, wall_root, first_wall)
	_maintenance_cutout = authored_cutout
	first_body = collision_root.get_child_count()
	_garage.build_walls()
	_track_children(_garage_nodes, collision_root, first_body)
	_backstop = _make_backstop("LinkBackstop", Vector2(GARAGE_MOUTH_X, (north + south) * .5),
		LINK.size.y, not spawn_content)
	_garage_nodes.append(_backstop.get_parent())
	_storage_backstop = _make_backstop("StorageBackstop", Vector2(STORAGE_MOUTH_X, STORAGE_OFFSET.y + .5),
		STORAGE_AREA.ENTRY.size.y, not spawn_content)
	_storage_nodes.append(_storage_backstop.get_parent())
	first_body = collision_root.get_child_count()
	_storage_art = _area_root(floor_root, "StorageArea", STORAGE_OFFSET)
	_storage_nodes.append(_storage_art)
	var storage := STORAGE_AREA.new(self, _storage_art, STORAGE_OFFSET)
	storage.build()
	_storage_cutout = storage.cutout
	_track_children(_storage_nodes, collision_root, first_body)
	_storage_blocked_cells = STORAGE_AREA.blocked_cells(STORAGE_OFFSET)
	var exit_center_z := STORAGE_EXIT_EDGE.y + (STORAGE_AREA.EXIT.size.y - 1) * .5
	_transit_backstop = _make_backstop("TransitBackstop", Vector2(TRANSIT_MOUTH_X, exit_center_z),
		STORAGE_AREA.EXIT.size.y, not spawn_content)
	_transit_nodes.append(_transit_backstop.get_parent())
	first_body = collision_root.get_child_count()
	_transit_art = _area_root(floor_root, "TransitArea", TRANSIT_OFFSET)
	_transit_nodes.append(_transit_art)
	_transit = TRANSIT_AREA.new(self, _transit_art, TRANSIT_OFFSET)
	_transit.build()
	_transit_cutout = _transit.cutout
	_track_children(_transit_nodes, collision_root, first_body)
	var metro_center_x := TRANSIT_NORTH_EDGE.x + (METRO_AREA.NECK.size.x - 1) * .5
	# The collision circle is above the player's feet. Seal the northward join at the feet.
	var metro_stop_z := METRO_MOUTH_Z + config.player_collision_offset.y / CELL_PIXELS
	_metro_backstop = _make_backstop("MetroBackstop", Vector2(metro_center_x, metro_stop_z),
		METRO_AREA.NECK.size.x, not spawn_content, true)
	var metro_art := _area_root(floor_root, "MetroArea", METRO_OFFSET)
	metro_art.process_mode = Node.PROCESS_MODE_DISABLED
	_metro = METRO_AREA.new(self, metro_art, METRO_OFFSET)
	_metro.build()


func _make_backstop(title: String, at: Vector2, width: float, disabled: bool, horizontal := false) -> CollisionShape2D:
	var body := StaticBody2D.new()
	body.name = title
	body.position = at * CELL_PIXELS
	body.collision_layer = 4
	body.collision_mask = 0
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = (Vector2(width + .22, .08) if horizontal else Vector2(.08, width + .22)) * CELL_PIXELS
	collision.shape = shape
	collision.disabled = disabled
	body.add_child(collision)
	collision_root.add_child(body)
	return collision


func _build_doors() -> void:
	var center := Vector2(STORAGE_OFFSET) + STORAGE_AREA.RETURN_DOOR_CENTER
	_storage_door = DOOR_SCENE.instantiate() as PhysicalDoor3D
	_storage_door.name = "StorageServiceDoor"
	_storage_door.position = Vector3(center.x, 0.0, center.y)
	_storage_door.set_meta(&"door_id", _next_door_id)
	_storage_door.set_meta(&"office_metal_door", true)
	_storage_door.set_meta(&"surface_tint", Color("748982"))
	_storage_door.configure(STORAGE_AREA.RETURN_DOOR_WIDTH, STORAGE_AREA.RETURN_DOOR_HEIGHT,
		.095, "right", _next_door_id, &"single")
	_storage_door.hide()
	door_root.add_child(_storage_door)
	var panel_finish := _storage_door.left_visual.material_override.duplicate() as ShaderMaterial
	panel_finish.set_shader_parameter("panel_normal", STORAGE_AREA.SERVICE_DOOR_NORMAL)
	panel_finish.set_shader_parameter("panel_normal_scale", 4.2)
	_storage_door.left_visual.material_override = panel_finish
	_storage_cutout.register_tree(_storage_door, true)
	var first_body := collision_root.get_child_count()
	_storage_door.configure_gameplay_collision(collision_root, CELL_PIXELS, WORLD_WALL_LAYER)
	_storage_door.set_gameplay_collision_enabled(false)
	_storage_door.set_physics_process(false)
	_storage_nodes.append(_storage_door)
	_track_children(_storage_nodes, collision_root, first_body)


func _build_ceiling_lights() -> void:
	super._build_ceiling_lights()
	_maintenance_environment = $Lighting/WorldEnvironment.environment
	var fixture := MAINTENANCE.cold_fixture(ceiling_light_root, "LinkCeilingLamp",
		Vector3((LINK_START_X + GARAGE_MOUTH_X) * .5, 2.31, LINK.position.y + .22), 2, PI * .5)
	var light: OmniLight3D = fixture.get_node("ColdPool")
	light.omni_range = 3.6
	light.light_energy = 1.30
	_track_children(_maintenance_nodes, ceiling_light_root)
	_garage.build_lighting(_garage_root(ceiling_light_root))


func _spawn_random_content() -> void:
	super._spawn_random_content()
	_garage.spawn_guards(GARAGE_ROOM_ID)
	_set_garage_enemies_active(false)


func _spawn_room_encounter(room_id: int) -> void:
	# Downstream regions use their authored rosters and triggers.
	if _train == null and room_id < GARAGE_ROOM_ID:
		super._spawn_room_encounter(room_id)


func _set_room_content_active(room_id: int, active: bool) -> void:
	if _tutorial_active or (_tutorial_post_cut_hold and room_id < GARAGE_ROOM_ID):
		return
	if _train != null:
		return
	# The station controls when its train passengers start combat.
	if ((room_id < GARAGE_ROOM_ID and not garage_visible and not garage_exit_reached)
		or (room_id == STORAGE_ROOM_ID and garage_exit_reached and not storage_finished)
		or (room_id == TRANSIT_ROOM_ID and storage_finished and not transit_finished)):
		super._set_room_content_active(room_id, active)


func _update_otxo_room_tracking() -> void:
	if _tutorial_active:
		return
	if _train != null:
		var room_id := int(room_cells.get(_cell_for_gameplay_position(player.global_position), -1))
		if room_id >= 0 and room_id != current_room_id:
			set_current_room_id(room_id)
		return
	# Wait until the collision circle clears the seam to activate the next area.
	var player_x := player.global_position.x / CELL_PIXELS
	if (garage_visible and player_x >= STORAGE_MOUTH_X
		or garage_exit_reached and not storage_finished and player_x >= TRANSIT_MOUTH_X
		or storage_finished and not transit_finished and player.global_position.y / CELL_PIXELS <= METRO_MOUTH_Z):
		return
	super._update_otxo_room_tracking()


func _spawn_elevator() -> bool:
	super._spawn_elevator()
	_track_children(_maintenance_nodes, wake_exit_root)
	van_ambush = _garage.build_portals(_garage_root(wake_exit_root), GARAGE_ROOM_ID)
	if is_instance_valid(van_ambush):
		van_ambush.set_physics_process(false)
	return true


func _clear_generated_building() -> void:
	if is_instance_valid(_prologue_music):
		_prologue_music.queue_free()
		_prologue_music = null
	_cancel_garage_boss()
	_cancel_garage_exit_linger()
	if _entry_orders != null:
		_entry_orders.finish()
		_entry_orders = null
	if _train != null:
		_train.reset()
		_train = null
	_prepared_train = null
	_end_train_transfer()
	if is_instance_valid(van_ambush):
		van_ambush.reset_camera()
	if _garage_return_zoom >= 0.0:
		clear_dialogue_focus()
		dialogue_camera.dialogue_zoom_factor = _garage_return_zoom
		_garage_return_zoom = -1.0
	van_ambush = null
	_garage_art.clear()
	_garage_nodes.clear()
	_storage_nodes.clear()
	_transit_nodes.clear()
	_maintenance_nodes.clear()
	_unload_queue.clear()
	_backstop = null
	_storage_art = null
	_storage_cutout = null
	_storage_backstop = null
	_storage_door = null
	_transit_art = null
	_transit_cutout = null
	_transit_backstop = null
	_transit = null
	_metro = null
	_metro_backstop = null
	_storage_blocked_cells.clear()
	_pending_guards.clear()
	_garage = null
	garage_visible = false
	garage_exit_reached = false
	storage_finished = false
	transit_finished = false
	metro_reached_platform = false
	_tutorial_active = false
	_tutorial_post_cut_hold = false
	_tutorial_empty_cue_shown = false
	if is_instance_valid(player):
		if player.has_meta(&"no_reload_weapon_lock"):
			player.remove_meta(&"no_reload_weapon_lock")
		if player.has_meta(&"tutorial_manual_reload"):
			player.remove_meta(&"tutorial_manual_reload")
	if is_instance_valid(_tutorial_stage):
		_tutorial_stage.queue_free()
		_tutorial_stage = null
	_maintenance_cutout = null
	_maintenance_environment = null
	_tutorial_environment = null
	_saved_maintenance_colliders.clear()
	_saved_opening_enemy_state.clear()
	_exit_unlocked = false
	reset_tutorial_camera_push(0.0)
	super._clear_generated_building()


func regenerate(requested_seed: int = seed) -> bool:
	var generated := super.regenerate(requested_seed)
	var resume_maintenance := _resume_maintenance_after_death
	_resume_maintenance_after_death = false
	if generated:
		if story_mode and not story_checkpoint.is_empty():
			# Initial map generation precedes the shared combat UI. Restoring the
			# guard's death in 0-1 uses the same feedback path as a live shot.
			if is_instance_valid(run_interface):
				_restore_story_checkpoint()
			else:
				ready.connect(_restore_story_checkpoint, CONNECT_ONE_SHOT)
		elif resume_maintenance:
			_resume_maintenance_combat()
		elif should_start_in_tutorial():
			_activate_tutorial_stage()
	return generated


func story_equipment() -> Dictionary:
	return {"loadout": STORY_LOADOUT.capture(player, true), "helmet": player.helmet_equipped}


func _record_story_checkpoint(level: int) -> void:
	if not story_mode or _restoring_story_checkpoint or level <= int(story_checkpoint.get("level", 0)):
		return
	story_checkpoint = story_equipment()
	story_checkpoint["level"] = level
	story_checkpoint["position"] = [player.global_position.x, player.global_position.y]
	story_checkpoint_reached.emit(story_checkpoint.duplicate(true))


func _restore_story_checkpoint() -> void:
	_restoring_story_checkpoint = true
	var level := clampi(int(story_checkpoint.get("level", 1)), 1, 6)
	_had_tutorial_hard_cut = true
	_tutorial_empty_cue_shown = level > 1
	STORY_LOADOUT.restore(player, config, permanent_upgrades, story_checkpoint.get("loadout", {}))
	player.helmet_equipped = bool(story_checkpoint.get("helmet", false))
	var position_xy: Array = story_checkpoint.get("position", [])
	if level < 6 and position_xy.size() == 2:
		player.global_position = Vector2(float(position_xy[0]), float(position_xy[1]))
		PhysicsServer2D.body_set_state(player.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, player.global_transform)
	player.velocity = Vector2.ZERO
	last_safe_floor_position = player.global_position
	player.movement_enabled = true
	player.set_attacking_enabled(true)
	player.set_dash_enabled(true)
	if level == 1:
		_resume_maintenance_combat()
	elif level == 6:
		begin_train_chapter.call_deferred(true)
	else:
		_arrive_in_garage(level == 2)
		if level >= 3: _arrive_in_storage()
		if level >= 4: _arrive_in_transit()
		if level >= 5: _arrive_in_metro()
		set_current_room_id(GARAGE_ROOM_ID + level - 2)
	_restoring_story_checkpoint = false
	_update_camera_and_actor_projection(0.0)


func _resume_maintenance_combat() -> void:
	if player.selected_weapon_id != "basic":
		player.configure_weapon("basic", config, permanent_upgrades)
	commit_tutorial_hard_cut_to_maintenance()
	finish_tutorial_post_cut_hold()


func _activate_tutorial_stage() -> void:
	if _maintenance_environment == null and has_node("Lighting/WorldEnvironment"):
		_maintenance_environment = $Lighting/WorldEnvironment.environment
	if _maintenance_environment != null:
		_tutorial_environment = _maintenance_environment.duplicate() as Environment
		_tutorial_environment.background_mode = Environment.BG_COLOR
		_tutorial_environment.background_color = Color.BLACK
		_tutorial_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_tutorial_environment.ambient_light_color = Color("6e807b")
		_tutorial_environment.ambient_light_energy = 0.05
		_tutorial_environment.ssr_enabled = false
		_tutorial_environment.glow_enabled = true
		_tutorial_environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		_tutorial_environment.glow_hdr_threshold = 1.0
		_tutorial_environment.glow_intensity = 0.75
		_tutorial_environment.glow_bloom = 0.22
		preload("res://scripts/dream/surface_reflection_env.gd").apply(_tutorial_environment, "tutorial")
		$Lighting/WorldEnvironment.environment = _tutorial_environment

	_set_office_light_optics_enabled(false)
	set_maintenance_stage_visible(false, false)
	_set_maintenance_enemies_stage(false, false, false)

	_tutorial_stage = TUTORIAL_STAGE.new()
	add_child(_tutorial_stage)
	_tutorial_stage.setup(self)
	_tutorial_stage.monitor_destroyed.connect(func(): tutorial_monitor_destroyed.emit())
	_tutorial_stage.hard_cut_completed.connect(func():
		_record_story_checkpoint(1)
		tutorial_hard_cut_completed.emit())
	_tutorial_stage.punchline_cut_off.connect(func(): tutorial_punchline_finished.emit())

	authored_cutout = _tutorial_stage.facility.cutout
	_tutorial_active = true
	_tutorial_post_cut_hold = false
	_tutorial_empty_cue_shown = false
	current_room_id = 0

	var spawn_pos: Vector2 = _tutorial_stage.FACILITY.PLAYER_SPAWN
	player.position = spawn_pos
	player.global_position = spawn_pos
	if player is CollisionObject2D:
		PhysicsServer2D.body_set_state(player.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, spawn_pos))
	player.velocity = Vector2.ZERO
	player.set_meta(&"dream_room_id", 0)
	last_safe_floor_position = spawn_pos
	reset_tutorial_camera_push(0.0)
	camera_aim_offset = Vector3.ZERO
	_update_camera_and_actor_projection(0.0)


func restart_current_floor_after_death() -> bool:
	if not is_instance_valid(player):
		return false
	if _tutorial_active and is_instance_valid(_tutorial_stage):
		return _tutorial_stage.restart_from_tutorial_checkpoint()
	if _had_tutorial_hard_cut:
		_resume_maintenance_after_death = true
		if is_instance_valid(run_interface):
			run_interface._clear_death_presentation()
			run_interface.kills = 0
			run_interface.seconds = 0.0
		player.revive_for_floor_restart("basic", config, permanent_upgrades)
		player.configure_weapon("", config, permanent_upgrades)
		player.configure_weapon("basic", config, permanent_upgrades)
		run_finished = false
		var success := regenerate(seed)
		player_has_left_elevator_cab = true
		return success
	return super.restart_current_floor_after_death()


func _set_office_light_optics_enabled(enabled: bool) -> void:
	var optics := get_node_or_null("OfficeLightOptics")
	if not is_instance_valid(optics):
		optics = ceiling_light_root.get_node_or_null("OfficeLightOptics") if is_instance_valid(ceiling_light_root) else null
	if is_instance_valid(optics):
		if optics.has_method("snap_clear_slots"):
			optics.call("snap_clear_slots")
		optics.set("enabled", enabled)


func _set_subtree_collision_enabled(root_node: Node, enabled: bool) -> void:
	var nodes: Array[Node] = [root_node]
	nodes.append_array(root_node.find_children("*", "", true, false))
	for item in nodes:
		if item is CollisionObject2D:
			var id := item.get_instance_id()
			if not _saved_maintenance_colliders.has(id):
				_saved_maintenance_colliders[id] = {"layer": item.collision_layer, "mask": item.collision_mask}
			var saved: Dictionary = _saved_maintenance_colliders[id]
			item.collision_layer = int(saved.layer) if enabled else 0
			item.collision_mask = int(saved.mask) if enabled else 0
		elif item is CollisionShape2D or item is CollisionPolygon2D:
			var id := item.get_instance_id()
			if not _saved_maintenance_colliders.has(id):
				_saved_maintenance_colliders[id] = {"disabled": item.disabled}
			item.disabled = bool(_saved_maintenance_colliders[id].disabled) if enabled else true
		elif item is Area2D and item.name == "Hurtbox":
			var id := item.get_instance_id()
			if not _saved_maintenance_colliders.has(id):
				_saved_maintenance_colliders[id] = {"monitorable": item.monitorable}
			item.monitorable = bool(_saved_maintenance_colliders[id].monitorable) if enabled else false


func _actor_bridge(actor: Node2D) -> Node3D:
	if not is_instance_valid(actor) or not actor.has_meta(&"depth_visual_bridge"):
		return null
	var ref: Variant = actor.get_meta(&"depth_visual_bridge")
	return ref.get_ref() if ref is WeakRef else null


func _wake_bridge(bridge: Node3D, active: bool) -> void:
	if not is_instance_valid(bridge):
		return
	bridge.visible = active
	if bridge.has_method("set_room_presentation_active"):
		bridge.set_room_presentation_active(active)
	if active:
		if bridge.has_method("request_capture_refresh"):
			bridge.request_capture_refresh()
		if bridge.has_method("_process"):
			bridge.call("_process", 0.0)


func set_maintenance_stage_visible(visible_on: bool, collisions_on: bool) -> void:
	for node in _maintenance_nodes:
		if not is_instance_valid(node):
			continue
		if node.name == "WestEasterEgg":
			if node is Node3D:
				node.visible = visible_on and collisions_on
			node.set_process(collisions_on)
			_set_subtree_collision_enabled(node, collisions_on)
			continue
		if node is Node3D:
			node.visible = visible_on
		_set_subtree_collision_enabled(node, collisions_on)

	for prop in furniture_root.get_children():
		var prop_room := int(prop.get_meta(&"dream_room_id", -1))
		if prop_room >= 0 and prop_room < GARAGE_ROOM_ID:
			if prop is CanvasItem:
				prop.visible = visible_on
			_set_subtree_collision_enabled(prop, collisions_on)

	for bridge in actor_depth_bridges_root.get_children():
		var bridge_room := int(bridge.get_meta(&"dream_room_id", -1))
		if bridge is Furniture3DVisual and bridge_room >= 0 and bridge_room < GARAGE_ROOM_ID:
			bridge.visible = visible_on
			if bridge.has_method("set_room_presentation_active"):
				bridge.set_room_presentation_active(visible_on)


func _enforce_dead_enemy_nonblocking(enemy: EmployeeEnemy) -> void:
	if not is_instance_valid(enemy):
		return
	enemy.collision_layer = 0
	enemy.collision_mask = 0
	if enemy.body_collision != null:
		enemy.body_collision.disabled = true
		enemy.body_collision.set_deferred("disabled", true)
	if enemy.hurtbox_collision != null:
		enemy.hurtbox_collision.disabled = true
		enemy.hurtbox_collision.set_deferred("disabled", true)
	if enemy.hurtbox != null:
		enemy.hurtbox.collision_layer = 0
		enemy.hurtbox.monitorable = false
		enemy.hurtbox.set_deferred("monitorable", false)


func _set_maintenance_enemies_stage(opening_visible: bool, opening_active: bool, corridor_active: bool) -> void:
	if is_instance_valid(opening_enemy):
		if opening_enemy.dead:
			_enforce_dead_enemy_nonblocking(opening_enemy)
			opening_enemy.visible = opening_visible
			opening_enemy.set_player_vision_visible(opening_visible)
			_wake_bridge(_actor_bridge(opening_enemy), opening_visible)
		else:
			var id := opening_enemy.get_instance_id()
			if not _saved_opening_enemy_state.has(id):
				_saved_opening_enemy_state[id] = {
					"layer": opening_enemy.collision_layer,
					"mask": opening_enemy.collision_mask,
				}
			opening_enemy.set_room_runtime_active(opening_active)
			opening_enemy.set_room_preview_visible(opening_visible and not opening_active)
			opening_enemy.set_player_vision_visible(opening_visible or opening_active)
			opening_enemy.visible = opening_visible or opening_active
			if not opening_active:
				_enforce_dead_enemy_nonblocking(opening_enemy)
			else:
				var saved: Dictionary = _saved_opening_enemy_state[id]
				opening_enemy.collision_layer = int(saved.get("layer", 2))
				opening_enemy.collision_mask = int(saved.get("mask", 47))
				if opening_enemy.body_collision != null:
					opening_enemy.body_collision.disabled = false
					opening_enemy.body_collision.set_deferred("disabled", false)
				if opening_enemy.hurtbox_collision != null:
					opening_enemy.hurtbox_collision.disabled = false
					opening_enemy.hurtbox_collision.set_deferred("disabled", false)
				if opening_enemy.hurtbox != null:
					opening_enemy.hurtbox.monitorable = true
					opening_enemy.hurtbox.set_deferred("monitorable", true)
				opening_enemy.last_facing_direction = Vector2.LEFT
				opening_enemy._apply_live_facing(Vector2.LEFT)
			_wake_bridge(_actor_bridge(opening_enemy), opening_visible or opening_active)

	for enemy in enemy_root.get_children():
		if not enemy is EmployeeEnemy or enemy == opening_enemy:
			continue
		var room_id := int(enemy.get_meta(&"dream_room_id", -1))
		if room_id in [1, 2]:
			enemy.set_room_runtime_active(corridor_active)
			enemy.set_player_vision_visible(corridor_active)
			enemy.visible = corridor_active
			if corridor_active:
				enemy.hostile = true
				enemy._remember_target_position(player.global_position, 0)
				enemy.state = EmployeeEnemy.State.ATTACK_PLAYER
				enemy.reaction_left = 0.0
			_wake_bridge(_actor_bridge(enemy), corridor_active)


func set_tutorial_flash_preview(active: bool) -> void:
	if active:
		set_maintenance_stage_visible(true, false)
		if has_node("Lighting/WorldEnvironment") and _maintenance_environment != null:
			$Lighting/WorldEnvironment.environment = _maintenance_environment
		if _maintenance_cutout != null:
			authored_cutout = _maintenance_cutout
		_set_office_light_optics_enabled(false)
		_set_maintenance_enemies_stage(true, false, false)
		if is_instance_valid(opening_enemy):
			opening_enemy.hit_flash_left = 0.08
			if is_instance_valid(opening_enemy.outline_controller):
				opening_enemy.outline_controller.set_flash(0.08)
	else:
		_set_maintenance_enemies_stage(false, false, false)
		if is_instance_valid(opening_enemy):
			opening_enemy.hit_flash_left = 0.0
			if is_instance_valid(opening_enemy.outline_controller):
				opening_enemy.outline_controller.set_flash(0.0)
		set_maintenance_stage_visible(false, false)
		if has_node("Lighting/WorldEnvironment") and _tutorial_environment != null:
			$Lighting/WorldEnvironment.environment = _tutorial_environment
		if is_instance_valid(_tutorial_stage) and _tutorial_stage.facility != null:
			authored_cutout = _tutorial_stage.facility.cutout
		_set_office_light_optics_enabled(false)


func commit_tutorial_hard_cut_to_maintenance() -> void:
	_tutorial_active = false
	_tutorial_post_cut_hold = true
	_had_tutorial_hard_cut = true
	_tutorial_empty_cue_shown = false
	opening_complete = true
	opening_gun_collected = true

	set_maintenance_stage_visible(true, true)
	if has_node("Lighting/WorldEnvironment") and _maintenance_environment != null:
		$Lighting/WorldEnvironment.environment = _maintenance_environment
	if _maintenance_cutout != null:
		authored_cutout = _maintenance_cutout
	_set_office_light_optics_enabled(true)

	# Keep player clear of 0-1 entry props and boundaries on instant cut
	var cell_pos := player.global_position / CELL_PIXELS
	cell_pos.x = maxf(cell_pos.x, 0.45)
	cell_pos.y = clampf(cell_pos.y, 0.55, 10.90)
	if cell_pos.x >= 2.05 and cell_pos.x <= 4.95 and cell_pos.y <= 2.35:
		cell_pos.y = 2.48
	player.global_position = cell_pos * CELL_PIXELS
	if player is CollisionObject2D:
		PhysicsServer2D.body_set_state(player.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, player.global_position))
	last_safe_floor_position = player.global_position

	player.remove_meta(&"tutorial_loan_weapon")
	# Force empty magazine upon hard-cut arrival so player must throw the gun
	player.ammo_states["basic"] = {"current": 0, "reserve": 0, "reload_left": 0.0}
	player.set_meta(&"no_reload_weapon_lock", true)
	player.set_meta(&"tutorial_manual_reload", true)
	player._emit_ammo_state()
	player.velocity = Vector2.ZERO
	player.movement_enabled = false
	player.set_attacking_enabled(false, true)
	player.set_dash_enabled(false)

	_set_maintenance_enemies_stage(true, true, false)
	if is_instance_valid(opening_enemy) and not opening_enemy.dead:
		opening_enemy.global_position = Vector2(6.0, 5.5) * CELL_PIXELS
		var shot_dir := (opening_enemy.global_position - player.global_position).normalized()
		if shot_dir.length_squared() <= 0.001:
			shot_dir = Vector2.RIGHT
		opening_enemy.set_meta(&"skip_time_reserve_credit", true)
		super.resolve_player_hit(opening_enemy, maxf(opening_enemy.current_health + 25.0, 50.0),
			player.global_position, &"player_projectile_basic")
		opening_enemy.velocity *= 0.30
		if "knockback_velocity" in opening_enemy:
			opening_enemy.set("knockback_velocity", Vector2(opening_enemy.get("knockback_velocity")) * 0.30)
		_enforce_dead_enemy_nonblocking(opening_enemy)
		spawn_black_blood(opening_enemy.global_position, shot_dir, true, 0, 1.45)
	_entry_orders = MAINTENANCE_ENTRY_ORDERS.new()
	_entry_orders.prepare(self, _tutorial_stage.talk_prompt if is_instance_valid(_tutorial_stage) else null)


func set_tutorial_camera_push(target_fov: float, target_aim_scale: float, duration := 0.24, punch_dip := 1.4) -> void:
	if is_instance_valid(_tutorial_camera_tween):
		_tutorial_camera_tween.kill()
		_tutorial_camera_tween = null
	if is_instance_valid(_tutorial_aim_tween):
		_tutorial_aim_tween.kill()
		_tutorial_aim_tween = null
	var clamped_fov := clampf(target_fov, 18.5, GAMEPLAY_CAMERA_FOV)
	var dip_fov := maxf(clamped_fov - punch_dip, 18.0)
	_tutorial_camera_tween = create_tween().set_ignore_time_scale(true)
	_tutorial_camera_tween.tween_property(self, "_tutorial_camera_fov", dip_fov, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tutorial_camera_tween.tween_property(self, "_tutorial_camera_fov", clamped_fov, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tutorial_aim_tween = create_tween().set_ignore_time_scale(true)
	_tutorial_aim_tween.tween_property(self, "_tutorial_camera_aim_scale", clampf(target_aim_scale, 0.0, 1.0), duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func reset_tutorial_camera_push(duration := 0.65) -> void:
	if is_instance_valid(_tutorial_camera_tween):
		_tutorial_camera_tween.kill()
		_tutorial_camera_tween = null
	if is_instance_valid(_tutorial_aim_tween):
		_tutorial_aim_tween.kill()
		_tutorial_aim_tween = null
	if duration <= 0.0:
		_tutorial_camera_fov = GAMEPLAY_CAMERA_FOV
		_tutorial_camera_aim_scale = 1.0
		return
	_tutorial_camera_tween = create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tutorial_camera_tween.tween_property(self, "_tutorial_camera_fov", GAMEPLAY_CAMERA_FOV, duration)
	_tutorial_aim_tween = create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tutorial_aim_tween.tween_property(self, "_tutorial_camera_aim_scale", 1.0, duration)


func finish_tutorial_post_cut_hold() -> void:
	if not _tutorial_post_cut_hold:
		return
	if _entry_orders != null:
		_entry_orders.finish()
		_entry_orders = null
	_tutorial_post_cut_hold = false
	reset_tutorial_camera_push(0.65)
	_set_maintenance_enemies_stage(true, true, true)
	if not player.dead:
		player.movement_enabled = true
		player.set_attacking_enabled(true)
		player.set_dash_enabled(true)
	if is_instance_valid(level_ambience) and not OS.get_cmdline_user_args().has("--train-only"):
		_play_maintenance_ambience()
	_activate_prologue_barks(&"0-1")
	if is_instance_valid(_tutorial_stage):
		_tutorial_stage.finish_maintenance_handoff()


func _on_player_empty_fire_attempted() -> void:
	if not _had_tutorial_hard_cut or _tutorial_active or _tutorial_post_cut_hold or _tutorial_empty_cue_shown:
		return
	if not is_instance_valid(player) or not bool(player.get_meta(&"no_reload_weapon_lock", false)):
		return
	if is_instance_valid(run_interface) and run_interface.play_player_cue("扔出去", 2.0, OPENING_THROW_ART, "没子弹了"):
		_tutorial_empty_cue_shown = true
		player.play_character_expression(PLAYER_EXPRESSIONS.MainExpression.SPEECHLESS, false)


func skip_tutorial_to_maintenance() -> void:
	if not _tutorial_active or not is_instance_valid(_tutorial_stage):
		return
	_tutorial_stage.force_skip_to_range_beat(3)
	_tutorial_stage._execute_beat3_hard_cut()
	finish_tutorial_post_cut_hold()


func resolve_player_hit(enemy: Node, base_damage: float, hit_origin: Vector2, damage_source: StringName = &"player_projectile") -> Dictionary:
	if _tutorial_active:
		if is_instance_valid(_tutorial_stage) and _tutorial_stage.handle_player_hit(enemy, base_damage, hit_origin, damage_source):
			return {"damage": base_damage, "source": damage_source}
		return {}
	return super.resolve_player_hit(enemy, base_damage, hit_origin, damage_source)


func spawn_weapon_muzzle(at_position: Vector2, direction: Vector2, effect_kind: StringName, source_actor: Node2D = null) -> void:
	if _tutorial_active and is_instance_valid(_tutorial_stage) and _tutorial_stage._range_blackout_active:
		return
	super.spawn_weapon_muzzle(at_position, direction, effect_kind, source_actor)
	if _tutorial_active and is_instance_valid(_tutorial_stage):
		_tutorial_stage.on_weapon_muzzle(at_position, direction, effect_kind, source_actor)


func add_projectile(projectile: Node2D, source_actor: Node2D = null) -> void:
	if is_instance_valid(_tutorial_stage) and _tutorial_stage.should_suppress_player_projectile(projectile, source_actor):
		projectile.consumed = true
		projectile.queue_free()
		return
	super.add_projectile(projectile, source_actor)
	if _tutorial_active and is_instance_valid(_tutorial_stage):
		_tutorial_stage.inspect_range_projectile(projectile, source_actor)


func _update_world_weapon_interaction() -> void:
	if _tutorial_active or _tutorial_post_cut_hold or is_instance_valid(_garage_boss) or (is_instance_valid(_garage_exit_linger) and _garage_exit_linger.active):
		return
	super._update_world_weapon_interaction()


func get_player_footstep_event(feet: Vector2) -> StringName:
	if _train == null and is_instance_valid(_transit_art) and _transit_art.is_visible_in_tree():
		if TRANSIT_AREA.SERVICE_DRAIN.has_point(feet / CELL_PIXELS - Vector2(TRANSIT_OFFSET)):
			return &"footstep_steel"
	return super.get_player_footstep_event(feet)


func _physics_process(delta: float) -> void:
	if _tutorial_active:
		return
	if _tutorial_post_cut_hold:
		if player.dead:
			finish_tutorial_post_cut_hold()
		elif _entry_orders != null:
			_entry_orders.advance(delta)
		return
	if not _train_transfer and _train != null:
		_train.advance(delta)
	# Start the downbeat in the same physics tick as the train phase change.
	# The first combat frame can take longer to draw than the entire handoff.
	if _prologue_music != null:
		_prologue_music.set_cue(_prologue_music_cue())
	if _train_transfer or _train != null:
		return
	if player.dead:
		_cancel_garage_boss()
		_cancel_garage_exit_linger()
		return
	if is_instance_valid(_garage_exit_linger) and _garage_exit_linger.active:
		_garage_exit_linger.advance(delta)
		return
	if is_instance_valid(_garage_boss):
		_garage_boss.advance(delta)
		if _garage_boss.beat == GARAGE_BOSS_CINEMATIC.Beat.DONE:
			_cancel_garage_boss()
			_start_garage_combat()
		return
	var at := _player_ground_anchor_position()
	var cell := _cell_for_gameplay_position(at)
	var x := at.x / CELL_PIXELS
	var z := at.y / CELL_PIXELS
	var room_id := int(room_cells.get(cell, -1))
	if transit_finished:
		var platform_depth := z - METRO_OFFSET.y
		if (not metro_reached_platform and platform_depth <= METRO_AREA.PLATFORM_REACH_Z
			and METRO_AREA.PLATFORM.has_point(cell - METRO_OFFSET)):
			metro_reached_platform = true
			linked_level_finished.emit()
		_metro.update_service(delta, METRO_ROOM_ID)
		if _metro.player_has_boarded(at):
			begin_train_chapter.call_deferred()
	elif storage_finished:
		var cleared := not spawn_content or (_pending_guards.is_empty() and _get_alive_employee_count() == 0)
		_set_exit_access(_metro_backstop, cleared)
		if cleared and _transit != null:
			_transit.approach_station(at/CELL_PIXELS-Vector2(TRANSIT_OFFSET))
		if cleared and z <= METRO_REVEAL_Z and room_id == METRO_ROOM_ID:
			_arrive_in_metro()
	elif garage_exit_reached:
		var cleared := not spawn_content or (_pending_guards.is_empty() and _get_alive_employee_count_in_room(STORAGE_ROOM_ID) == 0)
		_set_exit_access(_transit_backstop, cleared)
		if cleared and x >= TRANSIT_REVEAL_X and room_id == TRANSIT_ROOM_ID:
			_arrive_in_transit()
	elif garage_visible:
		var cleared := not spawn_content or (is_instance_valid(van_ambush) and van_ambush.stage == VAN_AMBUSH.Stage.COMPLETE
			and _get_alive_employee_count() == 0)
		_set_exit_access(_storage_backstop, cleared)
		if cleared and x >= GARAGE_EXIT_WALK_X and (GARAGE_AREA.EXIT.has_point(cell - GARAGE_OFFSET) or room_id == STORAGE_ROOM_ID):
			_begin_garage_exit_linger()
	else:
		var cleared := not spawn_content or (opening_complete and not is_wounded_guard_dialogue_active()
			and _get_alive_employee_count() == _get_alive_employee_count_in_room(GARAGE_ROOM_ID) + get_spared_exit_guard_count())
		_set_exit_access(_backstop, cleared)
		if cleared and x >= GARAGE_REVEAL_X and room_id == GARAGE_ROOM_ID:
			_arrive_in_garage()


func _set_exit_access(gate: CollisionShape2D, unlocked: bool) -> void:
	_exit_unlocked = unlocked
	if is_instance_valid(gate) and gate.disabled != unlocked:
		gate.set_deferred("disabled", unlocked)


func is_player_dash_landing_allowed(position: Vector2) -> bool:
	if _tutorial_active and is_instance_valid(_tutorial_stage):
		return _tutorial_stage.is_player_dash_landing_allowed(position)
	if _train != null:
		return _train.dash_landing_allowed(position)
	var cell := _cell_for_gameplay_position(position)
	var room_id := int(room_cells.get(cell, -1))
	if transit_finished:
		return room_id == METRO_ROOM_ID and not METRO_AREA.FAR_PLATFORM.has_point(cell - METRO_OFFSET)
	if storage_finished:
		return room_id == TRANSIT_ROOM_ID or (_exit_unlocked and room_id == METRO_ROOM_ID)
	if garage_exit_reached:
		return room_id == STORAGE_ROOM_ID or (_exit_unlocked and room_id == TRANSIT_ROOM_ID)
	if garage_visible:
		return room_id == GARAGE_ROOM_ID or (_exit_unlocked and room_id == STORAGE_ROOM_ID)
	return (room_id >= 0 and room_id < GARAGE_ROOM_ID) or (_exit_unlocked and room_id == GARAGE_ROOM_ID)


func _arrive_in_garage(play_intro := true) -> void:
	_ensure_prologue_music()
	garage_visible = true
	_set_exit_access(_backstop, false)
	_retire_region(_maintenance_nodes, 0, GARAGE_ROOM_ID)
	for area in _garage_art:
		area.show()
	authored_cutout = _garage.cutout
	level_ambience.play_fixed_level(&"0-2", GARAGE_AREA.AMBIENCE_SOURCES, GARAGE_OFFSET)
	_record_story_checkpoint(2)
	if spawn_content and play_intro:
		_set_garage_enemies_active(false, true)
		_start_garage_boss()
	else:
		_start_garage_combat()


func _start_garage_combat() -> void:
	_set_garage_enemies_active(true)
	if is_instance_valid(van_ambush):
		van_ambush.begin_player_tracking()
	_activate_prologue_barks(&"0-2")


func _start_garage_boss() -> void:
	if is_instance_valid(_combat_barks):
		_combat_barks.clear_all()
	_garage_boss = GARAGE_BOSS_CINEMATIC.new()
	_garage_boss.name = "GarageBossCinematic"
	add_child(_garage_boss)
	_garage_boss.play(self, GARAGE_OFFSET, GARAGE_AREA.EXIT, _storage_backstop.get_parent() as PhysicsBody2D)


func _cancel_garage_boss() -> void:
	if is_instance_valid(_garage_boss):
		_garage_boss.cancel()
		_garage_boss.queue_free()
	_garage_boss = null


func _begin_garage_exit_linger() -> void:
	if is_instance_valid(_garage_exit_linger) and _garage_exit_linger.active:
		return
	if is_instance_valid(_combat_barks):
		_combat_barks.clear_all()
	var phone: Node3D = null
	if is_instance_valid(van_ambush):
		van_ambush.reset_camera()
		phone = van_ambush.ensure_dropped_phone()
	_garage_exit_linger = GARAGE_EXIT_LINGER.new()
	_garage_exit_linger.name = "GarageExitPhoneLinger"
	add_child(_garage_exit_linger)
	_garage_exit_linger.completed.connect(_on_garage_exit_linger_completed, CONNECT_ONE_SHOT)
	_garage_exit_linger.start(self, GARAGE_OFFSET, phone, STORAGE_ENTRY_POSITION * CELL_PIXELS, GARAGE_EXIT_WALK_X * CELL_PIXELS)


func _on_garage_exit_linger_completed() -> void:
	var cover: CanvasLayer = _garage_exit_linger.handoff_black_cover() if is_instance_valid(_garage_exit_linger) else null
	if is_instance_valid(cover):
		cover.reparent(self, false)
	if is_instance_valid(_garage_exit_linger):
		_garage_exit_linger.queue_free()
	_garage_exit_linger = null
	# Snap Rei cleanly inside the 0-3 doorway before swapping regions under black.
	var doorway := STORAGE_ENTRY_POSITION * CELL_PIXELS
	if is_instance_valid(player):
		player.global_position = doorway
		if player is CollisionObject2D:
			PhysicsServer2D.body_set_state(player.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, doorway))
		last_safe_floor_position = doorway
	_arrive_in_storage()
	if is_instance_valid(cover):
		var rect := cover.get_child(0) as ColorRect if cover.get_child_count() > 0 else null
		if is_instance_valid(rect):
			var reveal := create_tween().set_ignore_time_scale(true)
			reveal.tween_property(rect, "color:a", 0.0, 0.24)
			reveal.tween_callback(cover.queue_free)
		else:
			cover.queue_free()


func _cancel_garage_exit_linger() -> void:
	if is_instance_valid(_garage_exit_linger):
		_garage_exit_linger.cancel()
		_garage_exit_linger.queue_free()
	_garage_exit_linger = null


func _ensure_combat_barks() -> COMBAT_BARKS:
	if not is_instance_valid(_combat_barks):
		_combat_barks = COMBAT_BARKS.new()
		_combat_barks.name = "PrologueCombatBarks"
		add_child(_combat_barks)
		_combat_barks.configure(self)
	return _combat_barks


func _activate_prologue_barks(level_tag: StringName) -> void:
	if not spawn_content:
		return
	var barks := _ensure_combat_barks()
	barks.clear_all()
	match level_tag:
		&"0-1":
			barks.set_enemy_pools(YARN.REI_PROLOGUE, &"Prologue_Combat_Barks", &"0-1", [1, 2], 0.45)
		&"0-2":
			barks.set_enemy_pools(YARN.REI_PROLOGUE, &"Prologue_Combat_Barks", &"0-2", [GARAGE_ROOM_ID], 0.65)
		&"0-4":
			barks.set_enemy_pools(YARN.REI_PROLOGUE, &"Prologue_Combat_Barks", &"0-4", [TRANSIT_ROOM_ID], 0.65)
		&"0-5":
			barks.set_enemy_pools(YARN.REI_PROLOGUE, &"Prologue_Combat_Barks", &"0-5", [METRO_ROOM_ID], 0.80)


func _arrive_in_storage() -> void:
	_cancel_garage_boss()
	garage_exit_reached = true
	garage_visible = false
	_set_exit_access(_storage_backstop, false)
	if is_instance_valid(van_ambush):
		_garage_return_zoom = van_ambush.release_for_area_exit()
	van_ambush = null
	_retire_region(_garage_nodes, GARAGE_ROOM_ID, STORAGE_ROOM_ID)
	_backstop = null
	_garage_art.clear()
	_garage = null
	var environment: Environment = $Lighting/WorldEnvironment.environment
	environment.ambient_light_color = Color("929f96")
	environment.ambient_light_energy = .12
	_storage_art.show()
	authored_cutout = _storage_cutout
	_storage_door.show()
	_storage_door.set_gameplay_collision_enabled(true)
	_storage_door.wake_door_physics()
	if spawn_content:
		_pending_guards.assign(STORAGE_AREA.GUARDS)
	level_ambience.play_fixed_level(&"0-3", [
		{"label": &"ReturnExtract", "position": Vector3(6.395, 2.23, 4.43),
			"radius": 14.0, "unit_size": 5.5, "gain_db": -1.5},
		{"label": &"StorageSteamValve", "position": Vector3(13.8, .22, -.75),
			"radius": 10.0, "unit_size": 4.0, "gain_db": -4.0},
		{"label": &"StockroomExtract", "position": Vector3(20.395, 2.27, -.69),
			"radius": 14.0, "unit_size": 5.0, "gain_db": -1.5},
	], STORAGE_OFFSET)
	if is_instance_valid(_combat_barks):
		_combat_barks.clear_all()
	_record_story_checkpoint(3)


func _arrive_in_transit() -> void:
	storage_finished = true
	_set_exit_access(_transit_backstop, false)
	_pending_guards.clear()
	_storage_blocked_cells.clear()
	_retire_region(_storage_nodes, STORAGE_ROOM_ID, TRANSIT_ROOM_ID)
	_storage_art = null
	_storage_cutout = null
	_storage_door = null
	_storage_backstop = null
	var environment: Environment = $Lighting/WorldEnvironment.environment
	environment.ambient_light_color = Color("a7a695")
	environment.ambient_light_energy = .16
	_transit_art.show()
	authored_cutout = _transit_cutout
	if spawn_content:
		_pending_guards.assign(TRANSIT_AREA.GUARDS)
	level_ambience.play_fixed_level(&"0-4", [
		{"label": &"ServicePassageDrain", "position": Vector3(7.21, .10, 13.52),
			"radius": 13.0, "unit_size": 5.0, "gain_db": -2.0},
		{"label": &"LaundryVent", "position": Vector3(6.2, .82, 5.15),
			"radius": 12.0, "unit_size": 4.0, "gain_db": -3.0},
		{"label": &"NorthTunnelAir", "position": Vector3(12.8, 1.0, TRANSIT_AREA.SPINE.position.y),
			"radius": 19.0, "unit_size": 6.0, "gain_db": -1.5},
	], TRANSIT_OFFSET)
	_activate_prologue_barks(&"0-4")
	_record_story_checkpoint(4)


func _arrive_in_metro() -> void:
	transit_finished = true
	_pending_guards.clear()
	_set_exit_access(_metro_backstop, false)
	_retire_region(_transit_nodes, TRANSIT_ROOM_ID, METRO_ROOM_ID)
	_transit = null
	_transit_art = null
	_transit_cutout = null
	_transit_backstop = null
	var environment: Environment = $Lighting/WorldEnvironment.environment
	environment.ambient_light_color = Color("bac6d9")
	environment.ambient_light_energy = .175
	if spawn_content:
		var pickup := (Vector2(METRO_OFFSET) + Vector2(.92, 8.36)) * CELL_PIXELS
		_spawn_room_drop(METRO_ROOM_ID, {"type": &"weapon", "weapon_id": "basic", "ground_position": pickup})
	_metro.activate(METRO_ROOM_ID)
	authored_cutout = _metro.cutout
	level_ambience.play_fixed_level(&"0-5", [
		{"label": &"WestTunnelVent", "position": Vector3(-19.5, 2.05, .2),
			"radius": 18.0, "unit_size": 6.0, "gain_db": -3.0},
		{"label": &"PlatformTrackAir", "position": Vector3(1.8, .12, 1.75),
			"radius": 20.0, "unit_size": 6.5, "gain_db": -2.0},
		{"label": &"EastTunnelVent", "position": Vector3(19.5, 2.05, .2),
			"radius": 18.0, "unit_size": 6.0, "gain_db": -3.0},
	], METRO_OFFSET)
	_activate_prologue_barks(&"0-5")
	_record_story_checkpoint(5)


func _track_children(target: Array[Node], parent: Node, first := 0) -> void:
	for index in range(first, parent.get_child_count()):
		target.append(parent.get_child(index))


func _begin_train_preparation() -> void:
	if _prepared_train == null:
		_prepared_train = TRAIN_CHAPTER.new(self)
		_prepared_train.begin_art_preparation(bool(get_meta(&"test_train_whitebox", false)))


func begin_train_chapter(start_black := false) -> void:
	if _train_transfer or _train != null or player.dead:
		return
	_ensure_prologue_music()
	if is_instance_valid(_combat_barks):
		_combat_barks.clear_all()
	_train_transfer = true
	_begin_train_preparation()
	_finish_opening_time()
	var controls := CONTROL_LOCK.new(player)
	_train_control_lock = controls
	controls.hold()
	player.velocity = Vector2.ZERO
	_clear_room_transition_transients()
	var black := _make_train_cover()
	if start_black:
		black.color.a = 1.0
		await get_tree().process_frame
	else:
		var fade := create_tween().set_ignore_time_scale(true)
		fade.tween_property(black, "color:a", 1.0, .24)
		await fade.finished
	if not _is_train_transfer_current(controls, black):
		return
	# Hide and disable the station before constructing the new area under black.
	# The Player and its depth bridge stay in the same world throughout.
	var retiring: Array[Node] = []
	for root in [floor_root, wall_root, door_root, collision_root, ceiling_light_root,
			wake_exit_root, transition_root, transition_trigger_root]:
		if is_instance_valid(root):
			_track_children(retiring, root)
	retiring.erase(_prepared_train.art.root)
	if _prepared_train.art.player_train != null:
		retiring.erase(_prepared_train.art.player_train._solids)
	_retire_region(retiring, 0, rooms.size())
	if _metro != null:
		_metro._art.queue_free()
	_metro = null
	_garage = null
	_pending_guards.clear()
	await get_tree().process_frame
	if not _is_train_transfer_current(controls, black):
		return
	while not _prepared_train.art.preparation_complete():
		_prepared_train.art.prepare_step()
		await get_tree().process_frame
		if not _is_train_transfer_current(controls, black):
			return
	_train = _prepared_train
	_prepared_train = null
	_train.activate(bool(get_meta(&"test_train_whitebox", false)))
	var train_vents: Array[Dictionary] = []
	for index in TRAIN_CHAPTER.CONSIST.CAR_COUNT:
		var carriage := _train.art.player_train.carriage_at(TRAIN_CHAPTER.CONSIST.center(index))
		var side := -.92 if index % 2 == 0 else .92
		train_vents.append({
			"label": StringName("CarriageVent%d" % (index + 1)),
			"position": Vector3(0.0, 2.05, side), "anchor": carriage,
			"radius": 17.0, "unit_size": 6.5, "gain_db": -2.0,
		})
	level_ambience.play_level(&"0-6", train_vents)
	_record_story_checkpoint(6)
	train_chapter_started.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	if not _is_train_transfer_current(controls, black):
		return
	var reveal := create_tween().set_ignore_time_scale(true)
	reveal.tween_property(black, "color:a", 0.0, .34)
	await reveal.finished
	if not _is_train_transfer_current(controls, black):
		return
	_end_train_transfer()


func _is_train_transfer_current(controls: CONTROL_LOCK, cover: Variant) -> bool:
	if not _train_transfer or _train_control_lock != controls:
		return false
	if is_instance_valid(cover) and not cover.is_queued_for_deletion():
		return true
	_end_train_transfer()
	return false


func _end_train_transfer() -> void:
	var controls := _train_control_lock
	_train_control_lock = null
	_train_transfer = false
	if is_instance_valid(_train_cover):
		_train_cover.queue_free()
	_train_cover = null
	if controls != null:
		controls.release()


func _make_train_cover() -> ColorRect:
	_train_cover = CanvasLayer.new()
	_train_cover.name = "TrainChapterBlack"
	_train_cover.layer = 90
	add_child(_train_cover)
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_train_cover.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return black


func finish_train_chapter() -> void:
	if is_instance_valid(_train_cover):
		return
	level_ambience.play_level(&"")
	if is_instance_valid(_combat_barks):
		_combat_barks.clear_all()
	var black := _make_train_cover()
	var fade := create_tween().set_ignore_time_scale(true)
	fade.tween_property(black, "color:a", 1.0, .62)
	await fade.finished
	if not is_instance_valid(black):
		return
	if story_mode and is_instance_valid(_train_cover):
		var stamp := TIMELINE_CARD.instantiate()
		_train_cover.add_child(stamp)
		await stamp.finished
	if is_instance_valid(black):
		train_chapter_completed.emit()


func _retire_region(nodes: Array[Node], first_room: int, next_room: int) -> void:
	# This gate is one way. Retire the old area immediately from the frame and
	# physics space, then release its scene objects over several idle frames.
	for root in [enemy_root, furniture_root, world_weapon_root, pickup_root, key_root, ground_debris_root, world_effects_root]:
		for child in root.get_children():
			# Preserve the dormant garage guards during the first transfer.
			# The storage roster is spawned after the garage is retired.
			if child != dash_aim_presentation and (next_room != GARAGE_ROOM_ID
				or int(child.get_meta(&"dream_room_id", -1)) != GARAGE_ROOM_ID):
				nodes.append(child)
	var retiring: Dictionary = {}
	for node in nodes:
		if not is_instance_valid(node):
			continue
		retiring[node.get_instance_id()] = true
		if node is Node3D or node is CanvasItem:
			node.hide()
		node.process_mode = Node.PROCESS_MODE_DISABLED
		_unload_queue.append(weakref(node))
	nodes.clear()
	for bridge in actor_depth_bridges_root.get_children():
		var actor: Variant = bridge.get_meta(&"source_actor") if bridge.has_meta(&"source_actor") else null
		if is_instance_valid(actor) and retiring.has(actor.get_instance_id()):
			bridge.hide()
			if bridge.has_method("set_room_presentation_active"):
				bridge.set_room_presentation_active(false)
	_clear_room_transition_transients()
	_clear_muzzle_and_burning_vfx()
	_cached_enemy_cutout_slots.clear()
	_cached_enemy_cutout_dists.clear()
	for index in OCCLUSION_CUTOUT_SLOT_COUNT:
		RenderingServer.global_shader_parameter_set(_occlusion_cutout_param_name(index), Vector4.ZERO)
	_last_cutout_slots.clear()
	pending_enemy_pickup_requests.clear()
	_settled_blood_buckets.clear()
	for room_id in range(first_room, next_room):
		for cell in rooms[room_id].shape_cells:
			floor_cells.erase(cell)
			room_cells.erase(cell)
			presentation_floor_cells.erase(cell)
			corridor_cells.erase(cell)
	employee_path_cache.clear()


func _commit_employee_weapon_drop(request: Dictionary) -> void:
	if _train != null:
		if is_instance_valid(_train.derailment) and _train.derailment.retired.has(int(request.get("room_id",-1))): return
		super._commit_employee_weapon_drop(request)
		return
	var room_id := int(request.get("room_id", -1))
	var active_region := -1
	if transit_finished:
		active_region = METRO_ROOM_ID
	elif storage_finished:
		active_region = TRANSIT_ROOM_ID
	elif garage_exit_reached:
		active_region = STORAGE_ROOM_ID
	elif garage_visible:
		active_region = GARAGE_ROOM_ID
	if active_region >= 0 and room_id != active_region:
		return
	super._commit_employee_weapon_drop(request)


func _set_garage_enemies_active(active: bool, preview_visible := false) -> void:
	var present := active or preview_visible
	for child in enemy_root.get_children():
		var enemy := child as EmployeeEnemy
		if enemy == null or int(enemy.get_meta(&"dream_room_id", -1)) != GARAGE_ROOM_ID:
			continue
		enemy.set_room_runtime_active(active)
		enemy.set_room_preview_visible(preview_visible)
		enemy.set_player_vision_visible(present)
		if active and bool(enemy.get_meta(&"garage_crash_guard", false)):
			enemy.set_physics_process(false)
		if not active and enemy.hurtbox != null:
			enemy.hurtbox.set_deferred("monitorable", false)
	for bridge in actor_depth_bridges_root.get_children():
		var actor: Variant = bridge.get_meta(&"source_actor") if bridge.has_meta(&"source_actor") else null
		if is_instance_valid(actor) and actor is EmployeeEnemy and bridge.has_method("set_room_presentation_active"):
			if int(actor.get_meta(&"dream_room_id", -1)) == GARAGE_ROOM_ID and bridge.room_presentation_active != present:
				bridge.set_room_presentation_active(present)


func can_employee_hear_gunshot_at(employee: EmployeeEnemy, sound_position: Vector2, source_room_id: int) -> bool:
	if not super.can_employee_hear_gunshot_at(employee,sound_position,source_room_id): return false
	if _train != null or source_room_id != STORAGE_ROOM_ID or int(employee.get_meta(&"dream_room_id",-1)) != STORAGE_ROOM_ID: return true
	if not sound_position.is_finite(): return false
	var origin := Vector2(STORAGE_OFFSET)
	var source_inside := STORAGE_AREA.sound_is_on_stockroom_side(sound_position/CELL_PIXELS-origin)
	var listener_inside := STORAGE_AREA.sound_is_on_stockroom_side(employee.global_position/CELL_PIXELS-origin)
	if source_inside == listener_inside: return true
	if not is_instance_valid(_storage_door): return false
	# A real open or destroyed service door connects the two sound zones. Use
	# the leaf angle, not just `locked` or `latched` (an unlocked door can be shut).
	return _storage_door.is_destroyed or _storage_door.get_open_angle() > deg_to_rad(maxf(3.0,_storage_door.latch_closed_angle_degrees))


func get_employee_navigation_target(enemy: EmployeeEnemy, destination: Vector2) -> Vector2:
	if _train != null:
		return super.get_employee_navigation_target(enemy, destination)
	var room_id := int(enemy.get_meta(&"dream_room_id", -1))
	match room_id:
		GARAGE_ROOM_ID:
			destination.x = clampf(destination.x, (GARAGE_MOUTH_X + .45) * CELL_PIXELS, (STORAGE_MOUTH_X - .45) * CELL_PIXELS)
		STORAGE_ROOM_ID:
			destination.x = clampf(destination.x, (STORAGE_MOUTH_X + .45) * CELL_PIXELS, (TRANSIT_MOUTH_X - .45) * CELL_PIXELS)
		METRO_ROOM_ID:
			var origin := Vector2(METRO_OFFSET)
			var local := METRO_AREA.enemy_waypoint(enemy.global_position / CELL_PIXELS - origin,
				destination / CELL_PIXELS - origin, bool(enemy.get_meta(&"metro_far_platform", false)))
			destination = (origin + local) * CELL_PIXELS
		_:
			if room_id < GARAGE_ROOM_ID:
				destination.x = minf(destination.x, (LINK_START_X - .30) * CELL_PIXELS)
	return super.get_employee_navigation_target(enemy, destination)


func _can_cross_floor_edge(from_cell: Vector2i, to_cell: Vector2i, ignore_boss_lock: bool = true) -> bool:
	if _train != null:
		return super._can_cross_floor_edge(from_cell, to_cell, ignore_boss_lock)
	# Keep the floor under furniture for lighting and impacts, while routing
	# the active storage enemies around the cabinet and pier footprints.
	if garage_exit_reached and _storage_blocked_cells.has(to_cell):
		return false
	if STORAGE_AREA.blocks_return_edge(from_cell - STORAGE_OFFSET, to_cell - STORAGE_OFFSET):
		return false
	return super._can_cross_floor_edge(from_cell, to_cell, ignore_boss_lock)


func get_projected_projectile_wall_layer() -> int:
	return TRAIN_CHAPTER.CONSIST.PROJECTED_BALLISTIC_WALL if _train != null else 0


func get_death_blood_floor_trace() -> Callable:
	if _tutorial_active and is_instance_valid(_tutorial_stage):
		return _tutorial_stage.facility.trace_death_blood_floor
	return Callable()


func _is_blood_ground_allowed(point: Vector2) -> bool:
	return ((_train == null or _train.supports_blood_stamp(Rect2(point, Vector2.ZERO)))
		and super._is_blood_ground_allowed(point))


func _is_blood_ground_block_allowed(bounds: Rect2) -> bool:
	return (_train == null or _train.supports_blood_stamp(bounds)) and super._is_blood_ground_block_allowed(bounds)


func _begin_blood_ground_query_batch() -> Dictionary:
	var context := super._begin_blood_ground_query_batch()
	if _train != null and not context.is_empty():
		context[&"floor_clip"] = _train.supports_blood_stamp
	return context


func _update_camera_aim_offset(ground: Vector2, delta: float) -> Vector3:
	if is_instance_valid(_garage_boss) or (is_instance_valid(_garage_exit_linger) and _garage_exit_linger.active):
		return camera_aim_offset
	if _train != null and _train.phase == TRAIN_CHAPTER.Phase.APPROACH:
		var weight := 1.0 - exp(-maxf(config.camera_aim_smoothing, .01) * delta)
		return camera_aim_offset.lerp(TRAIN_CHAPTER.TAUNT_CAMERA_OFFSET, weight)
	if _tutorial_active and is_instance_valid(_tutorial_stage):
		var guide: Node3D = _tutorial_stage.guide_camera_subject()
		if is_instance_valid(guide):
			# Keep the player and the arriving screen in the same gameplay shot.
			var station := to_local(guide.global_position)
			var offset := (Vector2(station.x, station.z) - ground / CELL_PIXELS) * .52
			offset = offset.limit_length(5.0)
			var seconds := delta / maxf(Engine.time_scale, .001)
			return camera_aim_offset.lerp(Vector3(offset.x, 0, offset.y), 1.0 - exp(-4.8 * seconds))
	var base := super._update_camera_aim_offset(ground, delta)
	if _tutorial_camera_aim_scale < 0.999:
		return base * _tutorial_camera_aim_scale
	return base


func _update_camera_and_actor_projection(delta: float = 0.0) -> void:
	var intro_ctrl: Node = _tutorial_stage.get("crt_intro") if (_tutorial_active and is_instance_valid(_tutorial_stage)) else null
	var intro_cam_override := is_instance_valid(intro_ctrl) and bool(intro_ctrl.call("is_camera_overridden"))
	if camera_3d != null and _has_default_camera_pose and transition_phase != &"CAB_RIDE":
		camera_3d.transform = _default_camera_local_transform
	if intro_cam_override:
		camera_aim_offset = Vector3.ZERO
	var original_fov := authoritative_camera_fov
	var garage_weight := 0.0
	if is_instance_valid(van_ambush):
		garage_weight = van_ambush.get_camera_weight()
	elif _garage_return_zoom >= 0.0:
		garage_weight = dialogue_camera.get_dialogue_weight()
		if dialogue_camera.state == Dream3DDialogueCamera.FocusState.INACTIVE:
			dialogue_camera.dialogue_zoom_factor = _garage_return_zoom
			_garage_return_zoom = -1.0
	var tutorial_fov_override := _tutorial_active or _tutorial_post_cut_hold or not is_equal_approx(_tutorial_camera_fov, GAMEPLAY_CAMERA_FOV)
	var base_fov := _tutorial_camera_fov if tutorial_fov_override else original_fov
	authoritative_camera_fov = lerpf(base_fov, 53.0, garage_weight)
	super._update_camera_and_actor_projection(delta)
	authoritative_camera_fov = original_fov
	if is_instance_valid(_garage_exit_linger) and _garage_exit_linger.active and _garage_exit_linger.camera_locked:
		camera_rig.position = _garage_exit_linger.camera_position
		_project_gameplay_canvas(_player_ground_anchor_position())
	if intro_cam_override and camera_3d != null:
		var target_room1_xform := camera_3d.global_transform
		var target_room1_fov := camera_3d.fov
		if bool(intro_ctrl.call("apply_camera_override", camera_3d, target_room1_xform, target_room1_fov)):
			var gameplay_position := _player_ground_anchor_position()
			var ground_position := Vector3(gameplay_position.x / CELL_PIXELS, 0.0, gameplay_position.y / CELL_PIXELS)
			var screen_position := camera_3d.unproject_position(to_global(ground_position))
			gameplay_canvas.transform = Transform2D(Vector2.RIGHT, Vector2.DOWN, screen_position - gameplay_position)
	elif camera_3d != null and _has_default_camera_pose and not is_equal_approx(camera_3d.near, _default_camera_near):
		camera_3d.near = _default_camera_near
	if _entry_orders != null:
		_entry_orders.update_bubble()
	if is_instance_valid(_garage_boss):
		_garage_boss.update_speech_anchor()
	if _train != null:
		_train.update_speech_anchor()


func _ensure_prologue_music() -> void:
	# Checkpoint 0-6 skips the garage. Normal boarding keeps the existing players.
	if _prologue_music != null or not spawn_content or bool(get_meta(&"test_train_whitebox", false)):
		return
	var settings := get_node_or_null("/root/SettingsManager")
	if settings != null and settings.is_music_suppressed():
		return
	_prologue_music = PROLOGUE_MUSIC.new()
	_prologue_music.name = "PrologueMusic"
	add_child(_prologue_music)


func _prologue_music_cue() -> PROLOGUE_MUSIC.Cue:
	if player.dead:
		return MUSIC_CUE.DEAD
	if _train_transfer:
		return MUSIC_CUE.BOARD
	if _train != null:
		match _train.phase:
			TRAIN_CHAPTER.Phase.APPROACH:
				return MUSIC_CUE.TAUNT if _train._taunt_line >= 0 else MUSIC_CUE.APPROACH
			TRAIN_CHAPTER.Phase.BOSS:
				return MUSIC_CUE.BARK if _train._combat_bark_left > 0.0 else MUSIC_CUE.FIGHT
			TRAIN_CHAPTER.Phase.COMPLETE:
				return MUSIC_CUE.END
		return MUSIC_CUE.RECOVER if boss_defeated else MUSIC_CUE.ROUTE
	if is_instance_valid(_garage_boss):
		return MUSIC_CUE.WAIT
	if is_instance_valid(_garage_exit_linger):
		var t := _garage_exit_linger.elapsed
		if t >= GARAGE_EXIT_LINGER.BUZZ2_END:
			return MUSIC_CUE.ROUTE
		return MUSIC_CUE.BUZZ if t >= GARAGE_EXIT_LINGER.BUZZ1_START - .35 else MUSIC_CUE.PHONE
	if not garage_exit_reached and is_instance_valid(van_ambush):
		match van_ambush.stage:
			VAN_AMBUSH.Stage.DRIVING:
				return MUSIC_CUE.DRIVE
			VAN_AMBUSH.Stage.CRASHED:
				return MUSIC_CUE.CRASH
	if garage_visible:
		# Other input holds can outlast the camera's return to Rei.
		if not player.movement_enabled or not player.attacking_enabled or not player.dash_enabled \
				or player.scripted_locomotion_active or player.phone_input_locked or is_intro_input_locked():
			return MUSIC_CUE.WAIT
		return MUSIC_CUE.GARAGE
	if _metro != null and _metro._service == METRO_AREA.Service.NEXT_TRAIN:
		return MUSIC_CUE.PLATFORM
	return MUSIC_CUE.ROUTE


func duck_garage_bed() -> void:
	level_ambience.duck(0.65)


func _process(delta: float) -> void:
	if _train != null:
		_train.present()
	elif not _train_transfer and not player.dead and transit_finished and _metro != null and _metro._service == METRO_AREA.Service.NEXT_TRAIN:
		_begin_train_preparation()
		_prepared_train.art.prepare_step()
	# One actor capture setup per frame while the old region is being retired.
	if not _pending_guards.is_empty() and not player.dead:
		var slot: Dictionary = _pending_guards.pop_front()
		if storage_finished:
			STORAGE_AREA.spawn_guard(self, TRANSIT_OFFSET, TRANSIT_ROOM_ID, slot)
		else:
			STORAGE_AREA.spawn_guard(self, STORAGE_OFFSET, STORAGE_ROOM_ID, slot)
	super._process(delta)
	for index in mini(_unload_queue.size(), UNLOAD_BATCH_SIZE):
		var reference: WeakRef = _unload_queue.pop_back()
		var retiring := reference.get_ref() as Node
		if is_instance_valid(retiring) and not retiring.is_queued_for_deletion():
			retiring.queue_free()


func are_rooms_openly_connected(a: int, b: int) -> bool:
	return _train.rooms_open(a, b) if _train != null else super.are_rooms_openly_connected(a, b)
