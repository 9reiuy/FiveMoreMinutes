extends SceneTree
## Exercise the formal prologue link into 0-2, both answers, and native attacks.

const PROLOGUE := preload("res://scenes/levels/prologue/Prologue.tscn")
const EVENT := preload("res://scripts/levels/prologue/level_01/maintenance_wounded_guard.gd")
const FEET_Y := 176.0

var display: Control
var world: Node3D
var player: CharacterBody2D
var guard: EmployeeEnemy
var event: EVENT
var output := ""
var film := false
var recording := false
var recording_tick := 0
var frame_number := 0
var shots := 0
var swings := 0
var defeats := 0
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func quiet() -> bool:
	if AudioServer.is_bus_mute(0) and AudioServer.get_driver_name() == "Dummy":
		return true
	AudioServer.set_bus_mute(0, true)
	quit(8)
	return false

func tick() -> void:
	await process_frame
	if not recording:
		return
	recording_tick += 1
	if recording_tick % 2 == 0:
		RenderingServer.force_draw(false)
		var frame := root.get_texture().get_image()
		var path := output.path_join("shot_%04d.jpg" % frame_number)
		if frame == null or frame.save_jpg(path, 0.96) != OK:
			check(false, "Could not read actual camera frame")
			quit(4)
		frame_number += 1

func frames(n: int) -> void:
	for i in n:
		await tick()

func wait_for(condition: Callable, budget: int = 380) -> bool:
	for i in budget:
		if condition.call():
			return true
		await tick()
	return condition.call()

func key(code: Key) -> void:
	var input := InputEventKey.new()
	input.keycode = code
	input.physical_keycode = code
	input.pressed = true
	root.push_input(input, true)
	await frames(2)
	input = input.duplicate()
	input.pressed = false
	root.push_input(input, true)
	await frames(2)

func click(button: Button) -> void:
	var center := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = center
	motion.global_position = center
	root.push_input(motion, true)
	await frames(2)
	var input := InputEventMouseButton.new()
	input.button_index = MOUSE_BUTTON_LEFT
	input.position = center
	input.global_position = center
	input.pressed = true
	root.push_input(input, true)
	await frames(2)
	input = input.duplicate()
	input.pressed = false
	root.push_input(input, true)
	await frames(2)

func save_still(name: String) -> void:
	if DisplayServer.get_name() == "headless" or output.is_empty():
		return
	RenderingServer.force_draw(false)
	check(root.get_texture().get_image().save_png(output.path_join(name + ".png")) == OK, name + " rendered")

func stage(weapon: String, rounds: int, gap: float, feet_y := FEET_Y) -> bool:
	display = PROLOGUE.instantiate()
	root.add_child(display)
	world = display.world
	await frames(8)
	if world.is_tutorial_active():
		world.skip_tutorial_to_maintenance()
	await frames(18)
	if not is_instance_valid(world.exit_guard):
		return false
	player = world.player
	guard = world.exit_guard
	event = world.wounded_guard_dialogue
	world._finish_opening_time()
	world.activate_room(2)
	for enemy: EmployeeEnemy in world.enemy_root.get_children():
		var room := int(enemy.get_meta(&"dream_room_id", -1))
		if room < 3 and enemy != guard and not enemy.dead:
			enemy.set_room_runtime_active(true)
			# Clear the existing encounter before recording the exit exchange.
			enemy.global_position = Vector2(19.0 + 2.0 * room, 5.5) * 32.0
			enemy.take_damage(enemy.current_health + 10.0, enemy.global_position - Vector2(10, 0), 1.0)
	player.global_position = Vector2(guard.global_position.x - gap, feet_y)
	player.reset_physics_interpolation()
	player.equip_weapon(weapon, world.config, {}, 0, rounds)
	player.set_attacking_enabled(true)
	player.movement_enabled = true
	player.set_dash_enabled(true)
	guard.global_position.y = FEET_Y
	guard.target = null
	guard.set_physics_process(false)
	guard.set_room_runtime_active(true)
	guard.set_physics_process(false)
	guard.set_player_vision_visible(true)
	for projectile in get_nodes_in_group(&"dream_projectiles"):
		projectile.queue_free()
	world._update_camera_and_actor_projection(0.0)
	await frames(36)
	check(event.guard == guard and guard.force_wounded_crawl_on_lethal, "Only the authored exit actor owns the encounter")
	check(world.enemy_wounded_crawl_chance == 0.0 and not world.opening_enemy.force_wounded_crawl_on_lethal,
		"Ordinary guards retain their original lethal path")
	defeats = 0
	shots = 0
	swings = 0
	player.confirmed_projectile_fired.connect(func(): shots += 1)
	player.weapon_fired.connect(func(_recoil):
		if not DreamGunAtlas.has_firearm(player.selected_weapon_id):
			swings += 1)
	guard.defeated.connect(func(_where, _legacy): defeats += 1)
	return true

