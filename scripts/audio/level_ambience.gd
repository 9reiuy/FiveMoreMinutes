extends Node

const SFX := preload("res://scripts/audio/sfx_manager.gd")
const STREAMS := {
	&"0-1": preload("res://sfx/level_ambience/level_0_1.res"),
	&"0-2": preload("res://sfx/level_ambience/level_0_2.res"),
	&"0-3": preload("res://sfx/level_ambience/level_0_3.res"),
	&"0-4": preload("res://sfx/level_ambience/level_0_4.res"),
	&"0-5": preload("res://sfx/level_ambience/level_0_5.res"),
	&"0-6": preload("res://sfx/level_ambience/level_0_6.res"),
	&"1-1": preload("res://sfx/level_ambience/level_1_1.res"),
	&"1-2": preload("res://sfx/level_ambience/level_1_2.res"),
	&"1-3": preload("res://sfx/level_ambience/level_1_3.res"),
	&"1-4": preload("res://sfx/level_ambience/level_1_4.res"),
}
const BED_DB := -19.0
const DUCK_DB := -8.0
const CROSSFADE_SECONDS := 0.45

var active_level := &""
var _players: Array[AudioStreamPlayer] = []
var _fades: Array[float] = [0.0, 0.0]
var _slot := 0
var _transition: Tween
var _duck_hold := 0.0
var _duck_gain := 0.0

func _ready() -> void:
	name = "LevelAmbience"
	for index in 2:
		var voice := AudioStreamPlayer.new()
		voice.name = "Ambience%d" % index
		# A room bed keeps its tone during gameplay slow motion.
		voice.bus = &"SFX"
		voice.max_polyphony = 1
		voice.volume_db = -80.0
		add_child(voice)
		_players.append(voice)
	var manager := get_tree().root.get_node_or_null("SFXManager")
	if manager != null:
		manager.sfx_played.connect(_on_sfx_played)
	set_process(false)

func play_level(level: StringName) -> void:
	if level == active_level:
		return
	active_level = level
	if _transition != null and _transition.is_valid():
		_transition.kill()
	var outgoing := _slot
	_slot = 1 - _slot
	var incoming := _slot
	var next := _players[incoming]
	next.stop()
	next.stream = STREAMS.get(level) as AudioStream
	next.volume_db = -80.0
	_fades[incoming] = 0.0
	if next.stream != null:
		next.play()
	var outgoing_gain := _fades[outgoing]
	_transition = create_tween().set_ignore_time_scale(true)
	_transition.tween_method(func(blend: float) -> void:
		_fades[incoming] = blend
		_fades[outgoing] = outgoing_gain * (1.0 - blend)
		_apply_mix()
	, 0.0, 1.0, CROSSFADE_SECONDS)
	_transition.tween_callback(func() -> void:
		_players[outgoing].stop()
		_players[outgoing].stream = null
	)

func stop_immediately() -> void:
	if _transition != null and _transition.is_valid():
		_transition.kill()
	for voice in _players:
		voice.stop()
		voice.stream = null
	_fades[0] = 0.0
	_fades[1] = 0.0
	active_level = &""
	_duck_hold = 0.0
	_duck_gain = 0.0
	set_process(false)

func duck(hold: float = 0.8) -> void:
	if active_level.is_empty():
		return
	_duck_hold = maxf(_duck_hold, hold)
	set_process(true)

func _on_sfx_played(event_id: StringName) -> void:
	if event_id in [&"text_blip", &"dialogue_blip"]:
		duck(1.1)
	elif event_id in SFX.COMBAT_DUCK_EVENTS or event_id == &"explosion":
		duck()

func _process(delta: float) -> void:
	var seconds := delta / maxf(Engine.time_scale, 0.001)
	_duck_hold = maxf(0.0, _duck_hold - seconds)
	var target := DUCK_DB if _duck_hold > 0.0 else 0.0
	var rate := 200.0 if target < _duck_gain else 13.0
	var gain := move_toward(_duck_gain, target, seconds * rate)
	if gain != _duck_gain:
		_duck_gain = gain
		_apply_mix()
	if _duck_hold == 0.0 and _duck_gain == 0.0:
		set_process(false)

func _apply_mix() -> void:
	for index in _players.size():
		if _players[index].playing:
			_players[index].volume_db = BED_DB + _duck_gain + linear_to_db(maxf(_fades[index], 0.0001))
