class_name DinerStoryCutscene
extends Node

## Story-mode opening & post-cutscene bar banter controller for 0-7 (星轨餐吧):
## - Preserves the normal gameplay camera angle while borrowing Crimson Pandemic's
##   beat-driven camera focus shifts (SetTarget), slow-push / accent zoom (PlusZoom / ZoomSpeed),
##   decaying micro-shake (ShakeCamera), 0.8s letterbox release, and 0.5s HUD fade-in.
## - Animates BarManager's split right boot (StompBoot) with single-foot stomping, crisp
##   cup/body tremor, annoyed face glare, and tiny burst floor dust puffs.
## - After unlocking controls, lets the player press E near the bar counter for
##   lightweight unlocked overhead banter escalating to exasperated "……".

signal cutscene_finished

const DIALOGUE_SCRIPT := preload("res://scripts/story/prologue_story_dialogue.gd")
const YARN_RUNTIME := preload("res://scripts/story/yarn_script_runtime.gd")
const CameraImpulse := preload("res://scripts/story/story_camera_impulse.gd")
const SPEECH := preload("res://scripts/ui/dialogue/speech_bubble_host.gd")
const KEY_HINT_SCRIPT := preload("res://scripts/ui/interaction_key_hint.gd")
const SET_HELPER := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const RABBIT_WALLPAPER := preload("res://assets/ui/wallpapers/protagonist2_halftone_rabbit.png")
const PHONE_BUZZ := preload("res://sfx/phone_buzz.wav")
const SPATIAL := preload("res://scripts/audio/mechanical_audio.gd")
const STOMP_SFX := preload("res://sfx/footsteps/footstep_wood.res")
const PHONE_CLOSE_SFX := preload("res://sfx/action_foley/phone_lid_close.res")
const BLIPS := preload("res://scripts/audio/dialogue_blips.gd")

enum Phase { IDLE, DIALOGUE, EASING_OUT, DONE }

const ROOM_BASE_FOV := 35.0
const OUTRO_ZOOM_SPEED := 5.0
const HUD_FADE_SECONDS := 0.50

const BARK_SHOW_SECONDS := 2.6
const BARK_FOCUS_BIAS := Vector3(-0.42, 0.0, -0.30)
const BARK_FOV := 31.8

const BARK_STAGES := [
	{"text": "别烦了，还不去跑单。", "face": 1, "shake": "", "stomps": 1},
	{"text": "再唠叨今晚加双倍辣。", "face": 1, "shake": "双倍辣", "stomps": 1},
	{"text": "……", "face": 2, "shake": "", "stomps": 2},
]

var _diner: Node3D
var _camera: Camera3D
var _camera_rig: Node3D
var _player: Node3D
var _bar_area: Node3D
var _bar_manager: Node3D
var _planted_boot: Node3D
var _stomp_boot: Node3D
var _manager_body: Node3D
var _manager_cup: Node3D

var _dialogue: DIALOGUE_SCRIPT
var _bark_bubble: SPEECH.BUBBLE
var _bar_hint: TextureRect
var _phone_prop: Node3D
var _phone_screen_mat: StandardMaterial3D
var _phone_wave_mat: StandardMaterial3D
var _phone_wave_mesh: MeshInstance3D
var _phone_wave_age := -1.0
var _bag_prop: Node3D
var _dust_pool: Array[Dictionary] = []
var _dust_mat: StandardMaterial3D
var _buzz_player: AudioStreamPlayer3D
var _stomp_player: AudioStreamPlayer3D
var _foley_player: AudioStreamPlayer3D
var _bark_voice: BLIPS

var _phase: int = Phase.IDLE
var _p2_counter_pos := Vector3.ZERO
var _base_fov := ROOM_BASE_FOV
var _current_fov := ROOM_BASE_FOV
var _target_fov := ROOM_BASE_FOV
var _active_zoom_speed := 1.65
var _target_focus_offset := Vector3.ZERO
var _current_focus_offset := Vector3.ZERO
var _focus_speed := 3.2
var _camera_shake := CameraImpulse.new(Vector2(95.0, 78.0), Vector3.RIGHT, Vector3.BACK)
var _ease_elapsed := 0.0
var _ease_duration := 0.0
var _focus_start_offset := Vector3.ZERO

