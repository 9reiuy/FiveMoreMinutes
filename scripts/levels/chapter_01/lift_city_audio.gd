extends Node
## Exterior sounds are heard at the fixed camera. The physical motor stays on the deck.

const ROOFTOPS := preload("res://sfx/h06/city_rooftops.res")
const GATE := preload("res://sfx/h06/girder_gate.res")
const BRACES: Array[AudioStream] = [
	preload("res://sfx/h06/girder_west.res"), preload("res://sfx/h06/girder_splice.res"),
	preload("res://sfx/h06/girder_east.res"), preload("res://sfx/h06/girder_rake.res"),
]
const BRACE_DB := [-9.0, -6.0, -9.0, -5.0]
const BED_DB := -11.0
const AIR_PRELAP := 0.56
const GATE_LEAD := 0.19
const BRACE_LEAD := 0.17

var rooftops := AudioStreamPlayer.new()
var pass_by := AudioStreamPlayer.new()
var _entered := false
var _closed := false

func _ready() -> void:
	name = "ExteriorSound"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	rooftops.name = "DistantTraffic"
	pass_by.name = "NearSteel"
	rooftops.stream = ROOFTOPS
	for voice in [rooftops, pass_by]:
		# Like level ambience, the camera mix follows the SFX fader at real-time pitch.
		voice.bus = &"SFX"
		add_child(voice)

func approach(seconds_to_cover: float) -> void:
	_set_air(smoothstep(-AIR_PRELAP, 0.70, -seconds_to_cover))
	if not _entered and seconds_to_cover <= GATE_LEAD:
		_entered = true
		_play_pass(GATE, -3.5, 1.0)

func outside(age: float, seconds_to_black: float) -> void:
	var opening := smoothstep(-AIR_PRELAP, 0.70, age)
	var closing := smoothstep(-0.35, 0.10, seconds_to_black)
	_set_air(minf(opening, closing))
	if not _closed and seconds_to_black <= GATE_LEAD:
		_closed = true
		_play_pass(GATE, -4.5, 1.08)

func play_brace(index: int) -> void:
	_play_pass(BRACES[index], BRACE_DB[index], 1.0)

func _set_air(gain: float) -> void:
	if gain <= 0.0001:
		if rooftops.playing:
			rooftops.stop()
		return
	rooftops.volume_db = BED_DB + linear_to_db(gain)
	if not rooftops.playing:
		rooftops.play()

func _play_pass(stream: AudioStream, db: float, pitch: float) -> void:
	pass_by.stream = stream
	pass_by.volume_db = db
	pass_by.pitch_scale = pitch
	pass_by.play()

func stop() -> void:
	rooftops.stop()
	pass_by.stop()
	_entered = false
	_closed = false
