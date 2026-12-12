extends RefCounted
## 0-6 progression. The linked world keeps the same player, weapons and camera.

const ART := preload("res://scripts/levels/prologue/metro/train_chapter_art.gd")
const CONTROL_LOCK := preload("res://scripts/story/story_player_control_lock.gd")
const BOSS_ART := preload("res://scripts/levels/prologue/metro/metro_boss_art.gd")
const BOSS_ARMAMENT := preload("res://scripts/levels/prologue/metro/train_boss_armament.gd")
const BOSS_ROCKET := preload("res://scripts/levels/prologue/metro/train_boss_rocket.gd")
const BOSS_HEALTH_UI := preload("res://scripts/levels/prologue/metro/metro_boss_health.gd")
const SPEECH := preload("res://scripts/ui/dialogue/speech_bubble_host.gd")
const ADAPTER := preload("res://scripts/dream/office_skeleton_layout_adapter.gd")
const METRO_AUDIO := preload("res://scripts/levels/prologue/metro/metro_train_audio.gd")
const CONSIST := ART.CONSIST
const DERAILMENT := preload("res://scripts/levels/prologue/metro/train_derailment.gd")
const DEBRIS := preload("res://scripts/dream/destruction_floor_debris.gd")
const PERF := preload("res://scripts/app/performance_markers.gd")
const PREPARATION_USEC := 2400
const FRONT := CONSIST.CAR_COUNT - 1
const BOSS_TRIGGER_CAR := CONSIST.CAR_COUNT - 3
const RIVAL_OVERTAKE_SPEED := 2.1
const BOSS_WINDOW_Z := CONSIST.TRACK_GAP-.30
const BOSS_TRIGGER_CENTER := CONSIST.FIRST_CENTER+BOSS_TRIGGER_CAR*CONSIST.D.CAR_SPACING
const BOSS_TRIGGER_X := BOSS_TRIGGER_CENTER+4.25
const BOSS_TRIGGER_AREA := Rect2(BOSS_TRIGGER_CENTER-5.0,.58,10.0,.72)
const BOSS_TRIGGER_PANES: Array[Vector2] = [
	CONSIST.WINDOW_SPANS[1],
	Vector2(-CONSIST.MIDDLE_WINDOW_HALF + CONSIST.WINDOW_FRAME_HALF, -CONSIST.WINDOW_FRAME_HALF),
	Vector2(CONSIST.WINDOW_FRAME_HALF, CONSIST.MIDDLE_WINDOW_HALF - CONSIST.WINDOW_FRAME_HALF),
	CONSIST.WINDOW_SPANS[4],
]
const BOSS_DEFEAT_DELAY := 2.0
const BLOOD_DECK_INSET := .08
const BLOOD_STAMP_MARGIN := 4.0
const GANGWAY_INNER_HALF := .54
const PLATFORM_ROOM := CONSIST.CAR_COUNT
const RIVAL_ROOM := PLATFORM_ROOM + 1
const ENTRY := Vector2(3.60, 0.0)
const ROLL_SPEED := 18.0
const RIDE_CAMERA_YAW := -PI * .75
const ARRIVAL_CAMERA_YAW := -PI * .5
const COAST_SECONDS := 2.0
const DOCK_SECONDS := 3.2
const DOCK_RUN := ROLL_SPEED * DOCK_SECONDS * .5
const APPROACH_SECONDS := 3.4
const APPROACH_RUN := 22.0
const TAUNTS := [
	"我以为你已经被[color=#ff6464]处理[/color]了。",
	"连这批药都能扛过去[pause=0.4/]……真是麻烦的[b]次品[/b]。",
]
const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
const RICH_MARKUP := preload("res://scripts/ui/dialogue/dialogue_rich_markup.gd")
const TAUNT_IDS := [&"train_boss_1", &"train_boss_1b"]
const TAUNT_SECONDS := [1.9, 2.3]
const COMBAT_TAUNT_IDS := [&"train_boss_1c", &"train_boss_2"]
const COMBAT_TAUNT_FALLBACKS := [
	"上面已经有人替你[color=#8ed0b1]打卡[/color]了，你拼命往回跑干嘛？",
	"真是没用。",
]
const TAUNT_CAMERA_OFFSET := Vector3(0.0, 0.0, 1.05)
const TAUNT_ZOOM := .74
const TAUNT_ENTER_SECONDS := .38
const TAUNT_EXIT_SECONDS := .28
const DODGE_CUE := "快躲开"
const BOSS_WEAPON := "mp5"
const LAUNCHER_DRAW_SECONDS := .16
const LAUNCHER_RECOVER_SECONDS := .23
const SPLIT_SECONDS := 2.85
const SWITCH_SCROLL_SPEED := 12.6
const RIVAL_PULL_AHEAD_SPEED := 5.4
const BOSS_HEALTH := 72.0
const BOSS_START_X := CONSIST.FIRST_CENTER + FRONT * CONSIST.D.CAR_SPACING + 4.25
const CREWS := [
	[],
	[["lucille", Vector2(-4.3, .24)], ["basic", Vector2(1.62, -.26)]],
	[["lucille", Vector2(-3.5, -.24)], ["basic", Vector2(3.12, .26)]],
	[], # The window encounter takes place in this car.
	[["lucille", Vector2(-2.6, -.25)], ["basic", Vector2(5.80, .30)]],
	[["lucille", Vector2(-3.5, .24)], ["shotgun", Vector2(4.30, -.26)]],
]

enum Phase { RIDE, APPROACH, BOSS, FALL, SPLIT, CLEAR_CARS, COAST, DOCK, OPEN_DOOR, PLATFORM, CLIMB, COMPLETE }

var world: Node3D
var art: ART
var phase := Phase.RIDE
var active_car := 0
var _ride_contact := ENTRY
var derailment: DERAILMENT
var _boss_defeated_pending := false
var _boss_defeated_usec := 0
var _intro_frozen: Array[Dictionary] = []
var crews: Array[Array] = []
var boss: EmployeeEnemy
var travel := 0.0
var _yaw := 0.0
var _phase_elapsed := 0.0
var _rival_intro_offset := 0.0
var _wheel_sounds: Array[AudioStreamPlayer3D] = []
var _boss_bar: BOSS_HEALTH_UI
var _boss_speech: SPEECH
var _combat_bark_speech: SPEECH
var _combat_bark_stage := 0
var _combat_bark_left := 0.0
var _boss_fight_elapsed := 0.0
var _taunt_line := -1
var _taunt_left := 0.0
var _taunt_camera_started := false
var _saved_taunt_zoom := 1.0
var _saved_taunt_enter := 0.0
var _slow_owner: Node
var _intro_roll := false
var _boss_carriage: Node3D
var _boss_seat := Vector3.ZERO
var _boss_armament: BOSS_ARMAMENT
var _boss_rocket: BOSS_ROCKET
var _launcher_target_car := -1
var _launcher_fired := false
var _launcher_pose_left := 0.0
var _turn_x := 0.0
var _split_reference := 0.0
var _exit_car := FRONT
var _exit_x := BOSS_START_X
var _platform_gate: Dictionary
var _dock_shift := 0.0
var _dock_layout: Dictionary = {}
var _walk_shape_offset := Vector2.ZERO
var _saved_aim: Variant
var _control_lock: CONTROL_LOCK
var _glass_worker: DEBRIS
var _glass_sources: Array[MeshInstance3D] = []
var _glass_cells: Array[Dictionary] = []
var _queued_glass: Dictionary[Mesh, bool] = {}
var _rival_glass_queued := false


