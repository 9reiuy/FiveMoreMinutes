extends SceneTree

const OVERLAY := preload("res://scripts/story/prologue_story_dialogue.gd")
const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
const IMPULSE := preload("res://scripts/story/story_camera_impulse.gd")
const PROFILE := preload("res://resources/story/story_playback.tres")
const MARKUP := preload("res://scripts/ui/dialogue/dialogue_rich_markup.gd")
const OPENING := preload("res://scenes/ui/opening.tscn")
const RESULTS := preload("res://scenes/ui/results.tscn")
const CONFIRMATION := preload("res://scenes/ui/confirmation_dialog.tscn")
const DOCK := preload("res://scenes/levels/chapter_01/Chapter17UpperDock.tscn")

var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", label)


func _test_command_batch(overlay: PrologueStoryDialogue) -> void:
	var old_path := overlay.yarn_path
	overlay.yarn_path = "res://tests/fixtures/yarn_cue_batch.yarn"
	var calls: Array[String] = []
	var stage_actions := {
		&"first": func(): calls.append("first"),
		&"last": func(): calls.append("last " + str(YARN.get_var("batch_test"))),
	}
	YARN.set_var("batch_test", "untouched")
	overlay.play_yarn(&"Batch", null, {}, {}, stage_actions)
	check(calls == ["first", "last applied"] and overlay.current_line_id() == &"original",
		"an uninterrupted cue batch runs stage actions and variable writes in order")

	calls.clear()
	YARN.set_var("batch_test", "untouched")
	stage_actions[&"first"] = func():
		calls.append("replace")
		overlay.start_script({&"replacement": {"text": "New line", "voice": &"none"}}, &"replacement")
	overlay.play_yarn(&"Batch", null, {}, {}, stage_actions)
	check(overlay.current_line_id() == &"replacement" and calls == ["replace"] and YARN.get_var("batch_test") == "untouched",
		"a replacement cancels the remaining stage actions and set commands of the old line")

	calls.clear()
	stage_actions[&"first"] = func():
		calls.append("stop")
		overlay.stop_sequence()
	overlay.play_yarn(&"Batch", null, {}, {}, stage_actions)
	check(not overlay.is_active() and calls == ["stop"] and YARN.get_var("batch_test") == "untouched",
		"an explicit stop cancels the remainder of its cue batch")
	calls.clear()
	overlay.play_yarn(&"FinishBatch", null, {}, {}, stage_actions)
	overlay.fast_forward_or_advance()
	overlay.fast_forward_or_advance()
	check(not overlay.is_active() and calls == ["stop"] and YARN.get_var("batch_test") == "untouched",
		"an interrupted Yarn on_finish stops before subsequent branch effects")
	calls.clear()
	overlay.play_yarn(&"ChoiceBatch", null, {}, {}, stage_actions)
	overlay.fast_forward_or_advance()
	check(overlay.select_choice(0) and not overlay.is_active() and calls == ["stop"] and YARN.get_var("batch_test") == "untouched",
		"a command-only choice branch respects the same cancellation boundary")
	YARN.variables.erase("batch_test")
	overlay.yarn_path = old_path