var _stomp_active := false
var _stomp_timer := 0.0
var _stomp_phase := -1.0
var _stomp_interval := 0.64
var _stomp_dust_emitted := false
var _queued_stomps := 0
var _phone_ringing := false
var _phone_base_pos := Vector3.ZERO
var _phone_ring_time := 0.0

var _planted_boot_rest_pos := Vector3.ZERO
var _stomp_boot_rest_pos := Vector3.ZERO
var _stomp_boot_rest_rot := 0.0
var _body_rest_pos := Vector3.ZERO
var _cup_rest_pos := Vector3.ZERO
var _cup_rest_rot := 0.0

var _bar_talk_count := 0
var _bark_timer := 0.0


func setup(diner_root: Node3D) -> void:
	_diner = diner_root
	_camera = diner_root.get("camera") as Camera3D
	_camera_rig = diner_root.get("camera_rig") as Node3D
	if _camera == null:
		_camera = diner_root.get("_camera") as Camera3D
	if _camera == null:
		var cams := diner_root.find_children("*", "Camera3D", true, false)
		if not cams.is_empty():
			_camera = cams[0] as Camera3D
	_player = diner_root.get("player") as Node3D
	if _player == null:
		_player = diner_root.find_child("Player", true, false) as Node3D
	_bar_area = diner_root.find_child("BarArea", true, false) as Node3D
	_bar_manager = diner_root.find_child("BarManager", true, false) as Node3D

	if _bar_manager != null:
		_planted_boot = _bar_manager.find_child("PlantedBoot", true, false) as Node3D
		_stomp_boot = _bar_manager.find_child("StompBoot", true, false) as Node3D
		if _planted_boot != null:
			_planted_boot_rest_pos = _planted_boot.position
		if _stomp_boot != null:
			_stomp_boot_rest_pos = _stomp_boot.position
			_stomp_boot_rest_rot = _stomp_boot.rotation.z
		_manager_body = _bar_manager.find_child("Body", true, false) as Node3D
		if _manager_body != null:
			_body_rest_pos = _manager_body.position
		_manager_cup = _bar_manager.find_child("HeldCup", true, false) as Node3D
		if _manager_cup != null:
			_cup_rest_pos = _manager_cup.position
			_cup_rest_rot = _manager_cup.rotation.z

	_ensure_counter_props()
	_ensure_audio()
	_ensure_dust_pool()
	_ensure_dialogue_overlay()
	_ensure_bark_ui()
	restart()


func is_blocking_controls() -> bool:
	return _phase == Phase.DIALOGUE or _phase == Phase.EASING_OUT


func get_dialogue() -> CanvasLayer:
	return _dialogue


func get_bar_talk_count() -> int:
	return _bar_talk_count


func get_bark_bubble() -> Control:
	return _bark_bubble


func is_player_near_bar() -> bool:
	if _phase != Phase.DONE or not is_instance_valid(_player) or _bar_area == null:
		return false
	if bool(_diner.get("_boarding_started")) or not bool(_diner.get("inside")):
		return false
	var local_p := _bar_area.to_local(_player.global_position)
	return local_p.x >= -2.10 and local_p.x <= 1.20 and local_p.z >= -0.95 and local_p.z <= 0.65


func restart() -> void:
	if bool(_diner.get("_boarding_started")):
		return
	_phase = Phase.DIALOGUE
	_stomp_active = true
	_stomp_timer = 0.25
	_stomp_phase = -1.0
	_stomp_dust_emitted = false
	_queued_stomps = 0
	_phone_ringing = false
	_phone_wave_age = -1.0
	if is_instance_valid(_phone_wave_mesh):
		_phone_wave_mesh.hide()
	_ease_elapsed = 0.0
	_bar_talk_count = 0
	_bark_timer = 0.0
	_camera_shake.clear()
	_bark_voice.clear_line()
	_buzz_player.stop()
	_stomp_player.stop()
	_foley_player.stop()

	if is_instance_valid(_bark_bubble):
		_bark_bubble.dismiss(0.0)
	if is_instance_valid(_bar_hint):
		_bar_hint.hide()
	if _phone_prop != null:
		_phone_prop.show()
		_phone_prop.position = _phone_base_pos
	if _phone_screen_mat != null:
		_phone_screen_mat.emission_energy_multiplier = 0.42
	if _bag_prop != null:
		_bag_prop.show()

	_compute_counter_staging()
	_move_player_to_counter()
	_diner.set("story_focus_offset", Vector3.ZERO)
	_diner.set("story_fov_override", -1.0)
	if _diner.has_method(&"_position_camera"):
		_diner.call(&"_position_camera", 0.0)
	_base_fov = ROOM_BASE_FOV
	_current_fov = _base_fov
	_target_fov = _base_fov
	_target_focus_offset = Vector3.ZERO
	_current_focus_offset = Vector3.ZERO
	_focus_speed = 3.0
	_set_boarding_ui_visible(false)
	if _dialogue != null:
		_dialogue.play_letterbox_transition(true)
	_start_bar_dialogue()