func _init(owner: Node3D) -> void:
	world = owner


func begin_art_preparation(whitebox: bool) -> void:
	art = ART.new(world, whitebox)
	art.begin_preparation()


func activate(whitebox: bool) -> void:
	var started := PERF.begin(world)
	_yaw = world.camera_rig.rotation.y
	_install_layout(true)
	ART.M.configure_environment(world)
	var environment: Environment = world.get_node(^"Lighting/WorldEnvironment").environment
	environment.background_color = Color.BLACK
	environment.ambient_light_color = Color("93bbb4")
	environment.ambient_light_energy = .19 if not whitebox else .52
	art.activate()
	_queue_glass(art.player_train.firing_panes, BOSS_TRIGGER_X)
	if art.root.get_meta(&"train_reference_art_enabled"):
		world.level_msaa_3d = Viewport.MSAA_2X
	derailment = DERAILMENT.new()
	art.root.add_child(derailment)
	derailment.configure(world,art.player_train)
	world.authored_cutout = art.cutout
	world.camera_rig.rotation.y = _yaw + RIDE_CAMERA_YAW
	world.player.collision_mask |= ART.ACTOR_EDGE
	# Align the walk circle with the rendered feet in the original narrow gangways.
	_walk_shape_offset = world.player.body_collision.position
	world.player.body_collision.position = Vector2.ZERO
	world.player.global_position = _pixels(ENTRY)
	world.player.velocity = Vector2.ZERO
	world.camera_aim_offset = Vector3.ZERO
	world.camera_impulse_offset = Vector3.ZERO
	world._clear_camera_shake()
	world.set_current_room_id(0)
	world._update_camera_and_actor_projection(0.0)
	_prepare_crews()
	if world.spawn_content:
		_weapon_pickup(0, "basic", Vector2(4.38, -.28))
	_start_wheel_sounds()
	PERF.end(world, "train_entry_activate", started)


func reset() -> void:
	_stop_wheel_sounds()
	world.level_msaa_3d = Viewport.MSAA_DISABLED
	_clear_boss_attacks()
	_finish_dodge_intro()
	_clear_taunt_presentation()
	_release_controls()
	if is_instance_valid(derailment): derailment.queue_free()
	world.camera_rig.rotation.y = _yaw
	if is_instance_valid(world.player):
		world.player.body_collision.position = _walk_shape_offset
		world.player.clear_scripted_locomotion()
		if phase == Phase.CLIMB:
			_restore_stair_aim()
		if is_instance_valid(world.player_depth_bridge):
			world.player_depth_bridge.ground_surface_height = 0.0


func advance(delta: float) -> void:
	if world.player.dead:
		var real_delta := delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
		derailment.advance_wrecks_after_death(real_delta)
		_clear_boss_attacks()
		_finish_dodge_intro()
		_clear_taunt_presentation()
		_stop_wheel_sounds()
		return
	_phase_elapsed += delta
	var local := _local(world.player.global_position)
	if phase in [Phase.RIDE,Phase.BOSS,Phase.CLEAR_CARS]:
		derailment.update_clock(true)
		if world.player.dead: return
	else: derailment.update_clock(false)
	match phase:
		Phase.RIDE:
			travel += ROLL_SPEED * delta
			_advance_cars(local, delta)
			if _at_boss_glass():
				_start_approach()
		Phase.APPROACH:
			_advance_approach(delta)
		Phase.BOSS:
			travel += ROLL_SPEED * delta
			_advance_cars(local,delta)
			_advance_boss(delta)
		Phase.FALL:
			travel += ROLL_SPEED * delta
			_sync_boss_carriage()
			_advance_boss_rocket(delta)
			if world.player.dead: return
			boss.death_ground_velocity = Vector2.ZERO
			boss.death_presentation_left = maxf(boss.death_presentation_left,2.0)
			if _phase_elapsed >= BOSS_DEFEAT_DELAY and Time.get_ticks_usec()-_boss_defeated_usec >= int(BOSS_DEFEAT_DELAY*1000000.0):
				_start_split()
		Phase.SPLIT:
			_advance_split()
		Phase.CLEAR_CARS:
			travel += ROLL_SPEED * delta
			_advance_cars(local,delta)
			if _ready_for_station(local):
				_begin_coast()
		Phase.COAST:
			_scroll_past_turnout(ROLL_SPEED * delta)
			# Rejoin the original arrival shot during the existing pre-braking wait.
			var turn := smoothstep(0.0, COAST_SECONDS, _phase_elapsed)
			world.camera_rig.rotation.y = _yaw + lerpf(RIDE_CAMERA_YAW, ARRIVAL_CAMERA_YAW, turn)
			if _phase_elapsed >= COAST_SECONDS:
				_start_docking()
		Phase.DOCK:
			var t := minf(_phase_elapsed / DOCK_SECONDS, 1.0)
			var ease := smoothstep(0.0, 1.0, t)
			world.camera_rig.rotation.y = _yaw + ARRIVAL_CAMERA_YAW * (1.0 - ease)
			var station_x := _dock_shift + DOCK_RUN * (1.0 - t) * (1.0 - t)
			_scroll_past_turnout(art.station.position.x - station_x)
			art.station.position.x = station_x
			if _phase_elapsed >= DOCK_SECONDS:
				art.set_travel(travel, false, false)
				phase = Phase.OPEN_DOOR
				_gate_sound(_platform_gate, METRO_AUDIO.DOOR_OPEN, -9.0)
		Phase.OPEN_DOOR:
			if CONSIST.open_gate(_platform_gate, delta):
				phase = Phase.PLATFORM
				_restore_intro_combat()
				_release_controls()
		Phase.PLATFORM:
			if absf(local.x - (_dock_shift + ART.STAIR_X)) < 1.02 and local.y <= ART.STAIR_BASE + .47:
				_begin_stairs()
		Phase.CLIMB:
			_advance_stairs(local, delta)


