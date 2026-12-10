extends SceneTree
## Run both authored shots at normal speed and compare the actual labels with
## the syllables reaching the audio mixer before the private muted Master.

const ROOM := preload("res://scenes/story/Intro_OperatingRoom.tscn")
const BLIPS := preload("res://scripts/audio/dialogue_blips.gd")
const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
const MARKUP := preload("res://scripts/ui/dialogue/dialogue_rich_markup.gd")
const MONITOR := preload("res://sfx/story/operating_room/induction_roomtone.res")
const RELAY := preload("res://sfx/story/operating_room/induction_relay.res")
const SNAP := preload("res://sfx/story/operating_room/restraint_snap.res")
const BANKS := {
	&"or_a1": BLIPS.EMPLOYEE, &"or_b1": BLIPS.RECEPTIONIST, &"or_mon_1": BLIPS.TERMINAL,
	&"or_ng_1": BLIPS.EMPLOYEE, &"or_ng_2": BLIPS.RECEPTIONIST,
}

var room: Node
var blips: BLIPS
var source: AudioStreamPlayer3D
var audio_nodes: Array[Node] = []
var events := 0
var errors: Dictionary = {}
var voice_tap := AudioEffectCapture.new()
var monitor_tap := AudioEffectCapture.new()
var foley_tap := AudioEffectCapture.new()
var glyph := RegEx.create_from_string("[\\p{L}\\p{N}]")


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	if not ok and not errors.has(label):
		errors[label] = true
		printerr("FAIL ", label)
	return ok


func run() -> void:
	var cfg := ConfigFile.new()
	var private_root := ProjectSettings.globalize_path("res://.runtime").replace("\\", "/").simplify_path() + "/"
	var user_dir := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if not user_dir.begins_with(private_root) or cfg.load("user://game_settings.cfg") != OK \
			or cfg.get_value("audio", "master_volume", -1) != 0 \
			or root.get_node("SettingsManager").get_volume(&"master_volume") != 0 or not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0, true)
		printerr("A private muted profile must be prepared before starting the engine.")
		quit(2)
		return
	print("OR_BLIPS pid=", OS.get_process_id(), " audio=", AudioServer.get_driver_name(), " private=", user_dir)
	# Keep the dialogue on the real SFX chain. Meter the room and foley on
	# their own channels so neither can mask a missing syllable or its pan.
	var sfx_bus := AudioServer.get_bus_index(&"SFX")
	var effect_slot := AudioServer.get_bus_effect_count(sfx_bus)
	AudioServer.add_bus_effect(sfx_bus, voice_tap)
	for pair in [[&"OR Monitor QA", monitor_tap], [&"OR Foley QA", foley_tap]]:
		var index := AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(index, pair[0])
		AudioServer.set_bus_send(index, &"Master")
		AudioServer.add_bus_effect(index, pair[1])
	node_added.connect(watch_audio)
	root.get_node("SFXManager").sfx_played.connect(sound_event)
	await check_take(false)
	await check_take(true)
	root.get_node("SFXManager").sfx_played.disconnect(sound_event)
	await check_fast_reversal()
	await check_default_voice()
	AudioServer.remove_bus_effect(sfx_bus, effect_slot)
	AudioServer.remove_bus(AudioServer.get_bus_index(&"OR Foley QA"))
	AudioServer.remove_bus(AudioServer.get_bus_index(&"OR Monitor QA"))
	check(AudioServer.is_bus_mute(0), "Private Master is still muted at exit")
	print("OR_BLIPS result failures=", errors.size(), " exit=", int(not errors.is_empty()))
	quit(int(not errors.is_empty()))