func _process(delta: float) -> void:
	if _phase == Phase.IDLE:
		return
	_update_phone_ring(delta)
	_update_manager_stomp(delta)
	_update_dust_pool(delta)
	_camera_shake.advance(delta)

	if _phase == Phase.DIALOGUE:
		_lock_player_at_counter()
		_current_fov = lerpf(_current_fov, _target_fov, 1.0 - exp(-_active_zoom_speed * delta))
		_current_focus_offset = _current_focus_offset.lerp(_target_focus_offset, 1.0 - exp(-_focus_speed * delta))
		_push_story_camera_params()
	elif _phase == Phase.EASING_OUT:
		_ease_elapsed += delta
		var t := 1.0 if _ease_duration <= 0.0 else smoothstep(0.0, _ease_duration, _ease_elapsed)
		_current_fov = lerpf(_current_fov, _base_fov, 1.0 - exp(-OUTRO_ZOOM_SPEED * delta))
		_current_focus_offset = _focus_start_offset.lerp(Vector3.ZERO, t)
		_push_story_camera_params()
		if t >= 1.0:
			_finish_cutscene()
	elif _phase == Phase.DONE:
		_update_post_cutscene_bark(delta)


func _physics_process(_delta: float) -> void:
	if _phase == Phase.DIALOGUE:
		_lock_player_at_counter()
		_push_story_camera_params()
	elif _phase == Phase.EASING_OUT:
		_push_story_camera_params()


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		if k.pressed and not k.echo and code == KEY_F5:
			call_deferred(&"restart")
			return
	if _phase == Phase.DIALOGUE:
		for act: StringName in [&"move_left", &"move_right", &"move_up", &"move_down", &"pickup_weapon", &"roll", &"kick"]:
			if event.is_action(act):
				get_viewport().set_input_as_handled()
				return
	elif _phase == Phase.DONE and event.is_action_pressed(&"pickup_weapon") and is_player_near_bar():
		get_viewport().set_input_as_handled()
		_trigger_counter_bark()


func _push_story_camera_params() -> void:
	_diner.set("story_focus_offset", _current_focus_offset + _camera_shake.offset())
	_diner.set("story_fov_override", _current_fov)
	if is_instance_valid(_camera):
		_camera.fov = _current_fov


func _set_shot(x: float, z: float, fov: float, zoom_speed: float, focus_speed: float) -> void:
	_target_focus_offset = Vector3(x, 0.0, z)
	_target_fov = fov
	_active_zoom_speed = zoom_speed
	_focus_speed = focus_speed


func _compute_counter_staging() -> void:
	if _bar_area != null:
		_p2_counter_pos = _bar_area.to_global(Vector3(-0.36, 0.018, -0.32))
	elif _bar_manager != null:
		_p2_counter_pos = _bar_manager.global_position + Vector3(1.85, 0.006, 0.35)


func _move_player_to_counter() -> void:
	if not is_instance_valid(_player):
		return
	if _diner.has_method(&"_place_at"):
		_diner.call(&"_place_at", _p2_counter_pos)
	else:
		_player.global_position = _p2_counter_pos
	_lock_player_at_counter()
	if _diner.has_method(&"_update_entry_view"):
		_diner.call(&"_update_entry_view")


func _lock_player_at_counter() -> void:
	if not is_instance_valid(_player):
		return
	_player.global_position = _p2_counter_pos
	if "velocity" in _player:
		_player.set("velocity", Vector3.ZERO)
	var actor := _diner.get("actor") as Node2D
	if actor != null:
		actor.set_meta(&"aim_direction_override", Vector2.DOWN)
	if "facing_entry_direction" in _diner:
		_diner.set("facing_entry_direction", true)