func present() -> void:
	_prepare_encounter()
	derailment.set_travel(travel)
	if phase <= Phase.DOCK:
		art.set_travel(travel, phase < Phase.DOCK or _phase_elapsed < DOCK_SECONDS, phase == Phase.RIDE)
	var scenery_speed := ROLL_SPEED
	if world.player.dead or phase > Phase.DOCK:
		scenery_speed = 0.0
	elif phase == Phase.SPLIT:
		scenery_speed = SWITCH_SCROLL_SPEED
	elif phase == Phase.DOCK:
		scenery_speed *= 1.0 - clampf(_phase_elapsed / DOCK_SECONDS, 0.0, 1.0)
	art.set_exterior_speed(scenery_speed)
	if phase == Phase.BOSS and is_instance_valid(_boss_bar) and is_instance_valid(boss):
		_boss_bar.set_health_ratio(boss.current_health / boss.maximum_health)


func _prepare_encounter() -> void:
	var deadline := Time.get_ticks_usec() + PREPARATION_USEC
	if phase == Phase.COAST and _dock_layout.is_empty():
		if not art.prepare_station_step():
			_dock_layout = _plan_layout()
		return
	if phase == Phase.APPROACH and not _rival_glass_queued and is_instance_valid(boss):
		var started := PERF.begin(world)
		var advanced := art.rival_train.prepare_collision_step()
		PERF.end(world, "train_rival_collision_prep", started)
		if advanced:
			return
		_rival_glass_queued = true
		_queue_glass(art.rival_train.firing_panes, BOSS_START_X)
	while not _glass_sources.is_empty() and Time.get_ticks_usec() < deadline:
		var source: MeshInstance3D = _glass_sources.front()
		if not is_instance_valid(source) or source.is_queued_for_deletion():
			_glass_sources.pop_front()
			_glass_cells.clear()
			continue
		if _glass_worker == null:
			_glass_worker = DEBRIS.new()
			art.root.add_child(_glass_worker)
			_glass_worker.set_process(false)
		if _glass_cells.is_empty():
			_glass_cells = DEBRIS.fragment_cells(source.mesh.get_aabb(), true)
		_glass_worker.prefill_fragment(source, _glass_cells.pop_front(), true)
		if _glass_cells.is_empty():
			_glass_sources.pop_front()
	if _glass_sources.is_empty() and is_instance_valid(_glass_worker):
		_glass_worker.queue_free()
		_glass_worker = null


func _queue_glass(windows: Array[BreakableGlassWindow3D], preferred_x: float) -> void:
	var panes := windows.duplicate()
	panes.sort_custom(func(a: BreakableGlassWindow3D, b: BreakableGlassWindow3D) -> bool:
		return absf(float(a.edge_data.x) - preferred_x) < absf(float(b.edge_data.x) - preferred_x))
	for window: BreakableGlassWindow3D in panes:
		var source := window.glass_pane
		if not is_instance_valid(source) or _queued_glass.has(source.mesh):
			continue
		_queued_glass[source.mesh] = true
		_glass_sources.append(source)


func update_speech_anchor() -> void:
	if phase == Phase.APPROACH and is_instance_valid(_boss_speech) and is_instance_valid(boss):
		_boss_speech.follow(world.camera_3d, _speech_world_anchor())
	if phase == Phase.BOSS and _combat_bark_left > 0.0 and is_instance_valid(_combat_bark_speech) and is_instance_valid(boss) and not boss.dead:
		_combat_bark_speech.follow(world.camera_3d, _speech_world_anchor())


func _speech_world_anchor() -> Vector3:
	return world.get_gameplay_world_position(boss.global_position, 1.04)


func _advance_cars(local: Vector2, delta: float) -> void:
	for enemy in crews[active_car]:
		if is_instance_valid(enemy) and not enemy.dead:
			return
	# The next car must stay closed until the window encounter starts.
	if active_car == FRONT or (active_car == BOSS_TRIGGER_CAR and phase == Phase.RIDE):
		return
	var gate := art.player_train.car_gates[active_car]
	if gate.fraction <= 0.0 and local.x < CONSIST.joint(active_car) - 1.65:
		return
	if gate.fraction <= 0.0:
		_gate_sound(gate, METRO_AUDIO.DOOR_OPEN, -15.0)
	if CONSIST.open_gate(gate, delta):
		active_car += 1
		world.room_states[active_car] = &"ACTIVE"
		for enemy in crews[active_car]:
			if is_instance_valid(enemy) and not enemy.dead:
				_activate_crew(enemy, active_car)


func _prepare_crews() -> void:
	for index in CREWS.size():
		var crew: Array[EmployeeEnemy] = []
		crews.append(crew)
		if not world.spawn_content:
			continue
		for entry: Array in CREWS[index]:
			var mark: Vector2 = entry[1] + Vector2(CONSIST.center(index), 0.0)
			var enemy: EmployeeEnemy = world._spawn_regular_employee(index, _pixels(mark), &"employee", false, entry[0])
			if enemy == null:
				continue
			enemy.name = "TrainCar%dGuard%d" % [index + 1, crew.size() + 1]
			enemy.set_room_runtime_active(false)
			enemy.set_room_preview_visible(true)
			enemy._apply_live_facing(Vector2.LEFT)
			crew.append(enemy)
	world.room_states[0] = &"ACTIVE"
	if world.spawn_content:
		_weapon_pickup(FRONT, "assault_rifle", Vector2(CONSIST.center(FRONT) + 5.8, -.38))


func _activate_crew(enemy: EmployeeEnemy, index: int) -> void:
	enemy.set_room_runtime_active(true)
	enemy.collision_mask |= CONSIST.ACTOR_EDGE
	enemy.hostile = true
	enemy._remember_target_position(world.player.global_position, index)
	enemy.state = EmployeeEnemy.State.ATTACK_PLAYER


func _weapon_pickup(room: int, weapon: String, at: Vector2) -> void:
	world._spawn_room_drop(room, {"type":&"weapon", "weapon_id":weapon, "ground_position":_pixels(at)})


func _at_boss_glass() -> bool:
	var contact := _local(world.player.body_collision.global_position)
	var previous := _ride_contact
	_ride_contact = contact
	if active_car < BOSS_TRIGGER_CAR:
		return false
	# The forward glass also gates the entire aisle. Any landing beyond it
	# starts the encounter, even after a fast roll through the middle.
	if contact.x >= BOSS_TRIGGER_X and absf(contact.y) <= CONSIST.CABIN_EDGE:
		return true
	if not BOSS_TRIGGER_AREA.intersects(Rect2(previous, Vector2.ZERO).expand(contact), true):
		return false
	# Check the movement across this tick, including when a roll crosses an
	# entire pane. Only the glass facing the rival train counts.
	var from := Vector3(previous.x - BOSS_TRIGGER_CENTER, 0.0, previous.y)
	var to := Vector3(contact.x - BOSS_TRIGGER_CENTER, 0.0, contact.y)
	for span: Vector2 in BOSS_TRIGGER_PANES:
		var approach := AABB(Vector3(span.x, -.5, BOSS_TRIGGER_AREA.position.y),
			Vector3(span.y - span.x, 1.0, BOSS_TRIGGER_AREA.size.y))
		if approach.has_point(to) or approach.intersects_segment(from, to) != null:
			return true
	return false


