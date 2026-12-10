extends SceneTree

## Standalone GPU Forward+ verification & screenshot capture for Prologue 0-7, 0-8, and 0-9 story performances.

const DINER_SCENE := preload("res://scenes/preview/rooftop_diner.tscn")
const TAXI_SCENE := preload("res://scenes/preview/prologue_08_taxi.tscn")
const GARAGE_SCENE := preload("res://scenes/levels/prologue/level_09/GarageReturn.tscn")
const ACTOR_SCRIPT := preload("res://scripts/story/pixel_actor_performance.gd")
const SHEET_ACTOR := preload("res://scripts/story/sheet_actor_3d.gd")
const TAXI_DRIVER := preload("res://scripts/preview/prologue_08_taxi/taxi_driver.gd")
const EXPRESSIONS := preload("res://scripts/entities/player_expression_effect.gd")

var _out := ""
var _checks := 0
var _failures := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--artifact-dir="):
			_out = arg.trim_prefix("--artifact-dir=").replace("\\", "/").simplify_path()
	if _out.is_empty():
		printerr("Pass --artifact-dir=<path>")
		quit(2)
		return
	var settings := root.get_node_or_null("SettingsManager")
	if settings != null:
		AudioServer.set_bus_mute(0, true)
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: ", label)
	else:
		print("PASS: ", label)
	return ok


func _wait_frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait_for(cond: Callable, label: String, max_frames: int = 900) -> bool:
	for i in max_frames:
		if cond.call():
			return _check(true, label)
		await process_frame
	return _check(false, label + " [TIMEOUT]")