func _run() -> void:
	_verify_chapter_text()
	_verify_dock_captions()
	var overlay := OVERLAY.attach_to(root, &"StoryPlaybackTest")
	check(OVERLAY.attach_to(root, &"StoryPlaybackTest") == overlay, "reattaching reuses the same HUD")
	# This sequence exercises cancellation and choices in one frame. Skip the audible confirm.
	overlay.playback = PROFILE.duplicate()
	overlay.playback.confirm_voice = &"none"
	var calls: Array[String] = []
	var actions := {
		&"stomp_loop": func(value: float): calls.append("loop %.2f" % value),
		&"stomp": func(): calls.append("stomp"),
		&"shot": func(x: float, z: float, fov: float, zoom: float, focus: float):
			calls.append("shot %.2f %.2f %.1f %.1f %.1f" % [x, z, fov, zoom, focus]),
		&"shake": func(amp: float, duration: float): calls.append("shake %.2f %.2f" % [amp, duration]),
	}
	check(overlay.play_yarn(&"Prologue_07_Diner", null, {}, {}, actions), "real diner node plays from Yarn")
	check(calls == ["loop 0.56", "stomp", "shot 0.45 0.22 24.5 2.8 3.0"], "authored actions run in order with typed arguments")
	var diner := YARN.compile_node(overlay.yarn_path, &"Prologue_07_Diner", YARN.dispatch_stage_cue.bind(actions, &"Diner"))
	calls.clear()
	diner.nodes[&"branch_soup_reply"].on_start.call()
	check(calls == ["stomp", "loop 0.42", "shot -0.60 -0.42 21.0 5.2 4.4", "shake 0.05 0.20"], "alternate branch plays its own shot and impulse")

	var restart := func(): overlay.start_script({&"new": {"text": "Next", "voice": &"none"}}, &"new")
	var finished: Array[StringName] = []
	overlay.sequence_finished.connect(func(id: StringName): finished.append(id))
	overlay.start_script({&"old": {"text": "A", "voice": &"none", "on_finish": restart}}, &"old")
	overlay.fast_forward_or_advance()
	overlay.fast_forward_or_advance()
	check(overlay.current_line_id() == &"new" and finished.is_empty(), "old completion cannot close a replacement sequence")
	overlay.fast_forward_or_advance()
	overlay.fast_forward_or_advance()
	check(not overlay.is_active() and finished == [&"new"], "only the replacement emits completion")
	overlay.start_script({&"old": {"text": "A", "choices": [{"text": "B", "on_pick": restart}]}}, &"old")
	overlay.fast_forward_or_advance()
	check(overlay.select_choice(0) and overlay.current_line_id() == &"new", "choice callback can start a new sequence")
	_test_command_batch(overlay)
	overlay.free()

	var settings := root.get_node("SettingsManager")
	var previous_shake: bool = settings.get_setting(&"screen_shake_enabled", true)
	settings.values["screen_shake_enabled"] = true
	var impulse := IMPULSE.new(Vector2(95, 78), Vector3.RIGHT, Vector3.BACK)
	impulse.play(0.065, 0.24)
	impulse.advance(0.12)
	var expected := Vector3(sin(0.12 * 95.0), 0.0, cos(0.12 * 78.0)) * 0.065 * 0.25
	check(impulse.offset().is_equal_approx(expected) and impulse.offset().is_equal_approx(expected), "repeat sampling never advances the shake clock")
	settings.values["screen_shake_enabled"] = false
	check(impulse.offset() == Vector3.ZERO, "disabling screen shake takes effect during an active story impulse")
	settings.values["screen_shake_enabled"] = previous_shake
	impulse.advance(1.0)
	check(impulse.offset() == Vector3.ZERO, "impulse expires cleanly")

	var opening := OPENING.instantiate()
	opening.ending_mode = true
	opening.setup_paragraphs(["Intro"])
	root.add_child(opening)
	var results := RESULTS.instantiate()
	root.add_child(results)
	# Exercise a batch configuration change on both real screens and the story overlay's resource.
	var shared_profile := PROFILE
	var original_scale: float = shared_profile.text_speed_scale
	shared_profile.text_speed_scale = 2.0
	check(is_equal_approx(PROFILE.line_cps({"cps": 26}), 52.0), "Yarn honors an authored speed at the new global pace")
	check(is_equal_approx(MARKUP.total_typing_duration(MARKUP.parse("abcd"), 10), 0.2), "world captions share the same pace")
	for view in [opening, results]:
		view.set_process(false)
		view.presentation_lines = [{"text": "abcd", "pre_delay": 0.2, "typewriter_speed": 0.1, "post_delay": 0.3, "blip": false}]
		view.paragraphs = ["abcd"]
		view.paragraph_index = 0
		view._apply_current_line()
		view._tick_paragraph(0.19)
		check(view.visible_characters == 0 and not view.line_ready, "%s waits its pre-delay" % view.name)
		view._tick_paragraph(0.02)
		view._tick_paragraph(0.11)
		check(view.visible_characters == 2, "%s reveals at the shared pace" % view.name)
		view._tick_paragraph(0.12)
		check(view.visible_characters == 4 and not view.line_ready, "%s preserves its authored hold" % view.name)
		view._tick_paragraph(0.31)
		check(view.line_ready, "%s accepts advance at end of hold" % view.name)
		view.presentation_lines = [{"text": "abcd", "pre_delay": 0.2, "typewriter_speed": 0.0, "blip": false}]
		view._apply_current_line()
		check(view.visible_characters == 0 and not view.line_ready, "%s delays an instant line" % view.name)
		view._tick_paragraph(0.21)
		check(view.visible_characters == 4 and view.line_ready, "%s reveals an instant line after its delay" % view.name)
	var confirmation := CONFIRMATION.instantiate()
	root.add_child(confirmation)
	confirmation.show()
	confirmation._begin_typewriter("OK", {"pre_delay": 0.2, "typewriter_speed": 0.0, "blip": false})
	check(not confirmation.line_ready and confirmation.prompt_label.visible_characters == 0, "instant dialogue waits for its delay")
	confirmation._process(0.21)
	check(confirmation.line_ready and confirmation.prompt_label.visible_characters == -1, "delayed instant dialogue accepts input")
	confirmation.free()
	shared_profile.text_speed_scale = original_scale
	opening.free()
	results.free()
	await process_frame
	print("STORY_MODULES checks=", checks, " failures=", failures)
	quit(1 if failures else 0)


func _verify_chapter_text() -> void:
	var previous := YARN.variables.duplicate(true)
	var node := &"Chapter1_02_WestWing"
	YARN.set_var("scientist_alive", false)
	check(not YARN.get_line_text(YARN.CHAPTER_ONE, node, &"radio_reply_dead").is_empty(), "radio reads the dead-scientist branch")
	YARN.set_var("scientist_alive", true)
	check(YARN.get_line_text(YARN.CHAPTER_ONE, node, &"radio_reply_dead", "missing") == "missing", "a changed story variable invalidates the previous branch")
	check(not YARN.get_line_text(YARN.CHAPTER_ONE, node, &"radio_reply_alive").is_empty(), "radio reads the surviving scientist's answer")
	YARN.variables.clear()
	YARN.variables.merge(previous)
	YARN.clear_cache()


func _verify_dock_captions() -> void:
	var dock := DOCK.instantiate()
	root.add_child(dock)
	var rescue = dock.escape
	rescue.present(rescue.IDENTIFY)
	check(rescue._caption.visible and rescue._caption.text.contains("4092"), "1-7 identifies the player in the first timed caption")
	rescue.present(rescue.OPTIMIZE - 0.01)
	check(not rescue._caption.visible, "1-7 clears the caption during the authored gap")
	rescue.present(rescue.OPTIMIZE)
	check(rescue._caption.text.contains("优化"), "1-7 displays the second timed line")
	rescue.present(rescue.INVITE)
	check(rescue._caption.text.contains("上车"), "1-7 shows the driver's rescue line")
	rescue.reset()
	check(not rescue._caption.visible, "restarting the rescue clears its cached caption")
	dock.free()