func _start_approach() -> void:
	if phase != Phase.RIDE: return
	phase = Phase.APPROACH
	_phase_elapsed = 0.0
	if world.spawn_content:
		_hold_controls(true)
	# Align the speaker's window with the player's actual trigger position,
	# rather than aligning carriage centers and leaving the speaker ahead.
	_rival_intro_offset = minf(0.0,_local(world.player.body_collision.global_position).x-BOSS_START_X)
	art.rival_train.set_relative_x(_rival_intro_offset-APPROACH_RUN)
	art.rival_train.set_cutaway(true)
	art.rival_train.root.show()
	_freeze_intro_combat()
	if not world.spawn_content:
		return
	boss = world._spawn_regular_employee(RIVAL_ROOM, _pixels(Vector2(BOSS_START_X + art.rival_train.root.position.x,BOSS_WINDOW_Z)),
		&"boss", false, BOSS_WEAPON)
	if boss == null:
		push_error("The rival train Boss could not spawn")
		return
	boss.name = "MetroBoss"
	boss.set_meta(&"content_kind", &"boss")
	var config: DemoConfig = world.config
	boss.configure(world.player, BOSS_HEALTH, 0.0, world._room_bounds_pixels(RIVAL_ROOM, 2.0),
		config.enemy_separation_strength, config.enemy_separation_radius, config)
	boss.configure_boss(true)
	boss.set_room_runtime_active(false)
	boss.set_room_preview_visible(true)
	boss.hurtbox_collision.set_deferred("disabled", true)
	boss._apply_live_facing(Vector2.UP)
	BOSS_ART.apply(boss)
	_boss_carriage = art.rival_train._car(FRONT)
	# The source floor is at +.12 in the carriage, cancelling DECK_OFFSET.
	# Anchor the walking/visual contact inside the aisle, clear of the seat
	# and window wall; the actor's sprite origin has a different local offset.
	_boss_seat = Vector3(BOSS_START_X-CONSIST.center(FRONT),-CONSIST.DECK_OFFSET,BOSS_WINDOW_Z-CONSIST.TRACK_GAP)
	_sync_boss_carriage()
	_boss_armament = BOSS_ARMAMENT.new(world, boss)
	_boss_rocket = BOSS_ROCKET.new()
	_boss_rocket.name = "TrainBossRocket"
	art.root.add_child(_boss_rocket)
	boss.defeated.connect(_on_boss_defeated, CONNECT_ONE_SHOT)
	world.boss_enemy = boss
	world.boss_room_id = RIVAL_ROOM
	world.boss_defeated = false
	art.rival_train.begin_collision_preparation(world.collision_root, _pixels(Vector2.ZERO), world.CELL_PIXELS, true, true)


func _advance_approach(delta: float) -> void:
	travel += ROLL_SPEED * delta
	var ease := smoothstep(0.0, APPROACH_SECONDS, _phase_elapsed)
	art.rival_train.set_relative_x(lerpf(_rival_intro_offset-APPROACH_RUN,_rival_intro_offset,ease))
	var aligned := _phase_elapsed >= APPROACH_SECONDS
	if not is_instance_valid(boss):
		if aligned:
			_begin_boss()
		return
	_sync_boss_carriage()
	var dialogue_camera: Dream3DDialogueCamera = world.dialogue_camera
	if _taunt_line < 0:
		if not _taunt_camera_started:
			if aligned:
				_focus_taunt_camera(dialogue_camera)
			return
		if dialogue_camera.state == Dream3DDialogueCamera.FocusState.ACTIVE:
			_show_taunt_bubble()
		return
	_taunt_left -= delta
	if _taunt_left > 0.0:
		return
	if _taunt_line < TAUNTS.size():
		_next_taunt()
	elif aligned and dialogue_camera.state == Dream3DDialogueCamera.FocusState.INACTIVE:
		_begin_boss()


func _focus_taunt_camera(camera: Dream3DDialogueCamera) -> void:
	_taunt_camera_started = true
	_saved_taunt_zoom = camera.dialogue_zoom_factor
	_saved_taunt_enter = camera.dialogue_enter_duration
	camera.dialogue_zoom_factor = TAUNT_ZOOM
	camera.dialogue_enter_duration = TAUNT_ENTER_SECONDS
	world.begin_dialogue_focus(boss, Dream3DDialogueCamera.FocusMode.SPEAKER_FOCUS)


func _show_taunt_bubble() -> void:
	_show_boss_bar()
	_boss_speech = SPEECH.new()
	_boss_speech.name = "BossSpeech"
	_boss_bar.get_parent().add_child(_boss_speech)
	_next_taunt()


func _clear_taunt_presentation() -> void:
	_restore_intro_combat()
	if is_instance_valid(_boss_speech):
		_boss_speech.queue_free()
		_boss_speech = null
	if _taunt_camera_started:
		var camera: Dream3DDialogueCamera = world.dialogue_camera
		if is_instance_valid(camera):
			camera.clear_dialogue_focus()
			camera.dialogue_zoom_factor = _saved_taunt_zoom
			camera.dialogue_enter_duration = _saved_taunt_enter
		_taunt_camera_started = false


func _freeze_intro_combat(freeze_projectiles := true) -> void:
	var actors: Array[Node] = []
	actors.assign(world.enemy_root.get_children())
	if freeze_projectiles:
		actors.append_array(world.get_tree().get_nodes_in_group(&"dream_projectiles"))
	for actor: Node in actors:
		if actor == boss: continue
		_intro_frozen.append({"node":weakref(actor),"process":actor.is_processing(),"physics":actor.is_physics_processing()})
		actor.set_process(false)
		actor.set_physics_process(false)


func _restore_intro_combat() -> void:
	for entry: Dictionary in _intro_frozen:
		var actor: Node = entry.node.get_ref()
		if not is_instance_valid(actor) or actor.is_queued_for_deletion(): continue
		actor.set_process(entry.process)
		actor.set_physics_process(entry.physics)
	_intro_frozen.clear()


