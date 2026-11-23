extends "res://scripts/dream/preview/selective_pixel_preview.gd"
## Horizontal tutorial directly connected into Prologue 0-1 (F5 restarts).
func _ready() -> void:
	preview_mode = false
	muted = false
	world = preload("res://scenes/levels/prologue/PrologueWorld.tscn").instantiate()
	super._ready()
	if is_instance_valid(world.run_interface) and is_instance_valid(world.run_interface.hud):
		world.run_interface.hud.hide()
	get_window().title = "每日核验 · 教学关卡（F5 重来）"
	if world.has_signal(&"tutorial_hard_cut_completed"):
		world.connect(&"tutorial_hard_cut_completed", func(): get_window().title = "序章 · 0-1 维修通道（F5 重来）")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F5:
		get_viewport().set_input_as_handled()
		get_tree().paused = false
		get_tree().reload_current_scene()
