extends "res://scripts/dream/preview/selective_pixel_preview.gd"

func _ready() -> void:
	preview_mode = false
	muted = false
	world = preload("res://scenes/levels/prologue/PrologueWorld.tscn").instantiate()
	super._ready()
	world.run_interface.hud.hide()
	var in_tut: bool = world.has_method("is_tutorial_active") and world.is_tutorial_active()
	get_window().title = "每日核验 · 序章试玩（F5 重来）" if in_tut else "序章 · 0-1 至 0-6（F5 重来）"
	if world.has_signal(&"tutorial_hard_cut_completed"):
		world.connect(&"tutorial_hard_cut_completed", func(): get_window().title = "序章 · 0-1 至 0-6（F5 重来）")
	world.linked_level_finished.connect(func(): get_window().title = "序章 · 0-5 下港站台（F5 重来）")
	world.train_chapter_started.connect(func(): get_window().title = "序章 · 0-6 末班列车（F5 重来）")
	world.train_chapter_completed.connect(func(): get_window().title = "序章 · 已完成（F5 重来）")
	if OS.get_cmdline_user_args().has("--train-only"):
		world.begin_train_chapter.call_deferred(true)
	elif in_tut and OS.get_cmdline_user_args().has("--maintenance-last-shot"):
		world._tutorial_stage.force_skip_to_range_beat(3)
		get_window().title = "序章 · 0-1 维修通道（训练最后一枪）"
