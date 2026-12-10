extends Node3D

const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const HIGHRISES := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const STREET := preload("res://sfx/h06/city_rooftops.res")

var _voices: Array[AudioStreamPlayer3D] = []


func _ready() -> void:
	for bank_name in ["WestArcade", "EastArcade"]:
		var voice := AudioStreamPlayer3D.new()
		voice.name = bank_name
		voice.bus = &"Environment"
		voice.stream = STREET
		voice.unit_size = 23.0
		voice.max_distance = 64.0
		voice.max_db = 0.0
		voice.attenuation_filter_cutoff_hz = 3000.0
		voice.volume_db = -80.0
		add_child(voice)
		_voices.append(voice)


func present(listener_address: float, origin_at: float, level_db: float) -> void:
	var sector_length := ROUTE.SECTOR_LENGTH
	for i in _voices.size():
		var bank := -1.0 if i == 0 else 1.0
		var offset := 0.25 + 0.5 * float(i)
		var address := (roundf(listener_address / sector_length - offset) + offset) * sector_length
		var voice := _voices[i]
		voice.global_position = Vector3(ROUTE.axis(address) + bank * 12.5,
			HIGHRISES.STREET_LEVEL + 1.4, origin_at - address)
		# Reuse each loop when its arcade is quiet, halfway between two blocks on that bank.
		var blend := cos(PI * absf(listener_address - address) / sector_length)
		voice.volume_db = level_db + linear_to_db(maxf(0.001, blend))
		if not voice.playing:
			voice.play(11.7 * i)


func stop() -> void:
	for voice in _voices:
		voice.stop()