func injure(reflected := false) -> void:
	if reflected:
		guard.defeat_by_parry(player.global_position)
	else:
		world.resolve_player_hit(guard, guard.current_health + 12.0, player.global_position, &"player_projectile_basic")

func is_line(index: int) -> bool:
	return event.beat == EVENT.Beat.TALK and event.line == index and event.choices.interactive

func shows_authored_line(label: RichTextLabel, index: int) -> bool:
	if not is_instance_valid(label) or not label.visible:
		return false
	var raw := EVENT.YARN.get_line_text(EVENT.YARN_PATH, EVENT.YARN_NODE, EVENT.YARN_IDS[index])
	var font_size := event.bubble.speech_style.font_size
	var parsed := EVENT.RICH_MARKUP.parse(raw, font_size)
	var plain := str(parsed.plain)
	return not plain.is_empty() and label.get_parsed_text() == plain and label.text == EVENT.RICH_MARKUP.build_bbcode_prefix(parsed, plain.length(), font_size)

func dialogue(reflected := false, linger_frames := 0, expect_walk_in := false) -> bool:
	var before := guard.global_position
	var player_before := player.global_position
	injure(reflected)
	check(guard.is_wounded_crawling() and event.is_active() and not guard.dead
		and guard.held_weapon_id.is_empty() and defeats == 0, "Lethal hit starts the registered fall, disarms, and defers defeat")
	check(not player.movement_enabled and not player.attacking_enabled and player.combat_dialogue_active
		and not guard.is_damage_runtime_active(), "Dialogue owns input and protects the branch from follow-up shots")
	if expect_walk_in:
		check(await wait_for(func(): return event.beat == EVENT.Beat.WALK_IN and player.scripted_locomotion_active),
			"A distant lethal hit starts a real walk into the scene")
		check(not event.choices.interactive and not event.bubble.visible and not world.dialogue_camera.is_dialogue_active(),
			"The player camera follows the walk before showing dialogue")
		if not film:
			await frames(15)
			await save_still("walk-in")
	if not await wait_for(is_line.bind(0)):
		check(false, "Plea never offered its choice")
		return false
	check(not player.scripted_locomotion_active and world.dialogue_camera.focus_mode == Dream3DDialogueCamera.FocusMode.CONVERSATION
		and player.global_position.distance_to(guard.hurtbox_collision.global_position) <= EVENT.CONVERSATION_RANGE + 10.0,
		"Rei settles beside the guard before the first choice")
	if expect_walk_in:
		check(player_before.distance_to(player.global_position) > 100.0, "Rei covers the distance without manual input")
	elif player_before.distance_to(before) < EVENT.CONVERSATION_RANGE - 10.0:
		check(player_before.is_equal_approx(player.global_position), "An already close player keeps their position")
	var styled := event.bubble.get_node_or_null(^"ShakingText") as RichTextLabel
	check(shows_authored_line(styled, 0) and event.buttons[0].text == "什么药" and not event.buttons[1].visible,
		"The plea renders its authored emphasis and offers 什么药")
	if not film:
		await save_still("plea")
		guard.take_damage(99.0, player.global_position, 1.0)
		guard.defeat_by_parry(player.global_position)
	await frames(linger_frames)
	if linger_frames > 0:
		check(not guard.dead and guard.wounded_crawl.age >= EmployeeEnemy.WOUNDED_CRAWL.DURATION
			and guard.global_position.distance_to(before) > 10.0 and defeats == 0,
			"Conversation remains readable beyond the crawl duration while the actor actually crawls")
	await frames(22)
	await click(event.buttons[0])
	if not await wait_for(is_line.bind(1)):
		check(false, "First choice did not advance via real mouse input")
		return false
	check(shows_authored_line(styled, 1) and event.buttons[0].text == "我为什么在这里",
		"The medicine answer renders its authored highlight and unlocks the next question")
	if not film:
		await save_still("medicine")
	await frames(35)
	await key(KEY_ENTER)
	if not await wait_for(func(): return event.line == 2):
		check(false, "Second question did not advance via keyboard")
		return false
	await frames(44)
	check(event.bubble._current_text == "公司安排的优化指标，我只是按命令行事"
		and not event.choices.visible, "First answer about the quota is visible without choices")
	if not await wait_for(is_line.bind(3)):
		check(false, "Final choices did not arrive (line %s, %.2fs, interactive %s)" % [event.line, event._age, event.choices.interactive])
		return false
	check(event.bubble._current_text == "明明一切进展顺利...结果你突然醒来了"
		and event.buttons[0].text == "杀死" and event.buttons[1].text == "不杀死"
		and event.navigation.get_active_index() == 1, "Both final choices are offered after the second answer")
	if not film:
		await save_still("decision")
	await frames(26)
	return true