func _next_taunt() -> void:
	_taunt_line += 1
	if _taunt_line == TAUNTS.size():
		world.dialogue_camera.end_dialogue_focus(TAUNT_EXIT_SECONDS)
		_boss_speech.bubble.dismiss(TAUNT_EXIT_SECONDS)
		_taunt_left = TAUNT_EXIT_SECONDS
		return
	var taunt_text := YARN.get_line_text(YARN.REI_PROLOGUE, &"Prologue_06_Train", TAUNT_IDS[_taunt_line], TAUNTS[_taunt_line])
	_boss_speech.present_employee_line(world.camera_3d, _speech_world_anchor(), taunt_text, 1.22)
	_taunt_left = TAUNT_SECONDS[_taunt_line]


func _begin_boss() -> void:
	var started := PERF.begin(world)
	_clear_taunt_presentation()
	if not is_instance_valid(boss):
		art.rival_train.root.hide()
		_start_docking()
		return
	phase = Phase.BOSS
	_phase_elapsed = 0.0
	_combat_bark_stage = 0
	_combat_bark_left = 0.0
	_boss_fight_elapsed = 0.0
	world._update_camera_and_actor_projection(0.0)
	var collision_started := PERF.begin(world)
	art.rival_train.activate_collision()
	PERF.end(world, "train_rival_collision_activate", collision_started)
	boss.set_room_runtime_active(true)
	boss.collision_mask |= CONSIST.ACTOR_EDGE
	boss.set_physics_process(false)
	_release_controls()
	_show_boss_bar()
	_start_dodge_intro()
	_boss_armament.advance(0.0, world.player.body_collision.global_position)
	PERF.end(world, "train_boss_start", started)


func _show_boss_bar() -> void:
	if is_instance_valid(_boss_bar):
		return
	var layer := CanvasLayer.new()
	layer.name = "MetroBossHealth"
	layer.layer = 25
	layer.set_meta(&"world_post_effect", true)
	art.root.add_child(layer)
	_boss_bar = BOSS_HEALTH_UI.new()
	_boss_bar.hud_player = world.player
	_boss_bar.vertical_anchor = 0.10
	layer.add_child(_boss_bar)


func _advance_boss(delta: float) -> void:
	art.rival_train.set_relative_x(minf(0.0,art.rival_train.root.position.x+RIVAL_OVERTAKE_SPEED*delta))
	if not is_instance_valid(boss): return
	# The actor stays at one window in its own carriage; only the train advances.
	_sync_boss_carriage()
	boss.velocity = Vector2.ZERO
	if boss.dead:
		_clear_combat_bark()
		return
	var unscaled_dt := delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
	_boss_fight_elapsed += unscaled_dt
	_advance_boss_combat_barks(unscaled_dt)
	if _boss_armament == null or not is_instance_valid(_boss_rocket):
		return
	var target: Vector2 = world.player.body_collision.global_position
	var player_car: int = world._room_id_at_position(target)
	_advance_boss_rocket(delta)
	if world.player.dead:
		return
	_advance_boss_weapons(delta, target, player_car)


func _advance_boss_rocket(delta: float) -> void:
	if is_instance_valid(_boss_rocket) and _boss_rocket.advance(delta):
		derailment.derail_through(_launcher_target_car)


func _advance_boss_weapons(delta: float, player_target: Vector2, player_car: int) -> void:
	var ready := boss.state not in [EmployeeEnemy.State.KNOCKED_DOWN, EmployeeEnemy.State.GETTING_UP] \
		and not boss.sky_drop_active and not boss.burning_panic and not boss.is_bleeding_out()
	if not _launcher_fired and _launcher_target_car >= 0 and _launcher_target_car < derailment.next_car:
		_launcher_target_car = -1
		_launcher_pose_left = 0.0
	if _launcher_pose_left <= 0.0 and not _boss_rocket.active:
		var candidate := _find_launcher_target(player_car)
		if candidate >= 0:
			_launcher_target_car = candidate
			_launcher_fired = false
			_launcher_pose_left = LAUNCHER_DRAW_SECONDS

	var using_launcher := ready and _launcher_pose_left > 0.0
	_boss_armament.set_launcher_active(using_launcher)
	var aim := player_target
	if using_launcher:
		var joint := world.to_local(derailment.coupling_position(_launcher_target_car))
		aim = Vector2(joint.x, joint.z) * world.CELL_PIXELS
	_boss_armament.advance(delta, aim, ready and not using_launcher)
	if not using_launcher:
		return
	_launcher_pose_left = maxf(0.0, _launcher_pose_left - delta)
	if not _launcher_fired and _launcher_pose_left <= 0.0:
		_boss_rocket.launch(_boss_armament.launcher_muzzle_world(),
				derailment.coupling_position(_launcher_target_car), derailment.effects)
		_launcher_fired = true
		_launcher_pose_left = LAUNCHER_RECOVER_SECONDS


func _find_launcher_target(player_car: int) -> int:
	if player_car < derailment.next_car or player_car > FRONT:
		return -1
	var boss_contact: Vector3 = world.get_gameplay_world_position(boss.body_collision.global_position, 0.0)
	var boss_x := art.player_train.root.to_local(boss_contact).x
	var car_front_x := CONSIST.center(player_car) + CONSIST.D.HALF_CAR
	return player_car if boss_x > car_front_x else -1


func _clear_boss_attacks(keep_launched_rocket := false) -> void:
	if _boss_armament != null:
		_boss_armament.clear()
		_boss_armament = null
	if is_instance_valid(_boss_rocket):
		if keep_launched_rocket and _boss_rocket.active:
			return
		_boss_rocket.cancel()
		_boss_rocket.queue_free()
	_boss_rocket = null


func _advance_boss_combat_barks(unscaled_dt: float) -> void:
	if _combat_bark_left > 0.0:
		_combat_bark_left -= unscaled_dt
		if _combat_bark_left <= 0.0 and is_instance_valid(_combat_bark_speech):
			_combat_bark_speech.bubble.dismiss(0.18)
	var hp_ratio := boss.current_health / maxf(boss.maximum_health, 1.0)
	if _combat_bark_stage == 0 and (hp_ratio <= 0.68 or _boss_fight_elapsed >= 4.8):
		_combat_bark_stage = 1
		_show_combat_bark(0, 2.7)
	elif _combat_bark_stage == 1 and _combat_bark_left <= 0.0 and (hp_ratio <= 0.34 or _boss_fight_elapsed >= 9.6):
		_combat_bark_stage = 2
		_show_combat_bark(1, 2.2)


