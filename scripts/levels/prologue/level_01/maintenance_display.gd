extends "res://scripts/dream/preview/selective_pixel_preview.gd"
## Use the exact production pixel display and pointer/HUD coordinate mapping.
func _ready() -> void:
	preview_mode = false
	muted = false
	world = preload("res://scenes/levels/prologue/level_01/MaintenanceCorridorWorld.tscn").instantiate()
	super._ready()
	get_window().title = "序章 · 0-1 维修通道（F5 重来）"
