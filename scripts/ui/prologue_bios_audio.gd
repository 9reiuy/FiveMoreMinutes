extends Node

const TERMINAL := preload("res://sfx/dialogue/ohi_terminal.tres")
const TV_STATIC := preload("res://sfx/preview/screen_wall_static.res")
const STATIC_GAIN_DB := -13.0

var _speaker := AudioStreamPlayer.new()
var _snow := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_speaker.name = "BootTone"
	_speaker.bus = &"SFX"
	_speaker.stream = TERMINAL.get_stream(0)
	_speaker.pitch_scale = 0.80
	_speaker.volume_db = -7.0
	add_child(_speaker)
	_snow.name = "TelevisionSnow"
	_snow.stream = TV_STATIC
	_snow.bus = &"SFX"
	_snow.volume_linear = 0.0
	add_child(_snow)


func power_on() -> void:
	if _snow.playing:
		return
	_speaker.play()
	_snow.play()


func set_static_level(linear: float) -> void:
	# Keep the one TV loop running through loss of signal.
	_snow.volume_linear = clampf(linear, 0.0, 1.0) * db_to_linear(STATIC_GAIN_DB)