func _show_combat_bark(idx: int, duration: float) -> void:
	if not is_instance_valid(_boss_bar):
		return
	if not is_instance_valid(_combat_bark_speech):
		_combat_bark_speech = SPEECH.new()
		_combat_bark_speech.name = "BossCombatBark"
		_boss_bar.get_parent().add_child(_combat_bark_speech)
	var line := YARN.get_line_text(YARN.REI_PROLOGUE, &"Prologue_06_Train", COMBAT_TAUNT_IDS[idx], COMBAT_TAUNT_FALLBACKS[idx])
	_combat_bark_speech.present_employee_line(world.camera_3d, _speech_world_anchor(), line, 1.15)
	_combat_bark_left = duration


func _clear_combat_bark() -> void:
	_combat_bark_left = 0.0
	if is_instance_valid(_combat_bark_speech):
		_combat_bark_speech.queue_free()
		_combat_bark_speech = null


func _sync_boss_carriage() -> void:
	var contact := world.to_local(_boss_carriage.to_global(_boss_seat))
	var body_offset: Vector2 = boss.body_collision.global_position-boss.global_position
	boss.global_position = Vector2(contact.x,contact.z)*world.CELL_PIXELS-body_offset


func _ready_for_station(local: Vector2) -> bool:
	if local.x < CONSIST.joint(FRONT-1)+.15:
		return false
	for crew: Array in crews:
		for enemy in crew:
			if is_instance_valid(enemy) and not enemy.dead:
				return false
	return true


func _start_dodge_intro() -> void:
	var clock: Node = world._get_dream_time_controller()
	if clock == null:
		return
	_slow_owner = Node.new()
	_slow_owner.name = "MetroDodgeSlowMotion"
	art.root.add_child(_slow_owner)
	if not clock.request_fullscreen_cue_time(_slow_owner):
		_slow_owner.queue_free()
		_slow_owner = null
		return
	var raw_dodge := YARN.get_line_text(YARN.REI_PROLOGUE, &"Prologue_06_Train", &"train_warn", DODGE_CUE)
	var dodge_text := str(RICH_MARKUP.parse(raw_dodge, 14, false).get("plain", DODGE_CUE))
	world.run_interface.play_player_cue(dodge_text, .72)
	world.player.projectile_hit.connect(_finish_dodge_intro, CONNECT_DEFERRED)
	world.player.dash_state_changed.connect(_on_intro_roll_state)


func _on_intro_roll_state(_left: float, _total: float, active: bool, _charges: int, _capacity: int) -> void:
	var player: CharacterBody2D = world.player
	var roll: Node = player.phase_dash
	if not is_instance_valid(roll) or not roll.dive_roll:
		return
	if active and not _intro_roll:
		_intro_roll = true
		# The world and its bullets stay at 0.05x while the committed roll
		# completes in its usual real duration.
		player.active_dash_duration *= Engine.time_scale
		player.dash_invulnerability_left = player.active_dash_duration
	elif not active and _intro_roll and roll.landed:
		_finish_dodge_intro()


func _finish_dodge_intro() -> void:
	if not is_instance_valid(_slow_owner):
		return
	if is_instance_valid(world.run_interface):
		var cue: CanvasLayer = world.run_interface.player_cue
		var raw_dodge := YARN.get_line_text(YARN.REI_PROLOGUE, &"Prologue_06_Train", &"train_warn", DODGE_CUE)
		var dodge_text := str(RICH_MARKUP.parse(raw_dodge, 14, false).get("plain", DODGE_CUE))
		if is_instance_valid(cue) and (cue.current_message == DODGE_CUE or cue.current_message == dodge_text):
			world.run_interface.cancel_player_cue()
	var clock: Node = world._get_dream_time_controller()
	if is_instance_valid(clock):
		clock.clear_reaction_time()
		clock.release_fullscreen_cue_time(_slow_owner)
	_slow_owner.queue_free()
	_slow_owner = null
	if is_instance_valid(world.player):
		world.player.projectile_hit.disconnect(_finish_dodge_intro)
		world.player.dash_state_changed.disconnect(_on_intro_roll_state)
	if phase == Phase.FALL:
		_hold_controls()


func _on_boss_defeated(_at: Vector2, _legacy: int) -> void:
	_boss_defeated_pending = true
	_boss_defeated_usec = Time.get_ticks_usec()
	_clear_boss_attacks(true)
	_clear_combat_bark()
	_clear_combat_time()
	_finish_dodge_intro()
	if is_instance_valid(_boss_bar):
		_boss_bar.dismiss()
	boss.death_ground_velocity = Vector2.ZERO
	world.boss_defeated = true
	EmployeeEnemy.SFX.finish_combat_music()
	_begin_boss_fall()


func _begin_boss_fall() -> void:
	phase = Phase.FALL
	_phase_elapsed = 0.0
	_freeze_intro_combat(false)
	_hold_controls(true)


func _start_split() -> void:
	_clear_boss_attacks()
	phase = Phase.SPLIT
	_phase_elapsed = 0.0
	boss.set_physics_process(false)
	boss.set_process(false)
	# Put the switch at the rival's actual leading bogie, including its current
	# relative offset. Turning starts here, before the player reaches the front.
	_turn_x = CONSIST.center(FRONT)+art.rival_train.root.position.x+CONSIST.BOGIE_OFFSET
	_split_reference = 0.0
	art.build_turnout(_turn_x)
	art.rival_train.release_collision()
	for child in world.world_effects_root.get_children():
		if int(child.get_meta(&"dream_room_id", -1)) == RIVAL_ROOM:
			child.hide()
			child.queue_free()
	for child in world.world_weapon_root.get_children():
		if int(child.get_meta(&"dream_room_id", -1)) == RIVAL_ROOM:
			child.hide()
			child.queue_free()


func _advance_split() -> void:
	# The switch belongs to the track. It passes the player's train as the
	# other consist follows the same curve, beginning with its leading car.
	var reference := _phase_elapsed*SWITCH_SCROLL_SPEED
	_scroll_past_turnout(reference - _split_reference)
	art.rival_train.follow_turnout(_turn_x, reference + _phase_elapsed*RIVAL_PULL_AHEAD_SPEED, reference)
	_sync_boss_carriage()
	if _phase_elapsed >= SPLIT_SECONDS:
		art.rival_train.root.hide()
		boss.queue_free()
		boss = null
		if _ready_for_station(_local(world.player.global_position)):
			_begin_coast()
		else:
			_restore_intro_combat()
			phase = Phase.CLEAR_CARS
			_release_controls()
		_phase_elapsed = 0.0


func _scroll_past_turnout(distance: float) -> void:
	travel += distance
	_split_reference += distance
	art.scroll_turnout(_turn_x - _split_reference)


func _begin_coast() -> void:
	# All guards are down. Hold the player's input but let shots and bodies finish.
	_hold_controls(true)
	_restore_intro_combat()
	_clear_combat_time()
	derailment.cancel_warning()
	phase = Phase.COAST
	_phase_elapsed = 0.0
	_prepare_station()


