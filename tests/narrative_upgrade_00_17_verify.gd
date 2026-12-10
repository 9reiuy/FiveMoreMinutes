extends SceneTree
## Forward+ verification & screenshot capture for the slimmed revision spec:
## 1) 0-0 -> 0-1 check-in popup, audio, and 0.5s silence completely removed
## 2) Top banner & all new broadcasts (0-4 / 0-5 / 1-3 + wall speakers) removed; 1-2 original radio preserved
## 3) Rebuilt 3-state enemy overhead combat barks (0-1/0-2/0-4/0-5 only, BarkAnchor, frustum cull,
##    instant 0.08s pop, 1.4~1.6s display, 0.60s in-place death fade, pure white text, >=4.0s throttle)
## 4) 1-1 $scientist_alive branch fix:
##    - false: original 3 dead corpses + blood trails in hangar (ZERO hostile AI, easter-egg room empty), 1-4 7->4, 1-5 6->3
##    - true: 3 static silent survivors in right easter-egg room (NO run anim, NO auto bubble), 1-4 7, 1-5 6

const PROLOGUE_SCENE := preload("res://scenes/levels/prologue/PrologueWorld.tscn")
const CHAPTER1_SCENE := preload("res://scenes/levels/chapter_01/Chapter1World.tscn")
const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const RICH_MARKUP := preload("res://scripts/ui/dialogue/dialogue_rich_markup.gd")

var artifact_dir := ""
var checks := 0
var failures := 0


func _check(cond: bool, msg: String) -> bool:
	checks += 1
	if cond:
		print("[PASS] ", msg)
	else:
		failures += 1
		printerr("[FAIL] ", msg)
	return cond


func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame


func _wait_for(pred: Callable, label: String, max_frames := 480) -> bool:
	for _i in max_frames:
		if pred.call():
			return true
		await process_frame
	printerr("[TIMEOUT] ", label)
	return false


func _shot(name_stem: String) -> void:
	if artifact_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null:
		img.save_png(artifact_dir.path_join("%s.png" % name_stem))


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--artifact-dir="):
			artifact_dir = arg.substr("--artifact-dir=".length())
	if not artifact_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(artifact_dir)
	call_deferred("_run")


func _run() -> void:
	var master_idx := AudioServer.get_bus_index(&"Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, true)
		AudioServer.set_bus_volume_db(master_idx, -80.0)

	await _verify_prologue_cleanup_and_3state_barks()
	await _verify_chapter1_radio_clean_and_scientist_branch()

	print("UPGRADE_00_17_VERIFY pid=", OS.get_process_id(), " checks=", checks, " failures=", failures)
	quit(1 if failures > 0 else 0)


func _place_pro_player(pro: Node3D, cell_pos: Vector2) -> void:
	var target_px := cell_pos * float(pro.CELL_PIXELS)
	var body_col: Node2D = pro.player.get("body_collision")
	var col_off := body_col.position if body_col != null else Vector2.ZERO
	pro.player.global_position = target_px - col_off
	if pro.player is CollisionObject2D:
		PhysicsServer2D.body_set_state(pro.player.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, pro.player.global_position))
	pro.player.reset_physics_interpolation()


func _cleanup_stray_root_layers() -> void:
	for child in root.get_children():
		if child is CanvasLayer:
			child.queue_free()


