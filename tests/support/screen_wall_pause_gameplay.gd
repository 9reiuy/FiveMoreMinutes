extends RefCounted
## Stage the pause presentation inside the real application for automated checks.
const MAIN := "res://scenes/app/main.tscn"
const READING := preload("res://tests/support/operating_room_reading.gd")

static func start(tree: SceneTree) -> Node:
	var main: Node = load(MAIN).instantiate()
	tree.root.get_node("SettingsManager").suppress_music(main)
	tree.root.add_child(main)
	tree.current_scene = main
	for index in 16:
		await tree.process_frame
	main._start_new_game()
	var deadline := Time.get_ticks_msec() + 35000
	while Time.get_ticks_msec() < deadline:
		if not main.transition_running and is_instance_valid(main._supported_dream_world):
			return main
		READING.confirm_read_line(main.current_screen)
		await tree.process_frame
	main.queue_free()
	return null