func _clear_combat_time() -> void:
	var clock: Node = world._get_dream_time_controller()
	if is_instance_valid(clock):
		clock.clear_reaction_time()
		clock.reset_hit_stop()


func _prepare_station() -> void:
	var at := _local(world.player.global_position)
	_platform_gate = art.player_train.platform_doors[0]
	for gate in art.player_train.platform_doors:
		if absf(gate.at.x - at.x) < absf(_platform_gate.at.x - at.x):
			_platform_gate = gate
	_exit_x = _platform_gate.at.x
	_exit_car = _platform_gate.car
	_dock_shift = _exit_x - ART.EXIT_X
	art.begin_station_preparation(_dock_shift)


func _start_docking() -> void:
	if phase != Phase.COAST:
		_hold_controls()
		_prepare_station()
	phase = Phase.DOCK
	_phase_elapsed = 0.0
	_install_layout(false, _dock_layout)
	_dock_layout.clear()
	art.activate_station(DOCK_RUN)
	_gate_sound(_platform_gate, METRO_AUDIO.BRAKE, -12.0, -0.20)
	for wheel in _wheel_sounds:
		if is_instance_valid(wheel) and wheel.playing:
			var fade := wheel.create_tween()
			fade.tween_property(wheel, "volume_db", -62.0, DOCK_SECONDS)
			fade.tween_callback(wheel.stop)


func _hold_controls(keep_weapon_pose := false) -> void:
	var player: CharacterBody2D = world.player
	if _control_lock == null or _control_lock.actor != player:
		_release_controls()
		_control_lock = CONTROL_LOCK.new(player, CONTROL_LOCK.Mode.COMBAT_DIALOGUE)
	# Existing shots can complete their flight while controls are held.
	_control_lock.hold(keep_weapon_pose)
	player.velocity = Vector2.ZERO


func _release_controls() -> void:
	if _control_lock != null:
		_control_lock.release()
		_control_lock = null


func _begin_stairs() -> void:
	phase = Phase.CLIMB
	_hold_controls()
	_saved_aim = world.player.get_meta(&"aim_direction_override", Vector2.ZERO)
	world.player.set_meta(&"aim_direction_override", Vector2.UP)
	world.player.set_scripted_locomotion(Vector2.UP, 83.0)


func _advance_stairs(local: Vector2, delta: float) -> void:
	var foot := _local(world.player.body_collision.global_position)
	var height := ART.stair_height(foot.y)
	var bridge: Node3D = world.player_depth_bridge
	bridge.ground_surface_height = move_toward(bridge.ground_surface_height, height, delta * 2.0)
	if local.y <= ART.STAIR_TOP + .14:
		phase = Phase.COMPLETE
		world.player.clear_scripted_locomotion()
		world.player.velocity = Vector2.ZERO
		_restore_stair_aim()
		world.finish_train_chapter()
		return
	var to := Vector2(_dock_shift + ART.STAIR_X, ART.STAIR_TOP - .32) - local
	world.player.set_scripted_locomotion(to, 83.0)


func _restore_stair_aim() -> void:
	if _saved_aim == Vector2.ZERO:
		world.player.remove_meta(&"aim_direction_override")
	else:
		world.player.set_meta(&"aim_direction_override", _saved_aim)


func dash_landing_allowed(position: Vector2) -> bool:
	var cell: Vector2i = world._cell_for_gameplay_position(position)
	var room := int(world.room_cells.get(cell, -1))
	if room < 0 or room == RIVAL_ROOM or phase in [Phase.FALL, Phase.SPLIT, Phase.COAST, Phase.DOCK, Phase.CLIMB, Phase.COMPLETE]:
		return false
	if room == PLATFORM_ROOM:
		if phase != Phase.PLATFORM:
			return false
		var start := _local(world.player.global_position)
		var end := _local(position)
		if start.y >= -ART.CABIN_EDGE:
			var crossing := start.lerp(end, inverse_lerp(start.y, end.y, -ART.CABIN_EDGE))
			return absf(crossing.x - _exit_x) <= .49
		return true
	return room <= active_car


func supports_blood_stamp(bounds: Rect2) -> bool:
	# A landed point can expand and be rounded again when stains are merged.
	return blood_floor_contains(bounds.grow(BLOOD_STAMP_MARGIN))


func blood_floor_contains(bounds: Rect2) -> bool:
	var area := Rect2(_local(bounds.position), bounds.size / world.CELL_PIXELS)
	if _consist_contains_blood(area, derailment.next_car):
		return true
	if phase == Phase.BOSS or phase == Phase.FALL:
		var rival_area := area
		rival_area.position -= Vector2(art.rival_train.root.position.x, CONSIST.TRACK_GAP)
		if _consist_contains_blood(rival_area, 0):
			return true
	if phase < Phase.PLATFORM or not is_instance_valid(art.station):
		return false
	area.position.x -= art.station.position.x
	var platform := Rect2(Vector2(ART.PLATFORM.position) - Vector2.ONE * .5, Vector2(ART.PLATFORM.size))
	var stairs := Rect2(Vector2(ART.STAIRS.position) - Vector2.ONE * .5, Vector2(ART.STAIRS.size))
	var bridge := Rect2(ART.EXIT_X - CONSIST.DOOR_WIDTH * .5, -2.60, CONSIST.DOOR_WIDTH, 1.20)
	return (platform.grow(-BLOOD_DECK_INSET).encloses(area)
		or stairs.grow(-BLOOD_DECK_INSET).encloses(area)
		or bridge.grow(-BLOOD_DECK_INSET).encloses(area))


func _consist_contains_blood(area: Rect2, first_car: int) -> bool:
	var width := maxf(absf(area.position.y), absf(area.end.y))
	var half_car := CONSIST.D.HALF_CAR - BLOOD_DECK_INSET
	if (first_car > FRONT or width > CONSIST.CABIN_EDGE - BLOOD_DECK_INSET
		or area.position.x < CONSIST.center(first_car) - half_car
		or area.end.x > CONSIST.center(FRONT) + half_car):
		return false
	var index := roundi((area.position.x - CONSIST.FIRST_CENTER) / CONSIST.D.CAR_SPACING)
	var center := CONSIST.center(index)
	# The coarse gameplay tiles cover the whole width at a coupling. Only the
	# actual narrow gangway has a deck for splashes between the cars.
	return ((area.position.x >= center - half_car and area.end.x <= center + half_car)
		or width <= GANGWAY_INNER_HALF - BLOOD_DECK_INSET)


func rooms_open(a: int, b: int) -> bool:
	if is_instance_valid(derailment) and (derailment.retired.has(a) or derailment.retired.has(b)): return false
	if a == b:
		return true
	var first := mini(a, b)
	var last := maxi(a, b)
	if last == PLATFORM_ROOM:
		return first == _exit_car and phase >= Phase.PLATFORM
	if first < 0 or last > FRONT or last - first != 1:
		return false
	return art.player_train.car_gates[first].fraction >= 1.0