func _ensure_audio() -> void:
	var bus := &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	var phone := _phone_prop if is_instance_valid(_phone_prop) else _diner
	var boot := _stomp_boot if is_instance_valid(_stomp_boot) else _bar_manager
	_buzz_player = SPATIAL.voice(phone, &"PhoneBuzz", PHONE_BUZZ, Vector3.ZERO, -3.0, 25.0, bus)
	_foley_player = SPATIAL.voice(phone, &"PhoneClose", PHONE_CLOSE_SFX, Vector3.ZERO, -4.0, 25.0, bus)
	_stomp_player = SPATIAL.voice(boot if boot != null else _diner, &"BootStomp", STOMP_SFX,
		Vector3.ZERO, -6.5, 22.0, bus)

	_bark_voice = BLIPS.new()
	_bark_voice.line_gain_db = -7.0
	add_child(_bark_voice)
	_bark_voice.name = &"ManagerBarkVoice"


func _ensure_counter_props() -> void:
	if _bar_area == null or _phone_prop != null:
		return
	var finishes := SET_HELPER.finishes()
	var counter_y := 1.045
	var phone_x := -0.32
	var counter_z := -1.52

	_phone_prop = Node3D.new()
	_phone_prop.name = "P2CounterPhone"
	_phone_base_pos = Vector3(phone_x, counter_y, counter_z)
	_phone_prop.position = _phone_base_pos
	_phone_prop.rotation.y = -0.35
	_bar_area.add_child(_phone_prop)

	var iron_mat := (finishes["iron"] as StandardMaterial3D).duplicate() as StandardMaterial3D
	iron_mat.albedo_color = Color("5e4b8a")
	iron_mat.metallic = 0.42
	iron_mat.roughness = 0.36

	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(0.088, 0.016, 0.145)
	var base := MeshInstance3D.new()
	base.mesh = base_mesh
	base.material_override = iron_mat
	_phone_prop.add_child(base)

	var lid_pivot := Node3D.new()
	lid_pivot.position = Vector3(0.0, 0.008, -0.072)
	lid_pivot.rotation.x = 1.95
	_phone_prop.add_child(lid_pivot)

	var lid_mesh := BoxMesh.new()
	lid_mesh.size = Vector3(0.086, 0.012, 0.132)
	var lid := MeshInstance3D.new()
	lid.position = Vector3(0.0, 0.0, -0.066)
	lid.mesh = lid_mesh
	lid.material_override = iron_mat
	lid_pivot.add_child(lid)

	for sx: float in [-0.030, 0.030]:
		var ear := MeshInstance3D.new()
		var ear_mesh := BoxMesh.new()
		ear_mesh.size = Vector3(0.018, 0.012, 0.020)
		ear.mesh = ear_mesh
		ear.position = Vector3(sx, 0.0, -0.138)
		ear.material_override = iron_mat
		lid_pivot.add_child(ear)

	_phone_screen_mat = StandardMaterial3D.new()
	_phone_screen_mat.albedo_texture = RABBIT_WALLPAPER
	_phone_screen_mat.emission_enabled = true
	_phone_screen_mat.emission_texture = RABBIT_WALLPAPER
	_phone_screen_mat.emission = Color("d8b8ff")
	_phone_screen_mat.emission_energy_multiplier = 0.42
	_phone_screen_mat.roughness = 0.15
	_phone_screen_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var screen := MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(0.070, 0.106)
	screen.mesh = sq
	screen.position = Vector3(0.0, 0.007, -0.064)
	screen.rotation.x = -PI * 0.5
	screen.material_override = _phone_screen_mat
	lid_pivot.add_child(screen)

	_bag_prop = Node3D.new()
	_bag_prop.name = "DinerTakeoutBag"
	_bag_prop.position = Vector3(0.24, counter_y, counter_z - 0.02)
	_bag_prop.rotation.y = 0.22
	_bar_area.add_child(_bag_prop)

	var bag_mat := (finishes["plaster"] as StandardMaterial3D).duplicate() as StandardMaterial3D
	bag_mat.albedo_color = Color("be9b6b")
	bag_mat.roughness = 0.92
	var bag_body := MeshInstance3D.new()
	var bag_box := BoxMesh.new()
	bag_box.size = Vector3(0.18, 0.21, 0.13)
	bag_body.mesh = bag_box
	bag_body.position = Vector3(0.0, 0.105, 0.0)
	bag_body.material_override = bag_mat
	_bag_prop.add_child(bag_body)

	var bag_fold := MeshInstance3D.new()
	var fold_box := BoxMesh.new()
	fold_box.size = Vector3(0.188, 0.042, 0.136)
	bag_fold.mesh = fold_box
	bag_fold.position = Vector3(0.0, 0.205, 0.0)
	bag_fold.material_override = finishes["oxblood"]
	_bag_prop.add_child(bag_fold)

	_phone_wave_mat = StandardMaterial3D.new()
	_phone_wave_mat.albedo_color = Color(0.56, 0.94, 0.92, 0.85)
	_phone_wave_mat.emission_enabled = true
	_phone_wave_mat.emission = Color("86fff6")
	_phone_wave_mat.emission_energy_multiplier = 2.4
	_phone_wave_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_phone_wave_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_phone_wave_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var torus := TorusMesh.new()
	torus.inner_radius = 0.075
	torus.outer_radius = 0.095
	torus.rings = 16
	torus.ring_segments = 8
	_phone_wave_mesh = MeshInstance3D.new()
	_phone_wave_mesh.name = "PhoneRingWave"
	_phone_wave_mesh.mesh = torus
	_phone_wave_mesh.material_override = _phone_wave_mat
	_phone_wave_mesh.position = _phone_base_pos + Vector3(0.0, 0.06, 0.0)
	_phone_wave_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_phone_wave_mesh.hide()
	_bar_area.add_child(_phone_wave_mesh)


