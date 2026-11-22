extends "res://scripts/levels/prologue/level_02/parking_garage_display.gd"
## The vehicle review opens the same authored garage layout.


func _ready() -> void:
	super._ready()
	get_window().title = "0-2 · 五车布置"