func check_default_voice() -> void:
	var speaker := BLIPS.new()
	root.add_child(speaker)
	var ui_bus := AudioServer.get_bus_index(&"UI")
	check(speaker.spatial_output == null and speaker.bus == &"UI" and AudioServer.get_bus_send(ui_bus) == &"SFX", "Ordinary caption uses its default UI to SFX route")
	var capture := AudioEffectCapture.new()
	var slot := AudioServer.get_bus_effect_count(ui_bus)
	AudioServer.add_bus_effect(ui_bus, capture)
	speaker.begin_line(BLIPS.EMPLOYEE, "请稍等一下。", true)
	check(speaker.playing and speaker.stream == BLIPS.EMPLOYEE.get_stream(BLIPS.ORDER[0][0]), "Ordinary caption plays the existing employee sample")
	await create_timer(0.09).timeout
	var power := energy(capture)
	check(power.x > 0.0001 and power.is_equal_approx(Vector2(power.y, power.x)), "The default UI voice reaches both channels equally")
	speaker.begin_line(BLIPS.EMPLOYEE, "请稍等一下。", true)
	check(speaker.playing, "Ordinary caption is audible before interruption")
	speaker.clear_line()
	check(not speaker.playing and not speaker.has_line() and not speaker.is_processing(), "Clearing an ordinary caption immediately stops playback and its clock")
	await create_timer(0.12).timeout
	capture.clear_buffer()
	await create_timer(0.08).timeout
	var after := energy(capture)
	check(after.length() < 0.00001 and not speaker.playing, "The interrupted UI voice stays silent")
	print("OR_DEFAULT bus=", speaker.bus, " employee_power=", power, " after_clear=", after)
	AudioServer.remove_bus_effect(ui_bus, slot)
	speaker.free()


func watch_audio(node: Node) -> void:
	if is_instance_valid(room) and room.is_ancestor_of(node) and (node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D):
		audio_nodes.append(node)


func sound_event(event: StringName) -> void:
	if event == &"text_blip":
		check(false, "An extra text voice played in the operating room")
	if event != &"dialogue_blip":
		return
	events += 1
	var id: StringName = room.dialogue.active_line
	if not check(BANKS.has(id) and is_instance_valid(source), "Syllables only start during an active line"):
		return
	var bank: AudioStreamRandomizer = BANKS[id]
	var matches := false
	for i in bank.streams_count:
		matches = matches or bank.get_stream(i) == source.stream
	check(matches and source.playing, "%s plays a sample from the speaker's existing bank" % id)
	var right := id in [&"or_b1", &"or_ng_2"]
	var anchor: Node3D = room.get_node("DarkRight" if right else "DarkLeft")
	check(source.global_position.is_equal_approx(anchor.global_position), "%s uses its offscreen speaker anchor" % id)


func energy(tap: AudioEffectCapture) -> Vector2:
	var power := Vector2.ZERO
	var available := tap.get_frames_available()
	if available > 0:
		for sample in tap.get_buffer(available):
			power += sample * sample
	return power


func active_voices() -> int:
	var count := 0
	for player in audio_nodes:
		if is_instance_valid(player) and player != room._roomtone and player != room._foley and player.playing:
			count += 1
	return count


func display_text() -> String:
	var bubble: Control = room.dialogue.bubble
	var styled := bubble.get_node_or_null("ShakingText") as RichTextLabel
	if is_instance_valid(styled) and styled.is_visible_in_tree():
		return styled.get_parsed_text()
	return bubble.dialogue_label.text


func mouse(pressed: bool, button := MOUSE_BUTTON_LEFT, point := Vector2(12, 12)) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = point
	event.global_position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and button == MOUSE_BUTTON_LEFT else 0
	root.push_input(event, true)


func click(point := Vector2(12, 12)) -> void:
	mouse(true, MOUSE_BUTTON_LEFT, point)
	mouse(false, MOUSE_BUTTON_LEFT, point)


func check_blocked_clicks(id: StringName) -> void:
	# The opening inherited a held button. Repeating its press and releasing it cannot turn a page.
	mouse(true)
	mouse(false)
	mouse(true, MOUSE_BUTTON_RIGHT)
	mouse(false, MOUSE_BUTTON_RIGHT)
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	root.push_input(key, true)
	key.pressed = false
	root.push_input(key, true)
	check(room.dialogue.active_line == id, "Held entry click, release, keyboard and right click leave the first line intact")
	paused = true
	click()
	paused = false
	check(room.dialogue.active_line == id, "Clicks inside the pause menu cannot advance dialogue")
	var layer := CanvasLayer.new()
	layer.layer = 200
	root.add_child(layer)
	var overlay := Control.new()
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var captured := [0]
	overlay.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			captured[0] += 1
			overlay.accept_event())
	click()
	check(captured[0] == 2 and room.dialogue.active_line == id, "The visible GUI consumes both edges without turning a page")
	layer.free()