func _pixels(at: Vector2) -> Vector2:
	return (at + Vector2(ART.OFFSET)) * world.CELL_PIXELS


func _local(at: Vector2) -> Vector2:
	return at / world.CELL_PIXELS - Vector2(ART.OFFSET)


func _start_wheel_sounds() -> void:
	var loop := METRO_AUDIO.ROLL.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	# Adjacent cars share a narrow overlap. Offset the loops to avoid comb filtering.
	for index in CONSIST.CAR_COUNT:
		var car := art.player_train.carriage_at(CONSIST.center(index))
		var wheel := AudioStreamPlayer3D.new()
		wheel.name = "WheelRail"
		wheel.stream = loop
		wheel.bus = &"Environment"
		wheel.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		wheel.max_distance = 18.0
		wheel.panning_strength = 0.85
		wheel.volume_db = -31.0
		wheel.position = Vector3(0.0, -0.4, 0.88 if index % 2 else -0.88)
		car.add_child(wheel)
		wheel.tree_exiting.connect(wheel.stop)
		wheel.play(loop.get_length() * fposmod(index * 0.618034, 1.0))
		_wheel_sounds.append(wheel)


func _stop_wheel_sounds() -> void:
	for wheel in _wheel_sounds:
		if is_instance_valid(wheel):
			wheel.stop()
	_wheel_sounds.clear()


func _gate_sound(gate: Dictionary, stream: AudioStream, db: float, height := 1.0) -> void:
	var leaf: Node3D = gate.leaves[0]
	var other: Node3D = gate.leaves[1]
	var voice := AudioStreamPlayer3D.new()
	voice.name = "Brake" if stream == METRO_AUDIO.BRAKE else "DoorAir"
	voice.bus = &"Environment"
	voice.stream = stream
	voice.volume_db = db
	voice.max_db = db
	voice.unit_size = 5.0
	voice.max_distance = 24.0
	voice.position = (leaf.position + other.position) * .5 + Vector3.UP * height
	leaf.get_parent().add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()


func _plan_layout() -> Dictionary:
	var source := {"type":"METRO_TRAIN_06", "checks":{"ok":true}, "rooms":[], "anchors":{},
		"doors":[], "furniture":[], "enemies":[], "bounds":{}}
	var cabin_left := 0
	for index in CONSIST.CAR_COUNT:
		var key := "entry" if index == 0 else "car%d" % index
		var cabin_right := CONSIST.cell_limit(index)
		var cabin := Rect2i(cabin_left, -1, cabin_right - cabin_left, 3)
		source.rooms.append(_room_source(key, "车厢 %d" % (index + 1), cabin, []))
		source.anchors[key] = _cell_text(cabin.get_center() + ART.OFFSET)
		if index > 0:
			var prior := "entry" if index == 1 else "car%d" % (index - 1)
			source.doors.append({"a":prior, "b":key, "vertical":true, "line":cabin_left + ART.OFFSET.x,
				"start":ART.OFFSET.y, "width":1, "glass":false, "open":true})
		cabin_left = cabin_right
	var bridge := Rect2i(roundi(_exit_x), -2, 1, 1)
	var platform := ART.PLATFORM
	platform.position.x += roundi(_dock_shift)
	var stairs := ART.STAIRS
	stairs.position.x += roundi(_dock_shift)
	source.rooms.append(_room_source("terminal", "终点站台", platform, [bridge, stairs]))
	source.anchors.terminal = _cell_text(platform.get_center() + ART.OFFSET)
	var boarding_car := "entry" if _exit_car == 0 else "car%d" % _exit_car
	source.doors.append({"a":boarding_car, "b":"terminal", "vertical":false, "line":-1 + ART.OFFSET.y,
		"start":bridge.position.x + ART.OFFSET.x, "width":1, "glass":false, "open":true})
	var rival := Rect2i(0, 3, cabin_left, 3)
	source.rooms.append(_room_source("rival", "并行列车", rival, []))
	source.anchors.rival = _cell_text(rival.get_center() + ART.OFFSET)
	var bounds := Rect2i(0, -1, cabin_left, 3).merge(platform).merge(stairs).merge(rival)
	bounds.position += ART.OFFSET
	source.bounds = _rect_source(bounds)
	return ADAPTER.compile(source)


func _install_layout(initial: bool, plan: Dictionary = {}) -> void:
	if plan.is_empty():
		plan = _plan_layout()
	world.rooms.assign(plan.rooms)
	world.connections.assign(plan.connections)
	world.corridors.clear()
	world.corridor_states.clear()
	world.building_rect = plan.building_rect
	world.floor_shape = plan.floor_shape
	world.floor_cells = plan.floor_cells
	world.presentation_floor_cells = plan.floor_cells.duplicate()
	world.room_cells = plan.room_cells
	world.corridor_cells = plan.corridor_cells
	world.edge_states = plan.edge_states
	world.wall_edges = plan.wall_edges
	world.internal_wall_edges = plan.internal_wall_edges
	world.door_edges = plan.door_edges
	world.door_opening_edges = plan.door_opening_edges
	world.glass_wall_edges = plan.glass_wall_edges
	world.window_wall_edges.clear()
	world._open_connected_rooms_cache.clear()
	world._open_boundary_edges_cache.clear()
	world.employee_path_cache.clear()
	if initial:
		world.room_states.clear()
		world.room_encounters.clear()
		world.spawn_room_id = 0
		world.spawn_cell = ART.OFFSET + Vector2i(roundi(ENTRY.x), 0)
		world.boss_room_id = -1
		world.enemy_count = 0
		for room: Dictionary in world.rooms:
			world.room_states[int(room.id)] = &"UNSEEN"
	elif is_instance_valid(derailment):
		derailment.restore_retired_floor_mask()


static func _room_source(key: String, label: String, rectangle: Rect2i, extras: Array) -> Dictionary:
	var cells: Array[String] = []
	var bounds := rectangle
	for region: Rect2i in [rectangle] + extras:
		bounds = bounds.merge(region)
		for z in range(region.position.y, region.end.y):
			for x in range(region.position.x, region.end.x):
				cells.append(_cell_text(Vector2i(x, z) + ART.OFFSET))
	bounds.position += ART.OFFSET
	return {"id":key, "label":label, "kind":"corridor", "cells":cells, "bounds":_rect_source(bounds)}


static func _cell_text(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]


static func _rect_source(rect: Rect2i) -> Dictionary:
	return {"x":rect.position.x, "y":rect.position.y, "w":rect.size.x, "h":rect.size.y}
