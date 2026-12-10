extends CanvasLayer
## Plays the line configured on the CRT feed. The standalone scene defaults to “醒醒。”.

signal finished

const Ink := preload("res://scripts/story/wake_prompt_ink.gd")
const Blips := preload("res://scripts/audio/dialogue_blips.gd")

@export var autoplay := true

@onready var _ink: Ink = $Feed/Ink
@onready var _feed: SubViewport = $Feed
@onready var _voice: Blips = $DialogueBlips


func _ready() -> void:
	_voice.line_gain_db = -30.0
	if autoplay:
		play()
	else:
		set_process(false)


func play() -> void:
	_voice.clear_line()
	_ink.rewind()
	_feed.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	show()
	set_process(true)


func stop() -> void:
	set_process(false)
	hide()
	_feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_voice.clear_line()


func _process(delta: float) -> void:
	var previous := _ink.letters
	_ink.advance(delta / maxf(Engine.time_scale, 0.001))
	if _ink.letters != previous:
		var key := _ink.message[_ink.letters - 1]
		if Blips.voiced_character.search(key) != null:
			_voice.begin_line(Blips.TERMINAL, key)
			_voice.reveal(1)
		else:
			_voice.clear_line()
	if _ink.elapsed >= _ink.duration:
		stop()
		finished.emit()