func _shot(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await _wait_frames(3)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var ok := img != null and not img.is_empty() and img.save_png(_out.path_join(label + ".png")) == OK
	_check(ok, "Captured GPU frame " + label)


func _click_mouse(pos: Vector2 = Vector2(320.0, 180.0)) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pos
	down.global_position = pos
	Input.parse_input_event(down)
	await _wait_frames(3)
	var up := down.duplicate() as InputEventMouseButton
	up.pressed = false
	Input.parse_input_event(up)
	await _wait_frames(2)


func _move_mouse(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	Input.parse_input_event(motion)
	await _wait_frames(3)


func _press_key(key: Key) -> void:
	var down := InputEventKey.new()
	down.keycode = key
	down.physical_keycode = key
	down.pressed = true
	Input.parse_input_event(down)
	await _wait_frames(3)
	var up := down.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await _wait_frames(2)


func _advance_until(dlg: Node, target_id: StringName, label: String) -> bool:
	for step in 80:
		if not is_instance_valid(dlg) or not dlg.is_active():
			return _check(false, label + " (dialogue ended early)")
		if dlg.current_line_id() == target_id:
			return _check(true, label)
		if dlg.has_pending_choices():
			dlg.select_choice(0)
		else:
			await _press_key(KEY_SPACE)
		await _wait_frames(4)
	return _check(false, label + " [exceeded steps, current=" + str(dlg.current_line_id()) + "]")


func _finish_dialogue(dlg: Node, label: String) -> bool:
	for step in 80:
		if not is_instance_valid(dlg) or not dlg.is_active():
			return _check(true, label)
		if dlg.has_pending_choices():
			dlg.select_choice(0)
		else:
			await _press_key(KEY_SPACE)
		await _wait_frames(4)
	return _check(false, label + " [dialogue stayed active: " + str(dlg.current_line_id()) + "]")


func _run() -> void:
	print("STORY_VERIFY renderer=", RenderingServer.get_current_rendering_method(), " driver=", RenderingServer.get_current_rendering_driver_name())
	_verify_both_protagonist_expressions()
	await _verify_07_diner()
	await _verify_08_taxi()
	await _verify_09_garage()
	print("STORY_VERIFY summary checks=", _checks, " failures=", _failures)
	quit(1 if _failures > 0 else 0)


func _verify_both_protagonist_expressions() -> void:
	for p1_row in EXPRESSIONS.MAIN_EFFECT_ROWS.size():
		_check(EXPRESSIONS.face_texture_for(p1_row, false) != null, "P1 expression row %d loads face from dream_chr_32x32.png" % p1_row)
	for p2_row in EXPRESSIONS.TWINTAIL_EFFECT_ROWS.size():
		_check(EXPRESSIONS.face_texture_for(p2_row, true) != null, "P2 expression row %d loads face from dream_chr2_32x32.png" % p2_row)
	_check(EXPRESSIONS.resolve_row(&"happy", true) == EXPRESSIONS.TwintailExpression.HAPPY, "P2 symbolic 'happy' resolves to HAPPY")
	_check(EXPRESSIONS.resolve_row(&"sparkle", true) == EXPRESSIONS.TwintailExpression.SPARKLE, "P2 symbolic 'sparkle' resolves to SPARKLE")
	_check(EXPRESSIONS.resolve_row(&"shocked", false) == EXPRESSIONS.MainExpression.STARTLED, "P1 symbolic 'shocked' maps to MainExpression.STARTLED")
	_check(EXPRESSIONS.resolve_row(&"angry", false) == EXPRESSIONS.MainExpression.ANGRY, "P1 symbolic 'angry' maps to MainExpression.ANGRY")
	for fx_key in [&"happy", &"gloom", &"angry", &"sparkle", &"fierce", &"sigh"]:
		_check(EXPRESSIONS.resolve_fx_row(fx_key) >= 0, "Shared FX key '%s' resolves valid row in 效果.png" % fx_key)


func _verify_07_diner() -> void:
	var diner := DINER_SCENE.instantiate() as Node3D
	diner.story_mode = true
	root.add_child(diner)
	await _wait_frames(12)

	var cutscene: Node = diner.get_story_cutscene()
	_check(is_instance_valid(cutscene) and cutscene.is_blocking_controls(), "0-7 immediately locks controls at bar counter")
	var dlg: CanvasLayer = cutscene.get_dialogue()
	_check(dlg != null and dlg.is_active(), "0-7 bar dialogue auto-starts immediately")
	_check(dlg.find_child("ControlHint", true, false) == null, "0-7 removes bottom-left input hint")
	_check(dlg.find_child("SpeakerTag", true, false) == null, "0-7 removes bubble speaker tag")
	var cam_07: Camera3D = diner.get("camera") as Camera3D
	var top_bar := dlg.find_child("LetterboxTop", true, false) as ColorRect
	var bot_bar := dlg.find_child("LetterboxBottom", true, false) as ColorRect
	_check(await _wait_for(func(): return cam_07 != null and cam_07.fov < 28.5 and top_bar != null and top_bar.size.y >= 64.0 and bot_bar != null and bot_bar.size.y >= 64.0, "0-7 reaches CrimsonPandemic 1.4x+ zoom and >=64px letterbox bars", 180), "0-7 bold letterbox & zoom settled")
	_check(cam_07 != null and cam_07.position.distance_to(Vector3(0.0, 19.5, 11.25)) < 0.05 and absf(cam_07.rotation.y) < 0.01, "0-7 keeps exact normal indoor gameplay camera angle")
	_check(dlg.is_letterbox_active() and top_bar.visible and bot_bar.visible, "0-7 displays bold CrimsonPandemic letterbox bars")

	# Verify single-foot stomping: PlantedBoot stays grounded while StompBoot lifts cleanly
	var planted_boot := diner.find_child("PlantedBoot", true, false) as Node3D
	var stomp_boot := diner.find_child("StompBoot", true, false) as Node3D
	_check(planted_boot != null and stomp_boot != null, "0-7 BarManager boots split into PlantedBoot and StompBoot")
	var planted_y0 := planted_boot.position.y if planted_boot != null else 0.0
	var max_stomp_lift := [0.0]
	var stomp_base_y := 4.5 / 32.0
	_check(await _wait_for(func():
		var dy := stomp_boot.position.y - stomp_base_y
		max_stomp_lift[0] = maxf(max_stomp_lift[0], dy)
		return dy > 0.025 and absf(planted_boot.position.y - planted_y0) < 0.001
	, "0-7 BarManager stomps ONLY one boot while other boot stays planted", 120), "0-7 single-foot stomp verified")
	# Verify opening expressions & effects on P2 (HAPPY + FX_0) before clicking!
	var actor_07: Node2D = diner.get("actor") as Node2D
	var bar_mgr: Node3D = diner.find_child("BarManager", true, false) as Node3D
	_check(actor_07.expression_effect != null and actor_07.expression_effect.expression_row == EXPRESSIONS.TwintailExpression.HAPPY and actor_07.expression_effect.visible, "0-7 opening activates P2 HAPPY expression + animated 效果.png chevrons")
	await _shot("07_bar_opening")

	# Verify moving the mouse does NOT rotate Protagonist 2 during 0-7 dialogue
	var facing_before := int(actor_07.get("character_facing_index"))
	await _move_mouse(Vector2(620.0, 40.0))
	await _move_mouse(Vector2(20.0, 320.0))
	var facing_after := int(actor_07.get("character_facing_index"))
	_check(facing_before == facing_after and actor_07.get_meta(&"aim_direction_override") == Vector2.DOWN, "0-7 moving mouse does NOT rotate character during cutscene")

	# Verify non-choice line stays put without auto-advancing, then advances on mouse click!
	await _wait_frames(30)
	_check(dlg.current_line_id() == &"start", "0-7 line without choices waits calmly instead of auto-skipping")
	await _click_mouse()
	if dlg.current_line_id() == &"start":
		await _click_mouse()
	_check(dlg.current_line_id() == &"p2_story_b", "0-7 clicking mouse left button advances to next sentence")
	var mgr_listen_state: Dictionary = bar_mgr.call(&"get_expression_state")
	_check(actor_07.expression_effect.expression_row == EXPRESSIONS.TwintailExpression.SPARKLE and int(mgr_listen_state["fx_row"]) == EXPRESSIONS.FxRow.GLOOM and bool(mgr_listen_state["fx_visible"]), "0-7 displays P2 SPARKLE simultaneously with BarManager gloom ||| FX")

	await _advance_until(dlg, &"p2_chat_choice", "0-7 reaches 1-2 choice beat")
	_check(await _wait_for(func(): return dlg.has_pending_choices(), "0-7 displays 1-2 choices at counter", 180), "0-7 choices ready")
	_check(actor_07.expression_effect.expression_row == EXPRESSIONS.TwintailExpression.TEARY and actor_07.expression_effect.visible, "0-7 choice beat shows P2 TEARY plea + white sigh FX")
	await _shot("07_bar_choices")

	await _press_key(KEY_1)
	await _wait_frames(6)
	_check(dlg.current_line_id() == &"branch_rag", "0-7 pressing KEY_1 selects branch 1")
	await _advance_until(dlg, &"branch_rag_reply", "0-7 advances to BarManager angry snap beat")
	await _wait_frames(14)
	var mgr_angry_state: Dictionary = bar_mgr.call(&"get_expression_state")
	_check(int(mgr_angry_state["fx_row"]) == EXPRESSIONS.FxRow.ANGRY and bool(mgr_angry_state["fx_visible"]) and actor_07.expression_effect.expression_row == EXPRESSIONS.TwintailExpression.SHOCKED, "0-7 BarManager displays 💢 anger FX while P2 reacts with SHOCKED face")
	await _shot("07_mgr_angry")

	await _advance_until(dlg, &"phone_rings", "0-7 advances via Space to phone ring beat")
	await _wait_frames(22)
	var phone_wave := diner.find_child("PhoneRingWave", true, false) as Node3D
	_check(cam_07.fov < 22.8, "0-7 tightens CrimsonPandemic accent zoom (~1.75x+) at phone ring beat")
	_check(actor_07.expression_effect.expression_row == EXPRESSIONS.TwintailExpression.SHOCKED and actor_07.expression_effect.visible and phone_wave != null, "0-7 phone ring combines P2 SHOCKED + red alert FX + PhoneRingWave")
	await _shot("07_phone_ring")

	for _i in 36:
		if not cutscene.is_blocking_controls():
			break
		if dlg.is_active():
			if dlg.has_pending_choices():
				dlg.select_choice(0)
			else:
				await _press_key(KEY_SPACE)
		await _wait_frames(6)

	_check(await _wait_for(func(): return not cutscene.is_blocking_controls(), "0-7 unlocks controls after 0.8s letterbox release", 300), "0-7 gameplay resumed")
	_check(not dlg.is_letterbox_active() and not top_bar.visible and not bot_bar.visible, "0-7 hides letterbox bars after dialogue unlocks")
	_check(cam_07 != null and absf(cam_07.fov - 35.0) < 0.25, "0-7 restores normal room camera FOV (35.0) after dialogue")
	_check(actor_07.expression_effect.expression_row == -1 and not bool(bar_mgr.call(&"get_expression_state")["fx_visible"]), "0-7 resets P2 and BarManager dialogue expressions after unlock")
	await _wait_frames(18)
	await _shot("07_unlocked_after_bar")

	# Verify post-cutscene E banter at bar counter: E hint visible, unlocked movement, 1 -> 2 -> ...
	_check(cutscene.is_player_near_bar(), "0-7 player stands in bar interaction zone after unlock")
	var bar_hint := cutscene.get("_bar_hint") as CanvasItem
	_check(bar_hint != null and bar_hint.visible, "0-7 shows [E] hint at bar counter when near BarManager")
	await _press_key(KEY_E)
	await _wait_frames(16)
	var bark := cutscene.get_bark_bubble() as Control
	var lbl1 := bark.get("dialogue_label") as Label
	var bark1_state: Dictionary = bar_mgr.call(&"get_expression_state")
	_check(bark != null and bark.visible and cutscene.get_bar_talk_count() == 1 and lbl1 != null and "别烦了" in lbl1.text, "0-7 first E banter shows impatient reply without locking movement")
	_check(int(bark1_state["fx_row"]) == EXPRESSIONS.FxRow.ANGRY and bool(bark1_state["fx_visible"]), "0-7 post-E stage 1 attaches 💢 FX above BarManager")
	_check(not dlg.is_letterbox_active() and not cutscene.is_blocking_controls(), "0-7 post-cutscene E banter keeps player unlocked without letterbox")
	await _shot("07_post_e_1")

	await _press_key(KEY_E)
	await _wait_frames(8)
	_check(cutscene.get_bar_talk_count() == 2, "0-7 second E banter advances escalation stage 2")
	await _press_key(KEY_E)
	await _wait_frames(16)
	var lbl3 := bark.get("dialogue_label") as Label
	var bark3_state: Dictionary = bar_mgr.call(&"get_expression_state")
	_check(bark.visible and cutscene.get_bar_talk_count() == 3 and lbl3 != null and lbl3.text == "……", "0-7 repeated E banter settles into silent ellipsis '……'")
	_check(int(bark3_state["face"]) == 2 and int(bark3_state["fx_row"]) == EXPRESSIONS.FxRow.SIGH and bool(bark3_state["fx_visible"]), "0-7 post-E stage 3 displays closed eyes + sigh wisps FX")
	await _shot("07_post_e_3_dots")

	diner.queue_free()
	await _wait_frames(6)


func _verify_08_taxi() -> void:
	var taxi := TAXI_SCENE.instantiate() as Node3D
	taxi.story_mode = true
	root.add_child(taxi)
	await _wait_frames(14)

	var director: Node = taxi.get_story_director()
	_check(is_instance_valid(director), "0-8 mounts TaxiStoryDirector in story_mode")
	var dlg: CanvasLayer = director.get_dialogue()
	_check(dlg.find_child("ControlHint", true, false) == null and dlg.find_child("SpeakerTag", true, false) == null, "0-8 removes bottom-left input hint and bubble speaker tags")

	# Verify no boarding/alighting exchange occurs and waiting actors remain hidden
	_check(taxi.boarding.exchange == null and not taxi.boarding.ramp.visible, "0-8 skips station boarding/alighting and ramp completely")
	var waiting_hidden := true
	for w in taxi.boarding.waiting:
		if is_instance_valid(w) and w.visible:
			waiting_hidden = false
	_check(waiting_hidden, "0-8 hides platform waiting actors cleanly")

	# Verify Leg 0 starts immediately in continuous flight with Rider 1 (Tourist.png) seated spaciously
	_check(await _wait_for(func(): return dlg != null and dlg.is_active(), "0-8 starts Leg 0 tourist conversation immediately mid-flight", 120), "0-8 Leg 0 started")
	var min_speed := [float(taxi.forward_speed)]
	var max_lat := [0.0]
	var max_roll := [0.0]
	var r0: Node3D = director.get_seated_rider()
	_check(is_instance_valid(r0) and r0 is SHEET_ACTOR and r0.visible and r0.get_parent() == taxi.art and int(r0.get("sheet_kind")) == SHEET_ACTOR.SheetKind.TOURIST, "0-8 Leg 0 Rider1 uses Tourist.png sprite seated in front passenger seat")
	var torso: Sprite3D = taxi.driver.torso
	_check(is_equal_approx(torso.pixel_size, TAXI_DRIVER.PIXEL_SIZE) and torso.global_basis.get_scale().is_equal_approx(Vector3.ONE), "0-8 driver retains the original player sprite size")
	_check(is_instance_valid(r0) and r0 is SHEET_ACTOR and is_equal_approx((r0 as SHEET_ACTOR).torso.pixel_size, SHEET_ACTOR.PIXEL_SIZE), "0-8 Tourist passenger renders at native 32px/m sprite scale")
	_check(taxi.art.model.scale.is_equal_approx(Vector3.ONE), "0-8 keeps the original taxi model dimensions")
	var driver_foot := taxi.art.model.find_child("Driver_Foot_Anchor", true, false) as Node3D
	var passenger_foot := taxi.art.model.find_child("Passenger_Foot_Anchor", true, false) as Node3D
	var driver_center: Vector3 = taxi.art.to_local(driver_foot.global_position)
	var passenger_center: Vector3 = taxi.art.to_local(passenger_foot.global_position)
	_check(is_instance_valid(r0) and absf(taxi.driver.seat_hip.x - driver_center.x) < 0.03
		and absf(r0.position.x - passenger_center.x) < 0.03,
		"0-8 the driver and passenger stay centered on their own seats")

	# Sample motion during Leg 0 gentle weaving + verify passenger expression FX
	for _sample in 36:
		await _wait_frames(2)
		min_speed[0] = minf(min_speed[0], float(taxi.forward_speed))
		max_lat[0] = maxf(max_lat[0], absf(float(taxi.lateral_speed)))
		max_roll[0] = maxf(max_roll[0], absf(taxi.art.rotation.z) + absf(taxi.art.rotation.y))
	var cab_snap_0: Dictionary = director.call(&"get_expression_snapshot")
	_check(bool(cab_snap_0["rider_fx_visible"]), "0-8 Leg 0 shows Tourist expression + 效果.png sparkles inside cab")
	await _shot("08_leg0_tourist")

	# Advance to P2 line in Leg 0 to inspect P2 HAPPY/SPARKLE expression in cab
	await _advance_until(dlg, &"p2_tour_2", "0-8 Leg 0 reaches P2 excited landmark pointing beat")
	await _wait_frames(14)
	var cab_snap_p2_0: Dictionary = director.call(&"get_expression_snapshot")
	_check(int(cab_snap_p2_0["driver"]["expr_row"]) == EXPRESSIONS.TwintailExpression.SPARKLE and bool(cab_snap_p2_0["driver"]["fx_visible"]), "0-8 Leg 0 displays P2 SPARKLE expression + 效果.png FX inside cab")
	await _shot("08_leg0_p2_sparkle")

	# Play through expanded Leg 0 dialogue (pick Choice 1 corner stunt to test panic + photo flash!)
	await _advance_until(dlg, &"p2_bank_1", "0-8 Leg 0 reaches scenic turn choice")
	_check(await _wait_for(func(): return dlg.has_pending_choices(), "0-8 Leg 0 choice opens", 180), "0-8 Leg 0 choice opens")
	await _press_key(KEY_1)
	await _advance_until(dlg, &"t_gasp", "0-8 Leg 0 hits seatbelt panic reaction")
	await _wait_frames(10)
	var panic_snap: Dictionary = director.call(&"get_expression_snapshot")
	_check(int(panic_snap["rider_fx_row"]) == EXPRESSIONS.FxRow.FIERCE and int(panic_snap["driver"]["expr_row"]) == EXPRESSIONS.TwintailExpression.HAPPY, "0-8 Tourist panics with red FX while P2 beams HAPPY")
	await _advance_until(dlg, &"t_end", "0-8 Leg 0 finishes multi-turn tourist banter")
	await _finish_dialogue(dlg, "0-8 Leg 0 dialogue wraps cleanly")

	# Continuous flight shutter transition to Leg 1 (ENGINEER) - never stops in air!
	_check(await _wait_for(func():
		min_speed[0] = minf(min_speed[0], float(taxi.forward_speed))
		max_lat[0] = maxf(max_lat[0], absf(float(taxi.lateral_speed)))
		return dlg.is_active() and is_instance_valid(director.get_seated_rider()) and int(director.get_seated_rider().get("skin")) == ACTOR_SCRIPT.Costume.ENGINEER
	, "0-8 cuts cleanly without stopping mid-air to Leg 1 worker", 300), "0-8 Leg 1 started cleanly")
	_check(taxi.boarding.exchange == null and taxi.taxi.get_slide_collision_count() == 0, "0-8 Leg 0-1 keeps zero boarding stops and zero wall collisions")
	await _wait_frames(22)
	await _advance_until(dlg, &"p2_w2", "0-8 Leg 1 reaches P2 sympathetic beat")
	await _wait_frames(12)
	var worker_snap: Dictionary = director.call(&"get_expression_snapshot")
	_check(int(worker_snap["driver"]["expr_row"]) == EXPRESSIONS.TwintailExpression.TEARY and bool(worker_snap["driver"]["fx_visible"]), "0-8 Leg 1 displays P2 TEARY empathy expression + sigh FX")
	await _shot("08_leg1_worker")

	await _advance_until(dlg, &"p2_cheer", "0-8 Leg 1 reaches worker morale choice")
	_check(await _wait_for(func(): return dlg.has_pending_choices(), "0-8 Leg 1 choice opens", 180), "0-8 Leg 1 choice opens")
	await _press_key(KEY_1)
	await _advance_until(dlg, &"p2_shrug", "0-8 Leg 1 completes overworked employee exchange")
	await _finish_dialogue(dlg, "0-8 Leg 1 dialogue wraps cleanly")

	# Continuous flight shutter transition to Leg 2 (Employee_men_32x32.png matching 0-9 employee)
	_check(await _wait_for(func():
		min_speed[0] = minf(min_speed[0], float(taxi.forward_speed))
		max_lat[0] = maxf(max_lat[0], absf(float(taxi.lateral_speed)))
		var r2: Node3D = director.get_seated_rider()
		return dlg.is_active() and is_instance_valid(r2) and r2 is SHEET_ACTOR and int(r2.get("sheet_kind")) == SHEET_ACTOR.SheetKind.EMPLOYEE_MEN
	, "0-8 cuts cleanly without stopping mid-air to Leg 2 B2 employee (Employee_men_32x32.png)", 300), "0-8 Leg 2 started cleanly")
	_check(taxi.taxi.get_slide_collision_count() == 0, "0-8 Leg 1-2 highway flight had zero wall collisions")
	await _wait_frames(22)
	await _advance_until(dlg, &"p2_b2_surprise", "0-8 Leg 2 reaches P2 B2 shock beat")
	await _wait_frames(12)
	var emp_snap: Dictionary = director.call(&"get_expression_snapshot")
	_check(int(emp_snap["driver"]["expr_row"]) == EXPRESSIONS.TwintailExpression.SHOCKED and int(emp_snap["driver"]["fx_row"]) == EXPRESSIONS.FxRow.FIERCE, "0-8 Leg 2 shows P2 SHOCKED + red alert FX at B2 destination")
	await _shot("08_leg2_employee")

	await _advance_until(dlg, &"p2_probe", "0-8 Leg 2 reaches B2 probing choice")
	_check(await _wait_for(func(): return dlg.has_pending_choices(), "0-8 Leg 2 choice opens", 180), "0-8 Leg 2 choice opens")
	await _press_key(KEY_1)
	await _advance_until(dlg, &"p2_rei_react", "0-8 Leg 2 hits P2 SPEECHLESS reaction")
	await _wait_frames(12)
	var speechless_snap: Dictionary = director.call(&"get_expression_snapshot")
	_check(int(speechless_snap["driver"]["expr_row"]) == EXPRESSIONS.TwintailExpression.SPEECHLESS and int(speechless_snap["driver"]["fx_row"]) == EXPRESSIONS.FxRow.GLOOM, "0-8 Leg 2 shows P2 SPEECHLESS side-glare + ||| gloom lines")
	await _advance_until(dlg, &"p2_boost", "0-8 Leg 2 finishes urgent B2 dive dialogue")
	await _wait_frames(10)
	await _shot("08_leg2_p2_boost")

	var finished := [false]
	taxi.story_completed.connect(func(): finished[0] = true)
	await _finish_dialogue(dlg, "0-8 Leg 2 dialogue wraps cleanly")
	_check(await _wait_for(func():
		if not finished[0]:
			min_speed[0] = minf(min_speed[0], float(taxi.forward_speed))
		return finished[0]
	, "0-8 completes at high-speed dive and emits story_completed without braking mid-air", 400), "0-8 completes seamlessly")
	_check(min_speed[0] >= 12.0, "0-8 taxi NEVER stops in mid-air (min_speed=%.2f >= 12.0)" % min_speed[0])
	_check(max_lat[0] >= 0.45 and max_roll[0] >= 0.03, "0-8 taxi performs gentle turns and banking (max_lat=%.2f, pose_tilt=%.3f)" % [max_lat[0], max_roll[0]])

	taxi.queue_free()
	await _wait_frames(6)


func _employee_waist_is_over_feet(employee: SHEET_ACTOR) -> bool:
	if not is_instance_valid(employee):
		return false
	var torso: Sprite3D = employee.torso
	var pixels := torso.texture.get_image()
	var waist_row := pixels.get_used_rect().end.y - 3
	var first := pixels.get_width()
	var last := -1
	for x in pixels.get_width():
		if pixels.get_pixel(x, waist_row).a > 0.5:
			first = mini(first, x)
			last = x
	if last < first:
		return false
	var waist_x := (first + last + 1 - pixels.get_width()) * 0.5 * torso.pixel_size
	if torso.flip_h:
		waist_x = -waist_x
	var foot_centre := (employee.left_foot.position.x + employee.right_foot.position.x) * 0.5
	return absf(torso.position.x + waist_x - foot_centre) <= torso.pixel_size * 0.25


func _employee_frame_error(employee: SHEET_ACTOR, camera: Camera3D) -> float:
	var torso := employee.torso
	var top := torso.position.y + torso.texture.get_height() * torso.pixel_size * 0.5
	var body_centre := employee.card.to_global(Vector3(0.0, top * 0.5, 0.0))
	var view := camera.get_viewport().get_visible_rect()
	var camera_error := camera.unproject_position(body_centre) - view.get_center()
	return (camera_error / view.size).length()


func _verify_09_garage() -> void:
	var garage := GARAGE_SCENE.instantiate() as Node3D
	garage.story_mode = true
	root.add_child(garage)
	await _wait_frames(10)

	var director: Node = garage.get_node_or_null("GarageStoryDirector")
	_check(is_instance_valid(director), "0-9 mounts GarageStoryDirector")
	var pickup_node := garage.get_node_or_null("Pickup") as Node3D
	var cab_09 := garage.get_node_or_null("Cab") as Node3D
	var cam_09 := garage.get_node_or_null("Camera") as Camera3D
	_check(bool(garage.get("_inside")) and (pickup_node == null or not pickup_node.visible), "0-9 skips redundant harbor boarding and enters B2 garage directly")
	_check(cab_09 != null and bool(cab_09.get("employee_seated")), "0-9 opens with 3rd passenger already seated inside cab")
	var emp_09: Node3D = cab_09.get("employee") as Node3D
	_check(emp_09 is SHEET_ACTOR and int(emp_09.get("sheet_kind")) == SHEET_ACTOR.SheetKind.EMPLOYEE_MEN, "0-9 co-pilot uses Employee_men_32x32.png sprite")

	# Verify formal 0-2 top-down camera angle (high Y >= 14.5, pitch ~ -60 deg, yaw ~ 0)
	_check(cam_09 != null and cam_09.global_position.y >= 14.5 and absf(rad_to_deg(cam_09.rotation.x) + 60.0) < 3.0 and absf(rad_to_deg(cam_09.rotation.y)) < 2.0,
		"0-9 uses formal 0-2 top-down camera (y=%.2f pitch=%.1f yaw=%.1f)" % [cam_09.global_position.y, rad_to_deg(cam_09.rotation.x), rad_to_deg(cam_09.rotation.y)])

	# Verify native pixel blood (blood_lit_ground_carrier.gdshader) and fallen Employee_men_32x32 guard
	var blood_main := garage.find_child("PixelBloodPoolMain", true, false) as Sprite3D
	var blood_mat := blood_main.material_override as ShaderMaterial if blood_main != null else null
	_check(blood_main != null and blood_mat != null and blood_mat.shader != null and "blood_lit_ground_carrier" in blood_mat.shader.resource_path,
		"0-9 uses native game pixel blood shader (blood_lit_ground_carrier.gdshader)")
	var fallen_09 := garage.find_child("FallenGarageGuard", true, false) as Node3D
	_check(fallen_09 is SHEET_ACTOR and int(fallen_09.get("sheet_kind")) == SHEET_ACTOR.SheetKind.EMPLOYEE_MEN and StringName(fallen_09.get("action")) == &"rest",
		"0-9 fallen guard uses Employee_men_32x32.png resting corpse pose")

	# Capture shutter lifting + taxi charge, then peak Akira 90-deg entry drift whip!
	await _wait_frames(32)
	await _shot("09_shutter_entry")
	await _wait_frames(32)
	await _shot("09_entry_drift_whip")
	await _wait_frames(30)
	await _shot("09_direct_garage_entry")

	# Wait for natural cocked drift-park (~102 deg, slightly offset from rigid 90 deg) + co-pilot door open
	_check(await _wait_for(func():
		var deg := rad_to_deg(cab_09.rotation.y)
		return deg >= 96.0 and deg <= 108.0 and float(cab_09.call(&"get_passenger_door_fraction")) > 0.5
	, "0-9 cab drifts into natural cocked stop (~102 deg, left door facing shutter) and opens passenger gullwing", 360), "0-9 natural drift-parked (%.1f deg) and passenger door opened" % rad_to_deg(cab_09.rotation.y))
	_check(float(garage.call(&"get_shutter_fraction")) >= 0.98, "0-9 rolling shutter stays open after drift entry")
	await _wait_frames(18)
	await _shot("09_emp_disembark")

	var dlg: CanvasLayer = director.get_dialogue()
	_check(dlg.find_child("ControlHint", true, false) == null and dlg.find_child("SpeakerTag", true, false) == null, "0-9 removes bottom-left input hint and bubble speaker tags")

	_check(await _wait_for(func(): return dlg != null and dlg.is_active(), "0-9 cab enters garage, employee disembarks smoothly, briefing dialogue begins", 1200), "0-9 briefing began")
	_check(StringName(emp_09.get("action")) == &"wait" and emp_09.global_position.distance_to(Vector3(5.35, 0.012, 10.45)) < 0.08,
		"0-9 co-pilot cleanly stops walking into 'wait' pose upon arriving at briefing spot")

	# Sample parked hover-bobbing oscillation AND verify dialogue camera zoom-in
	var hover_min := 999.0
	var hover_max := -999.0
	for _h in range(55):
		await _wait_frames(2)
		var hy := float(cab_09.call(&"get_hover_offset_y"))
		hover_min = minf(hover_min, hy)
		hover_max = maxf(hover_max, hy)
	_check((hover_max - hover_min) >= 0.06, "0-9 parked cab performs clear vertical hover-bobbing (span=%.3fm)" % (hover_max - hover_min))
	_check(cam_09.fov <= 28.5 and cam_09.global_position.y >= 14.5, "0-9 dialogue zooms in cleanly while preserving formal top-down angle (fov=%.1f)" % cam_09.fov)
	_check(float(garage.call(&"get_shutter_fraction")) >= 0.98, "0-9 rolling shutter remains open during dialogue")
	await _shot("09_aftermath_briefing")

	# Advance to P2 sneak-out beat: verify left gullwing open + P2 SPEECHLESS/SIGH expression!
	await _advance_until(dlg, &"p2_step_out", "0-9 triggers P2 animated left-door exit")
	await _wait_frames(22)
	var snap_step: Dictionary = director.call(&"get_expression_snapshot")
	_check(float(cab_09.call(&"get_driver_door_fraction")) >= 0.5, "0-9 opens left (shutter-facing) gullwing for P2 exit")
	_check(int(snap_step["p2_expr_row"]) == EXPRESSIONS.TwintailExpression.SPEECHLESS and int(snap_step["p2_fx_row"]) == EXPRESSIONS.FxRow.SIGH,
		"0-9 P2 displays SPEECHLESS expression + sigh FX when stepping out")
	await _shot("09_p2_step_out")

	await _advance_until(dlg, &"p2_notice_glint", "0-9 P2 sneaks around cab nose toward glinting phone")
	var p2_walk_node: Node2D = director.get("_p2_actor") as Node2D
	var p2_max_vel := 0.0
	var p2_max_cycles := 0.0
	var p2_saw_walk_action := false
	for _ws in range(16):
		await _wait_frames(2)
		if p2_walk_node != null:
			p2_max_vel = maxf(p2_max_vel, (p2_walk_node.get("velocity") as Vector2).length())
			var wrp: Variant = p2_walk_node.get("walk_run_pose")
			if wrp != null:
				p2_max_cycles = maxf(p2_max_cycles, float(wrp.get("cycles")))
				var act := StringName(wrp.get("action"))
				if act == &"walk" or act == &"run":
					p2_saw_walk_action = true
		if _ws == 6:
			await _shot("09_p2_mid_walk")
	_check(p2_max_vel >= 30.0 and p2_saw_walk_action and p2_max_cycles >= 0.15,
		"0-9 walking P2 runs real DreamPlayer walk stride animation (max_vel=%.1f cycles=%.2f)" % [p2_max_vel, p2_max_cycles])
	var snap_glint: Dictionary = director.call(&"get_expression_snapshot")
	_check(int(snap_glint["p2_expr_row"]) == EXPRESSIONS.TwintailExpression.SPARKLE and int(snap_glint["p2_fx_row"]) == EXPRESSIONS.FxRow.SPARKLE,
		"0-9 P2 displays SPARKLE expression + sparkle FX when noticing glinting phone")
	await _shot("09_p2_spots_phone")

	await _advance_until(dlg, &"p2_recognize_rei", "0-9 P2 bends to pick up phone and inspects Rei wallpaper & cow charm")
	await _wait_frames(10)
	await _shot("09_p2_pickup")
	await _wait_frames(26)
	var snap_rei: Dictionary = director.call(&"get_expression_snapshot")
	_check(bool(snap_rei["phone_held"]) and int(snap_rei["p2_expr_row"]) == EXPRESSIONS.TwintailExpression.SHOCKED and int(snap_rei["p2_fx_row"]) == EXPRESSIONS.FxRow.FIERCE,
		"0-9 P2 performs pickup lift animation and shows SHOCKED + red alert FX recognizing Rei's phone")
	var p2_09: Node2D = director.get("_p2_actor") as Node2D
	var f09_before := int(p2_09.get("character_facing_index")) if p2_09 != null else -1
	await _move_mouse(Vector2(15.0, 20.0))
	await _move_mouse(Vector2(615.0, 340.0))
	var f09_after := int(p2_09.get("character_facing_index")) if p2_09 != null else -1
	_check(p2_09 != null and f09_before == f09_after and p2_09.get_meta(&"aim_direction_override") == Vector2.DOWN, "0-9 moving mouse does NOT rotate walking Protagonist 2")
	_check(director.is_phone_card_visible(), "0-9 Rei wallpaper & cow charm inspect card displayed")
	_check(cam_09.fov <= 24.5, "0-9 phone discovery tightens dialogue zoom further (fov=%.1f)" % cam_09.fov)
	_check(await _wait_for(func(): return dlg.has_pending_choices(), "0-9 phone discovery choice opens", 180), "0-9 discovery choice ready")
	await _shot("09_rei_phone_card")

	# Pick choice 1 and verify camera tracks P2 continuously while sprinting back around cab!
	await _press_key(KEY_1)
	await _advance_until(dlg, &"p2_pocket_silent", "0-9 P2 pockets phone and sprints back to cab")
	await _wait_frames(22)
	var p2_ret_pos: Vector3 = director.get("_p2_world_pos")
	var cam_focus_xz := Vector2(cam_09.global_position.x, cam_09.global_position.z - 9.0)
	var track_dist := cam_focus_xz.distance_to(Vector2(p2_ret_pos.x, p2_ret_pos.z))
	_check(bool(director.call(&"is_tracking_p2_camera")) and track_dist < 1.85,
		"0-9 camera actively tracks P2 returning to cab (dist=%.2fm)" % track_dist)
	await _shot("09_p2_return_track")

	await _advance_until(dlg, &"emp_rushes_back", "0-9 Employee rushes back while P2 smoothly reboards")
	await _wait_frames(54)
	await _shot("09_emp_back_window")

	await _advance_until(dlg, &"p2_sorry_urgent", "0-9 P2 drops calm line before drift escape")
	await _wait_frames(18)
	var snap_urgent: Dictionary = director.call(&"get_expression_snapshot")
	_check(int(snap_urgent["p2_expr_row"]) == EXPRESSIONS.TwintailExpression.FIERCE, "0-9 P2 shows FIERCE expression in driver seat on '抱歉，有点急事。'")
	await _shot("09_sorry_urgent")

	var done := [false]
	var employee := emp_09 as SHEET_ACTOR
	var step_origin := employee.global_position
	garage.story_completed.connect(func(): done[0] = true)
	await _finish_dialogue(dlg, "0-9 P2 finishes line and triggers drift escape")
	if await _wait_for(func(): return bool(director.get("_peel_launch_burst")), "0-9 taxi reaches its launch cue", 100):
		_check(employee.action == &"run" and employee.global_position.x > cab_09.global_position.x + 1.4,
			"0-9 employee starts running at the launch cue, beside the cab")
		var visible_step := func() -> bool:
			return (employee.global_position.z < step_origin.z - 0.12
				and maxf(employee.left_foot.position.y, employee.right_foot.position.y) > SHEET_ACTOR.STAND_FOOT_Y + 0.03)
		if await _wait_for(visible_step, "0-9 chase step lifts a foot and advances during the launch", 24):
			await _shot("09_cab_peel_out")
			var foot_planted := func() -> bool:
				return employee.action == &"wait" and employee.global_position.z < step_origin.z - 0.55
			if await _wait_for(foot_planted, "0-9 employee lands and stops after one half-step", 30):
				_check(bool(director.get("_peel_out_active")) and cab_09.position.z > 0.0,
					"0-9 employee has stopped while the cab is still inside")
	await _shot("09_cab_shutter_blast")
	_check(cab_09.rotation.y > PI * 0.70 and cab_09.position.z < 6.2,
		"0-9 exit drifts left toward open rolling shutter (yaw=%.1f deg z=%.2f)" % [rad_to_deg(cab_09.rotation.y), cab_09.position.z])
	if await _wait_for(func(): return dlg.current_line_id() == &"employee_after_exit", "0-9 employee speaks after the cab leaves", 240):
		_check(not done[0] and cab_09.position.z < -2.0 and dlg.is_letterbox_active(),
			"0-9 holds the scene and letterbox after the cab clears the shutter")
		_check(employee.action == &"wait" and employee.global_position.z < step_origin.z - 0.55,
			"0-9 camera returns to the employee at the end of the chase step")
		_check(_employee_frame_error(employee, cam_09) < 0.007, "0-9 first line starts with the employee centred")
		_check(_employee_waist_is_over_feet(emp_09 as SHEET_ACTOR), "0-9 back-facing waist aligns with planted feet")
		if await _wait_for(func(): return dlg.current_line_id() == &"employee_order_ride", "0-9 employee addresses the cleaning crew", 240):
			_check(not done[0], "0-9 waits for the employee's last line before completing")
			_check(_employee_frame_error(employee, cam_09) < 0.007, "0-9 framing stays centred when the employee turns")
			_check(_employee_waist_is_over_feet(emp_09 as SHEET_ACTOR), "0-9 turning to the crew keeps the waist over the feet")
	await _wait_for(func(): return done[0], "0-9 completes after the employee's final line", 300)
	_check(cab_09.position.z < -2.0 and float(garage.call(&"get_shutter_fraction")) >= 0.98,
		"0-9 cab exits cleanly through still-open rolling shutter (final_z=%.2f)" % cab_09.position.z)

	garage.queue_free()
	await _wait_frames(6)