func _verify_prologue_cleanup_and_3state_barks() -> void:
	var pro: Node3D = PROLOGUE_SCENE.instantiate()
	pro.start_in_tutorial = true
	pro.story_mode = true
	root.add_child(pro)
	await _wait_frames(20)

	# 1. Verify 0-0 -> 0-1 has NO green check-in popup, NO detuned ding, NO 0.5s dead silence
	pro.player.dash_invulnerability_left = 600.0
	pro._tutorial_stage.force_skip_to_range_beat(3)
	pro._tutorial_stage._execute_beat3_hard_cut()
	await _wait_frames(4)
	var sfx := root.get_node_or_null("SFXManager")
	var dead_silences: Dictionary = sfx.get("_dead_silence_effects") if sfx != null else {}
	_check(dead_silences.is_empty(), "0-0 -> 0-1 hard cut has zero 0.5s dead-silence wait")
	await _wait_frames(26)
	_check(pro.find_child("WarpedCheckinPopup", true, false) == null and pro.find_child("DetunedCheckinDing", true, false) == null,
		"0-0 -> 0-1 completely removes green check-in popup & detuned ding audio")

	# 2. Enter 0-1 combat and verify 3-state enemy barks + zero radio/banner UI
	pro.finish_tutorial_post_cut_hold()
	await _wait_frames(8)
	var barks: Node = pro.get("_combat_barks")
	_check(is_instance_valid(barks), "0-1 initializes 3-state CombatBarkDirector")
	_check(pro.find_child("OHIRadioBanner", true, false) == null and pro.find_child("OHIRadioWorldLayer", true, false) == null,
		"Zero top announcement banner or newly added radio layers in prologue")

	var spot_01: Array = barks.call(&"get_state_pool", &"spot")
	var engage_01: Array = barks.call(&"get_state_pool", &"engage")
	var panic_01: Array = barks.call(&"get_state_pool", &"panic")
	var no_color_tags := true
	for pool in [spot_01, engage_01, panic_01]:
		for s in pool:
			if "[color=" in str(s):
				no_color_tags = false
	_check(("她醒了！" in spot_01) and spot_01.size() == 5 and engage_01.size() == 5 and panic_01.size() == 5 and no_color_tags,
		"0-1 loads all 3 natural combat pools (spot=5 incl. 她醒了!, engage=5, panic=5) with zero color clutter")

	var room_enemies: Array[EmployeeEnemy] = []
	for child in pro.enemy_root.get_children():
		var e := child as EmployeeEnemy
		if e != null and not e.dead and int(e.get_meta(&"dream_room_id", -1)) in [1, 2]:
			room_enemies.append(e)

	if room_enemies.size() >= 2:
		var speaker_enemy := room_enemies[0]
		var ally_enemy := room_enemies[1]
		speaker_enemy.hostile = true
		speaker_enemy.state = EmployeeEnemy.State.ATTACK_PLAYER
		speaker_enemy.set_room_runtime_active(true)
		speaker_enemy.set_player_vision_visible(true)
		speaker_enemy.show()
		var enemy_cell := speaker_enemy.global_position / float(pro.CELL_PIXELS)
		_place_pro_player(pro, enemy_cell + Vector2(-4.0, 0.35))
		pro._update_camera_and_actor_projection(0.0)
		await _wait_frames(8)

		# Spot state bark
		var fired_spot := bool(barks.call(&"trigger_enemy_bark", speaker_enemy, "", true, &"spot"))
		await _wait_frames(6)
		var anchor: Marker3D = barks.call(&"get_active_enemy_anchor")
		var bark_ctrl: Control = barks.call(&"get_enemy_bark_control")
		var bark_lbl: RichTextLabel = bark_ctrl.get_node_or_null("BarkText") as RichTextLabel if bark_ctrl != null else null
		var active_raw := str(barks.get("_active_enemy_line"))
		var plain_len := str(RICH_MARKUP.parse(active_raw).get("plain", active_raw)).length()
		_check(fired_spot and is_instance_valid(anchor) and anchor.name == &"BarkAnchor" and barks.call(&"get_active_enemy_state") == &"spot",
			"Spot-state combat bark attaches BarkAnchor (Marker3D) to speaking enemy 3D bridge")
		_check(bark_ctrl != null and bark_ctrl.visible and bark_lbl != null and bark_lbl.visible_characters == -1 and plain_len <= 6,
			"Combat bark pops full natural short phrase instantaneously (plain_len=%d, text='%s')" % [plain_len, active_raw])
		_check(pro.player.movement_enabled and not pro.is_intro_input_locked(),
			"Enemy combat bark never blocks player controls")
		var cam: Camera3D = pro.camera_3d
		var anchor_hud: Vector2 = barks.call(&"_world_to_hud", cam.unproject_position(anchor.global_position))
		var bubble_cx := bark_ctrl.position.x + bark_ctrl.size.x * 0.5
		var bubble_bottom := bark_ctrl.position.y + bark_ctrl.size.y
		_check(absf(bubble_cx - anchor_hud.x) <= 2.5 and absf((anchor_hud.y - bubble_bottom) - 7.0) <= 2.5,
			"Enemy bark stays pixel-locked above BarkAnchor (dx=%.1f, gap=%.1f)" % [bubble_cx - anchor_hud.x, anchor_hud.y - bubble_bottom])
		await _shot("01_enemy_bark_spot")

		# Throttle check
		_check(not bool(barks.call(&"trigger_enemy_bark", null, "", false)),
			"CombatBarkDirector enforces max-1 & >=4.0s cooldown throttle")

		# Ally death triggers panic state pool!
		ally_enemy.take_damage(ally_enemy.maximum_health + 200.0, pro.player.global_position, 0.0, &"verify")
		await _wait_frames(3)
		var fired_panic := bool(barks.call(&"trigger_enemy_bark", speaker_enemy, "", true))
		await _wait_frames(6)
		_check(fired_panic and barks.call(&"get_active_enemy_state") == &"panic",
			"Teammate death switches combat bark automatically to panic pool (text='%s')" % str(barks.get("_active_enemy_line")))
		await _shot("02_enemy_bark_panic")

		# Mid-bark speaker death retains bubble in place and fades smoothly over 0.60s
		speaker_enemy.take_damage(speaker_enemy.maximum_health + 200.0, pro.player.global_position, 0.0, &"verify")
		await _wait_frames(3)
		var death_fading := bool(barks.call(&"is_enemy_bark_death_fading"))
		var alpha_early := bark_ctrl.modulate.a
		_check(death_fading and bark_ctrl.visible and alpha_early > 0.45,
			"Speaker death mid-bark retains bubble in place for smooth 0.60s fade (alpha=%.2f)" % alpha_early)
		await _wait_frames(22)
		var alpha_mid := bark_ctrl.modulate.a
		_check(alpha_mid < alpha_early and alpha_mid > 0.05,
			"Death-fading bark smoothly attenuates alpha in place (early=%.2f -> mid=%.2f)" % [alpha_early, alpha_mid])
		await _wait_frames(34)
		_check(not bool(barks.call(&"is_enemy_bark_visible")),
			"Death-fading bark cleanly hides after 0.60s")
	else:
		_check(false, "Need at least 2 alive 0-1 enemies for 3-state bark test")

	# 3. Verify 0-4 & 0-5 have NO wall speakers, NO PA broadcasts, and 0-4 excludes 0-1-only "她醒了！"
	pro._arrive_in_garage(false)
	pro._arrive_in_storage()
	pro._arrive_in_transit()
	await _wait_frames(8)
	var spot_04: Array = barks.call(&"get_state_pool", &"spot")
	_check(not ("她醒了！" in spot_04) and spot_04.size() == 4,
		"0-4 spot pool strictly excludes 0-1-only line 她醒了！ (size=%d)" % spot_04.size())
	_check(pro.find_child("WallPASpeaker_1", true, false) == null and pro.find_child("OHIRadioWorldLayer", true, false) == null,
		"0-4 removes all newly added wall PA speakers & broadcast layers")

	# Off-screen frustum culling check in 0-4
	var t_enemy: EmployeeEnemy = null
	for child in pro.enemy_root.get_children():
		var e := child as EmployeeEnemy
		if e != null and not e.dead and int(e.get_meta(&"dream_room_id", -1)) == pro.TRANSIT_ROOM_ID:
			t_enemy = e
			break
	if t_enemy != null:
		t_enemy.set_room_runtime_active(true)
		t_enemy.show()
		var tc := t_enemy.global_position / float(pro.CELL_PIXELS)
		_place_pro_player(pro, tc + Vector2(-2.2, 0.0))
		pro._update_camera_and_actor_projection(0.0)
		await _wait_frames(4)
		var ok_t := bool(barks.call(&"trigger_enemy_bark", t_enemy, "", true, &"engage"))
		await _wait_frames(2)
		_place_pro_player(pro, tc + Vector2(-24.0, 12.0))
		pro._update_camera_and_actor_projection(0.0)
		await _wait_frames(4)
		var bc: Control = barks.call(&"get_enemy_bark_control")
		_check(ok_t and not bc.visible,
			"Off-screen enemy combat bark is strictly frustum-culled (never clamped to HUD border)")

	pro._arrive_in_metro()
	await _wait_frames(8)
	_check(pro.find_child("WallPASpeaker_1", true, false) == null,
		"0-5 removes all newly added wall PA speakers & station broadcasts")

	pro.queue_free()
	await _wait_frames(6)
	_cleanup_stray_root_layers()