func _ensure_dust_pool() -> void:
	if not _dust_pool.is_empty():
		return
	_dust_mat = StandardMaterial3D.new()
	_dust_mat.albedo_color = Color(0.84, 0.80, 0.72, 0.72)
	_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dust_mat.roughness = 0.95
	_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.038
	for _i in 12:
		var node := MeshInstance3D.new()
		node.name = "StompDustMote"
		node.mesh = box
		node.material_override = _dust_mat.duplicate()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.hide()
		_diner.add_child(node)
		_dust_pool.append({
			"node": node,
			"active": false,
			"age": 0.0,
			"life": 0.28,
			"vel": Vector3.ZERO,
		})


func _spawn_stomp_dust() -> void:
	if not is_instance_valid(_stomp_boot):
		return
	var origin := _stomp_boot.global_position - Vector3(0.0, 0.06, 0.0)
	var emitted := 0
	for slot in _dust_pool:
		if bool(slot["active"]):
			continue
		var angle := (float(emitted) / 4.0) * TAU + randf_range(-0.35, 0.35)
		var speed := randf_range(0.14, 0.22)
		var n := slot["node"] as MeshInstance3D
		n.global_position = origin + Vector3(cos(angle) * 0.04, 0.02, sin(angle) * 0.04)
		n.scale = Vector3.ONE * randf_range(0.85, 1.25)
		(n.material_override as StandardMaterial3D).albedo_color.a = 0.68
		n.show()
		slot["active"] = true
		slot["age"] = 0.0
		slot["life"] = randf_range(0.24, 0.32)
		slot["vel"] = Vector3(cos(angle) * speed, randf_range(0.06, 0.11), sin(angle) * speed)
		emitted += 1
		if emitted >= 4:
			break


func _update_dust_pool(delta: float) -> void:
	for slot in _dust_pool:
		if not bool(slot["active"]):
			continue
		slot["age"] = float(slot["age"]) + delta
		var t := clampf(float(slot["age"]) / float(slot["life"]), 0.0, 1.0)
		var n := slot["node"] as MeshInstance3D
		if t >= 1.0:
			slot["active"] = false
			n.hide()
			continue
		var v := (slot["vel"] as Vector3) * (1.0 - clampf(delta * 4.2, 0.0, 0.8))
		slot["vel"] = v
		n.global_position += v * delta
		n.scale = Vector3.ONE * lerpf(1.1, 0.22, t)
		(n.material_override as StandardMaterial3D).albedo_color.a = (1.0 - t) * 0.65


