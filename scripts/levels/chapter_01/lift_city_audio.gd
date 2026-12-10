extends Node
## The city has fixed traffic sources. The passing steel follows the camera cut.

const DISTRICT := preload("res://scripts/levels/chapter_01/lift_city_district.gd")
const HARBOUR_TRAFFIC := preload("res://scripts/levels/chapter_01/harbour_sky_traffic.gd")
const ROOFTOPS := preload("res://sfx/h06/city_rooftops.res")
const GATE := preload("res://sfx/h06/girder_gate.res")
const BRACES: Array[AudioStream] = [
	preload("res://sfx/h06/girder_west.res"), preload("res://sfx/h06/girder_splice.res"),
	preload("res://sfx/h06/girder_east.res"), preload("res://sfx/h06/girder_rake.res"),
]
const BRACE_DB := [-9.0, -6.0, -9.0, -5.0]
const TRAFFIC_DB := -11.0
const AIR_PRELAP := 0.56
const GATE_LEAD := 0.19
const BRACE_LEAD := 0.17
const TRAFFIC_SITES := [
	{
		"label": &"QuayAirLane", "position": HARBOUR_TRAFFIC.QUAY_LANES[2][1],
		"radius": 132.0, "unit_size": 49.0, "gain_db": -3.0, "offset": 0.0,
	},
	{
		"label": &"LowerServiceCrossing", "position": (DISTRICT.SERVICE_CROSSING_WEST + DISTRICT.SERVICE_CROSSING_EAST) * 0.5,
		"radius": 150.0, "unit_size": 50.0, "gain_db": -4.5, "offset": 18.2,
	},
]

var pass_by := AudioStreamPlayer.new()
var _traffic: Array[AudioStreamPlayer3D] = []
var _air_gain := 0.0
var _air_fade: Tween
var _entered := false
var _closed := false

func _ready() -> void:
	name = "ExteriorSound"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	pass_by.name = "NearSteel"
	pass_by.bus = &"SFX"
	add_child(pass_by)

func mount_traffic(city: Node3D) -> void:
	for site: Dictionary in TRAFFIC_SITES:
		var voice := AudioStreamPlayer3D.new()
		voice.name = site.label
		voice.stream = ROOFTOPS
		voice.bus = &"SFX"
		voice.position = site.position
		voice.process_mode = Node.PROCESS_MODE_PAUSABLE
		voice.unit_size = site.unit_size
		voice.max_distance = site.radius
		voice.panning_strength = 1.2
		voice.attenuation_filter_cutoff_hz = 4200.0
		voice.attenuation_filter_db = -6.0
		city.add_child(voice)
		_traffic.append(voice)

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
	_air_gain = gain
	for index in _traffic.size():
		var voice := _traffic[index]
		if not is_instance_valid(voice):
			continue
		if gain <= 0.0001:
			if voice.playing:
				voice.stop()
			continue
		var site: Dictionary = TRAFFIC_SITES[index]
		voice.volume_db = TRAFFIC_DB + float(site.gain_db) + linear_to_db(gain)
		voice.max_db = voice.volume_db
		if not voice.playing:
			voice.play(site.offset)

func fade_traffic() -> void:
	if _air_gain <= 0.0001:
		return
	_air_fade = create_tween().set_ignore_time_scale(true)
	_air_fade.tween_method(_set_air, _air_gain, 0.0, 0.25)

func _play_pass(stream: AudioStream, db: float, pitch: float) -> void:
	pass_by.stream = stream
	pass_by.volume_db = db
	pass_by.pitch_scale = pitch
	pass_by.play()

func stop() -> void:
	if _air_fade != null and _air_fade.is_valid():
		_air_fade.kill()
	_air_fade = null
	_set_air(0.0)
	pass_by.stop()
	_entered = false
	_closed = false