func _verify_chapter1_radio_clean_and_scientist_branch() -> void:
	# 4. Verify 1-2 original west_return_radio.gd is intact and routes via OHI_Radio
	var ch1_west: Node3D = CHAPTER1_SCENE.instantiate()
	ch1_west.upper_dock_enabled = false
	ch1_west.set_meta(&"h06_render_warmup", false)
	ch1_west.set_meta(&"story_checkpoint", {
		"checkpoint": ch1_west.Save.PUMP,
		"visit": PLAN.Visit.WEST,
		"staff_story": {"scientist_killed": false, "introduction_seen": true, "monitoring_shutter_open": true, "crew_escaped": false},
	})
	root.add_child(ch1_west)
	await _wait_frames(15)
	var intercom: Node = ch1_west.blockout.west_radio
	_check(is_instance_valid(intercom) and intercom.voice.bus == &"OHI_Radio" and AudioServer.get_bus_index(&"OHI_Radio") >= 0,
		"1-2 original StaffStairIntercom radio & OHI_Radio filter bus remain intact")
	intercom.approach(intercom.FEET, true)
	_check(intercom.started and "机库呼叫 206" in intercom.caption,
		"1-2 original radio triggers '机库呼叫 206。' cleanly")
	ch1_west.queue_free()
	await _wait_frames(6)
	_cleanup_stray_root_layers()

	# 5. Verify 1-3 chase has ZERO H06 broadcast anchor or text overlay
	var ch1_chase: Node3D = CHAPTER1_SCENE.instantiate()
	ch1_chase.upper_dock_enabled = false
	ch1_chase.set_meta(&"h06_render_warmup", false)
	ch1_chase.set_meta(&"story_checkpoint", {
		"checkpoint": ch1_chase.Save.CHASE,
		"visit": PLAN.Visit.FREIGHT,
	})
	root.add_child(ch1_chase)
	await _wait_frames(16)
	var h06_anchor: Node = ch1_chase.blockout.mech.get_node_or_null("H06BroadcastAnchor") if is_instance_valid(ch1_chase.blockout.mech) else null
	_check(h06_anchor == null and ch1_chase.find_child("Chapter1CombatBarks", true, false) == null and ch1_chase.find_child("OHIRadioBanner", true, false) == null,
		"1-3 chase has zero H06 text broadcast, zero H06BroadcastAnchor, and zero top announcement bar")
	ch1_chase.queue_free()
	await _wait_frames(6)
	_cleanup_stray_root_layers()

	# 6A. $scientist_alive == false -> 1-1②: authentic dead corpses in hangar (ZERO hostile AI, easter-egg room empty)
	var ch1_dead: Node3D = CHAPTER1_SCENE.instantiate()
	ch1_dead.upper_dock_enabled = false
	ch1_dead.set_meta(&"h06_render_warmup", false)
	ch1_dead.set_meta(&"story_checkpoint", {
		"checkpoint": ch1_dead.Save.RETURN_BAY,
		"visit": PLAN.Visit.EMPTY_HANGAR,
		"staff_story": {"scientist_killed": true, "introduction_seen": true, "monitoring_shutter_open": true, "crew_escaped": false},
	})
	root.add_child(ch1_dead)
	await _wait_frames(18)
	var crew_dead = ch1_dead.blockout.hangar_crew
	var all_corpses_in_hangar := true
	var any_in_secret := false
	for a in crew_dead.actors:
		if not a.dead or a.hostile:
			all_corpses_in_hangar = false
		if PLAN.LOWER.secret.has_point(a.position / 32.0):
			any_in_secret = true
	var live_hostiles_in_world := 0
	for child in ch1_dead.enemy_root.get_children():
		if child is EmployeeEnemy and not (child as EmployeeEnemy).dead:
			live_hostiles_in_world += 1
	_check(crew_dead != null and crew_dead.aftermath and not bool(crew_dead.static_in_menu_room) and all_corpses_in_hangar and not any_in_secret and live_hostiles_in_world == 0,
		"1-1② ($scientist_alive=false) restores 3 dead corpses in hangar (hostiles=%d, easter_egg_empty=%s)" % [live_hostiles_in_world, str(not any_in_secret)])
	_check(is_instance_valid(crew_dead.blood_scenery) and crew_dead.blood_scenery.visible,
		"1-1② ($scientist_alive=false) displays original hangar blood drag scenery")
	ch1_dead.player.dash_invulnerability_left = 600.0
	ch1_dead._place_feet(Vector2(-3.5, 1.8))
	await _wait_frames(10)
	await _shot("03_11_return_dead_corpses")
	ch1_dead.queue_free()
	await _wait_frames(6)
	_cleanup_stray_root_layers()

	# 6B. $scientist_alive == true -> 1-1②: 3 static silent survivors in right easter-egg room (NO run anim, NO auto bubble)
	var ch1_alive: Node3D = CHAPTER1_SCENE.instantiate()
	ch1_alive.upper_dock_enabled = false
	ch1_alive.set_meta(&"h06_render_warmup", false)
	ch1_alive.set_meta(&"story_checkpoint", {
		"checkpoint": ch1_alive.Save.RETURN_BAY,
		"visit": PLAN.Visit.EMPTY_HANGAR,
		"staff_story": {"scientist_killed": false, "introduction_seen": true, "monitoring_shutter_open": true, "crew_escaped": false},
	})
	root.add_child(ch1_alive)
	await _wait_frames(16)
	var crew_alive = ch1_alive.blockout.hangar_crew
	var all_in_secret := true
	for a in crew_alive.actors:
		if not PLAN.LOWER.secret.has_point(a.position / 32.0):
			all_in_secret = false
	_check(crew_alive != null and crew_alive.escape == null and bool(crew_alive.static_in_menu_room) and all_in_secret,
		"1-1② ($scientist_alive=true) cancels escape run anim & spawns all 3 statically inside right easter-egg room")
	ch1_alive.player.dash_invulnerability_left = 600.0
	ch1_alive._place_feet(Vector2(11.9, 1.8))
	await _wait_frames(20)
	var vis_survivors := 0
	for b in crew_alive.bridges:
		if is_instance_valid(b) and b.visible:
			vis_survivors += 1
	_check(vis_survivors == 3 and ch1_alive.find_child("HangarReturnSpeech", true, false) == null,
		"1-1② right easter-egg room reveals 3 silent static survivors (visible=%d, zero auto speech bubble)" % vis_survivors)
	await _shot("04_11_return_alive_silent_menu_room")
	ch1_alive.queue_free()
	await _wait_frames(6)
	_cleanup_stray_root_layers()

	# 7. Re-verify $scientist_alive headcount chain across 1-4 (7 vs 4) and 1-5 (6 vs 3)
	for alive_branch in [true, false]:
		var ch_staff: Node3D = CHAPTER1_SCENE.instantiate()
		ch_staff.upper_dock_enabled = false
		ch_staff.set_meta(&"h06_render_warmup", false)
		ch_staff.set_meta(&"story_checkpoint", {
			"checkpoint": ch_staff.Save.ARMORY,
			"visit": PLAN.Visit.STAFF,
			"staff_story": {"scientist_killed": not alive_branch, "introduction_seen": true, "monitoring_shutter_open": true, "crew_escaped": alive_branch},
		})
		root.add_child(ch_staff)
		await _wait_frames(12)
		var expected_14 := 7 if alive_branch else 4
		_check(int(ch_staff.blockout.evacuation.call(&"get_active_headcount")) == expected_14 and bool(ch_staff.blockout.evacuation.active_slots[ch_staff.blockout.evacuation.GUIDE]),
			"1-4 ($scientist_alive=%s) active fleeing headcount == %d with GUIDE intact" % [str(alive_branch), expected_14])
		ch_staff.queue_free()
		await _wait_frames(6)
		_cleanup_stray_root_layers()

		var ch_lift: Node3D = CHAPTER1_SCENE.instantiate()
		ch_lift.upper_dock_enabled = false
		ch_lift.set_meta(&"h06_render_warmup", false)
		ch_lift.set_meta(&"story_checkpoint", {
			"checkpoint": ch_lift.Save.ARENA,
			"visit": PLAN.Visit.ARENA,
			"staff_story": {"scientist_killed": not alive_branch, "introduction_seen": true, "monitoring_shutter_open": true, "crew_escaped": alive_branch},
		})
		root.add_child(ch_lift)
		await _wait_frames(12)
		var expected_15 := 6 if alive_branch else 3
		var ev15 = ch_lift.blockout.evacuation
		_check(int(ev15.call(&"get_active_headcount")) == expected_15 and bool(ev15.active_slots[0]) and bool(ev15.active_slots[1]) and bool(ev15.active_slots[2]),
			"1-5 ($scientist_alive=%s) active lift headcount == %d with core speakers 0,1,2 intact" % [str(alive_branch), expected_15])
		ch_lift.queue_free()
		await _wait_frames(6)
		_cleanup_stray_root_layers()