func clear_scene() -> void:
	recording = false
	if is_instance_valid(display):
		display.free()
	await frames(5)

func run() -> void:
	if not quiet():
		return
	print("MAINTENANCE GUARD DIALOGUE pid=", OS.get_process_id(), " audio=", AudioServer.get_driver_name())
	root.get_node("SettingsManager").settings_loaded.connect(quiet)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--artifact-dir="):
			output = arg.trim_prefix("--artifact-dir=")
	film = output.get_file().begins_with("film")
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	create_timer(160.0, true, false, true).timeout.connect(func(): quit(7))

	if not await stage("basic", 4, 344.0):
		quit(2); return
	recording = film
	await frames(15)
	if not await dialogue(not film, 350 if not film else 0, true):
		quit(2); return
	await click(event.buttons[0])
	check(await wait_for(func(): return not event.is_active()), "Lethal choice ends after the equipped pistol acts")
	check(guard.dead and shots == 1 and defeats == 1 and player.get_weapon_loaded_rounds("basic") == 3,
		"One native bullet and one round spent, one defeat")
	check(player.movement_enabled and player.attacking_enabled and not player.combat_dialogue_active
		and not event.choices.visible, "Lethal choice restores gameplay and closes UI")
	check(await wait_for(func(): return world._exit_unlocked), "A defeated guard permits the normal 0-2 passage")
	await frames(39)
	var kill_frames := frame_number
	await clear_scene()

	if not await stage("basic", 4, 46.0):
		quit(2); return
	recording = film
	await frames(15)
	if not await dialogue():
		quit(2); return
	await click(event.buttons[1])
	check(not event.is_active() and event.spared and shots == 0 and defeats == 0 and guard.is_wounded_crawling()
		and player.movement_enabled and player.attacking_enabled, "Spare closes with a living, vulnerable guard and no attack")
	check(await wait_for(func(): return world._exit_unlocked), "The exit unlocks without requiring another hit")
	check(guard.is_wounded_crawling() and guard.is_damage_runtime_active(), "Spared guard is alive and damageable when exit opens")
	if film:
		await frames(50)
		await clear_scene()
		FileAccess.open(output.path_join("film.json"), FileAccess.WRITE).store_string(
			JSON.stringify({"frames": frame_number, "kill_frames": kill_frames, "failures": failures}))
	else:
		check(await wait_for(func(): return guard.dead, 600), "Existing crawl timeout resumes after the spared branch")
		check(shots == 0 and defeats == 1, "Natural expiration awards only one defeat")
		await clear_scene()
		if not await stage("lucille", -1, 114.0, 29.0):
			quit(2); return
		check(player.test_move(player.global_transform, guard.hurtbox_collision.global_position - player.global_position),
			"The north-side pump blocks a direct walk to the guard")
		if not await dialogue(false, 0, true):
			quit(2); return
		# Up + Enter select the lethal row with no simulated combat click.
		await key(KEY_UP)
		await key(KEY_ENTER)
		check(await wait_for(func(): return not event.is_active(), 430), "Native equipped melee swing concludes the encounter")
		check(guard.dead and swings == 1 and shots == 0 and defeats == 1 and player.movement_enabled,
			"One real melee contact resolves a guard initially outside melee reach")
		await clear_scene()
		if not await stage("", -1, 164.0):
			quit(2); return
		var obstruction := StaticBody2D.new()
		obstruction.position = player.global_position + Vector2(75.0, 0.0)
		obstruction.collision_layer = world.WORLD_WALL_LAYER
		var collider := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(12.0, 420.0)
		collider.shape = shape
		obstruction.add_child(collider)
		world.collision_root.add_child(obstruction)
		await frames(5)
		injure()
		check(await wait_for(func(): return event.beat == EVENT.Beat.WAIT_FOR_ROUTE), "A completely blocked corridor gives control back")
		check(player.movement_enabled and player.attacking_enabled and not player.combat_dialogue_active
			and guard.wounded_crawl_damage_locked and guard.wounded_crawl.hold_at_end and not guard.dead,
			"Rei can clear the route while the dialogue remains pending and the guard stays protected")
		obstruction.queue_free()
		check(await wait_for(func(): return event.beat == EVENT.Beat.WALK_IN and player.scripted_locomotion_active),
			"Clearing the obstruction resumes the original walk without a second hit")
		event.cancel()
		await frames(4)
		check(not event.is_active() and not player.combat_dialogue_active and not player.scripted_locomotion_active
			and player.movement_enabled and not event.choices.visible and not world.dialogue_camera.is_dialogue_active(),
			"Reset releases the walking actor, camera, controls and UI cleanly")
		await clear_scene()
	print("MAINTENANCE GUARD DIALOGUE checks=", checks, " failures=", failures)
	await frames(3)
	quit(0 if failures == 0 else 2)