func _ensure_dialogue_overlay() -> void:
	if _dialogue != null:
		return
	_dialogue = DIALOGUE_SCRIPT.attach_to(self, &"DinerStoryDialogue")
	_dialogue.sequence_finished.connect(_on_dialogue_finished)


func _ensure_bark_ui() -> void:
	if _dialogue == null or _bark_bubble != null:
		return
	var host: Node = _dialogue.get_node_or_null("PrologueDialogueRoot")
	if host == null:
		host = _dialogue
	_bark_bubble = SPEECH.mount(host, &"ManagerPostBarkBubble")

	_bar_hint = KEY_HINT_SCRIPT.new()
	_bar_hint.name = "BarCounterKeyHint"
	host.add_child(_bar_hint)


func _start_bar_dialogue() -> void:
	var anchors := {
		&"p2": func() -> Vector3:
			return _p2_counter_pos + Vector3(0.0, 1.58, 0.0),
		&"manager": func() -> Vector3:
			return _manager_head_pos(),
	}
	var actors := {}
	var p2_actor := _diner.get("actor") as Node
	if p2_actor != null:
		actors[&"p2"] = p2_actor
	if is_instance_valid(_bar_manager):
		actors[&"manager"] = _bar_manager
	_dialogue.play_yarn(&"Prologue_07_Diner", _camera, anchors, actors, {
		&"shot": _set_shot,
		&"shake": _camera_shake.play,
		&"stomp_loop": _set_stomp_loop,
		&"stomp": _trigger_single_stomp,
		&"phone_ring": _ring_phone,
		&"take_orders": _take_orders,
	})


func _set_stomp_loop(interval: float) -> void:
	_stomp_active = interval > 0.0
	_stomp_interval = interval


func _ring_phone() -> void:
	_stomp_active = false
	_phone_ringing = true
	_phone_wave_age = 0.0
	if is_instance_valid(_buzz_player):
		_buzz_player.play()


func _take_orders() -> void:
	_phone_ringing = false
	_buzz_player.stop()
	if is_instance_valid(_foley_player):
		_foley_player.play()


func _on_dialogue_finished(_last_id: StringName) -> void:
	_stomp_active = false
	_phone_ringing = false
	_buzz_player.stop()
	_phone_wave_age = -1.0
	if is_instance_valid(_phone_wave_mesh):
		_phone_wave_mesh.hide()
	if _phone_prop != null:
		_phone_prop.hide()
	if is_instance_valid(_bar_manager):
		_bar_manager.call(&"clear_story_expression")
	_reset_manager_pose()
	_focus_start_offset = _current_focus_offset
	_ease_duration = _dialogue.play_letterbox_transition(false) if _dialogue != null else 0.0
	_phase = Phase.EASING_OUT
	_ease_elapsed = 0.0


func _finish_cutscene() -> void:
	_phase = Phase.DONE
	_current_fov = _base_fov
	_current_focus_offset = Vector3.ZERO
	_diner.set("story_focus_offset", Vector3.ZERO)
	_diner.set("story_fov_override", -1.0)
	var actor := _diner.get("actor") as Node
	if actor != null and actor.has_method(&"get_presentation_pointer_position"):
		_diner.set("arrival_cursor", actor.call(&"get_presentation_pointer_position"))
	_set_boarding_ui_visible(true, true)
	cutscene_finished.emit()


func _set_boarding_ui_visible(show_ui: bool, fade_in: bool = false) -> void:
	for field: StringName in [&"_boarding_objective", &"_boarding_hint"]:
		var ctrl := _diner.get(field) as CanvasItem
		if ctrl == null:
			continue
		if field == &"_boarding_objective":
			ctrl.visible = show_ui
			if show_ui and fade_in:
				ctrl.modulate.a = 0.0
				create_tween().tween_property(ctrl, "modulate:a", 1.0, HUD_FADE_SECONDS).set_trans(Tween.TRANS_SINE)
			elif show_ui:
				ctrl.modulate.a = 1.0
		elif not show_ui:
			ctrl.hide()


