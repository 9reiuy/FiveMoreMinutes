extends AudioStreamPlayer
## A single speaker's short syllables follow the visible text. Captions that
## appear in one piece use the same 30 characters/second as the guard audition.
const EMPLOYEE := preload("res://sfx/dialogue/employee.tres")
const RECEPTIONIST := preload("res://sfx/dialogue/receptionist.tres")
const TERMINAL := preload("res://sfx/dialogue/ohi_terminal.tres")
const PROTAGONIST_1 := preload("res://sfx/dialogue/protagonist_1.tres")
const PROTAGONIST_2 := preload("res://sfx/dialogue/protagonist_2.tres")
const ORDER := [[0, 2, 3, 1, 4, 0, 2, 1], [2, 4, 0, 3, 1, 2, 4, 0]]
const GAIN := [1.0, .83, .93, .80, 1.0, .91, .86, .83]
const STRIDE := [3, 3, 2, 3]
const SPATIAL_ATTACK_SECONDS := 0.032
static var voiced_character := RegEx.create_from_string("[\\p{L}\\p{N}]")

var line_gain_db := 0.0
var target_bus: StringName = &"UI"
## Set before adding this node to use a world-space speaker for the same blips.
var spatial_output: AudioStreamPlayer3D

var _bank: AudioStreamRandomizer
var _text := ""
var _visible := 0
var _next := 0
var _beat := 0
var _phrase := -1
var _caption_clock := 0.0
var _last_pulse_usec := -100000


static func protagonist_bank(speaker_id: StringName, actor: Node = null) -> AudioStreamRandomizer:
	if is_instance_valid(actor) and actor.is_in_group(&"dream_player"):
		return PROTAGONIST_2 if actor.get(&"twintail_atlas") != null else PROTAGONIST_1
	# Bedroom and hallway portrait dialogue belongs to the first protagonist.
	return PROTAGONIST_1 if speaker_id == &"player" else null


func has_line() -> bool:
	return _bank != null


func _ready() -> void:
	name = "DialogueBlips"
	set_bus_name(target_bus)
	set_process(false)
	set_physics_process(false)


func set_bus_name(bus_name: StringName) -> void:
	target_bus = bus_name if not String(bus_name).is_empty() else &"UI"
	bus = target_bus
	if is_instance_valid(spatial_output):
		spatial_output.bus = target_bus


func begin_line(bank: AudioStreamRandomizer, text: String, whole_caption := false) -> void:
	clear_line()
	_bank = bank
	_text = text
	_phrase = (_phrase + 1) % ORDER.size()
	_visible = 0
	_next = 0
	_beat = 0
	_last_pulse_usec = -100000
	if whole_caption:
		_caption_clock = 0.0
		reveal(1)
		set_process(_visible < _text.length())


func clear_line() -> void:
	_stop_pulse()
	_bank = null
	_text = ""
	set_process(false)


func _stop_pulse(keep_spatial_attack := false) -> void:
	if is_instance_valid(spatial_output):
		# A 3D play request starts on a physics tick. A following punctuation
		# mark can arrive before the mixer has played even the first syllable sample.
		if keep_spatial_attack and spatial_output.playing and spatial_output.get_playback_position() < SPATIAL_ATTACK_SECONDS:
			set_physics_process(true)
			return
		spatial_output.stop()
	else:
		stop()
	set_physics_process(false)


func _physics_process(_delta: float) -> void:
	_stop_pulse(true)


func reveal(count: int) -> void:
	if _bank == null:
		return
	var end := clampi(count, 0, _text.length())
	if end <= _visible:
		return
	var candidate := -1
	for i in range(_visible, end):
		if voiced_character.search(_text, i, i + 1) == null:
			_next = i + 1
			candidate = -1
			_stop_pulse(true)
		elif i >= _next:
			candidate = _beat
			_next = i + int(STRIDE[_beat % STRIDE.size()])
			_beat += 1
	var jumped := end - _visible > 8
	_visible = end
	# One audible pulse per update, including after a frame stall. Fast BIOS
	# printers can reveal several glyphs during the life of one syllable.
	var now := Time.get_ticks_usec()
	if candidate < 0 or jumped or now - _last_pulse_usec < 54000:
		return
	_last_pulse_usec = now
	var slot := candidate % GAIN.size()
	var syllable := _bank.get_stream(ORDER[_phrase][slot])
	var gain: float = GAIN[slot] * db_to_linear(line_gain_db)
	if is_instance_valid(spatial_output):
		set_physics_process(false)
		spatial_output.stream = syllable
		spatial_output.volume_linear = gain
		spatial_output.play()
	else:
		stream = syllable
		volume_linear = gain
		play()
	var manager := get_node_or_null("/root/SFXManager")
	if manager != null:
		manager.sfx_played.emit(&"dialogue_blip")


func _process(delta: float) -> void:
	_caption_clock += delta
	reveal(1 + floori(_caption_clock * 30.0))
	if _visible == _text.length():
		set_process(false)