func check_take(reversal: bool) -> void:
	var ids := [&"or_ng_1", &"or_ng_2"] if reversal else [&"or_a1", &"or_b1", &"or_mon_1"]
	var title := &"Intro_OperatingRoom_Reversal" if reversal else &"Intro_OperatingRoom"
	var seen: Array[StringName] = []
	var lines := {}
	for id: StringName in ids:
		var markup := MARKUP.parse(YARN.get_line_text(YARN.REI_PROLOGUE, title, id), 14, false)
		lines[id] = {"text": markup.plain, "pauses": markup.pauses, "seen": "", "pulses": 0,
			"since": 0.0, "hold": 0.0, "ready_at": -1.0, "power": Vector2.ZERO}
	audio_nodes.clear()
	events = 0
	room = ROOM.instantiate()
	room.reversal = reversal
	root.add_child(room)
	mouse(true)
	blips = room.dialogue.get("_blips") as BLIPS
	source = blips.get("spatial_output") as AudioStreamPlayer3D if blips != null else null
	if not check(is_instance_valid(source), "The shared Dialogue Blips has a spatial player"):
		room.free()
		return
	check(source.bus == &"SFX" and room._roomtone.bus == &"SFX" and room._foley.bus == &"SFX", "All three scene sounds use SFX")
	check(room._roomtone.stream == MONITOR and MONITOR.loop and room._roomtone.playing, "The original monitor loop starts with the shot")
	room._roomtone.bus = &"OR Monitor QA"
	room._foley.bus = &"OR Foley QA"
	for tap in [voice_tap, monitor_tap, foley_tap]:
		tap.clear_buffer()
	var monitor_power := 0.0
	var foley_power := {}
	var confirmed: Array[StringName] = []
	var deadline := Time.get_ticks_msec() + 25000
	while not room._done and Time.get_ticks_msec() < deadline:
		await process_frame
		var voice_power := energy(voice_tap)
		monitor_power += energy(monitor_tap).length()
		var effect_power := energy(foley_tap).length()
		if room._foley.playing:
			check(room._foley.stream == (SNAP if reversal else RELAY), "%s plays its original foley resource" % title)
			var sound: String = room._foley.stream.resource_path.get_file()
			var key := "%s@%.2f" % [sound, room._foley.pitch_scale]
			foley_power[key] = float(foley_power.get(key, 0.0)) + effect_power
		var id: StringName = room.dialogue.active_line
		check(active_voices() <= 1 and not blips.playing, "A syllable has only one audible player")
		if id.is_empty():
			check(events == 0 and active_voices() == 0, "Cleared captions have no dialogue sounds")
		elif check(lines.has(id), "The expected Yarn branch owns every syllable"):
			var line: Dictionary = lines[id]
			var visible := display_text()
			var complete: bool = room.dialogue.is_line_complete()
			check(not room.dialogue.bubble.progress_bar_container.visible, "The player-paced caption has no countdown")
			check(room.dialogue.bubble.get_node("ContinueArrow").is_visible_in_tree() == complete,
				"The continue arrow only appears when the complete line can be confirmed")
			check(is_equal_approx(room.spotlight.light_energy, room.SPOT_ENERGY), "The chair stays lit through every unconfirmed line")
			if not seen.has(id):
				seen.append(id)
			var added := visible.substr(String(line.seen).length())
			check(visible.begins_with(line.seen) and String(line.text).begins_with(visible), "%s reveals Yarn text in order" % id)
			check(events <= 1 and (events == 0 or glyph.search(added) != null), "%s pulses only as a voiced glyph appears" % id)
			check(blips._visible == visible.length() and blips._text == line.text and not blips.is_processing(), "%s shares the displayed text clock" % id)
			if visible == line.seen and line.pauses.has(visible.length()):
				var hold := float(room._elapsed) - float(line.since)
				line.hold = maxf(line.hold, hold)
				if hold > 0.1:
					check(not source.playing and voice_power.length() < 0.00001, "%s is silent inside the authored pause" % id)
			elif visible != line.seen:
				# The old prefix stays on screen up to the frame that first presents
				# the next glyph, including the interval since the previous sample.
				if line.pauses.has(String(line.seen).length()):
					line.hold = maxf(line.hold, float(room._elapsed) - float(line.since))
				line.since = room._elapsed
			line.seen = visible
			line.pulses += events
			line.power += voice_power
			if complete and line.ready_at < 0.0:
				line.ready_at = room._elapsed
			if complete:
				# Hold the first line past the old end of each entire shot, and the final line beyond its possible fade.
				var ready_time := float(line.ready_at) + (1.7 if id == ids.back() else 0.14)
				if id == ids.front():
					ready_time = maxf(ready_time, 6.45 if reversal else 11.30)
				if room._elapsed >= ready_time:
					if id == ids.front():
						check_blocked_clicks(id)
					confirmed.append(id)
					print("OR_CONFIRM ", id, " shot_s=", snappedf(room._elapsed, 0.001),
						" full_line_wait_s=", snappedf(float(room._elapsed) - float(line.ready_at), 0.001))
					var caption: Control = room.dialogue.bubble
					# Click the bubble itself, including the rich-text terminal and alarm lines.
					click(caption.get_global_transform_with_canvas() * (caption.size * 0.5))
		events = 0
	check(room._done and seen == ids and confirmed == ids, "%s needs one confirmation for every fully typed line" % title)
	for id: StringName in ids:
		var line: Dictionary = lines[id]
		var power: Vector2 = line.power
		var skew := linear_to_db(sqrt(maxf(power.x, 1e-12) / maxf(power.y, 1e-12)))
		var right := id in [&"or_b1", &"or_ng_2"]
		check(line.pulses >= 2 and line.seen == line.text, "%s completes its text with multiple syllables" % id)
		check(power.length() > 0.001 and (skew < -0.5 if right else skew > 0.5), "%s reaches the correct stereo side" % id)
		for seconds: float in line.pauses.values():
			check(line.hold >= seconds - 0.06, "%s preserves the authored pause duration" % id)
		print("OR_LINE ", id, " pulses=", line.pulses, " left_minus_right_db=", snappedf(skew, 0.01),
			" pause_s=", snappedf(line.hold, 0.001), " text=", line.seen)
	check(monitor_power > 0.001 and not room._roomtone.playing, "The monitor reaches the mix and stops on scene exit")
	var expected := ["restraint_snap.res@1.04", "restraint_snap.res@0.87"] if reversal else ["induction_relay.res@1.00"]
	check(foley_power.keys() == expected, "%s keeps the original ordered foley cues and pitches" % title)
	for cue in expected:
		check(float(foley_power.get(cue, 0.0)) > 0.00001, "%s reaches the audio mixer" % cue)
	print("OR_FOLEY ", title, " monitor_power=", monitor_power, " cues=", foley_power)
	check(room.dialogue.active_line.is_empty() and not blips.has_line() and active_voices() == 0, "Finishing the shot clears dialogue")
	# A click during typing reveals all remaining glyphs without playing the skipped syllables.
	room.dialogue.show_line(ids[0])
	var before_skip := events
	mouse(true)
	check(room.dialogue.active_line == ids[0] and room.dialogue.is_line_complete()
		and display_text() == lines[ids[0]].text and not source.playing and events == before_skip,
		"First click silently reveals the rest of the current sentence")
	mouse(true)
	mouse(false)
	check(room.dialogue.active_line == ids[0], "Holding and releasing the reveal click cannot confirm that line")
	click()
	check(room.dialogue.active_line == ids[1] and not room.dialogue.is_line_complete(), "A fresh click starts exactly one new line")
	# Interrupt a live syllable as well as testing the normal end-of-shot clear.
	room.dialogue.show_line(ids[0])
	var start := Time.get_ticks_msec()
	while not source.playing and Time.get_ticks_msec() - start < 600:
		await process_frame
	check(source.playing, "The interruption begins during a live syllable")
	room.dialogue.clear()
	check(not source.playing and not blips.has_line(), "Clearing a line stops its live spatial player immediately")
	events = 0
	await create_timer(0.22).timeout
	check(events == 0 and not source.playing and not room.dialogue.bubble.visible, "An interrupted caption stays silent")
	room.free()
	await process_frame


func check_fast_reversal() -> void:
	room = ROOM.instantiate()
	room.reversal = true
	root.add_child(room)
	var finishes := [0]
	room.finished.connect(func() -> void: finishes[0] += 1)
	var deadline := Time.get_ticks_msec() + 4000
	while room.dialogue.active_line.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	for id: StringName in [&"or_ng_1", &"or_ng_2"]:
		click()
		check(room.dialogue.active_line == id and room.dialogue.is_line_complete(),
			"%s can be revealed immediately without turning another page" % id)
		click()
	check(not room._done and room.dialogue.active_line.is_empty() and room._elapsed < room.STANDING_TIME,
		"Fast confirmation lets Rei finish her existing step down")
	var confirmed_at: float = room._elapsed
	while not room._done and Time.get_ticks_msec() < deadline:
		await process_frame
	check(finishes[0] == 1 and room._elapsed >= room.STANDING_TIME, "Fast reversal finishes once after Rei reaches the floor")
	print("OR_FAST_REVERSAL confirmed_s=", snappedf(confirmed_at, .001), " finished_s=", snappedf(room._elapsed, .001))
	room.free()
	await process_frame