func _trigger_counter_bark() -> void:
	_bar_talk_count += 1
	var yarn_barks := YARN_RUNTIME.load_flat_lines(_dialogue.yarn_path, &"Prologue_07_Diner_Barks")
	var stages: Array = yarn_barks if not yarn_barks.is_empty() else BARK_STAGES
	var idx := mini(_bar_talk_count - 1, stages.size() - 1)
	var beat := stages[idx] as Dictionary
	var text := str(beat.get("text", ""))
	var face := int(beat.get("face", 2 if beat.get("expr", &"") == &"eyes_closed" else 1))
	var shake := str(beat.get("shake", ""))
	var stomps := int(beat.get("stomps", 1))

	if is_instance_valid(_bar_manager):
		var fx_key := &"sigh" if face == 2 else (&"fierce" if idx == 1 else &"angry")
		_bar_manager.call(&"apply_story_expression", face, fx_key, true)
		_bar_manager.call(&"set_annoyed_expression", face, BARK_SHOW_SECONDS)
	_queued_stomps = maxi(0, stomps - 1)
	_trigger_single_stomp()

	var hud_pos := _project_world_to_hud(_manager_head_pos())
	_bark_bubble.dismiss(0.0)
	_bark_bubble.begin_caption(text, hud_pos)
	_bark_bubble.set_typing_progress(1.0, text.length())
	_bark_voice.pitch_scale = randf_range(0.76, 0.82)
	_bark_voice.begin_line(BLIPS.RECEPTIONIST, text, true)
	if not shake.is_empty():
		_bark_bubble.emphasize_phrase(shake)
	_bark_timer = BARK_SHOW_SECONDS
	if is_instance_valid(_bar_hint):
		_bar_hint.hide()


func _update_post_cutscene_bark(delta: float) -> void:
	if is_instance_valid(_bark_bubble) and _bark_bubble.visible:
		_bark_timer -= delta
		var near_room := bool(_diner.get("inside"))
		if _bar_area != null and is_instance_valid(_player):
			var lp := _bar_area.to_local(_player.global_position)
			near_room = near_room and lp.x >= -2.5 and lp.x <= 1.8 and lp.z >= -1.2 and lp.z <= 1.3
		if _bark_timer <= 0.0 or not near_room or bool(_diner.get("_boarding_started")):
			_bark_voice.clear_line()
			_bark_bubble.dismiss()
			if is_instance_valid(_bar_manager):
				_bar_manager.call(&"clear_story_expression")
		else:
			_bark_bubble.set_speaker_hud_position(_project_world_to_hud(_manager_head_pos()))

	var want_focus := is_instance_valid(_bark_bubble) and _bark_bubble.visible
	var tgt_offset := BARK_FOCUS_BIAS if want_focus else Vector3.ZERO
	var tgt_fov := BARK_FOV if want_focus else ROOM_BASE_FOV
	var blend := 1.0 - exp(-5.2 * delta)
	_current_focus_offset = _current_focus_offset.lerp(tgt_offset, blend)
	_current_fov = lerpf(_current_fov, tgt_fov, blend)
	if want_focus or _current_focus_offset.length_squared() > 0.0004 or absf(_current_fov - ROOM_BASE_FOV) > 0.03:
		_diner.set("story_focus_offset", _current_focus_offset)
		_diner.set("story_fov_override", _current_fov)
	else:
		_diner.set("story_focus_offset", Vector3.ZERO)
		_diner.set("story_fov_override", -1.0)

	if is_instance_valid(_bar_hint):
		var show_hint := is_player_near_bar() and (not is_instance_valid(_bark_bubble) or not _bark_bubble.visible)
		if show_hint:
			var disp := _diner.get("display") as Node
			if disp != null and disp.has_method(&"get_player_head_hud_position"):
				_bar_hint.present_above(disp.call(&"get_player_head_hud_position") as Vector2)
			else:
				_bar_hint.hide()
		else:
			_bar_hint.hide()


func _manager_head_pos() -> Vector3:
	if is_instance_valid(_bar_manager):
		return _bar_manager.global_position + Vector3(0.0, 1.98, 0.0)
	return _p2_counter_pos + Vector3(-0.2, 1.98, -2.5)


func _project_world_to_hud(world_pos: Vector3) -> Vector2:
	if is_instance_valid(_camera) and _camera.is_inside_tree():
		var projected := SPEECH.to_canvas(_camera.unproject_position(world_pos), get_viewport().get_visible_rect().size)
		return Vector2(clampf(projected.x, 86.0, 554.0), clampf(projected.y, 82.0, 314.0))
	return Vector2(220.0, 140.0)


func _update_phone_ring(delta: float) -> void:
	if is_instance_valid(_phone_wave_mesh) and _phone_wave_age >= 0.0:
		_phone_wave_age += delta
		var wave_t := fposmod(_phone_wave_age, 0.45) / 0.45
		if _phone_ringing or _phone_wave_age < 0.90:
			_phone_wave_mesh.show()
			var sc := lerpf(0.65, 2.55, wave_t)
			_phone_wave_mesh.scale = Vector3(sc, 1.0, sc)
			_phone_wave_mesh.position = _phone_base_pos + Vector3(0.0, 0.04 + wave_t * 0.14, 0.0)
			if _phone_wave_mat != null:
				_phone_wave_mat.albedo_color.a = (1.0 - wave_t) * 0.85
		else:
			_phone_wave_age = -1.0
			_phone_wave_mesh.hide()
	if _phone_prop == null or not _phone_prop.visible:
		return
	if _phone_ringing:
		_phone_ring_time += delta * 46.0
		_phone_prop.position = _phone_base_pos + Vector3(sin(_phone_ring_time) * 0.008, absf(cos(_phone_ring_time * 0.7)) * 0.005, cos(_phone_ring_time * 1.1) * 0.006)
		if _phone_screen_mat != null:
			_phone_screen_mat.emission_energy_multiplier = 1.15 + 0.55 * sin(_phone_ring_time * 0.5)
	else:
		_phone_prop.position = _phone_base_pos
		if _phone_screen_mat != null:
			_phone_screen_mat.emission_energy_multiplier = 0.42


func _trigger_single_stomp() -> void:
	_stomp_phase = 0.0
	_stomp_dust_emitted = false


func _update_manager_stomp(delta: float) -> void:
	if _stomp_active:
		_stomp_timer += delta
		if _stomp_timer >= _stomp_interval:
			_stomp_timer = 0.0
			_trigger_single_stomp()

	if _stomp_phase < 0.0:
		return
	_stomp_phase += delta
	var dur := 0.24
	if _stomp_phase >= dur:
		_stomp_phase = -1.0
		_reset_manager_pose()
		if _queued_stomps > 0:
			_queued_stomps -= 1
			_trigger_single_stomp()
		return

	var u := _stomp_phase / dur
	var lift := 0.0
	var tilt := 0.0
	var body_drop := 0.0
	if u < 0.48:
		var up_u := u / 0.48
		lift = sin(up_u * PI * 0.5) * 0.072
		tilt = -0.22 * sin(up_u * PI * 0.5)
	else:
		var down_u := (u - 0.48) / 0.52
		if down_u < 0.35:
			var snap := 1.0 - down_u / 0.35
			lift = 0.072 * snap
			tilt = -0.22 * snap
		else:
			if not _stomp_dust_emitted:
				_stomp_dust_emitted = true
				_spawn_stomp_dust()
				_stomp_player.pitch_scale = randf_range(0.84, 0.96)
				_stomp_player.play()
			body_drop = -sin(clampf((down_u - 0.35) / 0.65, 0.0, 1.0) * PI) * 0.022

	if is_instance_valid(_planted_boot):
		_planted_boot.position = _planted_boot_rest_pos
	if is_instance_valid(_stomp_boot):
		_stomp_boot.position = _stomp_boot_rest_pos + Vector3(0.0, lift, 0.0)
		_stomp_boot.rotation.z = _stomp_boot_rest_rot + tilt
	if is_instance_valid(_manager_body):
		_manager_body.position = _body_rest_pos + Vector3(sin(u * PI * 2.0) * 0.010, body_drop, 0.0)
	if is_instance_valid(_manager_cup):
		_manager_cup.rotation.z = _cup_rest_rot + sin(u * PI * 2.0) * 0.025


func _reset_manager_pose() -> void:
	if is_instance_valid(_planted_boot):
		_planted_boot.position = _planted_boot_rest_pos
	if is_instance_valid(_stomp_boot):
		_stomp_boot.position = _stomp_boot_rest_pos
		_stomp_boot.rotation.z = _stomp_boot_rest_rot
	if is_instance_valid(_manager_body):
		_manager_body.position = _body_rest_pos
	if is_instance_valid(_manager_cup):
		_manager_cup.position = _cup_rest_pos
		_manager_cup.rotation.z = _cup_rest_rot
